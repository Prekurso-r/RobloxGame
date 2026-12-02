--!strict
-- The chunky cartoon UI kit (the user's vault kit, Kid-Friendly UI/kit) behind the HUD and windows: glossy gradient plates with
-- thick black outlines, white FredokaOne text with heavy outlines, buttons that press down.
--
-- Everything is authored at 1080p in plain pixels. A UIScale on each screen cluster or window
-- (Chunk.fitCluster / Chunk.fitWindow) scales it to the real screen, so strokes, text and
-- icons all stay in proportion and nothing here needs to know the resolution.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Icons = require(ReplicatedStorage.Shared.Icons)
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Chunk = {}

-- Every piece of text is Montserrat Heavy (the user's standing font). GothamBlack has the same widths,
-- so it is what TextService measures with.
Chunk.FONT = Enum.Font.GothamBlack
Chunk.FONT_FACE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

export type Theme = { top: Color3, bottom: Color3 }

local function theme(top: Color3, bottom: Color3): Theme
	return { top = top, bottom = bottom }
end

Chunk.Themes = {
	green = theme(Color3.fromRGB(150, 247, 70), Color3.fromRGB(40, 190, 24)),
	cyan = theme(Color3.fromRGB(110, 226, 255), Color3.fromRGB(6, 150, 232)),
	blue = theme(Color3.fromRGB(78, 196, 255), Color3.fromRGB(24, 116, 240)),
	red = theme(Color3.fromRGB(255, 100, 86), Color3.fromRGB(204, 24, 30)),
	orange = theme(Color3.fromRGB(255, 196, 76), Color3.fromRGB(240, 112, 16)),
	yellow = theme(Color3.fromRGB(255, 242, 120), Color3.fromRGB(255, 192, 24)),
	purple = theme(Color3.fromRGB(218, 120, 255), Color3.fromRGB(130, 44, 222)),
	grey = theme(Color3.fromRGB(196, 204, 220), Color3.fromRGB(112, 122, 148)),
	white = theme(Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 214, 238)),
	dark = theme(Color3.fromRGB(62, 66, 86), Color3.fromRGB(38, 41, 55)),
	-- Measured from the reference screenshots:
	lime = theme(Color3.fromRGB(140, 255, 10), Color3.fromRGB(55, 222, 0)), -- price buttons
	gift = theme(Color3.fromRGB(254, 40, 237), Color3.fromRGB(150, 80, 236)), -- the magenta Gift square
	x = theme(Color3.fromRGB(255, 26, 26), Color3.fromRGB(210, 17, 17)), -- the close X
	-- Menu tiles and the wide menu button: `top` is the bright middle, `bottom` the darker edges
	-- (drawn with Chunk.bar).
	tileOrange = theme(Color3.fromRGB(255, 236, 0), Color3.fromRGB(255, 158, 0)),
	tileBlue = theme(Color3.fromRGB(0, 210, 255), Color3.fromRGB(0, 134, 255)),
	tilePurple = theme(Color3.fromRGB(238, 95, 255), Color3.fromRGB(168, 32, 255)),
	tileLavender = theme(Color3.fromRGB(202, 207, 255), Color3.fromRGB(128, 139, 234)),
	tileGreen = theme(Color3.fromRGB(150, 255, 60), Color3.fromRGB(30, 196, 30)),
	tileGrey = theme(Color3.fromRGB(226, 229, 238), Color3.fromRGB(132, 140, 160)),
	tileLime = theme(Color3.fromRGB(180, 255, 30), Color3.fromRGB(64, 212, 18)),
} :: { [string]: Theme }

Chunk.TEXT_GREEN = Color3.fromRGB(110, 255, 70)
Chunk.TEXT_GOLD = Color3.fromRGB(255, 214, 60)
Chunk.TEXT_YELLOW = Color3.fromRGB(255, 232, 64)
Chunk.TEXT_CYAN = Color3.fromRGB(70, 214, 255)

local HOVER = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PRESS = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

---------------------------------------------------------------------------------------------
-- Small pieces
---------------------------------------------------------------------------------------------

function Chunk.stroke(parent: Instance, thickness: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or BLACK
	stroke.Thickness = thickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = parent
	return stroke
end

-- How round the cartoon UI's corners are, as a share of the radius each call asks for:
-- 0 = square (the current look), 1 = as authored. Circles that must stay circles (the tutorial's
-- pin and pips) make their own UICorner.
Chunk.ROUNDNESS = 0

function Chunk.corner(parent: Instance, radius: number): UICorner?
	local scaled = radius * Chunk.ROUNDNESS
	if scaled <= 0 then
		return nil
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, scaled)
	corner.Parent = parent
	return corner
end

function Chunk.gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

-- A transparent frame, the starting point for anything laid out by hand.
function Chunk.frame(parent: Instance, name: string, size: UDim2, position: UDim2?, anchor: Vector2?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = size
	frame.Position = position or UDim2.new()
	frame.AnchorPoint = anchor or Vector2.zero
	frame.Parent = parent
	return frame
end

export type TextOptions = {
	size: number,
	color: Color3?,
	stroke: number?, -- outline thickness; defaults to a tenth of the text size
	align: Enum.TextXAlignment?,
	position: UDim2?,
	boxSize: UDim2?,
	anchor: Vector2?,
	name: string?,
	rich: boolean?,
	order: number?,
}

-- White outlined text. Fixed pixel size (the cluster's UIScale does the scaling).
function Chunk.label(parent: Instance, text: string, options: TextOptions): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = options.name or "Text"
	label.BackgroundTransparency = 1
	label.FontFace = Chunk.FONT_FACE
	label.Text = text
	label.RichText = options.rich == true
	label.TextSize = options.size
	label.TextColor3 = options.color or WHITE
	label.TextXAlignment = options.align or Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Size = options.boxSize or UDim2.fromScale(1, 1)
	label.Position = options.position or UDim2.new()
	label.AnchorPoint = options.anchor or Vector2.zero
	label.LayoutOrder = options.order or 0
	Chunk.stroke(label, options.stroke or math.max(2, math.floor(options.size * 0.1 + 0.5)))
	label.Parent = parent
	return label
end

-- A square image centred on `position` (default: the middle of the parent).
function Chunk.image(parent: Instance, image: string, size: number, position: UDim2?, rotation: number?): ImageLabel
	local icon = Instance.new("ImageLabel")
	icon.Name = "Image"
	icon.BackgroundTransparency = 1
	icon.Image = image
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = position or UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(size, size)
	icon.Rotation = rotation or 0
	icon.Parent = parent
	return icon
end

-- A silhouette icon with a black outline: eight black copies around the picture. For white
-- glyphs (cart, gift, house) that have no outline of their own.
function Chunk.outlined(parent: Instance, image: string, size: number, outline: number, position: UDim2?): Frame
	local holder = Chunk.frame(parent, "OutlinedIcon", UDim2.fromOffset(size, size), position or UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	for dx = -1, 1 do
		for dy = -1, 1 do
			if dx ~= 0 or dy ~= 0 then
				local shadow = Chunk.image(holder, image, size, UDim2.new(0.5, dx * outline, 0.5, dy * outline))
				shadow.ImageColor3 = BLACK
			end
		end
	end
	Chunk.image(holder, image, size)
	return holder
end

-- Faint stud tiles over a surface (the baseplate look).
function Chunk.studs(parent: Instance, transparency: number, tile: number): ImageLabel
	local studs = Instance.new("ImageLabel")
	studs.Name = "Studs"
	studs.BackgroundTransparency = 1
	studs.Size = UDim2.fromScale(1, 1)
	studs.Image = Icons.STUDS
	studs.ImageTransparency = transparency
	studs.ScaleType = Enum.ScaleType.Tile
	studs.TileSize = UDim2.fromOffset(tile, tile)
	studs.Parent = parent
	return studs
end

---------------------------------------------------------------------------------------------
-- Plates and buttons
---------------------------------------------------------------------------------------------

-- The outline a coloured plate gets: its own colour, very dark (the references never use flat black
-- on a button, it is always a deep shade of the fill).
function Chunk.edge(colors: Theme): Color3
	return colors.bottom:Lerp(BLACK, 0.72)
end

-- The pale line just inside a button's outline.
function Chunk.innerLine(colors: Theme): Color3
	return colors.top:Lerp(WHITE, 0.6)
end

-- Gradient shapes measured from the reference screenshots:
--   bar    dark at the top and the bottom, brightest across the middle (menu tiles, pass cards)
--   card   dark at the top, brightest three quarters down, a little darker at the very bottom
--   gloss  the upper half brightening downwards, then a flat darker lower half (window headers)
function Chunk.bar(edge: Color3, middle: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, edge),
		ColorSequenceKeypoint.new(0.5, middle),
		ColorSequenceKeypoint.new(1, edge),
	})
end

function Chunk.card(top: Color3, bright: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(0.75, bright),
		ColorSequenceKeypoint.new(1, bottom),
	})
end

function Chunk.gloss(colors: Theme): ColorSequence
	local flat = colors.bottom:Lerp(colors.top, 0.1)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors.bottom:Lerp(colors.top, 0.3)),
		ColorSequenceKeypoint.new(0.49, colors.top:Lerp(colors.bottom, 0.25)),
		ColorSequenceKeypoint.new(0.5, flat),
		ColorSequenceKeypoint.new(1, flat),
	})
end

export type PlateOptions = {
	gradient: ColorSequence?, -- replaces the plain top -> bottom fill (Chunk.bar / card / gloss)
	rotation: number?, -- of the gradient, default 90 (top to bottom)
	outlineColor: Color3?, -- default black
	inner: Color3?, -- a pale line just inside the outline (buttons)
	studs: number?, -- stud tiles at this ImageTransparency
	studTile: number?, -- one tile of the texture holds 4 x 4 studs; default 88 (22 px studs, as in the references)
	rays: number?, -- sunburst rays at this ImageTransparency
	lip: number?, -- a darker band this many pixels tall along the bottom, with a light line over it
	shine: boolean?, -- the old pale band across the top third (off unless asked for)
}

-- A plate: gradient fill and an outline, plus whatever the options add (inner line, studs, rays,
-- bottom lip). Content goes on top of all of it.
function Chunk.plate(parent: Instance, colors: Theme, radius: number, outline: number, options: PlateOptions?): Frame
	local opts: PlateOptions = options or {}
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BackgroundColor3 = WHITE
	plate.BorderSizePixel = 0
	plate.Size = UDim2.fromScale(1, 1)
	plate.Parent = parent
	Chunk.corner(plate, radius)
	if outline > 0 then
		local stroke = Chunk.stroke(plate, outline, opts.outlineColor)
		stroke.Name = "Outline"
	end
	local gradient = Chunk.gradient(plate, colors.top, colors.bottom, opts.rotation)
	if opts.gradient then
		gradient.Color = opts.gradient
	end

	if opts.rays then
		local rays = Instance.new("ImageLabel")
		rays.Name = "Rays"
		rays.BackgroundTransparency = 1
		rays.Size = UDim2.fromScale(1, 1)
		rays.Image = Icons.SUNBURST
		rays.ImageTransparency = opts.rays
		rays.ScaleType = Enum.ScaleType.Crop
		rays.Parent = plate
	end
	if opts.studs then
		Chunk.studs(plate, opts.studs, opts.studTile or 88)
	end
	if opts.lip then
		local lip = Instance.new("Frame")
		lip.Name = "Lip"
		lip.BackgroundColor3 = colors.bottom:Lerp(BLACK, 0.45)
		lip.BorderSizePixel = 0
		lip.AnchorPoint = Vector2.new(0, 1)
		lip.Position = UDim2.fromScale(0, 1)
		lip.Size = UDim2.new(1, 0, 0, opts.lip)
		lip.Parent = plate
		local light = Instance.new("Frame")
		light.Name = "LipLight"
		light.BackgroundColor3 = colors.top:Lerp(WHITE, 0.35)
		light.BorderSizePixel = 0
		light.AnchorPoint = Vector2.new(0, 1)
		light.Position = UDim2.new(0, 0, 1, -opts.lip)
		light.Size = UDim2.new(1, 0, 0, 2)
		light.Parent = plate
	end
	if opts.inner then
		local inner = Instance.new("Frame")
		inner.Name = "Inner"
		inner.BackgroundTransparency = 1
		inner.BorderSizePixel = 0
		inner.Position = UDim2.fromOffset(2, 2)
		inner.Size = UDim2.new(1, -4, 1, -4)
		inner.Parent = plate
		local line = Chunk.stroke(inner, 2, opts.inner)
		line.Name = "InnerLine"
	end
	if opts.shine then
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.BackgroundColor3 = WHITE
		shine.BackgroundTransparency = 0.82
		shine.BorderSizePixel = 0
		shine.AnchorPoint = Vector2.new(0.5, 0)
		shine.Position = UDim2.fromScale(0.5, 0.05)
		shine.Size = UDim2.fromScale(0.92, 0.36)
		shine.Parent = plate
		Chunk.corner(shine, math.max(2, radius - 2))
	end
	return plate
end

export type ButtonOptions = {
	name: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	theme: string?,
	radius: number?,
	outline: number?,
	order: number?,
	onClick: (() -> ())?,
	silent: boolean?, -- no click sound (the action makes its own)
	hoverSound: boolean?, -- a soft tick on hover (menu icons only; cards would chatter)
	plate: PlateOptions?, -- extra plate options (a tile's gradient, rays, lip ...)
	plain: boolean?, -- no inner line or tinted outline: black outline only (the red X)
}

export type Button = {
	root: TextButton,
	plate: Frame,
	scale: UIScale,
	setTheme: (name: string) -> (),
	setEnabled: (on: boolean) -> (),
}

-- A pressable plate. `root` is the invisible TextButton that takes input; put content in
-- `plate`. Hover grows it a little, a press shrinks it.
function Chunk.button(parent: Instance, options: ButtonOptions): Button
	local root = Instance.new("TextButton")
	root.Name = options.name
	root.BackgroundTransparency = 1
	root.AutoButtonColor = false
	root.Text = ""
	root.Size = options.size
	root.Position = options.position or UDim2.new()
	root.AnchorPoint = options.anchor or Vector2.zero
	root.LayoutOrder = options.order or 0
	root.Parent = parent

	local scale = Instance.new("UIScale")
	scale.Parent = root

	-- The reference button: top-lit gradient, a pale line inside a thin outline in a deep shade of
	-- the fill, faint studs. A caller's own plate options are layered over these.
	local colors = Chunk.Themes[options.theme or "green"] or Chunk.Themes.green
	local plain = options.plain == true
	local plateOptions: PlateOptions = {
		outlineColor = if plain then nil else Chunk.edge(colors),
		inner = if plain then nil else Chunk.innerLine(colors),
		studs = 0.8,
	}
	for key, value in (options.plate or {}) :: any do
		(plateOptions :: any)[key] = value
	end
	local plate = Chunk.plate(root, colors, options.radius or 0, options.outline or 3, plateOptions)
	local gradient = plate:FindFirstChildOfClass("UIGradient") :: UIGradient
	local outlineStroke = plate:FindFirstChild("Outline") :: UIStroke?
	local innerFrame = plate:FindFirstChild("Inner")
	local innerStroke = if innerFrame then innerFrame:FindFirstChild("InnerLine") :: UIStroke? else nil
	local customGradient = options.plate ~= nil and options.plate.gradient ~= nil

	local enabled = true
	local hovering = false

	local function rest(): number
		return if hovering and enabled then 1.05 else 1
	end

	root.MouseEnter:Connect(function()
		hovering = true
		TweenService:Create(scale, HOVER, { Scale = rest() }):Play()
		if options.hoverSound and enabled then
			Sfx.play("hover")
		end
	end)
	root.MouseLeave:Connect(function()
		hovering = false
		TweenService:Create(scale, HOVER, { Scale = rest() }):Play()
	end)
	root.MouseButton1Down:Connect(function()
		if enabled then
			TweenService:Create(scale, PRESS, { Scale = 0.94 }):Play()
		end
	end)
	root.MouseButton1Up:Connect(function()
		TweenService:Create(scale, HOVER, { Scale = rest() }):Play()
	end)
	root.Activated:Connect(function()
		if not enabled then
			return
		end
		if not options.silent then
			Sfx.play("click")
		end
		if options.onClick then
			options.onClick()
		end
	end)

	local function setTheme(name: string)
		local picked = Chunk.Themes[name]
		if not picked then
			return
		end
		gradient.Color = if customGradient then Chunk.bar(picked.bottom, picked.top) else ColorSequence.new(picked.top, picked.bottom)
		if outlineStroke and not plain then
			outlineStroke.Color = Chunk.edge(picked)
		end
		if innerStroke then
			innerStroke.Color = Chunk.innerLine(picked)
		end
	end

	local function setEnabled(on: boolean)
		enabled = on
		root.Active = on
		if not on then
			TweenService:Create(scale, HOVER, { Scale = 1 }):Play()
		end
	end

	return { root = root, plate = plate, scale = scale, setTheme = setTheme, setEnabled = setEnabled }
end

-- The X in a window's corner, measured from the reference header: magenta at the top running to red,
-- faint studs, a dark red lip along the bottom, a thick black outline and a white X outlined in black.
local CLOSE_GRADIENT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 209)),
	ColorSequenceKeypoint.new(0.38, Color3.fromRGB(250, 6, 107)),
	ColorSequenceKeypoint.new(0.72, Color3.fromRGB(255, 9, 17)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(234, 1, 1)),
})
local CLOSE_LIP = Color3.fromRGB(129, 6, 0)

function Chunk.closeButton(parent: Instance, size: number, position: UDim2, onClick: () -> ()): Button
	local button = Chunk.button(parent, {
		name = "Close",
		size = UDim2.fromOffset(size, size),
		position = position,
		anchor = Vector2.new(1, 0.5),
		theme = "x",
		radius = 0,
		outline = 4,
		plain = true,
		onClick = onClick,
		plate = { gradient = CLOSE_GRADIENT, studs = 0.78, studTile = math.floor(size * 1.1) },
	})
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BackgroundColor3 = CLOSE_LIP
	lip.BorderSizePixel = 0
	lip.AnchorPoint = Vector2.new(0, 1)
	lip.Position = UDim2.fromScale(0, 1)
	lip.Size = UDim2.new(1, 0, 0, math.max(4, math.floor(size * 0.13)))
	lip.Parent = button.plate
	-- The reference X is small and heavy: about half the button, with a thick outline.
	local x = Chunk.label(button.plate, "X", { size = math.floor(size * 0.5), stroke = math.max(4, math.floor(size * 0.1)), name = "X" })
	x.Position = UDim2.fromOffset(0, -math.floor(size * 0.05))
	x.ZIndex = 3
	return button
end

export type TileOptions = {
	name: string,
	label: string,
	theme: string, -- one of the tile palettes (tileOrange, tileBlue ...)
	size: number, -- the square tile, in pixels
	position: UDim2,
	anchor: Vector2?,
	layer: number?, -- ZIndex among the other tiles: a tile whose badge pokes over a neighbour goes higher
	onClick: () -> (),
}

export type Tile = Button & {
	art: Frame, -- the middle of the tile: parent the picture here, centred
	setLabel: (text: string) -> (),
	setBadge: (text: string, color: Color3?, big: boolean?) -> (), -- "" hides it
	setAlert: (on: boolean) -> (), -- the red "!" standing on the top-right corner
}

-- A big square main-menu button, drawn to the reference: a thin black outline, a gradient that is
-- darker at the top and bottom and brightest across the middle, faint studs, a darker lip along the
-- bottom with a light line over it, a large picture filling most of the tile, and the name in big
-- outlined white text sitting ACROSS the bottom edge (half on the tile, half below it). An optional
-- badge sits on the top-right corner, poking out over the edge: a big red "!" for something new,
-- or a small number ("5/8"). Hover grows it, a press shrinks it.
function Chunk.tile(parent: Instance, options: TileOptions): Tile
	local size = options.size
	local colors = Chunk.Themes[options.theme] or Chunk.Themes.tileOrange
	local button = Chunk.button(parent, {
		name = options.name,
		size = UDim2.fromOffset(size, size),
		position = options.position,
		anchor = options.anchor,
		theme = options.theme,
		radius = 0,
		outline = 3,
		plain = true,
		hoverSound = true,
		onClick = options.onClick,
		plate = {
			gradient = Chunk.bar(colors.bottom, colors.top),
			studs = 0.72,
			studTile = math.floor(size * 0.8),
			lip = math.floor(size * 0.045),
		},
	})
	button.root.ZIndex = options.layer or 1
	local plate = button.plate

	local art = Chunk.frame(plate, "Art", UDim2.fromScale(0.82, 0.74), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5))

	-- The name straddles the bottom edge, as wide as the tile (a long one shrinks to fit).
	local textSize = math.floor(size * 0.27)
	local label = Chunk.label(plate, options.label, {
		name = "Label",
		size = textSize,
		stroke = math.max(3, math.floor(textSize * 0.09 + 0.5)),
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.05)),
		boxSize = UDim2.new(1, 8, 0, math.floor(textSize * 1.25)),
	})
	label.TextScaled = true
	label.ZIndex = 10
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = textSize
	cap.MinTextSize = 14
	cap.Parent = label

	local badge = Chunk.label(plate, "", {
		name = "Badge",
		size = math.floor(size * 0.24),
		stroke = 4,
		color = Color3.fromRGB(255, 40, 60),
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.new(1, -math.floor(size * 0.1), 0, math.floor(size * 0.04)),
		boxSize = UDim2.fromOffset(size, math.floor(size * 0.5)),
	})
	badge.Visible = false
	badge.ZIndex = 20

	-- The reference's "!": the icon pack's own red exclamation mark, standing on the corner.
	local alert = Chunk.image(plate, Icons.ALERT, math.floor(size * 0.42), UDim2.new(1, -math.floor(size * 0.02), 0, math.floor(size * 0.08)))
	alert.Name = "Alert"
	alert.Visible = false
	alert.ZIndex = 21

	local result = button :: any
	result.art = art
	result.setLabel = function(text: string)
		label.Text = text
	end
	result.setAlert = function(on: boolean)
		alert.Visible = on
	end
	result.setBadge = function(text: string, color: Color3?, big: boolean?)
		badge.Text = text
		badge.Visible = text ~= ""
		badge.TextColor3 = color or Color3.fromRGB(255, 40, 60)
		badge.TextSize = if big then math.floor(size * 0.5) else math.floor(size * 0.23)
		local outline = badge:FindFirstChildOfClass("UIStroke")
		if outline then
			outline.Thickness = if big then 5 else 4
		end
		-- The "!" stands on the corner; a number sits just inside it, over the top edge.
		badge.Position = if big
			then UDim2.new(1, -math.floor(size * 0.02), 0, math.floor(size * 0.1))
			else UDim2.new(1, -math.floor(size * 0.12), 0, math.floor(size * 0.02))
	end
	return result :: Tile
end

-- A soft dark gradient to stand a counter or a number on without a plate behind it: opaque-ish at
-- the left (the screen's edge), fading to nothing to the right and above and below. `size` and
-- `position` are the box it fills; make it wider than the thing it sits under.
function Chunk.shadow(parent: Instance, size: UDim2, position: UDim2): CanvasGroup
	local group = Instance.new("CanvasGroup")
	group.Name = "Shadow"
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.Size = size
	group.Position = position
	group.Parent = parent

	-- The group is masked top and bottom by this gradient...
	local mask = Instance.new("UIGradient")
	mask.Rotation = 90
	mask.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(0.7, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	mask.Parent = group

	-- ...and the black inside it fades out along its length.
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = BLACK
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = group
	local along = Instance.new("UIGradient")
	along.Rotation = 0
	along.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.55, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	along.Parent = fill
	return group
end

---------------------------------------------------------------------------------------------
-- Scaling and windows
---------------------------------------------------------------------------------------------

-- Keeps a cluster of HUD pieces in proportion: 1.0 at 1080p, smaller on smaller screens but
-- never below `minScale` (so touch targets stay usable).
function Chunk.fitCluster(gui: ScreenGui, scale: UIScale, minScale: number?, maxScale: number?)
	local function update()
		local size = gui.AbsoluteSize
		local base = math.min(size.X / 1920, size.Y / 1080)
		scale.Scale = math.clamp(base, minScale or 0.62, maxScale or 1.4)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
end

-- Keeps a window of `width` x `height` design pixels inside the screen: 1.0 at 1080p, never
-- bigger than the screen allows, never smaller than 0.62 of design unless the screen forces it.
function Chunk.fitWindow(gui: ScreenGui, scale: UIScale, width: number, height: number)
	local function update()
		local size = gui.AbsoluteSize
		local base = math.min(size.X / 1920, size.Y / 1080)
		local fits = math.min(size.X * 0.96 / width, size.Y * 0.92 / height)
		scale.Scale = math.max(0.3, math.min(fits, math.max(base, 0.62), 1.5))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
end

export type WindowOptions = {
	name: string,
	title: string,
	width: number,
	height: number,
	headerTheme: string?,
	headerHeight: number?,
	titleColor: Color3?,
	icon: string?, -- a picture before the title (the reference header has one)
}

export type Window = {
	holder: Frame, -- scaled to the screen, centred; hidden while closed
	body: Frame, -- the area under the header
	header: Frame,
	open: () -> (),
	close: () -> (),
	toggle: () -> (),
	isOpen: () -> boolean,
	onClosed: BindableEvent,
}

local POP_IN = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local POP_OUT = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

-- A centred window: dark studded body, glossy coloured header with a title and a red X.
-- Starts closed. Only one window should be open at a time: callers close the others.
function Chunk.window(gui: ScreenGui, options: WindowOptions): Window
	local holder = Chunk.frame(gui, options.name, UDim2.fromOffset(options.width, options.height), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	holder.Visible = false
	local fit = Instance.new("UIScale")
	fit.Parent = holder
	Chunk.fitWindow(gui, fit, options.width, options.height)

	local pop = Chunk.frame(holder, "Pop", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	local popScale = Instance.new("UIScale")
	popScale.Scale = 0.85
	popScale.Parent = pop

	-- Body: dark charcoal with faint stud tiles.
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
	panel.BorderSizePixel = 0
	panel.Size = UDim2.fromScale(1, 1)
	panel.ClipsDescendants = true
	panel.Parent = pop
	Chunk.corner(panel, 14)
	Chunk.stroke(panel, 3)
	Chunk.studs(panel, 0.9, 112)
	local headerHeight = options.headerHeight or 96

	-- The reference frame: a thin black outline with a slate-grey band just inside it, round the body
	-- only (over the header it would hide the header's own light band).
	local frameLine = Chunk.frame(panel, "FrameLine", UDim2.new(1, -6, 1, -headerHeight - 3), UDim2.fromOffset(3, headerHeight))
	frameLine.ZIndex = 50
	Chunk.stroke(frameLine, 3, Color3.fromRGB(82, 82, 107))
	local headerTheme = Chunk.Themes[options.headerTheme or "green"] or Chunk.Themes.green

	-- The header, measured from the reference window (a 1032 px wide window, header 91 px): a black
	-- outline; a light band about 4 px wide just inside it on every side; a straight gradient from the
	-- theme's light top to its darker bottom with big faint studs (about 31 px each); and along the
	-- bottom, under the light band, a darker lip about 6 px tall. The icon and the title sit on the left.
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = WHITE
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, headerHeight)
	header.ClipsDescendants = true
	header.Parent = panel
	Chunk.stroke(header, 4)

	local LIP = math.max(5, math.floor(headerHeight * 0.066))
	local BAND = math.max(3, math.floor(headerHeight * 0.05))
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BackgroundColor3 = headerTheme.bottom:Lerp(Color3.fromRGB(26, 52, 64), 0.5)
	lip.BorderSizePixel = 0
	lip.AnchorPoint = Vector2.new(0, 1)
	lip.Position = UDim2.fromScale(0, 1)
	lip.Size = UDim2.new(1, 0, 0, LIP)
	lip.Parent = header

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundColor3 = WHITE
	face.BorderSizePixel = 0
	face.Size = UDim2.new(1, 0, 1, -LIP)
	face.Parent = header
	Chunk.gradient(face, headerTheme.top, headerTheme.bottom)
	Chunk.studs(face, 0.8, 124)
	-- The light band, inside the outline all round the face.
	local band = Chunk.frame(face, "Band", UDim2.new(1, -BAND * 2, 1, -BAND * 2), UDim2.fromOffset(BAND, BAND))
	Chunk.stroke(band, BAND, headerTheme.top:Lerp(WHITE, 0.5)).LineJoinMode = Enum.LineJoinMode.Miter

	local faceHeight = headerHeight - LIP
	local titleLeft = 26
	if options.icon then
		local iconSize = math.floor(faceHeight * 0.74)
		local icon = Chunk.image(face, options.icon, iconSize, UDim2.fromOffset(20 + iconSize / 2, faceHeight / 2))
		icon.Name = "Icon"
		icon.ZIndex = 2
		titleLeft = 20 + iconSize + 10
	end
	local title = Chunk.label(face, options.title, {
		name = "Title",
		size = math.floor(faceHeight * 0.6),
		stroke = math.max(4, math.floor(faceHeight * 0.075)),
		color = options.titleColor,
		align = Enum.TextXAlignment.Left,
		position = UDim2.new(0, titleLeft, 0, 0),
		boxSize = UDim2.new(0.7, 0, 1, 0),
	})
	title.FontFace = Chunk.FONT_FACE
	title.ZIndex = 2

	local body = Chunk.frame(panel, "Body", UDim2.new(1, 0, 1, -headerHeight), UDim2.fromOffset(0, headerHeight))

	local closed = Instance.new("BindableEvent")
	local isOpen = false
	local token = 0

	local function close()
		if not isOpen then
			return
		end
		isOpen = false
		token += 1
		local mine = token
		Sfx.play("close")
		local tween = TweenService:Create(popScale, POP_OUT, { Scale = 0.85 })
		tween.Completed:Once(function()
			if token == mine then
				holder.Visible = false
			end
		end)
		tween:Play()
		closed:Fire()
	end

	local function open()
		if isOpen then
			return
		end
		isOpen = true
		token += 1
		Sfx.play("open")
		holder.Visible = true
		popScale.Scale = 0.85
		TweenService:Create(popScale, POP_IN, { Scale = 1 }):Play()
	end

	-- The X sits on the face, clear of the lip, with the same margin above and to its right.
	local closeSize = math.floor((headerHeight - LIP) * 0.74)
	Chunk.closeButton(header, closeSize, UDim2.new(1, -16, 0, (headerHeight - LIP) / 2), close).root.ZIndex = 3

	return {
		holder = holder,
		body = body,
		header = header,
		open = open,
		close = close,
		toggle = function()
			if isOpen then
				close()
			else
				open()
			end
		end,
		isOpen = function()
			return isOpen
		end,
		onClosed = closed,
	}
end

return Chunk
