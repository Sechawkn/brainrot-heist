--!strict
-- Unit test data dan sesi pemain. Jalankan: luau tests/phase2.luau
local GameConfig = require("../src/shared/Config/GameConfig")
local Utility = require("../src/shared/Modules/Utility")
local MemoryStore = require("../src/server/Data/MemoryStore")
local Migrations = require("../src/server/Data/Migrations")
local Schema = require("../src/server/Data/PlayerDataSchema")
local ProfileStore = require("../src/server/Data/ProfileStore")
local SessionManager = require("../src/server/Data/SessionManager")

local passed = 0

local function check(label: string, actual: unknown, expected: unknown)
	assert(actual == expected, `{label}: dapat {actual}, seharusnya {expected}`)
	passed += 1
end

local KEY = "player_1"
local clock = 1000

-- Store memori yang bisa dibuat gagal atau menunggu.
local function newWorld()
	local memory = MemoryStore.new(Utility.deepCopy)
	local world = {
		records = memory.records,
		failures = 0,
		failAfterWrite = 0,
		block = false,
		calls = 0,
	}

	local store = {}
	function store.UpdateAsync(_self: any, key: string, transform: (any) -> any): any
		world.calls += 1
		if world.block then
			coroutine.yield()
		end
		if world.failures > 0 then
			world.failures -= 1
			error("gangguan DataStore")
		end
		local result = memory:UpdateAsync(key, transform)
		if world.failAfterWrite > 0 then
			world.failAfterWrite -= 1
			error("respons hilang")
		end
		return result
	end

	local function sleep(_seconds: number) end
	local profiles = ProfileStore.new({
		store = store,
		now = function()
			return clock
		end,
		sleep = sleep,
		copy = Utility.deepCopy,
		startingCurrency = GameConfig.StartingCurrency,
		lockTimeout = 180,
		retryDelays = { 1, 2 },
	})

	local ids = 0
	local function newManager()
		return SessionManager.new({
			profiles = profiles,
			now = function()
				return clock
			end,
			sleep = sleep,
			copy = Utility.deepCopy,
			newSessionId = function()
				ids += 1
				return `sesi-{ids}`
			end,
		})
	end

	return world, profiles, newManager
end

-- Default player data dan currency awal
do
	local data = Schema.default(GameConfig.StartingCurrency)
	check("currency awal", data.currency, 500)
	check("versi", data.schemaVersion, Schema.VERSION)
	check("brainrot kosong", #data.ownedBrainrots, 0)
	check("rebirth awal", data.rebirths, 0)
	check("upgrade kosong", next(data.baseUpgrades), nil)
	check("default valid", (Schema.validate(data)), true)
	check("tabel tidak dipakai bersama", Schema.default(500).statistics ~= data.statistics, true)
end

-- Validasi data
do
	local function rejects(label: string, mutate: (any) -> ())
		local data: any = Schema.default(500)
		mutate(data)
		check(label, (Schema.validate(data)), false)
	end
	rejects("currency negatif", function(d)
		d.currency = -1
	end)
	rejects("currency pecahan", function(d)
		d.currency = 1.5
	end)
	rejects("currency NaN", function(d)
		d.currency = 0 / 0
	end)
	rejects("currency inf", function(d)
		d.currency = math.huge
	end)
	rejects("currency string", function(d)
		d.currency = "500"
	end)
	rejects("statistics hilang", function(d)
		d.statistics = nil
	end)
	rejects("upgrade tidak valid", function(d)
		d.baseUpgrades = { wall = -1 }
	end)
	rejects("brainrot bukan array", function(d)
		d.ownedBrainrots = { x = { uid = "a", id = "b" } }
	end)
	rejects("uid ganda", function(d)
		d.ownedBrainrots = { { uid = "a", id = "b" }, { uid = "a", id = "c" } }
	end)
	check("bukan tabel", (Schema.validate(nil)), false)
end

-- Migrasi (memakai langkah contoh karena belum ada versi lama sungguhan)
do
	local steps = {
		[1] = function(data: any)
			data.coins = data.money
			data.money = nil
			return data
		end,
		[2] = function(data: any)
			data.gems = 0
			return data
		end,
	}
	local result = Migrations.migrate({ schemaVersion = 1, money = 7 }, 3, steps)
	check("migrasi berurutan", result.schemaVersion, 3)
	check("nilai dipindah", result.coins, 7)
	check("field baru", result.gems, 0)
	check("versi lebih baru ditolak", (Migrations.migrate({ schemaVersion = 9 }, 3, steps)), nil)
	check("tanpa versi ditolak", (Migrations.migrate({}, 3, steps)), nil)
	check("langkah hilang ditolak", (Migrations.migrate({ schemaVersion = 1 }, 2, {})), nil)
	local broken = {
		[1] = function(_data: any): any
			error("rusak")
		end,
	}
	check("langkah error ditolak", (Migrations.migrate({ schemaVersion = 1 }, 2, broken)), nil)
end

-- Load, simpan, dan session handling
do
	local world, _, newManager = newWorld()
	local manager = newManager()
	check("open", (manager.open(1)), true)
	check("currency tersimpan", world.records[KEY].data.currency, 500)
	check("lock dipasang", world.records[KEY].session.id, "sesi-1")

	local copy: any = manager.get(1)
	copy.currency = 999999
	check("get hanya salinan", (manager.get(1) :: any).currency, 500)

	check(
		"update",
		(manager.update(1, function(d)
			d.currency += 25
		end)),
		true
	)
	check(
		"update tidak valid ditolak",
		(manager.update(1, function(d)
			d.currency = -5
		end)),
		false
	)
	check(
		"update yield ditolak",
		(manager.update(1, function(d)
			d.currency = 1
			coroutine.yield()
		end)),
		false
	)
	check("data tetap", (manager.get(1) :: any).currency, 525)

	clock += 30
	check("auto-save", (manager.save(1)), true)
	check("waktu bermain", world.records[KEY].data.statistics.playTimeSeconds, 30)
	clock += 10
	check("close", (manager.close(1)), true)
	check("lock dilepas", world.records[KEY].session, nil)
	check("tersimpan saat keluar", world.records[KEY].data.currency, 525)
	check("total waktu bermain", world.records[KEY].data.statistics.playTimeSeconds, 40)
	check("sesi dibersihkan", manager.get(1), nil)
	check("close dua kali aman", (manager.close(1)), true)

	check("masuk lagi", (manager.open(1)), true)
	check("currency tidak direset", (manager.get(1) :: any).currency, 525)
	check("jumlah kunjungan", (manager.get(1) :: any).statistics.joinCount, 2)
end

-- Lock server lain
do
	local world, _, newManager = newWorld()
	local first, second = newManager(), newManager()
	check("server A", (first.open(1)), true)
	local ok, reason = second.open(1)
	check("server B ditolak", ok, false)
	check("alasan lock", reason, "locked")

	clock += 181
	check("lock kedaluwarsa diambil alih", (second.open(1)), true)
	first.update(1, function(d)
		d.currency = 1
	end)
	local saved, why = first.save(1)
	check("server lama tidak menimpa", saved, false)
	check("alasan lost_lock", why, "lost_lock")
	check("data tidak berubah", world.records[KEY].data.currency, 500)
	check("sesi lama dibuang", first.get(1), nil)
end

-- Retry dan kegagalan DataStore
do
	local world, _, newManager = newWorld()
	local manager = newManager()
	world.failures = 2
	check("retry berhasil", (manager.open(1)), true)
	check("jumlah percobaan", world.calls, 3)

	world.failAfterWrite = 1
	check("release saat respons hilang", (manager.close(1)), true)

	world.failures = 99
	local ok, reason = manager.open(1)
	check("load gagal total", ok, false)
	check("alasan datastore", reason, "datastore_error")
	check("tidak ada sesi setelah gagal", manager.get(1), nil)
	check("data lama utuh", world.records[KEY].data.currency, 500)
end

-- Data rusak atau dari versi lebih baru tidak ditimpa
do
	for _, bad in { { schemaVersion = 1, currency = -1 }, { schemaVersion = 99 }, {} } do
		local world, _, newManager = newWorld()
		world.records[KEY] = { data = bad }
		local ok, reason = newManager().open(1)
		check("data buruk ditolak", ok, false)
		check("alasan invalid", reason, "invalid")
		check("record tidak disentuh", world.records[KEY].session, nil)
		check("versi tidak diubah", world.records[KEY].data.schemaVersion, bad.schemaVersion)
	end
end

-- Keluar selagi data dimuat
do
	local world, _, newManager = newWorld()
	local manager = newManager()
	world.block = true
	local result: string? = nil
	local thread = coroutine.create(function()
		local _, reason = manager.open(1)
		result = reason
	end)
	coroutine.resume(thread)
	manager.close(1)
	world.block = false
	coroutine.resume(thread)
	check("open dibatalkan", result, "cancelled")
	check("lock dilepas lagi", world.records[KEY].session, nil)
	check("kunjungan tidak dihitung", world.records[KEY].data.statistics.joinCount, 0)
	check("tidak ada sesi tersisa", #manager.userIds(), 0)
end

-- BindToClose
do
	local world, _, newManager = newWorld()
	local manager = newManager()
	manager.open(1)
	manager.open(2)
	local function spawnNow(callback: any, ...: any)
		callback(...)
	end
	check("closeAll", manager.closeAll(spawnNow, 5), true)
	check("pemain 1 dilepas", world.records[KEY].session, nil)
	check("pemain 2 dilepas", world.records["player_2"].session, nil)
	check("tidak menerima sesi baru", (manager.open(3)), false)
end

print(`{passed} test lulus`)
