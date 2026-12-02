-- Rarity changes the physical showpiece and aquarium sizes. Pond fish use their own small range.
local Rarities = require(script.Parent.Config.Rarities)

local Presentation = {}

local LENGTH = {
	Aquarium = { 4.3, 5.6, 7.1, 9.3, 12.0, 15.2, 19.0, 23.4, 28.5, 34.5, 43.5 },
	Reveal = { 6.0, 7.5, 9.5, 13.0, 18.0, 25.0, 33.0, 43.0, 55.0, 69.0, 86.0 },
	Silhouette = { 5.5, 6.0, 6.5, 7.0, 7.6, 8.2, 8.8, 9.4, 10.0, 10.8, 12.0 },
}

Presentation.revealDirection = Vector3.new(0, 0.16, -1).Unit

function Presentation.scale(critter, natural: Vector3, context: string, catchSize: number?, water: Vector3?): number
	local tier = (Rarities.byId[critter.rarity] or Rarities.list[1]).order
	local longest = math.max(natural.X, natural.Y, natural.Z, 0.01)
	local target = if context == "Pond" then 1.9 + (tier - 1) * 0.16 else LENGTH[context][tier]
	local sizeAccent = if catchSize and context ~= "Pond" then math.clamp(catchSize ^ 0.11, 0.92, 1.12) else 1
	local scale = target * sizeAccent / longest
	if water then
		local horizontal = math.sqrt(natural.X ^ 2 + natural.Z ^ 2)
		scale = math.min(scale, (math.min(water.X, water.Z) - 1.2) / math.max(horizontal, 0.01),
			(water.Y - 1.5) / math.max(natural.Y, 0.01))
	end
	return scale
end

-- The art faces +X at rest. Rotate that axis exactly 45 degrees off the horizontal line to the viewer.
function Presentation.facing(center: Vector3, viewer: Vector3, bank: number?): CFrame
	local toViewer = viewer - center
	local yaw = if math.abs(toViewer.X) + math.abs(toViewer.Z) > 0.025
		then math.atan2(-toViewer.Z, toViewer.X) - math.pi / 4 else -math.pi / 4
	return CFrame.new(center) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(bank or 0, 0, 0)
end

function Presentation.centerModel(model: Model, center: Vector3, viewer: Vector3, bank: number?): (CFrame, Vector3)
	local pivot = Presentation.facing(center, viewer, bank)
	model:PivotTo(pivot)
	local bounds, size = model:GetBoundingBox()
	local offset = center - bounds.Position
	model:PivotTo(pivot + offset)
	return bounds + offset, size
end

-- Fit the eight corners of the rotated model, including depth toward the camera. Margins reserve room for
-- tail motion, the rarity effect and the surrounding UI, even on a narrow viewport.
function Presentation.frameCamera(bounds: CFrame, size: Vector3, direction: Vector3, viewport: Vector2,
	fov: number, width: number, height: number): (CFrame, number)
	local center = bounds.Position
	local basis = CFrame.lookAt(center + direction.Unit, center)
	local vertical = math.tan(math.rad(fov * 0.5))
	local horizontal = vertical * math.max(viewport.X, 1) / math.max(viewport.Y, 1)
	local d = 0
	local half = size * 0.5
	for _, x in { -half.X, half.X } do
		for _, y in { -half.Y, half.Y } do
			for _, z in { -half.Z, half.Z } do
				local point = bounds:PointToWorldSpace(Vector3.new(x,y,z)) - center
				local need = math.max(math.abs(point:Dot(basis.RightVector)) / (horizontal * width),
					math.abs(point:Dot(basis.UpVector)) / (vertical * height))
				d = math.max(d, need - point:Dot(basis.LookVector))
			end
		end
	end
	d = math.max(d + math.max(0.65, size.Magnitude * 0.035), 2.2)
	return CFrame.lookAt(center + direction.Unit * d, center), d
end

return Presentation
