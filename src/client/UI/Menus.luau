--[[
	The windows (Upgrades, Rebirth, Index, Bag) in one ScreenGui. Only one is open at a time: opening one
	closes the others. While any window is open the camera pushes in a little and the 3D view blurs
	(PanelFx), and both ease back when the last one closes.

		Menus.build(gui)
		Menus.open(name) / Menus.close(name) / Menus.toggle(name) / Menus.isOpen(name)
]]

local PanelFx = require(script.Parent.PanelFx)
local UpgradesWindow = require(script.Parent.UpgradesWindow)
local RebirthWindow = require(script.Parent.RebirthWindow)
local IndexWindow = require(script.Parent.IndexWindow)
local BagWindow = require(script.Parent.BagWindow)

type Openable = {
	open: () -> (),
	close: () -> (),
	isOpen: () -> boolean,
	onClosed: BindableEvent,
}

local Menus = {}

local windows: { [string]: Openable } = {}

local function add(name: string, window: Openable)
	windows[name] = window
	-- A window that closes itself (its X) tells the world effect.
	window.onClosed.Event:Connect(function()
		PanelFx.setOpen("Menus:" .. name, false)
	end)
end

function Menus.build(gui: ScreenGui)
	add("upgrades", UpgradesWindow.build(gui))
	add("rebirth", RebirthWindow.build(gui))
	add("index", IndexWindow.build(gui))
	add("bag", BagWindow.build(gui))
end

function Menus.open(name: string)
	local window = windows[name]
	if not window then
		return
	end
	for other, candidate in windows do
		if other ~= name then
			candidate.close()
		end
	end
	window.open()
	PanelFx.setOpen("Menus:" .. name, true)
end

function Menus.close(name: string)
	local window = windows[name]
	if window then
		window.close()
	end
end

function Menus.toggle(name: string)
	local window = windows[name]
	if not window then
		return
	end
	if window.isOpen() then
		window.close()
	else
		Menus.open(name)
	end
end

function Menus.isOpen(name: string): boolean
	local window = windows[name]
	return window ~= nil and window.isOpen()
end

return Menus
