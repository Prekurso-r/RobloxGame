-- Rigid brick geometry and cyclic FK poses exported from the Blender 4.4 source rigs.
-- The part geometry is local to the experience so it keeps the mutation palettes.
local CollectionService = game:GetService("CollectionService")
local EncodingService = game:GetService("EncodingService")
local RunService = game:GetService("RunService")
local BrickCritters = require(script.Parent.BrickCritters)

local FishRig = { TAG = "FishIdleRig" }
local library = script.Parent:WaitForChild("FishData")
local labels = require(library.Labels)

local IDLE_SAMPLES = 20
local CURVE_UNITS = { 420, 420, 420, 200, 200, 200 }
local PART_BYTES = 22
local MAX_DISTANCE = 140
local STYLE_SHADOW = Color3.fromRGB(18, 23, 36)
local STYLE_CREAM = Color3.fromRGB(246, 244, 220)
local WHITE = Color3.new(1, 1, 1)

local biomes = {}
local definitions = {}
local active = setmetatable({}, { __mode = "k" })

local function decode64(source: string): buffer
	return EncodingService:Base64Decode(buffer.fromstring(source))
end

local function vector(source: buffer, offset: number, unit: number, read)
	return Vector3.new(read(source, offset), read(source, offset + 2), read(source, offset + 4)) / unit
end

local function findRaw(biome: string, id: string)
	local entries = biomes[biome]
	if entries == nil then
		local module = library:FindFirstChild(biome)
		entries = if module and module:IsA("ModuleScript") then require(module) else {}
		biomes[biome] = entries
	end
	return entries[id]
end

local function definition(biome: string, id: string)
	local cached = definitions[id]
	if cached then return cached end
	local record = findRaw(biome, id)
	if not record then
		local generated = BrickCritters.get(id)
		if generated then definitions[id] = generated end
		return generated
	end

	local name, length, _, geometry, motion, joints = table.unpack(record)
	local vertices = decode64(geometry)
	local parts = table.create(buffer.len(vertices) // PART_BYTES)
	for offset = 0, buffer.len(vertices) - PART_BYTES, PART_BYTES do
		local flags = buffer.readu8(vertices, offset + 3)
		local angles = vector(vertices, offset + 16, 10000, buffer.readi16)
		table.insert(parts, {
			name = labels[buffer.readu8(vertices, offset)],
			joint = buffer.readu8(vertices, offset + 1),
			color = buffer.readu8(vertices, offset + 2),
			wedge = bit32.btest(flags, 1),
			relief = bit32.btest(flags, 2),
			position = vector(vertices, offset + 4, 1000, buffer.readi16),
			size = vector(vertices, offset + 10, 1000, buffer.readu16),
			rotation = CFrame.Angles(angles.X, angles.Y, angles.Z),
		})
	end

	local rawMotion = decode64(motion)
	local cursor = 0
	local curves = table.create(#joints)
	for n = 1, #joints do
		local mask = buffer.readu8(rawMotion, cursor)
		cursor += 1
		local channels = {}
		for axis = 1, 6 do
			if bit32.btest(mask, bit32.lshift(1, axis - 1)) then
				local values = table.create(IDLE_SAMPLES)
				for sample = 1, IDLE_SAMPLES do
					values[sample] = buffer.readi8(rawMotion, cursor) / CURVE_UNITS[axis]
					cursor += 1
				end
				channels[axis] = values
			end
		end
		curves[n] = channels
	end
	assert(cursor == buffer.len(rawMotion), "Mismatched fish idle data for " .. id)
	cached = { name = name, period = length / 30, parts = parts, joints = joints, curves = curves }
	definitions[id] = cached
	return cached
end

local function palette(primary: Color3, secondary: Color3)
	return {
		primary, primary:Lerp(STYLE_SHADOW, 0.26), primary:Lerp(WHITE, 0.17),
		secondary, secondary:Lerp(STYLE_SHADOW, 0.36), secondary:Lerp(STYLE_CREAM, 0.34),
		primary:Lerp(secondary, 0.54):Lerp(STYLE_CREAM, 0.52), Color3.fromRGB(17, 22, 34),
		Color3.fromRGB(245, 247, 241), WHITE, secondary:Lerp(Color3.fromRGB(245, 250, 255), 0.34),
		Color3.fromRGB(45, 23, 38), Color3.fromRGB(250, 235, 204), primary:Lerp(secondary, 0.36),
		Color3.fromRGB(255, 137, 46), Color3.fromRGB(65, 153, 97), Color3.fromRGB(255, 128, 39),
	}
end

local function solid(part: BasePart)
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.RootPriority = -16
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function pivot(name: string, position: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(0.059, 0.059, 0.059)
	part.CFrame = CFrame.new(position)
	part.Transparency = 1
	solid(part)
	part.Parent = parent
	return part
end

function FishRig.build(model: Model, critter, scale: number, primary: Color3, secondary: Color3, material: Enum.Material?, silhouette: boolean?): BasePart?
	local art = definition(critter.biome, critter.id)
	if not art then return nil end
	local colors = palette(primary, secondary)
	local root = pivot("Body", Vector3.zero, model)
	root.Anchored = true
	root.RootPriority = 16
	local joints = Instance.new("Folder")
	joints.Name = "FishJoints"
	joints.Parent = model
	local nodes = table.create(#art.joints)
	for i, joint in art.joints do
		local name, parent, x, y, z = table.unpack(joint)
		local node = pivot(name, Vector3.new(x, y, z) * scale, joints)
		local previous = if parent == 0 then root else nodes[parent]
		local motor = Instance.new("Motor6D")
		motor.Name = "Joint"
		motor.Part0 = previous
		motor.Part1 = node
		motor.C0 = previous.CFrame:ToObjectSpace(node.CFrame)
		motor.Parent = node
		nodes[i] = node
	end

	for _, piece in art.parts do
		if silhouette and piece.relief then continue end
		local part: BasePart = if piece.wedge then Instance.new("WedgePart") else Instance.new("Part")
		part.Name = piece.name
		part.Size = piece.size * scale
		part.CFrame = CFrame.new(piece.position * scale) * piece.rotation
		part.Color = colors[piece.color]
		solid(part)
		local isPalette = piece.color <= 7 or piece.color == 14
		if isPalette then
			part:SetAttribute("Palette", true)
			if material then part.Material = material end
		elseif piece.color == 11 or piece.color == 17 then
			part.Material = Enum.Material.Neon
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = nodes[piece.joint]
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end

	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("FishBiome", critter.biome)
	model:SetAttribute("FishScale", scale)
	model:SetAttribute("FishIdle", art.name)
	model:SetAttribute("FishIdleSeconds", art.period)
	CollectionService:AddTag(model, FishRig.TAG)
	return root
end

function FishRig.measure(critter): Vector3?
	local art = findRaw(critter.biome, critter.id)
	if art then return Vector3.new(table.unpack(art[3])) * critter.scale end
	local generated = BrickCritters.get(critter.id)
	return if generated then generated.extent * critter.scale else nil
end

-- The index uses a small set of pieces from the actual model as its inexpensive 2D sprite.
local outlinePieces = {
	["Armoured Carapace"] = true, ["Bell"] = true, ["Shell"] = true, ["Shell Deck"] = true,
	["Claw Palm"] = true, ["Claw Pincer"] = true, ["Walking Leg"] = true, ["Tentacle"] = true,
	["Face Plate"] = true, ["Muzzle Plate"] = true, ["Paddle"] = true, ["Antenna"] = true,
	["Thorax"] = true, ["Rear Hull"] = true, ["Head Block"] = true, ["Muzzle"] = true, ["Peduncle"] = true,
	["Caudal Keel"] = true, ["Caudal Main Ray"] = true, ["Caudal Outer Ray"] = true, ["Caudal Fan"] = true,
	["Dorsal Sail"] = true, ["Anal Veil"] = true, ["Fluke Paddle"] = true, ["Pectoral Tip"] = true,
	["Spine Plate"] = true, ["Spine Crest"] = true, ["Stinger Segment"] = true, ["Wing Plate"] = true,
	["Wing Mid Plate"] = true, ["Wing Tip Plate"] = true, ["Disc Center"] = true, ["Brow Plate"] = true,
	["Rostrum"] = true, ["Eye White"] = true, ["Pupil"] = true, ["Tusk Segment"] = true, ["Toucan Upper Bill"] = true,
	["Lure Light"] = true, ["Lure Stem"] = true, ["Lure Arm"] = true, ["Crest Tower"] = true,
}

function FishRig.projection(critter, primary: Color3, secondary: Color3)
	local art = definition(critter.biome, critter.id)
	if not art then return nil end
	local colors = palette(primary, secondary)
	local scale = critter.scale
	local pieces = {}
	for _, part in art.parts do
		if not part.relief and outlinePieces[part.name] then
			local rotation = part.rotation
			local size = part.size * scale
			local u, v, w = rotation.RightVector, rotation.UpVector, rotation.LookVector
			local bounds = Vector3.new(
				math.abs(u.X) * size.X + math.abs(v.X) * size.Y + math.abs(w.X) * size.Z,
				math.abs(u.Y) * size.X + math.abs(v.Y) * size.Y + math.abs(w.Y) * size.Z,
				math.abs(u.Z) * size.X + math.abs(v.Z) * size.Y + math.abs(w.Z) * size.Z
			)
			table.insert(pieces, { part.position * scale, bounds, colors[part.color] })
		end
	end
	return pieces
end

local function track(model: Model)
	local cached = active[model]
	if cached then return cached end
	local biome = model:GetAttribute("FishBiome")
	local id = model:GetAttribute("CritterId")
	local joints = model:FindFirstChild("FishJoints")
	if not biome or not id or not joints then return nil end
	local art = definition(biome, id)
	if not art then return nil end
	local motors, bases = table.create(#art.joints), table.create(#art.joints)
	local scale = model:GetScale()
	for i, joint in art.joints do
		local node = joints:FindFirstChild(joint[1])
		local motor = node and node:FindFirstChild("Joint")
		if not motor or not motor:IsA("Motor6D") then return nil end
		motors[i] = motor
		bases[i] = motor.C0.Position / scale
	end
	cached = { motors = motors, bases = bases, art = art, scale = model:GetAttribute("FishScale") }
	active[model] = cached
	return cached
end

local function interpolate(values, a, b, c, d, wa, wb, wc, wd)
	if not values then return 0 end
	return values[a] * wa + values[b] * wb + values[c] * wc + values[d] * wd
end

-- Sample the same wraparound cubic as the Blender action. All times can be used directly.
function FishRig.poseAt(model: Model, seconds: number, viewport: boolean?)
	local rig = track(model)
	if not rig then return end
	local cycle = (seconds / rig.art.period % 1) * IDLE_SAMPLES
	local index = math.floor(cycle)
	local f = cycle - index
	local f2, f3 = f * f, f * f * f
	local a, b, c, d = (index - 1) % IDLE_SAMPLES + 1, index + 1, (index + 1) % IDLE_SAMPLES + 1, (index + 2) % IDLE_SAMPLES + 1
	local wa, wb, wc, wd = -0.5*f + f2 - 0.5*f3, 1 - 2.5*f2 + 1.5*f3, 0.5*f + 2*f2 - 1.5*f3, -0.5*f2 + 0.5*f3
	local modelScale = model:GetScale()
	for i, motor in rig.motors do
		local curves = rig.art.curves[i]
		local rx = interpolate(curves[4], a, b, c, d, wa, wb, wc, wd)
		local ry = interpolate(curves[5], a, b, c, d, wa, wb, wc, wd)
		local rz = interpolate(curves[6], a, b, c, d, wa, wb, wc, wd)
		local rotation = CFrame.Angles(rx, ry, rz)
		local offset = Vector3.zero
		if i == 1 then
			offset = Vector3.new(
				interpolate(curves[1], a, b, c, d, wa, wb, wc, wd),
				interpolate(curves[2], a, b, c, d, wa, wb, wc, wd),
				interpolate(curves[3], a, b, c, d, wa, wb, wc, wd)
			) * rig.scale * modelScale
		end
		if viewport then
			-- A WorldModel has no Workspace physics step to apply the deferred transform.
			motor.C0 = CFrame.new(rig.bases[i] * modelScale + offset) * rotation
		else
			motor.Transform = CFrame.new(offset) * rotation
		end
	end
end

local function visibleViewport(model: Model): boolean
	local view = model:FindFirstAncestorWhichIsA("ViewportFrame")
	if not view or view.AbsoluteSize.X <= 1 or view.AbsoluteSize.Y <= 1 then return false end
	local node: Instance? = view
	while node do
		if node:IsA("GuiObject") and not node.Visible then return false end
		if node:IsA("LayerCollector") then return node.Enabled end
		node = node.Parent
	end
	return false
end

function FishRig.start()
	RunService.PreSimulation:Connect(function()
		local camera = workspace.CurrentCamera
		local cameraPosition = if camera then camera.CFrame.Position else Vector3.zero
		local time = os.clock()
		for _, model in CollectionService:GetTagged(FishRig.TAG) do
			if not model:IsA("Model") or not model.PrimaryPart then continue end
			if model:IsDescendantOf(workspace) then
				local position = model.PrimaryPart.Position
				if model:GetAttribute("CinematicFish") == true or (position - cameraPosition).Magnitude <= MAX_DISTANCE then
					FishRig.poseAt(model, time + position.X * 0.065 + position.Z * 0.031)
				end
			elseif visibleViewport(model) then
				FishRig.poseAt(model, time, true)
			end
		end
	end)
end

return FishRig
