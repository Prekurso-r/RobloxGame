--[[
	The roulette, played in 3D where the hook landed (2026-12-02, built to the user's two reference
	shots): one critter at a time rises out of the water as a black silhouette with a thin white
	outline (a single Highlight: black fill, white outline), with a dark plate over its middle that
	reads "1 IN N", N in the critter's rarity colour. They swap quick at first and slow down while the
	camera narrows on them and the world behind goes soft (a depth of field focused on the critter).
	The last one is the catch: its colours fade in and its outline turns its rarity colour, and it
	stays there behind the catch card until the catch is kept or sold.

	The server decided the result before this starts; it is only the show. The silhouettes before it
	are rolled with the player's luck, so the sequence "feels" like the real odds.

		Roulette.build(stage)
		Roulette.play(result, at, onFinished) -> seconds   at = where the hook landed; onFinished runs
		                                                    after the reveal
		Roulette.hide()                                     removes the critter and the focus effect
		Roulette.focus() -> Vector3?                        the point the camera should look at
		Roulette.hideLuck()                                 the catch card takes the luck line's place
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Progression = require(Shared.Config.Progression)
local BigNum = require(Shared.BigNum)
local Presentation = require(Shared.CritterPresentation)
local Layout = require(Shared.Config.Layout)
local CastCamera = require(script.Parent.Parent.Controllers.CastCamera)
local RevealEffects = require(script.Parent.RevealEffects)
local CritterModel = require(Shared.CritterModel)

local Chunk = require(script.Parent.Chunk)
local Sfx = require(script.Parent.Sfx)

local Roulette = {}

local FIRST_GAP, LAST_GAP = 0.06, 0.42 -- seconds between swaps, at the start and at the end
-- Every critter is shown at about the same size, whatever its own scale: as long as MAX_LENGTH or as
-- tall as MAX_HEIGHT (studs), whichever comes first. The camera (CastCamera.show) is set for this.
-- The fish hangs this many studs above the water, its middle dead centre on the camera's aim.
local LIFT = 4.5
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

-- Seconds the last spin ran for (the catch card's countdown starts after it).
Roulette.lastDuration = 3
Roulette.CENTER = Vector2.new(960, 470)

local rng = Random.new()
local luckLabel: TextLabel
local oddsLabel: TextLabel
local luckHolder: Frame
local stage3d: Folder? = nil
local current: Folder? = nil -- the critter on show and its odds anchor
local outline: Highlight? = nil
local focusPoint: Vector3? = nil
local token = 0

local function rarityColor(rarityId: string): Color3
	if rarityId == "Secret" then
		return WHITE -- the Secret tier is black; white reads on the dark plate
	end
	return Rarities.byId[rarityId].color
end

local function hex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

-- "1 IN " in white and N in the rarity's colour, as in the references.
function Roulette.oddsText(rarityId: string): string
	local rarity = Rarities.byId[rarityId]
	return ('1 IN <font color="%s">%s</font>'):format(hex(rarityColor(rarityId)), string.upper(BigNum.format(math.max(1, rarity.oneIn), 2)))
end

local function depthOfField(): DepthOfFieldEffect
	local found = Lighting:FindFirstChild("RouletteFocus")
	if found and found:IsA("DepthOfFieldEffect") then
		return found
	end
	local made = Instance.new("DepthOfFieldEffect")
	made.Name = "RouletteFocus"
	made.FarIntensity = 0
	made.NearIntensity = 0
	made.InFocusRadius = 7
	made.FocusDistance = 19
	made.Enabled = false
	made.Parent = Lighting
	return made
end

function Roulette.build(stage: Frame)
	-- The player's luck over the roulette, a 2D line at the top of the play area.
	-- Between the critter and where the catch card's name goes.
	-- The luck line, and right under it "1 IN N" (no background, N in the rarity colour).
	luckHolder = Chunk.frame(stage, "RouletteLuck", UDim2.fromOffset(700, 120), UDim2.fromOffset(960, 650), Vector2.new(0.5, 0))
	luckHolder.Visible = false
	luckLabel = Chunk.label(luckHolder, "", { name = "Luck", size = 34, stroke = 4, boxSize = UDim2.fromOffset(700, 44) })
	oddsLabel = Chunk.label(luckHolder, "", {
		name = "Odds",
		size = 56,
		stroke = 6,
		rich = true,
		position = UDim2.fromOffset(0, 48),
		boxSize = UDim2.fromOffset(700, 66),
	})
end

local function clearCritter()
	if current then
		current:Destroy()
		current = nil
	end
	outline = nil
end

function Roulette.hide()
	token += 1
	clearCritter()
	if stage3d then
		stage3d:Destroy()
		stage3d = nil
	end
	focusPoint = nil
	if luckHolder then
		luckHolder.Visible = false
	end
	local dof = depthOfField()
	TweenService:Create(dof, TweenInfo.new(0.3), { FarIntensity = 0 }):Play()
	task.delay(0.32, function()
		if not stage3d then
			dof.Enabled = false
		end
	end)
end

-- Kept for older callers: the blur is the depth of field now, and hide() clears it.
function Roulette.clearBlur() end

-- Where the roulette's fish hangs for a hook that landed at `spot` (on the water).
function Roulette.center(spot: Vector3): Vector3
	return spot + Vector3.new(0, LIFT, 0)
end

function Roulette.focus(): Vector3?
	return focusPoint
end

function Roulette.hideLuck()
	if luckHolder then
		luckHolder.Visible = false
	end
end

-- Each biome's whole catalogue is shown before the reel repeats a critter. The server still picks the catch.
local function newLineup(biome: string, previous: string?)
	local lineup = table.clone(Critters.listByBiome[biome] or Critters.list)
	for i=#lineup,2,-1 do
		local j=rng:NextInteger(1,i)
		lineup[i],lineup[j]=lineup[j],lineup[i]
	end
	if #lineup>1 and lineup[1].id==previous then lineup[1],lineup[2]=lineup[2],lineup[1] end
	return lineup
end

local function show(critterId: string, mutationId: string, at: Vector3, reveal: boolean?, catchSize: number?): (Model, CFrame, Vector3)
	clearCritter()
	local critter=Critters.byId[critterId]
	local natural=CritterModel.measure(critter,mutationId)
	local mode=if reveal then "Reveal" else "Silhouette"
	local scale=Presentation.scale(critter,natural,mode,catchSize)
	local model=CritterModel.build(critter,mutationId,scale,not reveal)
	CollectionService:RemoveTag(model,"SwimCritter")
	model:SetAttribute("CinematicFish",true)
	model:SetAttribute("RarityPresentation",mode)
	local size=natural*scale
	local huge=reveal and math.max(size.X,size.Y,size.Z)>=24
	local lift=if huge then Layout.wallHeight+size.Y*0.61+0.08*size.Magnitude else math.max(0,size.Y*0.48-1.8)
	local center=at+Vector3.new(0,lift,0)
	local bank=if critter.shape=="ray" then math.rad(36) else 0
	local box,extents=Presentation.centerModel(model,center,center+Presentation.revealDirection,bank)
	local holder=Instance.new("Folder")
	holder.Name="Critter"
	model.Parent=holder
	local highlight=Instance.new("Highlight")
	highlight.FillColor=BLACK
	highlight.FillTransparency=0
	highlight.OutlineColor=WHITE
	highlight.OutlineTransparency=0
	highlight.DepthMode=Enum.HighlightDepthMode.Occluded
	highlight.Parent=model
	current,outline,focusPoint=holder,highlight,center
	local distance=CastCamera.frame(box,extents,reveal)
	local focus=depthOfField()
	focus.FocusDistance=distance
	focus.InFocusRadius=math.max(7,extents.Magnitude*0.52)
	holder.Parent=stage3d
	oddsLabel.Text=Roulette.oddsText(critter.rarity)
	if not reveal then Sfx.play("tick") end
	return model,box,extents
end

function Roulette.play(result, at: Vector3, onFinished: () -> ()): number
	Roulette.hide()
	local mine = token
	local winnerRarity = Rarities.byId[result.rarity]
	local duration = if result.scripted then Progression.Tutorial.rouletteTime else Progression.Fishing.rouletteTime + winnerRarity.rollTime
	Roulette.lastDuration = duration

	local folder = Instance.new("Folder")
	folder.Name = "Roulette"
	folder.Parent = workspace
	stage3d = folder
	local spot = Roulette.center(at)
	focusPoint = spot

	luckLabel.Text = if result.scripted then "STARTER GIFT!" else "LUCK " .. string.upper(BigNum.formatMultiplier(result.luck))
	luckHolder.Visible = true

	-- Everything but the critter goes soft.
	local dof = depthOfField()
	dof.FocusDistance = 19
	dof.InFocusRadius = 7
	dof.FarIntensity = 0
	dof.Enabled = true
	TweenService:Create(dof, TweenInfo.new(0.35), { FarIntensity = 0.55 }):Play()

	task.spawn(function()
		local elapsed = 0
		local previous: string? = nil
		local lineup=newLineup(result.biome,previous)
		local index=1
		while elapsed < duration do
			if index>#lineup then lineup=newLineup(result.biome,previous); index=1 end
			local critter=lineup[index]
			previous=critter.id
			index+=1
			show(critter.id,"Normal",spot,false)
			local gap = FIRST_GAP + (LAST_GAP - FIRST_GAP) * (elapsed / duration) ^ 2
			task.wait(gap)
			if token ~= mine then
				return
			end
			elapsed += gap
		end

		-- The catch: its colours fade in and the outline takes its rarity colour.
		local model,box,extents=show(result.critterId,result.mutation,spot,true,result.size)
		local viewer=workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or box.Position+Presentation.revealDirection
		RevealEffects.play(model.Parent,result.rarity,box.Position,extents,viewer)
		local color = rarityColor(result.rarity)
		if outline then
			local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(outline, info, { FillTransparency = 1, OutlineColor = color }):Play()
		end
		Sfx.play("reveal")
		task.wait(1.0)
		if token ~= mine then
			return
		end
		onFinished() -- the catch card comes up over the critter, which stays until hide()
	end)
	return duration
end

return Roulette
