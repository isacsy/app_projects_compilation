--!strict
-- The referee. It owns cash, upgrades, trays, customers and deliveries.
-- Players' devices only tell it "my cake tipped", which never earns anything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Course = require(ReplicatedStorage.Shared.Course)
local Economy = require(ReplicatedStorage.Shared.Economy)
local Queue = require(ReplicatedStorage.Shared.Queue)
local Shop = require(ReplicatedStorage.Shared.Shop)
local CourseBuilder = require(script.Parent.CourseBuilder)
local Save = require(script.Parent.Save)
local ShopBuilder = require(script.Parent.ShopBuilder)

type Session = {
	player: Player,
	slot: number,
	built: ShopBuilder.Built,
	canSave: boolean,
	cash: number,
	branches: number,
	levels: Economy.Levels,
	queue: Queue.Queue,
	stock: { number }, -- cakes waiting on each oven's tray
	baking: { number }, -- seconds each oven has spent on its next cake
	helperWork: number,
	layers: number, -- cakes on the player's head
	splats: number,
	busyUntil: number, -- no taking, selling or picking up before this time
	pad: string?,
	padTime: number,
	padArmed: boolean, -- false until the player steps off a used-up pad
	-- Special delivery
	delivering: boolean,
	taken: number,
	startedAt: number,
	parked: number, -- cakes to give back after the delivery
	nextDeliveryAt: number,
}

local sessions: { [Player]: Session } = {}
local slots: { [number]: Player } = {}

local function remote(name: string): RemoteEvent
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = ReplicatedStorage
	return event
end
local tippedEvent = remote("Tipped")
local noticeEvent = remote("Notice")

---------------------------------------------------------------- small helpers

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function moveTo(player: Player, position: Vector3, facing: Vector3)
	local root = getRoot(player)
	if root then
		(player.Character :: Model):PivotTo(CFrame.lookAt(position, position + facing))
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function toShop(s: Session)
	moveTo(s.player, Shop.origin(s.slot) + Shop.Spawn, Vector3.new(0, 0, -1))
end

local function setLayers(s: Session, layers: number)
	s.layers = layers
	s.player:SetAttribute("Layers", layers)
end

local function addCash(s: Session, amount: number)
	s.cash += amount
	s.player:SetAttribute("Cash", s.cash)
	local stats = s.player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Cash") :: IntValue?
	if value then
		value.Value = math.floor(s.cash)
	end
end

local function applyWalkSpeed(s: Session)
	local character = s.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Economy.walkSpeed(s.levels)
	end
end

local function publishStock(s: Session)
	s.player:SetAttribute("Stock", table.concat(s.stock, ","))
end

local function publishQueue(s: Session)
	s.player:SetAttribute("Queue", Queue.encode(s.queue))
end

local function publishShop(s: Session)
	local player = s.player
	player:SetAttribute("Carry", Economy.carry(s.levels))
	player:SetAttribute("Steady", Economy.wobble(s.levels))
	player:SetAttribute("Helpers", s.levels.Helper)
	while #s.stock < Economy.ovens(s.levels) do
		table.insert(s.stock, 0)
		table.insert(s.baking, 0)
	end
	publishStock(s)
	ShopBuilder.refresh(s.built, s.slot, player.DisplayName, s.levels, s.branches)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Branch") :: IntValue?
	if value then
		value.Value = s.branches + 1
	end
	applyWalkSpeed(s)
end

local function saveSession(s: Session)
	if s.canSave then
		Save.save(s.player, { cash = s.cash, branches = s.branches, levels = s.levels })
	end
end

---------------------------------------------------------------- shop

local function sellOne(s: Session)
	local price = Economy.price(s.levels, s.branches)
	local cash = Queue.sellOne(s.queue, price, Economy.carry(s.levels))
	addCash(s, cash)
	publishQueue(s)
end

local function bake(s: Session, dt: number)
	local need = Economy.bakeSeconds(s.levels)
	local changed = false
	for i, stock in s.stock do
		if stock < Economy.TrayLimit then
			s.baking[i] += dt
			if s.baking[i] >= need then
				s.baking[i] = 0
				s.stock[i] += 1
				changed = true
			end
		end
	end

	-- Robots take from the fullest tray, one cake at a time.
	s.helperWork = math.min(s.helperWork + Economy.helperRate(s.levels) * dt, 1)
	if s.helperWork >= 1 then
		local fullest = 1
		for i, stock in s.stock do
			if stock > s.stock[fullest] then
				fullest = i
			end
		end
		if s.stock[fullest] > 0 then
			s.helperWork = 0
			s.stock[fullest] -= 1
			changed = true
			sellOne(s)
		end
	end
	if changed then
		publishStock(s)
	end
end

local function openBranch(s: Session)
	s.branches += 1
	s.cash = 0
	s.levels = Economy.newLevels()
	s.stock, s.baking, s.helperWork = {}, {}, 0
	s.queue = Queue.new(Economy.carry(s.levels), Shop.CustomersShown)
	ShopBuilder.clearOvens(s.built)
	setLayers(s, 0)
	addCash(s, 0)
	publishQueue(s)
	publishShop(s)
	toShop(s)
	noticeEvent:FireClient(s.player, `WELCOME TO {string.upper(Shop.theme(s.branches).name)}! Cakes sell for 2x`, 4, "Finish")
	saveSession(s)
end

local function startDelivery(s: Session, now: number)
	s.delivering = true
	s.taken = 0
	s.startedAt = now
	s.busyUntil = now + 0.75 -- the old position can still arrive for a moment
	s.parked = s.layers
	s.player:SetAttribute("Taken", 0)
	s.player:SetAttribute("Delivering", true)
	setLayers(s, 1)
	moveTo(s.player, Vector3.new(math.random(-8, 8), 4, -Course.StartD), Vector3.new(0, 0, -1))
	noticeEvent:FireClient(s.player, "Grab extra layers and reach the gold arch!", 3)
end

local function onPad(s: Session, name: string, dt: number, now: number)
	if s.pad ~= name then
		s.pad, s.padTime, s.padArmed = name, 0, true
	end
	if not s.padArmed then
		return
	end
	local before = s.padTime
	s.padTime += dt

	if name == "Delivery" then
		if s.padTime >= Config.DeliverySeconds then
			s.padArmed = false
			if now >= s.nextDeliveryAt then
				startDelivery(s, now)
			else
				local wait = math.ceil(s.nextDeliveryAt - now)
				noticeEvent:FireClient(s.player, `Next special delivery in {wait}s`, 1.5)
			end
		end
	elseif name == "Branch" then
		if s.cash < Economy.branchCost(s.branches) then
			return
		end
		if s.padTime >= Config.BranchSeconds then
			s.padArmed = false
			openBranch(s)
		elseif math.floor(before) ~= math.floor(s.padTime) or before == 0 then
			local left = Config.BranchSeconds - math.floor(s.padTime)
			noticeEvent:FireClient(s.player, `Opening a new branch in {left}... step off to cancel`, 1)
		end
	else
		local cost = Economy.cost(name, s.levels[name])
		if cost and s.cash >= cost and s.padTime >= Config.BuySeconds then
			s.padTime = Config.BuySeconds - Config.BuyAgainSeconds
			s.levels[name] += 1
			addCash(s, -cost)
			publishShop(s)
			noticeEvent:FireClient(s.player, `{string.upper(Economy.Upgrades[name].title)}!`, 1, "Pickup")
		end
	end
end

local function checkShop(s: Session, dt: number, now: number)
	local root = getRoot(s.player)
	if not root then
		return
	end
	if root.Position.Y < Config.FallY then
		if now >= s.busyUntil then
			s.busyUntil = now + 0.75
			setLayers(s, 0)
			toShop(s)
		end
		return
	end
	local at = root.Position - Shop.origin(s.slot)

	local pad = Shop.padAt(at.X, at.Z)
	if pad then
		onPad(s, pad, dt, now)
	else
		s.pad = nil
	end
	if s.delivering or now < s.busyUntil then
		return
	end

	if s.layers > 0 and Shop.atCounter(at.X, at.Z) then
		s.busyUntil = now + Config.SellSeconds
		setLayers(s, s.layers - 1)
		sellOne(s)
		return
	end

	if s.layers < Economy.carry(s.levels) then
		for i, stock in s.stock do
			local dx, dz = at.X - Shop.OvenX[i], at.Z - Shop.TrayZ
			if stock > 0 and dx * dx + dz * dz < Shop.TakeReach ^ 2 then
				s.busyUntil = now + Config.TakeSeconds
				s.stock[i] -= 1
				publishStock(s)
				setLayers(s, s.layers + 1)
				return
			end
		end
	end
end

---------------------------------------------------------------- special delivery

local function endDelivery(s: Session, pause: number)
	s.busyUntil = math.huge -- nothing more counts on this run
	s.nextDeliveryAt = os.clock() + Config.DeliveryCooldown
	task.delay(pause, function()
		if sessions[s.player] ~= s then
			return
		end
		s.delivering = false
		s.busyUntil = os.clock() + 0.75
		s.player:SetAttribute("Delivering", false)
		setLayers(s, s.parked)
		toShop(s)
	end)
end

local function splat(s: Session)
	s.splats += 1
	setLayers(s, 0)
	s.player:SetAttribute("Splats", s.splats)
	if s.delivering then
		endDelivery(s, Config.ReturnSeconds)
	else
		s.busyUntil = os.clock() + Config.SplatSeconds
	end
end

local function checkDelivery(s: Session, now: number)
	local root = getRoot(s.player)
	if not root or now < s.busyUntil then
		return
	end
	local position = root.Position
	local x, d = position.X, -position.Z
	if position.Y < Config.FallY then
		splat(s)
		return
	end

	for i, pickup in Course.Pickups do
		local flag = bit32.lshift(1, i - 1)
		if bit32.band(s.taken, flag) == 0 and s.layers < Config.MaxLayers and position.Y > 0 then
			local dx, dd = x - pickup.x, d - pickup.d
			if dx * dx + dd * dd < Config.PickupRadius ^ 2 then
				s.taken = bit32.bor(s.taken, flag)
				s.player:SetAttribute("Taken", s.taken)
				setLayers(s, s.layers + 1)
			end
		end
	end

	local fastest = (Course.FinishD - Course.StartD) / Economy.walkSpeed(s.levels) * 0.6
	if d >= Course.FinishD and position.Y > 0 and now - s.startedAt > fastest then
		local reward = Economy.delivery(s.layers, Economy.price(s.levels, s.branches))
		addCash(s, reward)
		noticeEvent:FireClient(s.player, `DELIVERED! +${Economy.format(reward)}`, 2, "Finish")
		endDelivery(s, Config.ReturnSeconds)
	end
end

---------------------------------------------------------------- players

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:WaitForChild("HumanoidRootPart")
	local s = sessions[player]
	if not s then
		return -- the shop is still loading; onPlayer calls this again
	end
	humanoid.Died:Connect(function()
		if s.layers > 0 then
			splat(s)
		end
	end)
	applyWalkSpeed(s)
	task.wait() -- let Roblox finish placing the character first
	if sessions[player] == s and not s.delivering then
		toShop(s)
	end
end

local function freeSlot(): number
	local slot = 1
	while slots[slot] do
		slot += 1
	end
	return slot
end

local function onPlayer(player: Player)
	local slot = freeSlot()
	slots[slot] = player
	local built = ShopBuilder.build(slot)
	player.RespawnLocation = built.spawn
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)

	local data, canSave = Save.load(player)
	if not player.Parent then -- left while loading
		built.folder:Destroy()
		slots[slot] = nil
		return
	end

	local levels = Economy.newLevels()
	if data then
		for name in levels do
			levels[name] = math.clamp(data.levels[name] or 0, 0, Economy.Upgrades[name].max)
		end
	end
	local s: Session = {
		player = player,
		slot = slot,
		built = built,
		canSave = canSave,
		cash = if data then data.cash else 0,
		branches = if data then data.branches else 0,
		levels = levels,
		queue = Queue.new(Economy.carry(levels), Shop.CustomersShown),
		stock = {},
		baking = {},
		helperWork = 0,
		layers = 0,
		splats = 0,
		busyUntil = 0,
		pad = nil,
		padTime = 0,
		padArmed = true,
		delivering = false,
		taken = 0,
		startedAt = 0,
		parked = 0,
		nextDeliveryAt = 0,
	}

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Cash", "Branch" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player

	-- Zoomed out enough to see a tall cake.
	player.CameraMaxZoomDistance = 45
	player.CameraMinZoomDistance = 16

	sessions[player] = s
	setLayers(s, 0)
	addCash(s, 0)
	player:SetAttribute("Splats", 0)
	player:SetAttribute("Taken", 0)
	player:SetAttribute("Delivering", false)
	publishQueue(s)
	publishShop(s)
	player:SetAttribute("Slot", slot) -- last: tells devices the shop is ready

	if player.Character then
		onCharacter(player, player.Character)
	end
	if not canSave then
		noticeEvent:FireClient(player, "Saving is off, so progress resets when you leave", 5)
	end
end

local function onLeave(player: Player)
	local s = sessions[player]
	if s then
		sessions[player] = nil
		slots[s.slot] = nil
		s.built.folder:Destroy()
		saveSession(s)
	end
end

tippedEvent.OnServerEvent:Connect(function(player: Player, splats: unknown)
	-- The count stops a late message from dropping the next cake too.
	local s = sessions[player]
	if s and s.layers > 0 and s.splats == splats and s.busyUntil ~= math.huge then
		splat(s)
	end
end)

CourseBuilder.build()

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	for _, s in sessions do
		bake(s, dt)
		if s.delivering then
			checkDelivery(s, now)
		else
			checkShop(s, dt, now)
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(Config.SaveEverySeconds)
		for _, s in table.clone(sessions) do
			saveSession(s)
		end
	end
end)

game:BindToClose(function()
	-- Save everyone at once: the server has 30 seconds before it shuts down.
	local waiting = 0
	for _, s in table.clone(sessions) do
		waiting += 1
		task.spawn(function()
			saveSession(s)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end)
