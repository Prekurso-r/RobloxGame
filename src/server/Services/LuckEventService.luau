--[[
	Server-wide luck events (Lucky Tide, Mutation Storm, ...) on a timer.

	The active event is published as attributes on ReplicatedStorage so every client can show a
	banner and countdown:
		LuckEvent       event id ("" when none)
		LuckEventName   display name
		LuckEventEnds   os.time() when it ends
		LuckEventNext   os.time() when the next event starts (the HUD counts down to it)

	Testing: set the "DebugLuckEvent" attribute on ServerScriptService to an event id
	(e.g. "CosmicAlignment") while the game runs to force that event immediately.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)

local LuckEventService = {}

local services
local active = nil
local activeToken = 0
local rng = Random.new()

local function publish()
	ReplicatedStorage:SetAttribute("LuckEvent", if active then active.id else "")
	ReplicatedStorage:SetAttribute("LuckEventName", if active then active.name else "")
	ReplicatedStorage:SetAttribute("LuckEventDescription", if active then active.description else "")
	ReplicatedStorage:SetAttribute("LuckEventEnds", if active then active.endsAt else 0)
end

local function findEvent(id: string)
	for _, event in Progression.LuckEvents.events do
		if event.id == id then
			return event
		end
	end
	return nil
end

local function pickEvent()
	local events = Progression.LuckEvents.events
	local total = 0
	for _, event in events do
		total += event.weight or 1
	end
	local roll = rng:NextNumber() * total
	for _, event in events do
		roll -= event.weight or 1
		if roll <= 0 then
			return event
		end
	end
	return events[1]
end

function LuckEventService.startEvent(id: string)
	local event = findEvent(id)
	if not event then
		warn("[LuckEventService] Unknown event " .. tostring(id))
		return
	end
	activeToken += 1
	local token = activeToken
	active = table.clone(event)
	active.endsAt = os.time() + event.duration
	publish()
	services.NotifyService.broadcast(("%s! %s"):format(event.name, event.description), Color3.fromRGB(255, 220, 80))
	services.EconomyService.syncAll()

	task.delay(event.duration, function()
		if activeToken == token then
			active = nil
			publish()
			services.NotifyService.broadcast(event.name .. " has ended.")
			services.EconomyService.syncAll()
		end
	end)
end

function LuckEventService.getMultipliers(): Economy.EventMultipliers
	if not active then
		return Economy.NO_EVENT
	end
	return { luck = active.luck, mutationLuck = active.mutationLuck, biteSpeed = active.biteSpeed }
end

function LuckEventService.init(allServices)
	services = allServices
	publish()
end

function LuckEventService.start()
	ServerScriptService:GetAttributeChangedSignal("DebugLuckEvent"):Connect(function()
		local id = ServerScriptService:GetAttribute("DebugLuckEvent")
		if type(id) == "string" and id ~= "" then
			LuckEventService.startEvent(id)
			ServerScriptService:SetAttribute("DebugLuckEvent", "")
		end
	end)

	task.spawn(function()
		-- LuckEventNext (os.time) feeds the "next luck event" countdown on every client's HUD.
		ReplicatedStorage:SetAttribute("LuckEventNext", os.time() + Progression.LuckEvents.firstDelay)
		task.wait(Progression.LuckEvents.firstDelay)
		while true do
			LuckEventService.startEvent(pickEvent().id)
			ReplicatedStorage:SetAttribute("LuckEventNext", os.time() + Progression.LuckEvents.interval)
			task.wait(Progression.LuckEvents.interval)
		end
	end)
end

return LuckEventService
