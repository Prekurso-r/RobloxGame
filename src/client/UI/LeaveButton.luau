--[[
	The Leave button (2026-12-02): the casting dock holds a player in place (DockService), so this walks
	them off it, back into the hub. Bottom right, only while they are held and no cast is out.

		LeaveButton.build(gui)
		LeaveButton.setVisible(on)
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Chunk = require(script.Parent.Chunk)
local Layer = require(script.Parent.Layer)

local LeaveButton = {}

local button: Chunk.Button

function LeaveButton.build(gui: ScreenGui)
	local cluster = Layer.cluster(gui, "LeaveDock", UDim2.fromOffset(300, 110), UDim2.new(1, -24, 1, -24), Vector2.new(1, 1))
	button = Chunk.button(cluster, {
		name = "Leave",
		size = UDim2.fromOffset(280, 92),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
		theme = "orange",
		onClick = function()
			Remotes.get("LeaveDock"):FireServer()
		end,
	})
	Chunk.label(button.plate, "LEAVE DOCK", { name = "Text", size = 38, stroke = 5 })
	button.root.Visible = false
end

function LeaveButton.setVisible(on: boolean)
	if button and button.root.Visible ~= on then
		button.root.Visible = on
	end
end

return LeaveButton
