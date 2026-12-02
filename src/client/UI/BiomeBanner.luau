-- A screen-space biome name follows the hook through the canyon.
local RunService=game:GetService("RunService")
local TweenService=game:GetService("TweenService")
local Players=game:GetService("Players")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes=require(Shared.Config.Biomes)
local Layout=require(Shared.Config.Layout)
local CastCamera=require(script.Parent.Parent.Controllers.CastCamera)
local Chunk=require(script.Parent.Chunk)

local BiomeBanner={}
local GLYPHS={"❄","✦","☀","▲","✧","❈","◇","◈","❄","✿","◆","✺","◉","☾","◇"}

function BiomeBanner.build(gui: ScreenGui)
	local band=Instance.new("Frame")
	band.Name="BiomeBanner"
	band.AnchorPoint=Vector2.new(0.5,0.5)
	band.Position=UDim2.fromScale(0.5,0.168)
	band.Size=UDim2.new(0.56,0,0,43)
	band.BackgroundColor3=Color3.fromRGB(16,36,41)
	band.BackgroundTransparency=0.36
	band.BorderSizePixel=0
	band.ZIndex=10
	band.Visible=false
	band.Parent=gui
	local size=Instance.new("UISizeConstraint")
	size.MinSize=Vector2.new(200,37)
	size.MaxSize=Vector2.new(680,49)
	size.Parent=band
	local fade=Instance.new("UIGradient")
	fade.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.24,0),
		NumberSequenceKeypoint.new(0.76,0),NumberSequenceKeypoint.new(1,1)})
	fade.Parent=band
	local text=Chunk.label(band,"",{name="BiomeName",size=27,stroke=3,boxSize=UDim2.fromScale(1,1)})
	text.ZIndex=11
	local elapsed=0
	local current=nil
	RunService.RenderStepped:Connect(function(dt)
		elapsed+=dt
		if elapsed<0.09 then return end
		elapsed=0
		local player=Players.LocalPlayer
		local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local focus=CastCamera.habitatFocus() or (root and root.Position)
		local biome=if focus and focus.Z>=Layout.dockEdge-1 and math.abs(focus.X)<=Layout.corridorHalf+20
			and focus.Z<=Layout.dockEdge+Biomes.laneLength then Biomes.biomeAtDistance(focus.Z-Layout.dockEdge) else nil
		local id=biome and biome.id
		if id==current then return end
		current=id
		band.Visible=biome~=nil
		if biome then
			text.Text=biome.name .. "   " .. GLYPHS[biome.order]
			text.TextColor3=biome.theme.water:Lerp(Color3.new(1,1,1),0.52)
			text.TextTransparency=0.36
			TweenService:Create(text,TweenInfo.new(0.20),{TextTransparency=0}):Play()
		end
	end)
end

return BiomeBanner
