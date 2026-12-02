--!strict
--[[
	Every image id the UI uses, in one place. All of them are from Sonofeven's Simulator Icon Pack (the
	same pack as the user's other games) and were verified rendering there; they are copied from the
	vault (Kid-Friendly UI kit) and the TOPPLE registry, never typed from memory, because a made-up id
	fails silently. An icon the game still needs is an EMPTY string with a comment saying what it
	should show; Chunk draws nothing for it.
]]

local Icons = {
	-- Textures the kit itself uses
	STUDS = "rbxassetid://92521981645530", -- 4x4 grid of studs, white on transparent
	SUNBURST = "rbxassetid://84880292033466", -- white rays from the centre
	ALERT = "rbxassetid://15402956142", -- red "!" (something new, on a tile's corner)

	-- Menu tiles and rows
	UPGRADE = "rbxassetid://17368045028", -- green double arrow up (Upgrades tile)
	BOOK = "rbxassetid://127110909372919", -- blue book (Index)
	REBIRTH = "rbxassetid://17368214873", -- rebirth arrows
	STRENGTH = "rbxassetid://15403007921", -- flexed arm (Strength upgrade and HUD counter)
	SPEED = "rbxassetid://17368052918", -- red sneaker (Reel Speed)
	-- Luck: the pack's green four-leaf clover, Luck/NormalLuck (user, 2026-12-02: "Use the green clover for
	-- the luck icon"). Read from a free copy of the pack (99132331163527; the original model no longer loads)
	-- and checked on screen.
	LUCK = "rbxassetid://17368084270",
	LUCKY = "rbxassetid://17368109454", -- rainbow "?" cube (no longer used for luck)
	EXPAND = "rbxassetid://17368183719", -- arrows pointing outward (Rod Power: bigger catches)
	HOME = "rbxassetid://15403180857", -- red-roofed house (aquarium tanks)
	BAG = "rbxassetid://15402958715", -- brown backpack, pack Menus/Inventory (the Bag button and window)
	CASH = "rbxassetid://15402858705", -- stack of cash
	HOURGLASS = "rbxassetid://15937828418", -- hourglass (next luck event)
	QUESTION = "rbxassetid://15403140844", -- red question mark (undiscovered)
	CHECK = "rbxassetid://17368190066", -- green tick
	LOCK = "rbxassetid://17368080973",
	CLICK = "rbxassetid://17260727409", -- cursor with a burst (hold to cast)
}

return Icons
