--[[
	ScreenGui and "stage" helpers. Every screen is authored on a 1920 x 1080 design stage (or a cluster
	pinned to a screen edge) and one UIScale per cluster (Chunk.fitCluster) fits it to the real
	screen, so every size and position in the UI code is a 1080p pixel.
]]

local Players = game:GetService("Players")

local Chunk = require(script.Parent.Chunk)

local Layer = {}

-- One ScreenGui (replacing an old copy of the same name). Higher order draws over lower.
function Layer.gui(name: string, order: number): ScreenGui
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = order
	gui.Parent = playerGui
	return gui
end

-- A frame pinned to a screen edge or corner (anchor + position), scaled with the screen.
function Layer.cluster(gui: ScreenGui, name: string, size: UDim2, position: UDim2, anchor: Vector2): Frame
	local frame = Chunk.frame(gui, name, size, position, anchor)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	Chunk.fitCluster(gui, scale)
	return frame
end

-- The whole 1920 x 1080 design area, centred and scaled to fit. Things that belong in the middle of
-- the screen (the roulette, the catch card, toasts, the tutorial line) are placed on this.
function Layer.stage(gui: ScreenGui, name: string): Frame
	local stage = Chunk.frame(gui, name, UDim2.fromOffset(1920, 1080), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	local scale = Instance.new("UIScale")
	scale.Parent = stage
	Chunk.fitCluster(gui, scale, 0.5, 1.5)
	return stage
end

return Layer
