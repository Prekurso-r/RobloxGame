--[[
	The two bars of a cast, both just bars (no panel, no numbers):

	  Charge   the power meter (2026-12-02, user: "change the button mash into a timed hold and release.
	           The bar needs to look a lot cooler: green at the base and eases off to red through
	           orange"). A tall glossy tube beside the player: the fill rises from the bottom while the
	           button is held, uncovering a fixed green -> orange -> red gradient with studs on it (studs
	           on the fill only), a white needle rides its top, and thin black ticks mark where each
	           biome the player can reach begins. Above it, the biome the cast would land in; before the
	           first hold, HOLD! and a click hint. Letting go pops the bar and it hides.
	  Waiting  fills over the bite time once the bobber has landed.

		CastMeter.build(stage)
		CastMeter.showCharge(reach)            reach = the farthest this player can cast (studs)
		CastMeter.setCharge(power, biomeName)  power 0..1; "" for the biomeName shows HOLD!
		CastMeter.release()                    the cast went: pop and hide
		CastMeter.hideCharge()
		CastMeter.showWaiting(delay, biteTime) fills over biteTime, starting after `delay`
		CastMeter.hideWaiting()
]]

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Progression = require(Shared.Config.Progression)
local Icons = require(Shared.Icons)

local Chunk = require(script.Parent.Chunk)

local CastMeter = {}

local BAR_W, BAR_H = 74, 460
local BAR_X, BAR_Y = 1230, 520 -- stage position of the bar's centre (right of the player)
local WAIT_W, WAIT_H = 300, 26
local WAIT_Y = 905

-- Bottom to top. The stops are bunched toward the top so the bar stays green for the first stretch
-- and then warms quickly through orange into red: the "eases off" the user asked for.
local GRADIENT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 210, 70)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(120, 232, 50)),
	ColorSequenceKeypoint.new(0.52, Color3.fromRGB(240, 222, 40)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 150, 30)),
	ColorSequenceKeypoint.new(0.86, Color3.fromRGB(255, 84, 34)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(226, 28, 40)),
})

local holder: Frame
local pop: UIScale
local fill: Frame
local needle: Frame
local ticks: Frame
local label: TextLabel
local hint: ImageLabel
local waitHolder: Frame
local waitFill: Frame
local waitToken = 0
local waitTween: Tween? = nil
local hideToken = 0

-- The colour of the gradient at `t` (0 bottom .. 1 top), for the label.
local function colorAt(t: number): Color3
	local keys = GRADIENT.Keypoints
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if t <= b.Time then
			return a.Value:Lerp(b.Value, (t - a.Time) / math.max(1e-6, b.Time - a.Time))
		end
	end
	return keys[#keys].Value
end

local function strip(parent: Instance, name: string, x: number, w: number, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.Position = UDim2.new(x, 0, 0, 0)
	frame.Size = UDim2.new(w, 0, 1, 0)
	frame.Parent = parent
	return frame
end

function CastMeter.build(stage: Frame)
	holder = Chunk.frame(stage, "Charge", UDim2.fromOffset(BAR_W, BAR_H), UDim2.fromOffset(BAR_X, BAR_Y), Vector2.new(0.5, 0.5))
	holder.Visible = false
	pop = Instance.new("UIScale")
	pop.Parent = holder

	-- The tube: a black outline, a dark inside with a faint gradient, and a darker band down its right.
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BorderSizePixel = 0
	track.BackgroundColor3 = Color3.fromRGB(26, 28, 40)
	track.Size = UDim2.fromScale(1, 1)
	track.ClipsDescendants = true
	track.Parent = holder
	Chunk.stroke(track, 6)
	Chunk.gradient(track, Color3.fromRGB(60, 64, 86), Color3.fromRGB(22, 24, 34), 0)

	-- The fill grows up from the bottom and uncovers a full-height gradient, so a colour always sits at
	-- the same height (green low, red high) instead of stretching as the fill grows.
	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundTransparency = 1
	fill.BorderSizePixel = 0
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0)
	fill.ClipsDescendants = true
	fill.Parent = track
	local bright = Instance.new("Frame")
	bright.Name = "Bright"
	bright.BorderSizePixel = 0
	bright.BackgroundColor3 = Color3.new(1, 1, 1)
	bright.AnchorPoint = Vector2.new(0, 1)
	bright.Position = UDim2.fromScale(0, 1)
	bright.Size = UDim2.fromOffset(BAR_W, BAR_H)
	bright.Parent = fill
	local gradient = Instance.new("UIGradient")
	gradient.Color = GRADIENT
	gradient.Rotation = -90 -- 0 at the bottom, 1 at the top
	gradient.Parent = bright
	Chunk.studs(bright, 0.72, 37)
	-- Gloss: a pale band down the left, a shaded band down the right, a bright cap line on the fill.
	strip(bright, "Shine", 0.12, 0.2, Color3.new(1, 1, 1), 0.55)
	strip(bright, "Shade", 0.74, 0.26, Color3.new(0, 0, 0), 0.72)
	local cap = Instance.new("Frame")
	cap.Name = "Cap"
	cap.BorderSizePixel = 0
	cap.BackgroundColor3 = Color3.new(1, 1, 1)
	cap.BackgroundTransparency = 0.35
	cap.Size = UDim2.new(1, 0, 0, 5)
	cap.Parent = fill

	-- Where each reachable biome begins.
	ticks = Chunk.frame(track, "Ticks", UDim2.fromScale(1, 1))
	ticks.ZIndex = 4

	-- The needle on the fill's top edge, sticking out of both sides of the tube.
	needle = Instance.new("Frame")
	needle.Name = "Needle"
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.new(0.5, 0, 1, 0)
	needle.Size = UDim2.new(1, 26, 0, 9)
	needle.BackgroundColor3 = Color3.new(1, 1, 1)
	needle.BorderSizePixel = 0
	needle.ZIndex = 6
	needle.Parent = holder
	Chunk.stroke(needle, 3)

	label = Chunk.label(holder, "HOLD!", {
		name = "Label",
		size = 44,
		stroke = 5,
		anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 0, -18),
		boxSize = UDim2.fromOffset(620, 54),
	})
	hint = Chunk.image(holder, Icons.CLICK, 72, UDim2.new(0.5, 0, 1, 52))
	hint.Name = "Hint"

	-- Waiting for a bite: an hourglass and a bar that fills.
	waitHolder = Chunk.frame(stage, "Waiting", UDim2.fromOffset(WAIT_W + 64, WAIT_H), UDim2.fromOffset(960, WAIT_Y), Vector2.new(0.5, 0.5))
	waitHolder.Visible = false
	Chunk.image(waitHolder, Icons.HOURGLASS, 52, UDim2.fromOffset(26, WAIT_H / 2))
	local waitTrack = Chunk.frame(waitHolder, "Track", UDim2.fromOffset(WAIT_W, WAIT_H), UDim2.fromOffset(64, 0))
	waitTrack.BackgroundColor3 = Color3.new(0, 0, 0)
	waitTrack.BackgroundTransparency = 0.25
	Chunk.stroke(waitTrack, 4)
	waitFill = Chunk.frame(waitTrack, "Fill", UDim2.fromScale(0, 1))
	waitFill.BackgroundTransparency = 0
	waitFill.BackgroundColor3 = Color3.new(1, 1, 1)
	Chunk.gradient(waitFill, Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 160, 30))
	Chunk.studs(waitFill, 0.75, 40)
end

local function buildTicks(reach: number)
	ticks:ClearAllChildren()
	local minCast = Progression.Fishing.minCast
	local span = math.max(1, reach - minCast)
	for _, biome in Biomes.list do
		local start = Biomes.bandStart(biome.order)
		if start > minCast and start < reach then
			local t = (start - minCast) / span
			local line = Instance.new("Frame")
			line.Name = biome.id
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Color3.new(0, 0, 0)
			line.AnchorPoint = Vector2.new(0, 0.5)
			line.Position = UDim2.new(0, 0, 1 - t, 0)
			line.Size = UDim2.new(1, 0, 0, 4)
			line.Parent = ticks
		end
	end
end

function CastMeter.showCharge(reach: number)
	hideToken += 1
	buildTicks(reach)
	fill.Size = UDim2.fromScale(1, 0)
	needle.Position = UDim2.new(0.5, 0, 1, 0)
	pop.Scale = 1
	label.Text = "HOLD!"
	label.TextColor3 = Color3.new(1, 1, 1)
	hint.Visible = true
	holder.Visible = true
end

function CastMeter.setCharge(power: number, biomeName: string)
	local t = math.clamp(power, 0, 1)
	fill.Size = UDim2.fromScale(1, t)
	needle.Position = UDim2.new(0.5, 0, 1 - t, 0)
	if biomeName == "" then
		label.Text = "HOLD!"
		label.TextColor3 = Color3.new(1, 1, 1)
	else
		label.Text = string.upper(biomeName)
		label.TextColor3 = colorAt(t):Lerp(Color3.new(1, 1, 1), 0.25)
	end
	hint.Visible = biomeName == ""
end

-- The cast went: the bar pops and goes.
function CastMeter.release()
	hideToken += 1
	local mine = hideToken
	pop.Scale = 1.14
	TweenService:Create(pop, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.3, function()
		if hideToken == mine then
			holder.Visible = false
		end
	end)
end

function CastMeter.hideCharge()
	hideToken += 1
	if holder then
		holder.Visible = false
	end
end

function CastMeter.showWaiting(delay: number, biteTime: number)
	CastMeter.hideWaiting()
	waitToken += 1
	local mine = waitToken
	task.delay(delay, function()
		if waitToken ~= mine then
			return
		end
		waitFill.Size = UDim2.fromScale(0, 1)
		waitHolder.Visible = true
		local tween = TweenService:Create(waitFill, TweenInfo.new(biteTime, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		waitTween = tween
		tween:Play()
	end)
end

function CastMeter.hideWaiting()
	waitToken += 1
	if waitTween then
		waitTween:Cancel()
		waitTween = nil
	end
	if waitHolder then
		waitHolder.Visible = false
	end
end

return CastMeter
