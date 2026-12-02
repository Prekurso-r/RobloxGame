-- Scriptable cast camera. On the reveal the rotated model's real bounds drive the framing.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Presentation = require(Shared.CritterPresentation)

local CastCamera = {}
local BIND = "CastCamera"
local BASE_FOV, ZOOM_FOV = 70, 53
local BEHIND = Vector3.new(0, 7, -15)
local HOOK_OFFSET = Vector3.new(0, 9, -20)
local SHOW_OFFSET = Vector3.new(0, 1.4, -19)
local mode: string? = nil
local target: BasePart? = nil
local point: Vector3? = nil
local framed: CFrame? = nil
local framedSize: Vector3? = nil
local bound = false
local zoomTween: Tween? = nil

local function solve(camera: Camera): (CFrame?, Vector3?)
	if mode == "show" and point then
		if framed and framedSize then
			local desired = Presentation.frameCamera(framed, framedSize, Presentation.revealDirection,
				camera.ViewportSize, camera.FieldOfView, 0.73, 0.66)
			return desired, framed.Position
		end
		return CFrame.lookAt(point + SHOW_OFFSET,point), point
	end
	local part=target
	if not part or not part.Parent then return nil,nil end
	local p=part.Position
	if mode=="player" then return CFrame.lookAt(p+BEHIND,p+Vector3.new(0,2,60)),p+Vector3.new(0,2,60) end
	return CFrame.lookAt(p+HOOK_OFFSET,p),p
end

local function bind()
	if bound then return end
	bound=true
	workspace.CurrentCamera.CameraType=Enum.CameraType.Scriptable
	RunService:BindToRenderStep(BIND,Enum.RenderPriority.Camera.Value+1,function(dt)
		local camera=workspace.CurrentCamera
		if not camera then return end
		camera.CameraType=Enum.CameraType.Scriptable
		local desired,focus=solve(camera)
		if not desired or not focus then return end
		local rate = if mode=="hook" then 14 elseif mode=="show" then 13 else 7
		camera.CFrame=camera.CFrame:Lerp(desired,1-math.exp(-dt*rate))
		camera.Focus=CFrame.new(focus)
	end)
end

function CastCamera.behind(root: BasePart)
	mode,target,point,framed,framedSize="player",root,nil,nil,nil
	bind()
end

function CastCamera.follow(part: BasePart)
	mode,target,point,framed,framedSize="hook",part,nil,nil,nil
	bind()
end

function CastCamera.show(at: Vector3)
	mode,point,framed,framedSize="show",at,nil,nil
	bind()
end

function CastCamera.frame(bounds: CFrame, size: Vector3, reveal: boolean?): number
	if mode~="show" then mode,point="show",bounds.Position; bind() end
	local prior=framedSize and framedSize.Magnitude or 0
	framed,framedSize=bounds,size
	local camera=workspace.CurrentCamera
	if not camera then return 19 end
	local desired,range=Presentation.frameCamera(bounds,size,Presentation.revealDirection,camera.ViewportSize,camera.FieldOfView,0.73,0.66)
	-- A big arrival is already completely in view on the very first frame. Across nearby sizes, lerp.
	if reveal or prior==0 or size.Magnitude>prior*1.24 then
		camera.CFrame=desired
		camera.Focus=CFrame.new(bounds.Position)
	end
	return range
end

function CastCamera.zoom(seconds: number)
	if zoomTween then zoomTween:Cancel() end
	zoomTween=TweenService:Create(workspace.CurrentCamera,TweenInfo.new(seconds,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{FieldOfView=ZOOM_FOV})
	zoomTween:Play()
end

function CastCamera.habitatFocus(): Vector3?
	if mode=="show" then return point end
	if mode=="hook" and target and target.Parent then return target.Position end
	return nil
end

function CastCamera.release()
	if zoomTween then zoomTween:Cancel(); zoomTween=nil end
	mode,target,point,framed,framedSize=nil,nil,nil,nil,nil
	local camera=workspace.CurrentCamera
	if camera then camera.FieldOfView=BASE_FOV end
	if bound then
		bound=false
		RunService:UnbindFromRenderStep(BIND)
		if camera then camera.CameraType=Enum.CameraType.Custom end
	end
end

function CastCamera.active(): boolean return bound end

return CastCamera
