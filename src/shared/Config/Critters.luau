--[[
	Every catchable critter. Each biome has at least one critter per rarity (some rarities have
	several variants; a rarity roll picks one of them at random), so a rarity roll always maps to
	a critter. Biomes list their critters in any order; they are sorted by rarity below.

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
		{ "Frosty Fry", "Common", "fish", 0.65, rgb(220, 240, 255), rgb(160, 200, 235) },
		{ "Mitten Crab", "Uncommon", "crab", 0.8, rgb(220, 90, 90), rgb(240, 245, 255) },
		{ "Aurora Angelfish", "Divine", "fish", 1.35, rgb(120, 255, 200), rgb(180, 120, 255) },
		{ "Polar Star Orca", "Celestial", "fish", 1.4, rgb(30, 30, 60), rgb(255, 255, 255) },
		{ "Blizzard Basilisk", "Cosmic", "eel", 1.45, rgb(200, 240, 255), rgb(90, 60, 200) },
		{ "Glacier Titan Squid", "Eternal", "squid", 1.5, rgb(150, 210, 255), rgb(255, 255, 255) },
	},
	JungleRiver = {
		{ "Leafy Guppy", "Common", "fish", 0.7, rgb(100, 190, 80), rgb(60, 130, 50) },
		{ "Banana Crab", "Uncommon", "crab", 0.8, rgb(250, 220, 60), rgb(120, 90, 40) },
		{ "Vine Viper Eel", "Rare", "eel", 0.9, rgb(60, 140, 50), rgb(200, 60, 60) },
		{ "Toucan Tuna", "Epic", "fish", 1, rgb(30, 30, 30), rgb(255, 150, 30) },
		{ "Jaguar Ray", "Legendary", "ray", 1.15, rgb(230, 170, 60), rgb(60, 40, 20) },
		{ "Temple Golem Koi", "Mythic", "fish", 1.3, rgb(130, 140, 120), rgb(60, 200, 120) },
		{ "Mango Kraken", "Secret", "squid", 1.35, rgb(255, 160, 40), rgb(230, 70, 60) },
		{ "Mossy Minnow", "Common", "fish", 0.65, rgb(90, 150, 70), rgb(170, 200, 100) },
		{ "Parrot Prawn", "Uncommon", "crab", 0.8, rgb(230, 60, 60), rgb(60, 160, 230) },
		{ "Golden Idol Arowana", "Divine", "fish", 1.35, rgb(255, 210, 70), rgb(70, 170, 110) },
		{ "Sun Serpent", "Celestial", "eel", 1.4, rgb(255, 190, 60), rgb(255, 255, 200) },
		{ "Monsoon Hydra", "Cosmic", "squid", 1.45, rgb(60, 110, 200), rgb(100, 230, 160) },
		{ "Ancient Tree Turtle", "Eternal", "blob", 1.5, rgb(90, 60, 40), rgb(60, 200, 80) },
	},
	DesertOasis = {
		{ "Sandy Sardine", "Common", "fish", 0.7, rgb(225, 195, 140), rgb(180, 140, 90) },
		{ "Cactus Catfish", "Uncommon", "fish", 0.85, rgb(90, 160, 80), rgb(240, 220, 120) },
		{ "Scorpion Lobster", "Rare", "crab", 0.9, rgb(170, 90, 40), rgb(60, 40, 30) },
		{ "Pharaoh Piranha", "Epic", "fish", 1, rgb(40, 70, 160), rgb(240, 200, 60) },
		{ "Sphinx Stingray", "Legendary", "ray", 1.15, rgb(215, 180, 110), rgb(60, 110, 190) },
		{ "Mirage Leviathan", "Mythic", "eel", 1.3, rgb(120, 230, 230), rgb(255, 240, 180) },
		{ "The Dune Dragon", "Secret", "eel", 1.4, rgb(200, 120, 50), rgb(255, 210, 90) },
		{ "Dusty Darter", "Common", "fish", 0.65, rgb(210, 180, 130), rgb(150, 110, 70) },
		{ "Camel Cod", "Uncommon", "fish", 0.85, rgb(200, 160, 100), rgb(240, 220, 170) },
		{ "Anubis Eel", "Divine", "eel", 1.35, rgb(30, 30, 40), rgb(255, 210, 80) },
		{ "Oasis Genie Fish", "Celestial", "fish", 1.4, rgb(80, 200, 255), rgb(255, 240, 120) },
		{ "Sandstorm Kraken", "Cosmic", "squid", 1.45, rgb(220, 170, 90), rgb(120, 70, 40) },
		{ "Pyramid Colossus Crab", "Eternal", "crab", 1.5, rgb(230, 200, 110), rgb(80, 60, 40) },
	},
	LavaLake = {
		{ "Ember Tetra", "Common", "fish", 0.7, rgb(255, 120, 40), rgb(255, 210, 60) },
		{ "Magma Snail", "Uncommon", "blob", 0.8, rgb(90, 60, 50), rgb(255, 100, 30) },
		{ "Obsidian Crab", "Rare", "crab", 0.9, rgb(25, 20, 30), rgb(200, 60, 255) },
		{ "Flamingo Flounder", "Epic", "ray", 1, rgb(255, 120, 170), rgb(255, 200, 60) },
		{ "Phoenix Salmon", "Legendary", "fish", 1.15, rgb(255, 80, 30), rgb(255, 230, 80) },
		{ "Volcano Turtle", "Mythic", "blob", 1.3, rgb(80, 60, 50), rgb(255, 70, 20) },
		{ "Inferno Megalodon", "Secret", "fish", 1.45, rgb(40, 20, 20), rgb(255, 60, 0) },
		{ "Cinder Guppy", "Common", "fish", 0.65, rgb(90, 50, 40), rgb(255, 140, 40) },
		{ "Soot Shrimp", "Uncommon", "crab", 0.8, rgb(45, 40, 40), rgb(255, 90, 30) },
		{ "Dragon Koi", "Divine", "fish", 1.35, rgb(255, 70, 30), rgb(255, 215, 90) },
		{ "Solar Flare Ray", "Celestial", "ray", 1.4, rgb(255, 200, 50), rgb(255, 80, 20) },
		{ "Eruption Eel", "Cosmic", "eel", 1.45, rgb(200, 40, 20), rgb(255, 230, 120) },
		{ "Core Titan Turtle", "Eternal", "blob", 1.5, rgb(60, 30, 30), rgb(255, 120, 20) },
	},
	NebulaPond = {
		{ "Star Krill", "Common", "fish", 0.7, rgb(255, 240, 150), rgb(200, 180, 255) },
		{ "Moon Jelly", "Uncommon", "squid", 0.8, rgb(220, 220, 255), rgb(160, 140, 255) },
		{ "Comet Squid", "Rare", "squid", 0.9, rgb(100, 200, 255), rgb(255, 255, 255) },
		{ "Alien Angler", "Epic", "fish", 1, rgb(90, 220, 90), rgb(255, 255, 120) },
		{ "Galaxy Manta", "Legendary", "ray", 1.2, rgb(60, 30, 120), rgb(255, 120, 255) },
		{ "Black Hole Blobfish", "Mythic", "blob", 1.3, rgb(15, 10, 25), rgb(140, 60, 255) },
		{ "The Cosmic Leviathan", "Secret", "eel", 1.5, rgb(80, 40, 200), rgb(120, 255, 255) },
		{ "Stardust Sprat", "Common", "fish", 0.65, rgb(200, 190, 255), rgb(120, 100, 200) },
		{ "Aurora Eel", "Uncommon", "eel", 0.85, rgb(100, 255, 200), rgb(150, 100, 255) },
		{ "Nova Narwhal", "Divine", "fish", 1.35, rgb(255, 230, 150), rgb(255, 150, 230) },
		{ "Pulsar Ray", "Celestial", "ray", 1.4, rgb(90, 230, 255), rgb(255, 255, 255) },
		{ "Wormhole Octopus", "Cosmic", "squid", 1.45, rgb(40, 20, 90), rgb(255, 120, 255) },
		{ "Big Bang Blobfish", "Eternal", "blob", 1.5, rgb(255, 255, 255), rgb(255, 160, 60) },
	},

	-- Biomes 6-15 (Catch a food's themed zones), 2026-12-02. Same six body shapes as the first five
	-- biomes (the user: "leave the fish models for now"); names and colours are mine.
	PrimordialSwamp = {
		{ "Bog Minnow", "Common", "fish", 0.7, rgb(110, 140, 70), rgb(70, 95, 50) },
		{ "Mud Skipper", "Common", "fish", 0.65, rgb(140, 110, 80), rgb(95, 75, 55) },
		{ "Lily Pad Crab", "Uncommon", "crab", 0.8, rgb(90, 170, 80), rgb(255, 150, 190) },
		{ "Swamp Gulper", "Uncommon", "blob", 0.85, rgb(100, 120, 60), rgb(190, 200, 90) },
		{ "Gator Gar", "Rare", "eel", 0.9, rgb(80, 110, 60), rgb(200, 190, 120) },
		{ "Firefly Squid", "Epic", "squid", 1, rgb(60, 70, 50), rgb(230, 255, 90) },
		{ "Mossback Snapper", "Legendary", "blob", 1.15, rgb(90, 80, 50), rgb(110, 170, 70) },
		{ "Dino Eel", "Mythic", "eel", 1.3, rgb(110, 150, 90), rgb(240, 200, 90) },
		{ "Ancient Amber Fish", "Divine", "fish", 1.35, rgb(255, 170, 40), rgb(140, 80, 30) },
		{ "Will-o-Wisp Ray", "Celestial", "ray", 1.4, rgb(150, 255, 200), rgb(40, 80, 70) },
		{ "Primeval Kraken", "Cosmic", "squid", 1.45, rgb(70, 90, 50), rgb(200, 120, 255) },
		{ "Elder Bog Titan", "Eternal", "blob", 1.5, rgb(60, 80, 50), rgb(160, 220, 90) },
		{ "The Fossil Leviathan", "Secret", "eel", 1.45, rgb(230, 220, 190), rgb(90, 80, 70) },
	},
	HarvestHollow = {
		{ "Corn Kernel Carp", "Common", "fish", 0.7, rgb(255, 215, 80), rgb(240, 160, 40) },
		{ "Wheat Whiting", "Common", "fish", 0.65, rgb(225, 195, 120), rgb(170, 130, 70) },
		{ "Pumpkin Puffer", "Uncommon", "blob", 0.8, rgb(255, 140, 30), rgb(90, 150, 50) },
		{ "Scarecrow Shrimp", "Uncommon", "crab", 0.8, rgb(200, 160, 90), rgb(150, 60, 40) },
		{ "Apple Cider Eel", "Rare", "eel", 0.9, rgb(210, 60, 50), rgb(250, 200, 90) },
		{ "Hay Bale Halibut", "Epic", "ray", 1, rgb(230, 200, 110), rgb(180, 140, 60) },
		{ "Harvest Moon Koi", "Legendary", "fish", 1.15, rgb(255, 170, 60), rgb(255, 240, 200) },
		{ "Cornucopia Crab", "Mythic", "crab", 1.3, rgb(200, 120, 50), rgb(255, 210, 80) },
		{ "Golden Pumpkin Ray", "Divine", "ray", 1.35, rgb(255, 210, 60), rgb(255, 140, 30) },
		{ "Autumn Spirit Squid", "Celestial", "squid", 1.4, rgb(255, 120, 40), rgb(255, 230, 150) },
		{ "Hayride Haunt Eel", "Cosmic", "eel", 1.45, rgb(120, 70, 40), rgb(255, 150, 40) },
		{ "Great Gourd Guardian", "Eternal", "blob", 1.5, rgb(255, 120, 20), rgb(60, 110, 40) },
		{ "The Headless Herring", "Secret", "fish", 1.45, rgb(40, 40, 50), rgb(255, 130, 30) },
	},
	ClockworkHall = {
		{ "Cog Guppy", "Common", "fish", 0.7, rgb(190, 150, 70), rgb(120, 90, 50) },
		{ "Bolt Minnow", "Common", "fish", 0.65, rgb(170, 175, 185), rgb(110, 115, 125) },
		{ "Gearbox Crab", "Uncommon", "crab", 0.8, rgb(180, 140, 70), rgb(90, 90, 100) },
		{ "Spring Shrimp", "Uncommon", "crab", 0.8, rgb(200, 200, 210), rgb(220, 170, 80) },
		{ "Steam Eel", "Rare", "eel", 0.9, rgb(140, 120, 100), rgb(230, 230, 230) },
		{ "Tick-Tock Tuna", "Epic", "fish", 1, rgb(200, 160, 60), rgb(60, 60, 70) },
		{ "Brass Kraken", "Legendary", "squid", 1.15, rgb(210, 170, 70), rgb(140, 100, 50) },
		{ "Pendulum Ray", "Mythic", "ray", 1.3, rgb(170, 130, 60), rgb(240, 220, 150) },
		{ "Chrono Koi", "Divine", "fish", 1.35, rgb(120, 220, 255), rgb(255, 210, 90) },
		{ "Grandfather Clock Whale", "Celestial", "fish", 1.4, rgb(110, 70, 40), rgb(255, 230, 150) },
		{ "Time Warp Eel", "Cosmic", "eel", 1.45, rgb(90, 60, 200), rgb(120, 255, 255) },
		{ "Perpetual Motion Blob", "Eternal", "blob", 1.5, rgb(200, 200, 210), rgb(255, 200, 60) },
		{ "The Clockwork Colossus", "Secret", "crab", 1.45, rgb(60, 60, 70), rgb(255, 190, 60) },
	},
	FrostyPeaks = {
		{ "Snowflake Smelt", "Common", "fish", 0.7, rgb(230, 240, 255), rgb(170, 200, 240) },
		{ "Sleet Sprat", "Common", "fish", 0.65, rgb(190, 210, 235), rgb(130, 160, 210) },
		{ "Snowman Puffer", "Uncommon", "blob", 0.8, rgb(250, 250, 255), rgb(255, 130, 40) },
		{ "Ice Skate Crab", "Uncommon", "crab", 0.8, rgb(160, 210, 255), rgb(240, 250, 255) },
		{ "Avalanche Eel", "Rare", "eel", 0.9, rgb(230, 240, 250), rgb(120, 150, 190) },
		{ "Yeti Crab", "Epic", "crab", 1, rgb(245, 245, 250), rgb(150, 180, 220) },
		{ "Glacier Manta", "Legendary", "ray", 1.15, rgb(140, 200, 250), rgb(240, 250, 255) },
		{ "Mammoth Walrus Fish", "Mythic", "blob", 1.3, rgb(140, 100, 70), rgb(240, 230, 210) },
		{ "Northern Lights Koi", "Divine", "fish", 1.35, rgb(90, 255, 180), rgb(200, 120, 255) },
		{ "Crystal Peak Squid", "Celestial", "squid", 1.4, rgb(180, 240, 255), rgb(255, 255, 255) },
		{ "Frost Giant Leviathan", "Cosmic", "eel", 1.45, rgb(120, 170, 255), rgb(30, 40, 90) },
		{ "Permafrost Titan", "Eternal", "blob", 1.5, rgb(200, 230, 255), rgb(80, 120, 200) },
		{ "The Snow Queen Ray", "Secret", "ray", 1.45, rgb(255, 255, 255), rgb(120, 200, 255) },
	},
	JadeTemple = {
		{ "Jade Minnow", "Common", "fish", 0.7, rgb(90, 190, 130), rgb(50, 130, 90) },
		{ "Bamboo Shoot Fish", "Common", "fish", 0.65, rgb(160, 200, 90), rgb(100, 150, 60) },
		{ "Lotus Crab", "Uncommon", "crab", 0.8, rgb(255, 170, 200), rgb(110, 190, 130) },
		{ "Lantern Puffer", "Uncommon", "blob", 0.8, rgb(240, 70, 60), rgb(255, 210, 80) },
		{ "Dragon Whisker Eel", "Rare", "eel", 0.9, rgb(220, 60, 50), rgb(255, 210, 90) },
		{ "Panda Puffer", "Epic", "blob", 1, rgb(245, 245, 245), rgb(30, 30, 35) },
		{ "Jade Dragon Koi", "Legendary", "fish", 1.15, rgb(60, 180, 110), rgb(255, 215, 80) },
		{ "Pagoda Crab", "Mythic", "crab", 1.3, rgb(200, 50, 40), rgb(60, 160, 100) },
		{ "Golden Monk Fish", "Divine", "fish", 1.35, rgb(255, 200, 60), rgb(220, 90, 40) },
		{ "Spirit Dragon Eel", "Celestial", "eel", 1.4, rgb(120, 255, 200), rgb(255, 255, 255) },
		{ "Emperor Squid", "Cosmic", "squid", 1.45, rgb(190, 30, 40), rgb(255, 210, 70) },
		{ "Ancient Jade Turtle", "Eternal", "blob", 1.5, rgb(70, 160, 110), rgb(200, 170, 90) },
		{ "The Celestial Dragon", "Secret", "eel", 1.5, rgb(255, 230, 120), rgb(60, 200, 140) },
	},
	DustyDunes = {
		{ "Tumbleweed Tetra", "Common", "fish", 0.7, rgb(200, 170, 110), rgb(150, 120, 70) },
		{ "Dust Bunny Fish", "Common", "fish", 0.65, rgb(215, 195, 160), rgb(165, 140, 105) },
		{ "Cowboy Crab", "Uncommon", "crab", 0.8, rgb(190, 110, 50), rgb(240, 210, 130) },
		{ "Rattlesnake Eel", "Uncommon", "eel", 0.85, rgb(180, 140, 80), rgb(90, 60, 40) },
		{ "Prickly Pufferfish", "Rare", "blob", 0.9, rgb(110, 170, 80), rgb(240, 140, 170) },
		{ "Sheriff Shark", "Epic", "fish", 1, rgb(120, 120, 130), rgb(255, 210, 60) },
		{ "Gold Rush Ray", "Legendary", "ray", 1.15, rgb(230, 180, 60), rgb(130, 90, 40) },
		{ "Canyon Kraken", "Mythic", "squid", 1.3, rgb(200, 110, 60), rgb(255, 200, 120) },
		{ "Desert Rose Koi", "Divine", "fish", 1.35, rgb(255, 120, 150), rgb(255, 220, 170) },
		{ "Mirage Manta", "Celestial", "ray", 1.4, rgb(120, 220, 255), rgb(255, 230, 170) },
		{ "Giant Sandworm", "Cosmic", "eel", 1.45, rgb(210, 160, 90), rgb(120, 70, 40) },
		{ "Mesa Titan Crab", "Eternal", "crab", 1.5, rgb(190, 90, 50), rgb(250, 200, 120) },
		{ "The Ghost Town Whale", "Secret", "fish", 1.5, rgb(230, 230, 220), rgb(120, 100, 90) },
	},
	GardenOfDawn = {
		{ "Petal Pike", "Common", "fish", 0.7, rgb(255, 190, 210), rgb(240, 130, 170) },
		{ "Dewdrop Darter", "Common", "fish", 0.65, rgb(180, 230, 255), rgb(120, 190, 240) },
		{ "Ladybug Crab", "Uncommon", "crab", 0.8, rgb(230, 40, 40), rgb(30, 30, 30) },
		{ "Bumblebee Blob", "Uncommon", "blob", 0.8, rgb(255, 210, 40), rgb(40, 35, 30) },
		{ "Butterfly Ray", "Rare", "ray", 0.9, rgb(255, 150, 60), rgb(80, 60, 160) },
		{ "Sunflower Sunfish", "Epic", "fish", 1, rgb(255, 210, 40), rgb(120, 80, 40) },
		{ "Rose Thorn Eel", "Legendary", "eel", 1.15, rgb(210, 30, 60), rgb(60, 140, 60) },
		{ "Hummingbird Squid", "Mythic", "squid", 1.3, rgb(60, 200, 170), rgb(255, 80, 140) },
		{ "Morning Glory Koi", "Divine", "fish", 1.35, rgb(150, 120, 255), rgb(255, 240, 200) },
		{ "Sunrise Phoenix Fish", "Celestial", "fish", 1.4, rgb(255, 150, 50), rgb(255, 240, 120) },
		{ "Bloom Kraken", "Cosmic", "squid", 1.45, rgb(255, 120, 200), rgb(120, 255, 160) },
		{ "Ancient Oak Turtle", "Eternal", "blob", 1.5, rgb(120, 90, 60), rgb(100, 200, 90) },
		{ "The Dawn Bringer", "Secret", "ray", 1.5, rgb(255, 230, 170), rgb(255, 150, 90) },
	},
	TarPits = {
		{ "Tar Tetra", "Common", "fish", 0.7, rgb(50, 45, 45), rgb(120, 100, 80) },
		{ "Bubbling Guppy", "Common", "fish", 0.65, rgb(80, 70, 60), rgb(160, 130, 90) },
		{ "Fossil Crab", "Uncommon", "crab", 0.8, rgb(220, 210, 180), rgb(130, 115, 95) },
		{ "Sticky Snail", "Uncommon", "blob", 0.8, rgb(70, 60, 55), rgb(200, 170, 120) },
		{ "Raptor Ray", "Rare", "ray", 0.9, rgb(110, 140, 80), rgb(200, 170, 90) },
		{ "Sabertooth Salmon", "Epic", "fish", 1, rgb(200, 150, 90), rgb(255, 250, 240) },
		{ "Mammoth Tusk Eel", "Legendary", "eel", 1.15, rgb(150, 100, 60), rgb(245, 240, 225) },
		{ "T-Rex Trout", "Mythic", "fish", 1.3, rgb(90, 140, 70), rgb(230, 200, 120) },
		{ "Amber Dragonfly Ray", "Divine", "ray", 1.35, rgb(255, 170, 40), rgb(110, 60, 20) },
		{ "Meteor Squid", "Celestial", "squid", 1.4, rgb(255, 110, 40), rgb(60, 50, 50) },
		{ "Bone Leviathan", "Cosmic", "eel", 1.45, rgb(240, 235, 220), rgb(60, 50, 50) },
		{ "Volcanic Dino Titan", "Eternal", "blob", 1.5, rgb(60, 50, 50), rgb(255, 90, 20) },
		{ "The Living Fossil", "Secret", "fish", 1.5, rgb(230, 220, 190), rgb(255, 200, 90) },
	},
	SpookyHollow = {
		{ "Ghost Guppy", "Common", "fish", 0.7, rgb(230, 240, 250), rgb(170, 190, 210) },
		{ "Cobweb Carp", "Common", "fish", 0.65, rgb(150, 150, 165), rgb(100, 100, 115) },
		{ "Spider Crab", "Uncommon", "crab", 0.8, rgb(40, 35, 45), rgb(170, 60, 200) },
		{ "Candy Corn Eel", "Uncommon", "eel", 0.85, rgb(255, 170, 30), rgb(255, 250, 240) },
		{ "Bat Ray", "Rare", "ray", 0.9, rgb(60, 50, 70), rgb(150, 60, 200) },
		{ "Jack-o-Lantern Puffer", "Epic", "blob", 1, rgb(255, 130, 20), rgb(40, 30, 30) },
		{ "Zombie Shark", "Legendary", "fish", 1.15, rgb(120, 170, 110), rgb(80, 60, 70) },
		{ "Witch Hat Squid", "Mythic", "squid", 1.3, rgb(90, 40, 140), rgb(120, 220, 80) },
		{ "Vampire Squid", "Divine", "squid", 1.35, rgb(170, 20, 40), rgb(30, 20, 30) },
		{ "Phantom Manta", "Celestial", "ray", 1.4, rgb(200, 255, 240), rgb(130, 90, 220) },
		{ "Grim Reaper Eel", "Cosmic", "eel", 1.45, rgb(30, 25, 35), rgb(170, 255, 200) },
		{ "Haunted Mansion Crab", "Eternal", "crab", 1.5, rgb(80, 60, 100), rgb(255, 200, 80) },
		{ "The Headless Horseshoe Crab", "Secret", "crab", 1.5, rgb(25, 20, 30), rgb(255, 120, 30) },
	},
	DiamondVault = {
		{ "Gem Guppy", "Common", "fish", 0.7, rgb(120, 220, 255), rgb(70, 160, 230) },
		{ "Glitter Goby", "Common", "fish", 0.65, rgb(220, 220, 240), rgb(160, 160, 200) },
		{ "Ruby Crab", "Uncommon", "crab", 0.8, rgb(230, 30, 60), rgb(255, 200, 210) },
		{ "Sapphire Snail", "Uncommon", "blob", 0.8, rgb(40, 90, 230), rgb(200, 220, 255) },
		{ "Emerald Eel", "Rare", "eel", 0.9, rgb(40, 200, 100), rgb(200, 255, 220) },
		{ "Topaz Tuna", "Epic", "fish", 1, rgb(255, 190, 40), rgb(255, 240, 170) },
		{ "Amethyst Manta", "Legendary", "ray", 1.15, rgb(160, 70, 230), rgb(230, 200, 255) },
		{ "Platinum Pike", "Mythic", "fish", 1.3, rgb(225, 230, 240), rgb(150, 160, 180) },
		{ "Opal Octopus", "Divine", "squid", 1.35, rgb(240, 220, 255), rgb(120, 255, 230) },
		{ "Moonstone Ray", "Celestial", "ray", 1.4, rgb(210, 230, 255), rgb(150, 170, 230) },
		{ "Black Diamond Eel", "Cosmic", "eel", 1.45, rgb(25, 25, 40), rgb(200, 220, 255) },
		{ "Crown Jewel Crab", "Eternal", "crab", 1.5, rgb(255, 210, 60), rgb(230, 30, 80) },
		{ "The Infinity Diamond Fish", "Secret", "fish", 1.5, rgb(255, 255, 255), rgb(120, 240, 255) },
	},
}

local list: { Critter } = {}
local byId: { [string]: Critter } = {}
local byBiome: { [string]: { [string]: { Critter } } } = {} -- byBiome[biomeId][rarityId] = variants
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

		assert(byId[id] == nil, "Duplicate critter " .. id)
		table.insert(list, critter)
		table.insert(listByBiome[biome.id], critter)
		byId[id] = critter
		local variants = byBiome[biome.id][rarityId]
		if not variants then
			variants = {}
			byBiome[biome.id][rarityId] = variants
		end
		table.insert(variants, critter)
	end

	-- Sort rarest-last (Index/UI order); the original order breaks ties so it stays stable.
	local position: { [Critter]: number } = {}
	for i, critter in listByBiome[biome.id] do
		position[critter] = i
	end
	table.sort(listByBiome[biome.id], function(a, b)
		local ra, rb = Rarities.byId[a.rarity].order, Rarities.byId[b.rarity].order
		if ra ~= rb then
			return ra < rb
		end
		return position[a] < position[b]
	end)

	for _, rarity in Rarities.list do
		assert(byBiome[biome.id][rarity.id], biome.id .. " is missing a " .. rarity.id .. " critter")
	end
end

-- Picks one of the critters of the given rarity in a biome, uniformly at random.
local function pick(biomeId: string, rarityId: string, rng: Random): Critter
	local variants = byBiome[biomeId][rarityId]
	return variants[rng:NextInteger(1, #variants)]
end

return {
	BASE_INCOME = BASE_INCOME,
	list = list,
	byId = byId,
	byBiome = byBiome,
	listByBiome = listByBiome,
	pick = pick,
}
