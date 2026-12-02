--[[
	Server entry point. Every service exposes init(services) and start():
	all inits run first (so services can reference each other), then all starts.
]]

local Services = script:WaitForChild("Services")

local ORDER = {
	"NotifyService",
	"DataService",
	"LuckEventService",
	"EconomyService",
	"WorldService",
	"PlotService",
	"ActionService",
	"PunchService",
	"InventoryService",
	"IndexService",
	"ShopService",
	"FishingService",
	"DockService",
	"RebirthService",
	"TutorialService",
}

local services = {}
for _, name in ORDER do
	services[name] = require(Services:WaitForChild(name))
end

for _, name in ORDER do
	services[name].init(services)
end
for _, name in ORDER do
	services[name].start()
end

print("[CastACritter] Server started")
