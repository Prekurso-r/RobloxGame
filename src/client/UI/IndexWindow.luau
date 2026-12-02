--[[
	The Index: every critter, a page per biome. A critter you have not caught is the same black
	silhouette in a white outline the roulette uses (so the book is a list of mysteries); once caught
	it takes its real colours inside an outline in its rarity colour and shows its name, with four
	small squares for the mutations you have found. A page's header shows its progress and the
	permanent reward for completing it.

	The cells are built once, the first time the window opens, and only recoloured afterwards.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Icons = require(Shared.Icons)

local State = require(script.Parent.Parent.Controllers.State)
local Chunk = require(script.Parent.Chunk)
local Silhouette = require(script.Parent.Silhouette)

local IndexWindow = {}

local WIDTH, HEIGHT = 1180, 820
local CELL_W, CELL_H = 150, 134
local PPS, OUTLINE = 12, 3
local WHITE = Color3.new(1, 1, 1)
local UNSEEN = Color3.fromRGB(28, 30, 42)

-- The four mutation squares, in the order they are drawn.
local PIPS = {
	{ id = "Gold", color = Color3.fromRGB(255, 200, 40) },
	{ id = "Diamond", color = Color3.fromRGB(170, 240, 255) },
	{ id = "Rainbow", color = Color3.fromRGB(255, 80, 200) },
	{ id = "Galaxy", color = Color3.fromRGB(140, 60, 230) },
}

type Cell = {
	critterId: string,
	rarityColor: Color3,
	sprite: Silhouette.Sprite,
	name: TextLabel,
	pips: { [string]: Frame },
}

type Page = {
	biomeId: string,
	count: TextLabel,
	reward: TextLabel,
	check: ImageLabel,
	cells: { Cell },
}

local function rarityColor(rarityId: string): Color3
	if rarityId == "Secret" then
		return WHITE
	end
	return Rarities.byId[rarityId].color
end

local function buildCell(parent: Instance, order: number, critterId: string): Cell
	local critter = Critters.byId[critterId]
	local cell = Instance.new("Frame")
	cell.Name = critterId
	cell.LayoutOrder = order
	cell.BackgroundColor3 = Color3.fromRGB(34, 36, 50)
	cell.BorderSizePixel = 0
	cell.Parent = parent
	Chunk.stroke(cell, 3)
	Chunk.studs(cell, 0.9, 80)

	local sprite = Silhouette.new(cell, critterId, "Normal", { pps = PPS, outline = OUTLINE })
	sprite.root.Position = UDim2.fromOffset(CELL_W / 2, 58)

	local name = Chunk.label(cell, "???", {
		name = "Name",
		size = 22,
		stroke = 3,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, -6),
		boxSize = UDim2.new(1, -8, 0, 30),
	})
	name.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 22
	cap.MinTextSize = 11
	cap.Parent = name

	local pips: { [string]: Frame } = {}
	for i, pip in PIPS do
		local square = Instance.new("Frame")
		square.Name = pip.id
		square.BorderSizePixel = 0
		square.BackgroundColor3 = UNSEEN
		square.Position = UDim2.fromOffset(7 + (i - 1) * 16, 7)
		square.Size = UDim2.fromOffset(12, 12)
		square.Visible = false
		square.Parent = cell
		Chunk.stroke(square, 2)
		pips[pip.id] = square
	end

	return { critterId = critterId, rarityColor = rarityColor(critter.rarity), sprite = sprite, name = name, pips = pips }
end

local function buildPage(parent: Instance, order: number, biome): Page
	local page = Chunk.frame(parent, biome.id, UDim2.new(1, -8, 0, 0))
	page.LayoutOrder = order
	page.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = page

	-- Header: the biome's water colour, its name, how many are found and what completing it gives.
	local water = biome.theme.water
	local header = Chunk.frame(page, "Header", UDim2.new(1, 0, 0, 62))
	header.LayoutOrder = 1
	Chunk.plate(header, { top = water:Lerp(WHITE, 0.2), bottom = water:Lerp(Color3.new(0, 0, 0), 0.4) }, 0, 3, { studs = 0.8, studTile = 90 })
	Chunk.label(header, string.upper(biome.name), {
		name = "Name",
		size = 38,
		stroke = 5,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(18, 0),
		boxSize = UDim2.fromOffset(440, 62),
	})
	local count = Chunk.label(header, "0/0", {
		name = "Count",
		size = 36,
		stroke = 5,
		color = Chunk.TEXT_YELLOW,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(470, 0),
		boxSize = UDim2.fromOffset(140, 62),
	})
	local reward = Chunk.label(header, "", {
		name = "Reward",
		size = 28,
		stroke = 4,
		align = Enum.TextXAlignment.Right,
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -66, 0, 0),
		boxSize = UDim2.fromOffset(520, 62),
	})
	local check = Chunk.image(header, Icons.CHECK, 46, UDim2.new(1, -38, 0.5, 0))
	check.Visible = false

	local grid = Chunk.frame(page, "Grid", UDim2.new(1, 0, 0, 0))
	grid.LayoutOrder = 2
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local cells = Instance.new("UIGridLayout")
	cells.CellSize = UDim2.fromOffset(CELL_W, CELL_H)
	cells.CellPadding = UDim2.fromOffset(10, 10)
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.Parent = grid

	local built: { Cell } = {}
	for i, critter in Critters.listByBiome[biome.id] do
		table.insert(built, buildCell(grid, i, critter.id))
	end
	return { biomeId = biome.id, count = count, reward = reward, check = check, cells = built }
end

function IndexWindow.build(gui: ScreenGui): Chunk.Window
	local window = Chunk.window(gui, { name = "Index", title = "Index", width = WIDTH, height = HEIGHT, headerTheme = "blue", icon = Icons.BOOK })

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Scroll"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(14, 12)
	scroll.Size = UDim2.new(1, -28, 1, -24)
	scroll.ScrollBarThickness = 10
	scroll.ScrollBarImageColor3 = Color3.fromRGB(150, 156, 190)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = window.body
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 18)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pages: { Page } = {}
	local built = false

	local function refresh()
		local data = State.data
		if not data or not built then
			return
		end
		for _, page in pages do
			local found = 0
			for _, cell in page.cells do
				local entry = data.index[cell.critterId]
				local seen = entry ~= nil
				if seen then
					found += 1
				end
				cell.sprite.setColor(seen)
				cell.sprite.setOutline(if seen then cell.rarityColor else WHITE)
				cell.name.Text = if seen then Critters.byId[cell.critterId].name else "???"
				cell.name.TextColor3 = if seen then cell.rarityColor else Color3.fromRGB(150, 154, 170)
				for _, pip in PIPS do
					local square = cell.pips[pip.id]
					square.Visible = seen
					square.BackgroundColor3 = if seen and entry[pip.id] then pip.color else UNSEEN
				end
			end
			local biome = Biomes.byId[page.biomeId]
			local total = #page.cells
			local complete = found == total
			page.count.Text = ("%d/%d"):format(found, total)
			page.reward.Text = ("+%sx LUCK  +%d%% INCOME"):format(tostring(biome.indexReward.luck), math.floor(biome.indexReward.income * 100 + 0.5))
			page.reward.TextColor3 = if complete then Chunk.TEXT_GREEN else WHITE
			page.check.Visible = complete
		end
	end

	-- 65 silhouettes: build them across a few frames so opening the book never hitches.
	local function build()
		if built then
			return
		end
		built = true
		for order, biome in Biomes.list do
			table.insert(pages, buildPage(scroll, order, biome))
			task.wait()
		end
		refresh()
	end

	State.changed:Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)

	local open = window.open
	window.open = function()
		open()
		task.spawn(function()
			build()
			refresh()
		end)
	end
	return window
end

return IndexWindow
