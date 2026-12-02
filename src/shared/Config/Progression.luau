--[[
	Tunables for fishing, the plot, rebirths and server luck events.
	Balance is a first pass - expect to tune these after playtesting.
]]

return {
	Fishing = {
		baseBiteTime = 4, -- seconds before a bite at ReelSpeed 0
		minBiteTime = 0.75,
		rouletteGrace = 8, -- extra seconds the server waits for the roulette animation
		decisionTimeout = 20, -- seconds to choose Keep/Sell before auto-resolving
		zoneMargin = 4, -- studs of leeway when checking the player is still on the dock

		-- Casting (2026-12-02, user: "change the button mash into a timed hold and release"): stepping
		-- onto the dock gets the rod ready by itself; hold the button and the meter rises, eases at the
		-- top and falls back if you keep holding; let go to cast at that power.
		-- distance = minCast + (reach - minCast) * power, and the distance picks the biome.
		riseTime = 1.1, -- seconds the meter takes from empty to full while held (then back down)
		minCast = 8, -- studs a power-0 cast still travels
		startReach = 110, -- Strength 0 reach (the first biome is 200 studs deep; was 40 of 80)
		reachInside = 1.5, -- studs into a biome a cast reaches the moment its Strength level is bought
		edgeMargin = 4, -- studs short of the end of the lane that max Strength reaches
		flightBase = 0.45, -- seconds the bobber flies for a minimum cast
		flightPerStud = 0.0012, -- extra seconds of flight per stud of distance (a cast down the whole canyon is ~4 s)
		castDelay = 0.4, -- seconds into the cast animation the hook leaves the rod (the client waits this long)
		lureTime = 1.0, -- seconds the fish takes to be pulled out of the water before the roulette plays
		rouletteTime = 3, -- seconds the roulette spins before a rarity's own rollTime is added
	},

	-- The punching bag (PunchService): the way to gain Strength.
	Punch = {
		perSecond = 6, -- most punches a player can land per second (the server refuses more)
		range = 11, -- studs from the punching spot a player may stand
		qte = {
			approach = 1.1, -- seconds the ring takes to close on its target
			window = 0.22, -- seconds either side of the target a press still counts
			slack = 0.25, -- extra seconds either side for lag (server only)
			buffSeconds = 6, -- how long 2x Strength per punch lasts after a hit
			gap = 4, -- seconds between the end of one QTE and the next
			minPunches = 3, -- punches in the last 3 seconds before a QTE appears
		},
	},

	Plot = {
		plotCount = 4, -- one aquarium per player at the intended four-player place cap
		startSlots = 6,
		maxSlots = 30,
		columns = 6,
		slotBaseCost = 1000, -- cost of the 7th slot
		slotCostGrowth = 3.8,
		sellSeconds = 60, -- selling a critter pays this many seconds of its income
		bagSize = 20, -- critters a player can carry before placing them (a full bag can only sell)
	},

	--[[
		Rebirth cost for your (n+1)th rebirth:

			baseCost * deepestBiome.incomeMult ^ depthExponent * PRODUCT(growth_i for i = 0..n-1)

		where growth_i = growthEnd + (growthStart - growthEnd) * growthDecay ^ i.

		- Early growth is steep (x3.2) so the first rebirths are quick but each takes a bit longer than the
		  last; the growth eases to growthEnd (x2.1, just above the ~x2 income each rebirth gives) so the
		  time between rebirths levels off at roughly 40-60 minutes instead of climbing forever. Don't set
		  growthEnd to 2.0 or below: rebirths then never slow down (an 8-minute rebirth loop).
		- Cost scales with the deepest biome you have unlocked, because income jumps x1000 per biome.
		  Without this, unlocking a biome would make every later rebirth instant.
		- Each rebirth is worth x2 income and +0.5 luck.
		Typical timeline (see tools/balance_sim.py): 1st rebirth ~6 min, 2nd ~17 min, 3rd ~28 min,
		5th ~50 min, 10th ~1h45, 20th ~4h, 40th ~13h.
		Reset on rebirth: cash, upgrades (except Strength), critters on the plot.
		Kept: rebirth count, tank slots, Index, unlocked biomes, Strength.
	]]
	Rebirth = {
		baseCost = 1.5e5,
		growthStart = 3.2,
		growthEnd = 2.1,
		growthDecay = 0.93,
		depthExponent = 1,
		incomeMultPerRebirth = 2,
		luckPerRebirth = 0.5,
	},

	--[[
		Starter gifts: the first N catches of every new account are guaranteed to be these rarities,
		on purpose, so the first minutes include a few big hits (retention). The UI labels them as
		"Starter Gift" so they're never presented as luck. Applies once per account, tutorial or not.
	]]
	Tutorial = {
		starterRarities = { "Rare", "Epic", "Legendary" },
		biteTime = 1.5, -- seconds; bites during the starter catches are capped to this
		rouletteTime = 3, -- seconds the roulette spins for a starter catch
	},

	LuckEvents = {
		firstDelay = 120, -- seconds after server start
		interval = 600, -- seconds between events (start to start)
		events = {
			{
				id = "LuckyTide",
				name = "Lucky Tide",
				description = "2x Luck for everyone!",
				duration = 300,
				luck = 2,
				mutationLuck = 1,
				biteSpeed = 1,
			},
			{
				id = "MutationStorm",
				name = "Mutation Storm",
				description = "3x Mutation chance!",
				duration = 300,
				luck = 1,
				mutationLuck = 3,
				biteSpeed = 1,
			},
			{
				id = "Frenzy",
				name = "Feeding Frenzy",
				description = "Critters bite 2x faster!",
				duration = 180,
				luck = 1,
				mutationLuck = 1,
				biteSpeed = 2,
			},
			{
				id = "CosmicAlignment",
				name = "Cosmic Alignment",
				description = "5x Luck AND 2x Mutation chance!",
				duration = 120,
				luck = 5,
				mutationLuck = 2,
				biteSpeed = 1,
				weight = 0.25, -- rarer than the others (default weight 1)
			},
		},
	},
}
