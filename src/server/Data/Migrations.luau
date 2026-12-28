--!strict
-- Memperbarui data lama ke versi terbaru, satu versi per langkah.
-- steps[n] mengubah data versi n menjadi versi n + 1.
-- Belum ada langkah karena versi 1 adalah versi pertama.

export type Step = (data: any) -> any

local Migrations = {}

Migrations.steps = {} :: { [number]: Step }

-- `data` harus berupa salinan: langkah migrasi boleh mengubahnya langsung.
function Migrations.migrate(data: any, targetVersion: number, steps: { [number]: Step }): (any, string?)
	if type(data) ~= "table" or type(data.schemaVersion) ~= "number" then
		return nil, "data tanpa schemaVersion"
	end

	local version: number = data.schemaVersion
	if version > targetVersion then
		return nil, `data versi {version} lebih baru daripada server ({targetVersion})`
	end

	local current: any = data
	while version < targetVersion do
		local step = steps[version]
		if not step then
			return nil, `tidak ada migrasi dari versi {version}`
		end

		local ok, result = pcall(step, current)
		if not ok or type(result) ~= "table" then
			return nil, `migrasi dari versi {version} gagal: {result}`
		end

		version += 1
		current = result
		current.schemaVersion = version
	end

	return current, nil
end

return Migrations
