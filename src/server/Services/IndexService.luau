--[[
	The Index (collection book): records every critter + mutation a player has ever caught.
	Completing a biome's page (every critter, any mutation) grants that biome's permanent
	luck/income bonus - computed live by Economy.indexBonus, so nothing extra is stored.
	The Index survives rebirths.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Critters = require(Shared.Config.Critters)
local Economy = require(Shared.Economy)

local IndexService = {}

local services

-- Records a discovery. Returns (isNewCritter, isNewMutationForCritter).
function IndexService.discover(player: Player, critterId: string, mutationId: string): (boolean, boolean)
	local data = services.DataService.get(player)
	local critter = Critters.byId[critterId]
	if not data or not critter then
		return false, false
	end

	local wasComplete = Economy.isBiomeIndexComplete(data, critter.biome)
	local entry = data.index[critterId]
	local isNewCritter = entry == nil
	if not entry then
		entry = {}
		data.index[critterId] = entry
	end
	local isNewMutation = not entry[mutationId]
	entry[mutationId] = true

	if not wasComplete and Economy.isBiomeIndexComplete(data, critter.biome) then
		local biome = Biomes.byId[critter.biome]
		services.NotifyService.send(
			player,
			("%s Index complete! Permanent +%sx Luck and +%d%% income"):format(
				biome.name,
				tostring(biome.indexReward.luck),
				math.floor(biome.indexReward.income * 100 + 0.5)
			),
			Color3.fromRGB(120, 255, 160)
		)
		services.PlotService.renderAll(player) -- income labels changed
	end

	return isNewCritter, isNewMutation
end

function IndexService.init(allServices)
	services = allServices
end

function IndexService.start() end

return IndexService
