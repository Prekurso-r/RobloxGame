--!strict
-- Hub, four aquarium plots and the corridor. A plot's local -Z points at the plaza.

local PLOT_WIDTH = 58 -- along the plot's own X (the six tank columns)
local PLOT_DEPTH = 56 -- along the plot's own Z (its front edge faces the plaza)
local GAP = 6

local HUB_HALF_X = 150 -- the hub's side walls' inner faces
local HUB_BACK_Z = -150 -- the back wall's inner face
local MOUTH_Z = 70 -- the front wall's inner face: the corridor starts here
local CORRIDOR_HALF = 83 -- the corridor walls' inner faces (Catch a food's zones are 166 wide)
local WATER_HALF = 55 -- the water channel; banks fill the rest up to the walls
local DOCK_DEPTH = 24

local Layout = {
	plotWidth = PLOT_WIDTH,
	plotDepth = PLOT_DEPTH,

	hubHalfX = HUB_HALF_X,
	hubBackZ = HUB_BACK_Z,
	mouthZ = MOUTH_Z,
	corridorHalf = CORRIDOR_HALF,
	waterHalf = WATER_HALF,
	wallThickness = 10,
	wallHeight = 30,

	dockStartZ = MOUTH_Z,
	dockEdge = MOUTH_Z + DOCK_DEPTH, -- z where the dock ends and the water begins (94)
	waterY = -1, -- top of the water
	spawn = Vector3.new(0, 3, -40), -- the middle of the plaza
	dockLockZ = MOUTH_Z + DOCK_DEPTH - 7, -- where a player is held while they cast (2026-12-02: no walking on the dock)
	dockExit = Vector3.new(0, 3, MOUTH_Z - 14), -- where Leave puts them: in the hub, off the dock

	-- One training station just outside each aquarium entrance. A player trains at their own bag.
	punchOffset = Vector3.new(0, 0, -4.6), -- where the puncher stands, from the bag's stand
	sellShop = CFrame.lookAt(Vector3.new(112, 0, 50), Vector3.new(112, 0, 0)), -- faces the plaza
}

-- Side walls, nearest to the dock first. Each slot gets its own outside training station.
local ORDER = { { -1, 2 }, { 1, 2 }, { -1, 1 }, { 1, 1 } }
Layout.plotCount = #ORDER

local SIDE_FIRST = HUB_BACK_Z + PLOT_DEPTH + 10 + PLOT_WIDTH / 2

function Layout.plotCFrame(index: number): CFrame
	local slot = ORDER[index]
	local side, row = slot[1], slot[2]
	local z = SIDE_FIRST + (row - 1) * (PLOT_WIDTH + GAP)
	local x = side * (HUB_HALF_X - PLOT_DEPTH / 2)
	local position = Vector3.new(x, 0, z)
	return CFrame.lookAt(position, position - Vector3.new(side, 0, 0))
end

function Layout.gymStand(index: number): CFrame
	return Layout.plotCFrame(index) * CFrame.new(-13.0, 0, -PLOT_DEPTH / 2 - 7.0)
end

-- Is a character standing on the dock (where the rod readies itself and casts start)? `margin`
-- widens the box (the server allows a little leeway when it re-checks at bite time).
function Layout.inCastZone(position: Vector3, margin: number?): boolean
	local m = margin or 0
	return math.abs(position.X) <= CORRIDOR_HALF + m
		and position.Z >= Layout.dockStartZ - m
		and position.Z <= Layout.dockEdge + 2 + m
		and position.Y > -6
		and position.Y < 40
end

-- Where a cast of `distance` studs lands on the water: straight out from where the caster stands.
function Layout.landingPoint(position: Vector3, distance: number): Vector3
	local limit = WATER_HALF - 8
	return Vector3.new(math.clamp(position.X, -limit, limit), Layout.waterY, Layout.dockEdge + distance)
end

return Layout
