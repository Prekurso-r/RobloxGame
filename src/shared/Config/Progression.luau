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
		zoneMargin = 4, -- studs of leeway when checking the player is still at the pond
	},

	Plot = {
		plotCount = 8, -- one per player; keep >= server max players
		startSlots = 6,
		maxSlots = 30,
		columns = 6,
		slotBaseCost = 500, -- cost of the 7th slot
		slotCostGrowth = 3.5,
		sellSeconds = 60, -- selling a critter pays this many seconds of its income
	},

	Rebirth = {
		baseCost = 1e15,
		costGrowth = 6, -- each rebirth costs this much more than the last
		incomeMultPerRebirth = 2, -- income multiplier = this ^ rebirths
		luckPerRebirth = 0.25,
		-- Reset on rebirth: cash, upgrades, unlocked biomes, critters on the plot.
		-- Kept: rebirths, tank slots, Index.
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
