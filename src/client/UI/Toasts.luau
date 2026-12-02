--[[
	Toasts: big white capital letters with a thick outline, typed out letter by letter, stacked under
	the event banner and gone after a few seconds. No plate or background (the user's pop-up rule)
	and not coloured by kind.
]]

local TweenService = game:GetService("TweenService")

local Chunk = require(script.Parent.Chunk)
local Typewriter = require(script.Parent.Typewriter)

local Toasts = {}

local MAX_SHOWN = 2
local SHOWN_FOR = 3.4

local container: Frame
local nextOrder = 0

function Toasts.build(stage: Frame)
	-- Just under the event banner (the tutorial line starts at y = 235, the roulette at 345).
	container = Chunk.frame(stage, "Toasts", UDim2.fromOffset(1500, 112), UDim2.fromOffset(960, 118), Vector2.new(0.5, 0))
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = container
end

function Toasts.show(text: string)
	if not container then
		return
	end
	local shown = {}
	for _, child in container:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(shown, child)
		end
	end
	if #shown >= MAX_SHOWN then
		shown[1]:Destroy()
	end

	nextOrder += 1
	local label = Chunk.label(container, "", {
		name = "Toast",
		size = 46,
		stroke = 6,
		boxSize = UDim2.fromOffset(1500, 0),
		order = nextOrder,
	})
	label.TextWrapped = true
	label.AutomaticSize = Enum.AutomaticSize.Y
	Typewriter.type(label, string.upper(text), 45)

	task.delay(SHOWN_FOR, function()
		if not label.Parent then
			return
		end
		local fade = TweenInfo.new(0.5)
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
		end
		task.delay(0.55, function()
			label:Destroy()
		end)
	end)
end

return Toasts
