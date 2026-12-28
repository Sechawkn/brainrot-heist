--!strict
-- Bentuk data pemain yang disimpan, beserta validasinya.
-- Jika bentuknya berubah: naikkan VERSION dan tambahkan langkah di Migrations.

export type OwnedBrainrot = {
	uid: string, -- unik per kepemilikan
	id: string, -- jenis brainrot
}

export type PlayerData = {
	schemaVersion: number,
	currency: number,
	ownedBrainrots: { OwnedBrainrot },
	rebirths: number,
	baseUpgrades: { [string]: number }, -- id upgrade -> level
	statistics: {
		joinCount: number,
		playTimeSeconds: number,
		firstJoinedAt: number,
		lastJoinedAt: number,
	},
}

local MAX_INTEGER = 2 ^ 53
local MAX_ID_LENGTH = 64

local PlayerDataSchema = {}

PlayerDataSchema.VERSION = 1

function PlayerDataSchema.default(startingCurrency: number): PlayerData
	return {
		schemaVersion = PlayerDataSchema.VERSION,
		currency = startingCurrency,
		ownedBrainrots = {},
		rebirths = 0,
		baseUpgrades = {},
		statistics = {
			joinCount = 0,
			playTimeSeconds = 0,
			firstJoinedAt = 0,
			lastJoinedAt = 0,
		},
	}
end

-- Bilangan bulat 0..2^53. NaN gagal di semua perbandingan.
local function isCount(value: any): boolean
	return type(value) == "number" and value >= 0 and value <= MAX_INTEGER and value % 1 == 0
end

local function isId(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_ID_LENGTH
end

local function validateBrainrots(list: any): string?
	if type(list) ~= "table" then
		return "ownedBrainrots harus tabel"
	end

	local size = 0
	for _ in pairs(list) do
		size += 1
	end

	local seen: { [string]: boolean } = {}
	for index = 1, size do
		local item = list[index]
		if type(item) ~= "table" or not isId(item.uid) or not isId(item.id) then
			return "ownedBrainrots harus array berisi { uid, id }"
		end
		if seen[item.uid] then
			return "uid brainrot ganda"
		end
		seen[item.uid] = true
	end
	return nil
end

local function findProblem(data: any): string?
	if type(data) ~= "table" then
		return "data harus tabel"
	end
	if data.schemaVersion ~= PlayerDataSchema.VERSION then
		return "schemaVersion tidak sesuai"
	end
	if not isCount(data.currency) then
		return "currency tidak valid"
	end
	if not isCount(data.rebirths) then
		return "rebirths tidak valid"
	end

	if type(data.baseUpgrades) ~= "table" then
		return "baseUpgrades harus tabel"
	end
	for id, level in pairs(data.baseUpgrades) do
		if not isId(id) or not isCount(level) then
			return "baseUpgrades tidak valid"
		end
	end

	local statistics = data.statistics
	if type(statistics) ~= "table" then
		return "statistics harus tabel"
	end
	for _, key in { "joinCount", "playTimeSeconds", "firstJoinedAt", "lastJoinedAt" } do
		if not isCount(statistics[key]) then
			return `statistics.{key} tidak valid`
		end
	end

	return validateBrainrots(data.ownedBrainrots)
end

function PlayerDataSchema.validate(data: any): (boolean, string?)
	local problem = findProblem(data)
	return problem == nil, problem
end

return table.freeze(PlayerDataSchema)
