--[[
	Client entry point.
]]

local Controllers = script:WaitForChild("Controllers")
local UIFolder = script:WaitForChild("UI")

local State = require(Controllers:WaitForChild("State"))
local UI = require(UIFolder:WaitForChild("GameUI"))
local FishingController = require(Controllers:WaitForChild("FishingController"))
local WorldEffects = require(Controllers:WaitForChild("WorldEffects"))
local TutorialController = require(Controllers:WaitForChild("TutorialController"))
local Anim = require(Controllers:WaitForChild("Anim"))
local PunchController = require(Controllers:WaitForChild("PunchController"))

State.start()
UI.start()
FishingController.start()
Anim.start()
PunchController.start()
WorldEffects.start()
TutorialController.start()

-- Everything is listening: ask the server for the current state (it may have been sent earlier).
require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Remotes")).get("ClientReady"):FireServer()
