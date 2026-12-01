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

-- Returns total luck plus a breakdown for the UI.
function Economy.luck(data, event: EventMultipliers?)
	local ev = event or NO_EVENT
	local bait = Economy.upgradeLevel(data, "Bait") * Upgrades.byId.Bait.perLevel
	local rebirth = data.rebirths * Progression.Rebirth.luckPerRebirth
	local index = Economy.indexBonus(data).luck
	local base = 1 + bait + rebirth + index
	return base * ev.luck, {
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
	return math.sqrt(luck) * ev.mutationLuck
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
