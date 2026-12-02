--[[
	Where cash goes: one row per upgrade (the Punching Bag, Rod Power, Reel Speed, Lucky Bait) and one
	for the next aquarium tank. A row is its icon, its name, its level with what the next level does, and a
	buy button with the price. Holding the button keeps buying (Strength alone has 100 levels).

	The Punching Bag row says how much Strength a punch gives now and at the next level: Strength is
	earned by punching (PunchController), it is no longer bought.

	Prices and effects come from Economy and the Config files, the same numbers the server charges.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Upgrades = require(Shared.Config.Upgrades)
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)
local Icons = require(Shared.Icons)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.Parent.Controllers.State)
local Chunk = require(script.Parent.Chunk)

local UpgradesWindow = {}

local WIDTH, HEIGHT = 1000, 720
local ROW_H, ROW_GAP = 104, 10
local HOLD_DELAY, HOLD_RATE = 0.4, 0.09
local GREEN = '<font color="#6EFF3C">%s</font>'

type Spec = { id: string, kind: string, name: string, icon: string, theme: string }

local SPECS: { Spec } = {
	{ id = "PunchBag", kind = "upgrade", name = "Punching Bag", icon = Icons.STRENGTH, theme = "orange" },
	{ id = "RodPower", kind = "upgrade", name = "Rod Power", icon = Icons.EXPAND, theme = "green" },
	{ id = "ReelSpeed", kind = "upgrade", name = "Reel Speed", icon = Icons.SPEED, theme = "red" },
	{ id = "Bait", kind = "upgrade", name = "Lucky Bait", icon = Icons.LUCK, theme = "purple" },
	{ id = "Slot", kind = "slot", name = "Tank", icon = Icons.HOME, theme = "cyan" },
}

type Row = {
	refresh: (data: any) -> (),
	cost: () -> number?,
	updateAffordable: () -> (),
}

-- Keeps buying while the button is held. `fire` returns false when it could not buy (so the hold
-- stops instead of spamming the server).
local function holdToBuy(button: Chunk.Button, fire: () -> boolean)
	local holding = 0
	local function stop()
		holding += 1
	end
	button.root.MouseButton1Down:Connect(function()
		holding += 1
		local mine = holding
		fire()
		task.spawn(function()
			task.wait(HOLD_DELAY)
			while holding == mine and fire() do
				task.wait(HOLD_RATE)
			end
		end)
	end)
	button.root.MouseButton1Up:Connect(stop)
	button.root.MouseLeave:Connect(stop)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			stop()
		end
	end)
end

-- "LV 12   <what the next level does>" and the price (nil when maxed).
local function describe(spec: Spec, data): (string, number?)
	if spec.kind == "slot" then
		if data.slots >= Progression.Plot.maxSlots then
			return ("%d TANKS"):format(data.slots), nil
		end
		return ("%d TANKS "):format(data.slots) .. GREEN:format(("-> %d"):format(data.slots + 1)), Economy.slotCost(data.slots)
	end

	local upgrade = Upgrades.byId[spec.id]
	local level = Economy.upgradeLevel(data, spec.id)
	local maxed = level >= upgrade.maxLevel
	local cost = if maxed then nil else Economy.upgradeCost(spec.id, level)
	local head = ("LV %d   "):format(level)

	if spec.id == "PunchBag" then
		local now = Economy.punchAt(level)
		if maxed then
			return head .. ("+%s PER PUNCH"):format(BigNum.format(now, 1)), cost
		end
		return head .. ("+%s "):format(BigNum.format(now, 1)) .. GREEN:format(("-> +%s PER PUNCH"):format(BigNum.format(Economy.punchAt(level + 1), 1))), cost
	elseif spec.id == "RodPower" then
		local now = 1 + level * upgrade.perLevel
		if maxed then
			return head .. ("SIZE x%.2f"):format(now), cost
		end
		return head .. ("SIZE x%.2f "):format(now) .. GREEN:format(("-> x%.2f"):format(now + upgrade.perLevel)), cost
	elseif spec.id == "ReelSpeed" then
		local now = Economy.biteTime({ upgrades = { ReelSpeed = level } })
		if maxed then
			return head .. ("BITE %.1fs"):format(now), cost
		end
		return head .. ("BITE %.1fs "):format(now) .. GREEN:format(("-> %.1fs"):format(Economy.biteTime({ upgrades = { ReelSpeed = level + 1 } }))), cost
	else -- Bait
		local now = Economy.baitLuck(level)
		if maxed then
			return head .. ("LUCK %s"):format(BigNum.formatMultiplier(now)), cost
		end
		return head .. ("LUCK %s "):format(BigNum.formatMultiplier(now)) .. GREEN:format(("-> %s"):format(BigNum.formatMultiplier(Economy.baitLuck(level + 1)))), cost
	end
end

local function makeRow(parent: Instance, order: number, spec: Spec): Row
	local purchase = Remotes.get("PurchaseRequest")

	local row = Instance.new("Frame")
	row.Name = spec.id
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, ROW_H)
	row.BackgroundColor3 = Color3.fromRGB(36, 38, 52)
	row.BorderSizePixel = 0
	row.Parent = parent
	Chunk.stroke(row, 3)
	Chunk.studs(row, 0.9, 96)

	local theme = Chunk.Themes[spec.theme]
	local iconBox = Chunk.frame(row, "Icon", UDim2.fromOffset(84, 84), UDim2.fromOffset(10, 10))
	Chunk.plate(iconBox, theme, 0, 3, { gradient = Chunk.bar(theme.bottom, theme.top), studs = 0.78, studTile = 60, lip = 5 })
	Chunk.image(iconBox, spec.icon, 66, UDim2.fromScale(0.5, 0.46))

	local title = if spec.kind == "upgrade" then Upgrades.byId[spec.id].name else "Aquarium Tank"
	Chunk.label(row, string.upper(title), {
		name = "Name",
		size = 38,
		stroke = 5,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(112, 8),
		boxSize = UDim2.fromOffset(560, 46),
	})
	local info = Chunk.label(row, "", {
		name = "Info",
		size = 28,
		stroke = 4,
		rich = true,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(112, 58),
		boxSize = UDim2.fromOffset(560, 34),
	})

	local currentCost: number? = nil
	local function canAfford(): boolean
		return currentCost ~= nil and State.displayCash() >= currentCost
	end

	local buy = Chunk.button(row, {
		name = "Buy",
		size = UDim2.fromOffset(250, 78),
		position = UDim2.new(1, -14, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		theme = "green",
	})
	local priceRow = Chunk.frame(buy.plate, "Price", UDim2.fromScale(1, 1))
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = priceRow
	local cash = Chunk.image(priceRow, Icons.CASH, 46)
	cash.LayoutOrder = 1
	local price = Chunk.label(priceRow, "", { name = "Amount", size = 38, stroke = 5, boxSize = UDim2.new(0, 0, 1, 0), order = 2 })
	price.AutomaticSize = Enum.AutomaticSize.X
	local maxed = Chunk.label(buy.plate, "MAX", { name = "Max", size = 42, stroke = 5 })
	maxed.Visible = false

	-- A press while you cannot afford it still goes to the server once (it says what is missing).
	holdToBuy(buy, function(): boolean
		local affordable = canAfford()
		if spec.kind == "slot" then
			purchase:FireServer("slot")
		else
			purchase:FireServer("upgrade", spec.id)
		end
		return affordable
	end)

	local shownTheme = ""
	local function updateAffordable()
		local wanted = if currentCost == nil then "blue" elseif canAfford() then "green" else "grey"
		if wanted ~= shownTheme then
			shownTheme = wanted
			buy.setTheme(wanted)
		end
	end

	return {
		refresh = function(data)
			local text, cost = describe(spec, data)
			currentCost = cost
			info.Text = text
			priceRow.Visible = cost ~= nil
			maxed.Visible = cost == nil
			if cost then
				price.Text = BigNum.formatMoney(cost)
			end
			buy.setEnabled(cost ~= nil)
			updateAffordable()
		end,
		cost = function()
			return currentCost
		end,
		updateAffordable = updateAffordable,
	}
end

function UpgradesWindow.build(gui: ScreenGui): Chunk.Window
	local window = Chunk.window(gui, { name = "Upgrades", title = "Upgrades", width = WIDTH, height = HEIGHT, headerTheme = "orange", icon = Icons.UPGRADE })

	local list = Chunk.frame(window.body, "List", UDim2.new(1, -40, 1, -28), UDim2.fromOffset(20, 14))
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local rows: { Row } = {}
	for order, spec in SPECS do
		table.insert(rows, makeRow(list, order, spec))
	end

	local function refresh()
		local data = State.data
		if data then
			for _, row in rows do
				row.refresh(data)
			end
		end
	end

	State.changed:Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
	-- Cash climbs every frame, so the buttons turn green the moment a price is reached.
	RunService.Heartbeat:Connect(function()
		if window.isOpen() then
			for _, row in rows do
				row.updateAffordable()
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

return UpgradesWindow
