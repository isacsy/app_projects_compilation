--!strict
-- Draws the moving pieces of the delivery course.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Course = require(ReplicatedStorage.Shared.Course)
local CakeView = require(script.Parent.CakeView)

local CourseView = {}

local folder = Instance.new("Folder")
folder.Name = "MovingPieces"
folder.Parent = workspace

local candyRed = Color3.fromRGB(235, 80, 100)
local cookie = Color3.fromRGB(200, 140, 85)
local beamHeight = Course.ObstacleTop - 1

local spinners: { Part } = {}
for i, s in Course.Spinners do
	local size = Vector3.new(s.length, beamHeight, Course.SpinnerThickness)
	spinners[i] = CakeView.makePart(Enum.PartType.Block, size, candyRed, folder)
end

local sliders: { Part } = {}
for i, s in Course.Sliders do
	local size = Vector3.new(s.width, Course.ObstacleTop, Course.SliderDepth)
	sliders[i] = CakeView.makePart(Enum.PartType.Block, size, cookie, folder)
end

local pickups: { Part } = {}
for i in Course.Pickups do
	local size = Vector3.new(1.1, 3.4, 3.4)
	pickups[i] = CakeView.makePart(Enum.PartType.Cylinder, size, CakeView.flavour(i + 1), folder)
end

function CourseView.update(now: number)
	for i, s in Course.Spinners do
		-- World Z is -d, so turning by +angle here matches Course.hit.
		spinners[i].CFrame = CFrame.new(s.x, 1 + beamHeight / 2, -s.d)
			* CFrame.Angles(0, Course.spinnerAngle(s, now), 0)
	end
	for i, s in Course.Sliders do
		sliders[i].CFrame = CFrame.new(Course.sliderX(s, now), Course.ObstacleTop / 2, -s.d)
	end
	local taken = Players.LocalPlayer:GetAttribute("Taken") :: number? or 0
	for i, p in Course.Pickups do
		local gone = bit32.band(taken, bit32.lshift(1, i - 1)) ~= 0
		pickups[i].Transparency = if gone then 1 else 0
		local bob = 3 + math.sin(now * 3 + i) * 0.5
		pickups[i].CFrame = CFrame.new(p.x, bob, -p.d) * CFrame.Angles(0, (now * 2) % (2 * math.pi), math.rad(75))
	end
end

return CourseView
