--[[
	The camera during a cast. While the player charges, it sits behind them looking down the lane
	(the player is turned to face the biomes). Once the hook leaves the rod the camera follows it,
	and it stays on the hook while the roulette plays there, zooming in until the reveal. When the
	catch is kept or sold, Roblox's own camera comes back.

		CastCamera.behind(root)     face the biomes, camera behind the player
		CastCamera.follow(part)     follow the hook
		CastCamera.show(point)      frame the roulette's critter standing at `point`, from low behind
		CastCamera.zoom(seconds)    narrow the view over the roulette
		CastCamera.release()        back to the normal camera
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CastCamera = {}

local BIND = "CastCamera"
local BASE_FOV = 70
local ZOOM_FOV = 46
local BEHIND = Vector3.new(0, 7, -15) -- behind and above the player (the lane runs toward +Z)
local HOOK_OFFSET = Vector3.new(0, 9, -20) -- behind and above the hook
local SHOW_OFFSET = Vector3.new(0, 0.4, -19) -- level with the roulette's fish, a little behind it
-- The camera looks straight at the fish (2026-12-02, the user: the zoom "is slightly offset downwards"):
-- the field of view narrows toward the middle of the screen, so the fish must be exactly there. The
-- text goes under it.

local mode: string? = nil
local target: BasePart? = nil
local point: Vector3? = nil
local bound = false
local zoomTween: Tween? = nil

local function bind()
	if bound then
		return
	end
	bound = true
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		-- Look the camera up every frame: Roblox can swap workspace.CurrentCamera for a new one (early
		-- in a session it does), and a cached one would leave the real view on the default camera.
		local camera = workspace.CurrentCamera
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		local desired: CFrame
		if mode == "show" and point then
			desired = CFrame.lookAt(point + SHOW_OFFSET, point)
		else
			local part = target
			if not part or not part.Parent then
				return
			end
			local p = part.Position
			desired = if mode == "player"
				then CFrame.lookAt(p + BEHIND, p + Vector3.new(0, 2, 60))
				else CFrame.lookAt(p + HOOK_OFFSET, p)
		end
		-- A long cast sends the hook a long way fast: follow it closely.
		local rate = if mode == "hook" then 14 else 7
		camera.CFrame = camera.CFrame:Lerp(desired, 1 - math.exp(-dt * rate))
	end)
end

function CastCamera.behind(root: BasePart)
	mode, target = "player", root -- DockService has already turned the player to face the biomes
	bind()
end

function CastCamera.follow(part: BasePart)
	mode, target = "hook", part
	bind()
end

function CastCamera.show(at: Vector3)
	mode, point = "show", at
	bind()
end

function CastCamera.zoom(seconds: number)
	if zoomTween then
		zoomTween:Cancel()
	end
	local tween = TweenService:Create(workspace.CurrentCamera, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FieldOfView = ZOOM_FOV })
	zoomTween = tween
	tween:Play()
end

function CastCamera.release()
	if zoomTween then
		zoomTween:Cancel()
		zoomTween = nil
	end
	mode, target, point = nil, nil, nil
	local camera = workspace.CurrentCamera
	camera.FieldOfView = BASE_FOV
	if bound then
		bound = false
		RunService:UnbindFromRenderStep(BIND)
		camera.CameraType = Enum.CameraType.Custom
	end
end

function CastCamera.active(): boolean
	return bound
end

return CastCamera
