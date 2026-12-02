--[[
	Builds blocky, studded critter models. Fish rigs use geometry and movement authored in Blender.

	build(critter, mutationId, visualScale) -> Model (anchored, non-collidable, PrimaryPart = Body)
	The model faces +X at its pivot. Mutation colors/materials override the critter's palette.
	Rainbow critters are tagged "RainbowCritter" so the client can cycle their colors.
]]

local CollectionService = game:GetService("CollectionService")

local Config = script.Parent.Config
local Mutations = require(Config.Mutations)
local StudStyle = require(script.Parent.StudStyle)
local FishRig = require(script.Parent.FishRig)

local CritterModel = {}

local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(20, 20, 20)

type Builder = {
	model: Model,
	scale: number,
	primary: Color3,
	secondary: Color3,
	material: Enum.Material,
}

local function add(b: Builder, name: string, size: Vector3, offset: Vector3, color: Color3, isPalette: boolean?)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size * b.scale
	part.CFrame = CFrame.new(offset * b.scale)
	part.Color = color
	part.Material = if isPalette then b.material else Enum.Material.Plastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	StudStyle.apply(part, { noTexture = true })
	if isPalette then
		part:SetAttribute("Palette", true)
	end
	part.Parent = b.model
	return part
end

local function eyes(b: Builder, x: number, y: number, z: number, size: number)
	for _, side in { -1, 1 } do
		add(b, "Eye", Vector3.new(0.1, size, size), Vector3.new(x, y, z * side), WHITE)
		add(b, "Pupil", Vector3.new(0.06, size * 0.5, size * 0.5), Vector3.new(x + 0.06, y, z * side), BLACK)
	end
end

local SHAPES: { [string]: (Builder) -> BasePart } = {}

function SHAPES.fish(b)
	local body = add(b, "Body", Vector3.new(3, 1.8, 1.2), Vector3.zero, b.primary, true)
	add(b, "Belly", Vector3.new(2.2, 0.5, 1.22), Vector3.new(0.1, -0.6, 0), b.secondary, true)
	add(b, "Tail", Vector3.new(0.5, 1.6, 0.3), Vector3.new(-1.75, 0, 0), b.secondary, true)
	add(b, "TailTip", Vector3.new(0.4, 2.2, 0.3), Vector3.new(-2.1, 0, 0), b.secondary, true)
	add(b, "Fin", Vector3.new(1, 0.6, 0.3), Vector3.new(-0.1, 1.2, 0), b.secondary, true)
	eyes(b, 1.5, 0.35, 0.4, 0.4)
	return body
end

function SHAPES.eel(b)
	local body = add(b, "Body", Vector3.new(1.4, 1, 1), Vector3.new(1.2, 0, 0), b.primary, true)
	add(b, "Seg1", Vector3.new(1.4, 0.9, 0.9), Vector3.new(-0.1, 0.25, 0), b.secondary, true)
	add(b, "Seg2", Vector3.new(1.4, 0.8, 0.8), Vector3.new(-1.4, 0, 0), b.primary, true)
	add(b, "Seg3", Vector3.new(1.2, 0.6, 0.6), Vector3.new(-2.5, 0.25, 0), b.secondary, true)
	add(b, "Fin", Vector3.new(2.8, 0.3, 0.2), Vector3.new(-0.6, 0.7, 0), b.secondary, true)
	eyes(b, 1.95, 0.2, 0.3, 0.3)
	return body
end

function SHAPES.crab(b)
	local body = add(b, "Body", Vector3.new(2.2, 1, 1.8), Vector3.zero, b.primary, true)
	for _, side in { -1, 1 } do
		add(b, "Arm", Vector3.new(0.6, 0.3, 0.3), Vector3.new(1.2, 0, 0.8 * side), b.primary, true)
		add(b, "Claw", Vector3.new(0.8, 0.7, 0.6), Vector3.new(1.7, 0.2, 1 * side), b.secondary, true)
		for _, x in { -0.7, 0, 0.7 } do
			add(b, "Leg", Vector3.new(0.2, 0.6, 0.2), Vector3.new(x, -0.6, 1.0 * side), b.secondary, true)
		end
		add(b, "Stalk", Vector3.new(0.15, 0.5, 0.15), Vector3.new(0.7, 0.75, 0.4 * side), b.primary, true)
		add(b, "Eye", Vector3.new(0.3, 0.3, 0.3), Vector3.new(0.7, 1.1, 0.4 * side), WHITE)
		add(b, "Pupil", Vector3.new(0.1, 0.15, 0.15), Vector3.new(0.86, 1.1, 0.4 * side), BLACK)
	end
	return body
end

function SHAPES.squid(b)
	local body = add(b, "Body", Vector3.new(1.6, 2.2, 1.6), Vector3.new(0, 0.6, 0), b.primary, true)
	add(b, "Cap", Vector3.new(1.0, 0.6, 1.0), Vector3.new(0, 2, 0), b.secondary, true)
	for _, offset in { Vector3.new(0.5, 0, 0.5), Vector3.new(0.5, 0, -0.5), Vector3.new(-0.5, 0, 0.5), Vector3.new(-0.5, 0, -0.5) } do
		add(b, "Tentacle", Vector3.new(0.3, 1.4, 0.3), offset + Vector3.new(0, -1.1, 0), b.secondary, true)
	end
	eyes(b, 0.82, 0.5, 0.4, 0.4)
	return body
end

function SHAPES.ray(b)
	local body = add(b, "Body", Vector3.new(2.2, 0.4, 1.4), Vector3.zero, b.primary, true)
	add(b, "Wings", Vector3.new(1.4, 0.3, 3.4), Vector3.new(-0.1, 0, 0), b.primary, true)
	add(b, "WingTips", Vector3.new(0.7, 0.32, 4), Vector3.new(-0.3, 0, 0), b.secondary, true)
	add(b, "Tail", Vector3.new(2, 0.2, 0.2), Vector3.new(-2.1, 0, 0), b.secondary, true)
	eyes(b, 1.1, 0.3, 0.35, 0.3)
	return body
end

function SHAPES.blob(b)
	local body = add(b, "Body", Vector3.new(2, 1.8, 2), Vector3.zero, b.primary, true)
	add(b, "Spots", Vector3.new(1.2, 0.3, 1.2), Vector3.new(0, 1.05, 0), b.secondary, true)
	add(b, "Mouth", Vector3.new(0.1, 0.2, 0.6), Vector3.new(1.02, -0.3, 0), BLACK)
	eyes(b, 1.0, 0.3, 0.45, 0.5)
	return body
end

local function darken(color: Color3, amount: number): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, s, math.clamp(v * (1 - amount), 0, 1))
end

local function appearance(critter, mutationId: string?)
	local mutation = Mutations.byId[mutationId or "Normal"] or Mutations.byId.Normal

	local primary, secondary = critter.primary, critter.secondary
	if mutation.color then
		primary = mutation.color
		secondary = darken(mutation.color, 0.35)
	end
	return mutation, primary, secondary
end

function CritterModel.measure(critter, mutationId: string?): Vector3
	local size = FishRig.measure(critter)
	if size then return size end
	local model = CritterModel.build(critter, mutationId, 1)
	size = model:GetExtentsSize()
	model:Destroy()
	return size
end

function CritterModel.projection(critter, mutationId: string?)
	local _, primary, secondary = appearance(critter, mutationId)
	return FishRig.projection(critter, primary, secondary)
end

function CritterModel.build(critter, mutationId: string?, visualScale: number?): Model
	local mutation, primary, secondary = appearance(critter, mutationId)
	local model = Instance.new("Model")
	model.Name = critter.name

	local builder: Builder = {
		model = model,
		scale = (visualScale or 1) * critter.scale,
		primary = primary,
		secondary = secondary,
		material = mutation.material or Enum.Material.Plastic,
	}

	local body = FishRig.build(model, critter, builder.scale, primary, secondary, mutation.material)
	if not body then
		local shape = SHAPES[critter.shape] or SHAPES.fish
		body = shape(builder)
	end
	model.PrimaryPart = body

	if mutation.effect == "Rainbow" then
		CollectionService:AddTag(model, "RainbowCritter")
	elseif mutation.effect == "Sparkle" then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(200, 150, 255)
		sparkles.Parent = body
	end

	model:SetAttribute("CritterId", critter.id)
	model:SetAttribute("Mutation", mutation.id)
	CollectionService:AddTag(model, "SwimCritter")
	return model
end

return CritterModel
