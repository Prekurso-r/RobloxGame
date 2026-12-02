--[[
	The Rebirth window: what the next rebirth is worth (income and luck, before and after) in two
	lines, one line on what it resets and keeps, and the button with its price. Grey until you can
	afford it. The server does the rebirth.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)
local Icons = require(Shared.Icons)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.Parent.Controllers.State)
local Chunk = require(script.Parent.Chunk)

local RebirthWindow = {}

local WIDTH, HEIGHT = 780, 640
local GREEN = '<font color="#6EFF3C">%s</font>'

-- An icon with one line of text beside it.
local function statRow(parent: Instance, order: number, image: string): TextLabel
	local row = Chunk.frame(parent, "Stat" .. order, UDim2.new(1, 0, 0, 74))
	row.LayoutOrder = order
	Chunk.image(row, image, 66, UDim2.fromOffset(70, 37))
	return Chunk.label(row, "", {
		name = "Text",
		size = 44,
		stroke = 5,
		rich = true,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(130, 0),
		boxSize = UDim2.new(1, -140, 1, 0),
	})
end

function RebirthWindow.build(gui: ScreenGui): Chunk.Window
	local window = Chunk.window(gui, { name = "Rebirth", title = "Rebirth", width = WIDTH, height = HEIGHT, headerTheme = "purple", icon = Icons.REBIRTH })

	local column = Chunk.frame(window.body, "Column", UDim2.new(1, -60, 1, -30), UDim2.fromOffset(30, 15))
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = column

	local count = Chunk.label(column, "", { name = "Count", size = 46, stroke = 5, color = Chunk.TEXT_YELLOW, boxSize = UDim2.new(1, 0, 0, 60), order = 1 })
	local income = statRow(column, 2, Icons.CASH)
	local luck = statRow(column, 3, Icons.LUCK)
	local note = Chunk.label(column, "RESETS CASH, UPGRADES AND CRITTERS. KEEPS TANKS, INDEX, BIOMES AND STRENGTH.", {
		name = "Note",
		size = 26,
		stroke = 4,
		color = Color3.fromRGB(200, 204, 220),
		boxSize = UDim2.new(1, 0, 0, 74),
		order = 4,
	})
	note.TextWrapped = true

	local button = Chunk.button(column, {
		name = "Rebirth",
		size = UDim2.new(1, 0, 0, 104),
		theme = "green",
		order = 5,
		onClick = function()
			Remotes.get("RebirthRequest"):FireServer()
		end,
	})
	local buttonRow = Chunk.frame(button.plate, "Row", UDim2.fromScale(1, 1))
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.Padding = UDim.new(0, 12)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = buttonRow
	local word = Chunk.label(buttonRow, "REBIRTH", { name = "Word", size = 50, stroke = 6, boxSize = UDim2.new(0, 0, 1, 0), order = 1 })
	word.AutomaticSize = Enum.AutomaticSize.X
	local cash = Chunk.image(buttonRow, Icons.CASH, 56)
	cash.LayoutOrder = 2
	local price = Chunk.label(buttonRow, "", { name = "Price", size = 46, stroke = 5, boxSize = UDim2.new(0, 0, 1, 0), order = 3 })
	price.AutomaticSize = Enum.AutomaticSize.X

	local cfg = Progression.Rebirth
	local shownTheme = ""
	local function refresh()
		local data = State.data
		if not data then
			return
		end
		count.Text = ("REBIRTH %d"):format(data.rebirths)
		local nowMult = Economy.rebirthIncomeMultiplier(data.rebirths)
		local nextMult = Economy.rebirthIncomeMultiplier(data.rebirths + 1)
		income.Text = ("INCOME x%s "):format(BigNum.format(nowMult)) .. GREEN:format("-> x" .. BigNum.format(nextMult))
		local nowLuck = 1 + data.rebirths * cfg.luckPerRebirth
		luck.Text = ("LUCK %s "):format(BigNum.formatMultiplier(nowLuck)) .. GREEN:format("-> " .. BigNum.formatMultiplier(nowLuck + cfg.luckPerRebirth))
		price.Text = BigNum.formatMoney(data.rebirthCost)
	end

	State.changed:Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
	RunService.Heartbeat:Connect(function()
		local data = State.data
		if window.isOpen() and data then
			local wanted = if State.displayCash() >= data.rebirthCost then "green" else "grey"
			if wanted ~= shownTheme then
				shownTheme = wanted
				button.setTheme(wanted)
			end
		end
	end)

	local open = window.open
	window.open = function()
		refresh()
		open()
	end
	refresh()
	return window
end

return RebirthWindow
