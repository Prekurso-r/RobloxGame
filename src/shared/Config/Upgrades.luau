--[[
	Upgrades bought with cash. Cost of the next level = baseCost * growth ^ currentLevel.
	Every upgrade level resets on rebirth (you re-buy them every run, which is what makes the
	first minutes after a rebirth fast) EXCEPT the punching bag, which is permanent like tank slots
	and like Strength itself.

	PunchBag   The punching bag in the hub gym: each level multiplies the Strength every punch gives
	           (Economy.punchStrength = baseValue * (1 + perLevel) ^ level). Strength is not bought any
	           more (2026-12-02): it is earned by punching, and decides how far a full-power cast
	           travels (Economy.reachDistance), which picks the biome (Biomes.reachLevel).
	RodPower   Bigger catches: +perLevel to the size multiplier of new catches (bigger = more $/s).
	ReelSpeed  Faster bites: bite wait is multiplied by (1 - perLevel) per level.
	Bait       Luck: x(1 + perLevel) per level (multiplicative since the 2026-12-02 odds rework).
]]

export type Upgrade = {
	id: string,
	name: string,
	description: string,
	baseCost: number,
	growth: number,
	maxLevel: number,
	perLevel: number,
	baseValue: number?, -- PunchBag: Strength per punch at level 0
}

local list: { Upgrade } = {
	{
		id = "PunchBag",
		name = "Punching Bag",
		description = "More Strength per punch",
		baseCost = 60,
		growth = 2.5, -- tracks the x1000 income of each biome: about 6.7 levels per biome
		maxLevel = 100,
		perLevel = 0.22,
		baseValue = 6,
	},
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
		growth = 4.5, -- tracks the x1000 income of each biome (about 4.5 levels per biome), so luck climbs across the whole game
		maxLevel = 60,
		perLevel = 0.45, -- luck is x1.45 for every level (Economy.baitLuck), so about x5 billion at max level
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
