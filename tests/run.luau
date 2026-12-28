--!strict
-- Unit test untuk modul murni. Jalankan: luau tests/run.luau
local FormatNumber = require("../src/shared/Modules/FormatNumber")
local Loader = require("../src/shared/Modules/Loader")
local Utility = require("../src/shared/Modules/Utility")

local passed = 0

local function check(label: string, actual: unknown, expected: unknown)
	assert(actual == expected, `{label}: dapat {actual}, seharusnya {expected}`)
	passed += 1
end

local abbreviations: { { any } } = {
	{ 0, "0" },
	{ -0.001, "0" },
	{ 0.29, "0.29" },
	{ 12.5, "12.5" },
	{ 999, "999" },
	{ 1000, "1K" },
	{ 1150, "1.15K" },
	{ 1500, "1.5K" },
	{ 999999, "999.99K" },
	{ 1000000, "1M" },
	{ -2345678, "-2.34M" },
	{ 1e9, "1B" },
	{ 1e12, "1T" },
	{ 1e15, "1Qa" },
	{ 1e18, "1Qi" },
	{ 1e21, "1Sx" },
}
for _, case in abbreviations do
	check(`abbreviate({case[1]})`, FormatNumber.abbreviate(case[1]), case[2])
end

check("withCommas(0)", FormatNumber.withCommas(0), "0")
check("withCommas(999)", FormatNumber.withCommas(999), "999")
check("withCommas(1000)", FormatNumber.withCommas(1000), "1,000")
check("withCommas(1234567.9)", FormatNumber.withCommas(1234567.9), "1,234,567")
check("withCommas(-100000)", FormatNumber.withCommas(-100000), "-100,000")
check("abbreviate(NaN) ditolak", (pcall(FormatNumber.abbreviate, 0 / 0)), false)
check("withCommas(inf) ditolak", (pcall(FormatNumber.withCommas, math.huge)), false)

local source: any = { nested = { value = 1 } }
source.self = source
local copy = Utility.deepCopy(source)
check("deepCopy tabel baru", copy.nested ~= source.nested, true)
check("deepCopy nilai", copy.nested.value, 1)
check("deepCopy melingkar", copy.self, copy)

local frozen = Utility.deepFreeze(table.freeze({ child = { 1 } }))
check("deepFreeze anak", table.isfrozen(frozen.child), true)

local data = Utility.reconcile({ coins = 5, settings = {} }, { coins = 0, settings = { music = true } })
check("reconcile tidak menimpa", data.coins, 5)
check("reconcile mengisi", data.settings.music, true)

local order: { string } = {}
local function record(name: string)
	return {
		name = name,
		module = {
			Init = function(_self: any)
				table.insert(order, name .. ".Init")
			end,
			Start = function(_self: any)
				table.insert(order, name .. ".Start")
			end,
		},
	}
end
local function spawnNow(callback: any, ...: any)
	callback(...)
end
Loader.run({ record("A"), record("B") }, spawnNow)
check("urutan Loader", table.concat(order, " "), "A.Init B.Init A.Start B.Start")

local yielding = {
	name = "Y",
	module = {
		Init = function(_self: any)
			coroutine.yield()
		end,
	},
}
check("Init yang yield ditolak", (pcall(Loader.run, { yielding }, spawnNow)), false)

print(`{passed} test lulus`)
