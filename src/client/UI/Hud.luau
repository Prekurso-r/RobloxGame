--[[
	The always-on HUD, built like the user's two reference screenshots (2026-12-02): no dock. The few
	buttons are split across the screen edges as big square tiles, the counters sit bottom-left with
	no plate, the event banner is top-centre, and Roblox's own hotbar and top bar are left alone.

	  Left, middle     Upgrades and Index (the Index tile shows how many critters are found)
	  Right, middle    Rebirth (a red "!" while you can afford one)
	  Bottom-left      Luck (the green clover), Strength (the flexed arm) and cash, each an icon and a
	                   big number on a soft shadow, and the income per second under the cash
	  Top-centre       the luck event: its name, a timer pill and what it does; between events it
	                   counts down to the next one

	Everything is authored at 1080p and fitted with one UIScale per cluster (Layer.cluster).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Critters = require(Shared.Config.Critters)
local BigNum = require(Shared.BigNum)
local Economy = require(Shared.Economy)
local Icons = require(Shared.Icons)

local State = require(script.Parent.Parent.Controllers.State)
local Chunk = require(script.Parent.Chunk)
local Layer = require(script.Parent.Layer)

local Hud = {}

local WHITE = Color3.new(1, 1, 1)

---------------------------------------------------------------------------------------------
-- Tiles
---------------------------------------------------------------------------------------------

local TILE = 112 -- the references' tiles are about 110 px
local TILE_GAP = 44 -- room for the name across each tile's bottom edge and the next tile's badge

local function tile(parent: Instance, name: string, label: string, theme: string, image: string, position: UDim2, onClick: () -> ()): Chunk.Tile
	local made = Chunk.tile(parent, {
		name = name,
		label = label,
		theme = theme,
		size = TILE,
		position = position,
		onClick = onClick,
	})
	Chunk.image(made.art, image, math.floor(TILE * 0.82))
	return made
end

---------------------------------------------------------------------------------------------
-- Counters
---------------------------------------------------------------------------------------------

local CHIP_W, CHIP_H, CHIP_GAP = 380, 70, 8
local ICON_SPACE = 88

local function counter(parent: Instance, name: string, row: number, image: string, color: Color3): TextLabel
	local root = Chunk.frame(parent, name, UDim2.fromOffset(CHIP_W, CHIP_H), UDim2.fromOffset(8, row * (CHIP_H + CHIP_GAP)), Vector2.zero)
	-- A soft dark copy of the icon under it, as in the user's counter reference.
	local shadow = Chunk.image(root, image, 74, UDim2.fromOffset(44 + 4, CHIP_H / 2 + 5))
	shadow.ImageColor3 = Color3.new(0, 0, 0)
	shadow.ImageTransparency = 0.6
	Chunk.image(root, image, 74, UDim2.fromOffset(44, CHIP_H / 2))
	return Chunk.label(root, "0", {
		name = "Value",
		size = 52,
		stroke = 6,
		color = color,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(ICON_SPACE, 0),
		boxSize = UDim2.new(1, -ICON_SPACE, 1, 0),
	})
end

---------------------------------------------------------------------------------------------
-- Event banner
---------------------------------------------------------------------------------------------

local BANNER_ICON = 88
local PILL_W, PILL_H = 130, 42

local function countdown(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function measure(text: string, size: number): number
	if text == "" then
		return 0
	end
	return TextService:GetTextSize(text, size, Chunk.FONT, Vector2.new(2000, 200)).X
end

-- What the banner says right now: the running event, or the countdown to the next one.
local function bannerText(): (string, string, string)
	local now = workspace:GetServerTimeNow()
	local name = ReplicatedStorage:GetAttribute("LuckEventName")
	if typeof(name) == "string" and name ~= "" then
		local ends = ReplicatedStorage:GetAttribute("LuckEventEnds")
		local description = ReplicatedStorage:GetAttribute("LuckEventDescription")
		return string.upper(name), countdown((if typeof(ends) == "number" then ends else 0) - now), if typeof(description) == "string" then description else ""
	end
	local nextAt = ReplicatedStorage:GetAttribute("LuckEventNext")
	if typeof(nextAt) == "number" and nextAt > 0 then
		return "NEXT LUCK EVENT", countdown(nextAt - now), ""
	end
	return "", "", ""
end

function Hud.build(gui: ScreenGui, menus: { toggle: (string) -> () })
	-- Left: Upgrades over Index.
	local left = Layer.cluster(gui, "Left", UDim2.fromOffset(TILE + 12, TILE * 2 + TILE_GAP + 24), UDim2.new(0, 14, 0.5, 0), Vector2.new(0, 0.5))
	tile(left, "Upgrades", "Upgrades", "tileOrange", Icons.UPGRADE, UDim2.fromOffset(0, 0), function()
		menus.toggle("upgrades")
	end)
	local index = tile(left, "Index", "Index", "tileBlue", Icons.BOOK, UDim2.fromOffset(0, TILE + TILE_GAP), function()
		menus.toggle("index")
	end)

	-- Right: Rebirth.
	local right = Layer.cluster(gui, "Right", UDim2.fromOffset(TILE + 12, TILE + 24), UDim2.new(1, -2, 0.5, 0), Vector2.new(1, 0.5))
	local rebirth = tile(right, "Rebirth", "Rebirth", "tilePurple", Icons.REBIRTH, UDim2.fromOffset(0, 0), function()
		menus.toggle("rebirth")
	end)

	-- Bottom-left: luck, Strength and cash on a soft shadow, income under the cash.
	local rows = 3
	local stack = CHIP_H * rows + CHIP_GAP * (rows - 1)
	local stats = Layer.cluster(gui, "Stats", UDim2.fromOffset(CHIP_W + 20, stack + 44), UDim2.new(0, 14, 1, -14), Vector2.new(0, 1))
	Chunk.shadow(stats, UDim2.fromOffset(540, stack + 34), UDim2.fromOffset(-60, -14))
	local luckValue = counter(stats, "Luck", 0, Icons.LUCK, WHITE)
	local strengthValue = counter(stats, "Strength", 1, Icons.STRENGTH, Color3.fromRGB(255, 214, 90))
	local cashValue = counter(stats, "Cash", 2, Icons.CASH, Chunk.TEXT_GREEN)
	local incomeValue = Chunk.label(stats, "+$0/s", {
		name = "Income",
		size = 30,
		stroke = 4,
		color = Color3.fromRGB(150, 255, 120),
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(8 + ICON_SPACE, stack + 6),
		boxSize = UDim2.fromOffset(260, 38),
	})

	-- Top-centre: the luck event.
	local banner = Layer.cluster(gui, "Event", UDim2.fromOffset(1100, 104), UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0))
	local content = Chunk.frame(banner, "Content", UDim2.fromOffset(600, BANNER_ICON), UDim2.fromScale(0.5, 0), Vector2.new(0.5, 0))
	local iconBox = Chunk.frame(content, "Icon", UDim2.fromOffset(BANNER_ICON, BANNER_ICON))
	Chunk.plate(iconBox, Chunk.Themes.dark, 0, 4, { studs = 0.8 })
	Chunk.image(iconBox, Icons.LUCK, 66)
	local title = Chunk.label(content, "", {
		name = "Title",
		size = 38,
		stroke = 5,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(BANNER_ICON + 16, 2),
		boxSize = UDim2.fromOffset(700, 46),
	})
	local pill = Chunk.frame(content, "Pill", UDim2.fromOffset(PILL_W, PILL_H), UDim2.fromOffset(0, 4))
	pill.BackgroundColor3 = Color3.fromRGB(22, 24, 36)
	pill.BackgroundTransparency = 0
	Chunk.stroke(pill, 3)
	local timer = Chunk.label(pill, "", { name = "Timer", size = 32, stroke = 0, color = Chunk.TEXT_YELLOW })
	local subtitle = Chunk.label(content, "", {
		name = "Subtitle",
		size = 28,
		stroke = 4,
		align = Enum.TextXAlignment.Left,
		position = UDim2.fromOffset(BANNER_ICON + 16, 54),
		boxSize = UDim2.fromOffset(900, 34),
	})

	local shownTitle, shownSubtitle = nil, nil
	local function layoutBanner(_titleText: string, subtitleText: string)
		-- The rendered width (Montserrat and its outline run wider than a GothamBlack estimate).
		local titleWidth = math.max(title.TextBounds.X, measure(_titleText, 38)) + 6
		pill.Position = UDim2.fromOffset(BANNER_ICON + 16 + titleWidth + 18, 4)
		local textWidth = math.max(titleWidth + 18 + PILL_W, measure(subtitleText, 28))
		content.Size = UDim2.fromOffset(BANNER_ICON + 16 + textWidth, BANNER_ICON)
	end

	-- Badges and alerts follow the player's state.
	local totalCritters = #Critters.list
	local function showStrength(data)
		strengthValue.Text = BigNum.format(Economy.upgradeLevel(data, "Strength"))
	end
	State.changed:Connect(function(data)
		luckValue.Text = BigNum.formatMultiplier(data.luck)
		showStrength(data)
		local found = 0
		for _ in data.index do
			found += 1
		end
		index.setBadge(("%d/%d"):format(found, totalCritters), WHITE)
	end)
	if State.data then
		luckValue.Text = BigNum.formatMultiplier(State.data.luck)
		showStrength(State.data)
	end

	local alertOn = false
	RunService.Heartbeat:Connect(function()
		local cash = State.displayCash()
		cashValue.Text = BigNum.formatMoney(cash)
		incomeValue.Text = "+" .. BigNum.formatRate(State.income())

		local data = State.data
		local ready = data ~= nil and cash >= data.rebirthCost
		if ready ~= alertOn then
			alertOn = ready
			rebirth.setAlert(ready)
		end

		local titleText, timerText, subtitleText = bannerText()
		banner.Visible = titleText ~= ""
		if titleText ~= shownTitle or subtitleText ~= shownSubtitle then
			shownTitle, shownSubtitle = titleText, subtitleText
			title.Text = titleText
			subtitle.Text = subtitleText
			layoutBanner(titleText, subtitleText)
		end
		timer.Text = timerText
		-- TextBounds settles a frame after the text changes: keep the pill clear of the title.
		layoutBanner(titleText, subtitleText)
	end)
end

return Hud
