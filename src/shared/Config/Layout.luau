--!strict
--[[
	Where everything stands, laid out like Catch a food (2026-12-02, user: "The 3D map layout and
	style needs to be identical to the Catch a food project"): a walled hub of studded lime ground
	with the plots along its back wall and both side walls, all facing in, and at its front a mouth
	that opens into the corridor of biomes. Top-down, +Z is "north" (toward the biomes), +X is east:

	        the canyon: fifteen biome bands of water, one after another (Biomes.biomeLength each),
	        banks either side, checker walls with a lip, a gate tower pair at every band
	             |~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
	             |=========  dock  ============|   <- the brown dock: stepping on it readies the rod
	   ==========|                             |==========  front wall (the hub's mouth)
	   | [L2]                 [sell]                [R2] |
	   | [L1]                 plaza                 [R1] |
	   |       [B1]     [B2]       [B3]     [B4]         |
	   ===================================================  back wall

	Players cannot walk onto the water or the banks (the dock's rail and the canyon walls keep them
	off); the only way into a biome is to cast into it. This one file is the map, so PlotService,
	WorldService, the server's cast check and the client's cast preview all agree.
]]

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

	-- The gym: one punching bag per plot, in a row across the plaza. A player punches their own.
	gymZ = 14,
	gymSpacing = 22,
	punchOffset = Vector3.new(0, 0, -4.6), -- where the puncher stands, from the bag's stand
	sellShop = CFrame.lookAt(Vector3.new(112, 0, 50), Vector3.new(112, 0, 0)), -- faces the plaza
}

-- The order players get plots in: nearest the dock first. "L"/"R" are the side walls (n: 1 nearest
-- the back, 2 nearest the mouth); "B" is the back row (n: 1..4 from west to east).
type Slot = { side: string, n: number }
local ORDER: { Slot } = {
	{ side = "L", n = 2 },
	{ side = "R", n = 2 },
	{ side = "L", n = 1 },
	{ side = "R", n = 1 },
	{ side = "B", n = 2 },
	{ side = "B", n = 3 },
	{ side = "B", n = 1 },
	{ side = "B", n = 4 },
}
Layout.plotCount = #ORDER

local BACK_FRONT = HUB_BACK_Z + PLOT_DEPTH -- the back row's front edge
local SIDE_FIRST = BACK_FRONT + 10 + PLOT_WIDTH / 2 -- centre of the side plot nearest the back

-- Center of plot `index` as a CFrame whose LookVector points at the plaza (a plot's local -Z is its
-- front, the convention PlotService always used).
function Layout.plotCFrame(index: number): CFrame
	local entry = ORDER[index]
	local kind, n = entry.side, entry.n
	if kind == "B" then
		local x = (n - 2.5) * (PLOT_WIDTH + GAP)
		local pos = Vector3.new(x, 0, HUB_BACK_Z + PLOT_DEPTH / 2)
		return CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1))
	end
	local z = SIDE_FIRST + (n - 1) * (PLOT_WIDTH + GAP)
	local x = HUB_HALF_X - PLOT_DEPTH / 2
	if kind == "L" then
		local pos = Vector3.new(-x, 0, z)
		return CFrame.lookAt(pos, pos + Vector3.new(1, 0, 0))
	end
	local pos = Vector3.new(x, 0, z)
	return CFrame.lookAt(pos, pos + Vector3.new(-1, 0, 0))
end

-- The stand of punching bag `index` (1..plotCount): faces -Z (the puncher stands on that side).
function Layout.gymStand(index: number): CFrame
	local x = (index - (Layout.plotCount + 1) / 2) * Layout.gymSpacing
	return CFrame.new(x, 0, Layout.gymZ)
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
