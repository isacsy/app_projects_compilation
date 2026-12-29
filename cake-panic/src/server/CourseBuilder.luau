--!strict
-- Builds the parts of the course that never move: floors, walls, start, finish.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Course = require(ReplicatedStorage.Shared.Course)

local COLORS = {
	Color3.fromRGB(255, 209, 220), -- strawberry milk
	Color3.fromRGB(190, 235, 215), -- mint
	Color3.fromRGB(255, 236, 170), -- custard
	Color3.fromRGB(214, 200, 245), -- taro
	Color3.fromRGB(255, 214, 170), -- peach
}

local CourseBuilder = {}

function CourseBuilder.build()
	local folder = Instance.new("Folder")
	folder.Name = "Course"

	local function part(name: string, size: Vector3, position: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = position
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.Parent = folder
		return p
	end

	for _, f in Course.Floors do
		local length = f.to - f.from
		part("Floor", Vector3.new(f.width, 2, length), Vector3.new(f.x, -1, -(f.from + length / 2)), COLORS[f.color])
	end

	for _, w in Course.Walls do
		local width = w.to - w.from
		part(
			"Wall",
			Vector3.new(width, 8, Course.WallThickness),
			Vector3.new(w.from + width / 2, 4, -w.d),
			Color3.fromRGB(240, 130, 160)
		)
	end

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "Start"
	spawnPad.Size = Vector3.new(20, 0.4, 10)
	spawnPad.Position = Vector3.new(0, 0, -Course.StartD)
	spawnPad.Color = Color3.fromRGB(255, 255, 255)
	spawnPad.Material = Enum.Material.SmoothPlastic
	spawnPad.TopSurface = Enum.SurfaceType.Smooth
	spawnPad.Anchored = true
	spawnPad.Neutral = true
	spawnPad.Duration = 0 -- no spawn shield
	spawnPad.Parent = folder

	-- Finish arch and checkered line
	local gold = Color3.fromRGB(255, 200, 70)
	part("ArchLeft", Vector3.new(2, 22, 2), Vector3.new(-13, 11, -Course.FinishD), gold)
	part("ArchRight", Vector3.new(2, 22, 2), Vector3.new(13, 11, -Course.FinishD), gold)
	part("ArchTop", Vector3.new(28, 3, 2), Vector3.new(0, 23.5, -Course.FinishD), gold)
	for i = 0, 13 do
		local shade = if i % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(60, 50, 60)
		local tile = part("Line", Vector3.new(2, 0.1, 2), Vector3.new(-13 + i * 2, 0.05, -Course.FinishD), shade)
		tile.CanCollide = false
	end

	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(150, 140, 160)

	folder.Parent = workspace
end

return CourseBuilder
