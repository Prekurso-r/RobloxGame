--[[
	The tutorial's on-screen guidance: one line of big typed capitals under the event banner (no plate,
	the user's pop-up rule), an optional action button, and a SKIP button in the top-right corner.

		TutorialPrompt.show(text, buttonText?, onButton?)
		TutorialPrompt.hide()
		TutorialPrompt.onSkip(callback)
		TutorialPrompt.destroy()
]]

local Chunk = require(script.Parent.Chunk)
local Layer = require(script.Parent.Layer)
local Typewriter = require(script.Parent.Typewriter)

local TutorialPrompt = {}

local gui: ScreenGui? = nil
local line: TextLabel
local action: Chunk.Button
local actionLabel: TextLabel
local skip: Chunk.Button
local actionCallback: (() -> ())? = nil
local skipCallback: (() -> ())? = nil
local finishTyping: (() -> ())? = nil

local function build()
	if gui then
		return
	end
	local screen = Layer.gui("Tutorial", 10) -- above the HUD and the menus
	gui = screen
	local stage = Layer.stage(screen, "Stage")

	line = Chunk.label(stage, "", {
		name = "Line",
		size = 54,
		stroke = 7,
		anchor = Vector2.new(0.5, 0),
		position = UDim2.fromOffset(960, 235),
		boxSize = UDim2.fromOffset(1500, 0),
	})
	line.TextWrapped = true
	line.AutomaticSize = Enum.AutomaticSize.Y
	line.Visible = false

	action = Chunk.button(stage, {
		name = "Action",
		size = UDim2.fromOffset(460, 96),
		position = UDim2.fromOffset(960, 700),
		anchor = Vector2.new(0.5, 0),
		theme = "green",
		onClick = function()
			if actionCallback then
				actionCallback()
			end
		end,
	})
	actionLabel = Chunk.label(action.plate, "", { name = "Text", size = 44, stroke = 5 })
	actionLabel.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 44
	cap.MinTextSize = 20
	cap.Parent = actionLabel
	action.root.Visible = false

	skip = Chunk.button(stage, {
		name = "Skip",
		size = UDim2.fromOffset(190, 64),
		position = UDim2.fromOffset(1890, 96),
		anchor = Vector2.new(1, 0),
		theme = "grey",
		onClick = function()
			if skipCallback then
				skipCallback()
			end
		end,
	})
	Chunk.label(skip.plate, "SKIP", { name = "Text", size = 34, stroke = 4 })
	skip.root.Visible = false
end

function TutorialPrompt.show(text: string, buttonText: string?, onButton: (() -> ())?)
	build()
	if finishTyping then
		finishTyping()
	end
	line.Visible = true
	finishTyping = Typewriter.type(line, string.upper(text), 42)
	actionCallback = onButton
	actionLabel.Text = string.upper(buttonText or "")
	action.root.Visible = buttonText ~= nil
	skip.root.Visible = true
end

function TutorialPrompt.hide()
	if gui then
		line.Visible = false
		action.root.Visible = false
		skip.root.Visible = false
	end
end

function TutorialPrompt.onSkip(callback: () -> ())
	skipCallback = callback
end

function TutorialPrompt.destroy()
	if gui then
		gui:Destroy()
		gui = nil
	end
	finishTyping = nil
	actionCallback = nil
	skipCallback = nil
end

return TutorialPrompt
