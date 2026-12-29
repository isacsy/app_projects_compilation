--!strict
-- The cake's balance. Pure maths, no Roblox objects, so it can be tested alone.
--
-- The cake is a spring: speeding up, stopping or turning kicks it the opposite
-- way, then it swings back. Taller cakes lean further and swing for longer.
-- Moving toward the lean kicks it back upright, which is how players save it.

local Config = require("./Config")

local Wobble = {}

export type State = { x: number, z: number, vx: number, vz: number }
export type Feel = { swing: number, calm: number, impulse: number }

local STEP = 1 / 120

function Wobble.new(): State
	return { x = 0, z = 0, vx = 0, vz = 0 }
end

-- steady comes from the Steady hands upgrade: 1 = normal, lower = less wobble.
function Wobble.feel(layers: number, steady: number?): Feel
	local w = Config.Wobble
	local t = math.clamp((layers - 1) / (Config.MaxLayers - 1), 0, 1)
	local swing = w.SmallSwing + (w.TallSwing - w.SmallSwing) * t
	local calm = w.SmallCalm + (w.TallCalm - w.SmallCalm) * t
	local kick = w.SmallKick + (w.TallKick - w.SmallKick) * t
	-- Makes the biggest lean after one kick equal exactly kick * speed change.
	local undamp = math.exp(calm / math.sqrt(1 - calm * calm) * math.acos(calm))
	return { swing = swing, calm = calm, impulse = kick * swing * undamp * (steady or 1) }
end

-- dx, dz = how much the player's speed just changed, in studs per second.
function Wobble.kick(s: State, feel: Feel, dx: number, dz: number)
	s.vx -= dx * feel.impulse
	s.vz -= dz * feel.impulse
end

function Wobble.step(s: State, feel: Feel, dt: number)
	local left = math.min(dt, 0.1) -- a lag spike must not explode the cake
	while left > 1e-6 do
		local h = math.min(left, STEP)
		local k, c = feel.swing * feel.swing, 2 * feel.calm * feel.swing
		s.vx += (-k * s.x - c * s.vx) * h
		s.vz += (-k * s.z - c * s.vz) * h
		s.x += s.vx * h
		s.z += s.vz * h
		left -= h
	end
end

-- 1 or more means the cake has tipped over.
function Wobble.lean(s: State): number
	return math.sqrt(s.x * s.x + s.z * s.z)
end

-- How big the swinging is right now, even while passing through the middle.
function Wobble.danger(s: State, feel: Feel): number
	local ex, ez = s.vx / feel.swing, s.vz / feel.swing
	return math.sqrt(s.x * s.x + s.z * s.z + ex * ex + ez * ez)
end

return Wobble
