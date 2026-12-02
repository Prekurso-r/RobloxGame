--[[
	Pure game-math shared by server and client. The server is authoritative; the client uses the
	same functions only for display (costs, previews).
]]

local Config = script.Parent.Config
local Biomes = require(Config.Biomes)
local Critters = require(Config.Critters)
local Mutations = require(Config.Mutations)
local Upgrades = require(Config.Upgrades)
local Progression = require(Config.Progression)

local Economy = {}

export type CritterEntry = { id: string, mutation: string, size: number }

export type EventMultipliers = { luck: number, mutationLuck: number, biteSpeed: number }

local NO_EVENT: EventMultipliers = { luck = 1, mutationLuck = 1, biteSpeed = 1 }
Economy.NO_EVENT = NO_EVENT

-- Upgrades --------------------------------------------------------------------------------------

function Economy.upgradeLevel(data, upgradeId: string): number
	return data.upgrades[upgradeId] or 0
end

function Economy.upgradeCost(upgradeId: string, level: number): number
	local upgrade = Upgrades.byId[upgradeId]
	return upgrade.baseCost * upgrade.growth ^ level
end

-- Casting -----------------------------------------------------------------------------------------
-- A cast travels some distance down the lane and the distance picks the biome (Biomes.biomeAtDistance).
-- Strength sets the farthest a full-power cast can go; the power meter sets how much of that you use.

-- Strength points one punch gives at a punching bag level (before the 2x QTE buff).
function Economy.punchAt(level: number): number
	local bag = Upgrades.byId.PunchBag
	return (bag.baseValue :: number) * (1 + bag.perLevel) ^ level
end

function Economy.punchStrength(data): number
	return Economy.punchAt(Economy.upgradeLevel(data, "PunchBag"))
end

-- How far (studs from the dock edge) a FULL-power cast travels at a Strength amount. Linear between
-- anchors: 0 Strength reaches Progression.Fishing.startReach, and each biome's reachLevel reaches
-- just inside that biome's band, so earning that Strength is what opens the biome. The last stretch
-- runs from the final biome's Strength to the end of the lane at Biomes.maxStrength.
function Economy.reachDistance(level: number): number
	local cfg = Progression.Fishing
	local prevLevel, prevDistance = 0, cfg.startReach
	for order = 2, #Biomes.list do
		local anchorLevel = Biomes.list[order].reachLevel
		local anchorDistance = Biomes.bandStart(order) + cfg.reachInside
		if level <= anchorLevel then
			return prevDistance + (anchorDistance - prevDistance) * (level - prevLevel) / (anchorLevel - prevLevel)
		end
		prevLevel, prevDistance = anchorLevel, anchorDistance
	end
	local maxLevel = Biomes.maxStrength
	local endDistance = Biomes.laneLength - cfg.edgeMargin
	return prevDistance + (endDistance - prevDistance) * math.min(1, (level - prevLevel) / (maxLevel - prevLevel))
end

function Economy.maxCastDistance(data): number
	return math.max(Progression.Fishing.minCast, Economy.reachDistance(Economy.upgradeLevel(data, "Strength")))
end

-- Distance of a cast at `power` (0..1, the hold-and-release meter): from minCast up to the full reach.
function Economy.castDistance(data, power: number): number
	local minCast = Progression.Fishing.minCast
	return minCast + (Economy.maxCastDistance(data) - minCast) * math.clamp(power, 0, 1)
end

-- Seconds the bobber is in the air for a cast of `distance` studs.
function Economy.flightTime(distance: number): number
	local cfg = Progression.Fishing
	return cfg.flightBase + cfg.flightPerStud * distance
end

-- The next biome Strength has not reached yet and how much more Strength it needs, or nil once the
-- whole lane is in reach.
function Economy.nextBiomeLevels(data): (Biomes.Biome?, number)
	local level = Economy.upgradeLevel(data, "Strength")
	for _, biome in Biomes.list do
		if biome.reachLevel > level then
			return biome, biome.reachLevel - level
		end
	end
	return nil, 0
end

-- Index -----------------------------------------------------------------------------------------

function Economy.isBiomeIndexComplete(data, biomeId: string): boolean
	for _, critter in Critters.listByBiome[biomeId] do
		if not data.index[critter.id] then
			return false
		end
	end
	return true
end

function Economy.indexBonus(data): { luck: number, income: number }
	local luck, income = 0, 0
	for _, biome in Biomes.list do
		if Economy.isBiomeIndexComplete(data, biome.id) then
			luck += biome.indexReward.luck
			income += biome.indexReward.income
		end
	end
	return { luck = luck, income = income }
end

-- Multipliers -----------------------------------------------------------------------------------

function Economy.rebirthIncomeMultiplier(rebirths: number): number
	return Progression.Rebirth.incomeMultPerRebirth ^ rebirths
end

function Economy.globalIncomeMultiplier(data): number
	return Economy.rebirthIncomeMultiplier(data.rebirths) * (1 + Economy.indexBonus(data).income)
end

-- Luck is a MULTIPLIER on every rarity roll (a tier with base odds "1 in N" hits with chance luck / N),
-- and it multiplies up from its sources (2026-12-02: the base odds were raised to 1 in hundreds of
-- thousands and billions, so luck now reaches millions and billions too):
--   Lucky Bait   x(1 + perLevel) for every level
--   Rebirth      x(1 + luckPerRebirth * rebirths)
--   Index pages  x(1 + the sum of the finished pages' luck rewards)
--   events       x2 .. x5 while one is running
function Economy.baitLuck(level: number): number
	return (1 + Upgrades.byId.Bait.perLevel) ^ level
end

-- Returns total luck plus a breakdown for the UI.
function Economy.luck(data, event: EventMultipliers?)
	local ev = event or NO_EVENT
	local bait = Economy.baitLuck(Economy.upgradeLevel(data, "Bait"))
	local rebirth = 1 + data.rebirths * Progression.Rebirth.luckPerRebirth
	local index = 1 + Economy.indexBonus(data).luck
	return bait * rebirth * index * ev.luck, {
		base = 1,
		bait = bait,
		rebirth = rebirth,
		index = index,
		event = ev.luck,
	}
end

function Economy.mutationLuck(data, event: EventMultipliers?): number
	local ev = event or NO_EVENT
	local luck = Economy.luck(data, NO_EVENT)
	-- 1 at luck 1, about 10 at luck 1e9: luck helps mutations but they stay special (a square root would
	-- make every catch a Galaxy once luck is in the billions).
	return (1 + math.log10(math.max(1, luck))) * ev.mutationLuck
end

function Economy.biteTime(data, event: EventMultipliers?): number
	local ev = event or NO_EVENT
	local cfg = Progression.Fishing
	local level = Economy.upgradeLevel(data, "ReelSpeed")
	local t = cfg.baseBiteTime * (1 - Upgrades.byId.ReelSpeed.perLevel) ^ level / ev.biteSpeed
	return math.max(cfg.minBiteTime, t)
end

-- Size multiplier for a new catch: random spread, skewed small, scaled by Rod Power.
function Economy.rollSize(data, rng: Random): number
	local level = Economy.upgradeLevel(data, "RodPower")
	local spread = 0.6 + rng:NextNumber() ^ 3 * 1.4 -- 0.6 .. 2.0, mostly near the bottom
	local size = spread * (1 + level * Upgrades.byId.RodPower.perLevel)
	return math.floor(size * 100 + 0.5) / 100
end

-- Income ----------------------------------------------------------------------------------------

-- $/s of one critter before global multipliers (rebirth, index).
function Economy.critterBaseIncome(entry: CritterEntry): number
	local critter = Critters.byId[entry.id]
	if not critter then
		return 0
	end
	local mutation = Mutations.byId[entry.mutation] or Mutations.byId.Normal
	return critter.income * mutation.multiplier * entry.size
end

function Economy.critterIncome(data, entry: CritterEntry): number
	return Economy.critterBaseIncome(entry) * Economy.globalIncomeMultiplier(data)
end

function Economy.totalIncome(data): number
	local sum = 0
	for _, entry in data.critters do
		sum += Economy.critterBaseIncome(entry)
	end
	return sum * Economy.globalIncomeMultiplier(data)
end

function Economy.sellValue(data, entry: CritterEntry): number
	return Economy.critterIncome(data, entry) * Progression.Plot.sellSeconds
end

-- Plot ------------------------------------------------------------------------------------------

function Economy.slotCost(currentSlots: number): number
	local cfg = Progression.Plot
	return cfg.slotBaseCost * cfg.slotCostGrowth ^ (currentSlots - cfg.startSlots)
end

function Economy.critterCount(data): number
	local count = 0
	for _ in data.critters do
		count += 1
	end
	return count
end

-- Rebirth ---------------------------------------------------------------------------------------

-- The deepest unlocked biome (rebirth cost scales with it).
function Economy.deepestBiome(data)
	local deepest = Biomes.list[1]
	for _, biome in Biomes.list do
		if data.biomes[biome.id] then
			deepest = biome
		end
	end
	return deepest
end

function Economy.rebirthCost(data): number
	local cfg = Progression.Rebirth
	local multiplier = 1
	for i = 0, data.rebirths - 1 do
		multiplier *= cfg.growthEnd + (cfg.growthStart - cfg.growthEnd) * cfg.growthDecay ^ i
	end
	return cfg.baseCost * Economy.deepestBiome(data).incomeMult ^ cfg.depthExponent * multiplier
end

return Economy
