--!strict
-- Runs on each player's device: moving obstacles, cakes, wobble and hits.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Config = require(ReplicatedStorage.Shared.Config)
local Course = require(ReplicatedStorage.Shared.Course)
local Wobble = require(ReplicatedStorage.Shared.Wobble)
local CakeView = require(script.Parent.CakeView)
local Hud = require(script.Parent.Hud)

local tippedEvent = ReplicatedStorage:WaitForChild("Tipped") :: RemoteEvent
local resultEvent = ReplicatedStorage:WaitForChild("Result") :: RemoteEvent
local localPlayer = Players.LocalPlayer

type Cake = {
	view: CakeView.CakeView,
	wobble: Wobble.State,
	runId: number,
	layers: number,
	calmUntil: number, -- ignore speed changes until this time (after teleports)
	splatted: boolean,
	velocity: Vector3,
}

local cakes: { [Player]: Cake } = {}
local nextHitAt = 0
local nearMiss = false

local function play(id: string)
	if id ~= "" then
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.PlayOnRemove = true
		sound.Parent = SoundService
		sound:Destroy()
	end
end

---------------------------------------------------------------- moving pieces

local props = Instance.new("Folder")
props.Name = "MovingPieces"
props.Parent = workspace

local candyRed = Color3.fromRGB(235, 80, 100)
local cookie = Color3.fromRGB(200, 140, 85)
local beamHeight = Course.ObstacleTop - 1

local spinnerParts: { Part } = {}
for i, s in Course.Spinners do
	local size = Vector3.new(s.length, beamHeight, Course.SpinnerThickness)
	spinnerParts[i] = CakeView.makePart(Enum.PartType.Block, size, candyRed, props)
end

local sliderParts: { Part } = {}
for i, s in Course.Sliders do
	local size = Vector3.new(s.width, Course.ObstacleTop, Course.SliderDepth)
	sliderParts[i] = CakeView.makePart(Enum.PartType.Block, size, cookie, props)
end

local pickupParts: { Part } = {}
for i in Course.Pickups do
	pickupParts[i] = CakeView.makePart(Enum.PartType.Cylinder, Vector3.new(1.1, 3.4, 3.4), CakeView.flavour(i + 1), props)
end

local function moveProps(now: number)
	for i, s in Course.Spinners do
		-- World Z is -d, so turning by +angle here matches Course.hit.
		spinnerParts[i].CFrame = CFrame.new(s.x, 1 + beamHeight / 2, -s.d)
			* CFrame.Angles(0, Course.spinnerAngle(s, now), 0)
	end
	for i, s in Course.Sliders do
		sliderParts[i].CFrame = CFrame.new(Course.sliderX(s, now), Course.ObstacleTop / 2, -s.d)
	end
	local taken = localPlayer:GetAttribute("Taken") :: number? or 0
	for i, p in Course.Pickups do
		local gone = bit32.band(taken, bit32.lshift(1, i - 1)) ~= 0
		pickupParts[i].Transparency = if gone then 1 else 0
		local bob = 3 + math.sin(now * 3 + i) * 0.5
		pickupParts[i].CFrame = CFrame.new(p.x, bob, -p.d)
			* CFrame.Angles(0, (now * 2) % (2 * math.pi), math.rad(75))
	end
end

---------------------------------------------------------------- cakes

local function splat(cake: Cake)
	cake.splatted = true
	local fall = Vector3.new(cake.wobble.x, 0, cake.wobble.z)
	cake.view:splat(if fall.Magnitude > 0.01 then fall.Unit else Vector3.zero)
	play(Config.Sounds.Splat)
end

local function newRun(player: Player, cake: Cake, runId: number, now: number)
	cake.runId = runId
	cake.layers = 0
	cake.splatted = false
	cake.wobble = Wobble.new()
	cake.calmUntil = now + 0.5
	if player == localPlayer then
		nearMiss = false
	end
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

local function updateLocal(cake: Cake, feel: Wobble.Feel)
	Hud.setCake(cake.layers, Config.payout(cake.layers))
	local danger = Wobble.danger(cake.wobble, feel)
	Hud.setDanger(danger)
	if Wobble.lean(cake.wobble) >= 1 then
		splat(cake)
		Hud.setDanger(1)
		Hud.say("SPLAT!", 1)
		tippedEvent:FireServer(cake.runId)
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
	local runId = player:GetAttribute("RunId") :: number?
	local state = player:GetAttribute("State") :: string?
	if not root or not head or not runId then
		return
	end

	local cake = cakes[player]
	if not cake then
		cake = {
			view = CakeView.new(),
			wobble = Wobble.new(),
			runId = 0,
			layers = 0,
			calmUntil = 0,
			splatted = false,
			velocity = Vector3.zero,
		}
		cakes[player] = cake
	end
	if cake.runId ~= runId then
		newRun(player, cake, runId, now)
	end
	if cake.splatted then
		return
	end
	if state == "Splat" then
		splat(cake) -- fell off, or another player's cake tipped
		if player == localPlayer then
			Hud.say("SPLAT!", 1)
		end
		return
	end

	local layers = player:GetAttribute("Layers") :: number? or 1
	if layers ~= cake.layers then
		if player == localPlayer and layers > cake.layers and cake.layers > 0 then
			Hud.say("+1 LAYER!", 0.8)
			play(Config.Sounds.Pickup)
		end
		cake.layers = layers
		cake.view:setLayers(layers)
	end

	local feel = Wobble.feel(layers)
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

	if player == localPlayer and state == "Running" then
		checkHit(root, cake, feel, now)
	end
	Wobble.step(cake.wobble, feel, dt)

	local lean = Wobble.lean(cake.wobble)
	local show = if lean > 1 then 1 / lean else 1
	local base = head.Position + Vector3.new(0, head.Size.Y / 2 + 0.1, 0)
	cake.view:pose(base, cake.wobble.x * show, cake.wobble.z * show)

	if player == localPlayer and state == "Running" then
		updateLocal(cake, feel)
	end
end

RunService.RenderStepped:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	moveProps(now)
	for _, player in Players:GetPlayers() do
		updateCake(player, now, dt)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local cake = cakes[player]
	if cake then
		cake.view:destroy()
		cakes[player] = nil
	end
end)

resultEvent.OnClientEvent:Connect(function(coins: number, _layers: number)
	Hud.say(`DELIVERED! +{coins}`, 1.5)
	play(Config.Sounds.Finish)
end)

Hud.say("Don't drop the cake!", 4)
