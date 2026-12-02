--[[
	The lure (2026-12-02, the user: "a cool fishing animation where the fish is lured above the water,
	then the roulette plays"): when something bites, a black fish with a white outline is pulled up out
	of the water on the hook, tilted nose-up and levelling out, to the spot where the roulette plays;
	the hook rides in its mouth and the line stays tied to the rod. When it arrives, the roulette's
	silhouettes take over from it at the same place.

		Lure.play(center, hook, seconds, done)   center = where the roulette's fish hangs
		Lure.cancel()
]]

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CritterModel = require(Shared.CritterModel)

local Lure = {}

local BLACK = Color3.new(0, 0, 0)
local FISH = { id = "Lure", name = "Lure", biome = "", rarity = "Common", shape = "fish", scale = 1, primary = BLACK, secondary = BLACK, income = 0 }
local SIZE = 1.05
local DEPTH = 6.5 -- studs under its final spot the fish starts
local MOUTH = Vector3.new(1.65 * SIZE, 0.1, 0) -- in the fish's own space (it faces +X)

local folder: Folder? = nil
local connection: RBXScriptConnection? = nil

function Lure.cancel()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function Lure.play(center: Vector3, hook: Model?, seconds: number, done: () -> ())
	Lure.cancel()
	local holder = Instance.new("Folder")
	holder.Name = "Lure"
	holder.Parent = workspace
	folder = holder

	local model = CritterModel.build(FISH :: any, "Normal", SIZE)
	model:RemoveTag("SwimCritter")
	local highlight = Instance.new("Highlight")
	highlight.FillColor = BLACK
	highlight.FillTransparency = 0
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
	model.Parent = holder

	local began = os.clock()
	local function place(t: number)
		local e = 1 - (1 - t) ^ 2 -- fast out of the water, easing as it levels
		local position = center - Vector3.new(0, DEPTH * (1 - e), 0) + Vector3.new(math.sin(t * math.pi * 3) * 0.5 * (1 - e), 0, 0)
		-- Faces screen-right (the camera looks down +Z), nose up while it climbs.
		local pivot = CFrame.new(position) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(62) * (1 - e))
		model:PivotTo(pivot)
		if hook and hook.Parent then
			hook:PivotTo(CFrame.new((pivot * CFrame.new(MOUTH)).Position))
		end
	end
	place(0)

	connection = RunService.Heartbeat:Connect(function()
		local t = math.min(1, (os.clock() - began) / seconds)
		place(t)
		if t >= 1 then
			Lure.cancel()
			done()
		end
	end)
end

return Lure
