--!strict
--[[
	Types text into a label one letter at a time (MaxVisibleGraphemes on Heartbeat, never
	RenderStepped). Used for toasts and the tutorial line, which are "big and typed out".
]]

local RunService = game:GetService("RunService")

local Typewriter = {}

-- Starts typing `text` into `label`; returns a function that finishes it at once.
function Typewriter.type(label: TextLabel, text: string, lettersPerSecond: number?): () -> ()
	label.Text = text
	label.MaxVisibleGraphemes = 0
	local total = utf8.len(text) or #text
	local rate = lettersPerSecond or 40
	local elapsed = 0
	local connection: RBXScriptConnection? = nil

	local function finish()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		label.MaxVisibleGraphemes = -1
	end

	connection = RunService.Heartbeat:Connect(function(dt: number)
		if not label.Parent then
			finish()
			return
		end
		elapsed += dt
		local shown = math.floor(elapsed * rate)
		if shown >= total then
			finish()
		else
			label.MaxVisibleGraphemes = shown
		end
	end)
	return finish
end

return Typewriter
