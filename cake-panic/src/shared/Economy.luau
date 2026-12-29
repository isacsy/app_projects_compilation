--!strict
-- All the money rules: prices, upgrades and new branches.
-- Pure maths, so tests/run.luau can play through hours of it in a second.

local Economy = {}

export type Levels = { [string]: number }
export type Upgrade = { title: string, base: number, growth: number, max: number }

-- Each level costs "growth" times more than the one before.
Economy.Upgrades = {
	Price = { title = "Tastier cakes", base = 25, growth = 1.62, max = 40 },
	Oven = { title = "New oven", base = 60, growth = 5, max = 5 },
	Bake = { title = "Faster baking", base = 40, growth = 1.9, max = 12 },
	Carry = { title = "Carry more", base = 50, growth = 2.6, max = 6 },
	Steady = { title = "Steady hands", base = 80, growth = 3, max = 5 },
	Shoes = { title = "Faster shoes", base = 100, growth = 3.2, max = 5 },
	Helper = { title = "Helper robot", base = 250, growth = 3.4, max = 8 },
} :: { [string]: Upgrade }

Economy.Order = { "Price", "Oven", "Bake", "Carry", "Steady", "Shoes", "Helper" }

Economy.TrayLimit = 8 -- an oven stops baking when its tray is full
Economy.TipShare = 0.25 -- bonus for finishing a customer's whole order
Economy.VipPay = 3 -- gold customers pay this many times more
Economy.VipChance = 1 / 12

function Economy.newLevels(): Levels
	local levels: Levels = {}
	for _, name in Economy.Order do
		levels[name] = 0
	end
	return levels
end

-- Returns nil when the upgrade is already at its highest level.
function Economy.cost(name: string, level: number): number?
	local u = Economy.Upgrades[name]
	if level >= u.max then
		return nil
	end
	return math.floor(u.base * u.growth ^ level + 0.5)
end

-- Every new branch doubles what cakes sell for, forever.
function Economy.price(levels: Levels, branches: number): number
	return math.floor(5 * 1.3 ^ levels.Price * 2 ^ branches + 0.5)
end

function Economy.branchCost(branches: number): number
	return 250_000 * 8 ^ branches
end

function Economy.ovens(levels: Levels): number
	return 1 + levels.Oven
end

function Economy.bakeSeconds(levels: Levels): number
	return 2.2 * 0.9 ^ levels.Bake
end

function Economy.carry(levels: Levels): number
	return 4 + levels.Carry
end

-- Multiplies every wobble. Lower is steadier.
function Economy.wobble(levels: Levels): number
	return 1 - 0.07 * levels.Steady
end

function Economy.walkSpeed(levels: Levels): number
	return 16 + 1.2 * levels.Shoes
end

-- Cakes per second that robots carry and sell on their own.
function Economy.helperRate(levels: Levels): number
	return 0.25 * levels.Helper
end

-- Special delivery reward: taller cakes pay much more.
function Economy.delivery(layers: number, price: number): number
	return price * 3 * layers * (layers + 1) / 2
end

-- 1234567 -> "1.23M"
function Economy.format(n: number): string
	local units = { "", "K", "M", "B", "T", "Qa", "Qi" }
	local i = 1
	while n >= 1000 and i < #units do
		n /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(math.floor(n))
	end
	return string.format(if n < 10 then "%.2f%s" elseif n < 100 then "%.1f%s" else "%.0f%s", n, units[i])
end

return Economy
