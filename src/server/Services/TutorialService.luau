--[[
	First-time tutorial (about 45 seconds): the client walks the player through casting and keeping
	their first three catches, which are scripted "Starter Gift" rarities (see FishingService and
	Progression.Tutorial). This service only does the server-authoritative parts:

		"start"   move the player to the first pond with the rod in hand
		"skip"    mark the tutorial finished (the Starter Gifts still apply to the first catches)
		"finish"  mark it finished once all gifts are used, and bring the player home to see their tanks
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Progression = require(Shared.Config.Progression)
local Remotes = require(Shared.Remotes)

local TutorialService = {}

local services

local function equipRod(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rod = player:FindFirstChild("Backpack") and player.Backpack:FindFirstChild("Rod")
	if humanoid and rod then
		humanoid:EquipTool(rod)
	end
end

local function onAction(player: Player, action: unknown)
	local data = services.DataService.get(player)
	if not data or data.tutorialDone then
		return
	end

	if action == "start" then
		if services.FishingService.isBusy(player) then
			return
		end
		services.WorldService.teleportToBiome(player, Biomes.starter)
		equipRod(player)
	elseif action == "skip" then
		data.tutorialDone = true
		services.DataService.markChanged(player)
	elseif action == "finish" then
		if data.starterCatches < #Progression.Tutorial.starterRarities or services.FishingService.isBusy(player) then
			return
		end
		data.tutorialDone = true
		services.PlotService.teleportHome(player)
		services.DataService.markChanged(player)
	end
end

function TutorialService.init(allServices)
	services = allServices
end

function TutorialService.start()
	Remotes.get("TutorialAction").OnServerEvent:Connect(onAction)
end

return TutorialService
