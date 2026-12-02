-- Same native studded hardware in the player's hand, the hotbar and the cast.
local StudStyle = require(script.Parent.StudStyle)

local TackleArt = {}
local NAVY = Color3.fromRGB(26, 42, 55)
local TEAL = Color3.fromRGB(39, 181, 177)
local RUBBER = Color3.fromRGB(32, 39, 41)
local BRASS = Color3.fromRGB(242, 179, 70)
local STEEL = Color3.fromRGB(168, 207, 216)
local ENAMEL = Color3.fromRGB(244, 238, 202)

local function piece(root: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, studs: boolean?, shape: Enum.PartType?): Part
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.CFrame = root.CFrame * offset
	item.Color = color
	item.Material = Enum.Material.Plastic
	item.Massless = true
	item.CanCollide = false
	item.CanTouch = false
	item.CanQuery = false
	item.CastShadow = false
	if shape then item.Shape = shape end
	if studs then
		StudStyle.apply(item, { noTexture = true })
	else
		item.TopSurface = Enum.SurfaceType.Smooth
		item.BottomSurface = Enum.SurfaceType.Smooth
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, item
	weld.Parent = item
	item.Parent = root.Parent
	return item
end

function TackleArt.rod(parent: Instance): BasePart
	local root = Instance.new("Part")
	root.Name = "Handle"
	root.Size = Vector3.new(0.44, 6, 0.44)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Massless = true
	root.Parent = parent
	local function rod(name, size, x, y, z, color, studs)
		return piece(root, name, size, CFrame.new(x, y, z), color, studs)
	end
	rod("Grip Core", Vector3.new(0.56, 1.76, 0.50), 0, -2.05, 0, NAVY, true)
	for i = 0, 6 do
		local pad = rod("Grip Band", Vector3.new(0.64, 0.12, 0.58), 0, -2.74 + 0.21 * i, 0,
			if i == 0 or i == 6 then BRASS else RUBBER, i % 2 == 0)
		pad.FrontSurface = Enum.SurfaceType.Studs
	end
	rod("Grip Butt Plate", Vector3.new(0.75, 0.15, 0.70), 0, -2.91, 0, STEEL, true)
	rod("Reel Seat", Vector3.new(0.46, 0.7, 0.48), 0, -1.24, 0, BRASS, true)
	rod("Lower Blank", Vector3.new(0.34, 1.72, 0.36), 0, -0.37, 0, TEAL, true)
	rod("Rod Spine", Vector3.new(0.10, 1.43, 0.12), 0.11, -0.32, -0.13, ENAMEL, false)
	rod("Ferrule", Vector3.new(0.40, 0.17, 0.41), 0, 0.42, 0, BRASS, true)
	rod("Upper Blank", Vector3.new(0.23, 1.48, 0.24), 0, 1.18, 0, TEAL, true)
	rod("Upper Ferrule", Vector3.new(0.29, 0.15, 0.29), 0, 1.87, 0, BRASS, false)
	rod("Tip Blank", Vector3.new(0.14, 1.13, 0.15), 0, 2.42, 0, ENAMEL, true)
	for _, y in { -0.12, 0.88, 1.64, 2.32, 2.87 } do
		local radius = 0.14 - math.max(y, 0) * 0.020
		rod("Guide Foot", Vector3.new(0.21, 0.12, 0.16), 0, y, -0.19, BRASS, false)
		rod("Guide Rail", Vector3.new(0.047, 0.13, 0.16), radius, y, -0.26, STEEL, false)
		rod("Guide Rail", Vector3.new(0.047, 0.13, 0.16), -radius, y, -0.26, STEEL, false)
		rod("Guide Bridge", Vector3.new(radius * 2, 0.045, 0.047), 0, y, -0.33, STEEL, false)
	end
	rod("Reel Foot", Vector3.new(0.38, 0.43, 0.63), 0, -1.22, -0.45, NAVY, true)
	rod("Reel Gearbox", Vector3.new(0.67, 0.72, 0.76), 0, -1.31, -0.75, NAVY, true)
	for _, side in { -1, 1 } do
		rod("Gearbox Cover", Vector3.new(0.11, 0.64, 0.62), side * 0.37, -1.30, -0.75, TEAL, true)
		rod("Gearbox Plate", Vector3.new(0.08, 0.43, 0.42), side * 0.45, -1.30, -0.75, STEEL, false)
	end
	for j, d in { 0.47, 0.36, 0.47 } do
		local spool = piece(root, "Spool " .. j, Vector3.new(0.15, d, d), CFrame.new(0, -1.25, -1.05 - j * 0.13)
			* CFrame.Angles(0, math.pi / 2, 0), if j == 2 then ENAMEL else BRASS, false, Enum.PartType.Cylinder)
		spool.Material = Enum.Material.SmoothPlastic
	end
	rod("Crank Axle", Vector3.new(0.41, 0.14, 0.14), 0.56, -1.30, -0.74, BRASS, false)
	rod("Crank Arm", Vector3.new(0.11, 0.47, 0.15), 0.72, -1.48, -0.74, STEEL, false)
	rod("Crank Grip", Vector3.new(0.43, 0.23, 0.26), 0.88, -1.66, -0.74, RUBBER, true)
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Position = Vector3.new(0, 3, 0)
	tip.Parent = root
	return root
end

function TackleArt.float(root: BasePart, color: Color3)
	local body = piece(root, "Float Shell", Vector3.new(0.56, 0.95, 0.56), CFrame.new(), color, true)
	body.FrontSurface = Enum.SurfaceType.Studs
	piece(root, "Float Stripe", Vector3.new(0.61,0.12,0.61), CFrame.new(0,0.12,0), ENAMEL, false)
	piece(root, "Float Shoulder", Vector3.new(0.43,0.18,0.43), CFrame.new(0,0.49,0), BRASS, true)
	piece(root, "Float Collar", Vector3.new(0.36,0.15,0.36), CFrame.new(0,-0.47,0), NAVY, true)
	piece(root, "Line Eye", Vector3.new(0.14,0.24,0.14), CFrame.new(0,0.67,0), STEEL, false)
end

return TackleArt
