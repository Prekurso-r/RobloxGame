-- One aquarium per plot. The server owns purchases, catches and sales; only light slot records replicate.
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
local OwnerLabel = require(script.Parent.Parent.PlotOwnerLabel)

local PlotService = {}
local MAX_SLOTS = Progression.Plot.maxSlots
local W, H, D = 54, 42, 48
local TANK_Y, TANK_Z = H/2 + 1.4, 3.7
local FRONT = TANK_Z - D/2
local NAVY = Color3.fromRGB(27, 49, 65)
local DEEP = Color3.fromRGB(36, 68, 78)
local METAL = Color3.fromRGB(109, 148, 159)
local WATER = Color3.fromRGB(53, 150, 165)
local SAND = Color3.fromRGB(155, 164, 132)
local WHITE = Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local COLORS = { Color3.fromRGB(255,88,84), Color3.fromRGB(255,156,56), Color3.fromRGB(255,214,70), Color3.fromRGB(108,224,84) }

type Terminal = {part: BasePart, prompt: ProximityPrompt, baseColor: Color3, label: TextLabel}
type Plot = {
	index: number, model: Model, origin: CFrame, owner: Player?, ownerAnchor: Part,
	roster: Folder, terminals: {Terminal}, deposit: ProximityPrompt, expand: ProximityPrompt, meter: TextLabel,
}
local plots: { Plot } = {}
local plotOf: { [Player]: Plot } = {}
local services

local function piece(parent, frame, name, size, x, y, z, color, options)
	options = options or {}
	local part = StudStyle.block({ parent=parent, cframe=frame * CFrame.new(x,y,z) * (options.turn or CFrame.identity),
		name=name, size=size, color=color, material=options.material, transparency=options.transparency,
		studs=options.studs, canCollide=options.solid == true })
	part.CanTouch = false
	part.CanQuery = options.solid == true
	part.CastShadow = options.shadow ~= false
	return part
end

local function screen(part: BasePart, face: Enum.NormalId, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.FontFace = FONT
	label.TextScaled = true
	label.Parent = gui
	gui.Parent = part
	return label
end

local function prompt(part: BasePart, name: string, action: string, key: Enum.KeyCode, pad: Enum.KeyCode, reach: number, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.KeyboardKeyCode = key
	p.GamepadKeyCode = pad
	p.MaxActivationDistance = reach
	p.HoldDuration = hold
	p.RequiresLineOfSight = false
	p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	p:SetAttribute("Available", false)
	p.Parent = part
	return p
end

local function buildAquarium(model: Model, origin: CFrame, accent: Color3): Model
	local tank = Instance.new("Model")
	tank.Name = "Aquarium"
	tank.Parent = model
	local function at(name, size, x, y, z, color, options)
		return piece(tank, origin, name,size,x,y,z+TANK_Z,color,options)
	end
	at("Lower Foundation",Vector3.new(W+2,1.05,D+1.7),0,0.57,0,NAVY,{solid=true})
	at("Ribbed Base",Vector3.new(W+0.9,0.72,D+0.8),0,1.17,0,DEEP,{solid=true})
	at("Sand Bed",Vector3.new(W-1.0,0.65,D-1.1),0,1.76,0,SAND,{solid=true})
	local water = at("Water",Vector3.new(W-1.6,H-1,D-1.6),0,TANK_Y,0,WATER,
		{material=Enum.Material.Glass,transparency=0.78,studs=false,shadow=false})
	water:SetAttribute("SwimVolume", true)
	local panelColor = Color3.fromRGB(180,225,229)
	for _, side in {-1,1} do
		at("Glass Side",Vector3.new(0.30,H,D),side*W/2,TANK_Y,0,panelColor,
			{material=Enum.Material.Glass,transparency=0.50,studs=false,solid=true,shadow=false})
		at("Glass Face",Vector3.new(W,H,0.30),0,TANK_Y,side*D/2,panelColor,
			{material=Enum.Material.Glass,transparency=if side<0 then 0.56 else 0.48,studs=false,solid=true,shadow=false})
		for _, y in { 1.17, H+1.28 } do
			at("Cross Rail",Vector3.new(W+1.28,0.87,1.05),0,y,side*D/2,NAVY,{solid=true})
			at("Side Rail",Vector3.new(1.04,0.87,D),side*W/2,y,0,NAVY,{solid=true})
			at("Rail Inlay",Vector3.new(W+0.44,0.18,0.12),0,y+0.19,side*(D/2+0.57),accent,{shadow=false})
		end
		for _, endZ in {-1,1} do
			at("Corner Column",Vector3.new(1.26,H+0.91,1.26),side*W/2,TANK_Y,endZ*D/2,NAVY,{solid=true})
			for k=0,3 do
				at("Column Armour",Vector3.new(1.48,1.13,1.49),side*W/2,2.28+k*8.44,endZ*D/2,DEEP)
				at("Column Accent",Vector3.new(1.54,0.22,1.58),side*W/2,2.34+k*8.44,endZ*D/2,accent)
			end
		end
	end
	for k=-1,1 do
		local x=k*W/3
		at("Bridge Lamp Housing",Vector3.new(1.38,0.50,D+0.68),x,H+1.3,0,NAVY)
		at("Bridge Lamp",Vector3.new(0.60,0.09,D-2.3),x,H+1.01,0,accent:Lerp(WHITE,0.64),{material=Enum.Material.Neon,studs=false,shadow=false})
	end
	for _, x in {-W/4,W/4} do
		at("Front Glazing Spine",Vector3.new(0.27,H,0.36),x,TANK_Y,-D/2-0.08,METAL)
	end
	local reef = Random.new(813 + math.floor(origin.X*2 + origin.Z*3))
	for i=1,9 do
		local x = -22 + (i-1)*5.5
		local z = reef:NextNumber(-12.0, 16.5)
		at("Reef Rubble",Vector3.new(2.2,1.0,2.7),x,2.40,z,DEEP,{turn=CFrame.Angles(0,reef:NextNumber(-1,1),0)})
		at("Reef Ledge",Vector3.new(1.25,0.68,1.71),x-0.38,3.05,z+0.18,METAL)
		for j=-1,1 do
			local rise = reef:NextNumber(1.4, 4.4)
			local kelp = if j==0 then Color3.fromRGB(50,137,111) else Color3.fromRGB(72,160,128)
			at("Kelp Stem",Vector3.new(0.31,rise,0.34),x+j*0.57,2.34+rise/2,z-0.44,kelp,{turn=CFrame.Angles(0,0,j*0.18)})
			at("Kelp Leaf",Vector3.new(0.74,0.19,0.37),x+j*0.53,2.18+rise,z-0.44,kelp,{turn=CFrame.Angles(0,j*0.56,j*0.39)})
		end
	end
	return tank
end

local function refreshConsole(plot: Plot, data)
	local used = 0
	if data then
		for _ in data.critters do used += 1 end
	end
	local capacity = if data then data.slots else 0
	plot.meter.Text = ("AQUARIUM   %d / %d"):format(used, capacity)
	plot.deposit.ObjectText = ("Aquarium %d/%d"):format(used, capacity)
	plot.deposit:SetAttribute("Available", data ~= nil and used < capacity)
	plot.expand:SetAttribute("Available", data ~= nil and capacity < MAX_SLOTS)
	plot.expand.ObjectText = if data then BigNum.formatMoney(Economy.slotCost(capacity)) else ""
end

local function updateSlot(plot: Plot, slot: number, data)
	local key = "Slot" .. slot
	local terminal = plot.terminals[slot]
	local previous = plot.roster:FindFirstChild(key)
	local entry = data and data.critters[tostring(slot)]
	local critter = entry and Critters.byId[entry.id]
	if previous and (not critter or previous:GetAttribute("CritterId") ~= entry.id
		or previous:GetAttribute("Mutation") ~= entry.mutation or previous:GetAttribute("Size") ~= entry.size) then
		previous:Destroy()
		previous = nil
	end
	local active = data ~= nil and slot <= data.slots
	terminal.prompt:SetAttribute("Available", critter ~= nil)
	if critter then
		if not previous then
			local record = Instance.new("Folder")
			record.Name = key
			record:SetAttribute("Slot", slot)
			record:SetAttribute("CritterId", entry.id)
			record:SetAttribute("Mutation", entry.mutation)
			record:SetAttribute("Size", entry.size)
			record.Parent = plot.roster
		end
		local rarity = Rarities.byId[critter.rarity]
		local mutation = Mutations.byId[entry.mutation] or Mutations.byId.Normal
		local displayName = if mutation.id == "Normal" then critter.name else mutation.name .. " " .. critter.name
		terminal.prompt.ObjectText = displayName .. "  ·  " .. BigNum.formatRate(Economy.critterIncome(data,entry))
		terminal.part.Color = if rarity.id == "Secret" then Color3.fromRGB(238, 211, 248) else rarity.color
		terminal.label.TextColor3 = WHITE
	else
		terminal.part.Color = if active then terminal.baseColor else NAVY
		terminal.label.TextColor3 = if active then WHITE else Color3.fromRGB(121,144,151)
		terminal.prompt.ObjectText = ""
	end
end

function PlotService.renderSlot(player: Player, slot: number)
	local plot = plotOf[player]
	local data = services.DataService.get(player)
	if plot and data and slot >= 1 and slot <= MAX_SLOTS then
		updateSlot(plot, slot, data)
		refreshConsole(plot, data)
	end
end

function PlotService.renderAll(player: Player)
	local plot = plotOf[player]
	local data = services.DataService.get(player)
	if not plot or not data then return end
	for slot=1,MAX_SLOTS do updateSlot(plot, slot, data) end
	refreshConsole(plot, data)
end

function PlotService.indexOf(player: Player): number?
	local plot = plotOf[player]
	return if plot then plot.index else nil
end

function PlotService.teleportHome(player: Player)
	local plot = plotOf[player]
	if plot and player.Character then
		player.Character:PivotTo(plot.origin * CFrame.new(0, 3.7, -Layout.plotDepth/2+2.4) * CFrame.Angles(0,math.pi,0))
	end
end

function PlotService.freeSlot(data): number?
	for slot=1,data.slots do
		if not data.critters[tostring(slot)] then return slot end
	end
	return nil
end

function PlotService.weakestSlot(data): (number?, number)
	local weakest, income = nil, math.huge
	for key, entry in data.critters do
		local amount = Economy.critterBaseIncome(entry)
		if amount < income then weakest, income = tonumber(key), amount end
	end
	return weakest, income
end

function PlotService.placeCritter(player: Player, slot: number, entry)
	local data = services.DataService.get(player)
	if not data then return end
	data.critters[tostring(slot)] = entry
	PlotService.renderSlot(player,slot)
end

function PlotService.placeFromBag(player: Player, slot: number)
	local data = services.DataService.get(player)
	if not data or slot > data.slots or data.critters[tostring(slot)] then return end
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
		PlotService.placeCritter(player,slot,entry)
		services.DataService.markChanged(player)
	end
end

function PlotService.sellSlot(player: Player, slot: number)
	local data = services.DataService.get(player)
	local entry = data and data.critters[tostring(slot)]
	if not entry then return end
	local value = Economy.sellValue(data, entry)
	data.critters[tostring(slot)] = nil
	data.cash += value
	data.totalEarned += value
	PlotService.renderSlot(player,slot)
	services.NotifyService.send(player,("Sold %s for %s"):format(Critters.byId[entry.id].name,BigNum.formatMoney(value)))
	services.DataService.markChanged(player)
end

function PlotService.clearCritters(player: Player)
	local data = services.DataService.get(player)
	if data then
		table.clear(data.critters)
		PlotService.renderAll(player)
	end
end

local function buildPlot(parent: Folder, index: number): Plot
	local origin = Layout.plotCFrame(index)
	local accent = COLORS[(index-1)%#COLORS+1]
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model:SetAttribute("PlotIndex", index)
	model.PrimaryPart = piece(model,origin,"Floor",Vector3.new(Layout.plotWidth,1,Layout.plotDepth),0,-0.45,0,
		accent:Lerp(NAVY,0.71),{solid=true})
	buildAquarium(model,origin,accent)
	local roster = Instance.new("Folder")
	roster.Name = "FishSlots"
	roster.Parent = model
	local anchor = piece(model,origin,"OwnerName",Vector3.one,0,26,-Layout.plotDepth/2+1,WHITE,{studs=false,transparency=1,shadow=false})
	OwnerLabel.mount(anchor,nil,index)
	local console = piece(model,origin,"Aquarium Console",Vector3.new(6.4,2.24,1.40),0,1.16,FRONT-3.55,NAVY,{solid=true})
	local consoleScreen = piece(model,origin,"Aquarium Console Screen",Vector3.new(5.7,1.00,0.12),0,1.58,FRONT-4.29,DEEP,{studs=false})
	local meter = screen(consoleScreen,Enum.NormalId.Front,WHITE)
	local deposit = prompt(console,"PlaceFish","Place fish",Enum.KeyCode.E,Enum.KeyCode.ButtonX,8,0)
	local expand = prompt(console,"ExpandAquarium","Expand aquarium",Enum.KeyCode.R,Enum.KeyCode.ButtonY,8,0.35)
	local plot: Plot = {index=index,model=model,origin=origin,owner=nil,ownerAnchor=anchor,roster=roster,
		terminals={},deposit=deposit,expand=expand,meter=meter}
	deposit.Triggered:Connect(function(player)
		if player ~= plot.owner then return end
		local data = services.DataService.get(player)
		local slot = data and PlotService.freeSlot(data)
		if slot then PlotService.placeFromBag(player,slot) end
	end)
	expand.Triggered:Connect(function(player)
		if player == plot.owner then services.ShopService.buySlot(player) end
	end)
	for slot=1,MAX_SLOTS do
		local row = (slot-1) // 15
		local column = (slot-1) % 15
		local x = (if column < 8 then -26+column*2.62 else 7+(column-8)*2.8)
		local baseColor = accent:Lerp(DEEP,0.46)
		local pad = piece(model,origin,"Aquarium Slot "..slot,Vector3.new(1.95,0.34,1.46),x,0.30,FRONT-1.85-row*4.90,NAVY,{studs=false})
		local button = prompt(pad,"SellFish","Sell",Enum.KeyCode.F,Enum.KeyCode.ButtonL2,5.6,0.30)
		local label = screen(pad,Enum.NormalId.Top,WHITE)
		label.Text = tostring(slot)
		plot.terminals[slot] = {part=pad,prompt=button,baseColor=baseColor,label=label}
		button.Triggered:Connect(function(player)
			if player == plot.owner then PlotService.sellSlot(player,slot) end
		end)
	end
	refreshConsole(plot,nil)
	model.Parent=parent
	return plot
end

local function assign(player: Player): Plot?
	for _, plot in plots do
		if not plot.owner then
			plot.owner = player
			plot.model:SetAttribute("Owner",player.UserId)
			plotOf[player] = plot
			OwnerLabel.mount(plot.ownerAnchor,player,plot.index)
			PlotService.renderAll(player)
			services.WorldService.refreshStation(player)
			return plot
		end
	end
	return nil
end

function PlotService.init(allServices) services = allServices end

function PlotService.start()
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	folder.Parent = workspace
	assert(Progression.Plot.plotCount == Layout.plotCount)
	for i=1,Layout.plotCount do
		plots[i]=buildPlot(folder,i)
	end
	services.DataService.onLoaded(function(player)
		if not assign(player) then return end
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart",10)
			task.wait()
			PlotService.teleportHome(player)
		end)
		if player.Character then PlotService.teleportHome(player) end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local plot = plotOf[player]
		if not plot then return end
		plotOf[player] = nil
		plot.owner = nil
		plot.model:SetAttribute("Owner",nil)
		OwnerLabel.mount(plot.ownerAnchor,nil,plot.index)
		for slot=1,MAX_SLOTS do updateSlot(plot,slot,nil) end
		refreshConsole(plot,nil)
		services.WorldService.clearStation(plot.index)
	end)
end

return PlotService
