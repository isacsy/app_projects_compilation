--!strict
-- The on-screen text: cash, hint, wobble bar and big messages.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Economy = require(ReplicatedStorage.Shared.Economy)

local Hud = {}

local gui = Instance.new("ScreenGui")
gui.Name = "CakeHud"
gui.ResetOnSpawn = false

local function label(name: string, y: number, height: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.5, y)
	l.Size = UDim2.fromScale(0.7, height)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = ""
	l.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(110, 50, 80)
	stroke.Parent = l
	return l
end

local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(150, 240, 150)
local cash = label("Cash", 0.01, 0.075, GREEN)
local hint = label("Hint", 0.09, 0.04, WHITE)
local message = label("Message", 0.18, 0.09, WHITE)
local gain = label("Gain", 0.28, 0.06, GREEN)

local bar = Instance.new("Frame")
bar.Name = "Wobble"
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.fromScale(0.5, 0.14)
bar.Size = UDim2.fromScale(0.3, 0.025)
bar.BackgroundColor3 = Color3.fromRGB(110, 50, 80)
bar.BorderSizePixel = 0
bar.Visible = false
bar.Parent = gui

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BorderSizePixel = 0
fill.Parent = bar

for _, frame in { bar, fill } do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local SAFE = Color3.fromRGB(120, 220, 150)
local PANIC = Color3.fromRGB(255, 70, 80)

function Hud.setCash(amount: number)
	cash.Text = "$" .. Economy.format(amount)
end

function Hud.setHint(text: string)
	hint.Text = text
end

-- nil hides the bar, for when no cake is being carried.
function Hud.setDanger(danger: number?)
	bar.Visible = danger ~= nil
	local d = math.clamp(danger or 0, 0, 1)
	fill.Size = UDim2.fromScale(d, 1)
	fill.BackgroundColor3 = SAFE:Lerp(PANIC, d)
end

local messageId = 0
function Hud.say(text: string, seconds: number)
	messageId += 1
	local id = messageId
	message.Text = text
	task.delay(seconds, function()
		if messageId == id then
			message.Text = ""
		end
	end)
end

-- Quick sales add up into one growing number.
local gainId, gainTotal = 0, 0
function Hud.gain(amount: number)
	gainId += 1
	local id = gainId
	gainTotal += amount
	gain.Text = "+$" .. Economy.format(gainTotal)
	task.delay(0.9, function()
		if gainId == id then
			gainTotal = 0
			gain.Text = ""
		end
	end)
end

return Hud
