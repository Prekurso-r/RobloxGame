--[[
	The Blender world kit in the game (tools/blender/kit.py, 2026-12-02). Every mesh listed in
	Config/ArtKit is loaded once at server start with InsertService:LoadAsset (the place's owner
	uploaded them, which is what lets the server load them), kept as a template in
	ServerStorage.ArtKit, and cloned for every prop placed.

		Art.start()                          begins loading in the background, returns at once
		Art.waitReady(timeout?) -> boolean   yields until every template loaded (or failed)
		Art.place(name, cframe, options?) -> Model?

	A placed prop is a Model of MeshParts, one per colour role. Each role's colour comes from
	options.colors, else the kit's default; it tints the part's studded SurfaceAppearance (its
	Color multiplies the white stud texture). Glow roles become plain Neon parts. Every kit part is
	anchored and walk-through (CollisionFidelity cannot be written from a running script), so
	callers add invisible Parts where something must be solid.
]]

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ArtKit = require(Shared.Config.ArtKit)

local Art = {}

export type Options = {
	scale: (number | Vector3)?, -- uniform, or per axis in the prop's own space
	colors: { [string]: Color3 }?,
	parent: Instance?,
	name: string?,
	castShadow: boolean?,
}

local templates: { [number]: MeshPart } = {}
local pending = 0
local started = false
local readyEvent = Instance.new("BindableEvent")
local isReady = false
local folder: Folder

local function finishOne()
	pending -= 1
	if pending <= 0 and not isReady then
		isReady = true
		readyEvent:Fire()
	end
end

local function load(asset: number)
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return InsertService:LoadAsset(asset)
		end)
		if ok and result then
			local mesh = result:FindFirstChildWhichIsA("MeshPart", true)
			if mesh then
				mesh.Parent = nil
				for _, child in mesh:GetChildren() do
					if not child:IsA("SurfaceAppearance") then
						child:Destroy()
					end
				end
				mesh.Name = tostring(asset)
				mesh.Anchored = true
				mesh.CanCollide = false
				mesh.CanQuery = false
				mesh.CanTouch = false
				mesh.Parent = folder
				templates[asset] = mesh
				result:Destroy()
				return
			end
			result:Destroy()
		end
		if attempt < 3 then
			task.wait(attempt)
		else
			warn(("[Art] could not load kit mesh %d: %s"):format(asset, tostring(result)))
		end
	end
end

function Art.start()
	if started then
		return
	end
	started = true
	folder = Instance.new("Folder")
	folder.Name = "ArtKit"
	folder.Parent = ServerStorage

	local assets: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, prop in ArtKit.props do
		for _, part in prop.parts do
			if not seen[part.asset] then
				seen[part.asset] = true
				table.insert(assets, part.asset)
			end
		end
	end
	pending = #assets
	if pending == 0 then
		isReady = true
		return
	end
	for _, asset in assets do
		task.spawn(function()
			load(asset)
			finishOne()
		end)
	end
end

function Art.waitReady(timeout: number?): boolean
	if isReady then
		return true
	end
	local limit = timeout or 30
	local began = os.clock()
	while not isReady and os.clock() - began < limit do
		task.wait(0.1)
	end
	return isReady
end

function Art.has(name: string): boolean
	return ArtKit.props[name] ~= nil
end

-- Places a kit prop. The prop's origin (on the ground, middle of its footprint) goes to `cframe`;
-- its front faces cframe.LookVector. Returns nil if the prop is unknown or none of its meshes loaded.
function Art.place(name: string, cframe: CFrame, options: Options?): Model?
	local prop = ArtKit.props[name]
	if not prop then
		warn("[Art] no kit prop called " .. name)
		return nil
	end
	Art.waitReady()
	local opts: Options = options or {}
	local scale: Vector3 = if typeof(opts.scale) == "Vector3"
		then opts.scale :: Vector3
		elseif typeof(opts.scale) == "number" then Vector3.one * (opts.scale :: number)
		else Vector3.one
	local colors = opts.colors or {}

	local model = Instance.new("Model")
	model.Name = opts.name or name
	local placed = 0
	for _, part in prop.parts do
		local template = templates[part.asset]
		if template then
			local mesh = template:Clone()
			mesh.Name = part.role
			mesh.Size = part.size * scale
			mesh.CFrame = cframe * CFrame.new(part.offset * scale)
			mesh.CastShadow = opts.castShadow ~= false
			local color = colors[part.role] or prop.defaults[part.role] or Color3.new(1, 1, 1)
			local skin = mesh:FindFirstChildOfClass("SurfaceAppearance")
			if prop.glow[part.role] then
				if skin then
					skin:Destroy()
				end
				mesh.Material = Enum.Material.Neon
				mesh.CastShadow = false
			elseif skin then
				skin.Color = color
			end
			mesh.Color = color
			mesh.Parent = model
			placed += 1
		end
	end
	if placed == 0 then
		model:Destroy()
		return nil
	end
	model.WorldPivot = cframe -- the pivot is the prop's origin (setting it moves nothing)
	model.Parent = opts.parent
	return model
end

return Art
