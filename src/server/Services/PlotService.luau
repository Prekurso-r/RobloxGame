--[[
	Player plots: each player gets a plot with a grid of fish tanks. Every critter they keep sits in
	a tank and earns money per second. The eight plots stand along the hub's back and side walls,
	all facing the plaza, as Catch a food's fields do (Config/Layout). Fences, the entrance arch and
	the tanks are the Blender kit (Art), tinted in the plot's colour.

	- Unlocked slots show a glass tank (empty or with a critter + income label).
	- The next locked slot shows a "Buy Tank" prompt; slots beyond it are faint outlines.
	- Owners place critters from their bag into empty tanks, and sell from full ones (ProximityPrompts).
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local Progression = require(Shared.Config.Progression)
local Layout = require(Shared.Config.Layout)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)
local StudStyle = require(Shared.StudStyle)
local CritterModel = require(Shared.CritterModel)

local Art = require(script.Parent.Parent.Art)

local PlotService = {}

local MONTSERRAT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local PLOT_W = Layout.plotWidth
local PLOT_D = Layout.plotDepth
local SLOT_SPACING = 9
local FRONT_MARGIN = 13 -- clear walkway between a plot's front edge and its first row of tanks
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
	color: Color3,
	model: Model,
	origin: CFrame, -- center of the plot floor; LookVector points at the plaza
	owner: Player?,
	sign: TextLabel,
	slots: { [number]: Model },
}

local services
local plots: { Plot } = {}
local plotOf: { [Player]: Plot } = {}

-- Geometry ---------------------------------------------------------------------------------------

-- Slot positions: a grid filling the back of the plot, front row nearest the plaza.
local function slotCFrame(plot: Plot, slot: number): CFrame
	local columns = Progression.Plot.columns
	local col = (slot - 1) % columns
	local row = (slot - 1) // columns
	local x = (col - (columns - 1) / 2) * SLOT_SPACING
	-- local -Z is forward (toward the plaza). Row 0 is the front row.
	local z = -PLOT_D / 2 + FRONT_MARGIN + row * SLOT_SPACING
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
		text.FontFace = MONTSERRAT
		text.TextStrokeTransparency = 0.3
		text.Parent = gui
	end
	gui.Parent = parent
	return gui
end

-- Something solid nobody sees (the kit's meshes are walk-through).
local function solid(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Transparency = 1
	part.CanTouch = false
	part.Parent = parent
	return part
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

	-- The studded tank from the kit on an invisible solid base (the prompts and the label hang on it).
	local pedestal = solid("Pedestal", Vector3.new(TANK_SIZE.X + 1, 1, TANK_SIZE.Z + 1), base * CFrame.new(0, 0.5, 0), model)
	pedestal.CanQuery = false
	model.PrimaryPart = pedestal
	Art.place("Tank", base, { parent = model, colors = { frame = Color3.fromRGB(60, 66, 80), base = plot.color:Lerp(Color3.new(1, 1, 1), 0.25) } })

	local glass = StudStyle.block({
		name = "Glass",
		size = Vector3.new(TANK_SIZE.X + 0.2, TANK_SIZE.Y - 0.2, TANK_SIZE.Z + 0.2),
		cframe = base * CFrame.new(0, 1.4 + (TANK_SIZE.Y - 0.2) / 2, 0),
		color = Color3.fromRGB(200, 230, 255),
		material = Enum.Material.Glass,
		transparency = 0.8,
		studs = false,
		parent = model,
	})
	glass.CastShadow = false
	local water = StudStyle.block({
		name = "TankWater",
		size = Vector3.new(TANK_SIZE.X - 0.2, TANK_SIZE.Y - 1.2, TANK_SIZE.Z - 0.2),
		cframe = base * CFrame.new(0, 1.6 + (TANK_SIZE.Y - 1.2) / 2, 0),
		color = Color3.fromRGB(80, 170, 235),
		material = Enum.Material.Glass,
		transparency = 0.65,
		canCollide = false,
		studs = false,
		parent = model,
	})
	water.CastShadow = false

	local entry = data.critters[tostring(slot)]
	local critter = entry and Critters.byId[entry.id]
	if entry and critter then
		local rarity = Rarities.byId[critter.rarity]
		local mutation = Mutations.byId[entry.mutation] or Mutations.byId.Normal
		-- Bigger catches look bigger, but always fit inside the tank.
		local totalScale = math.clamp(critter.scale * (0.75 + 0.15 * entry.size), 0.7, 1.25)
		local critterModel = CritterModel.build(critter, entry.mutation, totalScale / critter.scale)
		critterModel:PivotTo(base * CFrame.new(0, 1.4 + TANK_SIZE.Y / 2, 0) * CFrame.Angles(0, math.pi / 2, 0))
		critterModel.Parent = model

		local title = critter.name
		if mutation.id ~= "Normal" then
			title = mutation.name .. " " .. title
		end
		-- The name in its rarity's colour (the user: names coloured like the rarity, as the "N" of "1 in N").
		makeLabel(pedestal, {
			{ text = title, color = rarityTextColor(rarity) },
			{ text = rarity.name .. "  |  Size x" .. string.format("%.2f", entry.size), color = Color3.fromRGB(225, 225, 235) },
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
	else
		-- An empty tank takes a critter from the bag: the one in your hand, or else the first one.
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PlacePrompt"
		prompt.ActionText = "Place critter"
		prompt.ObjectText = "Empty tank"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = pedestal
		prompt.Triggered:Connect(function(player)
			if plot.owner == player then
				PlotService.placeFromBag(player, slot)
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
	services.WorldService.clearStation(plot.index)
end

local function assign(player: Player)
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			plot.sign.Text = player.DisplayName .. "'s Aquarium"
			plot.model:SetAttribute("Owner", player.UserId)
			plotOf[player] = plot
			PlotService.renderAll(player)
			services.WorldService.refreshStation(player)
			return plot
		end
	end
	warn("[PlotService] No free plot for " .. player.Name .. " - raise Progression.Plot.plotCount")
	return nil
end

-- Which plot (1..8) a player owns, or nil. The gym's punching bag of the same number is theirs.
function PlotService.indexOf(player: Player): number?
	local plot = plotOf[player]
	return if plot then plot.index else nil
end

function PlotService.teleportHome(player: Player)
	local plot = plotOf[player]
	local character = player.Character
	if plot and character then
		-- Front edge of the plot, facing the tanks.
		local spawnCf = plot.origin * CFrame.new(0, 4, -PLOT_D / 2 + 6) * CFrame.Angles(0, math.pi, 0)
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

-- Puts a critter from the player's bag into one of their empty tanks.
function PlotService.placeFromBag(player: Player, slot: number)
	local data = services.DataService.get(player)
	if not data or slot > data.slots or data.critters[tostring(slot)] then
		return
	end
	local uid = services.InventoryService.held(player)
	if not uid then
		local first = data.inventory[1]
		uid = first and first.uid
	end
	if not uid then
		services.NotifyService.send(player, "Your bag is empty. Go catch a critter!")
		return
	end
	local entry = services.InventoryService.take(player, uid)
	if entry then
		PlotService.placeCritter(player, slot, entry)
		services.DataService.markChanged(player)
	end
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

	assert(Progression.Plot.plotCount <= Layout.plotCount, "Progression.Plot.plotCount is more than the map has room for")
	for i = 1, Progression.Plot.plotCount do
		local origin = Layout.plotCFrame(i)
		local model = Instance.new("Model")
		model.Name = "Plot" .. i

		local color = PLOT_COLORS[(i - 1) % #PLOT_COLORS + 1]
		local floor = StudStyle.block({ name = "Floor", size = Vector3.new(PLOT_W, 1, PLOT_D), cframe = origin * CFrame.new(0, -0.45, 0), color = color:Lerp(Color3.new(1, 1, 1), 0.35), parent = model })
		model.PrimaryPart = floor

		-- A fence round the back and the sides (and the front either side of the arch), rails in the
		-- plot's colour. Walk-through, like Catch a food's field fences.
		local halfW, halfD = PLOT_W / 2, PLOT_D / 2
		local fence = Instance.new("Folder")
		fence.Name = "Fence"
		fence.Parent = model
		local function run(from: Vector3, to: Vector3)
			local length = (to - from).Magnitude
			local count = math.max(1, math.floor(length / 8 + 0.5))
			local step = length / count
			local direction = (to - from).Unit
			-- The kit's fence runs along its own X: turn X onto `direction`.
			local turn = CFrame.fromMatrix(Vector3.zero, direction, Vector3.yAxis)
			for k = 0, count do
				local at = from + direction * (k * step)
				Art.place("FencePost", origin * CFrame.new(at) * turn, { parent = fence })
				if k < count then
					local mid = from + direction * ((k + 0.5) * step)
					Art.place("Fence", origin * CFrame.new(mid) * turn, { parent = fence, scale = Vector3.new(step / 8, 1, 1), colors = { rail = color } })
				end
			end
		end
		local edge = 1
		local archAt = origin * CFrame.new(0, 0, -halfD + 1)
		-- The kit meshes may still be loading: dress the plot in the background.
		task.spawn(function()
			run(Vector3.new(-halfW + edge, 0, halfD - edge), Vector3.new(halfW - edge, 0, halfD - edge))
			run(Vector3.new(-halfW + edge, 0, -halfD + edge), Vector3.new(-halfW + edge, 0, halfD - edge))
			run(Vector3.new(halfW - edge, 0, -halfD + edge), Vector3.new(halfW - edge, 0, halfD - edge))
			run(Vector3.new(-halfW + edge, 0, -halfD + edge), Vector3.new(-12, 0, -halfD + edge))
			run(Vector3.new(12, 0, -halfD + edge), Vector3.new(halfW - edge, 0, -halfD + edge))
			-- The entrance arch with the owner's name, facing the plaza (the kit's front is -Z, as is a plot's).
			Art.place("PlotArch", archAt, { parent = model, colors = { arch = color, sign = Color3.fromRGB(44, 48, 62) } })
		end)
		for _, x in { -10, 10 } do
			solid("ArchPillar", Vector3.new(1.6, 11, 1.6), archAt * CFrame.new(x, 5.5, 0), model)
		end
		local signPart = solid("Sign", Vector3.new(17, 3.8, 0.2), archAt * CFrame.new(0, 14.4, -0.75), model)
		signPart.CanCollide = false
		signPart.CanQuery = false
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.FontFace = MONTSERRAT
		text.TextColor3 = Color3.new(1, 1, 1)
		text.Text = "Empty Plot"
		text.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = text
		gui.Parent = signPart

		model.Parent = folder
		table.insert(plots, {
			index = i,
			color = color,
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
