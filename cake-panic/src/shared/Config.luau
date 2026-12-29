--!strict
-- Every number you may want to tune lives here.
-- Change one number at a time, press Play, and feel the difference.

local Config = {
	MaxLayers = 10,

	-- In the shop
	TakeSeconds = 0.15, -- time to take one cake off a tray
	SellSeconds = 0.12, -- time to sell one cake
	SplatSeconds = 0.9, -- pause after a splat before you can take cakes again
	BuySeconds = 0.5, -- stand on a pad this long to buy
	BuyAgainSeconds = 0.35, -- keep standing to buy the next level
	DeliverySeconds = 1, -- stand on the delivery pad this long to start
	BranchSeconds = 3, -- stand on the branch pad this long (it resets upgrades)

	-- On the special delivery course
	DeliveryCooldown = 45,
	ReturnSeconds = 1.6, -- pause before going back to the shop
	FallY = -12, -- falling below this height counts as a splat
	PickupRadius = 4,

	SaveEverySeconds = 120,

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
		Cash = "",
		Finish = "",
	},
}

return Config
