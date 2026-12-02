--[[
	Everything on screen for punching (2026-12-02), in its own ScreenGui:

	  Punch button   a big square key at the bottom right while you stand at your bag (the way to punch on
	                 a phone; a mouse can just click). Hold it to keep punching.
	  Pop-ups        "+N" in white outlined text rising off the bag on every punch; gold and bigger while
	                 the 2x buff is on. No plates (the user's pop-up rule).
	  QTE            a ring closes in on a fixed target ring; press (E, A, click or tap the ring) while it
	                 is on the target. A hit shows PERFECT and starts the buff, a miss shows MISS.
	  Buff           "2X STRENGTH" with a bar that drains over the buff's seconds.

		PunchUI.build(gui)
		PunchUI.setActive(on)                      show or hide the punch key
		PunchUI.onButton(down: () -> (), up: () -> ())
		PunchUI.popup(worldPosition, text, doubled)
		PunchUI.qteStart(id, approach, press: (id) -> ())
		PunchUI.qtePress()                         the keyboard or pad press
		PunchUI.qteResult(hit, buffEndsServerTime)
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Chunk = require(script.Parent.Chunk)
local Layer = require(script.Parent.Layer)

local PunchUI = {}

local RING_START, RING_TARGET = 440, 130
local GOLD = Color3.fromRGB(255, 214, 60)
local GREEN = Color3.fromRGB(110, 255, 70)
local RED = Color3.fromRGB(255, 90, 80)

local popRoot: Frame
local punchKey: Chunk.Button
local ringRoot: Frame
local movingRing: Frame
local targetRing: Frame
local ringLabel: TextLabel
local feedback: TextLabel
local buffHolder: Frame
local buffBar: Frame

local qteId = 0
local qtePending = false
local qtePressed = false
local pressCallback: ((number) -> ())? = nil
local ringToken = 0
local buffToken = 0

local function circle(parent: Instance, name: string, size: number, color: Color3, thickness: number): Frame
	local frame = Chunk.frame(parent, name, UDim2.fromOffset(size, size), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0) -- a true circle
	round.Parent = frame
	local stroke = Chunk.stroke(frame, thickness, color)
	stroke.Name = "Ring"
	return frame
end

function PunchUI.build(gui: ScreenGui)
	-- Pop-ups live on a plain full-screen frame (positions are viewport pixels).
	popRoot = Instance.new("Frame")
	popRoot.Name = "Pops"
	popRoot.BackgroundTransparency = 1
	popRoot.Size = UDim2.fromScale(1, 1)
	popRoot.Parent = gui

	local keyCluster = Layer.cluster(gui, "PunchKey", UDim2.fromOffset(190, 190), UDim2.new(1, -24, 1, -130), Vector2.new(1, 1))
	punchKey = Chunk.button(keyCluster, {
		name = "Key",
		size = UDim2.fromOffset(170, 170),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		theme = "red",
		silent = true,
	})
	punchKey.root.Visible = false
	Chunk.label(punchKey.plate, "PUNCH", { name = "Text", size = 40, stroke = 5 })

	local stage = Layer.stage(gui, "Stage")
	ringRoot = Chunk.frame(stage, "Qte", UDim2.fromOffset(RING_START + 20, RING_START + 20), UDim2.fromOffset(960, 420), Vector2.new(0.5, 0.5))
	ringRoot.Visible = false
	targetRing = circle(ringRoot, "Target", RING_TARGET, Color3.new(1, 1, 1), 8)
	movingRing = circle(ringRoot, "Closing", RING_START, GOLD, 10)
	ringLabel = Chunk.label(ringRoot, "E", { name = "Key", size = 56, stroke = 6, anchor = Vector2.new(0.5, 0.5), position = UDim2.fromScale(0.5, 0.5), boxSize = UDim2.fromOffset(130, 90) })
	-- Clicking or tapping the ring counts as the press (a GuiButton, so it never punches).
	local hit = Instance.new("TextButton")
	hit.Name = "Hit"
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 10
	hit.Parent = ringRoot
	hit.Activated:Connect(function()
		PunchUI.qtePress()
	end)
	feedback = Chunk.label(stage, "", { name = "Feedback", size = 72, stroke = 8, anchor = Vector2.new(0.5, 0.5), position = UDim2.fromOffset(960, 420), boxSize = UDim2.fromOffset(700, 100) })
	feedback.Visible = false

	buffHolder = Chunk.frame(stage, "Buff", UDim2.fromOffset(520, 100), UDim2.fromOffset(960, 262), Vector2.new(0.5, 0.5))
	buffHolder.Visible = false
	Chunk.label(buffHolder, "2X STRENGTH!", { name = "Text", size = 54, stroke = 6, color = GOLD, boxSize = UDim2.new(1, 0, 0, 60) })
	local track = Chunk.frame(buffHolder, "Track", UDim2.fromOffset(420, 18), UDim2.new(0.5, 0, 0, 78), Vector2.new(0.5, 0))
	track.BackgroundTransparency = 0.25
	track.BackgroundColor3 = Color3.new(0, 0, 0)
	Chunk.stroke(track, 3)
	buffBar = Chunk.frame(track, "Fill", UDim2.fromScale(1, 1))
	buffBar.BackgroundTransparency = 0
	buffBar.BackgroundColor3 = Color3.new(1, 1, 1)
	Chunk.gradient(buffBar, Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 160, 30))
	Chunk.studs(buffBar, 0.75, 40)
end

function PunchUI.setActive(on: boolean)
	if punchKey then
		punchKey.root.Visible = on
	end
end

function PunchUI.onButton(down: () -> (), up: () -> ())
	punchKey.root.MouseButton1Down:Connect(down)
	punchKey.root.MouseButton1Up:Connect(up)
	punchKey.root.MouseLeave:Connect(up)
end

-- "+N" rising off a point in the world.
function PunchUI.popup(worldPosition: Vector3, text: string, doubled: boolean)
	local camera = workspace.CurrentCamera
	local point, onScreen = camera:WorldToViewportPoint(worldPosition)
	if not onScreen then
		return
	end
	local size = if doubled then 60 else 44
	local jitter = math.random(-24, 24)
	local label = Chunk.label(popRoot, text, {
		name = "Pop",
		size = size,
		stroke = if doubled then 7 else 5,
		color = if doubled then GOLD else Color3.new(1, 1, 1),
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromOffset(point.X + jitter, point.Y),
		boxSize = UDim2.fromOffset(300, 70),
	})
	local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(label, info, { Position = UDim2.fromOffset(point.X + jitter, point.Y - 110), TextTransparency = 1 }):Play()
	TweenService:Create(stroke, info, { Transparency = 1 }):Play()
	task.delay(0.85, function()
		label:Destroy()
	end)
end

-- The QTE ----------------------------------------------------------------------------------------

local function flash(text: string, color: Color3)
	feedback.Text = text
	feedback.TextColor3 = color
	feedback.Visible = true
	local mine = ringToken
	task.delay(0.9, function()
		if ringToken == mine then
			feedback.Visible = false
		end
	end)
end

function PunchUI.qteStart(id: number, approach: number, press: (number) -> ())
	ringToken += 1
	local mine = ringToken
	qteId, qtePending, qtePressed, pressCallback = id, true, false, press
	feedback.Visible = false
	ringLabel.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "TAP" else "E"
	ringLabel.TextSize = if ringLabel.Text == "TAP" then 44 else 56
	local ring = movingRing:FindFirstChild("Ring") :: UIStroke
	ring.Color = GOLD
	ring.Transparency = 0
	movingRing.Size = UDim2.fromOffset(RING_START, RING_START)
	ringRoot.Visible = true
	TweenService:Create(movingRing, TweenInfo.new(approach, Enum.EasingStyle.Linear), { Size = UDim2.fromOffset(RING_TARGET, RING_TARGET) }):Play()
	task.delay(approach, function()
		-- On the target: the ring turns green for the window, then fades if nobody pressed.
		if ringToken == mine and qtePending then
			ring.Color = GREEN
			TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Transparency = 1 }):Play()
		end
	end)
	task.delay(approach + 0.7, function()
		if ringToken == mine and qtePending then
			qtePending = false
			ringRoot.Visible = false
		end
	end)
end

function PunchUI.qtePress()
	if not qtePending or qtePressed then
		return
	end
	qtePressed = true
	if pressCallback then
		pressCallback(qteId)
	end
end

function PunchUI.qteResult(hit: boolean, buffEnds: number)
	qtePending = false
	ringToken += 1
	ringRoot.Visible = false
	if hit then
		flash("PERFECT!", GREEN)
		buffToken += 1
		local mine = buffToken
		local total = math.max(0.5, buffEnds - workspace:GetServerTimeNow())
		buffHolder.Visible = true
		buffBar.Size = UDim2.fromScale(1, 1)
		TweenService:Create(buffBar, TweenInfo.new(total, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
		task.delay(total, function()
			if buffToken == mine then
				buffHolder.Visible = false
			end
		end)
	else
		-- A press that missed, or a ring nobody pressed in time.
		if qtePressed then
			flash("MISS", RED)
		end
	end
	qtePressed = false
end

return PunchUI
