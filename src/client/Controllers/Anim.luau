--[[
	The character animations (2026-12-02): a punch with each fist, the wind-up of a cast and the throw.
	They were generated for R15 with Studio's animation generator and published under the place
	owner's account, so every player can load them.

	A client plays its own player's clips at once and tells the server (AnimRelay); the server sends the
	name to the other clients (AnimPlay), which play the same clip on that player's character. Tracks
	are cached per character.

		Anim.play(character, kind)
		Anim.stop(character, kind)
		Anim.start()                 listen for other players' clips
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Anim = {}

-- holdAt: the clip's own time at which it freezes (a pose held for as long as it is wanted).
type Clip = { id: string, speed: number, priority: Enum.AnimationPriority, looped: boolean, fade: number, holdAt: number? }

-- The generated clips run about a second; the punches are played faster so they can be thrown quickly.
local CLIPS: { [string]: Clip } = {
	punchR = { id = "rbxassetid://134361644115580", speed = 2.4, priority = Enum.AnimationPriority.Action3, looped = false, fade = 0.04 },
	punchL = { id = "rbxassetid://71491511627512", speed = 2.4, priority = Enum.AnimationPriority.Action3, looped = false, fade = 0.04 },
	-- The wind-up (regenerated 2026-12-02: "regenerate the windup so it reads as a real pull-back"): the body
	-- leans back and the rod swings out behind the shoulder (measured: the tip ends 4 studs behind the body).
	-- It plays to its cocked pose and freezes there while the button is held.
	windup = { id = "rbxassetid://89765803001339", speed = 1.4, priority = Enum.AnimationPriority.Action3, looped = false, fade = 0.2, holdAt = 1.05 },
	-- The throw cross-fades out of that pose (a longer fade, or the arm snaps), then flicks the rod forward.
	throw = { id = "rbxassetid://115280352804229", speed = 1.35, priority = Enum.AnimationPriority.Action4, looped = false, fade = 0.15 },
}

local cache: { [Model]: { [string]: AnimationTrack } } = setmetatable({}, { __mode = "k" }) :: any

local function trackFor(character: Model, kind: string): AnimationTrack?
	local clip = CLIPS[kind]
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not clip or not animator then
		return nil
	end
	local tracks = cache[character]
	if not tracks then
		tracks = {}
		cache[character] = tracks
	end
	local track = tracks[kind]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = clip.id
		track = animator:LoadAnimation(animation)
		track.Priority = clip.priority
		track.Looped = clip.looped
		tracks[kind] = track
	end
	return track
end

function Anim.play(character: Model, kind: string)
	local clip = CLIPS[kind]
	local track = trackFor(character, kind)
	if not clip or not track then
		return
	end
	-- A new throw ends the wind-up; a punch replaces the other fist's punch.
	if kind == "throw" then
		Anim.stop(character, "windup")
	elseif kind == "punchR" then
		Anim.stop(character, "punchL")
	elseif kind == "punchL" then
		Anim.stop(character, "punchR")
	end
	track:Play(clip.fade, 1, clip.speed)
	local holdAt = clip.holdAt
	if holdAt then
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function()
			if not track.IsPlaying then
				connection:Disconnect()
			elseif track.TimePosition >= holdAt then
				track:AdjustSpeed(0)
				connection:Disconnect()
			end
		end)
	end
end

function Anim.stop(character: Model, kind: string)
	local tracks = cache[character]
	local track = tracks and tracks[kind]
	if track and track.IsPlaying then
		track:Stop(CLIPS[kind].fade)
	end
end

function Anim.start()
	Remotes.get("AnimPlay").OnClientEvent:Connect(function(userId: number, kind: string)
		local other = Players:GetPlayerByUserId(userId)
		local character = other and other.Character
		if not character or other == Players.LocalPlayer then
			return
		end
		if kind == "windupStop" then
			Anim.stop(character, "windup")
		else
			Anim.play(character, kind)
		end
	end)
end

return Anim
