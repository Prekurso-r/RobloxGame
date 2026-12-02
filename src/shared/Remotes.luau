--[[
	All RemoteEvents in one place. The server creates them; clients wait for them.

	Client -> Server
		CastRequest(power)                 cast the equipped rod from the dock; power 0..1 is the hold-and-release meter
		CatchDecision(action, slot?)       "keep" | "sell" for the pending catch
		PurchaseRequest(kind, id?)         "upgrade" <upgradeId> | "slot"
		RebirthRequest()
		SellSlot(slot)                     sell a critter from your plot
		TutorialAction(action)             "start" | "skip" | "finish"
		ClientReady()                      client scripts are listening: send me the current state
		Punch(arm)                         a punch on your own punching bag ("R" | "L")
		QtePress(id)                       the player pressed during QTE `id`
		LeaveDock()                        walk off the casting dock (it holds you while you cast)
		AnimRelay(kind)                    play this animation on my character for everyone else

	Server -> Client
		StateUpdated(snapshot)             full player state (on change)
		CashTick(cash, incomePerSecond)    every second
		CastStarted(info)                  { biome, biteTime, flight, target, distance }
		CastResult(result)                 the roll result, shown by the roulette
		CastCancelled(reason)
		CatchResolved(message)             pending catch was kept/sold (closes the result UI)
		Notify(text, color?)               toast message
		PunchResult(gain, total, mult)     a punch landed: Strength gained, new total, 1 or 2
		QteStart(id, approach)             a timed prompt appeared: the ring closes in `approach` seconds
		QteResult(hit, buffEnds)           the QTE ended; buffEnds = server time the 2x ends (0 on a miss)
		AnimPlay(userId, kind)             that player's character plays an animation (others' view)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	"CastRequest",
	"CatchDecision",
	"PurchaseRequest",
	"RebirthRequest",
	"SellSlot",
	"TutorialAction",
	"ClientReady",
	"Punch",
	"QtePress",
	"LeaveDock",
	"AnimRelay",
	"PunchResult",
	"QteStart",
	"QteResult",
	"AnimPlay",
	"StateUpdated",
	"CashTick",
	"CastStarted",
	"CastResult",
	"CastCancelled",
	"CatchResolved",
	"Notify",
}

local Remotes = {}
local folder: Folder

local function getFolder(): Folder
	if folder then
		return folder
	end
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild("Remotes")
		if not existing then
			existing = Instance.new("Folder")
			existing.Name = "Remotes"
			existing.Parent = ReplicatedStorage
		end
		for _, name in EVENTS do
			if not existing:FindFirstChild(name) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = name
				remote.Parent = existing
			end
		end
		folder = existing :: Folder
	else
		folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	end
	return folder
end

function Remotes.get(name: string): RemoteEvent
	assert(table.find(EVENTS, name), "Unknown remote " .. name)
	return getFolder():WaitForChild(name) :: RemoteEvent
end

return Remotes
