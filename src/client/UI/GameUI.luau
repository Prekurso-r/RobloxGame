--[[
	The game's UI, built on the user's chunky cartoon kit (Chunk, PanelFx; see the vault's
	Kid-Friendly UI notes). This module is the one door the controllers use:

		GameUI.start()
		GameUI.notify(text)                         a typed toast
		GameUI.showCharge(reach) / setCharge(power, biomeName) / releaseCharge() / hideCharge()
		                                            the hold-and-release power meter
		GameUI.showWaiting(delay, biteTime) / hideWaiting()
		GameUI.isFishing() / resetFishing()
		GameUI.playRoulette(result, at, onFinished) the 3D silhouette roulette where the hook landed;
		                                            returns its seconds
		GameUI.rouletteFocus() -> Vector3?          where the roulette's critter stands
		GameUI.rouletteCenter(spot) -> Vector3      where the fish hangs for a hook that landed at `spot`
		GameUI.setLeave(on)                         the Leave Dock button
		GameUI.showResult(result, onDecision("keep" | "sell")) / hideResult()
		GameUI.setKeepHighlight(on)                 the tutorial's pulse on Keep
		GameUI.hooks.resultShown(result)            set by the tutorial

	Three ScreenGuis: HUD (tiles, counters, event banner), Fishing (toasts, roulette, catch card,
	cast meter) and Menus (the windows).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local CastMeter = require(script.Parent.CastMeter)
local BiomeBanner = require(script.Parent.BiomeBanner)
local Hud = require(script.Parent.Hud)
local Hotbar = require(script.Parent.Hotbar)
local LeaveButton = require(script.Parent.LeaveButton)
local PunchUI = require(script.Parent.PunchUI)
local Layer = require(script.Parent.Layer)
local Menus = require(script.Parent.Menus)
local PanelFx = require(script.Parent.PanelFx)
local Result = require(script.Parent.Result)
local Roulette = require(script.Parent.Roulette)
local Toasts = require(script.Parent.Toasts)

local GameUI = {}

-- Optional callbacks the tutorial sets: GameUI.hooks.resultShown(result)
GameUI.hooks = {} :: { resultShown: ((any) -> ())? }

local fishingActive = false

function GameUI.notify(text: string, _color: Color3?)
	Toasts.show(text)
end

-- The cast meter ----------------------------------------------------------------------------------

function GameUI.showCharge(reach: number)
	CastMeter.showCharge(reach)
end

function GameUI.setCharge(power: number, biomeName: string)
	CastMeter.setCharge(power, biomeName)
end

function GameUI.releaseCharge()
	CastMeter.release()
end

function GameUI.hideCharge()
	CastMeter.hideCharge()
end

-- Waiting for a bite ------------------------------------------------------------------------------

function GameUI.showWaiting(delay: number, biteTime: number)
	fishingActive = true
	CastMeter.showWaiting(delay, biteTime)
end

function GameUI.hideWaiting()
	CastMeter.hideWaiting()
end

function GameUI.isFishing(): boolean
	return fishingActive
end

-- Roulette and the catch card ---------------------------------------------------------------------

-- Returns how many seconds the roulette spins (the camera zooms in over the same time).
function GameUI.playRoulette(result, at: Vector3, onFinished: () -> ()): number
	return Roulette.play(result, at, onFinished)
end

function GameUI.rouletteFocus(): Vector3?
	return Roulette.focus()
end

function GameUI.rouletteCenter(spot: Vector3): Vector3
	return Roulette.center(spot)
end

function GameUI.setLeave(on: boolean)
	LeaveButton.setVisible(on)
end

function GameUI.showResult(result, onDecision: (string) -> ())
	Roulette.hideLuck()
	Hotbar.setVisible(false)
	Result.show(result, onDecision)
	if GameUI.hooks.resultShown then
		GameUI.hooks.resultShown(result)
	end
end

function GameUI.setKeepHighlight(on: boolean)
	Result.setKeepHighlight(on)
end

function GameUI.hideResult()
	Hotbar.setVisible(true)
	Result.hide()
	Roulette.hide()
	fishingActive = false
end

function GameUI.resetFishing()
	Hotbar.setVisible(true)
	CastMeter.hideCharge()
	CastMeter.hideWaiting()
	Roulette.hide()
	Result.hide()
	fishingActive = false
end

-- Start -------------------------------------------------------------------------------------------

function GameUI.start()
	-- Roblox's default camera: opening a window narrows the field of view a little (PanelFx).
	PanelFx.bindFieldOfView(0.15)

	local menusGui = Layer.gui("Menus", 5)
	local fishingGui = Layer.gui("Fishing", 2)
	local hudGui = Layer.gui("HUD", 1)

	Menus.build(menusGui)
	Hud.build(hudGui, Menus)
	BiomeBanner.build(fishingGui)
	Hotbar.build(hudGui, Menus)
	LeaveButton.build(hudGui)
	PunchUI.build(Layer.gui("Punch", 3))

	local stage = Layer.stage(fishingGui, "Stage")
	Toasts.build(stage)
	Roulette.build(stage)
	Result.build(stage)
	CastMeter.build(stage)

	Remotes.get("Notify").OnClientEvent:Connect(function(text: string)
		Toasts.show(text)
	end)
end

return GameUI
