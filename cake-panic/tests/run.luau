--!strict
-- Checks the maths without opening Roblox Studio.
-- Run from the cake-panic folder with:  lune run tests/run.luau

local Config = require("../src/shared/Config")
local Course = require("../src/shared/Course")
local Economy = require("../src/shared/Economy")
local Queue = require("../src/shared/Queue")
local Wobble = require("../src/shared/Wobble")

-- Shop.luau uses Roblox's Vector3 and Color3, so load it with stand-ins.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Shop = luau.load(fs.readFile("src/shared/Shop.luau"), {
	environment = { Vector3 = roblox.Vector3, Color3 = roblox.Color3 },
})()

local function check(name: string, ok: boolean, detail: any?)
	if not ok then
		error(`FAIL {name} {if detail ~= nil then tostring(detail) else ""}`)
	end
	print(`ok   {name} {if detail ~= nil then `({detail})` else ""}`)
end

local function round(n: number): number
	return math.floor(n * 100 + 0.5) / 100
end

-- Biggest lean after one sudden speed change.
local function peak(layers: number, change: number, fps: number): number
	local s, feel, top = Wobble.new(), Wobble.feel(layers), 0
	Wobble.kick(s, feel, change, 0)
	for _ = 1, fps * 5 do
		Wobble.step(s, feel, 1 / fps)
		top = math.max(top, Wobble.lean(s))
	end
	return top
end

check("a small cake survives a full reverse", peak(1, 32, 60) < 0.5, round(peak(1, 32, 60)))
check("a tall cake survives setting off", peak(10, 16, 60) < 0.7, round(peak(10, 16, 60)))
check("a tall cake tips on a full reverse", peak(10, 32, 60) > 1, round(peak(10, 32, 60)))
check("a small cake survives a bonk", peak(1, Config.HitKick, 60) < 1, round(peak(1, Config.HitKick, 60)))
check("a tall cake tips on a bonk", peak(8, Config.HitKick, 60) > 1, round(peak(8, Config.HitKick, 60)))
check("same feel at 30 and 144 fps", math.abs(peak(10, 16, 30) - peak(10, 16, 144)) < 0.03)

do -- moving toward the lean must help, moving away must hurt
	local feel = Wobble.feel(8)
	local function leanAfter(dx: number): number
		local s = Wobble.new()
		s.x = 0.8
		Wobble.kick(s, feel, dx, 0)
		local top = 0
		for _ = 1, 20 do
			Wobble.step(s, feel, 1 / 60)
			top = math.max(top, Wobble.lean(s))
		end
		return top
	end
	check("running toward the lean saves it", leanAfter(12) <= 0.8 and leanAfter(-12) > 0.9)
end

do -- a lag spike must not break it
	local s, feel = Wobble.new(), Wobble.feel(10)
	Wobble.kick(s, feel, 16, 0)
	Wobble.step(s, feel, 30)
	check("lag spike is safe", Wobble.lean(s) < 1)
end

local function onFloor(x: number, d: number): boolean
	for _, f in Course.Floors do
		if d >= f.from and d <= f.to and math.abs(x - f.x) <= f.width / 2 then
			return true
		end
	end
	return false
end

check("a full cake is possible", #Course.Pickups + 1 == Config.MaxLayers)
for i, p in Course.Pickups do
	check(`pickup {i} is above a floor`, onFloor(p.x, p.d))
	for _, w in Course.Walls do
		local inWall = math.abs(p.d - w.d) < 2 and p.x > w.from - 1 and p.x < w.to + 1
		check(`pickup {i} is not inside a wall`, not inWall)
	end
end

do -- gaps in the middle path must be jumpable (a default jump covers about 8)
	local gap, widest = 0, 0
	for d = 0, Course.FinishD do
		gap = if onFloor(0, d) then 0 else gap + 1
		widest = math.max(widest, gap)
	end
	check("gaps are jumpable", widest <= 6, widest)
end

do -- every obstacle must hit someone, and must leave a way past
	for i, s in Course.Spinners do
		local blocked = 0
		for t = 0, 599 do
			if Course.hit(s.x + 5, s.d, 3, t / 60) then
				blocked += 1
			end
		end
		check(`spinner {i} blocks sometimes, not always`, blocked > 0 and blocked < 400, blocked)
	end
	for i, s in Course.Sliders do
		local blocked = 0
		for t = 0, 599 do
			if Course.hit(0, s.d, 3, t / 60) then
				blocked += 1
			end
		end
		check(`slider {i} blocks sometimes, not always`, blocked > 0 and blocked < 400, blocked)
	end
	local s = Course.Sliders[1]
	check("jumping clears an obstacle", Course.hit(Course.sliderX(s, 0), s.d, 8, 0) == nil)
	check("standing in one gets hit", Course.hit(Course.sliderX(s, 0), s.d, 3, 0) ~= nil)
end

---------------------------------------------------------------- the shop

check("money looks right", Economy.format(950) == "950" and Economy.format(1234567) == "1.23M")
check("taller deliveries pay more per layer", Economy.delivery(10, 5) / 10 > Economy.delivery(3, 5) / 3)

do -- every upgrade gets dearer and then stops
	local good = true
	for _, name in Economy.Order do
		for level = 1, Economy.Upgrades[name].max - 1 do
			good = good and (Economy.cost(name, level) :: number) > (Economy.cost(name, level - 1) :: number)
		end
		good = good and Economy.cost(name, Economy.Upgrades[name].max) == nil and Shop.Pads[name] ~= nil
	end
	check("upgrade prices rise, stop at max and have a pad", good)
	check("carry never passes the cake limit", 4 + Economy.Upgrades.Carry.max <= Config.MaxLayers)
	check("every oven has a place", 1 + Economy.Upgrades.Oven.max == #Shop.OvenX)
end

do -- the queue pays for every cake and never runs dry
	local q = Queue.new(4, 3)
	local finished, paid = 0, 0
	for _ = 1, 500 do
		local cash, done = Queue.sellOne(q, 10, 4)
		paid += cash
		finished += if done then 1 else 0
		assert(#q.line == 3 and q.line[1].left > 0)
	end
	local served, line = Queue.decode(Queue.encode(q))
	check("customers pay and keep coming", paid >= 5000 and served == finished and #line == 3)
	check("order text survives the trip", line[1].left == q.line[1].left and line[2].vip == q.line[2].vip)
end

do -- standing somewhere must only ever do one thing
	local clash = ""
	for x = -32, 32 do
		for z = -28, 28 do
			local uses = 0
			if Shop.padAt(x, z) then
				uses += 1
			end
			if Shop.atCounter(x, z) then
				uses += 1
			end
			for _, ox in Shop.OvenX do
				if (x - ox) ^ 2 + (z - Shop.TrayZ) ^ 2 < Shop.TakeReach ^ 2 then
					uses += 1
					break
				end
			end
			if uses > 1 then
				clash = `{x},{z}`
			end
		end
	end
	check("pads, ovens and counter do not overlap", clash == "", clash)
end

do -- a good player buying the best upgrade each time, through three branches
	local function income(levels: Economy.Levels, branches: number): number
		local carry = Economy.carry(levels)
		local trip = 60 / Economy.walkSpeed(levels) + carry * 0.27 + 1.5
		local baked = Economy.ovens(levels) / Economy.bakeSeconds(levels)
		local robots = math.min(Economy.helperRate(levels), baked)
		return (robots + math.min(carry / trip, baked - robots)) * Economy.price(levels, branches)
	end
	for branches = 0, 2 do
		local levels = Economy.newLevels()
		local seconds, cash, bought, slowest = 0, 0, 0, 0
		while true do
			local rate = income(levels, branches)
			local pick, pickCost, best = "", 0, math.huge
			for _, name in Economy.Order do
				local cost = Economy.cost(name, levels[name])
				if cost then
					levels[name] += 1
					local payback = cost / math.max(income(levels, branches) - rate, rate * 0.004)
					levels[name] -= 1
					if payback < best then
						pick, pickCost, best = name, cost, payback
					end
				end
			end
			local branchCost = Economy.branchCost(branches)
			if pickCost > branchCost or branchCost / rate < 240 then
				seconds += math.max(0, branchCost - cash) / rate
				break
			end
			local wait = math.max(0, pickCost - cash) / rate + 2
			seconds += wait
			slowest = math.max(slowest, wait)
			cash += wait * rate - pickCost
			levels[pick] += 1
			bought += 1
		end
		local minutes = seconds / 60
		check(`branch {branches + 1} pacing`, minutes > 10 and minutes < 45 and slowest < 150,
			`{round(minutes)} min, {bought} upgrades, longest wait {math.floor(slowest)}s`)
	end
end

print("\nAll checks passed.")
