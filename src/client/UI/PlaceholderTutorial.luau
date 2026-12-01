--[[
	PLACEHOLDER tutorial UI - functional only, restyle when the UI preferences arrive.

	One instruction card (top-centre, under the cash counter) with an optional action button, plus a
	"Skip tutorial" button. Keep this API and TutorialController won't need changes:

		PlaceholderTutorial.show(text, buttonText?, onButton?)
		PlaceholderTutorial.hide()
		PlaceholderTutorial.onSkip(callback)
		PlaceholderTutorial.destroy()
]]

local Players = game:GetService("Players")

local PlaceholderTutorial = {}

local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(30, 30, 38)
local TEXT = Color3.fromRGB(240, 240, 240)

local gui: ScreenGui?
local card: Frame
local label: TextLabel
local action: TextButton
local skip: TextButton
local actionCallback: (() -> ())?
local skipCallback: (() -> ())?

local function corner(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = parent
end

local function build()
	if gui then
		return
	end
	gui = Instance.new("ScreenGui")
	gui.Name = "PlaceholderTutorial"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10 -- above the main UI
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 120)
	card.Size = UDim2.fromOffset(540, 70)
	card.BackgroundColor3 = PANEL
	card.Visible = false
	card.Parent = gui
	corner(card)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 220, 80)
	stroke.Thickness = 2
	stroke.Parent = card

	label = Instance.new("TextLabel")
	label.Position = UDim2.fromOffset(14, 6)
	label.Size = UDim2.new(1, -28, 1, -12)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextColor3 = TEXT
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = card

	action = Instance.new("TextButton")
	action.AnchorPoint = Vector2.new(0.5, 0)
	action.Position = UDim2.new(0.5, 0, 1, 8)
	action.Size = UDim2.fromOffset(260, 46)
	action.BackgroundColor3 = Color3.fromRGB(60, 140, 70)
	action.Font = FONT
	action.TextColor3 = TEXT
	action.TextScaled = true
	action.Visible = false
	action.Parent = card
	corner(action)
	action.Activated:Connect(function()
		if actionCallback then
			actionCallback()
		end
	end)

	skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -12, 1, -12)
	skip.Size = UDim2.fromOffset(150, 34)
	skip.BackgroundColor3 = Color3.fromRGB(45, 45, 56)
	skip.Font = FONT
	skip.Text = "Skip tutorial"
	skip.TextColor3 = Color3.fromRGB(190, 190, 200)
	skip.TextScaled = true
	skip.Visible = false
	skip.Parent = gui
	corner(skip)
	skip.Activated:Connect(function()
		if skipCallback then
			skipCallback()
		end
	end)
end

function PlaceholderTutorial.show(text: string, buttonText: string?, onButton: (() -> ())?)
	build()
	label.Text = text
	card.Size = UDim2.fromOffset(540, if #text > 70 then 96 else 70)
	actionCallback = onButton
	action.Text = buttonText or ""
	action.Visible = buttonText ~= nil
	card.Visible = true
	skip.Visible = true
end

function PlaceholderTutorial.hide()
	if gui then
		card.Visible = false
		skip.Visible = false
	end
end

function PlaceholderTutorial.onSkip(callback: () -> ())
	skipCallback = callback
end

function PlaceholderTutorial.destroy()
	if gui then
		gui:Destroy()
		gui = nil
	end
	actionCallback = nil
	skipCallback = nil
end

return PlaceholderTutorial
