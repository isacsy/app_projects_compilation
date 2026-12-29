--!strict
-- Draws one player's cake. Every device draws every cake itself, so the wobble
-- is smooth and nothing heavy is sent over the network.

local Debris = game:GetService("Debris")

local CakeView = {}
CakeView.__index = CakeView

local LAYER_HEIGHT = 1.1
local MAX_BEND = math.rad(55) -- how far the top bends at the moment it tips

local FLAVOURS = {
	Color3.fromRGB(255, 150, 180), -- strawberry
	Color3.fromRGB(255, 240, 200), -- vanilla
	Color3.fromRGB(130, 85, 65), -- chocolate
	Color3.fromRGB(160, 230, 200), -- mint
	Color3.fromRGB(150, 160, 240), -- blueberry
	Color3.fromRGB(255, 225, 110), -- lemon
}
local ICING = Color3.fromRGB(255, 250, 250)
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- Roblox cylinders lie on their side

type Piece = { sponge: Part, icing: Part }
type Fields = { folder: Folder, pieces: { Piece }, cherry: Part }
export type CakeView = typeof(setmetatable({} :: Fields, CakeView))

function CakeView.flavour(i: number): Color3
	return FLAVOURS[(i - 1) % #FLAVOURS + 1]
end

function CakeView.makePart(shape: Enum.PartType, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Parent = parent
	return p
end

function CakeView.new(): CakeView
	local folder = Instance.new("Folder")
	folder.Name = "Cake"
	folder.Parent = workspace
	local cherry = CakeView.makePart(Enum.PartType.Ball, Vector3.one * 0.9, Color3.fromRGB(225, 40, 60), folder)
	return setmetatable({ folder = folder, pieces = {}, cherry = cherry }, CakeView)
end

function CakeView.setLayers(self: CakeView, layers: number)
	while #self.pieces > layers do
		local piece = table.remove(self.pieces) :: Piece
		piece.sponge:Destroy()
		piece.icing:Destroy()
	end
	while #self.pieces < layers do
		local i = #self.pieces + 1
		local width = math.max(4.2 - i * 0.18, 2.4)
		table.insert(self.pieces, {
			sponge = CakeView.makePart(
				Enum.PartType.Cylinder,
				Vector3.new(LAYER_HEIGHT, width, width),
				CakeView.flavour(i),
				self.folder
			),
			icing = CakeView.makePart(
				Enum.PartType.Cylinder,
				Vector3.new(0.3, width + 0.25, width + 0.25),
				ICING,
				self.folder
			),
		})
	end
	self.cherry.Transparency = if layers > 0 then 0 else 1
end

-- base = top of the head. leanX and leanZ are world directions, 1 = tipping.
function CakeView.pose(self: CakeView, base: Vector3, leanX: number, leanZ: number)
	local count = #self.pieces
	local lean = Vector3.new(leanX, 0, leanZ)
	local bend = CFrame.identity
	if lean.Magnitude > 0.001 and count > 0 then
		-- Each layer tilts a bit more than the one below, so the tower curves.
		bend = CFrame.fromAxisAngle(Vector3.yAxis:Cross(lean.Unit), lean.Magnitude * MAX_BEND / count)
	end
	local cf = CFrame.new(base)
	for _, piece in self.pieces do
		cf = cf * bend
		piece.sponge.CFrame = cf * CFrame.new(0, LAYER_HEIGHT / 2, 0) * UPRIGHT
		cf = cf * CFrame.new(0, LAYER_HEIGHT, 0)
		piece.icing.CFrame = cf * UPRIGHT
	end
	self.cherry.CFrame = cf * CFrame.new(0, 0.5, 0)
end

-- Throws the whole cake in the air and leaves the view empty.
function CakeView.splat(self: CakeView, direction: Vector3)
	if #self.pieces == 0 then
		return
	end
	local mess = Instance.new("Folder")
	mess.Name = "Splat"
	mess.Parent = workspace

	local function throw(p: Part, power: number)
		p.Parent = mess
		p.Anchored = false
		p.CanCollide = true
		p.AssemblyLinearVelocity = direction * power
			+ Vector3.new(math.random(-12, 12), math.random(12, 32), math.random(-12, 12))
		p.AssemblyAngularVelocity = Vector3.new(math.random(-9, 9), math.random(-9, 9), math.random(-9, 9))
	end

	for i, piece in self.pieces do
		for _ = 1, 3 do
			local blob =
				CakeView.makePart(Enum.PartType.Ball, Vector3.one * (math.random(5, 11) / 10), CakeView.flavour(i), mess)
			blob.CFrame = piece.sponge.CFrame
			throw(blob, 10)
		end
		throw(piece.sponge, 6 + i * 2)
		piece.icing:Destroy()
	end
	table.clear(self.pieces)
	self.cherry.Transparency = 1
	Debris:AddItem(mess, 2.5)
end

function CakeView.destroy(self: CakeView)
	self.folder:Destroy()
end

return CakeView
