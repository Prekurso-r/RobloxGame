-- Water displays are built on the viewing client. The server replicates aquarium rosters, not render rigs.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

local Layout = require(Shared.Config.Layout)
local Biomes = require(Shared.Config.Biomes)
local Critters = require(Shared.Config.Critters)
local CritterModel = require(Shared.CritterModel)
local Presentation = require(Shared.CritterPresentation)
local CastCamera = require(script.Parent.CastCamera)

local HabitatLife = {}
local PLOT_RANGE = 113
local POND_CELL = 50
local POND_RANGE = 74
local MAX_POND_FISH = 7
local SPAWN_BUDGET = 4
local active = {}
local rootFolder: Folder

local function seedFor(text: string): number
	local value = 0
	for i=1,#text do value = (value*31 + text:byte(i)) % 999983 end
	return value
end

local function clear(key)
	local existing = active[key]
	if existing then existing.model:Destroy(); active[key] = nil end
end

local function swimPose(state, time: number, viewer: Vector3): CFrame
	local angle = time * state.speed + state.phase
	local x = state.home.X + math.cos(angle) * state.travel.X
	local y = state.home.Y + math.sin(angle*1.15+state.phase) * state.travel.Y
	local z = state.home.Z + math.sin(angle) * state.travel.Z
	local at = state.volume:PointToWorldSpace(Vector3.new(x,y,z))
	return Presentation.facing(at,viewer)
end

local function build(key, spec, viewer)
	local critter = Critters.byId[spec.id]
	if not critter then return end
	local natural = CritterModel.measure(critter, spec.mutation)
	local scale = Presentation.scale(critter,natural,spec.habitat,spec.size,spec.volumeSize)
	local model = CritterModel.build(critter,spec.mutation,scale)
	model:SetAttribute("Habitat",spec.habitat)
	model:SetAttribute("HabitatSlot",spec.slot)
	if spec.biome then model:SetAttribute("PondBiome",spec.biome) end
	CollectionService:RemoveTag(model,"SwimCritter")
	local rng = Random.new(spec.seed)
	local room = spec.volumeSize / 2
	local horizontal = math.sqrt(natural.X^2+natural.Z^2) * scale/2
	local available = Vector3.new(math.max(room.X-horizontal-0.65,0),
		math.max(room.Y-natural.Y*scale/2-0.48,0),math.max(room.Z-horizontal-0.65,0))
	local slot = spec.slot
	local band = (slot-1)%7
	local row = (slot-1)//7
	local home = Vector3.new((band/3-1)*available.X*0.64,
		(if spec.habitat=="Pond" then 0.22 else ((slot*7)%11/5-1)*0.64)*available.Y,
		math.clamp((row/2-0.8),-0.78,0.78)*available.Z*0.67)
	local travel = Vector3.new((available.X-math.abs(home.X))*rng:NextNumber(0.42,0.71),
		(available.Y-math.abs(home.Y))*rng:NextNumber(0.20,0.38),
		(available.Z-math.abs(home.Z))*rng:NextNumber(0.50,0.82))
	local state = {model=model,volume=spec.volume,home=home,travel=travel,phase=rng:NextNumber(0,math.pi*2),
		speed=rng:NextNumber(0.20,0.33),id=spec.id,mutation=spec.mutation}
	model:PivotTo(swimPose(state,os.clock(),viewer))
	model.Parent = rootFolder
	active[key] = state
end

local function aquariumSpecs(viewer: Vector3, specs)
	local folder = workspace:FindFirstChild("Plots")
	if not folder then return end
	for _, plot in folder:GetChildren() do
		local tank = plot:FindFirstChild("Aquarium")
		local water = tank and tank:FindFirstChild("Water")
		local records = plot:FindFirstChild("FishSlots")
		if not water or not water:IsA("BasePart") or not records or (water.Position-viewer).Magnitude > PLOT_RANGE then continue end
		local index = plot:GetAttribute("PlotIndex") or 1
		for _, record in records:GetChildren() do
			local id = record:GetAttribute("CritterId")
			local slot = record:GetAttribute("Slot")
			if typeof(id)=="string" and typeof(slot)=="number" then
				specs[record] = {id=id,slot=slot,seed=seedFor(id)+slot*313+index*107,
					size=record:GetAttribute("Size"),mutation=record:GetAttribute("Mutation") or "Normal",
					habitat="Aquarium",volume=water.CFrame,volumeSize=water.Size,dist=(water.Position-viewer).Magnitude}
			end
		end
	end
end

local pondRoster = {}
local function stock(biome)
	local ready = pondRoster[biome.id]
	if ready then return ready end
	ready = {}
	for _, c in Critters.listByBiome[biome.id] do
		if c.shape == "fish" or c.shape == "eel" or c.shape == "ray" then table.insert(ready,c) end
	end
	pondRoster[biome.id] = ready
	return ready
end

local function pondSpecs(focus: Vector3, specs)
	local distance = focus.Z - Layout.dockEdge
	if distance < -18 or distance > Biomes.laneLength + 12 or math.abs(focus.X) > Layout.corridorHalf + 20 then return end
	local biome = Biomes.biomeAtDistance(distance)
	local cells = {}
	for i=math.max(1,biome.order-1), math.min(#Biomes.list,biome.order+1) do
		local zone = Biomes.list[i]
		for cell=1,math.ceil(Biomes.biomeLength/POND_CELL) do
			local z = Layout.dockEdge + Biomes.bandStart(i) + (cell-0.5)*POND_CELL
			local d = math.abs(z-focus.Z)
			if d <= POND_RANGE then table.insert(cells,{zone=zone,cell=cell,z=z,d=d}) end
		end
	end
	table.sort(cells,function(a,b) return a.d<b.d end)
	local amount = 0
	for _, cell in cells do
		local variants = stock(cell.zone)
		if #variants == 0 then continue end
		local n = if amount==0 then 4 else 2
		for i=1,n do
			if amount>=MAX_POND_FISH then return end
			local id = cell.zone.id .. ":" .. cell.cell .. ":" .. i
			local seed=seedFor(id)
			local c=variants[(cell.cell*3+i-2)%#variants+1]
			local x = math.clamp(focus.X, -Layout.waterHalf+23, Layout.waterHalf-23)
			-- Fish stay below the surface with room for their tails. The school is positioned by cast band, not server state.
			specs[id] = {id=c.id,slot=i+2,seed=seed,mutation="Normal",size=1,habitat="Pond",biome=cell.zone.id,
				volume=CFrame.new(x,Layout.waterY-3.95,cell.z), volumeSize=Vector3.new(42,7.35,POND_CELL-2),dist=cell.d}
			amount += 1
		end
	end
end

local function refresh(viewer: Vector3)
	local desired = {}
	aquariumSpecs(viewer,desired)
	local focus = CastCamera.habitatFocus()
	if not focus then
		local camera = workspace.CurrentCamera
		focus = viewer + camera.CFrame.LookVector * 26
	end
	pondSpecs(focus,desired)
	for key, state in active do
		local wanted=desired[key]
		if not wanted or wanted.id~=state.id or wanted.mutation~=state.mutation then clear(key) end
	end
	local waiting = {}
	for key, spec in desired do
		if not active[key] then table.insert(waiting,{key=key,spec=spec}) end
	end
	table.sort(waiting,function(a,b) return a.spec.dist<b.spec.dist end)
	for i=1, math.min(#waiting, SPAWN_BUDGET) do
		local entry=waiting[i]
		build(entry.key,entry.spec,viewer)
	end
end

function HabitatLife.start()
	rootFolder = Instance.new("Folder")
	rootFolder.Name = "LocalHabitatLife"
	rootFolder.Parent = workspace
	local scanTime, motionTime = 0.20, 0
	RunService:BindToRenderStep("CritterHabitatLife", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local camera = workspace.CurrentCamera
		if not camera then return end
		local viewer = camera.CFrame.Position
		local time = os.clock()
		scanTime += dt
		motionTime += dt
		if scanTime >= 0.20 then scanTime=0; refresh(viewer) end
		if motionTime >= 1/30 then
			motionTime=0
			for _, state in active do
				local root = state.model.PrimaryPart
				if root then root.CFrame = swimPose(state,time,viewer) end
			end
		end
	end)
end

return HabitatLife
