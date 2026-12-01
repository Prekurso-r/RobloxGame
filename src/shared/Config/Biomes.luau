--[[
	Biomes, in progression order. Each biome is a fishing area with its own pond and catch table.

	unlockCost  Cash price to open the biome gate. Permanent: rebirth does NOT re-lock biomes.
	            Rebirth cost also scales with your deepest biome (see Progression.Rebirth).
	incomeMult  Multiplier on the base $/s of every critter caught here.
	theme       Colors/materials used by WorldService to build the area.
	indexReward Permanent bonus for discovering every critter in this biome (Index).
]]

export type Biome = {
	id: string,
	name: string,
	order: number,
	unlockCost: number,
	incomeMult: number,
	theme: {
		ground: Color3,
		groundMaterial: Enum.Material,
		accent: Color3,
		water: Color3,
		waterMaterial: Enum.Material,
		decor: string, -- decoration style used by WorldService
	},
	indexReward: { luck: number, income: number },
}

local list: { Biome } = {
	{
		id = "FrozenLake",
		name = "Frozen Lake",
		unlockCost = 0,
		incomeMult = 1,
		theme = {
			ground = Color3.fromRGB(235, 245, 255),
			groundMaterial = Enum.Material.Plastic,
			accent = Color3.fromRGB(150, 200, 240),
			water = Color3.fromRGB(120, 190, 235),
			waterMaterial = Enum.Material.Glass,
			decor = "Snow",
		},
		indexReward = { luck = 0.5, income = 0.1 },
	},
	{
		id = "JungleRiver",
		name = "Jungle River",
		unlockCost = 1.5e6,
		incomeMult = 1e3,
		theme = {
			ground = Color3.fromRGB(75, 150, 60),
			groundMaterial = Enum.Material.Plastic,
			accent = Color3.fromRGB(110, 70, 40),
			water = Color3.fromRGB(60, 140, 110),
			waterMaterial = Enum.Material.Glass,
			decor = "Jungle",
		},
		indexReward = { luck = 0.5, income = 0.1 },
	},
	{
		id = "DesertOasis",
		name = "Desert Oasis",
		unlockCost = 120e9,
		incomeMult = 1e6,
		theme = {
			ground = Color3.fromRGB(235, 200, 130),
			groundMaterial = Enum.Material.Plastic,
			accent = Color3.fromRGB(200, 150, 80),
			water = Color3.fromRGB(60, 190, 210),
			waterMaterial = Enum.Material.Glass,
			decor = "Desert",
		},
		indexReward = { luck = 0.75, income = 0.15 },
	},
	{
		id = "LavaLake",
		name = "Lava Lake",
		unlockCost = 400e15,
		incomeMult = 1e9,
		theme = {
			ground = Color3.fromRGB(55, 45, 45),
			groundMaterial = Enum.Material.Plastic,
			accent = Color3.fromRGB(30, 25, 25),
			water = Color3.fromRGB(255, 110, 20),
			waterMaterial = Enum.Material.Neon,
			decor = "Volcanic",
		},
		indexReward = { luck = 1, income = 0.2 },
	},
	{
		id = "NebulaPond",
		name = "Nebula Pond",
		unlockCost = 6e24,
		incomeMult = 1e12,
		theme = {
			ground = Color3.fromRGB(45, 35, 80),
			groundMaterial = Enum.Material.Plastic,
			accent = Color3.fromRGB(120, 90, 200),
			water = Color3.fromRGB(170, 80, 255),
			waterMaterial = Enum.Material.Neon,
			decor = "Space",
		},
		indexReward = { luck = 1.5, income = 0.25 },
	},
} :: any

local byId: { [string]: Biome } = {}
for i, biome in list do
	biome.order = i
	byId[biome.id] = biome
end

return {
	list = list,
	byId = byId,
	starter = list[1].id,
}
