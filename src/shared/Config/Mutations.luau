--[[
	Mutations: a second luck roll on every catch, layered on top of rarity.
	Ordered rarest first so the roll checks the best mutation first. "Normal" is the fallback.

	Mutation luck = (1 + log10(player luck)) * event multiplier (see Economy.mutationLuck), so luck helps
	but mutations stay special.
]]

export type Mutation = {
	id: string,
	name: string,
	oneIn: number,
	multiplier: number,
	color: Color3?, -- overrides the critter's colors
	material: Enum.Material?,
	effect: string?, -- "Rainbow" (client hue cycle) | "Sparkle" (particles)
	announce: boolean,
}

local list: { Mutation } = {
	{ id = "Galaxy", name = "Galaxy", oneIn = 3000, multiplier = 100, color = Color3.fromRGB(70, 20, 140), material = Enum.Material.Neon, effect = "Sparkle", announce = true },
	{ id = "Rainbow", name = "Rainbow", oneIn = 400, multiplier = 15, effect = "Rainbow", announce = false },
	{ id = "Diamond", name = "Diamond", oneIn = 75, multiplier = 5, color = Color3.fromRGB(170, 240, 255), material = Enum.Material.Glass, announce = false },
	{ id = "Gold", name = "Gold", oneIn = 15, multiplier = 2, color = Color3.fromRGB(255, 200, 40), material = Enum.Material.Metal, announce = false },
	{ id = "Normal", name = "Normal", oneIn = 1, multiplier = 1, announce = false },
}

local byId: { [string]: Mutation } = {}
for _, mutation in list do
	byId[mutation.id] = mutation
end

return {
	list = list, -- rarest first
	byId = byId,
	default = "Normal",
}
