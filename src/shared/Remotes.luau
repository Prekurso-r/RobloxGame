--[[
	All RemoteEvents in one place. The server creates them; clients wait for them.

	Client -> Server
		CastRequest()                      cast the equipped rod at the pond you're standing at
		CatchDecision(action, slot?)       "keep" | "sell" for the pending catch
		PurchaseRequest(kind, id?)         "upgrade" <upgradeId> | "slot" | "biome" <biomeId>
		RebirthRequest()
		SellSlot(slot)                     sell a critter from your plot
		TutorialAction(action)             "start" | "skip" | "finish"
		ClientReady()                      client scripts are listening: send me the current state

	Server -> Client
		StateUpdated(snapshot)             full player state (on change)
		CashTick(cash, incomePerSecond)    every second
		CastStarted(info)                  { biome, biteTime }
		CastResult(result)                 the roll result, shown by the roulette
		CastCancelled(reason)
		CatchResolved(message)             pending catch was kept/sold (closes the result UI)
		Notify(text, color?)               toast message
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
