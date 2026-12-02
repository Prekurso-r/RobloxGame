--[[
	Punching (2026-12-02): stand at your own bag in the hub gym (the one with your name on it) and punch
	by clicking, holding the mouse, tapping the bag, or using the right trigger. Each punch plays a fist animation,
	swings the bag and tells the server, which adds Strength (PunchService) and answers with how much.
	A QTE ring now and then (QteStart) doubles the Strength of every punch for a few seconds if you
	press while it is on its target.

	Other players' punches reach this client as AnimPlay events, which swing their bags here too.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BigNum = require(Shared.BigNum)
local Layout = require(Shared.Config.Layout)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.State)
local Anim = require(script.Parent.Anim)
local PunchUI = require(script.Parent.Parent.UI.PunchUI)
local Sfx = require(script.Parent.Parent.UI.Sfx)

local PunchController = {}

local player = Players.LocalPlayer
local ENTER, LEAVE = 8.5, 11 -- studs from the punching spot (the server accepts Progression.Punch.range)
local HOLD_EVERY = 0.3 -- seconds between punches while the button is held
local MIN_GAP = 0.19

local active = false
local station: Folder? = nil
local held = false
local lastPunch = 0
local arm = "R"
local scan = 0

-- The bag swings on a spring about its hang point: an angle and a velocity per station.
local swings: { [Folder]: { angle: number, velocity: number } } = {}

local function gym(): Instance?
	local world = workspace:FindFirstChild("World")
	return world and world:FindFirstChild("Gym")
end

local function stationOf(userId: number): Folder?
	local folder = gym()
	if folder then
		for _, child in folder:GetChildren() do
			if child:GetAttribute("OwnerUserId") == userId then
				return child :: Folder
			end
		end
	end
	return nil
end

local function spotOf(s: Folder): Vector3
	local index = s:GetAttribute("Index") :: number
	return (Layout.gymStand(index) * CFrame.new(Layout.punchOffset)).Position
end

local function hangOf(s: Folder): Vector3
	return s:GetAttribute("Hang") :: Vector3
end

local function swing(s: Folder)
	local state = swings[s]
	if not state then
		state = { angle = 0, velocity = 0 }
		swings[s] = state
	end
	state.velocity -= 4.5 -- a negative angle pushes the bag away from the puncher (toward +Z)
end

local function updateSwings(dt: number)
	for s, state in swings do
		local bag = s:FindFirstChild("Bag") :: Model?
		if not bag then
			swings[s] = nil
		else
			state.velocity += (-48 * state.angle - 3.2 * state.velocity) * dt
			state.angle += state.velocity * dt
			local settled = math.abs(state.angle) < 0.002 and math.abs(state.velocity) < 0.02
			if settled then
				state.angle, state.velocity = 0, 0
			end
			local rest = s:GetAttribute("HangFrame") :: CFrame?
			bag:PivotTo((rest or CFrame.new(hangOf(s))) * CFrame.Angles(state.angle, 0, 0))
			if settled then
				swings[s] = nil
			end
		end
	end
end

local function punch()
	local s, character = station, player.Character
	if not active or not s or not character then
		return
	end
	local now = os.clock()
	if now - lastPunch < MIN_GAP then
		return
	end
	lastPunch = now
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local hang = hangOf(s)
		root.CFrame = CFrame.lookAt(root.Position, Vector3.new(hang.X, root.Position.Y, hang.Z))
	end
	Anim.play(character, if arm == "R" then "punchR" else "punchL")
	Remotes.get("Punch"):FireServer(arm)
	arm = if arm == "R" then "L" else "R"
	swing(s)
	Sfx.play("punch")
end

local function setActive(on: boolean)
	if active == on then
		return
	end
	active = on
	held = false
	if on then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:UnequipTools() -- no rod in the hand while punching
		end
	end
end

local function step(dt: number)
	updateSwings(dt)

	-- Find my bag and decide whether I am standing at it (a few times a second).
	scan += dt
	if scan >= 0.2 then
		scan = 0
		station = stationOf(player.UserId)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local locked = character ~= nil and character:GetAttribute("DockLocked") == true
		if station and root and not locked then
			local spot = spotOf(station)
			local distance = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude
			setActive(if active then distance <= LEAVE else distance <= ENTER)
		else
			setActive(false)
		end
	end

	if active and held and os.clock() - lastPunch >= HOLD_EVERY then
		punch()
	end
end

function PunchController.start()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonA then
			PunchUI.qtePress()
			return
		end
		if processed or not active then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			held = true
			punch()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			held = false
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if processed or not active or not station then return end
		local bag = station:FindFirstChild("Bag")
		local camera = workspace.CurrentCamera
		if not bag or not camera then return end
		local ray = camera:ScreenPointToRay(position.X, position.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = {bag}
		if workspace:Raycast(ray.Origin,ray.Direction*160,params) then punch() end
	end)
	RunService.Heartbeat:Connect(step)

	Remotes.get("PunchResult").OnClientEvent:Connect(function(gain: number, total: number, mult: number)
		local data = State.data
		if data then
			data.upgrades.Strength = total
			State.touch()
		end
		local s = station
		if s then
			PunchUI.popup(hangOf(s) + Vector3.new(0, -2, 0), "+" .. BigNum.format(gain, 1), mult > 1)
		end
	end)

	Remotes.get("QteStart").OnClientEvent:Connect(function(id: number, approach: number)
		if active then
			PunchUI.qteStart(id, approach, function(pressed: number)
				Remotes.get("QtePress"):FireServer(pressed)
			end)
		end
	end)
	Remotes.get("QteResult").OnClientEvent:Connect(function(hit: boolean, buffEnds: number)
		PunchUI.qteResult(hit, buffEnds)
	end)

	-- Someone else's punch: their bag swings here too (the arm animation is Anim's).
	Remotes.get("AnimPlay").OnClientEvent:Connect(function(userId: number, kind: string)
		if (kind == "punchR" or kind == "punchL") and userId ~= player.UserId then
			local s = stationOf(userId)
			if s then
				swing(s)
			end
		end
	end)
end

return PunchController
