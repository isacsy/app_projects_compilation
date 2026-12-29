--!strict
-- Checks the maths without opening Roblox Studio.
-- Run from the cake-panic folder with:  lune run tests/run.luau
-- (or with the plain Luau program:      luau tests/run.luau)

local Config = require("../src/shared/Config")
local Course = require("../src/shared/Course")
local Wobble = require("../src/shared/Wobble")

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

check("payout 1, 5, 10", Config.payout(1) == 5 and Config.payout(5) == 75 and Config.payout(10) == 275)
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

print("\nAll checks passed.")
