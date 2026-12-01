--[[
	Upgrades bought with cash. Cost of the next level = baseCost * growth ^ currentLevel.
	All upgrade levels reset on rebirth (you re-buy them every run, which is what makes the
	first minutes after a rebirth fast).

	RodPower   Bigger catches: +perLevel to the size multiplier of new catches (bigger = more $/s).
	ReelSpeed  Faster bites: bite wait is multiplied by (1 - perLevel) per level.
	Bait       Luck: +perLevel luck per level.
]]

export type Upgrade = {
	id: string,
	name: string,
	description: string,
	baseCost: number,
	growth: number,
	maxLevel: number,
	perLevel: number,
}

local list: { Upgrade } = {
	{
		id = "RodPower",
		name = "Rod Power",
		description = "Bigger catches earn more per second",
		baseCost = 50,
		growth = 1.8,
		maxLevel = 60,
		perLevel = 0.08,
	},
	{
		id = "ReelSpeed",
		name = "Reel Speed",
		description = "Critters bite faster",
		baseCost = 40,
		growth = 2,
		maxLevel = 32, -- bite time hits its floor (Fishing.minBiteTime) at ~33 levels
		perLevel = 0.05,
	},
	{
		id = "Bait",
		name = "Lucky Bait",
		description = "More luck on every roll",
		baseCost = 100,
		growth = 1.85,
		maxLevel = 60,
		perLevel = 0.2, -- +12 luck at max level; rebirths (+0.5 each) carry luck past that
	},
}

local byId: { [string]: Upgrade } = {}
for _, upgrade in list do
	byId[upgrade.id] = upgrade
end

return {
	list = list,
	byId = byId,
}
