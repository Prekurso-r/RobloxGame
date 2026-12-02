--[[
	The catch card, shown the moment the roulette has revealed the winner. No plate or background
	(the user's pop-up rule): the critter itself stays standing in 3D where the roulette revealed it
	(Roulette), and the card adds its name in its rarity's colour (2026-12-02, the user: names
	"colored the same as it's rarity. Same as the N in 1 in N"), the rarity and odds, the income as
	outlined text, and the two buttons. A bar that drains is the auto-keep
	timer: the server keeps the catch for you when it runs out.

		Result.build(stage)
		Result.show(result, onDecision("keep" | "sell"))
		Result.hide()
		Result.setKeepHighlight(on)        the tutorial's pulse on the Keep button
]]

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local BigNum = require(Shared.BigNum)

local Chunk = require(script.Parent.Chunk)
local Roulette = require(script.Parent.Roulette)

local Result = {}

local BUTTON_W, BUTTON_H = 300, 84
local TIMER_W = 420

local holder: Frame
local tag: TextLabel
local name: TextLabel
local rarityLine: TextLabel
local stats: TextLabel
local income: TextLabel
local keep: Chunk.Button
local keepLabel: TextLabel
local sell: Chunk.Button
local sellLabel: TextLabel
local timerFill: Frame
local pulse: Frame
local pulseTween: Tween? = nil
local onDecision: ((string) -> ())? = nil
local timerTween: Tween? = nil

local function rarityColor(rarityId: string): Color3
	if rarityId == "Secret" then
		return Color3.new(1, 1, 1)
	end
	return Rarities.byId[rarityId].color
end

local function hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

local function decide(action: string)
	local callback = onDecision
	if callback then
		onDecision = nil -- one answer per catch
		callback(action)
	end
end

function Result.build(stage: Frame)
	local center = Roulette.CENTER.X
	holder = Chunk.frame(stage, "Result", UDim2.fromScale(1, 1))
	holder.Visible = false

	tag = Chunk.label(holder, "", {
		name = "Tag",
		size = 46,
		stroke = 5,
		color = Chunk.TEXT_YELLOW,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromOffset(center, 650), -- under the critter, which hangs dead centre above the card
		boxSize = UDim2.fromOffset(900, 60),
	})
	name = Chunk.label(holder, "", {
		name = "Name",
		size = 66,
		stroke = 7,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromOffset(center, 718),
		boxSize = UDim2.fromOffset(1300, 84),
	})
	name.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 66
	cap.MinTextSize = 28
	cap.Parent = name
	rarityLine = Chunk.label(holder, "", {
		name = "Rarity",
		size = 42,
		stroke = 5,
		rich = true,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromOffset(center, 776),
		boxSize = UDim2.fromOffset(900, 54),
	})
	stats = Chunk.label(holder, "", {
		name = "Stats",
		size = 32,
		stroke = 4,
		rich = true,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromOffset(center, 820),
		boxSize = UDim2.fromOffset(900, 44),
	})
	income = Chunk.label(holder, "", {
		name = "Income",
		size = 50,
		stroke = 6,
		color = Chunk.TEXT_GREEN,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromOffset(center, 866),
		boxSize = UDim2.fromOffset(900, 64),
	})

	keep = Chunk.button(holder, {
		name = "Keep",
		size = UDim2.fromOffset(BUTTON_W, BUTTON_H),
		position = UDim2.fromOffset(center - 175, 948),
		anchor = Vector2.new(0.5, 0.5),
		theme = "green",
		onClick = function()
			decide("keep")
		end,
	})
	keepLabel = Chunk.label(keep.plate, "KEEP", { name = "Text", size = 54, stroke = 6 })
	keepLabel.TextScaled = true
	local keepCap = Instance.new("UITextSizeConstraint")
	keepCap.MaxTextSize = 54
	keepCap.MinTextSize = 22
	keepCap.Parent = keepLabel
	-- The tutorial's pulse lives on its own frame: a plate carries one outline already.
	pulse = Chunk.frame(keep.plate, "Pulse", UDim2.fromScale(1, 1))
	pulse.Visible = false
	pulse.ZIndex = 20

	sell = Chunk.button(holder, {
		name = "Sell",
		size = UDim2.fromOffset(BUTTON_W, BUTTON_H),
		position = UDim2.fromOffset(center + 175, 948),
		anchor = Vector2.new(0.5, 0.5),
		theme = "orange",
		onClick = function()
			decide("sell")
		end,
	})
	sellLabel = Chunk.label(sell.plate, "SELL", { name = "Text", size = 44, stroke = 5 })
	sellLabel.TextScaled = true
	local sellCap = Instance.new("UITextSizeConstraint")
	sellCap.MaxTextSize = 44
	sellCap.MinTextSize = 20
	sellCap.Parent = sellLabel

	-- The auto-keep timer: only a bar that drains.
	local track = Chunk.frame(holder, "Timer", UDim2.fromOffset(TIMER_W, 16), UDim2.fromOffset(center, 1024), Vector2.new(0.5, 0.5))
	track.BackgroundColor3 = Color3.new(0, 0, 0)
	track.BackgroundTransparency = 0.25
	Chunk.stroke(track, 3)
	timerFill = Chunk.frame(track, "Fill", UDim2.fromScale(1, 1))
	timerFill.BackgroundTransparency = 0
	timerFill.BackgroundColor3 = Color3.new(1, 1, 1)
	Chunk.gradient(timerFill, Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 160, 30))
end

function Result.setKeepHighlight(on: boolean)
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end
	if not pulse then
		return
	end
	local old = pulse:FindFirstChildOfClass("UIStroke")
	if old then
		old:Destroy()
	end
	pulse.Visible = on
	if on then
		local stroke = Chunk.stroke(pulse, 3, Color3.fromRGB(255, 240, 120))
		local tween = TweenService:Create(stroke, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 9 })
		pulseTween = tween
		tween:Play()
	end
end

function Result.hide()
	Result.setKeepHighlight(false)
	if timerTween then
		timerTween:Cancel()
		timerTween = nil
	end
	onDecision = nil
	if holder then
		holder.Visible = false
	end
end

function Result.show(result, callback: (string) -> ())
	Result.hide()
	local critter = Critters.byId[result.critterId]
	local rarity = Rarities.byId[critter.rarity]
	local mutation = Mutations.byId[result.mutation]
	local color = rarityColor(rarity.id)

	tag.Text = if result.scripted then "STARTER GIFT!" elseif result.isNewCritter then "NEW CRITTER!" elseif result.isNewMutation then "NEW MUTATION!" else ""
	local title = critter.name
	if mutation.id ~= "Normal" then
		title = mutation.name .. " " .. title
	end
	name.Text = string.upper(title)
	name.TextColor3 = color
	rarityLine.Text = ('<font color="%s">%s</font>  <font size="30">%s</font>'):format(hex(color), string.upper(rarity.name), Roulette.oddsText(rarity.id))
	if mutation.id ~= "Normal" then
		stats.Text = ('SIZE x%.2f   <font color="#FFD83C">%s %s</font>'):format(result.size, string.upper(mutation.name), BigNum.formatMultiplier(mutation.multiplier))
	else
		stats.Text = ("SIZE x%.2f"):format(result.size)
	end
	income.Text = "+" .. BigNum.formatRate(result.income)

	-- Keeping puts it in the bag; a full bag can only sell.
	local keepable = not result.bagFull
	keep.root.Visible = keepable
	keepLabel.Text = "KEEP"
	sellLabel.Text = "SELL " .. BigNum.formatMoney(result.sellValue)
	sell.root.Position = UDim2.fromOffset(Roulette.CENTER.X + (if keepable then 175 else 0), 948)

	onDecision = callback
	local remaining = math.max(1, result.timeout - (Roulette.lastDuration + 1.5))
	timerFill.Size = UDim2.fromScale(1, 1)
	local drain = TweenService:Create(timerFill, TweenInfo.new(remaining, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
	timerTween = drain
	drain:Play()

	holder.Visible = true
end

return Result
