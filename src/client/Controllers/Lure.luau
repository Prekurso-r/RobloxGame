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
local Critters = require(Shared.Config.Critters)
local Presentation = require(Shared.CritterPresentation)

local Lure = {}

local BLACK = Color3.new(0, 0, 0)
local DEPTH = 6.5
local rng = Random.new()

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

function Lure.play(center: Vector3, hook: Model?, seconds: number, biome: string, done: () -> ())
	Lure.cancel()
	local holder = Instance.new("Folder")
	holder.Name = "Lure"
	holder.Parent = workspace
	folder = holder

	local roster = Critters.listByBiome[biome] or Critters.list
	local swimmer = roster[rng:NextInteger(1,#roster)]
	local native = CritterModel.measure(swimmer, "Normal")
	local scale = 4.1 / math.max(native.X,native.Y,native.Z)
	local model = CritterModel.build(swimmer, "Normal", scale, true)
	local mouth = Vector3.new(native.X * scale * 0.43, 0.05, 0)
	model:SetAttribute("CinematicFish",true)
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
		local pivot = Presentation.facing(position, position + Presentation.revealDirection)
			* CFrame.Angles(0, 0, math.rad(45) * (1 - e))
		model:PivotTo(pivot)
		if hook and hook.Parent then
			hook:PivotTo(CFrame.new((pivot * CFrame.new(mouth)).Position))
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
