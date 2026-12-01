--[[
	Rarity tiers, ordered from most common to rarest.

	oneIn       Base odds ("1 in N") before luck. Luck divides N (see Roller).
	incomeMult  Multiplier applied to a critter's base $/s.
	rollTime    Extra seconds the roulette spins for, to build tension on rare hits.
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
	{ id = "Mythic", name = "Mythic", oneIn = 2000, incomeMult = 1500, color = Color3.fromRGB(255, 60, 90), rollTime = 1.5, announce = true },
	{ id = "Divine", name = "Divine", oneIn = 6000, incomeMult = 6000, color = Color3.fromRGB(255, 240, 170), rollTime = 2, announce = true },
	{ id = "Celestial", name = "Celestial", oneIn = 15000, incomeMult = 20000, color = Color3.fromRGB(90, 235, 255), rollTime = 2.5, announce = true },
	{ id = "Cosmic", name = "Cosmic", oneIn = 40000, incomeMult = 70000, color = Color3.fromRGB(255, 80, 220), rollTime = 3, announce = true },
	{ id = "Eternal", name = "Eternal", oneIn = 100000, incomeMult = 250000, color = Color3.fromRGB(110, 255, 190), rollTime = 3.5, announce = true },
	{ id = "Secret", name = "SECRET", oneIn = 250000, incomeMult = 1000000, color = Color3.fromRGB(20, 20, 20), rollTime = 4, announce = true },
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
