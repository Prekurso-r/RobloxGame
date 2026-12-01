--[[
	Client side of the fishing loop: rod input, bobber visuals, and handing results to the UI.
	The server decides everything; this only asks to cast and reports Keep/Sell.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.Parent.UI.PlaceholderUI)

local FishingController = {}

local player = Players.LocalPlayer
local ROD_NAME = "Rod"

local busy = false
local requestToken = 0
local hooked: { [Tool]: boolean } = {}
local bobber: BasePart? = nil

local castRequest: RemoteEvent
local catchDecision: RemoteEvent

local function clearBobber()
	if bobber then
		bobber:Destroy()
		bobber = nil
	end
end

local function spawnBobber(biomeId: string)
	clearBobber()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local rod = character and character:FindFirstChild(ROD_NAME)
	local handle = rod and rod:FindFirstChild("Handle") :: BasePart?
	local world = workspace:FindFirstChild("World")
	local area = world and world:FindFirstChild(biomeId)
	local water = area and area:FindFirstChild("Water") :: BasePart?
	if not root or not handle or not water then
		return
	end

	-- Land the bobber on the water in front of the player, clamped inside the pond.
	local guess = root.Position + root.CFrame.LookVector * 14
	local rel = water.CFrame:PointToObjectSpace(guess)
	local half = water.Size / 2 - Vector3.new(3, 0, 3)
	local clamped = Vector3.new(math.clamp(rel.X, -half.X, half.X), half.Y + 0.3, math.clamp(rel.Z, -half.Z, half.Z))
	local target = water.CFrame:PointToWorldSpace(clamped)

	local part = Instance.new("Part")
	part.Name = "Bobber"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(0.8, 0.8, 0.8)
	part.Color = Color3.fromRGB(255, 60, 60)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Position = handle.Position
	part.Parent = workspace

	local tip = handle:FindFirstChild("Tip") :: Attachment?
	if tip then
		local attachment = Instance.new("Attachment")
		attachment.Parent = part
		local line = Instance.new("Beam")
		line.Attachment0 = tip
		line.Attachment1 = attachment
		line.Width0 = 0.05
		line.Width1 = 0.05
		line.Color = ColorSequence.new(Color3.new(1, 1, 1))
		line.FaceCamera = true
		line.Parent = part
	end

	-- Simple arc: up, then down onto the target.
	local mid = (part.Position + target) / 2 + Vector3.new(0, 8, 0)
	local up = TweenService:Create(part, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = mid })
	local down = TweenService:Create(part, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target })
	up.Completed:Connect(function()
		if bobber == part then
			down:Play()
		end
	end)
	up:Play()
	bobber = part
end

local function bite()
	local part = bobber
	if not part then
		return
	end
	local pos = part.Position
	local dip = TweenService:Create(part, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 2, true), { Position = pos - Vector3.new(0, 1, 0) })
	dip:Play()
	task.delay(0.6, function()
		if bobber == part then
			clearBobber()
		end
	end)
end

local function onActivated()
	if busy then
		return
	end
	busy = true
	requestToken += 1
	local token = requestToken
	castRequest:FireServer()
	-- If the server rejected the cast (not at a pond, etc.) it never answers; unlock input.
	task.delay(1, function()
		if requestToken == token and not UI.isFishing() then
			busy = false
		end
	end)
end

local function hookTool(tool: Instance)
	if tool:IsA("Tool") and tool.Name == ROD_NAME and not hooked[tool] then
		hooked[tool] = true
		tool.Activated:Connect(onActivated)
		tool.AncestryChanged:Connect(function()
			if not tool.Parent then
				hooked[tool] = nil
			end
		end)
	end
end

local function watchContainer(container: Instance)
	for _, child in container:GetChildren() do
		hookTool(child)
	end
	container.ChildAdded:Connect(hookTool)
end

function FishingController.start()
	castRequest = Remotes.get("CastRequest")
	catchDecision = Remotes.get("CatchDecision")

	local function onCharacter(character: Model)
		busy = false
		clearBobber()
		UI.resetFishing()
		watchContainer(character)
		watchContainer(player:WaitForChild("Backpack"))
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end

	Remotes.get("CastStarted").OnClientEvent:Connect(function(info)
		busy = true
		spawnBobber(info.biome)
		UI.showWaiting(info.biteTime)
	end)

	Remotes.get("CastResult").OnClientEvent:Connect(function(result)
		bite()
		UI.hideWaiting()
		UI.playRoulette(result, function()
			UI.showResult(result, function(action: string)
				catchDecision:FireServer(action)
			end)
		end)
	end)

	Remotes.get("CastCancelled").OnClientEvent:Connect(function(reason: string)
		busy = false
		clearBobber()
		UI.resetFishing()
		if reason ~= "" then
			UI.notify(reason, Color3.fromRGB(255, 160, 120))
		end
	end)

	Remotes.get("CatchResolved").OnClientEvent:Connect(function(message: string)
		busy = false
		UI.hideResult()
		UI.notify(message)
	end)
end

return FishingController
