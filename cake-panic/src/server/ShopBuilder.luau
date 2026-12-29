--!strict
-- Builds one player's shop and keeps its signs up to date.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Economy = require(ReplicatedStorage.Shared.Economy)
local Shop = require(ReplicatedStorage.Shared.Shop)

local ShopBuilder = {}

export type Built = {
	folder: Folder,
	spawn: SpawnLocation,
	floor: Part,
	walls: { Part },
	ovens: { Part },
	sign: TextLabel,
	pads: { [string]: { part: Part, text: TextLabel } },
}

local WHITE = Color3.new(1, 1, 1)

local function makePart(folder: Folder, name: string, size: Vector3, position: Vector3, color: Color3): Part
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

local function makeLabel(on: BasePart, width: number, height: number, above: number): TextLabel
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromScale(width, height) -- scale here means studs
	board.StudsOffsetWorldSpace = Vector3.new(0, above, 0)
	board.MaxDistance = 90
	board.Parent = on
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = WHITE
	text.Parent = board
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(90, 40, 70)
	stroke.Parent = text
	return text
end

function ShopBuilder.build(slot: number): Built
	local origin = Shop.origin(slot)
	local folder = Instance.new("Folder")
	folder.Name = "Shop" .. slot
	local w, d = Shop.Width, Shop.Depth

	local floor = makePart(folder, "Floor", Vector3.new(w, 2, d), origin + Vector3.new(0, -1, 0), WHITE)
	-- The street joins neighbouring shops, so players can visit each other.
	local street = Color3.fromRGB(150, 145, 165)
	makePart(folder, "Street", Vector3.new(Shop.Spacing, 2, 16), origin + Vector3.new(0, -1, d / 2 + 8), street)

	local walls = {
		makePart(folder, "Back", Vector3.new(w, 12, 1), origin + Vector3.new(0, 6, -d / 2), WHITE),
		makePart(folder, "Left", Vector3.new(1, 5, d), origin + Vector3.new(-w / 2, 2.5, 0), WHITE),
		makePart(folder, "Right", Vector3.new(1, 5, d), origin + Vector3.new(w / 2, 2.5, 0), WHITE),
	}
	local sign = makeLabel(walls[1], 40, 6, 9)

	makePart(
		folder,
		"Counter",
		Vector3.new(Shop.CounterWidth, 3, 2),
		origin + Vector3.new(0, 1.5, Shop.CounterZ + 1),
		Color3.fromRGB(190, 130, 90)
	)

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "Spawn"
	spawnPad.Size = Vector3.new(6, 0.2, 6)
	spawnPad.Position = origin + Vector3.new(Shop.Spawn.X, 0, Shop.Spawn.Z)
	spawnPad.Transparency = 1
	spawnPad.CanCollide = false
	spawnPad.Anchored = true
	spawnPad.Neutral = true
	spawnPad.Duration = 0 -- no spawn shield
	spawnPad.Parent = folder

	local pads = {}
	for name, at in Shop.Pads do
		local size = Vector3.new(Shop.PadSize, 0.3, Shop.PadSize)
		local pad = makePart(folder, name, size, origin + at, WHITE)
		pad.CanCollide = false
		pads[name] = { part = pad, text = makeLabel(pad, 9, 3.4, 4.5) }
	end

	folder.Parent = workspace
	return {
		folder = folder,
		spawn = spawnPad,
		floor = floor,
		walls = walls,
		ovens = {},
		sign = sign,
		pads = pads,
	}
end

-- Call after anything is bought. Pads carry their price in a "Cost" attribute,
-- which the player's device uses to colour them green or grey.
function ShopBuilder.refresh(built: Built, slot: number, owner: string, levels: Economy.Levels, branches: number)
	local origin = Shop.origin(slot)
	local theme = Shop.theme(branches)
	built.floor.Color = theme.floor
	for _, wall in built.walls do
		wall.Color = theme.wall
	end
	built.sign.Text = `{owner}'s cakes: {theme.name}`

	for i = 1, Economy.ovens(levels) do
		if not built.ovens[i] then
			local at = origin + Vector3.new(Shop.OvenX[i], 0, Shop.OvenZ)
			local oven = makePart(built.folder, "OvenBody", Vector3.new(7, 7, 5), at + Vector3.new(0, 3.5, 0), theme.wall)
			makePart(
				built.folder,
				"OvenDoor",
				Vector3.new(4.5, 3, 0.4),
				at + Vector3.new(0, 4, 2.6),
				Color3.fromRGB(255, 170, 60)
			).Material = Enum.Material.Neon
			makePart(
				built.folder,
				"Tray",
				Vector3.new(4.5, 1.5, 2.5),
				at + Vector3.new(0, 0.75, Shop.TrayZ - Shop.OvenZ),
				Color3.fromRGB(225, 225, 235)
			)
			built.ovens[i] = oven
		end
	end

	for name, pad in built.pads do
		local cost: number?
		if name == "Branch" then
			cost = Economy.branchCost(branches)
			pad.text.Text = `New branch\n${Economy.format(cost :: number)}: earn 2x forever, upgrades restart`
		elseif name == "Delivery" then
			cost = 0
			pad.text.Text = "Special delivery\nBig pay, wild road!"
		else
			local level = levels[name]
			cost = Economy.cost(name, level)
			local title = Economy.Upgrades[name].title
			pad.text.Text = if cost then `{title} {level + 1}\n${Economy.format(cost)}` else `{title}\nMAX`
		end
		pad.part:SetAttribute("Cost", cost or -1)
	end
end

-- Ovens are rebuilt when a new branch opens with fewer of them.
-- (The upgrade pad is the part named "Oven", so it must not match here.)
function ShopBuilder.clearOvens(built: Built)
	for _, child in built.folder:GetChildren() do
		if child.Name == "OvenBody" or child.Name == "OvenDoor" or child.Name == "Tray" then
			child:Destroy()
		end
	end
	table.clear(built.ovens)
end

return ShopBuilder
