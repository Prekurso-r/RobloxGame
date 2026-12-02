--[[
	Client side of the fishing loop: the hold-and-release cast, the hook's flight, and handing
	results to the UI. The server decides everything; this only sends how full the meter was and,
	later, Keep or Sell.

	Casting (2026-12-02, the user: "change the button mash into a timed hold and release" and "The
	rod casting mechanism should automatically start when players step on the brown area at the
	entrance of the biomes"): stepping onto the dock holds the player there (DockService anchors them,
	so nobody walks while they cast), takes the rod out, and shows the meter with the camera behind
	them. Hold the button (click, touch or the right trigger): the character winds the rod back and
	the meter rises, easing at the top and falling back if you keep holding; let go and the rod is
	thrown (the hook leaves it a moment into the throw) at that power. A fuller meter casts farther (up to your Strength), and where the hook
	lands decides the biome, which the meter names while you hold. The camera follows the hook out
	over the canyon. When something bites, the fish is lured up out of the water on the line (Lure),
	then the roulette plays over it (CastCamera frames it dead centre). Back on the dock after a
	catch, the rod is ready again; the Leave button walks you off the dock.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Layout = require(Shared.Config.Layout)
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local Remotes = require(Shared.Remotes)
local TackleArt = require(Shared.TackleArt)

local State = require(script.Parent.State)
local Anim = require(script.Parent.Anim)
local Lure = require(script.Parent.Lure)
local CastCamera = require(script.Parent.CastCamera)
local UI = require(script.Parent.Parent.UI.GameUI)
local Sfx = require(script.Parent.Parent.UI.Sfx)

local FishingController = {}

local player = Players.LocalPlayer
local ROD_NAME = "Rod"
local HOLD_INPUTS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}

local busy = false -- a cast is out (flying, waiting for a bite, or the result is up)
local ready = false -- on the dock with the meter up, waiting for a hold
local readySince = 0
local holding: InputObject? = nil
local holdStarted = 0
-- A press this soon after the rod got ready is the tail of the click that closed the catch card, and
-- a hold shorter than MIN_HOLD is a tap: neither casts.
local READY_GRACE = 0.4
local MIN_HOLD = 0.15
local power = 0
local requestToken = 0
local hook: Model? = nil
local landing: Vector3? = nil -- where the current cast's hook came down (the roulette plays there)
local flightConnection: RBXScriptConnection? = nil

local castRequest: RemoteEvent
local catchDecision: RemoteEvent
local animRelay: RemoteEvent

local function isLocked(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("DockLocked") == true
end

-- Plays an animation on my character now and tells the server so everyone else sees it too.
local function act(kind: string)
	local character = player.Character
	if not character then
		return
	end
	if kind == "windupStop" then
		Anim.stop(character, "windup")
	else
		Anim.play(character, kind)
	end
	animRelay:FireServer(kind)
end

-- The rod and the dock -------------------------------------------------------------------------------

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function onDock(): boolean
	local root = rootPart()
	return root ~= nil and Layout.inCastZone(root.Position)
end

-- Takes the rod out if it is in the backpack. Returns whether it is in hand.
local function holdRod(): boolean
	local character = player.Character
	if not character then
		return false
	end
	if character:FindFirstChild(ROD_NAME) then
		return true
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChild("Backpack")
	local rod = backpack and backpack:FindFirstChild(ROD_NAME)
	if humanoid and rod and rod:IsA("Tool") and humanoid.Health > 0 then
		humanoid:EquipTool(rod)
	end
	return false
end

-- Charging -------------------------------------------------------------------------------------------

-- How full the meter is `held` seconds into a hold: up in riseTime, easing in and out at both ends,
-- then back down and up again for as long as it is held.
local function meterAt(held: number): number
	local rise = Progression.Fishing.riseTime
	return (1 - math.cos(math.pi * held / rise)) / 2
end

local function showMeter()
	local data = State.data
	if not data then
		return
	end
	UI.showCharge(Economy.maxCastDistance(data))
end

local function enterReady()
	local root = rootPart()
	if not root then
		return
	end
	ready = true
	readySince = os.clock()
	holding = nil
	power = 0
	CastCamera.behind(root) -- face the biomes, camera behind the player
	showMeter()
end

local function leaveReady()
	if ready then
		if holding then
			act("windupStop")
		end
		ready = false
		holding = nil
		UI.hideCharge()
		CastCamera.release()
	end
end

local function fire()
	local sent = power
	ready = false
	holding = nil
	busy = true
	act("windupStop")
	act("throw")
	UI.releaseCharge()
	requestToken += 1
	local token = requestToken
	castRequest:FireServer(sent)
	-- If the server rejected the cast (stepped off the dock, etc.) it never answers; unlock input.
	task.delay(1, function()
		if requestToken == token and not UI.isFishing() then
			busy = false
			CastCamera.release()
		end
	end)
end

local function onInputBegan(input: InputObject, processed: boolean)
	if processed or not ready or busy or holding or os.clock() - readySince < READY_GRACE then
		return
	end
	if HOLD_INPUTS[input.UserInputType] or input.KeyCode == Enum.KeyCode.ButtonR2 then
		holding = input
		holdStarted = os.clock()
		power = 0
		act("windup")
		Sfx.play("press")
	end
end

local function onInputEnded(input: InputObject)
	local held = holding
	if not held or not ready or busy then
		return
	end
	local same = input == held
		or (input.UserInputType == held.UserInputType and held.UserInputType ~= Enum.UserInputType.Touch)
	if not same then
		return
	end
	if os.clock() - holdStarted < MIN_HOLD then
		holding = nil
		act("windupStop")
		UI.setCharge(0, "")
		return
	end
	fire()
end

-- Every frame: start or stop the ready state with the dock, and move the meter while held.
local function step()
	local locked = isLocked()
	UI.setLeave(locked and not busy)
	if busy then
		return
	end
	local root = rootPart()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local alive = root ~= nil and humanoid ~= nil and humanoid.Health > 0
	if alive and locked and onDock() and State.data then
		local rodInHand = holdRod()
		if not ready and rodInHand then
			enterReady()
		end
	elseif ready then
		leaveReady()
	end

	if ready and holding then
		power = meterAt(os.clock() - holdStarted)
		local data = State.data
		local biome = if data then Biomes.biomeAtDistance(Economy.castDistance(data, power)) else nil
		UI.setCharge(power, if biome then biome.name else "")
	end
end

-- The hook ----------------------------------------------------------------------------------------

local function clearHook()
	if flightConnection then
		flightConnection:Disconnect()
		flightConnection = nil
	end
	if hook then
		hook:Destroy()
		hook = nil
	end
end

-- A small metal fishing hook made of blocks: eye, shank, bend and point. Its pivot is the eye, where
-- the line ties on.
local function buildHook(): (Model, Attachment)
	local model = Instance.new("Model")
	model.Name = "Hook"
	local metal = Color3.fromRGB(205, 210, 220)
	local function piece(name: string, size: Vector3, offset: Vector3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(offset)
		part.Color = metal
		part.Material = Enum.Material.Metal
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = model
		return part
	end
	local eye = piece("Line Tether", Vector3.new(0.17, 0.17, 0.17), Vector3.new(0, 0, 0))
	eye.Transparency = 1
	TackleArt.float(eye, Color3.fromRGB(251, 114, 58))
	piece("Shank", Vector3.new(0.2, 1.8, 0.2), Vector3.new(0, -1.1, 0))
	piece("Bend", Vector3.new(0.9, 0.2, 0.2), Vector3.new(0.35, -2, 0))
	piece("Point", Vector3.new(0.2, 0.8, 0.2), Vector3.new(0.7, -1.7, 0))
	piece("Barb", Vector3.new(0.35, 0.2, 0.2), Vector3.new(0.55, -1.4, 0))
	model.PrimaryPart = eye
	local attachment = Instance.new("Attachment")
	attachment.Parent = eye
	return model, attachment
end

-- The hook leaves the rod tip, flies an arc with the camera following it, and lands where the
-- server says the cast ends.
local function spawnHook(info)
	clearHook()
	local character = player.Character
	local rod = character and character:FindFirstChild(ROD_NAME)
	local handle = rod and rod:FindFirstChild("Handle") :: BasePart?
	if not handle then
		return
	end
	local tip = handle:FindFirstChild("Tip") :: Attachment?
	local start = if tip then tip.WorldPosition else handle.Position
	-- The eye rests just above the water, the hook itself under the surface.
	local target: Vector3 = info.target + Vector3.new(0, 0.6, 0)

	local model, attachment = buildHook()
	model:PivotTo(CFrame.new(start))
	model.Parent = workspace
	if tip then
		local line = Instance.new("Beam")
		line.Attachment0 = tip
		line.Attachment1 = attachment
		line.Width0 = 0.08
		line.Width1 = 0.08
		line.Color = ColorSequence.new(Color3.new(1, 1, 1))
		line.FaceCamera = true
		line.Parent = model
	end
	hook = model
	CastCamera.follow(model.PrimaryPart :: BasePart)
	Sfx.play("cast")

	-- A far cast arcs higher; the hook tumbles while it flies and hangs straight once it lands.
	local height = math.clamp(8 + info.distance * 0.22, 8, 40)
	local began = os.clock()
	local flight = math.max(0.05, info.flight)
	flightConnection = RunService.Heartbeat:Connect(function()
		local alpha = math.min(1, (os.clock() - began) / flight)
		local position = start:Lerp(target, alpha) + Vector3.new(0, math.sin(alpha * math.pi) * height, 0)
		model:PivotTo(CFrame.new(position) * CFrame.Angles(0, 0, (1 - alpha) * alpha * 12))
		if alpha >= 1 then
			if flightConnection then
				flightConnection:Disconnect()
				flightConnection = nil
			end
			Sfx.play("splash")
		end
	end)
end

-- Something bites: the hook is tugged under twice. It stays in the water for the roulette.
local function bite()
	local model = hook
	if not model then
		return
	end
	Sfx.play("bite")
	local rest = model:GetPivot()
	task.spawn(function()
		for _ = 1, 2 do
			for _, depth in { 0.5, 1, 0.5, 0 } do
				if hook ~= model then
					return
				end
				model:PivotTo(rest - Vector3.new(0, depth, 0))
				task.wait(0.04)
			end
		end
	end)
end

function FishingController.start()
	castRequest = Remotes.get("CastRequest")
	catchDecision = Remotes.get("CatchDecision")
	animRelay = Remotes.get("AnimRelay")

	local function onCharacter(_character: Model)
		busy = false
		ready = false
		holding = nil
		Lure.cancel()
		clearHook()
		CastCamera.release()
		UI.resetFishing()
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end

	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	RunService.Heartbeat:Connect(step)

	-- New Strength moves the meter's biome ticks: rebuild it while it is up and idle.
	State.changed:Connect(function()
		if ready and not holding then
			showMeter()
		end
	end)

	Remotes.get("CastStarted").OnClientEvent:Connect(function(info)
		busy = true
		ready = false
		holding = nil
		landing = info.target
		-- The throw is under way: the hook leaves the rod a moment in, at the flick.
		local delay = Progression.Fishing.castDelay
		UI.showWaiting(delay + info.flight, info.biteTime)
		task.delay(delay, function()
			if busy then
				spawnHook(info)
			end
		end)
	end)

	Remotes.get("CastResult").OnClientEvent:Connect(function(result)
		bite()
		UI.hideWaiting()
		local spot = landing or (if hook then hook:GetPivot().Position else Vector3.new(0, Layout.waterY, Layout.dockEdge + 40))
		spot = Vector3.new(spot.X, Layout.waterY, spot.Z)
		-- The camera settles on the spot the fish will hang at (dead centre), and after the hook has been
		-- tugged the fish is pulled up out of the water on the line; then the roulette plays over it.
		local center = UI.rouletteCenter(spot)
		CastCamera.show(center)
		task.delay(0.45, function()
			if not busy then
				return
			end
			Lure.play(center, hook, Progression.Fishing.lureTime, result.biome, function()
				clearHook()
				local seconds = UI.playRoulette(result, spot, function()
					UI.showResult(result, function(action: string)
						catchDecision:FireServer(action)
					end)
				end)
				CastCamera.zoom(seconds)
			end)
		end)
	end)

	Remotes.get("CastCancelled").OnClientEvent:Connect(function(reason: string)
		busy = false
		ready = false
		holding = nil
		Lure.cancel()
		clearHook()
		CastCamera.release()
		UI.resetFishing()
		if reason ~= "" then
			UI.notify(reason)
		end
	end)

	Remotes.get("CatchResolved").OnClientEvent:Connect(function(message: string)
		busy = false
		Lure.cancel()
		clearHook()
		CastCamera.release()
		UI.hideResult()
		UI.notify(message)
	end)
end

return FishingController
