--[[
	Builds the world procedurally out of studded parts: the hub (where plots sit), one area per
	biome with a pond to fish in, gates between biomes, and teleport pads.

	Layout (top-down, +X to the right):

	   [ Hub + plots ] [ Frozen Lake ] | [ Jungle River ] | [ Desert ] | [ Lava ] | [ Nebula ]
	                                   ^ gate (unlock with cash)

	Gates are solid on the server; the client removes the ones the player has unlocked, and the
	server re-checks unlocks on every cast, so a removed gate can't be abused.
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local BigNum = require(Shared.BigNum)
local StudStyle = require(Shared.StudStyle)

local WorldService = {}

local Layout = {
	hubSize = Vector3.new(480, 1, 300), -- hub spans x -240..240
	biomeWidth = 240, -- along X
	biomeDepth = 240, -- along Z
	pondSize = Vector2.new(120, 90), -- X, Z
	zoneMargin = 14, -- how far from the pond edge you can still fish
}
WorldService.Layout = Layout

local services
local world: Folder
local zones: { [string]: BasePart } = {}
local arrivals: { [string]: CFrame } = {}
local gateFronts: { [string]: CFrame } = {}
local padDebounce: { [Player]: number } = {}

local function biomeStartX(order: number): number
	return Layout.hubSize.X / 2 + (order - 1) * Layout.biomeWidth
end

local function label(parent: BasePart, text: string, color: Color3, offsetY: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(240, 60)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 150
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.FredokaOne
	textLabel.TextColor3 = color
	textLabel.TextStrokeTransparency = 0.2
	textLabel.Parent = gui
	gui.Parent = parent
	return textLabel
end

-- Decorations ------------------------------------------------------------------------------------

local DECOR: { [string]: (Folder, Vector3, Random, any) -> () } = {}

function DECOR.Snow(parent, pos, rng, theme)
	if rng:NextNumber() < 0.6 then -- pine tree: stacked shrinking blocks
		StudStyle.block({ size = Vector3.new(2, 4, 2), cframe = CFrame.new(pos + Vector3.new(0, 2, 0)), color = Color3.fromRGB(110, 75, 45), parent = parent })
		for i, w in { 9, 7, 5, 3 } do
			StudStyle.block({
				size = Vector3.new(w, 2.5, w),
				cframe = CFrame.new(pos + Vector3.new(0, 2.5 + i * 2.5, 0)),
				color = if i % 2 == 0 then Color3.fromRGB(245, 250, 255) else Color3.fromRGB(40, 110, 70),
				parent = parent,
			})
		end
	else -- ice chunk
		local s = rng:NextNumber(3, 7)
		StudStyle.block({ size = Vector3.new(s, s * 0.8, s), cframe = CFrame.new(pos + Vector3.new(0, s * 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), color = theme.accent, material = Enum.Material.Ice, transparency = 0.2, parent = parent })
	end
end

function DECOR.Jungle(parent, pos, rng, theme)
	local h = rng:NextInteger(10, 18)
	StudStyle.block({ size = Vector3.new(3, h, 3), cframe = CFrame.new(pos + Vector3.new(0, h / 2, 0)), color = theme.accent, parent = parent })
	StudStyle.block({ size = Vector3.new(12, 3, 12), cframe = CFrame.new(pos + Vector3.new(0, h + 1.5, 0)), color = Color3.fromRGB(50, 140, 50), parent = parent })
	StudStyle.block({ size = Vector3.new(7, 3, 7), cframe = CFrame.new(pos + Vector3.new(0, h + 4.5, 0)), color = Color3.fromRGB(70, 170, 60), parent = parent })
end

function DECOR.Desert(parent, pos, rng, theme)
	if rng:NextNumber() < 0.6 then -- cactus
		local green = Color3.fromRGB(80, 150, 70)
		local h = rng:NextInteger(6, 11)
		StudStyle.block({ size = Vector3.new(2, h, 2), cframe = CFrame.new(pos + Vector3.new(0, h / 2, 0)), color = green, parent = parent })
		StudStyle.block({ size = Vector3.new(3, 1.5, 1.5), cframe = CFrame.new(pos + Vector3.new(1.5, h * 0.5, 0)), color = green, parent = parent })
		StudStyle.block({ size = Vector3.new(1.5, 3, 1.5), cframe = CFrame.new(pos + Vector3.new(2.25, h * 0.5 + 2, 0)), color = green, parent = parent })
	else -- sandstone pillar
		local h = rng:NextInteger(4, 9)
		StudStyle.block({ size = Vector3.new(5, h, 5), cframe = CFrame.new(pos + Vector3.new(0, h / 2, 0)), color = theme.accent, parent = parent })
	end
end

function DECOR.Volcanic(parent, pos, rng, theme)
	local s = rng:NextNumber(4, 9)
	StudStyle.block({ size = Vector3.new(s, s, s), cframe = CFrame.new(pos + Vector3.new(0, s / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), color = theme.accent, parent = parent })
	StudStyle.block({ size = Vector3.new(s * 0.3, 0.4, s + 0.2), cframe = CFrame.new(pos + Vector3.new(0, s * 0.6, 0)), color = Color3.fromRGB(255, 100, 20), material = Enum.Material.Neon, studs = false, parent = parent })
end

function DECOR.Space(parent, pos, rng, _theme)
	local h = rng:NextNumber(5, 12)
	local crystal = StudStyle.block({
		size = Vector3.new(2, h, 2),
		cframe = CFrame.new(pos + Vector3.new(0, h / 2 + rng:NextNumber(0, 4), 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(rng:NextNumber(-15, 15))),
		color = if rng:NextNumber() < 0.5 then Color3.fromRGB(150, 90, 255) else Color3.fromRGB(80, 220, 255),
		material = Enum.Material.Neon,
		transparency = 0.15,
		parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = crystal.Color
	light.Range = 12
	light.Parent = crystal
end

-- Builders ---------------------------------------------------------------------------------------

local function buildHub()
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = world

	StudStyle.block({ name = "Ground", size = Layout.hubSize, cframe = CFrame.new(0, -0.5, 0), color = Color3.fromRGB(100, 180, 90), parent = hub })
	StudStyle.block({ name = "Street", size = Vector3.new(Layout.hubSize.X, 1, 16), cframe = CFrame.new(0, -0.4, 0), color = Color3.fromRGB(160, 160, 165), parent = hub })

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(-200, 0, 0)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 255, 255)
	StudStyle.apply(spawn)
	spawn.Parent = hub
end

local function buildBiome(biome)
	local folder = Instance.new("Folder")
	folder.Name = biome.id
	folder.Parent = world

	local theme = biome.theme
	local x0 = biomeStartX(biome.order)
	local cx = x0 + Layout.biomeWidth / 2
	local px, pz = Layout.pondSize.X, Layout.pondSize.Y
	local w, d = Layout.biomeWidth, Layout.biomeDepth

	local function ground(name, sizeX, sizeZ, centerX, centerZ)
		StudStyle.block({ name = name, size = Vector3.new(sizeX, 1, sizeZ), cframe = CFrame.new(centerX, -0.5, centerZ), color = theme.ground, material = theme.groundMaterial, parent = folder })
	end

	-- Ground with a hole for the pond.
	local stripZ = (d - pz) / 2
	local stripX = (w - px) / 2
	ground("GroundNorth", w, stripZ, cx, pz / 2 + stripZ / 2)
	ground("GroundSouth", w, stripZ, cx, -(pz / 2 + stripZ / 2))
	ground("GroundWest", stripX, pz, x0 + stripX / 2, 0)
	ground("GroundEast", stripX, pz, x0 + w - stripX / 2, 0)

	-- Pond: floor, water, studded rim, invisible walls so players stay on the shore.
	StudStyle.block({ name = "PondFloor", size = Vector3.new(px, 1, pz), cframe = CFrame.new(cx, -10.5, 0), color = theme.accent, parent = folder })
	local water = StudStyle.block({
		name = "Water",
		size = Vector3.new(px, 8, pz),
		cframe = CFrame.new(cx, -5, 0),
		color = theme.water,
		material = theme.waterMaterial,
		transparency = if theme.waterMaterial == Enum.Material.Neon then 0.15 else 0.35,
		canCollide = false,
		studs = false,
		parent = folder,
	})
	water.CanQuery = false
	if theme.waterMaterial == Enum.Material.Neon then
		local light = Instance.new("PointLight")
		light.Color = theme.water
		light.Range = 40
		light.Brightness = 2
		light.Parent = water
	end

	for _, edge in {
		{ Vector3.new(px + 2, 1, 1), Vector3.new(0, 0, pz / 2 + 0.5) },
		{ Vector3.new(px + 2, 1, 1), Vector3.new(0, 0, -(pz / 2 + 0.5)) },
		{ Vector3.new(1, 1, pz), Vector3.new(px / 2 + 0.5, 0, 0) },
		{ Vector3.new(1, 1, pz), Vector3.new(-(px / 2 + 0.5), 0, 0) },
	} do
		local size, offset = edge[1], edge[2]
		StudStyle.block({ name = "Rim", size = size, cframe = CFrame.new(cx + offset.X, 0.5, offset.Z), color = theme.accent, parent = folder })
		StudStyle.block({ name = "Barrier", size = Vector3.new(size.X, 12, size.Z), cframe = CFrame.new(cx + offset.X, 6, offset.Z), color = theme.accent, transparency = 1, studs = false, parent = folder })
	end

	-- Fishing zone: stand anywhere around the pond to cast.
	local zone = Instance.new("Part")
	zone.Name = "FishingZone"
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	zone.Transparency = 1
	zone.Size = Vector3.new(px + Layout.zoneMargin * 2, 20, pz + Layout.zoneMargin * 2)
	zone.CFrame = CFrame.new(cx, 8, 0)
	zone:SetAttribute("Biome", biome.id)
	zone.Parent = folder
	zones[biome.id] = zone

	local sign = StudStyle.block({ name = "PondSign", size = Vector3.new(1, 1, 1), cframe = CFrame.new(cx, 14, 0), color = theme.accent, transparency = 1, canCollide = false, parent = folder })
	label(sign, biome.name, Color3.new(1, 1, 1), 0)

	-- Decorations on the north/south strips.
	local rng = Random.new(biome.order * 1337)
	local decorate = DECOR[theme.decor]
	if decorate then
		for _ = 1, 22 do
			local z = rng:NextNumber(pz / 2 + 12, d / 2 - 6) * (if rng:NextNumber() < 0.5 then 1 else -1)
			local x = rng:NextNumber(x0 + 20, x0 + w - 8)
			decorate(folder, Vector3.new(x, 0, z), rng, theme)
		end
	end

	arrivals[biome.id] = CFrame.new(x0 + 20, 4, 0) * CFrame.Angles(0, -math.pi / 2, 0)

	-- Return pad.
	local home = StudStyle.block({ name = "HomePad", size = Vector3.new(8, 1, 8), cframe = CFrame.new(x0 + 20, 0.1, 30), color = Color3.fromRGB(255, 255, 255), material = Enum.Material.Neon, studs = false, parent = folder })
	home:SetAttribute("Teleport", "Home")
	CollectionService:AddTag(home, "TeleportPad")
	label(home, "Home", Color3.new(1, 1, 1), 4)

	-- Gate (every biome except the starter).
	if biome.unlockCost > 0 then
		local gate = StudStyle.block({
			name = "Gate_" .. biome.id,
			size = Vector3.new(2, 40, d),
			cframe = CFrame.new(x0, 20, 0),
			color = theme.water,
			material = Enum.Material.ForceField,
			transparency = 0.2,
			studs = false,
			parent = folder,
		})
		gate:SetAttribute("Biome", biome.id)
		CollectionService:AddTag(gate, "BiomeGate")

		local post = StudStyle.block({ name = "GatePost", size = Vector3.new(2, 8, 4), cframe = CFrame.new(x0 - 3, 4, 0), color = theme.accent, parent = folder })
		post:SetAttribute("Biome", biome.id)
		CollectionService:AddTag(post, "BiomeGatePost")
		label(post, ("%s\n%s"):format(biome.name, BigNum.formatMoney(biome.unlockCost)), Color3.new(1, 1, 1), 7)

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Unlock " .. biome.name
		prompt.ObjectText = BigNum.formatMoney(biome.unlockCost)
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Parent = post
		prompt.Triggered:Connect(function(player)
			services.ShopService.buyBiome(player, biome.id)
		end)

		gateFronts[biome.id] = CFrame.new(x0 - 10, 4, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	end
end

local function buildHubPads()
	local hub = world:WaitForChild("Hub")
	local count = #Biomes.list
	for i, biome in Biomes.list do
		local x = (i - (count + 1) / 2) * 30
		local pad = StudStyle.block({
			name = "Pad_" .. biome.id,
			size = Vector3.new(10, 1, 10),
			cframe = CFrame.new(x, 0.1, 0),
			color = biome.theme.water,
			material = Enum.Material.Neon,
			studs = false,
			parent = hub,
		})
		pad:SetAttribute("Teleport", biome.id)
		CollectionService:AddTag(pad, "TeleportPad")
		label(pad, biome.name, Color3.new(1, 1, 1), 4)
	end
end

local function onPadTouched(pad: BasePart, hit: BasePart)
	local character = hit.Parent
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end
	local now = os.clock()
	if (padDebounce[player] or 0) > now then
		return
	end
	padDebounce[player] = now + 1.5

	local target = pad:GetAttribute("Teleport")
	if target == "Home" then
		services.PlotService.teleportHome(player)
		return
	end

	local data = services.DataService.get(player)
	if not data then
		return
	end
	if data.biomes[target] then
		character:PivotTo(arrivals[target])
	else
		character:PivotTo(gateFronts[target] or arrivals[Biomes.starter])
		services.NotifyService.send(player, Biomes.byId[target].name .. " is locked - unlock it at the gate!")
	end
end

-- API --------------------------------------------------------------------------------------------

-- Returns the biome id of the fishing zone containing `position` (optionally widened by margin).
function WorldService.getFishingBiome(position: Vector3, margin: number?): string?
	local extra = margin or 0
	for biomeId, zone in zones do
		local rel = zone.CFrame:PointToObjectSpace(position)
		local half = zone.Size / 2
		if math.abs(rel.X) <= half.X + extra and math.abs(rel.Y) <= half.Y + extra and math.abs(rel.Z) <= half.Z + extra then
			return biomeId
		end
	end
	return nil
end

function WorldService.getPond(biomeId: string): BasePart?
	local folder = world:FindFirstChild(biomeId)
	return folder and folder:FindFirstChild("Water") :: BasePart?
end

-- Moves a player to the shore of a biome's pond.
function WorldService.teleportToBiome(player: Player, biomeId: string)
	local character = player.Character
	local arrival = arrivals[biomeId]
	if character and arrival then
		character:PivotTo(arrival)
	end
end

function WorldService.init(allServices)
	services = allServices
end

function WorldService.start()
	local old = workspace:FindFirstChild("Baseplate")
	if old then
		old:Destroy()
	end

	world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace

	buildHub()
	for _, biome in Biomes.list do
		buildBiome(biome)
	end
	buildHubPads()

	for _, pad in CollectionService:GetTagged("TeleportPad") do
		pad.Touched:Connect(function(hit)
			onPadTouched(pad, hit)
		end)
	end

	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(110, 110, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 150)

	Players.PlayerRemoving:Connect(function(player)
		padDebounce[player] = nil
	end)
end

return WorldService
