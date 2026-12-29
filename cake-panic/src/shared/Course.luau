--!strict
-- The course as plain data. "d" is distance from the start, "x" is left/right.
-- In the 3D world the course runs along -Z, so world Z = -d.

export type Floor = { from: number, to: number, x: number, width: number, color: number }
export type Wall = { d: number, from: number, to: number }
export type Spinner = { d: number, x: number, length: number, speed: number }
export type Slider = { d: number, reach: number, width: number, speed: number, phase: number }
export type Pickup = { d: number, x: number }

local Course = {}

Course.StartD = 10
Course.FinishD = 375

Course.Floors = {
	{ from = 0, to = 95, x = 0, width = 28, color = 1 }, -- start and zigzag walls
	{ from = 100, to = 165, x = 0, width = 24, color = 2 }, -- spinning candy canes
	{ from = 165, to = 225, x = 0, width = 6, color = 3 }, -- thin bridge
	{ from = 184, to = 198, x = 10, width = 7, color = 4 }, -- side island, right
	{ from = 184, to = 198, x = -10, width = 7, color = 4 }, -- side island, left
	{ from = 225, to = 290, x = 0, width = 24, color = 5 }, -- sliding cookies
	{ from = 295, to = 360, x = 0, width = 20, color = 2 }, -- finale
	{ from = 360, to = 400, x = 0, width = 28, color = 1 }, -- finish
} :: { Floor }

Course.WallThickness = 2
Course.Walls = {
	{ d = 40, from = -14, to = 4 },
	{ d = 60, from = -4, to = 14 },
	{ d = 80, from = -14, to = 4 },
} :: { Wall }

Course.SpinnerThickness = 2.5
Course.Spinners = {
	{ d = 118, x = 0, length = 18, speed = 1.4 },
	{ d = 146, x = 0, length = 18, speed = -1.8 },
	{ d = 318, x = 0, length = 15, speed = 2.3 },
} :: { Spinner }

Course.SliderDepth = 3
Course.Sliders = {
	{ d = 240, reach = 8, width = 6, speed = 1.4, phase = 0 },
	{ d = 256, reach = 8, width = 6, speed = 1.7, phase = 2 },
	{ d = 272, reach = 8, width = 6, speed = 2, phase = 4 },
	{ d = 346, reach = 6, width = 6, speed = 2.3, phase = 1 },
} :: { Slider }

-- Extra cake layers. The first is free, the rest sit in annoying places.
Course.Pickups = {
	{ d = 26, x = 0 },
	{ d = 50, x = -10 },
	{ d = 70, x = 10 },
	{ d = 132, x = 0 },
	{ d = 191, x = 10.5 },
	{ d = 191, x = -10.5 },
	{ d = 248, x = 9 },
	{ d = 264, x = -9 },
	{ d = 332, x = 7 },
} :: { Pickup }

-- Obstacles are low enough to jump over.
Course.ObstacleTop = 4
local STANDING_ROOT_Y = 3
local BODY = 1.2

function Course.spinnerAngle(s: Spinner, time: number): number
	return (s.speed * time) % (2 * math.pi)
end

function Course.sliderX(s: Slider, time: number): number
	return s.reach * math.sin(s.speed * time + s.phase)
end

-- If a player at (x, d) is touching an obstacle, returns the direction to push
-- them as (x, d). Returns nil when nothing is touching.
function Course.hit(x: number, d: number, rootY: number, time: number): (number?, number?)
	if rootY - STANDING_ROOT_Y > Course.ObstacleTop - 0.5 or rootY < 0 then
		return nil, nil
	end
	for _, s in Course.Spinners do
		local rx, rd = x - s.x, d - s.d
		local half = s.length / 2
		if rx * rx + rd * rd < (half + 3) ^ 2 then
			local a = Course.spinnerAngle(s, time)
			local ax, ad = math.cos(a), math.sin(a)
			local along = math.clamp(rx * ax + rd * ad, -half, half)
			local ox, od = rx - along * ax, rd - along * ad
			local dist = math.sqrt(ox * ox + od * od)
			if dist < Course.SpinnerThickness / 2 + BODY then
				if dist < 0.01 then
					return -ad, ax
				end
				return ox / dist, od / dist
			end
		end
	end
	for _, s in Course.Sliders do
		local rx, rd = x - Course.sliderX(s, time), d - s.d
		if math.abs(rx) < s.width / 2 + BODY and math.abs(rd) < Course.SliderDepth / 2 + BODY then
			-- Mostly push back toward the start, a little to the side.
			local side = if rx >= 0 then 0.6 else -0.6
			return side, -0.8
		end
	end
	return nil, nil
end

return Course
