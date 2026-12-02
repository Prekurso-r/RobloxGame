--[[
	A critter's 3D model in a ViewportFrame, framed to fit (the bag's slots and cards).

		CritterView.critter(parent, critterId, mutationId) -> ViewportFrame
		CritterView.model(parent, model) -> ViewportFrame     any loose parts (the rod)

	The frame fills its parent. The model is seen three-quarters from the front, lit from above.
]]

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local CritterModel = require(Shared.CritterModel)
local FishRig = require(Shared.FishRig)
local Presentation = require(Shared.CritterPresentation)

local CritterView = {}

local FOV = 30

function CritterView.model(parent: Instance, model: Model): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(190, 190, 200)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-0.4, -1, -0.6)
	view.Parent = parent

	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.Parent = view
	view.CurrentCamera = camera

	local animatedFish = model:HasTag(FishRig.TAG)
	if animatedFish then
		local world = Instance.new("WorldModel")
		world.Name = "AnimatedFish"
		world.Parent = view
		model.Parent = world
	else
		model.Parent = view
	end
	local box, size = model:GetBoundingBox()
	local pitch = if animatedFish and size.Z > size.Y * 1.55 then 0.80 else 0.42
	local direction = Vector3.new(0, pitch, 1).Unit
	if animatedFish then
		box,size=Presentation.centerModel(model,Vector3.zero,direction,if pitch>0.6 then -0.21 else 0)
	end
	local function fit()
		local viewport=view.AbsoluteSize
		if viewport.X<1 or viewport.Y<1 then viewport=Vector2.new(150,150) end
		camera.CFrame=Presentation.frameCamera(box,size,direction,viewport,FOV,0.84,0.86)
	end
	fit()
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	return view
end

function CritterView.critter(parent: Instance, critterId: string, mutationId: string?): ViewportFrame
	local critter = Critters.byId[critterId]
	local model = CritterModel.build(critter, mutationId, 1)
	CollectionService:RemoveTag(model, "SwimCritter")
	CollectionService:RemoveTag(model, "RainbowCritter")
	return CritterView.model(parent, model)
end

return CritterView
