--[[
	Loads, holds and saves player data with DataStoreService.

	- Data is loaded once on join and kept in memory; other services mutate it directly through
	  DataService.get(player), then call markChanged(player) so the client gets a fresh snapshot.
	- Autosaves periodically, on leave, and on server shutdown.
	- In Studio without "Enable Studio Access to API Services", data runs in memory only.
	- In a live server, if loading fails the player is kicked rather than risking an overwrite.

	Note: there is no cross-server session lock. If players hop servers very quickly, the older
	server's final save can land after the new server's load. Consider ProfileStore if that matters.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Progression = require(Shared.Config.Progression)

local STORE_NAME = "CastACritter_PlayerData_v1"
local AUTOSAVE_INTERVAL = 120
local DATA_VERSION = 4

local DataService = {}

local store: DataStore?
local profiles: { [Player]: any } = {}
local saveEnabled: { [Player]: boolean } = {}
local loadedCallbacks: { (Player, any) -> () } = {}
local releaseHooks: { (Player, any) -> () } = {}
local changedCallbacks: { (Player) -> () } = {}

local function defaultData()
	return {
		version = DATA_VERSION,
		cash = 0,
		totalEarned = 0,
		rebirths = 0,
		upgrades = {},
		biomes = { [Biomes.starter] = true },
		slots = Progression.Plot.startSlots,
		critters = {}, -- [tostring(slot)] = { id, mutation, size }
		inventory = {}, -- kept but not placed yet: { { uid, id, mutation, size } } (InventoryService)
		nextUid = 0,
		index = {}, -- [critterId] = { [mutationId] = true }
		stats = { casts = 0, catches = 0 },
		starterCatches = 0, -- scripted "Starter Gift" catches used so far (Progression.Tutorial)
		tutorialDone = false,
	}
end

-- Fill in any keys added to defaultData() since the player's data was saved.
local function reconcile(target, template)
	for key, value in template do
		if target[key] == nil then
			target[key] = if type(value) == "table" then table.clone(value) else value
		elseif type(value) == "table" and type(target[key]) == "table" and next(value) ~= nil then
			reconcile(target[key], value)
		end
	end
	return target
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function save(player: Player)
	local data = profiles[player]
	if not data or not saveEnabled[player] or not store then
		return
	end
	local ok, err
	for attempt = 1, 3 do
		ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(keyFor(player), function()
				return data
			end)
		end)
		if ok then
			return
		end
		task.wait(attempt)
	end
	warn(("[DataService] Failed to save %s: %s"):format(player.Name, tostring(err)))
end

local function load(player: Player)
	local data
	local loadOk = false

	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return (store :: DataStore):GetAsync(keyFor(player))
			end)
			if ok then
				data = result
				loadOk = true
				break
			end
			warn(("[DataService] Load attempt %d for %s failed: %s"):format(attempt, player.Name, tostring(result)))
			task.wait(attempt)
		end
	end

	if not loadOk then
		if RunService:IsStudio() then
			warn("[DataService] DataStores unavailable in Studio - using in-memory data (nothing will save).")
		else
			player:Kick("Your data failed to load. Please rejoin in a moment.")
			return
		end
	end

	if not player.Parent then
		return -- left while loading
	end

	if data and (data.version or 1) < 2 then
		-- Saves from before the tutorial existed: nothing to teach, no gifts owed.
		if (data.stats and data.stats.catches or 0) > 0 then
			data.tutorialDone = true
			data.starterCatches = #Progression.Tutorial.starterRarities
		end
		data.version = 2
	end
	if data and (data.version or 1) < 3 then
		-- Saves from before Strength: biomes used to be cash gates. Give the Strength level that reaches
		-- the deepest biome they had unlocked, so nobody loses ground.
		local deepest = 1
		for _, biome in Biomes.list do
			if data.biomes and data.biomes[biome.id] then
				deepest = biome.order
			end
		end
		data.upgrades = data.upgrades or {}
		data.upgrades.Strength = 0 -- (version 4 below turns this into points)
		data.version = 3
	end
	if data and (data.version or 1) < 4 then
		-- Strength used to be a purchased level; it is Strength points earned by punching now. Keep every
		-- biome the player had by giving the points that reach the deepest one.
		local deepest = 1
		for _, biome in Biomes.list do
			if data.biomes and data.biomes[biome.id] then
				deepest = biome.order
			end
		end
		data.upgrades = data.upgrades or {}
		data.upgrades.Strength = Biomes.list[deepest].reachLevel
		data.version = 4
	end
	profiles[player] = reconcile(data or defaultData(), defaultData())
	saveEnabled[player] = loadOk

	for _, callback in loadedCallbacks do
		task.spawn(callback, player, profiles[player])
	end
end

function DataService.get(player: Player)
	return profiles[player]
end

-- Runs callback for every player whose data loads (including ones already loaded).
function DataService.onLoaded(callback: (Player, any) -> ())
	table.insert(loadedCallbacks, callback)
	for player, data in profiles do
		task.spawn(callback, player, data)
	end
end

-- Runs before a leaving player's final save (e.g. to resolve a pending catch).
function DataService.onRelease(callback: (Player, any) -> ())
	table.insert(releaseHooks, callback)
end

function DataService.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

function DataService.markChanged(player: Player)
	for _, callback in changedCallbacks do
		task.spawn(callback, player)
	end
end

local releasing: { [Player]: boolean } = {}

local function release(player: Player)
	local data = profiles[player]
	if not data or releasing[player] then
		return
	end
	releasing[player] = true
	for _, hook in releaseHooks do
		local ok, err = pcall(hook, player, data)
		if not ok then
			warn("[DataService] Release hook error: " .. tostring(err))
		end
	end
	save(player)
	profiles[player] = nil
	saveEnabled[player] = nil
	releasing[player] = nil
end

function DataService.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] Could not open DataStore: " .. tostring(result))
	end
end

function DataService.start()
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(release)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player in profiles do
				task.spawn(save, player)
			end
		end
	end)

	game:BindToClose(function()
		local remaining = 0
		for player in profiles do
			remaining += 1
			task.spawn(function()
				release(player)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + 25
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
