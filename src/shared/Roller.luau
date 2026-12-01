--[[
	The luck roll used for rarities and mutations.

	Tiers are checked rarest-first. A tier with base odds "1 in N" hits with chance
	min(1, luck / N). The first tier that hits wins; the last (most common) tier is the fallback.
	So luck 2 makes everything twice as likely, and high luck eventually pushes the common tiers out
	entirely - the same feel as popular RNG games.
]]

local Roller = {}

export type Tier = { oneIn: number }

function Roller.pick<T>(rarestFirst: { T & Tier }, luck: number, rng: Random): T & Tier
	for _, tier in rarestFirst do
		if tier.oneIn <= 1 then
			return tier
		end
		if rng:NextNumber() < luck / tier.oneIn then
			return tier
		end
	end
	return rarestFirst[#rarestFirst]
end

-- Effective odds of a tier at a given luck, ignoring the rarer tiers checked first.
-- Used for "1 in N" displays.
function Roller.effectiveOneIn(oneIn: number, luck: number): number
	return math.max(1, oneIn / math.max(luck, 1e-9))
end

return Roller
