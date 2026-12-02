--[[
	Shows one player's animations to everyone else. A player's own client plays its animations at once
	(a punch, the wind-up and the throw of a cast) and tells the server with AnimRelay; the server
	relays the name to every other client, which plays the same clip on that player's character
	(client Controllers/Anim). Only the names below are accepted, and at a limited rate.

		ActionService.relay(player, kind)     used by PunchService, which knows when a punch landed
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local ActionService = {}

local KINDS: { [string]: boolean } = { punchR = true, punchL = true, windup = true, windupStop = true, throw = true }
local RATE = 10 -- relays a second per player

local tokens: { [Player]: { count: number, at: number } } = {}

function ActionService.relay(player: Player, kind: string)
	local remote = Remotes.get("AnimPlay")
	for _, other in Players:GetPlayers() do
		if other ~= player then
			remote:FireClient(other, player.UserId, kind)
		end
	end
end

local function allowed(player: Player): boolean
	local now = os.clock()
	local bucket = tokens[player]
	if not bucket then
		bucket = { count = RATE, at = now }
		tokens[player] = bucket
	end
	bucket.count = math.min(RATE, bucket.count + (now - bucket.at) * RATE)
	bucket.at = now
	if bucket.count < 1 then
		return false
	end
	bucket.count -= 1
	return true
end

function ActionService.init() end

function ActionService.start()
	Remotes.get("AnimRelay").OnServerEvent:Connect(function(player, kind)
		if type(kind) == "string" and KINDS[kind] and allowed(player) then
			ActionService.relay(player, kind)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		tokens[player] = nil
	end)
end

return ActionService
