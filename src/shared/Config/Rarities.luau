--[[
	Rarity tiers, ordered from most common to rarest.

	oneIn       Base odds ("1 in N") before luck. Luck divides N (see Roller).
	incomeMult  Multiplier applied to a critter's base $/s.
	rollTime    Extra seconds the roulette spins for, to build tension on rare hits.

	Balance: the odds are fitted (tools/balance_sim.py) so a typical player's FIRST catch of each
	tier lands around: Mythic 1h, Divine 3h, Celestial 6h, Cosmic 11h, Eternal 24h, Secret 45h.
	incomeMult / oneIn rises with rarity (0.75 at Mythic up to 4 at Secret), so rare catches are
	worth more than their odds alone. The first three catches of a new account are scripted
	(Progression.Tutorial.starterRarities) and ignore these odds.
]]

export type Rarity = {
	id: string,
	name: string,
	order: number,
	oneIn: number,
	incomeMult: number,
	color: Color3,
	rollTime: number,
	announce: boolean, -- broadcast to the whole server when caught
}

local list: { Rarity } = {
	{ id = "Common", name = "Common", oneIn = 1, incomeMult = 1, color = Color3.fromRGB(190, 190, 190), rollTime = 0, announce = false },
	{ id = "Uncommon", name = "Uncommon", oneIn = 4, incomeMult = 3, color = Color3.fromRGB(85, 220, 95), rollTime = 0, announce = false },
	{ id = "Rare", name = "Rare", oneIn = 15, incomeMult = 10, color = Color3.fromRGB(70, 150, 255), rollTime = 0, announce = false },
	{ id = "Epic", name = "Epic", oneIn = 60, incomeMult = 40, color = Color3.fromRGB(175, 85, 255), rollTime = 0.5, announce = false },
	{ id = "Legendary", name = "Legendary", oneIn = 300, incomeMult = 200, color = Color3.fromRGB(255, 185, 40), rollTime = 1, announce = false },
	{ id = "Mythic", name = "Mythic", oneIn = 4000, incomeMult = 3000, color = Color3.fromRGB(255, 60, 90), rollTime = 1.5, announce = true },
	{ id = "Divine", name = "Divine", oneIn = 28000, incomeMult = 28000, color = Color3.fromRGB(255, 240, 170), rollTime = 2, announce = true },
	{ id = "Celestial", name = "Celestial", oneIn = 80000, incomeMult = 105600, color = Color3.fromRGB(90, 235, 255), rollTime = 2.5, announce = true },
	{ id = "Cosmic", name = "Cosmic", oneIn = 200000, incomeMult = 350000, color = Color3.fromRGB(255, 80, 220), rollTime = 3, announce = true },
	{ id = "Eternal", name = "Eternal", oneIn = 550000, incomeMult = 1375000, color = Color3.fromRGB(110, 255, 190), rollTime = 3.5, announce = true },
	{ id = "Secret", name = "SECRET", oneIn = 1300000, incomeMult = 5200000, color = Color3.fromRGB(20, 20, 20), rollTime = 4, announce = true },
} :: any

local byId: { [string]: Rarity } = {}
local rarestFirst: { Rarity } = {}

for i, rarity in list do
	rarity.order = i
	byId[rarity.id] = rarity
end
for i = #list, 1, -1 do
	table.insert(rarestFirst, list[i])
end

return {
	list = list,
	byId = byId,
	rarestFirst = rarestFirst,
}
