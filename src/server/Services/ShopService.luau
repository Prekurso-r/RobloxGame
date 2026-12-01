--[[
	Cash purchases: upgrades, tank slots and biome unlocks. All prices are validated here.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Upgrades = require(Shared.Config.Upgrades)
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)
local Remotes = require(Shared.Remotes)

local ShopService = {}

local services

local function cantAfford(player: Player, cost: number)
	services.NotifyService.send(player, "You need " .. BigNum.formatMoney(cost), Color3.fromRGB(255, 120, 120))
end

function ShopService.buyUpgrade(player: Player, upgradeId: string)
	local data = services.DataService.get(player)
	local upgrade = Upgrades.byId[upgradeId]
	if not data or not upgrade then
		return
	end
	local level = Economy.upgradeLevel(data, upgradeId)
	if level >= upgrade.maxLevel then
		services.NotifyService.send(player, upgrade.name .. " is maxed!")
		return
	end
	local cost = Economy.upgradeCost(upgradeId, level)
	if not services.EconomyService.trySpend(player, cost) then
		cantAfford(player, cost)
		return
	end
	data.upgrades[upgradeId] = level + 1
	services.DataService.markChanged(player)
end

function ShopService.buySlot(player: Player)
	local data = services.DataService.get(player)
	if not data then
		return
	end
	if data.slots >= Progression.Plot.maxSlots then
		services.NotifyService.send(player, "Your aquarium is fully expanded!")
		return
	end
	local cost = Economy.slotCost(data.slots)
	if not services.EconomyService.trySpend(player, cost) then
		cantAfford(player, cost)
		return
	end
	data.slots += 1
	services.PlotService.renderSlot(player, data.slots)
	services.PlotService.renderSlot(player, data.slots + 1)
	services.NotifyService.send(player, "New tank unlocked!", Color3.fromRGB(120, 255, 160))
	services.DataService.markChanged(player)
end

function ShopService.buyBiome(player: Player, biomeId: string)
	local data = services.DataService.get(player)
	local biome = Biomes.byId[biomeId]
	if not data or not biome or data.biomes[biomeId] then
		return
	end
	-- Biomes unlock in order.
	local previous = Biomes.list[biome.order - 1]
	if previous and not data.biomes[previous.id] then
		services.NotifyService.send(player, "Unlock " .. previous.name .. " first!")
		return
	end
	if not services.EconomyService.trySpend(player, biome.unlockCost) then
		cantAfford(player, biome.unlockCost)
		return
	end
	data.biomes[biomeId] = true
	services.NotifyService.send(player, biome.name .. " unlocked!", Color3.fromRGB(120, 255, 160))
	services.DataService.markChanged(player)
end

local function onPurchaseRequest(player: Player, kind: unknown, id: unknown)
	if kind == "upgrade" and type(id) == "string" then
		ShopService.buyUpgrade(player, id)
	elseif kind == "slot" then
		ShopService.buySlot(player)
	elseif kind == "biome" and type(id) == "string" then
		ShopService.buyBiome(player, id)
	end
end

function ShopService.init(allServices)
	services = allServices
end

function ShopService.start()
	Remotes.get("PurchaseRequest").OnServerEvent:Connect(onPurchaseRequest)
	Remotes.get("SellSlot").OnServerEvent:Connect(function(player, slot)
		if type(slot) == "number" and slot == math.floor(slot) then
			services.PlotService.sellSlot(player, slot)
		end
	end)
end

return ShopService
