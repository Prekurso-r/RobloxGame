--[[
	Client copy of the player's state, fed by the server.

	displayCash() interpolates between the server's once-per-second CashTick using the current
	income, so the cash counter climbs smoothly every frame.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local State = {
	data = nil :: any,
}

local changedEvent = Instance.new("BindableEvent")
State.changed = changedEvent.Event

local cashAt = 0
local incomeAt = 0
local tickClock = os.clock()

function State.displayCash(): number
	local dt = math.min(os.clock() - tickClock, 1.25)
	return cashAt + incomeAt * dt
end

-- Something in State.data changed locally (a punch added Strength): tell the listeners.
function State.touch()
	if State.data then
		changedEvent:Fire(State.data)
	end
end

function State.income(): number
	return incomeAt
end

function State.start()
	Remotes.get("StateUpdated").OnClientEvent:Connect(function(snapshot)
		State.data = snapshot
		cashAt = snapshot.cash
		incomeAt = snapshot.income
		tickClock = os.clock()
		changedEvent:Fire(snapshot)
	end)

	Remotes.get("CashTick").OnClientEvent:Connect(function(cash: number, income: number)
		cashAt = cash
		incomeAt = income
		tickClock = os.clock()
		if State.data then
			State.data.cash = cash
			State.data.income = income
		end
	end)
end

return State
