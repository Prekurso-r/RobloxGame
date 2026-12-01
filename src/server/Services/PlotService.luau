--[[
	Player plots: each player gets a plot in the hub with a grid of fish tanks. Every critter they
	keep sits in a tank and earns money per second.

	- Unlocked slots show a glass tank (empty or with a critter + income label).
	- The next locked slot shows a "Buy Tank" prompt; slots beyond it are faint outlines.
	- Owners can sell a critter from its tank via a ProximityPrompt.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)
local StudStyle = require(Shared.StudStyle)
local CritterModel = require(Shared.CritterModel)

local PlotService = {}

local PLOT_SIZE = 90
local SLOT_SPACING = 12
local TANK_SIZE = Vector3.new(7, 6, 7)
local PLOT_COLORS = {
	Color3.fromRGB(255, 120, 120),
	Color3.fromRGB(120, 170, 255),
	Color3.fromRGB(255, 210, 90),
	Color3.fromRGB(140, 230, 140),
	Color3.fromRGB(210, 140, 255),
	Color3.fromRGB(255, 160, 80),
	Color3.fromRGB(110, 230, 220),
	Color3.fromRGB(255, 150, 210),
}

type Plot = {
	index: number,
	model: Model,
	origin: CFrame, -- center of the plot floor; LookVector points at the street
	owner: Player?,
	sign: TextLabel,
	slots: { [number]: Model },
}

local services
local plots: { Plot } = {}
local plotOf: { [Player]: Plot } = {}

-- Geometry ---------------------------------------------------------------------------------------

local function plotOrigin(index: number): CFrame
	local cfg = Progression.Plot
	local perRow = math.ceil(cfg.plotCount / 2)
	local col = (index - 1) % perRow
	local row = (index - 1) // perRow
	local x = (col - (perRow - 1) / 2) * (PLOT_SIZE + 20)
	local z = if row == 0 then -95 else 95
	-- Face the street (z = 0).
	local facing = if row == 0 then Vector3.new(0, 0, 1) else Vector3.new(0, 0, -1)
	local pos = Vector3.new(x, 0, z)
	return CFrame.lookAt(pos, pos + facing)
end

-- Slot positions: a grid filling the back of the plot, front row nearest the street.
local function slotCFrame(plot: Plot, slot: number): CFrame
	local columns = Progression.Plot.columns
	local rows = math.ceil(Progression.Plot.maxSlots / columns)
	local col = (slot - 1) % columns
	local row = (slot - 1) // columns
	local x = (col - (columns - 1) / 2) * SLOT_SPACING
	-- local -Z is forward (toward the street). Row 0 is the front row.
	local frontZ = -((rows - 1) / 2) * SLOT_SPACING - 6
	local z = frontZ + row * SLOT_SPACING
	return plot.origin * CFrame.new(x, 0, z)
end

-- Rendering --------------------------------------------------------------------------------------

local function makeLabel(parent: Instance, lines: { { text: string, color: Color3 } }, offsetY: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	gui.Size = UDim2.fromOffset(160, 18 * #lines)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = gui

	for i, line in lines do
		local text = Instance.new("TextLabel")
		text.Name = "Line" .. i
		text.LayoutOrder = i
		text.Size = UDim2.new(1, 0, 0, 18)
		text.BackgroundTransparency = 1
		text.Text = line.text
		text.TextColor3 = line.color
		text.TextScaled = true
		text.Font = Enum.Font.FredokaOne
		text.TextStrokeTransparency = 0.3
		text.Parent = gui
	end
	gui.Parent = parent
	return gui
end

local function rarityTextColor(rarity): Color3
	-- Secret is black; show it white-on-dark-stroke instead so it's readable.
	if rarity.id == "Secret" then
		return Color3.fromRGB(255, 255, 255)
	end
	return rarity.color
end

local function buildTank(plot: Plot, slot: number, data): Model
	local model = Instance.new("Model")
	model.Name = "Slot" .. slot
	local base = slotCFrame(plot, slot)

	local pedestal = StudStyle.block({
		name = "Pedestal",
		size = Vector3.new(TANK_SIZE.X + 1, 1, TANK_SIZE.Z + 1),
		cframe = base * CFrame.new(0, 0.5, 0),
		color = Color3.fromRGB(90, 90, 100),
		parent = model,
	})
	model.PrimaryPart = pedestal

	StudStyle.block({
		name = "Glass",
		size = TANK_SIZE,
		cframe = base * CFrame.new(0, 1 + TANK_SIZE.Y / 2, 0),
		color = Color3.fromRGB(200, 230, 255),
		material = Enum.Material.Glass,
		transparency = 0.75,
		studs = false,
		parent = model,
	})
	StudStyle.block({
		name = "TankWater",
		size = TANK_SIZE - Vector3.new(0.4, 1.4, 0.4),
		cframe = base * CFrame.new(0, 0.8 + TANK_SIZE.Y / 2, 0),
		color = Color3.fromRGB(80, 160, 230),
		material = Enum.Material.Glass,
		transparency = 0.6,
		canCollide = false,
		studs = false,
		parent = model,
	})
	StudStyle.block({
		name = "Lid",
		size = Vector3.new(TANK_SIZE.X + 0.4, 0.4, TANK_SIZE.Z + 0.4),
		cframe = base * CFrame.new(0, 1.2 + TANK_SIZE.Y, 0),
		color = Color3.fromRGB(60, 60, 70),
		parent = model,
	})

	local entry = data.critters[tostring(slot)]
	local critter = entry and Critters.byId[entry.id]
	if entry and critter then
		local rarity = Rarities.byId[critter.rarity]
		local mutation = Mutations.byId[entry.mutation] or Mutations.byId.Normal
		-- Bigger catches look bigger, but always fit inside the tank.
		local totalScale = math.clamp(critter.scale * (0.75 + 0.15 * entry.size), 0.7, 1.25)
		local critterModel = CritterModel.build(critter, entry.mutation, totalScale / critter.scale)
		critterModel:PivotTo(base * CFrame.new(0, 1 + TANK_SIZE.Y / 2, 0) * CFrame.Angles(0, math.pi / 2, 0))
		critterModel.Parent = model

		local title = critter.name
		if mutation.id ~= "Normal" then
			title = mutation.name .. " " .. title
		end
		makeLabel(pedestal, {
			{ text = title, color = Color3.new(1, 1, 1) },
			{ text = rarity.name .. "  |  Size x" .. string.format("%.2f", entry.size), color = rarityTextColor(rarity) },
			{ text = BigNum.formatRate(Economy.critterIncome(data, entry)), color = Color3.fromRGB(120, 255, 120) },
		}, TANK_SIZE.Y + 3.5)

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "SellPrompt"
		prompt.ActionText = "Sell " .. BigNum.formatMoney(Economy.sellValue(data, entry))
		prompt.ObjectText = title
		prompt.HoldDuration = 0.8
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = pedestal
		prompt.Triggered:Connect(function(player)
			if plot.owner == player then
				PlotService.sellSlot(player, slot)
			end
		end)
	end

	model.Parent = plot.model
	return model
end

local function buildLockedSlot(plot: Plot, slot: number, isNext: boolean, data): Model
	local model = Instance.new("Model")
	model.Name = "Slot" .. slot
	local base = slotCFrame(plot, slot)

	local pad = StudStyle.block({
		name = "LockedPad",
		size = Vector3.new(TANK_SIZE.X + 1, 0.4, TANK_SIZE.Z + 1),
		cframe = base * CFrame.new(0, 0.2, 0),
		color = if isNext then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(120, 120, 120),
		transparency = if isNext then 0.2 else 0.6,
		parent = model,
	})
	model.PrimaryPart = pad

	if isNext then
		local cost = Economy.slotCost(data.slots)
		makeLabel(pad, {
			{ text = "New Tank", color = Color3.new(1, 1, 1) },
			{ text = BigNum.formatMoney(cost), color = Color3.fromRGB(255, 230, 120) },
		}, 3)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BuyPrompt"
		prompt.ActionText = "Buy Tank"
		prompt.ObjectText = BigNum.formatMoney(cost)
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = pad
		prompt.Triggered:Connect(function(player)
			if plot.owner == player then
				services.ShopService.buySlot(player)
			end
		end)
	end

	model.Parent = plot.model
	return model
end

function PlotService.renderSlot(player: Player, slot: number)
	local plot = plotOf[player]
	local data = services.DataService.get(player)
	if not plot or not data or slot < 1 or slot > Progression.Plot.maxSlots then
		return
	end
	local old = plot.slots[slot]
	if old then
		old:Destroy()
	end
	if slot <= data.slots then
		plot.slots[slot] = buildTank(plot, slot, data)
	else
		plot.slots[slot] = buildLockedSlot(plot, slot, slot == data.slots + 1, data)
	end
end

function PlotService.renderAll(player: Player)
	for slot = 1, Progression.Plot.maxSlots do
		PlotService.renderSlot(player, slot)
	end
end

-- Assignment -------------------------------------------------------------------------------------

local function clearPlot(plot: Plot)
	for slot, model in plot.slots do
		model:Destroy()
		plot.slots[slot] = nil
	end
	plot.owner = nil
	plot.sign.Text = "Empty Plot"
	plot.model:SetAttribute("Owner", nil)
end

local function assign(player: Player)
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			plot.sign.Text = player.DisplayName .. "'s Aquarium"
			plot.model:SetAttribute("Owner", player.UserId)
			plotOf[player] = plot
			PlotService.renderAll(player)
			return plot
		end
	end
	warn("[PlotService] No free plot for " .. player.Name .. " - raise Progression.Plot.plotCount")
	return nil
end

function PlotService.teleportHome(player: Player)
	local plot = plotOf[player]
	local character = player.Character
	if plot and character then
		-- Front edge of the plot, facing the tanks.
		local spawnCf = plot.origin * CFrame.new(0, 4, -PLOT_SIZE / 2 + 6) * CFrame.Angles(0, math.pi, 0)
		character:PivotTo(spawnCf)
	end
end

-- Critters ---------------------------------------------------------------------------------------

function PlotService.freeSlot(data): number?
	for slot = 1, data.slots do
		if not data.critters[tostring(slot)] then
			return slot
		end
	end
	return nil
end

function PlotService.weakestSlot(data): (number?, number)
	local weakest, weakestIncome = nil, math.huge
	for key, entry in data.critters do
		local income = Economy.critterBaseIncome(entry)
		if income < weakestIncome then
			weakest, weakestIncome = tonumber(key), income
		end
	end
	return weakest, weakestIncome
end

function PlotService.placeCritter(player: Player, slot: number, entry)
	local data = services.DataService.get(player)
	data.critters[tostring(slot)] = entry
	PlotService.renderSlot(player, slot)
end

function PlotService.sellSlot(player: Player, slot: number)
	local data = services.DataService.get(player)
	if not data then
		return
	end
	local entry = data.critters[tostring(slot)]
	if not entry then
		return
	end
	local value = Economy.sellValue(data, entry)
	data.critters[tostring(slot)] = nil
	data.cash += value
	data.totalEarned += value
	PlotService.renderSlot(player, slot)
	services.NotifyService.send(player, ("Sold %s for %s"):format(Critters.byId[entry.id].name, BigNum.formatMoney(value)))
	services.DataService.markChanged(player)
end

function PlotService.clearCritters(player: Player)
	local data = services.DataService.get(player)
	table.clear(data.critters)
	PlotService.renderAll(player)
end

-- Lifecycle --------------------------------------------------------------------------------------

local function buildPlots()
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	folder.Parent = workspace

	for i = 1, Progression.Plot.plotCount do
		local origin = plotOrigin(i)
		local model = Instance.new("Model")
		model.Name = "Plot" .. i

		local color = PLOT_COLORS[(i - 1) % #PLOT_COLORS + 1]
		local floor = StudStyle.block({ name = "Floor", size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE), cframe = origin * CFrame.new(0, 0.05, 0), color = color, parent = model })
		model.PrimaryPart = floor

		-- Low border on three sides, open toward the street.
		local half = PLOT_SIZE / 2
		for _, wall in {
			{ Vector3.new(PLOT_SIZE, 2, 1), Vector3.new(0, 1.5, half - 0.5) },
			{ Vector3.new(1, 2, PLOT_SIZE), Vector3.new(half - 0.5, 1.5, 0) },
			{ Vector3.new(1, 2, PLOT_SIZE), Vector3.new(-half + 0.5, 1.5, 0) },
		} do
			StudStyle.block({ name = "Border", size = wall[1], cframe = origin * CFrame.new(wall[2]), color = Color3.fromRGB(240, 240, 240), parent = model })
		end

		local signPart = StudStyle.block({ name = "Sign", size = Vector3.new(16, 6, 1), cframe = origin * CFrame.new(0, 5, -half + 1), color = Color3.fromRGB(60, 60, 70), parent = model })
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.Font = Enum.Font.FredokaOne
		text.TextColor3 = Color3.new(1, 1, 1)
		text.Text = "Empty Plot"
		text.Parent = gui
		gui.Parent = signPart

		model.Parent = folder
		table.insert(plots, {
			index = i,
			model = model,
			origin = origin,
			owner = nil,
			sign = text,
			slots = {},
		})
	end
end

function PlotService.init(allServices)
	services = allServices
end

function PlotService.start()
	buildPlots()

	services.DataService.onLoaded(function(player)
		if not assign(player) then
			return
		end
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait() -- let the default spawn finish first
			PlotService.teleportHome(player)
		end)
		if player.Character then
			PlotService.teleportHome(player)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local plot = plotOf[player]
		if plot then
			clearPlot(plot)
			plotOf[player] = nil
		end
	end)
end

return PlotService
