--[[
	Formatting for very large numbers.

	All values are plain Luau numbers (doubles). A double covers up to ~1.8e308, so the game can
	reach centillion (1e303) territory without a custom bignum type; precision loss at those scales
	doesn't matter for an incremental game. If progression ever needs more, swap to a
	mantissa/exponent type behind this module.

	format(1234)        -> "1.23K"
	format(4.5e21)      -> "4.5Sx"   (sextillion)
	formatOdds(25000)   -> "1 in 25K"
]]

local BigNum = {}

local SMALL = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No" }
local UNITS = { "", "U", "D", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No" }
local TENS = { "Dc", "Vg", "Tg", "Qag", "Qig", "Sxg", "Spg", "Ocg", "Nog" }

-- Suffix for 1000^n (n = 0 is no suffix).
local function suffixFor(n: number): string?
	if n < #SMALL then
		return SMALL[n + 1]
	end
	local m = n - 1 -- 1000^11 (decillion) -> m = 10
	local tensIndex = m // 10
	local unitIndex = m % 10
	if tensIndex <= #TENS then
		return UNITS[unitIndex + 1] .. TENS[tensIndex]
	elseif n == 101 then
		return "Ce" -- centillion, 1e303
	end
	return nil
end

local function trimZeros(s: string): string
	if string.find(s, "%.") then
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
	end
	return s
end

function BigNum.format(value: number, decimals: number?): string
	local places = decimals or 2
	if value ~= value then
		return "NaN"
	end
	if value == math.huge then
		return "inf"
	elseif value == -math.huge then
		return "-inf"
	end

	local sign = ""
	if value < 0 then
		sign = "-"
		value = -value
	end

	if value < 1000 then
		if value >= 100 or value == math.floor(value) then
			return sign .. tostring(math.floor(value))
		end
		return sign .. trimZeros(string.format("%." .. places .. "f", value))
	end

	local n = math.floor(math.log10(value) / 3)
	local mantissa = value / 1000 ^ n
	-- Rounding can push 999.995 up to "1000.00": move to the next suffix instead.
	if tonumber(string.format("%." .. places .. "f", mantissa)) >= 1000 then
		n += 1
		mantissa = value / 1000 ^ n
	end

	local suffix = suffixFor(n)
	if not suffix then
		return sign .. trimZeros(string.format("%." .. places .. "e", value))
	end
	return sign .. trimZeros(string.format("%." .. places .. "f", mantissa)) .. suffix
end

function BigNum.formatMoney(value: number): string
	return "$" .. BigNum.format(value)
end

function BigNum.formatRate(value: number): string
	return "$" .. BigNum.format(value) .. "/s"
end

function BigNum.formatOdds(oneIn: number): string
	return "1 in " .. BigNum.format(math.max(1, oneIn), 1)
end

function BigNum.formatMultiplier(value: number): string
	return "x" .. BigNum.format(value, 2)
end

return BigNum
