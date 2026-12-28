--!strict
-- Format angka untuk tampilan UI. Tidak bergantung pada API Roblox.
-- Angka selalu dipotong (bukan dibulatkan), agar saldo tidak tampak lebih besar.

local FormatNumber = {}

-- Urutan: 10^3, 10^6, ... 10^21.
local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx" }

local function assertFinite(value: number)
	-- value ~= value hanya benar untuk NaN.
	assert(value == value and math.abs(value) ~= math.huge, "FormatNumber: angka harus finite")
end

-- Maksimal dua desimal, tanpa nol di belakang.
local function trimDecimals(hundredths: number): string
	local text = string.format("%.2f", hundredths / 100)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

-- 1500 -> "1.5K", -2345678 -> "-2.34M"
function FormatNumber.abbreviate(value: number): string
	assertFinite(value)
	local absolute = math.abs(value)

	local tier = 0
	while tier < #SUFFIXES and absolute >= 1000 ^ (tier + 1) do
		tier += 1
	end

	local hundredths: number
	if tier == 0 then
		-- Epsilon menutup galat floating point, mis. 0.29 * 100 = 28.999999999999996.
		hundredths = math.floor(absolute * 100 + 1e-9)
	else
		-- Membagi dengan (satuan / 100) menghindari galat pada kasus seperti 1150.
		hundredths = math.floor(absolute / (1000 ^ tier / 100))
	end

	local sign = if value < 0 and hundredths > 0 then "-" else ""
	local suffix = if tier == 0 then "" else SUFFIXES[tier]
	return sign .. trimDecimals(hundredths) .. suffix
end

-- 1234567 -> "1,234,567". Bagian desimal dibuang.
function FormatNumber.withCommas(value: number): string
	assertFinite(value)
	local whole = math.floor(math.abs(value))
	local digits = string.format("%.0f", whole)

	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	grouped = (string.gsub(grouped, "^,", ""))

	local sign = if value < 0 and whole > 0 then "-" else ""
	return sign .. grouped
end

return table.freeze(FormatNumber)
