--!strict
-- Where everything stands inside a shop, measured from the shop's centre.
-- Ovens are at the back (-Z), customers come to the front (+Z).

local Shop = {}

Shop.Width = 64
Shop.Depth = 56
Shop.Spacing = 70 -- distance between two neighbouring shops

Shop.OvenZ = -23
Shop.TrayZ = -18.5
Shop.OvenX = { 0, -10, 10, -20, 20, -28 } -- in the order they are unlocked
Shop.TakeReach = 5

Shop.CounterZ = 14
Shop.CounterWidth = 20
Shop.CustomerZ = { 18.5, 23, 27 } -- first, second and third in the queue
Shop.CustomersShown = 3

Shop.PadSize = 7
Shop.Pads = {
	Price = Vector3.new(-26, 0, -9),
	Oven = Vector3.new(-26, 0, 0),
	Bake = Vector3.new(-26, 0, 9),
	Carry = Vector3.new(-26, 0, 18),
	Steady = Vector3.new(26, 0, -9),
	Shoes = Vector3.new(26, 0, 0),
	Helper = Vector3.new(26, 0, 9),
	Branch = Vector3.new(26, 0, 18),
	Delivery = Vector3.new(-16, 0, 23),
} :: { [string]: Vector3 }

Shop.Spawn = Vector3.new(0, 4, -4)

-- Each branch looks different. After the last one the list starts again.
Shop.Themes = {
	{ name = "Pastel Street", floor = Color3.fromRGB(255, 225, 232), wall = Color3.fromRGB(240, 150, 175) },
	{ name = "Mint Beach", floor = Color3.fromRGB(205, 242, 226), wall = Color3.fromRGB(90, 190, 170) },
	{ name = "Honey Farm", floor = Color3.fromRGB(255, 236, 170), wall = Color3.fromRGB(230, 165, 60) },
	{ name = "Ice Town", floor = Color3.fromRGB(215, 235, 255), wall = Color3.fromRGB(110, 160, 230) },
	{ name = "Lava City", floor = Color3.fromRGB(90, 70, 80), wall = Color3.fromRGB(255, 100, 60) },
	{ name = "Moon Base", floor = Color3.fromRGB(190, 185, 215), wall = Color3.fromRGB(95, 80, 160) },
}

-- Shops sit in a row behind the delivery course: 1 in the middle, then
-- alternating right and left.
function Shop.origin(slot: number): Vector3
	local side = if slot % 2 == 0 then slot / 2 else -(slot - 1) / 2
	return Vector3.new(side * Shop.Spacing, 0, 90)
end

function Shop.theme(branches: number): { name: string, floor: Color3, wall: Color3 }
	return Shop.Themes[branches % #Shop.Themes + 1]
end

-- Which pad is this spot on? The point is measured from the shop's centre.
function Shop.padAt(x: number, z: number): string?
	for name, p in Shop.Pads do
		if math.abs(x - p.X) <= Shop.PadSize / 2 and math.abs(z - p.Z) <= Shop.PadSize / 2 then
			return name
		end
	end
	return nil
end

function Shop.atCounter(x: number, z: number): boolean
	return math.abs(x) <= Shop.CounterWidth / 2 + 1 and z >= Shop.CounterZ - 5.5 and z <= Shop.CounterZ
end

return Shop
