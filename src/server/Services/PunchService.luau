--[[
	The punching bag: how Strength is earned (2026-12-02, the user: "instead of just upgrading the
	strength with money, add a punching bag that players punch and get strength per punch ... Add
	timed QTEs for 2x strength per punch").

	Every player has their own bag in the hub gym (Layout.gymStand, one per plot). Standing at it and
	clicking sends Punch; the server checks the bag is theirs, that they stand at it and that they are
	not punching faster than Progression.Punch.perSecond, then adds Economy.punchStrength (the bag's
	level) to data.upgrades.Strength, doubled while a QTE buff is on. Strength decides how far a
	full-power cast goes (Economy.reachDistance).

	The QTE: once you are punching steadily, a ring closes in on a target (QteStart). Press during the
	target moment (QtePress) and every punch is worth 2x for Progression.Punch.qte.buffSeconds. The
	server times the press from the moment it sent the ring (with slack for lag), so a client cannot
	claim a hit it did not make.

	Strength changes on every punch, so the player gets a small PunchResult instead of a full state
	snapshot each time; the snapshot follows every few seconds.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Layout = require(Shared.Config.Layout)
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local Remotes = require(Shared.Remotes)

local PunchService = {}

local P = Progression.Punch
local services

type Qte = { id: number, sentAt: number }
type State = {
	tokens: number,
	last: number,
	recent: { number },
	qte: Qte?,
	qteId: number,
	nextQteAt: number,
	buffEnds: number,
	snapshotPending: boolean,
}

local states: { [Player]: State } = {}

local function stateOf(player: Player): State
	local state = states[player]
	if not state then
		state = {
			tokens = 3,
			last = os.clock(),
			recent = {},
			qte = nil,
			qteId = 0,
			nextQteAt = 0,
			buffEnds = 0,
			snapshotPending = false,
		}
		states[player] = state
	end
	return state :: State
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return root.Position
end

-- Where the player must stand to punch their bag.
local function spotOf(player: Player): Vector3?
	local index = services.PlotService.indexOf(player)
	if not index then
		return nil
	end
	return (Layout.gymStand(index) * CFrame.new(Layout.punchOffset)).Position
end

-- A full state snapshot a little after the last punch, not after every one.
local function snapshotSoon(player: Player, state: State)
	if state.snapshotPending then
		return
	end
	state.snapshotPending = true
	task.delay(2.5, function()
		state.snapshotPending = false
		if player.Parent then
			services.DataService.markChanged(player)
		end
	end)
end

local function endQte(player: Player, state: State, id: number)
	local current = state.qte
	if current and current.id == id then
		state.qte = nil
		state.nextQteAt = os.clock() + P.qte.gap
		Remotes.get("QteResult"):FireClient(player, false, 0)
	end
end

local function maybeStartQte(player: Player, state: State, now: number)
	if state.qte or now < state.nextQteAt or now < state.buffEnds then
		return
	end
	-- Only while punching steadily: enough punches in the last three seconds.
	local recent = state.recent
	while #recent > 0 and now - recent[1] > 3 do
		table.remove(recent, 1)
	end
	if #recent < P.qte.minPunches then
		return
	end
	state.qteId += 1
	local id = state.qteId
	state.qte = { id = id, sentAt = now }
	Remotes.get("QteStart"):FireClient(player, id, P.qte.approach)
	task.delay(P.qte.approach + P.qte.window + P.qte.slack + 0.6, function()
		endQte(player, state, id)
	end)
end

local function onPunch(player: Player, arm: unknown)
	local data = services.DataService.get(player)
	if not data then
		return
	end
	local state = stateOf(player)
	local now = os.clock()
	state.tokens = math.min(3, state.tokens + (now - state.last) * P.perSecond)
	state.last = now
	if state.tokens < 1 then
		return
	end

	local position, spot = rootPosition(player), spotOf(player)
	if not position or not spot then
		return
	end
	if (Vector3.new(position.X, 0, position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude > P.range then
		return
	end
	if services.FishingService.isBusy(player) then
		return
	end
	state.tokens -= 1

	local mult = if now < state.buffEnds then 2 else 1
	local gain = Economy.punchStrength(data) * mult
	local total = math.min((data.upgrades.Strength or 0) + gain, Biomes.maxStrength)
	data.upgrades.Strength = total
	Remotes.get("PunchResult"):FireClient(player, gain, total, mult)
	services.ActionService.relay(player, if arm == "L" then "punchL" else "punchR")

	table.insert(state.recent, now)
	maybeStartQte(player, state, now)
	snapshotSoon(player, state)
end

local function onQtePress(player: Player, id: unknown)
	local state = states[player]
	local qte = state and state.qte
	if not state or not qte or type(id) ~= "number" or id ~= qte.id then
		return
	end
	local now = os.clock()
	local hit = math.abs((now - qte.sentAt) - P.qte.approach) <= P.qte.window + P.qte.slack
	state.qte = nil
	if hit then
		state.buffEnds = now + P.qte.buffSeconds
		state.nextQteAt = state.buffEnds + P.qte.gap
		Remotes.get("QteResult"):FireClient(player, true, workspace:GetServerTimeNow() + P.qte.buffSeconds)
	else
		state.nextQteAt = now + P.qte.gap
		Remotes.get("QteResult"):FireClient(player, false, 0)
	end
end

function PunchService.init(allServices)
	services = allServices
end

function PunchService.start()
	Remotes.get("Punch").OnServerEvent:Connect(onPunch)
	Remotes.get("QtePress").OnServerEvent:Connect(onQtePress)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return PunchService
