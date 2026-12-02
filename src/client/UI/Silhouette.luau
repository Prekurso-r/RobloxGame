--[[
	Flat 2D critter sprites for the silhouette roulette, the catch card and the Index.

	The picture is built from major pieces of the model projected as rectangles from the side
	(from above for rays, whose side view is a thin slab). The
	thick outline is made by drawing every rectangle once more underneath, grown by the outline
	width: the union of grown rectangles is exactly the shape widened by that much, with square
	corners, and it costs two frames per block.

	A sprite starts as a black silhouette inside a white outline. setColor(true) fades it to the
	critter's real colours (the reveal), setOutline recolours the outline (the rarity colour).
]]

local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local CritterModel = require(Shared.CritterModel)

local Silhouette = {}

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local TOP_VIEW: { [string]: boolean } = { ray = true } -- shapes drawn from above
local SEAL = 1 -- every fill grows this many pixels so neighbouring blocks never show a seam

export type Options = {
	pps: number?, -- pixels per stud (bigger critters are bigger sprites); default 26
	outline: number?, -- outline width in pixels; default 6
	flip: boolean?, -- face left instead of right
}

export type Sprite = {
	root: Frame, -- centred on its Position (AnchorPoint 0.5, 0.5); parent it and place it
	setColor: (on: boolean, duration: number?) -> (),
	setOutline: (color: Color3, duration: number?) -> (),
}

type Rect = { x: number, y: number, w: number, h: number, depth: number, color: Color3 }

-- The blocks of a critter as screen rectangles (y down), nearest last, plus their bounding box.
local function collect(critterId: string, mutationId: string?, flip: boolean): ({ Rect }, number, number, number, number)
	local critter = Critters.byId[critterId]
	local projection = CritterModel.projection(critter, mutationId)
	local top = TOP_VIEW[critter.shape] == true
	local sign = if flip then -1 else 1

	local rects: { Rect } = {}
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local function include(position: Vector3, size: Vector3, color: Color3)
		local x = position.X * sign
		local y = if top then -position.Z else -position.Y
		local h = if top then size.Z else size.Y
		local depth = if top then position.Y else position.Z * sign
		table.insert(rects, { x = x, y = y, w = size.X, h = h, depth = depth, color = color })
		minX = math.min(minX, x - size.X / 2)
		maxX = math.max(maxX, x + size.X / 2)
		minY = math.min(minY, y - h / 2)
		maxY = math.max(maxY, y + h / 2)
	end
	if projection then
		for _, piece in projection do
			include(piece[1], piece[2], piece[3])
		end
	else
		local model = CritterModel.build(critter, mutationId, 1)
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then include(part.Position, part.Size, part.Color) end
		end
		model:Destroy()
	end

	-- Painter's order: far blocks first, so eyes and claws sit on top of the body in colour.
	table.sort(rects, function(a: Rect, b: Rect)
		return a.depth < b.depth
	end)
	return rects, minX, minY, maxX, maxY
end

local function place(frame: Frame, rect: Rect, centerX: number, centerY: number, pps: number, grow: number)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, (rect.x - centerX) * pps, 0.5, (rect.y - centerY) * pps)
	frame.Size = UDim2.fromOffset(rect.w * pps + grow * 2, rect.h * pps + grow * 2)
	frame.BorderSizePixel = 0
end

function Silhouette.new(parent: Instance, critterId: string, mutationId: string?, options: Options?): Sprite
	local opts: Options = options or {}
	local pps = opts.pps or 26
	local outline = opts.outline or 6

	local rects, minX, minY, maxX, maxY = collect(critterId, mutationId, opts.flip == true)
	local centerX, centerY = (minX + maxX) / 2, (minY + maxY) / 2

	local root = Instance.new("Frame")
	root.Name = "Sprite"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Size = UDim2.fromOffset((maxX - minX) * pps + outline * 2, (maxY - minY) * pps + outline * 2)
	root.Parent = parent

	-- All outlines first so every fill is above every outline.
	local outlines: { Frame } = {}
	for _, rect in rects do
		local frame = Instance.new("Frame")
		frame.Name = "Outline"
		frame.BackgroundColor3 = WHITE
		place(frame, rect, centerX, centerY, pps, outline)
		frame.Parent = root
		table.insert(outlines, frame)
	end
	local fills: { { frame: Frame, color: Color3 } } = {}
	for _, rect in rects do
		local frame = Instance.new("Frame")
		frame.Name = "Fill"
		frame.BackgroundColor3 = BLACK
		place(frame, rect, centerX, centerY, pps, SEAL)
		frame.Parent = root
		table.insert(fills, { frame = frame, color = rect.color })
	end

	local function tweenTo(frame: Frame, color: Color3, duration: number?)
		if duration and duration > 0 then
			TweenService:Create(frame, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3 = color }):Play()
		else
			frame.BackgroundColor3 = color
		end
	end

	return {
		root = root,
		setColor = function(on: boolean, duration: number?)
			for _, fill in fills do
				tweenTo(fill.frame, if on then fill.color else BLACK, duration)
			end
		end,
		setOutline = function(color: Color3, duration: number?)
			for _, frame in outlines do
				tweenTo(frame, color, duration)
			end
		end,
	}
end

return Silhouette
