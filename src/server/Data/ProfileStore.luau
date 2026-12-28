--!strict
-- Membaca dan menulis data pemain lewat UpdateAsync, dengan session lock dan retry.
-- Aturan utama: jika ragu, jangan menulis.

-- selene: allow(incorrect_standard_library_use)
local Migrations = require("./Migrations")
-- selene: allow(incorrect_standard_library_use)
local PlayerDataSchema = require("./PlayerDataSchema")

export type Dependencies = {
	store: any, -- GlobalDataStore atau MemoryStore
	now: () -> number,
	sleep: (seconds: number) -> (),
	copy: (value: any) -> any,
	startingCurrency: number,
	lockTimeout: number,
	retryDelays: { number },
}

-- failure: "locked" | "invalid" | "lost_lock" | "datastore_error"
export type ProfileStore = {
	load: (userId: number, sessionId: string) -> (PlayerDataSchema.PlayerData?, string?, string?),
	save: (userId: number, sessionId: string, data: any, release: boolean) -> (boolean, string?, string?),
}

local ProfileStore = {}

function ProfileStore.new(deps: Dependencies): ProfileStore
	-- Menjalankan transform dengan retry. `fail` membatalkan penulisan.
	local function update(userId: number, transform: (old: any, fail: (string, string?) -> ()) -> any)
		local failure: string? = nil
		local detail: string? = nil
		local function fail(reason: string, message: string?)
			failure = reason
			detail = message
		end

		local attempts = #deps.retryDelays + 1
		for attempt = 1, attempts do
			local ok, result = pcall(function()
				return deps.store:UpdateAsync(`player_{userId}`, function(old: any)
					failure, detail = nil, nil
					local record = transform(old, fail)
					if record == nil then
						return nil
					end
					return record, { userId }
				end)
			end)

			if not ok then
				failure, detail = "datastore_error", tostring(result)
			elseif failure == nil and result == nil then
				failure, detail = "datastore_error", "UpdateAsync tidak mengembalikan data"
			end

			-- Hanya gangguan sementara yang layak dicoba lagi.
			if failure ~= "datastore_error" and failure ~= "locked" then
				return result, failure, detail
			end
			if attempt < attempts then
				deps.sleep(deps.retryDelays[attempt])
			end
		end

		return nil, failure, detail
	end

	local function load(userId: number, sessionId: string): (PlayerDataSchema.PlayerData?, string?, string?)
		local result, failure, detail = update(userId, function(old, fail)
			local data: any
			if old == nil then
				data = PlayerDataSchema.default(deps.startingCurrency)
			else
				if type(old) ~= "table" then
					fail("invalid", "record bukan tabel")
					return nil
				end

				local lock = old.session
				if lock and lock.id ~= sessionId and deps.now() - lock.heartbeat < deps.lockTimeout then
					fail("locked")
					return nil
				end

				local migrated, problem =
					Migrations.migrate(deps.copy(old.data), PlayerDataSchema.VERSION, Migrations.steps)
				if migrated == nil then
					fail("invalid", problem)
					return nil
				end
				data = migrated
			end

			local valid, problem = PlayerDataSchema.validate(data)
			if not valid then
				fail("invalid", problem)
				return nil
			end

			return { data = data, session = { id = sessionId, heartbeat = deps.now() } }
		end)

		if failure or not result then
			return nil, failure, detail
		end
		return deps.copy(result.data), nil, nil
	end

	local function save(userId: number, sessionId: string, data: any, release: boolean): (boolean, string?, string?)
		local snapshot = deps.copy(data)
		local valid, problem = PlayerDataSchema.validate(snapshot)
		if not valid then
			return false, "invalid", problem
		end

		local _, failure, detail = update(userId, function(old, fail)
			-- Percobaan sebelumnya ternyata berhasil walau melaporkan error.
			if release and type(old) == "table" and old.releasedBy == sessionId then
				fail("already_released")
				return nil
			end
			if type(old) ~= "table" or not old.session or old.session.id ~= sessionId then
				fail("lost_lock")
				return nil
			end

			if release then
				return { data = snapshot, releasedBy = sessionId }
			end
			return { data = snapshot, session = { id = sessionId, heartbeat = deps.now() } }
		end)

		if failure == nil or failure == "already_released" then
			return true, nil, nil
		end
		return false, failure, detail
	end

	return table.freeze({ load = load, save = save })
end

return table.freeze(ProfileStore)
