--[[
	The core loop: cast -> wait for a bite -> roll (rarity, mutation, size) -> roulette on the
	client -> Keep or Sell.

	Everything is server-authoritative. The client only asks to cast and chooses Keep/Sell; the
	server checks the rod is equipped, the player is at a pond, the biome is unlocked, and decides
	the result before the roulette ever starts spinning.

	Per-player state machine:  idle -> waiting (bite timer) -> pending (result shown) -> idle
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local Roller = require(Shared.Roller)
local BigNum = require(Shared.BigNum)
local Remotes = require(Shared.Remotes)

local FishingService = {}

local ROD_NAME = "Rod"

type CastState = {
	phase: "waiting" | "pending",
	token: number,
	biome: string,
	entry: { id: string, mutation: string, size: number }?,
}

local services
local states: { [Player]: CastState } = {}
local tokens = 0
local rng = Random.new()

local remotes: { [string]: RemoteEvent } = {}

local function characterPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return root.Position
end

local function hasRodEquipped(player: Player): boolean
	local character = player.Character
	return character ~= nil and character:FindFirstChild(ROD_NAME) ~= nil
end

-- Returns the entry, the luck used, and whether it was a scripted Starter Gift.
local function roll(data, biomeId: string)
	local event = services.LuckEventService.getMultipliers()
	local luck = Economy.luck(data, event)

	local rarity
	local scriptedId = Progression.Tutorial.starterRarities[data.starterCatches + 1]
	if scriptedId then
		rarity = Rarities.byId[scriptedId]
		data.starterCatches += 1
	else
		rarity = Roller.pick(Rarities.rarestFirst, luck, rng)
	end
	local mutation = Roller.pick(Mutations.list, Economy.mutationLuck(data, event), rng)
	local critter = Critters.pick(biomeId, rarity.id, rng)
	return {
		id = critter.id,
		mutation = mutation.id,
		size = Economy.rollSize(data, rng),
	}, luck, scriptedId ~= nil
end

-- Keep the pending catch: into a free tank, otherwise replace the weakest critter if the new one
-- is better (the replaced one is sold), otherwise sell the new one.
local function keep(player: Player, data, entry)
	local name = Critters.byId[entry.id].name
	local slot = services.PlotService.freeSlot(data)
	if slot then
		services.PlotService.placeCritter(player, slot, entry)
		return ("%s added to your aquarium!"):format(name)
	end

	local weakest, weakestIncome = services.PlotService.weakestSlot(data)
	if weakest and Economy.critterBaseIncome(entry) > weakestIncome then
		local old = data.critters[tostring(weakest)]
		local value = Economy.sellValue(data, old)
		services.EconomyService.addCash(player, value)
		services.PlotService.placeCritter(player, weakest, entry)
		return ("%s replaced %s (sold for %s)"):format(name, Critters.byId[old.id].name, BigNum.formatMoney(value))
	end

	local value = Economy.sellValue(data, entry)
	services.EconomyService.addCash(player, value)
	return ("Aquarium full - %s sold for %s"):format(name, BigNum.formatMoney(value))
end

local function resolve(player: Player, action: string)
	local state = states[player]
	local data = services.DataService.get(player)
	if not state or state.phase ~= "pending" or not state.entry or not data then
		return
	end
	local entry = state.entry
	states[player] = nil

	local message
	if action == "sell" then
		local value = Economy.sellValue(data, entry)
		services.EconomyService.addCash(player, value)
		message = ("Sold %s for %s"):format(Critters.byId[entry.id].name, BigNum.formatMoney(value))
	else
		message = keep(player, data, entry)
	end

	if player.Parent then
		remotes.CatchResolved:FireClient(player, message)
		services.DataService.markChanged(player)
	end
end

local function cancel(player: Player, reason: string)
	local state = states[player]
	if state and state.phase == "waiting" then
		states[player] = nil
		remotes.CastCancelled:FireClient(player, reason)
	end
end

local function onCastRequest(player: Player)
	local data = services.DataService.get(player)
	if not data or states[player] then
		return
	end
	if not hasRodEquipped(player) then
		return
	end
	local position = characterPosition(player)
	if not position then
		return
	end
	local biomeId = services.WorldService.getFishingBiome(position)
	if not biomeId then
		services.NotifyService.send(player, "Stand next to a pond to cast!")
		return
	end
	if not data.biomes[biomeId] then
		services.NotifyService.send(player, Biomes.byId[biomeId].name .. " is locked.")
		return
	end

	tokens += 1
	local token = tokens
	local biteTime = Economy.biteTime(data, services.LuckEventService.getMultipliers())
	if data.starterCatches < #Progression.Tutorial.starterRarities then
		biteTime = math.min(biteTime, Progression.Tutorial.biteTime)
	end
	states[player] = { phase = "waiting", token = token, biome = biomeId }
	remotes.CastStarted:FireClient(player, { biome = biomeId, biteTime = biteTime })

	task.delay(biteTime, function()
		local state = states[player]
		if not state or state.token ~= token or state.phase ~= "waiting" then
			return
		end
		-- Must still be at the same pond with the rod out.
		local pos = characterPosition(player)
		local margin = Progression.Fishing.zoneMargin
		if not pos or not hasRodEquipped(player) or services.WorldService.getFishingBiome(pos, margin) ~= biomeId then
			cancel(player, "The critter got away!")
			return
		end

		local entry, luck, scripted = roll(data, biomeId)
		state.phase = "pending"
		state.entry = entry
		data.stats.casts += 1
		data.stats.catches += 1

		local critter = Critters.byId[entry.id]
		local rarity = Rarities.byId[critter.rarity]
		local mutation = Mutations.byId[entry.mutation]
		local isNewCritter, isNewMutation = services.IndexService.discover(player, entry.id, entry.mutation)

		local free = services.PlotService.freeSlot(data)
		local _, weakestIncome = services.PlotService.weakestSlot(data)
		local timeout = rarity.rollTime + Progression.Fishing.rouletteGrace + Progression.Fishing.decisionTimeout

		remotes.CastResult:FireClient(player, {
			biome = biomeId,
			critterId = entry.id,
			mutation = entry.mutation,
			size = entry.size,
			rarity = rarity.id,
			luck = luck,
			scripted = scripted, -- Starter Gift: the UI labels it instead of showing luck
			income = Economy.critterIncome(data, entry),
			sellValue = Economy.sellValue(data, entry),
			isNewCritter = isNewCritter,
			isNewMutation = isNewMutation,
			plotFull = free == nil,
			beatsWeakest = free == nil and Economy.critterBaseIncome(entry) > weakestIncome,
			timeout = timeout,
		})

		if rarity.announce or mutation.announce then
			local title = if mutation.id ~= "Normal" then mutation.name .. " " .. critter.name else critter.name
			services.NotifyService.broadcast(
				("%s caught a %s %s!"):format(player.DisplayName, rarity.name, title),
				if rarity.id == "Secret" then Color3.fromRGB(255, 255, 255) else rarity.color
			)
		end

		-- Auto-resolve if the player never answers.
		task.delay(timeout, function()
			local current = states[player]
			if current and current.token == token and current.phase == "pending" then
				resolve(player, "keep")
			end
		end)
	end)
end

local function onCatchDecision(player: Player, action: unknown)
	if action ~= "keep" and action ~= "sell" then
		return
	end
	resolve(player, action :: string)
end

local function giveRod(player: Player)
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack or backpack:FindFirstChild(ROD_NAME) then
		return
	end
	local tool = Instance.new("Tool")
	tool.Name = ROD_NAME
	tool.ToolTip = "Click near a pond to cast"
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -2.5, 0) * CFrame.Angles(math.rad(-30), 0, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 6, 0.4)
	handle.Color = Color3.fromRGB(120, 80, 45)
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Studs
	handle.BottomSurface = Enum.SurfaceType.Inlet
	handle.Parent = tool

	local reel = Instance.new("Part")
	reel.Name = "Reel"
	reel.Size = Vector3.new(0.8, 0.8, 0.8)
	reel.Color = Color3.fromRGB(60, 60, 70)
	reel.CanCollide = false
	reel.Massless = true
	reel.CFrame = handle.CFrame * CFrame.new(0.5, -1.5, 0)
	reel.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = reel
	weld.Parent = reel

	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Position = Vector3.new(0, 3, 0)
	tip.Parent = handle

	tool.Parent = backpack
end

function FishingService.isBusy(player: Player): boolean
	return states[player] ~= nil
end

function FishingService.init(allServices)
	services = allServices
	for _, name in { "CastRequest", "CatchDecision", "CastStarted", "CastResult", "CastCancelled", "CatchResolved" } do
		remotes[name] = Remotes.get(name)
	end
end

function FishingService.start()
	remotes.CastRequest.OnServerEvent:Connect(onCastRequest)
	remotes.CatchDecision.OnServerEvent:Connect(onCatchDecision)

	services.DataService.onLoaded(function(player)
		player.CharacterAdded:Connect(function()
			cancel(player, "")
			giveRod(player)
		end)
		if player.Character then
			giveRod(player)
		end
	end)

	-- A catch in progress is kept when the player leaves, before their data saves.
	services.DataService.onRelease(function(player)
		local state = states[player]
		if state and state.phase == "pending" then
			resolve(player, "keep")
		end
		states[player] = nil
	end)

	Players.PlayerRemoving:Connect(function(player)
		if states[player] and states[player].phase == "waiting" then
			states[player] = nil
		end
	end)
end

return FishingService
