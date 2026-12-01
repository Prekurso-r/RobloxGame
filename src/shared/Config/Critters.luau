--[[
	Every catchable critter. Each biome has exactly one critter per rarity, so a rarity roll
	always maps to a critter.

	shape  Which blocky model CritterModel builds: fish, eel, crab, squid, ray, blob.
	scale  Visual size of the model (bigger = more impressive in the tank).
	Income per second = BASE_INCOME * biome.incomeMult * rarity.incomeMult
	(then mutation, size, rebirth and index multipliers are applied at runtime - see Economy).
]]

local Biomes = require(script.Parent.Biomes)
local Rarities = require(script.Parent.Rarities)

local BASE_INCOME = 2

export type Critter = {
	id: string,
	name: string,
	biome: string,
	rarity: string,
	shape: string,
	scale: number,
	primary: Color3,
	secondary: Color3,
	income: number, -- filled in below
}

local rgb = Color3.fromRGB

-- { name, rarity, shape, scale, primary, secondary }
local DEFINITIONS: { [string]: { { any } } } = {
	FrozenLake = {
		{ "Brr-Minnow", "Common", "fish", 0.7, rgb(200, 225, 245), rgb(140, 180, 220) },
		{ "Snowball Puffer", "Uncommon", "blob", 0.75, rgb(250, 250, 255), rgb(170, 200, 230) },
		{ "Icicle Eel", "Rare", "eel", 0.85, rgb(160, 225, 255), rgb(90, 160, 210) },
		{ "Penguin Shark", "Epic", "fish", 1, rgb(40, 40, 50), rgb(245, 245, 245) },
		{ "Frostbite Narwhal", "Legendary", "fish", 1.15, rgb(180, 200, 230), rgb(250, 240, 200) },
		{ "Yeti Whale", "Mythic", "fish", 1.3, rgb(245, 245, 250), rgb(120, 170, 220) },
		{ "The Abominable Shrimp", "Secret", "crab", 1.3, rgb(255, 160, 170), rgb(240, 250, 255) },
	},
	JungleRiver = {
		{ "Leafy Guppy", "Common", "fish", 0.7, rgb(100, 190, 80), rgb(60, 130, 50) },
		{ "Banana Crab", "Uncommon", "crab", 0.8, rgb(250, 220, 60), rgb(120, 90, 40) },
		{ "Vine Viper Eel", "Rare", "eel", 0.9, rgb(60, 140, 50), rgb(200, 60, 60) },
		{ "Toucan Tuna", "Epic", "fish", 1, rgb(30, 30, 30), rgb(255, 150, 30) },
		{ "Jaguar Ray", "Legendary", "ray", 1.15, rgb(230, 170, 60), rgb(60, 40, 20) },
		{ "Temple Golem Koi", "Mythic", "fish", 1.3, rgb(130, 140, 120), rgb(60, 200, 120) },
		{ "Mango Kraken", "Secret", "squid", 1.35, rgb(255, 160, 40), rgb(230, 70, 60) },
	},
	DesertOasis = {
		{ "Sandy Sardine", "Common", "fish", 0.7, rgb(225, 195, 140), rgb(180, 140, 90) },
		{ "Cactus Catfish", "Uncommon", "fish", 0.85, rgb(90, 160, 80), rgb(240, 220, 120) },
		{ "Scorpion Lobster", "Rare", "crab", 0.9, rgb(170, 90, 40), rgb(60, 40, 30) },
		{ "Pharaoh Piranha", "Epic", "fish", 1, rgb(40, 70, 160), rgb(240, 200, 60) },
		{ "Sphinx Stingray", "Legendary", "ray", 1.15, rgb(215, 180, 110), rgb(60, 110, 190) },
		{ "Mirage Leviathan", "Mythic", "eel", 1.3, rgb(120, 230, 230), rgb(255, 240, 180) },
		{ "The Dune Dragon", "Secret", "eel", 1.4, rgb(200, 120, 50), rgb(255, 210, 90) },
	},
	LavaLake = {
		{ "Ember Tetra", "Common", "fish", 0.7, rgb(255, 120, 40), rgb(255, 210, 60) },
		{ "Magma Snail", "Uncommon", "blob", 0.8, rgb(90, 60, 50), rgb(255, 100, 30) },
		{ "Obsidian Crab", "Rare", "crab", 0.9, rgb(25, 20, 30), rgb(200, 60, 255) },
		{ "Flamingo Flounder", "Epic", "ray", 1, rgb(255, 120, 170), rgb(255, 200, 60) },
		{ "Phoenix Salmon", "Legendary", "fish", 1.15, rgb(255, 80, 30), rgb(255, 230, 80) },
		{ "Volcano Turtle", "Mythic", "blob", 1.3, rgb(80, 60, 50), rgb(255, 70, 20) },
		{ "Inferno Megalodon", "Secret", "fish", 1.45, rgb(40, 20, 20), rgb(255, 60, 0) },
	},
	NebulaPond = {
		{ "Star Krill", "Common", "fish", 0.7, rgb(255, 240, 150), rgb(200, 180, 255) },
		{ "Moon Jelly", "Uncommon", "squid", 0.8, rgb(220, 220, 255), rgb(160, 140, 255) },
		{ "Comet Squid", "Rare", "squid", 0.9, rgb(100, 200, 255), rgb(255, 255, 255) },
		{ "Alien Angler", "Epic", "fish", 1, rgb(90, 220, 90), rgb(255, 255, 120) },
		{ "Galaxy Manta", "Legendary", "ray", 1.2, rgb(60, 30, 120), rgb(255, 120, 255) },
		{ "Black Hole Blobfish", "Mythic", "blob", 1.3, rgb(15, 10, 25), rgb(140, 60, 255) },
		{ "The Cosmic Leviathan", "Secret", "eel", 1.5, rgb(80, 40, 200), rgb(120, 255, 255) },
	},
}

local list: { Critter } = {}
local byId: { [string]: Critter } = {}
local byBiome: { [string]: { [string]: Critter } } = {} -- byBiome[biomeId][rarityId]
local listByBiome: { [string]: { Critter } } = {}

for _, biome in Biomes.list do
	local defs = DEFINITIONS[biome.id]
	assert(defs, "No critters defined for biome " .. biome.id)
	byBiome[biome.id] = {}
	listByBiome[biome.id] = {}

	for _, def in defs do
		local name, rarityId, shape, scale, primary, secondary = table.unpack(def)
		local rarity = Rarities.byId[rarityId]
		assert(rarity, "Unknown rarity " .. tostring(rarityId))

		local id = biome.id .. "_" .. string.gsub(name, "[^%w]", "")
		local critter: Critter = {
			id = id,
			name = name,
			biome = biome.id,
			rarity = rarityId,
			shape = shape,
			scale = scale,
			primary = primary,
			secondary = secondary,
			income = BASE_INCOME * biome.incomeMult * rarity.incomeMult,
		}

		assert(byBiome[biome.id][rarityId] == nil, "Duplicate rarity in biome " .. biome.id)
		table.insert(list, critter)
		table.insert(listByBiome[biome.id], critter)
		byId[id] = critter
		byBiome[biome.id][rarityId] = critter
	end

	for _, rarity in Rarities.list do
		assert(byBiome[biome.id][rarity.id], biome.id .. " is missing a " .. rarity.id .. " critter")
	end
end

return {
	BASE_INCOME = BASE_INCOME,
	list = list,
	byId = byId,
	byBiome = byBiome,
	listByBiome = listByBiome,
}
