--[[
	The first-time tutorial (~45 seconds, skippable). Guides the player through casting and keeping
	their three Starter Gift catches, then points them at upgrades, biomes and rebirths.

	Timeline (typical): welcome 2.5s -> cast #1 (~12s) -> cast #2 (~9s) -> cast #3 (~10s) -> wrap-up.

	It only drives prompts; the server decides everything (teleport, rod, scripted rarities, finishing).
	Progress is stored server-side (starterCatches / tutorialDone), so a player who leaves mid-way
	resumes with the gifts they have left.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Progression = require(Shared.Config.Progression)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.State)
local UI = require(script.Parent.Parent.UI.PlaceholderUI)
local Prompt = require(script.Parent.Parent.UI.PlaceholderTutorial)

local TutorialController = {}

local TOTAL = #Progression.Tutorial.starterRarities

local started = false
local active = false
local caught = 0
local action: RemoteEvent

local KEEP_TEXT = {
	Rare = "A Rare critter! Press KEEP - it goes in your aquarium and earns $ every second.",
	Epic = "EPIC! Press KEEP to add it to your aquarium!",
	Legendary = "LEGENDARY!! Press KEEP - this one earns a LOT.",
}

local function finishUi()
	active = false
	UI.hooks.resultShown = nil
	UI.setKeepHighlight(false)
	Prompt.destroy()
end

local function outro()
	Prompt.show(
		"That's it! Critters earn money every second, even while you fish. Spend it on Upgrades, new biomes and Rebirths!",
		"Show me my aquarium",
		function()
			action:FireServer("finish")
			finishUi()
		end
	)
end

local function promptCast(again: boolean)
	Prompt.show(if again then "Nice! Click to cast again!" else "Click to cast your rod into the pond!")
end

local function begin(used: number)
	active = true
	caught = used
	Prompt.onSkip(function()
		action:FireServer("skip")
		finishUi()
	end)

	UI.hooks.resultShown = function(result)
		if active and result.scripted then
			Prompt.show(KEEP_TEXT[result.rarity] or "Press KEEP!")
			UI.setKeepHighlight(true)
		end
	end

	if used >= TOTAL then
		outro()
		return
	end

	Prompt.show("Welcome to Cast a Critter! Let's catch your first critter.")
	task.delay(2.5, function()
		if not active then
			return
		end
		action:FireServer("start") -- server moves us to the pond and equips the rod
		promptCast(used > 0)
	end)
end

function TutorialController.start()
	action = Remotes.get("TutorialAction")

	local function onState(data)
		if not started and not data.tutorialDone then
			started = true
			begin(data.starterCatches or 0)
		end
	end
	State.changed:Connect(onState)
	if State.data then
		onState(State.data)
	end

	Remotes.get("CastStarted").OnClientEvent:Connect(function()
		if active and caught < TOTAL then
			Prompt.show("Wait for a bite...")
		end
	end)

	Remotes.get("CastResult").OnClientEvent:Connect(function(result)
		if active and result.scripted then
			caught += 1
			Prompt.show("The roulette picks your critter!")
		end
	end)

	Remotes.get("CastCancelled").OnClientEvent:Connect(function()
		if active and caught < TOTAL then
			promptCast(caught > 0)
		end
	end)

	Remotes.get("CatchResolved").OnClientEvent:Connect(function()
		if not active then
			return
		end
		UI.setKeepHighlight(false)
		if caught >= TOTAL then
			task.delay(0.8, function()
				if active then
					outro()
				end
			end)
		else
			promptCast(true)
		end
	end)
end

return TutorialController
