--[[
	Toast notifications to one player or the whole server.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local NotifyService = {}

local notify: RemoteEvent

function NotifyService.send(player: Player, text: string, color: Color3?)
	notify:FireClient(player, text, color)
end

function NotifyService.broadcast(text: string, color: Color3?)
	notify:FireAllClients(text, color)
end

function NotifyService.init()
	notify = Remotes.get("Notify")
end

function NotifyService.start() end

return NotifyService
