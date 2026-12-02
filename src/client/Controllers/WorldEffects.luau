--[[
	Local-only world effects:
	- Hides sell/buy prompts on plots that aren't yours.
	- Rainbow critters cycle colors; critters in tanks gently bob and sway.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local FishRig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").FishRig)

local WorldEffects = {}

local player = Players.LocalPlayer
local SWIM_DISTANCE = 140

local function plotOwnerOf(instance: Instance): number?
	local plots = workspace:FindFirstChild("Plots")
	local current = instance
	while current and current.Parent ~= plots do
		current = current.Parent
	end
	return current and current:GetAttribute("Owner")
end

local function applyPromptOwnership(prompt: ProximityPrompt)
	prompt.Enabled = plotOwnerOf(prompt) == player.UserId
end

local function watchPlots()
	local plots = workspace:WaitForChild("Plots")
	for _, descendant in plots:GetDescendants() do
		if descendant:IsA("ProximityPrompt") then
			applyPromptOwnership(descendant)
		end
	end
	plots.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("ProximityPrompt") then
			applyPromptOwnership(descendant)
		end
	end)
	local function watchPlot(plot: Instance)
		plot:GetAttributeChangedSignal("Owner"):Connect(function()
			for _, descendant in plot:GetDescendants() do
				if descendant:IsA("ProximityPrompt") then
					applyPromptOwnership(descendant)
				end
			end
		end)
	end
	for _, plot in plots:GetChildren() do
		watchPlot(plot)
	end
	plots.ChildAdded:Connect(watchPlot) -- plots can stream in later
end

local basePivots: { [Model]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function animate()
	local t = os.clock()
	local camera = workspace.CurrentCamera
	local camPos = camera and camera.CFrame.Position or Vector3.zero

	local hue = (t * 0.25) % 1
	for _, model in CollectionService:GetTagged("RainbowCritter") do
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Palette") then
				part.Color = Color3.fromHSV((hue + part.Position.X * 0.02) % 1, 0.8, 1)
			end
		end
	end

	for _, model in CollectionService:GetTagged("SwimCritter") do
		if model:IsA("Model") and model.Parent and not model:HasTag(FishRig.TAG) then
			local base = basePivots[model]
			if not base then
				base = model:GetPivot()
				basePivots[model] = base
			end
			if (base.Position - camPos).Magnitude < SWIM_DISTANCE then
				local phase = base.Position.X * 0.37 + base.Position.Z * 0.21
				local offset = CFrame.new(0, math.sin(t * 2 + phase) * 0.35, 0) * CFrame.Angles(0, math.sin(t * 0.8 + phase) * 0.35, 0)
				model:PivotTo(base * offset)
			end
		end
	end
end

function WorldEffects.start()
	task.spawn(watchPlots)
	FishRig.start()
	RunService.RenderStepped:Connect(animate)
end

return WorldEffects
