--!strict
-- Draws what moves inside one shop: cakes on trays, customers and robots.
-- The server only sends short texts ("Stock" and "Queue"), so this stays light.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Queue = require(ReplicatedStorage.Shared.Queue)
local Shop = require(ReplicatedStorage.Shared.Shop)
local CakeView = require(script.Parent.CakeView)

local ShopView = {}
ShopView.__index = ShopView

local SHIRTS = {
	Color3.fromRGB(120, 170, 240),
	Color3.fromRGB(245, 140, 110),
	Color3.fromRGB(130, 205, 140),
	Color3.fromRGB(190, 140, 230),
	Color3.fromRGB(250, 160, 200),
}
local SKINS = { Color3.fromRGB(255, 220, 190), Color3.fromRGB(205, 150, 110), Color3.fromRGB(125, 85, 60) }
local GOLD = Color3.fromRGB(255, 205, 60)

type Customer = { body: Part, head: Part, text: TextLabel, at: Vector3 }
type Robot = { body: Part, cake: Part }
type Fields = {
	origin: Vector3,
	folder: Folder,
	trays: { CakeView.CakeView },
	stockText: string,
	queueText: string,
	served: number,
	customers: { [number]: Customer },
	robots: { Robot },
}
export type ShopView = typeof(setmetatable({} :: Fields, ShopView))

function ShopView.new(slot: number): ShopView
	local folder = Instance.new("Folder")
	folder.Name = "ShopMovers" .. slot
	folder.Parent = workspace
	return setmetatable({
		origin = Shop.origin(slot),
		folder = folder,
		trays = {},
		stockText = "",
		queueText = "",
		served = 0,
		customers = {},
		robots = {},
	}, ShopView)
end

local function newCustomer(self: ShopView, id: number, vip: boolean): Customer
	local shirt = if vip then GOLD else SHIRTS[id % #SHIRTS + 1]
	local body = CakeView.makePart(Enum.PartType.Block, Vector3.new(2.4, 3.6, 1.6), shirt, self.folder)
	local head = CakeView.makePart(Enum.PartType.Ball, Vector3.one * 2, SKINS[id % #SKINS + 1], self.folder)
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromScale(4, 2.2)
	board.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	board.MaxDistance = 90
	board.Parent = head
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = if vip then GOLD else Color3.new(1, 1, 1)
	text.Parent = board
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(90, 40, 70)
	stroke.Parent = text
	-- New customers walk in from the street.
	return { body = body, head = head, text = text, at = self.origin + Vector3.new(0, 0, 42) }
end

local function removeCustomer(self: ShopView, id: number)
	local customer = self.customers[id]
	if customer then
		customer.body:Destroy()
		customer.head:Destroy()
		self.customers[id] = nil
	end
end

local function readStock(self: ShopView, text: string)
	self.stockText = text
	local counts = string.split(text, ",")
	while #self.trays > #counts do
		(table.remove(self.trays) :: CakeView.CakeView):destroy()
	end
	for i, count in counts do
		if not self.trays[i] then
			self.trays[i] = CakeView.new()
		end
		self.trays[i]:setLayers(tonumber(count) or 0)
		self.trays[i]:pose(self.origin + Vector3.new(Shop.OvenX[i], 1.5, Shop.TrayZ), 0, 0)
	end
end

local function readQueue(self: ShopView, text: string)
	self.queueText = text
	local served, line = Queue.decode(text)
	if served < self.served then -- a new branch opened, so the line restarted
		for id in table.clone(self.customers) do
			removeCustomer(self, id)
		end
	end
	self.served = served
	for id in table.clone(self.customers) do
		if id <= served then
			removeCustomer(self, id)
		end
	end
	for place, order in line do
		local id = served + place
		local customer = self.customers[id]
		if not customer then
			customer = newCustomer(self, id, order.vip)
			self.customers[id] = customer
		end
		customer.text.Text = if order.vip then `VIP x{order.left}` else `x{order.left}`
	end
end

function ShopView.update(self: ShopView, player: Player, now: number, dt: number)
	local stock = player:GetAttribute("Stock") :: string?
	if stock and stock ~= self.stockText then
		readStock(self, stock)
	end
	local queue = player:GetAttribute("Queue") :: string?
	if queue and queue ~= self.queueText then
		readQueue(self, queue)
	end

	local follow = 1 - math.exp(-6 * dt)
	for id, customer in self.customers do
		local goal = self.origin + Vector3.new(0, 0, Shop.CustomerZ[id - self.served] or 42)
		customer.at = customer.at:Lerp(goal, follow)
		local walking = (goal - customer.at).Magnitude > 0.3
		local hop = if walking then math.abs(math.sin(now * 12 + id)) * 0.6 else 0
		customer.body.CFrame = CFrame.new(customer.at + Vector3.new(0, 1.8 + hop, 0))
		customer.head.CFrame = CFrame.new(customer.at + Vector3.new(0, 4.5 + hop, 0))
	end

	local helpers = player:GetAttribute("Helpers") :: number? or 0
	while #self.robots > helpers do
		local robot = table.remove(self.robots) :: Robot
		robot.body:Destroy()
		robot.cake:Destroy()
	end
	while #self.robots < helpers do
		local grey = Color3.fromRGB(170, 200, 225)
		table.insert(self.robots, {
			body = CakeView.makePart(Enum.PartType.Block, Vector3.new(1.8, 2, 1.8), grey, self.folder),
			cake = CakeView.makePart(
				Enum.PartType.Cylinder,
				Vector3.new(0.9, 2, 2),
				CakeView.flavour(#self.robots + 1),
				self.folder
			),
		})
	end
	for i, robot in self.robots do
		-- Drives between the ovens and the counter, carrying a cake one way.
		local phase = (now * 0.35 + i / #self.robots) % 1
		local toCounter = phase < 0.5
		local along = if toCounter then phase * 2 else 2 - phase * 2
		local x = (i - (#self.robots + 1) / 2) * 2.4
		local z = Shop.TrayZ + 3 + (Shop.CounterZ - 1.5 - Shop.TrayZ - 3) * along
		robot.body.CFrame = CFrame.new(self.origin + Vector3.new(x, 1, z))
		robot.cake.CFrame = CFrame.new(self.origin + Vector3.new(x, 2.5, z)) * CFrame.Angles(0, 0, math.pi / 2)
		robot.cake.Transparency = if toCounter then 0 else 1
	end
end

function ShopView.destroy(self: ShopView)
	for _, tray in self.trays do
		tray:destroy()
	end
	self.folder:Destroy()
end

return ShopView
