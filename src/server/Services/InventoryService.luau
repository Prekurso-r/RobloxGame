--[[
	The bag: critters a player has kept but not yet put in a tank. Keeping a catch puts it here (never
	straight into a tank); the player carries it to their aquarium and places it themselves (an empty
	tank's prompt, see PlotService).

	Saved as data.inventory = { { uid, id, mutation, size } } (uid is unique per player). Every entry
	is also a Tool in the player's Backpack, so the bag is the hotbar: hold a critter to place it.
	The bag holds Progression.Plot.bagSize critters; a catch that does not fit can only be sold.
	Rebirth empties it, like the tanks. The sell shop by the dock (WorldService) sells from it:
	the critter in your hand, or the whole bag.
]]

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local Mutations = require(Shared.Config.Mutations)
local Progression = require(Shared.Config.Progression)
local CritterModel = require(Shared.CritterModel)
local FishRig = require(Shared.FishRig)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)

local InventoryService = {}

local services

function InventoryService.count(data): number
	return #data.inventory
end

function InventoryService.isFull(data): boolean
	return #data.inventory >= Progression.Plot.bagSize
end

local function title(entry): string
	local name = Critters.byId[entry.id].name
	if entry.mutation ~= "Normal" then
		return Mutations.byId[entry.mutation].name .. " " .. name
	end
	return name
end

local function attachToHandle(handle: BasePart, part: BasePart)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
end

-- A held fish attaches at its root so its fins and tail can keep moving.
local function makeTool(entry): Tool
	local tool = Instance.new("Tool")
	tool.Name = title(entry)
	tool.ToolTip = "Place it in an empty tank"
	tool.CanBeDropped = false
	tool:SetAttribute("CritterUid", entry.uid)
	-- What the bag UI draws (the critter's model and its name in its rarity colour, Hotbar).
	tool:SetAttribute("CritterId", entry.id)
	tool:SetAttribute("Mutation", entry.mutation)
	tool:SetAttribute("Size", entry.size)
	tool.Grip = CFrame.new(0, -0.6, -1.4)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.6, 0.6, 0.6)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local critter = Critters.byId[entry.id]
	local model = CritterModel.build(critter, entry.mutation, 0.7 / critter.scale)
	CollectionService:RemoveTag(model, "SwimCritter") -- held, not swimming in a tank
	model:PivotTo(handle.CFrame * CFrame.Angles(0, math.pi / 2, 0))
	if model:HasTag(FishRig.TAG) then
		local root = assert(model.PrimaryPart, "Fish rig has no root")
		attachToHandle(handle, root)
	else
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then attachToHandle(handle, part) end
		end
	end
	model.Parent = tool
	return tool
end

-- Makes the Backpack (and a held critter) match data.inventory.
function InventoryService.sync(player: Player)
	local data = services.DataService.get(player)
	local backpack = player:FindFirstChild("Backpack")
	if not data or not backpack then
		return
	end
	local wanted: { [string]: any } = {}
	for _, entry in data.inventory do
		wanted[entry.uid] = entry
	end
	local have: { [string]: boolean } = {}
	for _, container in { backpack, player.Character } do
		if container then
			for _, tool in container:GetChildren() do
				local uid = tool:IsA("Tool") and tool:GetAttribute("CritterUid")
				if uid then
					if wanted[uid] and not have[uid] then
						have[uid] = true
					else
						tool:Destroy()
					end
				end
			end
		end
	end
	for _, entry in data.inventory do
		if not have[entry.uid] then
			makeTool(entry).Parent = backpack
		end
	end
end

-- Adds a kept catch. Returns false when the bag is full.
function InventoryService.add(player: Player, entry): boolean
	local data = services.DataService.get(player)
	if not data or InventoryService.isFull(data) then
		return false
	end
	data.nextUid = (data.nextUid or 0) + 1
	table.insert(data.inventory, { uid = tostring(data.nextUid), id = entry.id, mutation = entry.mutation, size = entry.size })
	InventoryService.sync(player)
	return true
end

-- Takes a critter out of the bag (to place it). Returns the entry, or nil.
function InventoryService.take(player: Player, uid: string)
	local data = services.DataService.get(player)
	if not data then
		return nil
	end
	for i, entry in data.inventory do
		if entry.uid == uid then
			table.remove(data.inventory, i)
			InventoryService.sync(player)
			return { id = entry.id, mutation = entry.mutation, size = entry.size }
		end
	end
	return nil
end

-- The critter the player is holding (uid), if any.
function InventoryService.held(player: Player): string?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local uid = tool and tool:GetAttribute("CritterUid")
	return if type(uid) == "string" then uid else nil
end

-- The sell shop by the dock -------------------------------------------------------------------------

local function sellEntries(player: Player, data, entries): number
	local total = 0
	for _, entry in entries do
		total += Economy.sellValue(data, entry)
	end
	services.EconomyService.addCash(player, total)
	services.DataService.markChanged(player)
	return total
end

-- Sells the critter in the player's hand.
function InventoryService.sellHeld(player: Player)
	local data = services.DataService.get(player)
	if not data then
		return
	end
	local uid = InventoryService.held(player)
	if not uid then
		local message = if #data.inventory == 0 then "Your bag is empty. Go catch a critter!" else "Hold a critter to sell it!"
		services.NotifyService.send(player, message)
		return
	end
	local entry = InventoryService.take(player, uid)
	if entry then
		local value = sellEntries(player, data, { entry })
		services.NotifyService.send(player, ("Sold %s for %s"):format(title(entry), BigNum.formatMoney(value)))
	end
end

-- Sells everything in the bag.
function InventoryService.sellAll(player: Player)
	local data = services.DataService.get(player)
	if not data then
		return
	end
	if #data.inventory == 0 then
		services.NotifyService.send(player, "Your bag is empty. Go catch a critter!")
		return
	end
	local entries = table.clone(data.inventory)
	table.clear(data.inventory)
	InventoryService.sync(player)
	local value = sellEntries(player, data, entries)
	services.NotifyService.send(player, ("Sold %d critters for %s"):format(#entries, BigNum.formatMoney(value)))
end

function InventoryService.clear(player: Player)
	local data = services.DataService.get(player)
	if data then
		table.clear(data.inventory)
		InventoryService.sync(player)
	end
end

function InventoryService.init(allServices)
	services = allServices
end

function InventoryService.start()
	services.DataService.onLoaded(function(player)
		player.CharacterAdded:Connect(function()
			player:WaitForChild("Backpack", 10)
			InventoryService.sync(player)
		end)
		if player.Character then
			InventoryService.sync(player)
		end
	end)
end

return InventoryService
