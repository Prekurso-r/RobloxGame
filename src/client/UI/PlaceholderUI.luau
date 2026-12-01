--[[
	PLACEHOLDER UI - functional only.

	The real UI style lives in the user's Obsidian vault and hasn't been applied yet. Everything
	here is intentionally plain (flat dark panels, one font) so it's easy to replace. Keep the
	public API below when restyling and the controllers won't need changes:

		UI.start()
		UI.notify(text, color?)
		UI.showWaiting(biteTime) / UI.hideWaiting() / UI.isFishing() / UI.resetFishing()
		UI.playRoulette(result, onFinished)
		UI.showResult(result, onDecision("keep" | "sell")) / UI.hideResult()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Biomes = require(Shared.Config.Biomes)
local Critters = require(Shared.Config.Critters)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local Upgrades = require(Shared.Config.Upgrades)
local Progression = require(Shared.Config.Progression)
local Economy = require(Shared.Economy)
local Roller = require(Shared.Roller)
local BigNum = require(Shared.BigNum)
local Remotes = require(Shared.Remotes)

local State = require(script.Parent.Parent.Controllers.State)

local UI = {}

-- Optional callbacks the tutorial sets: UI.hooks.resultShown(result)
UI.hooks = {} :: { resultShown: ((any) -> ())? }

local player = Players.LocalPlayer

local FONT = Enum.Font.FredokaOne
local PANEL = Color3.fromRGB(30, 30, 38)
local PANEL_2 = Color3.fromRGB(45, 45, 56)
local TEXT = Color3.fromRGB(240, 240, 240)
local MUTED = Color3.fromRGB(160, 160, 170)
local GREEN = Color3.fromRGB(110, 230, 120)

local gui: ScreenGui
local refs: { [string]: any } = {}
local fishingActive = false
local rng = Random.new()

-- Helpers ----------------------------------------------------------------------------------------

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local instance = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = props.Parent
	return instance
end

local function corner(radius: number?)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 6) })
end

local function text(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or TEXT
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	return make("TextLabel", props)
end

local function button(props: { [string]: any }, onClick: () -> ()): TextButton
	props.BackgroundColor3 = props.BackgroundColor3 or PANEL_2
	props.Font = FONT
	props.TextColor3 = props.TextColor3 or TEXT
	props.TextScaled = true
	props.AutoButtonColor = true
	local b = make("TextButton", props, { corner() })
	b.Activated:Connect(onClick)
	return b
end

local function rarityColor(rarityId: string): Color3
	if rarityId == "Secret" then
		return Color3.fromRGB(255, 255, 255)
	end
	return Rarities.byId[rarityId].color
end

local function critterTitle(critterId: string, mutationId: string): string
	local name = Critters.byId[critterId].name
	if mutationId ~= "Normal" then
		return mutationId .. " " .. name
	end
	return name
end

-- Notifications ----------------------------------------------------------------------------------

function UI.notify(message: string, color: Color3?)
	local holder = refs.notifications
	if not holder then
		return
	end
	local label = text({
		Size = UDim2.new(1, 0, 0, 28),
		Text = message,
		TextColor3 = color or TEXT,
		TextStrokeTransparency = 0.3,
		Parent = holder,
	})
	task.delay(4, function()
		local fade = TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		label:Destroy()
	end)
end

-- HUD --------------------------------------------------------------------------------------------

local function buildHud()
	refs.cash = text({
		Name = "Cash",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(420, 48),
		Text = "$0",
		TextColor3 = GREEN,
		TextStrokeTransparency = 0.2,
		Parent = gui,
	})
	refs.income = text({
		Name = "Income",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.fromOffset(300, 24),
		Text = "+$0/s",
		TextColor3 = TEXT,
		TextStrokeTransparency = 0.4,
		Parent = gui,
	})
	refs.event = text({
		Name = "Event",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 84),
		Size = UDim2.fromOffset(520, 26),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 220, 80),
		TextStrokeTransparency = 0.2,
		Parent = gui,
	})
	refs.stats = text({
		Name = "Stats",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.fromOffset(420, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		TextStrokeTransparency = 0.4,
		Parent = gui,
	})
	refs.notifications = make("Frame", {
		Name = "Notifications",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.fromOffset(560, 200),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	-- Waiting-for-bite bar.
	refs.waiting = make("Frame", {
		Name = "Waiting",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -70),
		Size = UDim2.fromOffset(280, 34),
		BackgroundColor3 = PANEL,
		Visible = false,
		Parent = gui,
	}, { corner() })
	refs.waitingFill = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(80, 160, 255),
		Parent = refs.waiting,
	}, { corner() })
	text({ Size = UDim2.fromScale(1, 1), Text = "Waiting for a bite...", ZIndex = 2, Parent = refs.waiting })
end

-- Panels -----------------------------------------------------------------------------------------

local panels: { [string]: Frame } = {}

local function panel(name: string, title: string): Frame
	local frame = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(460, 400),
		BackgroundColor3 = PANEL,
		Visible = false,
		Parent = gui,
	}, { corner(8) })
	text({ Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -70, 0, 34), Text = title, TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
	button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(34, 34), Text = "X", BackgroundColor3 = Color3.fromRGB(180, 60, 60), Parent = frame }, function()
		frame.Visible = false
	end)
	panels[name] = frame
	return frame
end

local function togglePanel(name: string)
	for other, frame in panels do
		frame.Visible = other == name and not frame.Visible
	end
end

local purchaseRemote: RemoteEvent

local function buildUpgradesPanel()
	local frame = panel("Upgrades", "Upgrades")
	local list = make("Frame", { Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 1, -64), BackgroundTransparency = 1, Parent = frame }, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	refs.upgradeRows = {}
	local function row(order: number, title: string, onBuy: () -> ())
		local r = make("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 70), BackgroundColor3 = PANEL_2, Parent = list }, { corner() })
		local name = text({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(0.62, -10, 0, 26), Text = title, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		local info = text({ Position = UDim2.fromOffset(10, 36), Size = UDim2.new(0.62, -10, 0, 24), Text = "", TextColor3 = MUTED, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		local buy = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.new(0.36, 0, 0, 46), BackgroundColor3 = Color3.fromRGB(60, 140, 70), Text = "Buy", Parent = r }, onBuy)
		return { name = name, info = info, buy = buy }
	end

	for i, upgrade in Upgrades.list do
		refs.upgradeRows[upgrade.id] = row(i, upgrade.name, function()
			purchaseRemote:FireServer("upgrade", upgrade.id)
		end)
	end
	refs.slotRow = row(#Upgrades.list + 1, "Aquarium Tank", function()
		purchaseRemote:FireServer("slot")
	end)
end

local function buildRebirthPanel()
	local frame = panel("Rebirth", "Rebirth")
	refs.rebirthInfo = text({
		Position = UDim2.fromOffset(16, 56),
		Size = UDim2.new(1, -32, 0, 220),
		TextScaled = false,
		TextSize = 20,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = frame,
	})
	refs.rebirthButton = button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.new(1, -32, 0, 56),
		BackgroundColor3 = Color3.fromRGB(200, 120, 40),
		Text = "Rebirth",
		Parent = frame,
	}, function()
		Remotes.get("RebirthRequest"):FireServer()
	end)
end

local function buildIndexPanel()
	local frame = panel("Index", "Index")
	frame.Size = UDim2.fromOffset(560, 440)
	refs.indexScroll = make("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 52),
		Size = UDim2.new(1, -24, 1, -64),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = frame,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

local function buildMenuButtons()
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(120, 3 * 48),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, name in { "Upgrades", "Rebirth", "Index" } do
		button({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 40), Text = name, Parent = bar }, function()
			togglePanel(name)
		end)
	end
end

-- Refresh from state -----------------------------------------------------------------------------

local function refreshUpgrades(data)
	for _, upgrade in Upgrades.list do
		local r = refs.upgradeRows[upgrade.id]
		local level = Economy.upgradeLevel(data, upgrade.id)
		if level >= upgrade.maxLevel then
			r.info.Text = ("Lv %d (MAX)  -  %s"):format(level, upgrade.description)
			r.buy.Text = "MAX"
		else
			r.info.Text = ("Lv %d  -  %s"):format(level, upgrade.description)
			r.buy.Text = BigNum.formatMoney(Economy.upgradeCost(upgrade.id, level))
		end
	end
	if data.slots >= Progression.Plot.maxSlots then
		refs.slotRow.info.Text = ("%d/%d tanks (MAX)"):format(data.slots, Progression.Plot.maxSlots)
		refs.slotRow.buy.Text = "MAX"
	else
		refs.slotRow.info.Text = ("%d/%d tanks  -  more critters, more $/s"):format(data.slots, Progression.Plot.maxSlots)
		refs.slotRow.buy.Text = BigNum.formatMoney(Economy.slotCost(data.slots))
	end
end

local function refreshRebirth(data)
	local cfg = Progression.Rebirth
	local nextMult = Economy.rebirthIncomeMultiplier(data.rebirths + 1)
	refs.rebirthInfo.Text = table.concat({
		("Rebirths: %d"):format(data.rebirths),
		("Current income multiplier: %s"):format(BigNum.formatMultiplier(Economy.rebirthIncomeMultiplier(data.rebirths))),
		"",
		("Next rebirth: %s income, +%s luck"):format(BigNum.formatMultiplier(nextMult), tostring(cfg.luckPerRebirth)),
		"",
		"Resets: cash, upgrades, critters",
		"Keeps: tanks, Index, unlocked biomes",
		"",
		"Rebirth cost grows with every rebirth and with your deepest biome.",
	}, "\n")
	refs.rebirthButton.Text = "Rebirth for " .. BigNum.formatMoney(data.rebirthCost)
end

local function refreshIndex(data)
	local scroll = refs.indexScroll
	for _, child in scroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for order, biome in Biomes.list do
		local found = 0
		local critters = Critters.listByBiome[biome.id]
		for _, critter in critters do
			if data.index[critter.id] then
				found += 1
			end
		end

		local section = make("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = PANEL_2, Parent = scroll }, {
			corner(),
			make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
			make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local complete = found == #critters
		text({
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = ("%s  %d/%d  -  Reward: +%s Luck, +%d%% income%s"):format(
				biome.name,
				found,
				#critters,
				tostring(biome.indexReward.luck),
				math.floor(biome.indexReward.income * 100 + 0.5),
				if complete then "  (CLAIMED)" else ""
			),
			TextColor3 = if complete then GREEN else TEXT,
			Parent = section,
		})

		local grid = make("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = section }, {
			make("UIGridLayout", { CellSize = UDim2.fromOffset(122, 54), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for i, critter in critters do
			local entry = data.index[critter.id]
			local cell = make("Frame", { LayoutOrder = i, BackgroundColor3 = PANEL, Parent = grid }, {
				corner(),
				make("UIStroke", { Color = rarityColor(critter.rarity), Thickness = 2 }),
			})
			text({ Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 0, 28), Text = if entry then critter.name else "???", TextColor3 = rarityColor(critter.rarity), Parent = cell })
			local mutationsFound = {}
			if entry then
				for _, mutation in Mutations.list do
					if mutation.id ~= "Normal" and entry[mutation.id] then
						table.insert(mutationsFound, string.sub(mutation.name, 1, 1))
					end
				end
			end
			text({ Position = UDim2.fromOffset(4, 30), Size = UDim2.new(1, -8, 0, 20), Text = table.concat(mutationsFound, " "), TextColor3 = Color3.fromRGB(255, 220, 120), Parent = cell })
		end
	end
end

local function onState(data)
	refs.income.Text = "+" .. BigNum.formatRate(data.income)
	refs.stats.Text = ("Luck %s  |  Mutation %s  |  Bite %.1fs  |  Tanks %d/%d"):format(
		BigNum.formatMultiplier(data.luck),
		BigNum.formatMultiplier(data.mutationLuck),
		data.biteTime,
		data.critterCount,
		data.slots
	)
	refreshUpgrades(data)
	refreshRebirth(data)
	refreshIndex(data)
end

-- Fishing: waiting bar ---------------------------------------------------------------------------

local waitTween: Tween?

function UI.showWaiting(biteTime: number)
	fishingActive = true
	refs.waiting.Visible = true
	refs.waitingFill.Size = UDim2.fromScale(0, 1)
	if waitTween then
		waitTween:Cancel()
	end
	waitTween = TweenService:Create(refs.waitingFill, TweenInfo.new(biteTime, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
	waitTween:Play()
end

function UI.hideWaiting()
	refs.waiting.Visible = false
	if waitTween then
		waitTween:Cancel()
		waitTween = nil
	end
end

function UI.isFishing(): boolean
	return fishingActive
end

-- Fishing: roulette ------------------------------------------------------------------------------

local CARD_W, CARD_GAP, CARD_COUNT, WINNER_INDEX = 130, 8, 48, 41

local function buildRoulette()
	refs.roulette = make("Frame", {
		Name = "Roulette",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(720, 150),
		BackgroundColor3 = PANEL,
		ClipsDescendants = true,
		Visible = false,
		Parent = gui,
	}, { corner(8) })
	refs.rouletteStrip = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(CARD_COUNT * (CARD_W + CARD_GAP), 130), Position = UDim2.fromOffset(0, 10), Parent = refs.roulette })
	refs.roulettePointer = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(0, 4, 1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 230, 80),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = refs.roulette,
	})
	refs.rouletteLuck = text({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.fromOffset(400, 26),
		Text = "",
		TextStrokeTransparency = 0.3,
		Parent = refs.roulette,
	})
end

local function card(parent: Instance, index: number, critterId: string, mutationId: string)
	local critter = Critters.byId[critterId]
	local rarity = Rarities.byId[critter.rarity]
	local frame = make("Frame", {
		Position = UDim2.fromOffset((index - 1) * (CARD_W + CARD_GAP), 0),
		Size = UDim2.fromOffset(CARD_W, 130),
		BackgroundColor3 = if rarity.id == "Secret" then Color3.fromRGB(10, 10, 10) else rarity.color:Lerp(PANEL, 0.55),
		Parent = parent,
	}, {
		corner(),
		make("UIStroke", { Color = rarityColor(rarity.id), Thickness = 3 }),
	})
	text({ Position = UDim2.fromOffset(6, 8), Size = UDim2.new(1, -12, 0, 52), Text = critterTitle(critterId, mutationId), TextWrapped = true, Parent = frame })
	text({ Position = UDim2.fromOffset(6, 66), Size = UDim2.new(1, -12, 0, 24), Text = rarity.name, TextColor3 = rarityColor(rarity.id), TextStrokeTransparency = 0.4, Parent = frame })
	text({ Position = UDim2.fromOffset(6, 96), Size = UDim2.new(1, -12, 0, 22), Text = BigNum.formatOdds(rarity.oneIn), TextColor3 = MUTED, Parent = frame })
	return frame
end

function UI.playRoulette(result, onFinished: () -> ())
	local strip = refs.rouletteStrip
	strip:ClearAllChildren()
	refs.roulette.Visible = true
	refs.rouletteLuck.Text = if result.scripted then "Starter Gift!" else "Luck " .. BigNum.formatMultiplier(result.luck)

	-- Filler cards rolled with the same luck formula, so the strip "feels" like the real odds.
	local winnerRarity = Rarities.byId[result.rarity]
	for i = 1, CARD_COUNT do
		if i == WINNER_INDEX then
			card(strip, i, result.critterId, result.mutation)
		else
			local rarity = Roller.pick(Rarities.rarestFirst, result.luck, rng)
			-- Near miss: sometimes put something rarer right next to the winner.
			if (i == WINNER_INDEX - 1 or i == WINNER_INDEX + 1) and rng:NextNumber() < 0.35 then
				local better = Rarities.list[math.min(#Rarities.list, winnerRarity.order + rng:NextInteger(1, 2))]
				rarity = better
			end
			local critter = Critters.pick(result.biome, rarity.id, rng)
			card(strip, i, critter.id, "Normal")
		end
	end

	local viewW = refs.roulette.AbsoluteSize.X
	if viewW <= 0 then
		viewW = 720
	end
	local jitter = rng:NextNumber(-CARD_W * 0.4, CARD_W * 0.4)
	local finalX = -((WINNER_INDEX - 1) * (CARD_W + CARD_GAP) + CARD_W / 2 - viewW / 2 + jitter)
	strip.Position = UDim2.fromOffset(0, 10)

	local duration = if result.scripted then Progression.Tutorial.rouletteTime else 4 + winnerRarity.rollTime
	refs.spinDuration = duration
	local spin = TweenService:Create(strip, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(finalX, 10) })

	-- Pulse the pointer each time a card passes it.
	local lastIndex = -1
	local pulse = RunService.RenderStepped:Connect(function()
		local center = -strip.Position.X.Offset + viewW / 2
		local index = math.floor(center / (CARD_W + CARD_GAP))
		if index ~= lastIndex then
			lastIndex = index
			refs.roulettePointer.Size = UDim2.new(0, 10, 1, 0)
			TweenService:Create(refs.roulettePointer, TweenInfo.new(0.08), { Size = UDim2.new(0, 4, 1, 0) }):Play()
		end
	end)

	spin.Completed:Connect(function()
		pulse:Disconnect()
		task.wait(0.6)
		refs.roulette.Visible = false
		onFinished()
	end)
	spin:Play()
end

-- Fishing: result --------------------------------------------------------------------------------

local function buildResult()
	local frame = make("Frame", {
		Name = "Result",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(380, 270),
		BackgroundColor3 = PANEL,
		Visible = false,
		Parent = gui,
	}, { corner(8) })
	refs.result = frame
	refs.resultStroke = make("UIStroke", { Thickness = 3, Parent = frame })
	refs.resultNew = text({ Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 22), Text = "", TextColor3 = Color3.fromRGB(255, 220, 80), Parent = frame })
	refs.resultName = text({ Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -24, 0, 40), Text = "", Parent = frame })
	refs.resultRarity = text({ Position = UDim2.fromOffset(12, 74), Size = UDim2.new(1, -24, 0, 26), Text = "", Parent = frame })
	refs.resultDetails = text({ Position = UDim2.fromOffset(12, 104), Size = UDim2.new(1, -24, 0, 24), Text = "", TextColor3 = MUTED, Parent = frame })
	refs.resultIncome = text({ Position = UDim2.fromOffset(12, 130), Size = UDim2.new(1, -24, 0, 30), Text = "", TextColor3 = GREEN, Parent = frame })
	refs.resultKeep = button({ Position = UDim2.new(0, 12, 1, -84), Size = UDim2.new(0.5, -18, 0, 52), BackgroundColor3 = Color3.fromRGB(60, 140, 70), Text = "Keep", Parent = frame }, function()
		if refs.onDecision then
			refs.onDecision("keep")
			refs.onDecision = nil
		end
	end)
	refs.resultSell = button({ Position = UDim2.new(0.5, 6, 1, -84), Size = UDim2.new(0.5, -18, 0, 52), BackgroundColor3 = Color3.fromRGB(170, 120, 40), Text = "Sell", Parent = frame }, function()
		if refs.onDecision then
			refs.onDecision("sell")
			refs.onDecision = nil
		end
	end)
	refs.resultTimer = text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -8), Size = UDim2.new(1, -24, 0, 20), Text = "", TextColor3 = MUTED, Parent = frame })
end

local resultDeadline = 0

function UI.showResult(result, onDecision: (string) -> ())
	local critter = Critters.byId[result.critterId]
	local rarity = Rarities.byId[critter.rarity]
	local mutation = Mutations.byId[result.mutation]

	refs.resultStroke.Color = rarityColor(rarity.id)
	refs.resultNew.Text = if result.scripted then "STARTER GIFT!" elseif result.isNewCritter then "NEW CRITTER!" elseif result.isNewMutation then "NEW MUTATION!" else ""
	refs.resultName.Text = critterTitle(result.critterId, result.mutation)
	refs.resultRarity.Text = rarity.name .. "  (" .. BigNum.formatOdds(rarity.oneIn) .. ")"
	refs.resultRarity.TextColor3 = rarityColor(rarity.id)
	refs.resultDetails.Text = ("Size x%.2f  |  %s %s"):format(result.size, mutation.name, BigNum.formatMultiplier(mutation.multiplier))
	refs.resultIncome.Text = BigNum.formatRate(result.income)
	refs.resultSell.Text = "Sell " .. BigNum.formatMoney(result.sellValue)
	if result.plotFull then
		refs.resultKeep.Text = if result.beatsWeakest then "Keep (replace weakest)" else "Keep (full: auto-sell)"
	else
		refs.resultKeep.Text = "Keep"
	end

	refs.onDecision = onDecision
	-- The server auto-keeps after its timeout; the roulette already used part of it.
	resultDeadline = os.clock() + math.max(1, result.timeout - ((refs.spinDuration or 4) + 1))
	refs.result.Visible = true
	if UI.hooks.resultShown then
		UI.hooks.resultShown(result)
	end
end

-- Pulses a bright outline on the Keep button (used by the tutorial).
local keepPulse: Tween?
function UI.setKeepHighlight(on: boolean)
	local keep = refs.resultKeep
	if not keep then
		return
	end
	local stroke = keep:FindFirstChild("TutorialStroke")
	if keepPulse then
		keepPulse:Cancel()
		keepPulse = nil
	end
	if not on then
		if stroke then
			stroke:Destroy()
		end
		return
	end
	if not stroke then
		stroke = make("UIStroke", { Name = "TutorialStroke", Color = Color3.fromRGB(255, 240, 120), Thickness = 3, Parent = keep })
	end
	keepPulse = TweenService:Create(stroke, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 7 })
	keepPulse:Play()
end

function UI.hideResult()
	UI.setKeepHighlight(false)
	refs.result.Visible = false
	refs.onDecision = nil
	fishingActive = false
end

function UI.resetFishing()
	UI.hideWaiting()
	if refs.roulette then
		refs.roulette.Visible = false
	end
	if refs.result then
		refs.result.Visible = false
	end
	refs.onDecision = nil
	fishingActive = false
end

-- Start ------------------------------------------------------------------------------------------

local function formatCountdown(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

function UI.start()
	purchaseRemote = Remotes.get("PurchaseRequest")

	gui = make("ScreenGui", {
		Name = "PlaceholderUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	buildHud()
	buildMenuButtons()
	buildUpgradesPanel()
	buildRebirthPanel()
	buildIndexPanel()
	buildRoulette()
	buildResult()

	State.changed:Connect(onState)
	if State.data then
		onState(State.data)
	end
	Remotes.get("Notify").OnClientEvent:Connect(UI.notify)

	RunService.RenderStepped:Connect(function()
		refs.cash.Text = BigNum.formatMoney(State.displayCash())

		local eventName = ReplicatedStorage:GetAttribute("LuckEventName")
		if eventName and eventName ~= "" then
			local remaining = (ReplicatedStorage:GetAttribute("LuckEventEnds") or 0) - workspace:GetServerTimeNow()
			refs.event.Text = ("%s - %s - %s"):format(eventName, ReplicatedStorage:GetAttribute("LuckEventDescription") or "", formatCountdown(remaining))
		else
			refs.event.Text = ""
		end

		if refs.result.Visible then
			refs.resultTimer.Text = ("Auto-keep in %ds"):format(math.max(0, math.ceil(resultDeadline - os.clock())))
		end
	end)
end

return UI
