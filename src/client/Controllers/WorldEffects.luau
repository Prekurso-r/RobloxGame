-- Local prompt ownership, ambient swimmers and mutation effects.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local FishRig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").FishRig)

local HabitatLife = require(script.Parent.HabitatLife)
local WorldEffects = {}

local player = Players.LocalPlayer
local rainbowTime = 0

local function plotOwnerOf(instance: Instance): number?
	local plots = workspace:FindFirstChild("Plots")
	local current = instance
	while current and current.Parent ~= plots do
		current = current.Parent
	end
	return current and current:GetAttribute("Owner")
end

local function applyPromptOwnership(prompt: ProximityPrompt)
	prompt.Enabled = plotOwnerOf(prompt) == player.UserId and prompt:GetAttribute("Available") ~= false
end

local function watchPrompt(prompt: ProximityPrompt)
	applyPromptOwnership(prompt)
	prompt:GetAttributeChangedSignal("Available"):Connect(function() applyPromptOwnership(prompt) end)
end

local function watchPlots()
	local plots = workspace:WaitForChild("Plots")
	for _, descendant in plots:GetDescendants() do
		if descendant:IsA("ProximityPrompt") then watchPrompt(descendant) end
	end
	plots.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("ProximityPrompt") then watchPrompt(descendant) end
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

local function animate(dt: number)
	rainbowTime += dt
	if rainbowTime < 1/16 then return end
	rainbowTime = 0
	local camera = workspace.CurrentCamera
	if not camera then return end
	local hue = (os.clock() * 0.25) % 1
	for _, model in CollectionService:GetTagged("RainbowCritter") do
		if not model:IsA("Model") or not model.PrimaryPart or not model:IsDescendantOf(workspace) then continue end
		local visible = model:GetAttribute("CinematicFish") or (model.PrimaryPart.Position-camera.CFrame.Position).Magnitude <= 145
		if not visible then continue end
		local root = model.PrimaryPart.CFrame
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") and part:GetAttribute("Palette") then
				part.Color=Color3.fromHSV((hue+root:PointToObjectSpace(part.Position).X*0.06)%1,0.80,1)
			end
		end
	end
end

function WorldEffects.start()
	task.spawn(watchPlots)
	FishRig.start()
	HabitatLife.start()
	RunService.RenderStepped:Connect(animate)
end

return WorldEffects
