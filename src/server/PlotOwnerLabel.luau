-- Matches the avatar/name billboard in the user's TOPPLE WorldArtController.
local Players = game:GetService("Players")

local OwnerLabel = {}
local HOME = "rbxassetid://15403180857"
local FACE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

local function stroke(parent: Instance, thickness: number)
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.new(0, 0, 0)
	edge.Thickness = thickness
	edge.LineJoinMode = Enum.LineJoinMode.Round
	edge.Parent = parent
end

function OwnerLabel.mount(anchor: BasePart, owner: Player?, index: number)
	local previous = anchor:FindFirstChild("OwnerName")
	if previous then previous:Destroy() end
	local gui = Instance.new("BillboardGui")
	gui.Name = "OwnerName"
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(168, 72)
	gui.MaxDistance = 700
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(700, 300)
	card.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 0.24
	scale.Parent = card
	local picture = Instance.new("ImageLabel")
	picture.Name = "Avatar"
	picture.BackgroundTransparency = 1
	picture.BorderSizePixel = 0
	picture.AnchorPoint = Vector2.new(0, 0.5)
	picture.Position = UDim2.new(0, 22, 0.5, 0)
	picture.Size = UDim2.fromOffset(220, 220)
	picture.Image = HOME
	picture.ZIndex = 2
	picture.Parent = card
	local circle = Instance.new("UICorner")
	circle.CornerRadius = UDim.new(1, 0)
	circle.Parent = picture
	stroke(picture, 6)
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.FontFace = FACE
	label.Text = if owner then owner.DisplayName else "FREE PLOT"
	label.TextSize = 84
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Position = UDim2.fromOffset(262, 24)
	label.Size = UDim2.new(1, -284, 1, -48)
	label.TextScaled = true
	label.ZIndex = 2
	stroke(label, 8)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 96
	limit.Parent = label
	label.Parent = card
	gui.Parent = anchor
	anchor:SetAttribute("Index", index)
	if owner then
		task.spawn(function()
			local ok, image = pcall(function()
				return (Players:GetUserThumbnailAsync(owner.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180))
			end)
			if ok and picture:IsDescendantOf(game) then picture.Image = image end
		end)
	end
end

return OwnerLabel
