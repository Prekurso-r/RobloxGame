--!strict
-- What the world does while a panel is open: the camera pushes in and the 3D view behind the UI
-- blurs; both ease back out when the last panel closes. Every window reports itself with
-- PanelFx.setOpen(id, true / false); the effect holds for as long as ANY panel is open, so moving
-- from one panel to another (one closes, the next opens in the same frame) does not flicker.
--
--   Blur    a BlurEffect named "PanelBlur" in Lighting (made on first use; client-side only).
--   Zoom    PanelFx.zoom() is 0 .. 1, eased. A game with its own camera reads it each frame and
--           moves in by whatever amount suits it (IsoCamera: distance * (1 - 0.2 * zoom)).
--           A game on Roblox's default camera can call PanelFx.bindFieldOfView(0.15) instead.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BLUR_SIZE = 20
local IN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local OUT = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

local PanelFx = {}

local open: { [string]: boolean } = {}
local zoomValue = Instance.new("NumberValue") -- never parented: just a number TweenService can ease
local goal = 0
local scheduled = false
local blur: BlurEffect? = nil

local function blurEffect(): BlurEffect
	if blur and blur.Parent then
		return blur
	end
	local found = Lighting:FindFirstChild("PanelBlur")
	if found and found:IsA("BlurEffect") then
		blur = found
		return found
	end
	local made = Instance.new("BlurEffect")
	made.Name = "PanelBlur"
	made.Size = 0
	made.Parent = Lighting
	blur = made
	return made
end

local function apply()
	scheduled = false
	local target = 0
	for _, isOpen in open do
		if isOpen then
			target = 1
			break
		end
	end
	if target == goal then
		return
	end
	goal = target
	local info = if target == 1 then IN else OUT
	TweenService:Create(zoomValue, info, { Value = target }):Play()
	TweenService:Create(blurEffect(), info, { Size = target * BLUR_SIZE }):Play()
end

-- Reports a panel opening or closing. `id` is any name unique to the panel.
function PanelFx.setOpen(id: string, isOpen: boolean)
	if isOpen then
		open[id] = true
	else
		open[id] = nil
	end
	if not scheduled then
		scheduled = true
		task.defer(apply) -- coalesces "A closes, B opens" in one frame into no change at all
	end
end

-- 0 (no panel) .. 1 (a panel is fully open), eased.
function PanelFx.zoom(): number
	return zoomValue.Value
end

-- For games on Roblox's default camera: narrows the field of view by up to `reduction` (0.15 = 15%)
-- while panels are open. Call once.
function PanelFx.bindFieldOfView(reduction: number)
	local base: number? = nil
	RunService:BindToRenderStep("PanelFxFieldOfView", Enum.RenderPriority.Camera.Value + 2, function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local z = zoomValue.Value
		if z <= 0.001 or base == nil then
			base = camera.FieldOfView
		end
		if z > 0.001 then
			camera.FieldOfView = (base :: number) * (1 - reduction * z)
		end
	end)
end

return PanelFx
