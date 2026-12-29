--!strict
-- The referee. It owns runs, layers and coins. Players' devices only tell it
-- "my cake tipped", which can never earn anything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Course = require(ReplicatedStorage.Shared.Course)
local CourseBuilder = require(script.Parent.CourseBuilder)

type Run = { id: number, layers: number, taken: number, startedAt: number, active: boolean }

local runs: { [Player]: Run } = {}
local nextRunId = 0

-- Right after a teleport the server can briefly see the old position.
local GRACE = 0.75
local FASTEST_FINISH = (Course.FinishD - Course.StartD) / Config.WalkSpeed * 0.6

local tippedEvent = Instance.new("RemoteEvent")
tippedEvent.Name = "Tipped"
tippedEvent.Parent = ReplicatedStorage

local resultEvent = Instance.new("RemoteEvent")
resultEvent.Name = "Result"
resultEvent.Parent = ReplicatedStorage

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function startRun(player: Player, teleport: boolean)
	local root = getRoot(player)
	if not root then
		return
	end
	if teleport then
		local character = player.Character :: Model
		character:PivotTo(CFrame.new(math.random(-8, 8), 4, -Course.StartD))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	nextRunId += 1
	runs[player] = { id = nextRunId, layers = 1, taken = 0, startedAt = os.clock(), active = true }
	-- RunId goes last: when clients see a new one, the rest is already fresh.
	player:SetAttribute("Layers", 1)
	player:SetAttribute("Taken", 0)
	player:SetAttribute("State", "Running")
	player:SetAttribute("RunId", nextRunId)
end

local function endRun(player: Player, run: Run, state: string, pause: number)
	run.active = false
	player:SetAttribute("State", state)
	task.delay(pause, function()
		-- Skip if they left or already respawned into a newer run.
		if player.Parent and runs[player] == run then
			startRun(player, true)
		end
	end)
end

local function finish(player: Player, run: Run)
	local coins = Config.payout(run.layers)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local coinValue = stats:FindFirstChild("Coins") :: IntValue
		local bestValue = stats:FindFirstChild("Best") :: IntValue
		coinValue.Value += coins
		bestValue.Value = math.max(bestValue.Value, run.layers)
	end
	resultEvent:FireClient(player, coins, run.layers)
	endRun(player, run, "Finish", Config.FinishSeconds)
end

local function checkRun(player: Player, run: Run)
	local elapsed = os.clock() - run.startedAt
	local root = getRoot(player)
	if not root or elapsed < GRACE then
		return
	end
	local position = root.Position
	local x, d = position.X, -position.Z

	if position.Y < Config.FallY then
		endRun(player, run, "Splat", Config.SplatSeconds)
		return
	end

	for i, pickup in Course.Pickups do
		local flag = bit32.lshift(1, i - 1)
		if bit32.band(run.taken, flag) == 0 and run.layers < Config.MaxLayers then
			local dx, dd = x - pickup.x, d - pickup.d
			if dx * dx + dd * dd < Config.PickupRadius ^ 2 and position.Y > 0 then
				run.taken = bit32.bor(run.taken, flag)
				run.layers += 1
				player:SetAttribute("Taken", run.taken)
				player:SetAttribute("Layers", run.layers)
			end
		end
	end

	if d >= Course.FinishD and position.Y > 0 and elapsed > FASTEST_FINISH then
		finish(player, run)
	end
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:WaitForChild("HumanoidRootPart")
	humanoid.WalkSpeed = Config.WalkSpeed
	humanoid.Died:Connect(function()
		local run = runs[player]
		if run then
			run.active = false
			player:SetAttribute("State", "Splat")
		end
	end)
	startRun(player, false) -- the engine already placed them on the start pad
end

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Coins", "Best" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player

	-- Zoomed out enough to see a tall cake.
	player.CameraMaxZoomDistance = 45
	player.CameraMinZoomDistance = 16

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

tippedEvent.OnServerEvent:Connect(function(player: Player, runId: unknown)
	local run = runs[player]
	if run and run.active and run.id == runId then
		endRun(player, run, "Splat", Config.SplatSeconds)
	end
end)

CourseBuilder.build()

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(player)
	runs[player] = nil
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

RunService.Heartbeat:Connect(function()
	for player, run in runs do
		if run.active then
			checkRun(player, run)
		end
	end
end)
