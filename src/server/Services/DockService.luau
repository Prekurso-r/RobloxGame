--[[
	The casting dock holds you (2026-12-02, the user: "Players should not be able to move during the
	casting and when on the casting area"). The moment a player stands on the brown dock their root is
	set down at the water's edge facing the biomes and ANCHORED, so nothing, not a stick, a jump or a
	script on their side, can move them. The character attribute DockLocked tells their client to ready
	the rod (FishingController). The Leave button (LeaveDock) frees them and puts them back in the hub;
	so does anything else that takes them off the dock (rebirth sends them home, a respawn).

	After leaving, the dock ignores them for a few seconds so they are not caught again at once.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Layout = require(Shared.Config.Layout)
local Remotes = require(Shared.Remotes)

local DockService = {}

local CHECK_EVERY = 0.15
local IGNORE_AFTER_LEAVING = 2.5
local AIM_LIMIT = 40 -- how far from the middle a held player may stand

local services
local locked: { [Player]: Model } = {}
local ignoreUntil: { [Player]: number } = {}

local function parts(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function lock(player: Player, root: BasePart)
	local character = player.Character :: Model
	local x = math.clamp(root.Position.X, -AIM_LIMIT, AIM_LIMIT)
	local spot = Vector3.new(x, root.Position.Y, Layout.dockLockZ)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(spot, spot + Vector3.new(0, 0, 10))
	root.Anchored = true
	character:SetAttribute("DockLocked", true)
	locked[player] = character
end

-- Frees a held player. `toHub` also puts them back in the hub, off the dock.
local function unlock(player: Player, toHub: boolean)
	local character = locked[player]
	locked[player] = nil
	ignoreUntil[player] = os.clock() + IGNORE_AFTER_LEAVING
	if not character then
		return
	end
	character:SetAttribute("DockLocked", false)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = false
		if toHub then
			root.CFrame = CFrame.lookAt(Layout.dockExit, Layout.dockExit - Vector3.new(0, 0, 10))
		end
	end
end

local function check()
	for _, player in Players:GetPlayers() do
		local root, humanoid = parts(player)
		local held = locked[player]
		if held then
			-- A new character (respawn) or a player moved off the dock by something else: let go.
			if not root or player.Character ~= held or not Layout.inCastZone(root.Position, 8) then
				unlock(player, false)
			end
		elseif root and humanoid and os.clock() >= (ignoreUntil[player] or 0) then
			if Layout.inCastZone(root.Position) and humanoid.FloorMaterial ~= Enum.Material.Air then
				lock(player, root)
			end
		end
	end
end

function DockService.init(allServices)
	services = allServices
end

function DockService.start()
	Remotes.get("LeaveDock").OnServerEvent:Connect(function(player)
		if not locked[player] then
			return
		end
		if services.FishingService.isBusy(player) then
			services.NotifyService.send(player, "Finish your catch first!")
			return
		end
		unlock(player, true)
	end)

	Players.PlayerRemoving:Connect(function(player)
		locked[player] = nil
		ignoreUntil[player] = nil
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= CHECK_EVERY then
			elapsed = 0
			check()
		end
	end)
end

return DockService
