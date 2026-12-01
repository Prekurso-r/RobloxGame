--[[
	Classic studded look for every part the game builds.

	Uses the built-in Studs/Inlet surface types on Plastic. If you want a stronger stud look
	(e.g. on SmoothPlastic or for consistent rendering on all quality levels), upload a stud
	texture and set TEXTURE_ID - it will be tiled onto the top face of every studded part.
]]

local StudStyle = {}

StudStyle.TEXTURE_ID = "" -- e.g. "rbxassetid://<your stud texture>"
StudStyle.TEXTURE_STUDS = 2 -- texture tile size in studs (one stud texture per 1x1 = use 1)

function StudStyle.apply(part: BasePart, options: { noTexture: boolean? }?)
	part.TopSurface = Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Inlet
	if part.Material == Enum.Material.SmoothPlastic then
		part.Material = Enum.Material.Plastic
	end

	if StudStyle.TEXTURE_ID ~= "" and not (options and options.noTexture) then
		local texture = Instance.new("Texture")
		texture.Name = "Studs"
		texture.Texture = StudStyle.TEXTURE_ID
		texture.Face = Enum.NormalId.Top
		texture.StudsPerTileU = StudStyle.TEXTURE_STUDS
		texture.StudsPerTileV = StudStyle.TEXTURE_STUDS
		texture.Transparency = 0.4
		texture.Parent = part
	end
end

-- Convenience: create an anchored studded block.
function StudStyle.block(props: {
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?,
	parent: Instance?,
	studs: boolean?, -- default true
}): Part
	local part = Instance.new("Part")
	part.Name = props.name or "Block"
	part.Anchored = true
	part.Size = props.size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material or Enum.Material.Plastic
	part.Transparency = props.transparency or 0
	part.CanCollide = if props.canCollide == nil then true else props.canCollide
	if props.studs ~= false then
		StudStyle.apply(part)
	else
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	part.Parent = props.parent
	return part
end

return StudStyle
