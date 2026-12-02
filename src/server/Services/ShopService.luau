--[[
	Cash purchases: upgrades (the punching bag included, which is what earns the Strength that reaches new
	biomes) and aquarium capacity.
	All prices are validated here.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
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
	services.NotifyService.send(player, "Aquarium capacity increased!", Color3.fromRGB(120, 255, 160))
	services.DataService.markChanged(player)
end

-- There is no biome shop any more: a biome opens when Strength lets a cast reach it, and the first
-- cast that lands there unlocks it for good (FishingService).
local function onPurchaseRequest(player: Player, kind: unknown, id: unknown)
	if kind == "upgrade" and type(id) == "string" then
		ShopService.buyUpgrade(player, id)
	elseif kind == "slot" then
		ShopService.buySlot(player)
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
