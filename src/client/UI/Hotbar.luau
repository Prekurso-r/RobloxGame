--[[
	The bag, drawn by the game instead of Roblox's backpack (2026-12-02, the user: "In the inventory,
	the caught fish model should be seen along with its name").

	  Hotbar  bottom centre: the rod, then the first critters you carry. Each slot is the critter's 3D
	          model (CritterView) with its name under it in its rarity's colour; the one in your hand
	          has a yellow outline. A click, a tap or keys 1-9 take it out or put it away. The last
	          slot is the Bag button with how full the bag is; it opens the Bag window.
	  Bag     (BagWindow) every critter you carry as a card, the same picture and name.

	The critters are the Tools InventoryService keeps in the Backpack; each carries its critter's
	id, mutation and size as attributes, so this reads nothing else.

		Hotbar.build(gui, menus)
		Hotbar.tools() -> { Tool }       the rod first, then the critters in the order they were caught
		Hotbar.equip(tool)               take it out (or put it away if it is already in hand)
		Hotbar.changed                   fires when the bag's contents or the tool in hand change
]]

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local Progression = require(Shared.Config.Progression)
local Icons = require(Shared.Icons)

local Chunk = require(script.Parent.Chunk)
local Layer = require(script.Parent.Layer)
local CritterView = require(script.Parent.CritterView)

local Hotbar = {}

local SLOT = 124
local GAP = 10
local CRITTER_SLOTS = 8
local YELLOW = Color3.fromRGB(255, 220, 40)
local KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
	Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine,
}

local player = Players.LocalPlayer
local changedEvent = Instance.new("BindableEvent")
Hotbar.changed = changedEvent.Event

-- Helpers shared with BagWindow --------------------------------------------------------------------

function Hotbar.rarityColor(rarityId: string): Color3
	if rarityId == "Secret" then
		return Color3.new(1, 1, 1)
	end
	return Rarities.byId[rarityId].color
end

-- The critter a bag Tool holds, or nil for the rod.
function Hotbar.critterOf(tool: Tool): (any, string)
	local id = tool:GetAttribute("CritterId")
	local critter = if typeof(id) == "string" then Critters.byId[id] else nil
	local mutation = tool:GetAttribute("Mutation")
	return critter, if typeof(mutation) == "string" then mutation else "Normal"
end

function Hotbar.title(critter, mutationId: string): string
	if mutationId ~= "Normal" and Mutations.byId[mutationId] then
		return Mutations.byId[mutationId].name .. " " .. critter.name
	end
	return critter.name
end

function Hotbar.tools(): { Tool }
	local rod: Tool? = nil
	local critters: { Tool } = {}
	for _, container in { player:FindFirstChild("Backpack"), player.Character } do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") then
					if child:GetAttribute("CritterUid") then
						table.insert(critters, child)
					elseif child.Name == "Rod" then
						rod = child
					end
				end
			end
		end
	end
	table.sort(critters, function(a, b)
		return (tonumber(a:GetAttribute("CritterUid")) or 0) < (tonumber(b:GetAttribute("CritterUid")) or 0)
	end)
	local list: { Tool } = {}
	if rod then
		table.insert(list, rod)
	end
	for _, tool in critters do
		table.insert(list, tool)
	end
	return list
end

local function held(): Tool?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Tool")
end

function Hotbar.equip(tool: Tool)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if tool.Parent == character then
		humanoid:UnequipTools()
	else
		humanoid:EquipTool(tool)
	end
end

-- The hotbar -----------------------------------------------------------------------------------------

type Slot = { button: Chunk.Button, outline: UIStroke, tool: Tool? }

local row: Frame
local cluster: Frame
local slots: { Slot } = {}
local bagButton: Chunk.Button
local bagCount: TextLabel
local shown: { Tool } = {}

local function slotLabel(parent: Instance, text: string, color: Color3)
	local name = Chunk.label(parent, text, {
		name = "Name",
		size = 18,
		stroke = 3,
		color = color,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -3),
		boxSize = UDim2.new(1, -8, 0, 24),
	})
	name.TextScaled = true
	name.TextWrapped = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 18
	cap.MinTextSize = 9
	cap.Parent = name
	name.ZIndex = 5
	return name
end

local function fillSlot(slot: Slot, index: number, tool: Tool?)
	local plate = slot.button.plate
	local content = plate:FindFirstChild("Content")
	if content then
		content:Destroy()
	end
	slot.tool = tool
	slot.button.root.Visible = tool ~= nil
	if not tool then
		return
	end
	local box = Chunk.frame(plate, "Content", UDim2.fromScale(1, 1))
	box.ZIndex = 3
	local picture = Chunk.frame(box, "Picture", UDim2.new(1, -10, 1, -30), UDim2.fromOffset(5, 4))
	local critter, mutation = Hotbar.critterOf(tool)
	if critter then
		CritterView.critter(picture, critter.id, mutation)
		slotLabel(box, Hotbar.title(critter, mutation), Hotbar.rarityColor(critter.rarity))
	else
		-- The rod: its own parts, framed the same way.
		local model = Instance.new("Model")
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") then
				local copy = part:Clone()
				copy:ClearAllChildren()
				copy.Transparency = 0
				copy.Parent = model
			end
		end
		model:PivotTo(CFrame.Angles(0, 0, math.rad(-35)))
		CritterView.model(picture, model)
		slotLabel(box, "Rod", Color3.new(1, 1, 1))
	end
	local key = Chunk.label(box, tostring(index), {
		name = "Key",
		size = 20,
		stroke = 3,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(6, 2),
		boxSize = UDim2.fromOffset(30, 22),
	})
	key.ZIndex = 5
end

local function refresh()
	local tools = Hotbar.tools()
	shown = {}
	for i = 1, #slots do
		local tool = tools[i]
		local slot = slots[i]
		if slot.tool ~= tool then
			fillSlot(slot, i, tool)
		end
		shown[i] = tool
	end
	local inHand = held()
	for _, slot in slots do
		local on = slot.tool ~= nil and slot.tool == inHand
		slot.outline.Color = if on then YELLOW else Color3.fromRGB(14, 16, 24)
		slot.outline.Thickness = if on then 5 else 3
	end
	local carried = math.max(0, #tools - (if tools[1] and not tools[1]:GetAttribute("CritterUid") then 1 else 0))
	bagCount.Text = ("%d/%d"):format(carried, Progression.Plot.bagSize)
	changedEvent:Fire()
end

local queued = false
local function queueRefresh()
	if queued then
		return
	end
	queued = true
	task.defer(function()
		queued = false
		refresh()
	end)
end

local function watch(container: Instance)
	container.ChildAdded:Connect(queueRefresh)
	container.ChildRemoved:Connect(queueRefresh)
end

-- Out of the way while the catch card is up (it needs the bottom of the screen).
function Hotbar.setVisible(on: boolean)
	if cluster then
		cluster.Visible = on
	end
end

function Hotbar.build(gui: ScreenGui, menus: { toggle: (string) -> () })
	-- Roblox's own backpack shows only names; this replaces it.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local count = 1 + CRITTER_SLOTS + 1
	local width = count * SLOT + (count - 1) * GAP
	cluster = Layer.cluster(gui, "Hotbar", UDim2.fromOffset(width, SLOT + 8), UDim2.new(0.5, 0, 1, -10), Vector2.new(0.5, 1))
	row = Chunk.frame(cluster, "Row", UDim2.fromScale(1, 1))
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	for i = 1, 1 + CRITTER_SLOTS do
		local slot: Slot
		local button = Chunk.button(row, {
			name = "Slot" .. i,
			size = UDim2.fromOffset(SLOT, SLOT),
			theme = "dark",
			order = i,
			plain = true,
			silent = true,
			onClick = function()
				if slot.tool then
					Hotbar.equip(slot.tool)
				end
			end,
		})
		button.root.Visible = false
		local outline = button.plate:FindFirstChild("Outline") :: UIStroke
		slot = { button = button, outline = outline, tool = nil }
		table.insert(slots, slot)
	end

	bagButton = Chunk.button(row, {
		name = "Bag",
		size = UDim2.fromOffset(SLOT, SLOT),
		theme = "orange",
		order = 100,
		onClick = function()
			menus.toggle("bag")
		end,
	})
	Chunk.image(bagButton.plate, Icons.BAG, 70, UDim2.new(0.5, 0, 0.42, 0)).ZIndex = 3
	bagCount = Chunk.label(bagButton.plate, "0/0", {
		name = "Count",
		size = 22,
		stroke = 3,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -2),
		boxSize = UDim2.new(1, 0, 0, 26),
	})
	bagCount.ZIndex = 5

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		for i, key in KEYS do
			if input.KeyCode == key then
				local tool = shown[i]
				if tool and tool.Parent then
					Hotbar.equip(tool)
				end
				return
			end
		end
	end)

	local function onCharacter(character: Model)
		watch(character)
		local backpack = player:WaitForChild("Backpack")
		watch(backpack)
		queueRefresh()
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
	queueRefresh()
end

return Hotbar
