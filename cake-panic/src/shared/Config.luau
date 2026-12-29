--!strict
-- Every number you may want to tune lives here.
-- Change one number at a time, press Play, and feel the difference.

local Config = {
	WalkSpeed = 16,
	MaxLayers = 10,

	-- Coins for delivering n layers = CoinStep * (1 + 2 + ... + n).
	-- 1 layer = 5, 5 layers = 75, 10 layers = 275.
	CoinStep = 5,

	SplatSeconds = 1.1, -- pause after a splat before the next run
	FinishSeconds = 1.6, -- pause after a delivery before the next run
	FallY = -12, -- falling below this height counts as a splat
	PickupRadius = 4,

	-- How the cake feels. "Small" is a 1-layer cake, "Tall" is a full one.
	Wobble = {
		-- Swing speed. Lower = slower, heavier swings.
		SmallSwing = 7,
		TallSwing = 3.2,
		-- How fast the swinging dies down. Lower = wobbles for longer.
		SmallCalm = 0.35,
		TallCalm = 0.12,
		-- How far the cake leans for each stud/second of sudden speed change.
		-- A lean of 1 means it tips over.
		SmallKick = 0.011,
		TallKick = 0.037, -- 0.039 made a full cake close to impossible in testing
	},

	-- Getting hit by an obstacle counts as this much sudden speed change.
	HitKick = 45,
	HitCooldown = 0.8,
	-- Share of falling speed that becomes a kick when you land a jump.
	LandingKick = 0.25,

	-- Paste sound ids here later, like "rbxassetid://123456". Empty = silent.
	Sounds = {
		Pickup = "",
		Splat = "",
		Finish = "",
	},
}

function Config.payout(layers: number): number
	return Config.CoinStep * layers * (layers + 1) / 2
end

return Config
