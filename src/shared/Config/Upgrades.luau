--[[
	Upgrades bought with cash. Cost of the next level = baseCost * growth ^ currentLevel.
	All upgrade levels reset on rebirth.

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
		growth = 1.6,
		maxLevel = 60,
		perLevel = 0.08,
	},
	{
		id = "ReelSpeed",
		name = "Reel Speed",
		description = "Critters bite faster",
		baseCost = 40,
		growth = 1.55,
		maxLevel = 40,
		perLevel = 0.05,
	},
	{
		id = "Bait",
		name = "Lucky Bait",
		description = "More luck on every roll",
		baseCost = 100,
		growth = 1.7,
		maxLevel = 60,
		perLevel = 0.1,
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
