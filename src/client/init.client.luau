--[[
	Client entry point.
]]

local Controllers = script:WaitForChild("Controllers")
local UIFolder = script:WaitForChild("UI")

local State = require(Controllers:WaitForChild("State"))
local UI = require(UIFolder:WaitForChild("PlaceholderUI"))
local FishingController = require(Controllers:WaitForChild("FishingController"))
local WorldEffects = require(Controllers:WaitForChild("WorldEffects"))

State.start()
UI.start()
FishingController.start()
WorldEffects.start()
