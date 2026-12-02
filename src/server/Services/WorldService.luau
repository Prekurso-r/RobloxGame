--[[
	Builds the world at server start, laid out and styled like Catch a food (2026-12-02, the user:
	"The 3D map layout and style needs to be identical to the Catch a food project"). The map is in
	Config/Layout:

	  - the hub: studded lime ground with a faint big checker, tall terracotta checker walls with a
	    green studded lip, the plots along the back and side walls (PlotService), the sell stall by
	    the mouth;
	  - the brown dock across the mouth of the corridor: stepping on it readies the rod (the client's
	    FishingController), and a rail along its water edge keeps everyone off the water;
	  - the corridor: fifteen biome bands of water, each with its own banks, canyon walls and lip,
	    decorations, and a pair of gate towers carrying its name where it starts;
	  - Catch a food's lighting, and a sea far below so the map floats.

	Ground and walls are studded Parts exactly as in Catch a food (engine studs + the toolbox checker
	Texture). The props (dock, stall, towers, trees, rocks ...) are the Blender kit (Art), blocky and
	studded, recoloured per biome from Config/Biomes.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Layout = require(Shared.Config.Layout)
local Economy = require(Shared.Economy)
local BigNum = require(Shared.BigNum)

local Art = require(script.Parent.Parent.Art)

local WorldService = {}

local MONTSERRAT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local CHECKER = "rbxassetid://106003287" -- black/white 2x2 checker (toolbox decal 106003288), as in Catch a food

-- Catch a food's hub palette.
local GRASS = Color3.fromRGB(98, 214, 60)
local TERRACOTTA = Color3.fromRGB(224, 128, 62)
local GRASS_LIP = Color3.fromRGB(86, 196, 52)
local SEA = Color3.fromRGB(64, 164, 232)

local world: Folder
local services

-- Pieces -------------------------------------------------------------------------------------------

local function checker(part: BasePart, face: Enum.NormalId, tile: number, transparency: number)
	local texture = Instance.new("Texture")
	texture.Name = "Checker_" .. face.Name
	texture.Texture = CHECKER
	texture.Face = face
	texture.StudsPerTileU = tile
	texture.StudsPerTileV = tile
	texture.Transparency = transparency
	texture.Parent = part
end

-- A studded Plastic block (Catch a food's recipe: studs only show on Plastic).
local function block(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance, studs: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.Plastic
	part.TopSurface = if studs == false then Enum.SurfaceType.Smooth else Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Something solid nobody sees (collision for the kit props, the water's edge).
local function barrier(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Transparency = 1
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = parent
	return part
end

-- Studded ground with the faint big checker on top.
local function ground(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = block(name, size, cframe, color, parent)
	checker(part, Enum.NormalId.Top, 16, 0.94)
	return part
end

-- A canyon wall: a Plastic slab with the checker on its inner face(s) and a studded lip on top that
-- overhangs a little. `inner` lists the faces that face the playable side. `lift` raises the lip a
-- hair so two lips that meet at a corner never share a top plane.
local WALL_BOTTOM = -12
local function wall(name: string, from: Vector3, to: Vector3, color: Color3, lip: Color3, inner: { Enum.NormalId }, parent: Instance, lift: number?)
	local height = Layout.wallHeight
	local size = Vector3.new(math.abs(to.X - from.X), height - WALL_BOTTOM, math.abs(to.Z - from.Z))
	local centre = Vector3.new((from.X + to.X) / 2, (height + WALL_BOTTOM) / 2, (from.Z + to.Z) / 2)
	local slab = block(name, size, CFrame.new(centre), color, parent, false)
	for _, face in inner do
		checker(slab, face, 10, 0.86)
	end
	-- The lip overhangs only across the wall's thickness: two lips end to end then never overlap.
	local thinX = size.X < size.Z
	local lipSize = Vector3.new(size.X + (if thinX then 1.2 else 0), 3, size.Z + (if thinX then 0 else 1.2))
	local lipPart = block(name .. "Lip", lipSize, CFrame.new(centre.X, height + 1.5 + (lift or 0), centre.Z), lip, parent)
	lipPart.CastShadow = true
	return slab
end

-- Text on the face of a kit prop's sign board: an invisible part over the board with a SurfaceGui.
local function signText(text: string, size: Vector3, cframe: CFrame, parent: Instance, color: Color3?): TextLabel
	local board = Instance.new("Part")
	board.Name = "SignText"
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.CanTouch = false
	board.Transparency = 1
	board.Size = size
	board.CFrame = cframe
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 1500
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = string.upper(text)
	label.TextScaled = true
	label.FontFace = MONTSERRAT
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.12, 0)
	padding.PaddingBottom = UDim.new(0.12, 0)
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.Color = Color3.new(0, 0, 0)
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	gui.Parent = board
	board.Parent = parent
	return label
end

-- The hub -----------------------------------------------------------------------------------------

local function buildHub()
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = world

	local halfX, backZ, mouthZ = Layout.hubHalfX, Layout.hubBackZ, Layout.mouthZ
	local t = Layout.wallThickness
	ground("Ground", Vector3.new(halfX * 2, 1, mouthZ - backZ), CFrame.new(0, -0.5, (backZ + mouthZ) / 2), GRASS, hub)

	-- Walls: back, the two sides, and the front either side of the corridor's mouth.
	wall("WallBack", Vector3.new(-halfX - t, 0, backZ - t), Vector3.new(halfX + t, 0, backZ), TERRACOTTA, GRASS_LIP, { Enum.NormalId.Back }, hub)
	wall("WallWest", Vector3.new(-halfX - t, 0, backZ), Vector3.new(-halfX, 0, mouthZ + t), TERRACOTTA, GRASS_LIP, { Enum.NormalId.Right }, hub, 0.05)
	wall("WallEast", Vector3.new(halfX, 0, backZ), Vector3.new(halfX + t, 0, mouthZ + t), TERRACOTTA, GRASS_LIP, { Enum.NormalId.Left }, hub, 0.05)
	local corridorOuter = Layout.corridorHalf + t
	wall("WallFrontWest", Vector3.new(-halfX, 0, mouthZ), Vector3.new(-corridorOuter, 0, mouthZ + t), TERRACOTTA, GRASS_LIP, { Enum.NormalId.Front }, hub)
	wall("WallFrontEast", Vector3.new(corridorOuter, 0, mouthZ), Vector3.new(halfX, 0, mouthZ + t), TERRACOTTA, GRASS_LIP, { Enum.NormalId.Front }, hub)

	-- Where characters appear before PlotService sends them to their plot (invisible).
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(Layout.spawn - Vector3.new(0, 2.4, 0))
	spawn.Neutral = true
	spawn.Duration = 0
	for _, decal in spawn:GetChildren() do
		decal:Destroy()
	end
	spawn.Parent = hub
end

-- The dock: the brown area at the corridor's mouth -------------------------------------------------

local function buildDock()
	local dock = Instance.new("Folder")
	dock.Name = "Dock"
	dock.Parent = world

	local half = Layout.corridorHalf
	local startZ, edgeZ = Layout.dockStartZ, Layout.dockEdge
	local depth = edgeZ - startZ
	-- What the feet stand on; the boards are the kit's (walk-through) deck modules over it.
	local floor = barrier("DockFloor", Vector3.new(half * 2, 1, depth), CFrame.new(0, -0.1, (startZ + edgeZ) / 2), dock)
	floor:SetAttribute("CastZone", true)
	block("DockShade", Vector3.new(half * 2, 1, depth), CFrame.new(0, -9.5, (startZ + edgeZ) / 2), Color3.fromRGB(70, 52, 38), dock, false)

	local modules = math.ceil(half * 2 / 24)
	local width = half * 2 / modules
	for i = 1, modules do
		local x = -half + (i - 0.5) * width
		Art.place("DockDeck", CFrame.new(x, 0, startZ + depth / 2), { scale = Vector3.new(width / 24, 1, depth / 24), parent = dock })
		Art.place("DockRail", CFrame.new(x, 0.4, edgeZ - 0.8), { scale = Vector3.new(width / 24, 1, 1), parent = dock })
	end
	for i = 0, modules do
		Art.place("DockPost", CFrame.new(-half + i * width, 0.4, edgeZ - 0.8), { parent = dock })
	end
	-- Nobody walks off the dock onto the water.
	barrier("WaterEdge", Vector3.new(half * 2, 60, 2), CFrame.new(0, 30, edgeZ + 0.2), dock)
	-- The dock's stretch of corridor wall, in the hub's colours.
	local t = Layout.wallThickness
	wall("DockWallWest", Vector3.new(-half - t, 0, startZ + t), Vector3.new(-half, 0, edgeZ), TERRACOTTA, GRASS_LIP, { Enum.NormalId.Right }, dock)
	wall("DockWallEast", Vector3.new(half, 0, startZ + t), Vector3.new(half + t, 0, edgeZ), TERRACOTTA, GRASS_LIP, { Enum.NormalId.Left }, dock)
end

-- The biomes ---------------------------------------------------------------------------------------

-- Spots on a band's two banks for its decorations, kept apart from each other and from the gate
-- towers at the band's start.
local function decorSpots(rng: Random, zStart: number, length: number, count: number): { Vector3 }
	local spots: { Vector3 } = {}
	local inner, outer = Layout.waterHalf + 5, Layout.corridorHalf - 5
	local tries = 0
	while #spots < count and tries < count * 40 do
		tries += 1
		local side = if #spots % 2 == 0 then 1 else -1
		local x = side * rng:NextNumber(inner, outer)
		local z = rng:NextNumber(zStart + 10, zStart + length - 4)
		local candidate = Vector3.new(x, 0, z)
		local clear = true
		for _, other in spots do
			if (other - candidate).Magnitude < 9 then
				clear = false
				break
			end
		end
		if clear then
			table.insert(spots, candidate)
		end
	end
	return spots
end

local function buildBiome(biome)
	local folder = Instance.new("Folder")
	folder.Name = biome.id
	folder.Parent = world

	local theme = biome.theme
	local length = Biomes.biomeLength
	local zStart = Layout.dockEdge + Biomes.bandStart(biome.order)
	local centerZ = zStart + length / 2
	local waterHalf, half, t = Layout.waterHalf, Layout.corridorHalf, Layout.wallThickness

	-- Water, and the floor under it.
	local water = block("Water", Vector3.new(waterHalf * 2, 8, length), CFrame.new(0, Layout.waterY - 4, centerZ), theme.water, folder, false)
	water.Material = theme.waterMaterial
	water.Transparency = 0.15 -- low enough that each band's water colour reads
	water.CanCollide = false
	water.CanQuery = false
	water.CastShadow = false
	block("Floor", Vector3.new(waterHalf * 2, 1, length), CFrame.new(0, Layout.waterY - 9.5, centerZ), theme.accent, folder)

	-- Banks either side of the water, up to the canyon walls.
	local bankWidth = half - waterHalf
	for _, side in { -1, 1 } do
		ground("Bank", Vector3.new(bankWidth, 12, length), CFrame.new(side * (waterHalf + bankWidth / 2), -6, centerZ), theme.ground, folder)
		local from = Vector3.new(side * half, 0, zStart)
		local to = Vector3.new(side * (half + t), 0, zStart + length)
		wall("Wall", from, to, theme.wall, theme.lip, { if side > 0 then Enum.NormalId.Left else Enum.NormalId.Right }, folder, (biome.order % 2) * 0.05)
	end

	-- A line of buoys across the water where the band starts, so casters can read the bands.
	if biome.order > 1 then
		local line = block("BuoyLine", Vector3.new(waterHalf * 2, 0.3, 1), CFrame.new(0, Layout.waterY + 0.2, zStart), theme.water:Lerp(Color3.new(1, 1, 1), 0.55), folder, false)
		line.Material = Enum.Material.Neon
		line.CanCollide = false
		line.CanQuery = false
	end

	-- The gate: a studded tower on each bank carrying the biome's name toward the dock.
	for _, side in { -1, 1 } do
		local at = CFrame.new(side * (half - 5), 0, zStart + 4)
		Art.place("GateTower", at, { colors = { stone = theme.wall:Lerp(Color3.new(1, 1, 1), 0.2), cap = theme.lip, banner = Color3.fromRGB(44, 48, 62) }, parent = folder })
		signText(biome.name, Vector3.new(6.6, 4.6, 0.2), at * CFrame.new(0, 27, -4.75), folder)
	end

	-- Decorations on the banks, turned so they show their front to the water.
	local rng = Random.new(biome.order * 1337)
	-- The counts in Config/Biomes were written for an 80-stud band; the bands are longer now.
	local density = length / 80 * 0.8
	local total = 0
	local counts: { number } = {}
	for i, decor in theme.decor do
		counts[i] = math.max(1, math.floor(decor.count * density + 0.5))
		total += counts[i]
	end
	local spots = decorSpots(rng, zStart, length, total)
	local index = 0
	for i, decor in theme.decor do
		for _ = 1, counts[i] do
			index += 1
			local spot = spots[index]
			if not spot then
				break
			end
			local range = decor.scale or { 0.9, 1.25 }
			local facing = if spot.X > 0 then math.pi / 2 else -math.pi / 2 -- the prop's front (-Z) toward the water
			local yaw = facing + math.rad(rng:NextNumber(-35, 35))
			Art.place(decor.kit, CFrame.new(spot) * CFrame.Angles(0, yaw, 0), {
				scale = rng:NextNumber(range[1], range[2]),
				colors = decor.colors,
				parent = folder,
			})
		end
	end
end

local function buildLaneEnd()
	local last = Biomes.list[#Biomes.list]
	local z = Layout.dockEdge + Biomes.laneLength
	local half, t = Layout.corridorHalf, Layout.wallThickness
	wall("LaneEnd", Vector3.new(-half - t, 0, z), Vector3.new(half + t, 0, z + t), last.theme.wall, last.theme.lip, { Enum.NormalId.Front }, world, 0.1)
	-- The water's last stretch ends at the wall; below it all, the sea (parts are 2048 studs at most).
	local first, last = -300, z + 300
	local tiles = math.ceil((last - first) / 2048)
	for k = 0, tiles - 1 do
		local sea = block("Sea", Vector3.new(2048, 2, 2048), CFrame.new(0, -35, first + 1024 + k * 2048), SEA, world, false)
		sea.Material = Enum.Material.SmoothPlastic
		sea.CanCollide = false
		sea.CanQuery = false
	end
end

-- The gym: a punching bag for every plot ------------------------------------------------------------

local MONTSERRAT_BOLD = MONTSERRAT
local BAG_HANG = Vector3.new(0, 11, 0) -- the bag's hang point above the stand's origin
local BAG_TIERS = {
	Color3.fromRGB(150, 95, 55),
	Color3.fromRGB(222, 62, 62),
	Color3.fromRGB(60, 132, 232),
	Color3.fromRGB(70, 190, 90),
	Color3.fromRGB(164, 84, 232),
	Color3.fromRGB(250, 150, 40),
	Color3.fromRGB(50, 200, 204),
	Color3.fromRGB(205, 210, 222),
	Color3.fromRGB(252, 204, 50),
	Color3.fromRGB(255, 92, 200),
}

type Station = {
	model: Folder,
	stand: CFrame,
	nameLabel: TextLabel,
	levelLabel: TextLabel,
	owner: Player?,
	level: number,
}
local stations: { [number]: Station } = {}
local gymReady = false

local function stationSign(parent: Instance, cframe: CFrame): (TextLabel, TextLabel)
	local board = Instance.new("Part")
	board.Name = "SignText"
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.CanTouch = false
	board.Transparency = 1
	board.Size = Vector3.new(8.4, 2.4, 0.2)
	board.CFrame = cframe
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	local function line(y: number, height: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, y)
		label.Size = UDim2.fromScale(1, height)
		label.TextScaled = true
		label.FontFace = MONTSERRAT_BOLD
		label.TextColor3 = color
		label.Text = ""
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.new(0, 0, 0)
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = label
		return label
	end
	local nameLabel = line(0.04, 0.5, Color3.new(1, 1, 1))
	local levelLabel = line(0.54, 0.42, Color3.fromRGB(255, 214, 60))
	gui.Parent = board
	board.Parent = parent
	return nameLabel, levelLabel
end

local function buildGym()
	local gym = Instance.new("Folder")
	gym.Name = "Gym"
	gym.Parent = world
	for i = 1, Layout.plotCount do
		local stand = Layout.gymStand(i)
		local folder = Instance.new("Folder")
		folder.Name = "Station" .. i
		folder:SetAttribute("Index", i)
		folder:SetAttribute("Hang", stand.Position + BAG_HANG)
		folder.Parent = gym
		Art.place("BagStand", stand, { parent = folder, name = "Stand" })
		local nameLabel, levelLabel = stationSign(folder, stand * CFrame.new(0, 14.3, 1.1))
		nameLabel.Text = "FREE BAG"
		stations[i] = { model = folder, stand = stand, nameLabel = nameLabel, levelLabel = levelLabel, owner = nil, level = -1 }
		task.wait()
	end
	gymReady = true
end

-- Swaps in the bag for a level: its colour is the tier (every ten levels), it gets wider.
local function setBag(station: Station, level: number)
	local old = station.model:FindFirstChild("Bag")
	if old then
		old:Destroy()
	end
	local tier = math.clamp(level // 10 + 1, 1, #BAG_TIERS)
	local width = 1 + 0.012 * level
	Art.place("BagBody", CFrame.new(station.stand.Position + BAG_HANG), {
		parent = station.model,
		name = "Bag",
		colors = { bag = BAG_TIERS[tier] },
		scale = Vector3.new(width, 1, width),
	})
	station.level = level
end

function WorldService.refreshStation(player: Player)
	if not gymReady then
		return -- buildGym calls this for everyone once it is done
	end
	local index = services.PlotService.indexOf(player)
	local data = services.DataService.get(player)
	local station = index and stations[index]
	if not station or not data then
		return
	end
	local level = Economy.upgradeLevel(data, "PunchBag")
	if station.level ~= level or not station.model:FindFirstChild("Bag") then
		setBag(station, level)
	end
	station.owner = player
	station.model:SetAttribute("OwnerUserId", player.UserId)
	station.nameLabel.Text = string.upper(player.DisplayName) .. "'S BAG"
	station.levelLabel.Text = ("LV %d  +%s PER PUNCH"):format(level, BigNum.format(Economy.punchAt(level), 1))
end

function WorldService.clearStation(index: number)
	local station = stations[index]
	if not station then
		return
	end
	station.owner = nil
	station.model:SetAttribute("OwnerUserId", nil)
	station.nameLabel.Text = "FREE BAG"
	station.levelLabel.Text = ""
	local old = station.model:FindFirstChild("Bag")
	if old then
		old:Destroy()
	end
	station.level = -1
end

-- The sell stall by the mouth -----------------------------------------------------------------------

local function buildSellShop()
	local folder = Instance.new("Folder")
	folder.Name = "SellShop"
	folder.Parent = world

	local origin = Layout.sellShop -- local -Z faces the plaza
	Art.place("SellStall", origin, { parent = folder })
	-- Solid where the stall is solid: its back, sides and counter.
	barrier("StallBack", Vector3.new(16, 10, 1.2), origin * CFrame.new(0, 5, 5.5), folder)
	for _, x in { -7.5, 7.5 } do
		barrier("StallSide", Vector3.new(1.2, 6, 12), origin * CFrame.new(x, 3, 0), folder)
	end
	local counter = barrier("Counter", Vector3.new(14, 5, 3), origin * CFrame.new(0, 2.5, -4.2), folder)
	signText("Sell", Vector3.new(12.4, 3, 0.2), origin * CFrame.new(0, 14.2, -5.7), folder)

	-- The counter's two prompts, on their own spots so they never overlap.
	local function prompt(x: number, action: string, key: Enum.KeyCode, pad: Enum.KeyCode, hold: number, onTriggered: (Player) -> ())
		local spot = Instance.new("Attachment")
		spot.Position = Vector3.new(x, 1, -1.8)
		spot.Parent = counter
		local p = Instance.new("ProximityPrompt")
		p.ActionText = action
		p.ObjectText = "Sell Shop"
		p.KeyboardKeyCode = key
		p.GamepadKeyCode = pad
		p.HoldDuration = hold
		p.MaxActivationDistance = 12
		p.RequiresLineOfSight = false
		p.Parent = spot
		p.Triggered:Connect(onTriggered)
	end
	prompt(-3, "Sell critter", Enum.KeyCode.E, Enum.KeyCode.ButtonX, 0, function(player)
		services.InventoryService.sellHeld(player)
	end)
	prompt(3, "Sell all", Enum.KeyCode.F, Enum.KeyCode.ButtonY, 0.8, function(player)
		services.InventoryService.sellAll(player)
	end)
end

-- Lighting: Catch a food's, exactly (its tools/world/03_lighting) ----------------------------------

local function effect(class: string, name: string): Instance
	local found = Lighting:FindFirstChild(name)
	if found and found.ClassName == class then
		return found
	end
	if found then
		found:Destroy()
	end
	local made = Instance.new(class)
	made.Name = name
	made.Parent = Lighting
	return made
end

local function setLighting()
	Lighting.ClockTime = 13.6
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(118, 128, 152)
	Lighting.OutdoorAmbient = Color3.fromRGB(152, 162, 186)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.25
	Lighting.ExposureCompensation = 0.2
	Lighting.ShadowSoftness = 0.3
	Lighting.GlobalShadows = true

	local atmosphere = effect("Atmosphere", "Atmosphere") :: Atmosphere
	atmosphere.Density = 0.26
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(206, 228, 255)
	atmosphere.Decay = Color3.fromRGB(176, 208, 255)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 0.9

	local sky = effect("Sky", "Sky") :: Sky
	sky.StarCount = 0
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 8

	local bloom = effect("BloomEffect", "Bloom") :: BloomEffect
	bloom.Intensity = 0.28
	bloom.Size = 28
	bloom.Threshold = 1.7

	local grade = effect("ColorCorrectionEffect", "ColorCorrection") :: ColorCorrectionEffect
	grade.Saturation = 0.24
	grade.Contrast = 0.1
	grade.Brightness = 0
	grade.TintColor = Color3.fromRGB(255, 252, 246)

	local rays = effect("SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Intensity = 0.05
	rays.Spread = 0.8

	local terrain = workspace.Terrain
	local clouds = terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		clouds = Instance.new("Clouds")
		clouds.Parent = terrain
	end
	clouds.Cover = 0.58
	clouds.Density = 0.5
	clouds.Color = Color3.fromRGB(255, 255, 255)
	clouds.Enabled = true
end

-- API ----------------------------------------------------------------------------------------------

-- Puts a character on the dock, facing the water (stepping on it readies the rod).
function WorldService.teleportToDock(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local spot = Vector3.new(0, 4, (Layout.dockStartZ + Layout.dockEdge) / 2)
	character:PivotTo(CFrame.lookAt(spot, spot + Vector3.new(0, 0, 50)))
end

function WorldService.init(allServices)
	services = allServices
end

function WorldService.start()
	local old = workspace:FindFirstChild("Baseplate")
	if old then
		old:Destroy()
	end
	setLighting()
	services.DataService.onChanged(function(player)
		WorldService.refreshStation(player) -- a bag upgrade shows on the stand
	end)

	world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace

	-- Ground and walls first (Parts, instant) so nobody falls while the kit meshes load.
	Art.start()
	buildHub()
	task.spawn(function()
		buildDock()
		buildSellShop()
		buildGym()
		for _, player in Players:GetPlayers() do
			WorldService.refreshStation(player)
		end
		for _, biome in Biomes.list do
			buildBiome(biome)
			task.wait()
		end
		buildLaneEnd()
	end)
end

return WorldService
