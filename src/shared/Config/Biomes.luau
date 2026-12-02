--[[
	Biomes, in progression order. The biomes are consecutive bands of one long canyon of water that
	starts at the dock (the canyon is built like Catch a food's corridor of zones: studded banks,
	checker walls with a grass lip, a gate at every band). A cast travels some distance down the
	canyon and lands in the band it ends in, so the distance picks the biome (Economy.castDistance).

	The first five are the original biomes. Biomes 6-15 are Catch a food's themed zones 6-15
	(Primordial Swamp ... Diamond Vault), added 2026-12-02 at the user's request.

	reachLevel  Strength POINTS at which a full-power cast first reaches this biome. Strength is earned by
	            punching the punching bag (PunchService; 2026-12-02, the user: "instead of just upgrading
	            the strength with money, add a punching bag") and kept through rebirth; the first cast
	            that lands in a biome unlocks it for good (data.biomes). Rebirth cost also scales with
	            your deepest biome. The numbers are my calibration (tools/balance_sim.py), not the user's.
	incomeMult  Multiplier on the base $/s of every critter caught here (x1000 per biome).
	theme       How WorldService builds the band: bank ground, canyon wall and its lip, water, and the
	            decorations (Blender kit props from Config/ArtKit, each role recoloured here).
	indexReward Permanent bonus for discovering every critter in this biome (Index).
]]

export type Decor = {
	kit: string, -- a prop in Config/ArtKit
	count: number, -- how many stand on this band's two banks together
	colors: { [string]: Color3 }?, -- role -> colour (roles the kit does not list keep its default)
	scale: { number }?, -- { min, max } uniform scale, default { 0.9, 1.25 }
}

export type Biome = {
	id: string,
	name: string,
	order: number,
	reachLevel: number,
	incomeMult: number,
	theme: {
		ground: Color3, -- the banks either side of the water
		wall: Color3, -- the canyon walls (checker on the inside)
		lip: Color3, -- the studded lip along the top of the walls
		accent: Color3, -- gate towers and the floor under the water
		water: Color3,
		waterMaterial: Enum.Material,
		decor: { Decor },
	},
	indexReward: { luck: number, income: number },
}

local rgb = Color3.fromRGB
local Glass, Neon = Enum.Material.Glass, Enum.Material.Neon

local list: { Biome } = {
	{
		id = "FrozenLake",
		name = "Frozen Lake",
		reachLevel = 0,
		incomeMult = 1,
		theme = {
			ground = rgb(236, 246, 255),
			wall = rgb(150, 192, 230),
			lip = rgb(250, 253, 255),
			accent = rgb(120, 170, 220),
			water = rgb(120, 190, 235),
			waterMaterial = Glass,
			decor = {
				{ kit = "TreePine", count = 8, colors = { trunk = rgb(120, 82, 50), leaves = rgb(40, 120, 76), snow = rgb(248, 252, 255) } },
				{ kit = "Crystal", count = 4, colors = { crystal = rgb(170, 225, 255) } },
				{ kit = "Rock", count = 4, colors = { rock = rgb(190, 210, 230), top = rgb(250, 252, 255) } },
			},
		},
		indexReward = { luck = 0.5, income = 0.1 },
	},
	{
		id = "JungleRiver",
		name = "Jungle River",
		reachLevel = 600,
		incomeMult = 1e3,
		theme = {
			ground = rgb(84, 176, 62),
			wall = rgb(132, 144, 96),
			lip = rgb(70, 168, 58),
			accent = rgb(150, 110, 70),
			water = rgb(60, 150, 120),
			waterMaterial = Glass,
			decor = {
				{ kit = "TreeRound", count = 6, colors = { trunk = rgb(130, 92, 60), leaves = rgb(46, 150, 66), leaves2 = rgb(104, 196, 70) } },
				{ kit = "TreePalm", count = 4, colors = { trunk = rgb(160, 120, 80), leaves = rgb(60, 170, 70), fruit = rgb(240, 186, 60) } },
				{ kit = "Bush", count = 6, colors = { leaves = rgb(56, 150, 60), flower = rgb(255, 92, 150) } },
			},
		},
		indexReward = { luck = 0.5, income = 0.1 },
	},
	{
		id = "DesertOasis",
		name = "Desert Oasis",
		reachLevel = 4800,
		incomeMult = 1e6,
		theme = {
			ground = rgb(238, 204, 136),
			wall = rgb(224, 128, 62),
			lip = rgb(250, 222, 150),
			accent = rgb(210, 160, 90),
			water = rgb(60, 190, 210),
			waterMaterial = Glass,
			decor = {
				{ kit = "Cactus", count = 7, colors = { body = rgb(80, 160, 70), flower = rgb(255, 120, 160) } },
				{ kit = "TreePalm", count = 4, colors = { trunk = rgb(180, 134, 84), leaves = rgb(70, 176, 70), fruit = rgb(150, 100, 60) } },
				{ kit = "Rock", count = 4, colors = { rock = rgb(214, 160, 96), top = rgb(240, 200, 130) } },
			},
		},
		indexReward = { luck = 0.75, income = 0.15 },
	},
	{
		id = "LavaLake",
		name = "Lava Lake",
		reachLevel = 38400,
		incomeMult = 1e9,
		theme = {
			ground = rgb(74, 60, 58),
			wall = rgb(98, 70, 64),
			lip = rgb(140, 96, 84),
			accent = rgb(60, 46, 46),
			water = rgb(255, 110, 20),
			waterMaterial = Neon,
			decor = {
				{ kit = "LavaRock", count = 8, colors = { rock = rgb(56, 46, 48), glow = rgb(255, 110, 30) } },
				{ kit = "Crystal", count = 4, colors = { crystal = rgb(120, 50, 160) } },
				{ kit = "TreeDead", count = 3, colors = { trunk = rgb(40, 34, 34) } },
			},
		},
		indexReward = { luck = 1, income = 0.2 },
	},
	{
		id = "NebulaPond",
		name = "Nebula Pond",
		reachLevel = 307200,
		incomeMult = 1e12,
		theme = {
			ground = rgb(66, 50, 112),
			wall = rgb(84, 64, 150),
			lip = rgb(150, 112, 232),
			accent = rgb(110, 84, 190),
			water = rgb(170, 80, 255),
			waterMaterial = Neon,
			decor = {
				{ kit = "CrystalGlow", count = 6, colors = { crystal = rgb(110, 230, 255) } },
				{ kit = "Mushroom", count = 5, colors = { stem = rgb(220, 210, 255), cap = rgb(190, 90, 255), spots = rgb(120, 255, 240) } },
				{ kit = "Rock", count = 4, colors = { rock = rgb(110, 96, 140), top = rgb(150, 130, 190) } },
			},
		},
		indexReward = { luck = 1.5, income = 0.25 },
	},
	-- Biomes 6-15: Catch a food's themed zones 6-15.
	{
		id = "PrimordialSwamp",
		name = "Primordial Swamp",
		reachLevel = 2457600,
		incomeMult = 1e15,
		theme = {
			ground = rgb(96, 124, 72),
			wall = rgb(116, 100, 74),
			lip = rgb(98, 152, 62),
			accent = rgb(90, 76, 56),
			water = rgb(96, 136, 84),
			waterMaterial = Glass,
			decor = {
				{ kit = "Mushroom", count = 6, colors = { stem = rgb(230, 230, 220), cap = rgb(150, 90, 220), spots = rgb(210, 240, 255) } },
				{ kit = "Reeds", count = 6, colors = { reed = rgb(98, 150, 60), cattail = rgb(120, 80, 50) } },
				{ kit = "TreeRound", count = 4, colors = { trunk = rgb(96, 78, 56), leaves = rgb(56, 110, 56), leaves2 = rgb(80, 140, 70) } },
			},
		},
		indexReward = { luck = 2, income = 0.3 },
	},
	{
		id = "HarvestHollow",
		name = "Harvest Hollow",
		reachLevel = 19660800,
		incomeMult = 1e18,
		theme = {
			ground = rgb(150, 184, 74),
			wall = rgb(204, 142, 72),
			lip = rgb(236, 180, 70),
			accent = rgb(170, 110, 60),
			water = rgb(90, 164, 206),
			waterMaterial = Glass,
			decor = {
				{ kit = "Pumpkin", count = 7, colors = { body = rgb(255, 140, 30), stem = rgb(80, 140, 50) } },
				{ kit = "HayBale", count = 4, colors = { hay = rgb(240, 200, 90), band = rgb(150, 90, 50) } },
				{ kit = "TreeRound", count = 4, colors = { trunk = rgb(120, 84, 56), leaves = rgb(236, 120, 40), leaves2 = rgb(250, 180, 60) } },
			},
		},
		indexReward = { luck = 2.5, income = 0.35 },
	},
	{
		id = "ClockworkHall",
		name = "Clockwork Hall",
		reachLevel = 157286400,
		incomeMult = 1e21,
		theme = {
			ground = rgb(196, 176, 132),
			wall = rgb(146, 110, 80),
			lip = rgb(226, 184, 82),
			accent = rgb(120, 110, 104),
			water = rgb(90, 184, 204),
			waterMaterial = Glass,
			decor = {
				{ kit = "Gear", count = 6, colors = { gear = rgb(220, 176, 72), hub = rgb(120, 110, 104) } },
				{ kit = "Lantern", count = 4, colors = { post = rgb(110, 96, 86), lamp = rgb(255, 220, 120) } },
				{ kit = "Rock", count = 4, colors = { rock = rgb(150, 150, 160), top = rgb(200, 150, 80) } },
			},
		},
		indexReward = { luck = 3, income = 0.4 },
	},
	{
		id = "FrostyPeaks",
		name = "Frosty Peaks",
		reachLevel = 1258291200,
		incomeMult = 1e24,
		theme = {
			ground = rgb(246, 250, 255),
			wall = rgb(132, 162, 212),
			lip = rgb(255, 255, 255),
			accent = rgb(110, 140, 196),
			water = rgb(150, 212, 246),
			waterMaterial = Glass,
			decor = {
				{ kit = "TreePine", count = 6, colors = { trunk = rgb(110, 76, 48), leaves = rgb(30, 100, 80), snow = rgb(255, 255, 255) } },
				{ kit = "Snowman", count = 4, colors = { snow = rgb(250, 252, 255), hat = rgb(200, 40, 50), nose = rgb(255, 140, 30) } },
				{ kit = "Crystal", count = 4, colors = { crystal = rgb(140, 210, 255) } },
			},
		},
		indexReward = { luck = 3.5, income = 0.45 },
	},
	{
		id = "JadeTemple",
		name = "Jade Temple",
		reachLevel = 10066329600,
		incomeMult = 1e27,
		theme = {
			ground = rgb(104, 172, 110),
			wall = rgb(196, 184, 148),
			lip = rgb(70, 160, 92),
			accent = rgb(200, 50, 44),
			water = rgb(80, 200, 172),
			waterMaterial = Glass,
			decor = {
				{ kit = "Shrine", count = 3, colors = { pillar = rgb(210, 50, 44), roof = rgb(50, 60, 70) } },
				{ kit = "Lantern", count = 5, colors = { post = rgb(60, 70, 80), lamp = rgb(240, 70, 60) } },
				{ kit = "TreeRound", count = 5, colors = { trunk = rgb(110, 76, 60), leaves = rgb(255, 170, 200), leaves2 = rgb(255, 210, 225) } },
			},
		},
		indexReward = { luck = 4, income = 0.5 },
	},
	{
		id = "DustyDunes",
		name = "Dusty Dunes",
		reachLevel = 80530636800,
		incomeMult = 1e30,
		theme = {
			ground = rgb(232, 192, 122),
			wall = rgb(206, 140, 82),
			lip = rgb(244, 214, 152),
			accent = rgb(180, 110, 60),
			water = rgb(80, 182, 204),
			waterMaterial = Glass,
			decor = {
				{ kit = "Cactus", count = 6, colors = { body = rgb(110, 160, 80), flower = rgb(255, 220, 90) } },
				{ kit = "Bones", count = 4, colors = { bone = rgb(245, 240, 225) } },
				{ kit = "Rock", count = 5, colors = { rock = rgb(196, 110, 70), top = rgb(230, 160, 100) } },
			},
		},
		indexReward = { luck = 5, income = 0.55 },
	},
	{
		id = "GardenOfDawn",
		name = "Garden of Dawn",
		reachLevel = 644245094400,
		incomeMult = 1e33,
		theme = {
			ground = rgb(132, 212, 92),
			wall = rgb(242, 184, 194),
			lip = rgb(122, 202, 92),
			accent = rgb(255, 200, 120),
			water = rgb(150, 212, 255),
			waterMaterial = Glass,
			decor = {
				{ kit = "Sunflower", count = 7, colors = { stem = rgb(80, 160, 60), petals = rgb(255, 210, 40), center = rgb(120, 76, 40) } },
				{ kit = "Bush", count = 5, colors = { leaves = rgb(70, 170, 70), flower = rgb(255, 120, 180) } },
				{ kit = "TreeRound", count = 4, colors = { trunk = rgb(130, 96, 70), leaves = rgb(255, 180, 210), leaves2 = rgb(255, 230, 240) } },
			},
		},
		indexReward = { luck = 6, income = 0.6 },
	},
	{
		id = "TarPits",
		name = "Tar Pits",
		reachLevel = 5153960755200,
		incomeMult = 1e36,
		theme = {
			ground = rgb(98, 86, 70),
			wall = rgb(116, 94, 74),
			lip = rgb(122, 142, 72),
			accent = rgb(70, 60, 50),
			water = rgb(44, 38, 40),
			waterMaterial = Glass,
			decor = {
				{ kit = "Bones", count = 5, colors = { bone = rgb(236, 226, 200) } },
				{ kit = "TreePalm", count = 4, colors = { trunk = rgb(120, 96, 70), leaves = rgb(80, 140, 60), fruit = rgb(120, 96, 70) } },
				{ kit = "CrystalGlow", count = 4, colors = { crystal = rgb(255, 170, 40) } },
			},
		},
		indexReward = { luck = 7, income = 0.65 },
	},
	{
		id = "SpookyHollow",
		name = "Spooky Hollow",
		reachLevel = 41231686041600,
		incomeMult = 1e39,
		theme = {
			ground = rgb(76, 88, 78),
			wall = rgb(86, 76, 100),
			lip = rgb(116, 96, 140),
			accent = rgb(60, 50, 70),
			water = rgb(96, 64, 140),
			waterMaterial = Glass,
			decor = {
				{ kit = "Gravestone", count = 7, colors = { stone = rgb(150, 150, 160), moss = rgb(90, 130, 70) } },
				{ kit = "TreeDead", count = 4, colors = { trunk = rgb(50, 42, 52) } },
				{ kit = "Pumpkin", count = 4, colors = { body = rgb(255, 120, 20), stem = rgb(60, 90, 40) } },
			},
		},
		indexReward = { luck = 8, income = 0.7 },
	},
	{
		id = "DiamondVault",
		name = "Diamond Vault",
		reachLevel = 329853488332800,
		incomeMult = 1e42,
		theme = {
			ground = rgb(206, 222, 242),
			wall = rgb(112, 122, 164),
			lip = rgb(232, 234, 255),
			accent = rgb(90, 100, 140),
			water = rgb(130, 230, 255),
			waterMaterial = Neon,
			decor = {
				{ kit = "Gem", count = 6, colors = { gem = rgb(130, 230, 255), shine = rgb(240, 255, 255) } },
				{ kit = "GoldPile", count = 4, colors = { gold = rgb(255, 200, 50) } },
				{ kit = "CrystalGlow", count = 4, colors = { crystal = rgb(255, 120, 220) } },
			},
		},
		indexReward = { luck = 10, income = 0.8 },
	},
} :: any

local byId: { [string]: Biome } = {}
for i, biome in list do
	biome.order = i
	byId[biome.id] = biome
end

local BIOME_LENGTH = 200 -- studs of water per biome along the canyon (was 80: the user wanted a much farther first cast)

return {
	list = list,
	byId = byId,
	starter = list[1].id,
	biomeLength = BIOME_LENGTH,
	laneLength = BIOME_LENGTH * #list,
	-- Strength at which a full-power cast reaches the very end of the canyon.
	maxStrength = list[#list].reachLevel * 1.5,
	-- Distance (studs from the dock edge) where a biome's band starts.
	bandStart = function(order: number): number
		return (order - 1) * BIOME_LENGTH
	end,
	-- The biome a cast landing `distance` studs from the dock ends up in.
	biomeAtDistance = function(distance: number): Biome
		return list[math.clamp(math.floor(distance / BIOME_LENGTH) + 1, 1, #list)]
	end,
}
