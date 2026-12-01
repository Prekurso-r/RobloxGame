--[[
	Passive income and client state sync.

	- Every second: each player earns the sum of their critters' $/s, and gets a CashTick so the
	  client can animate the counter smoothly between ticks.
	- Whenever data changes (DataService.markChanged), the player gets a full StateUpdated snapshot.
	- Maintains leaderstats (formatted Cash + Rebirths) for the player list.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)
local Remotes = require(Shared.Remotes)

local EconomyService = {}

local services
local stateRemote: RemoteEvent
local cashTickRemote: RemoteEvent
local leaderstats: { [Player]: { cash: StringValue, rebirths: IntValue } } = {}

local function buildSnapshot(player: Player, data)
	local event = services.LuckEventService.getMultipliers()
	local luck, luckBreakdown = Economy.luck(data, event)
	local free = services.PlotService.freeSlot(data)
	local _, weakestIncome = services.PlotService.weakestSlot(data)
	return {
		cash = data.cash,
		income = Economy.totalIncome(data),
		incomeMultiplier = Economy.globalIncomeMultiplier(data),
		rebirths = data.rebirths,
		rebirthCost = Economy.rebirthCost(data),
		upgrades = data.upgrades,
		biomes = data.biomes,
		slots = data.slots,
		critterCount = Economy.critterCount(data),
		plotFull = free == nil,
		weakestBaseIncome = if weakestIncome == math.huge then 0 else weakestIncome,
		index = data.index,
		luck = luck,
		luckBreakdown = luckBreakdown,
		mutationLuck = Economy.mutationLuck(data, event),
		biteTime = Economy.biteTime(data, event),
		stats = data.stats,
		tutorialDone = data.tutorialDone,
		starterCatches = data.starterCatches,
		userId = player.UserId,
	}
end

function EconomyService.sync(player: Player)
	local data = services.DataService.get(player)
	if not data then
		return
	end
	stateRemote:FireClient(player, buildSnapshot(player, data))
	local stats = leaderstats[player]
	if stats then
		stats.cash.Value = BigNum.format(data.cash)
		stats.rebirths.Value = data.rebirths
	end
end

function EconomyService.syncAll()
	for _, player in Players:GetPlayers() do
		EconomyService.sync(player)
	end
end

function EconomyService.addCash(player: Player, amount: number)
	local data = services.DataService.get(player)
	if data then
		data.cash += amount
		data.totalEarned += amount
	end
end

-- Spends cash if the player can afford it. Returns true on success.
function EconomyService.trySpend(player: Player, amount: number): boolean
	local data = services.DataService.get(player)
	if not data or amount ~= amount or data.cash < amount then
		return false
	end
	data.cash -= amount
	return true
end

local function createLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local cash = Instance.new("StringValue")
	cash.Name = "Cash"
	cash.Parent = folder
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = folder
	folder.Parent = player
	leaderstats[player] = { cash = cash, rebirths = rebirths }
end

function EconomyService.init(allServices)
	services = allServices
	stateRemote = Remotes.get("StateUpdated")
	cashTickRemote = Remotes.get("CashTick")
end

function EconomyService.start()
	services.DataService.onLoaded(function(player)
		createLeaderstats(player)
		EconomyService.sync(player)
	end)
	services.DataService.onChanged(EconomyService.sync)
	-- A snapshot sent before the client connected is lost, so clients ask once they are listening.
	Remotes.get("ClientReady").OnServerEvent:Connect(EconomyService.sync)

	Players.PlayerRemoving:Connect(function(player)
		leaderstats[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = services.DataService.get(player)
				if data then
					local income = Economy.totalIncome(data)
					data.cash += income
					data.totalEarned += income
					cashTickRemote:FireClient(player, data.cash, income)
					local stats = leaderstats[player]
					if stats then
						stats.cash.Value = BigNum.format(data.cash)
					end
				end
			end
		end
	end)
end

return EconomyService
