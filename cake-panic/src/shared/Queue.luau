--!strict
-- The line of customers. Pure logic, tested in tests/run.luau.

local Economy = require("./Economy")

local Queue = {}

export type Customer = { left: number, size: number, vip: boolean }
export type Queue = { served: number, line: { Customer } }

local function newCustomer(carry: number): Customer
	local size = math.random(1, math.max(3, carry))
	return { left = size, size = size, vip = math.random() < Economy.VipChance }
end

function Queue.new(carry: number, length: number): Queue
	local line = {}
	for _ = 1, length do
		table.insert(line, newCustomer(carry))
	end
	return { served = 0, line = line }
end

-- Sells one cake to the first customer. Returns the cash earned and whether
-- that finished their order.
function Queue.sellOne(q: Queue, price: number, carry: number): (number, boolean)
	local customer = q.line[1]
	local unit = if customer.vip then price * Economy.VipPay else price
	customer.left -= 1
	if customer.left > 0 then
		return unit, false
	end
	table.remove(q.line, 1)
	table.insert(q.line, newCustomer(carry))
	q.served += 1
	return unit + math.floor(unit * customer.size * Economy.TipShare + 0.5), true
end

-- Packs the line into short text, so every device can draw it.
-- Example: "12|3,5v,1" = 12 served so far, then orders of 3, 5 (gold) and 1.
function Queue.encode(q: Queue): string
	local parts = {}
	for _, customer in q.line do
		table.insert(parts, customer.left .. (if customer.vip then "v" else ""))
	end
	return q.served .. "|" .. table.concat(parts, ",")
end

function Queue.decode(text: string): (number, { { left: number, vip: boolean } })
	local halves = string.split(text, "|")
	local line = {}
	for _, item in string.split(halves[2] or "", ",") do
		local left = tonumber((string.gsub(item, "v", "")))
		if left then
			table.insert(line, { left = left, vip = string.find(item, "v") ~= nil })
		end
	end
	return tonumber(halves[1]) or 0, line
end

return Queue
