--[[
	The Bag window: every critter you carry as a card, its 3D model (CritterView) over its name in its
	rarity's colour. Clicking a card takes that critter out (to place it in a tank or sell it) and
	closes the window. Opened from the Bag button at the end of the hotbar (Hotbar).

		BagWindow.build(gui) -> window (open / close / isOpen / onClosed, as Menus expects)
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Icons = require(Shared.Icons)

local Chunk = require(script.Parent.Chunk)
local CritterView = require(script.Parent.CritterView)
local Hotbar = require(script.Parent.Hotbar)

local BagWindow = {}

local WIDTH, HEIGHT = 1040, 760
local CARD_W, CARD_H = 172, 196

function BagWindow.build(gui: ScreenGui)
	local window = Chunk.window(gui, {
		name = "Bag",
		title = "Bag",
		width = WIDTH,
		height = HEIGHT,
		headerTheme = "orange",
		icon = Icons.BAG,
	})

	local list = Instance.new("ScrollingFrame")
	list.Name = "Cards"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(24, 18)
	list.Size = UDim2.new(1, -48, 1, -36)
	list.ScrollBarThickness = 10
	list.ScrollBarImageColor3 = Color3.fromRGB(20, 20, 28)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = window.body
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(CARD_W, CARD_H)
	grid.CellPadding = UDim2.fromOffset(16, 16)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = list

	local empty = Chunk.label(window.body, "Your bag is empty. Go catch a critter!", {
		name = "Empty",
		size = 36,
		stroke = 4,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.45),
		boxSize = UDim2.fromOffset(900, 60),
	})

	local function rebuild()
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local count = 0
		for _, tool in Hotbar.tools() do
			local critter, mutation = Hotbar.critterOf(tool)
			if critter then
				count += 1
				local card = Chunk.button(list, {
					name = critter.id,
					size = UDim2.fromOffset(CARD_W, CARD_H),
					theme = "dark",
					order = count,
					plain = true,
					onClick = function()
						if tool.Parent then
							Hotbar.equip(tool)
						end
						window.close()
					end,
				})
				local picture = Chunk.frame(card.plate, "Picture", UDim2.new(1, -16, 1, -60), UDim2.fromOffset(8, 8))
				picture.ZIndex = 3
				CritterView.critter(picture, critter.id, mutation)
				local name = Chunk.label(card.plate, Hotbar.title(critter, mutation), {
					name = "Name",
					size = 24,
					stroke = 3,
					color = Hotbar.rarityColor(critter.rarity),
					anchor = Vector2.new(0.5, 1),
					position = UDim2.new(0.5, 0, 1, -6),
					boxSize = UDim2.new(1, -12, 0, 48),
				})
				name.TextScaled = true
				name.TextWrapped = true
				name.ZIndex = 4
				local cap = Instance.new("UITextSizeConstraint")
				cap.MaxTextSize = 24
				cap.MinTextSize = 12
				cap.Parent = name
			end
		end
		empty.Visible = count == 0
	end

	local open = window.open
	window.open = function()
		rebuild()
		open()
	end
	Hotbar.changed:Connect(function()
		if window.isOpen() then
			rebuild()
		end
	end)
	return window
end

return BagWindow
