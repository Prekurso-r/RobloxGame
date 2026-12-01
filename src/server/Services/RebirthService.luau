--[[
	Rebirth: pay the rebirth cost to reset progress for a permanent income multiplier and luck.

	Reset: cash, upgrades, critters on the plot.
	Kept:  rebirth count, tank slots, Index, unlocked biomes.

	Cost: see Economy.rebirthCost - cheap and quick at first, easing to a plateau, scaled by your
	deepest unlocked biome.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)
local Remotes = require(Shared.Remotes)

local RebirthService = {}

local services

function RebirthService.rebirth(player: Player)
	local data = services.DataService.get(player)
	if not data then
		return
	end
	if services.FishingService.isBusy(player) then
		services.NotifyService.send(player, "Finish your current catch first!")
		return
	end
	local cost = Economy.rebirthCost(data)
	if data.cash < cost then
		services.NotifyService.send(player, "Rebirth costs " .. BigNum.formatMoney(cost), Color3.fromRGB(255, 120, 120))
		return
	end

	data.rebirths += 1
	data.cash = 0
	data.upgrades = {}
	services.PlotService.clearCritters(player)

	services.NotifyService.broadcast(
		("%s reached Rebirth %d! (%s income, +%s luck)"):format(
			player.DisplayName,
			data.rebirths,
			BigNum.formatMultiplier(Economy.rebirthIncomeMultiplier(data.rebirths)),
			tostring(data.rebirths * Progression.Rebirth.luckPerRebirth)
		),
		Color3.fromRGB(255, 200, 80)
	)
	services.PlotService.teleportHome(player)
	services.DataService.markChanged(player)
end

function RebirthService.init(allServices)
	services = allServices
end

function RebirthService.start()
	Remotes.get("RebirthRequest").OnServerEvent:Connect(RebirthService.rebirth)
end

return RebirthService
