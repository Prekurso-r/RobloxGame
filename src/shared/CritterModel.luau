--[[
	Builds blocky, articulated critters from the Blender and native brick art libraries.

	build(critter, mutationId, visualScale) -> Model (anchored, non-collidable, PrimaryPart = Body)
	The model faces +X at its pivot. Mutation colors/materials override the critter's palette.
	Rainbow critters are tagged "RainbowCritter" so the client can cycle their colors.
]]

local CollectionService = game:GetService("CollectionService")

local Config = script.Parent.Config
local Mutations = require(Config.Mutations)
local FishRig = require(script.Parent.FishRig)

local CritterModel = {}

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
	return assert(FishRig.measure(critter), "Missing critter art for " .. critter.id)
end

function CritterModel.projection(critter, mutationId: string?)
	local _, primary, secondary = appearance(critter, mutationId)
	return FishRig.projection(critter, primary, secondary)
end

function CritterModel.build(critter, mutationId: string?, visualScale: number?, silhouette: boolean?): Model
	local mutation, primary, secondary = appearance(critter, mutationId)
	local model = Instance.new("Model")
	model.Name = critter.name

	local scale = (visualScale or 1) * critter.scale
	local body = assert(FishRig.build(model, critter, scale, primary, secondary, mutation.material, silhouette),
		"Missing critter art for " .. critter.id)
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
