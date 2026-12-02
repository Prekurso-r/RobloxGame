--!strict
--[[
	The sound registry. Every id is EMPTY on purpose: no sounds are imported until the user picks
	them, and an empty id plays nothing. Put an id in a slot and every Sfx.play("<slot>") the UI
	already makes starts working.
]]

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local IDS: { [string]: string } = {
	click = "", -- any chunky button
	hover = "", -- a menu tile under the pointer
	open = "", -- a window opens
	close = "", -- a window closes
	press = "", -- the start of a hold on the power meter
	cast = "", -- the bobber leaves the rod
	splash = "", -- the bobber lands
	bite = "", -- the bobber dips
	tick = "", -- a silhouette passes the roulette pointer
	reveal = "", -- the roulette stops on the winner
	buy = "", -- an upgrade is bought
	punch = "", -- a fist lands on the punching bag
}

local Sfx = {}

function Sfx.play(name: string)
	local id = IDS[name]
	if not id or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = 0.6
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 5)
end

return Sfx
