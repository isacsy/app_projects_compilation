--!strict
-- The on-screen text and the wobble bar.

local Players = game:GetService("Players")

local Hud = {}

local gui = Instance.new("ScreenGui")
gui.Name = "CakeHud"
gui.ResetOnSpawn = false

local function label(name: string, y: number, height: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.fromScale(0.5, y)
	l.Size = UDim2.fromScale(0.8, height)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Text = ""
	l.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(110, 50, 80)
	stroke.Parent = l
	return l
end

local value = label("Value", 0.02, 0.06)
local message = label("Message", 0.17, 0.1)

local bar = Instance.new("Frame")
bar.Name = "Wobble"
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.fromScale(0.5, 0.1)
bar.Size = UDim2.fromScale(0.3, 0.03)
bar.BackgroundColor3 = Color3.fromRGB(110, 50, 80)
bar.BorderSizePixel = 0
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

function Hud.setCake(layers: number, coins: number)
	value.Text = `{layers} {if layers == 1 then "layer" else "layers"} = {coins} coins`
end

function Hud.setDanger(danger: number)
	local d = math.clamp(danger, 0, 1)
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

return Hud
