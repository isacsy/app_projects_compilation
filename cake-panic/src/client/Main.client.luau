--!strict
-- Runs on each player's device: cakes on heads, wobble, hits, pads and hints.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Config = require(ReplicatedStorage.Shared.Config)
local Course = require(ReplicatedStorage.Shared.Course)
local Shop = require(ReplicatedStorage.Shared.Shop)
local Wobble = require(ReplicatedStorage.Shared.Wobble)
local CakeView = require(script.Parent.CakeView)
local CourseView = require(script.Parent.CourseView)
local Hud = require(script.Parent.Hud)
local ShopView = require(script.Parent.ShopView)

local tippedEvent = ReplicatedStorage:WaitForChild("Tipped") :: RemoteEvent
local noticeEvent = ReplicatedStorage:WaitForChild("Notice") :: RemoteEvent
local localPlayer = Players.LocalPlayer

type Cake = {
	view: CakeView.CakeView,
	wobble: Wobble.State,
	layers: number,
	splats: number, -- last splat count seen from the server
	tippedAt: number?, -- we saw it tip and are waiting for the server
	calmUntil: number, -- ignore speed changes until this time
	velocity: Vector3,
	position: Vector3,
}

local cakes: { [Player]: Cake } = {}
local shops: { [Player]: ShopView.ShopView } = {}
local nextHitAt = 0
local nearMiss = false

local function play(name: string)
	local id = (Config.Sounds :: { [string]: string })[name]
	if id and id ~= "" then
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.PlayOnRemove = true
		sound.Parent = SoundService
		sound:Destroy()
	end
end

---------------------------------------------------------------- cakes on heads

local function splat(cake: Cake)
	local fall = Vector3.new(cake.wobble.x, 0, cake.wobble.z)
	cake.view:splat(if fall.Magnitude > 0.01 then fall.Unit else Vector3.zero)
	cake.wobble = Wobble.new()
	cake.layers = 0
	play("Splat")
end

local function checkHit(root: BasePart, cake: Cake, feel: Wobble.Feel, now: number)
	if now < nextHitAt then
		return
	end
	local p = root.Position
	local px, pd = Course.hit(p.X, -p.Z, p.Y, now)
	if px and pd then
		nextHitAt = now + Config.HitCooldown
		cake.calmUntil = now + 0.25 -- the shove below must not count twice
		root.AssemblyLinearVelocity = Vector3.new(px * 30, 25, -pd * 30)
		Wobble.kick(cake.wobble, feel, px * Config.HitKick, -pd * Config.HitKick)
		Hud.say("BONK!", 0.6)
	end
end

local function checkTip(cake: Cake, feel: Wobble.Feel, now: number)
	local danger = Wobble.danger(cake.wobble, feel)
	Hud.setDanger(danger)
	if Wobble.lean(cake.wobble) >= 1 then
		splat(cake)
		cake.tippedAt = now
		nearMiss = false
		Hud.say("SPLAT!", 1)
		tippedEvent:FireServer(cake.splats)
	elseif danger > 0.8 then
		nearMiss = true
	elseif nearMiss and danger < 0.4 then
		nearMiss = false
		Hud.say("NICE SAVE!", 1)
	end
end

local function updateCake(player: Player, now: number, dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local splats = player:GetAttribute("Splats") :: number?
	if not root or not head or not splats then
		return
	end
	local isLocal = player == localPlayer
	local layers = player:GetAttribute("Layers") :: number? or 0
	local cake = cakes[player]
	if not cake then
		local new: Cake = {
			view = CakeView.new(),
			wobble = Wobble.new(),
			layers = 0,
			splats = splats,
			tippedAt = nil,
			calmUntil = 0,
			velocity = Vector3.zero,
			position = root.Position,
		}
		new.view:setLayers(0)
		cakes[player] = new
		cake = new
	end

	if cake.splats ~= splats then
		cake.splats = splats
		if not cake.tippedAt then -- fell off, or someone else's cake tipped
			splat(cake)
			if isLocal then
				Hud.say("SPLAT!", 1)
			end
		end
		cake.tippedAt = nil
	end
	-- After a tip, keep the head empty until the server agrees.
	if cake.tippedAt then
		if layers == 0 or now - cake.tippedAt > 2.5 then
			cake.tippedAt = nil
		else
			layers = 0
		end
	end

	if layers ~= cake.layers then
		if isLocal and layers > cake.layers then
			play("Pickup")
		end
		cake.layers = layers
		cake.view:setLayers(layers)
	end

	-- A big jump in position is a teleport, not a sprint.
	if (root.Position - cake.position).Magnitude > 25 then
		cake.wobble = Wobble.new()
		cake.calmUntil = now + 0.5
	end
	cake.position = root.Position

	local feel = Wobble.feel(math.max(layers, 1), player:GetAttribute("Steady") :: number?)
	local velocity = root.AssemblyLinearVelocity
	local change = velocity - cake.velocity
	if now >= cake.calmUntil then
		Wobble.kick(cake.wobble, feel, change.X, change.Z)
		if cake.velocity.Y < -20 and velocity.Y > -5 then
			-- Landing a jump: the cake lurches forward.
			local push = -cake.velocity.Y * Config.LandingKick
			local look = root.CFrame.LookVector
			Wobble.kick(cake.wobble, feel, -look.X * push, -look.Z * push)
		end
	end
	cake.velocity = velocity
	if isLocal then
		checkHit(root, cake, feel, now)
	end

	if layers == 0 then
		cake.wobble = Wobble.new()
		if isLocal then
			Hud.setDanger(nil)
		end
		return
	end
	Wobble.step(cake.wobble, feel, dt)

	local lean = Wobble.lean(cake.wobble)
	local show = if lean > 1 then 1 / lean else 1
	local base = head.Position + Vector3.new(0, head.Size.Y / 2 + 0.1, 0)
	cake.view:pose(base, cake.wobble.x * show, cake.wobble.z * show)
	if isLocal then
		checkTip(cake, feel, now)
	end
end

---------------------------------------------------------------- pads and hints

local PAD_READY = Color3.fromRGB(110, 225, 120)
local PAD_WAIT = Color3.fromRGB(165, 160, 170)
local PAD_MAX = Color3.fromRGB(255, 205, 60)
local PAD_DELIVERY = Color3.fromRGB(150, 120, 240)

-- Colours our own pads. Returns true if something can be bought right now.
local function colourPads(cash: number): boolean
	local slot = localPlayer:GetAttribute("Slot") :: number?
	local folder = slot and workspace:FindFirstChild("Shop" .. slot)
	local canBuy = false
	if folder then
		for name in Shop.Pads do
			local pad = folder:FindFirstChild(name) :: Part?
			local cost = pad and pad:GetAttribute("Cost") :: number?
			if pad and cost then
				if name == "Delivery" then
					pad.Color = PAD_DELIVERY
				elseif cost < 0 then
					pad.Color = PAD_MAX
				elseif cash >= cost then
					pad.Color = PAD_READY
					canBuy = true
				else
					pad.Color = PAD_WAIT
				end
			end
		end
	end
	return canBuy
end

local function updateHint(cash: number)
	local layers = localPlayer:GetAttribute("Layers") :: number? or 0
	local carry = localPlayer:GetAttribute("Carry") :: number? or 0
	local canBuy = colourPads(cash)
	if localPlayer:GetAttribute("Delivering") then
		Hud.setHint(`{layers} layers. Taller cakes pay much more!`)
	elseif layers > 0 then
		Hud.setHint(`{layers}/{carry} cakes. Take them to the counter, don't drop them!`)
	elseif canBuy then
		Hud.setHint("Stand on a green pad to upgrade!")
	else
		Hud.setHint("Walk up to an oven to take cakes")
	end
end

---------------------------------------------------------------- every frame

local lastCash: number? = nil
local nextSlowUpdate = 0

RunService.RenderStepped:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	CourseView.update(now)
	for _, player in Players:GetPlayers() do
		local slot = player:GetAttribute("Slot") :: number?
		if slot then
			local shop = shops[player]
			if not shop then
				shop = ShopView.new(slot)
				shops[player] = shop
			end
			shop:update(player, now, dt)
			updateCake(player, now, dt)
		end
	end

	local cash = localPlayer:GetAttribute("Cash") :: number?
	if cash and cash ~= lastCash then
		Hud.setCash(cash)
		if lastCash and cash > lastCash then
			Hud.gain(cash - lastCash)
			play("Cash")
		end
		lastCash = cash
	end
	if cash and now >= nextSlowUpdate then
		nextSlowUpdate = now + 0.2
		updateHint(cash)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	if cakes[player] then
		cakes[player].view:destroy()
		cakes[player] = nil
	end
	if shops[player] then
		shops[player]:destroy()
		shops[player] = nil
	end
end)

noticeEvent.OnClientEvent:Connect(function(text: string, seconds: number, sound: string?)
	Hud.say(text, seconds)
	if sound then
		play(sound)
	end
end)
