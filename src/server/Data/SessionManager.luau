--!strict
-- Data pemain yang sedang aktif di server ini. Hanya satu operasi simpan per pemain pada satu waktu.

-- selene: allow(incorrect_standard_library_use)
local PlayerDataSchema = require("./PlayerDataSchema")
-- selene: allow(incorrect_standard_library_use)
local ProfileStore = require("./ProfileStore")

export type Dependencies = {
	profiles: ProfileStore.ProfileStore,
	now: () -> number,
	sleep: (seconds: number) -> (),
	copy: (value: any) -> any,
	newSessionId: () -> string,
}

type Session = {
	id: string,
	status: string, -- "loading" | "active" | "closing"
	data: any,
	cancelled: boolean,
	saving: boolean,
	countedAt: number,
}

local OPEN_WAIT_SECONDS = 30

local SessionManager = {}

function SessionManager.new(deps: Dependencies)
	local sessions: { [number]: Session } = {}
	local shuttingDown = false
	local manager = {}

	local function remove(userId: number, session: Session)
		if sessions[userId] == session then
			sessions[userId] = nil
		end
	end

	local function commit(userId: number, session: Session, release: boolean): (boolean, string?, string?)
		while session.saving do
			deps.sleep(0.1)
		end
		if sessions[userId] ~= session then
			return false, "closed", nil
		end
		session.saving = true

		local now = deps.now()
		session.data.statistics.playTimeSeconds += math.max(0, now - session.countedAt)
		session.countedAt = now

		local ok, reason, detail = deps.profiles.save(userId, session.id, session.data, release)
		session.saving = false

		-- Server lain sudah mengambil alih: data di sini tidak boleh ditulis lagi.
		if reason == "lost_lock" then
			remove(userId, session)
		end
		return ok, reason, detail
	end

	function manager.open(userId: number): (boolean, string?, string?)
		-- Pemain bisa masuk lagi sebelum penyimpanan sesi lamanya selesai.
		local waited = 0
		while sessions[userId] do
			if waited >= OPEN_WAIT_SECONDS then
				return false, "busy", nil
			end
			deps.sleep(0.5)
			waited += 0.5
		end
		if shuttingDown then
			return false, "cancelled", nil
		end

		local session: Session = {
			id = deps.newSessionId(),
			status = "loading",
			data = nil,
			cancelled = false,
			saving = false,
			countedAt = 0,
		}
		sessions[userId] = session

		local data, reason, detail = deps.profiles.load(userId, session.id)
		if not data then
			remove(userId, session)
			return false, reason, detail
		end

		-- Pemain keluar selagi data dimuat: lepas lock tanpa mengubah data.
		if session.cancelled or shuttingDown then
			deps.profiles.save(userId, session.id, data, true)
			remove(userId, session)
			return false, "cancelled", nil
		end

		local now = deps.now()
		local statistics = data.statistics
		statistics.joinCount += 1
		statistics.lastJoinedAt = now
		if statistics.firstJoinedAt == 0 then
			statistics.firstJoinedAt = now
		end

		session.data = data
		session.countedAt = now
		session.status = "active"
		return true, nil, nil
	end

	function manager.save(userId: number): (boolean, string?, string?)
		local session = sessions[userId]
		if not session or session.status ~= "active" then
			return false, "closed", nil
		end
		if session.saving then
			return false, "busy", nil
		end
		return commit(userId, session, false)
	end

	function manager.close(userId: number): (boolean, string?, string?)
		local session = sessions[userId]
		if not session then
			return true, nil, nil
		end
		if session.status == "loading" then
			session.cancelled = true
			return true, nil, nil
		end
		if session.status == "closing" then
			return true, nil, nil
		end

		session.status = "closing"
		local ok, reason, detail = commit(userId, session, true)
		remove(userId, session)
		return ok, reason, detail
	end

	-- Mengembalikan salinan, sehingga mengubah hasilnya tidak mengubah data asli.
	function manager.get(userId: number): PlayerDataSchema.PlayerData?
		local session = sessions[userId]
		if not session or session.status ~= "active" then
			return nil
		end
		return deps.copy(session.data)
	end

	-- Satu-satunya cara mengubah data. `mutate` tidak boleh yield.
	-- Perubahan dibuang seluruhnya jika mutate error atau hasilnya tidak valid.
	function manager.update(userId: number, mutate: (data: PlayerDataSchema.PlayerData) -> ()): (boolean, string?)
		local session = sessions[userId]
		if not session or session.status ~= "active" then
			return false, "sesi tidak aktif"
		end

		local draft = deps.copy(session.data)
		local thread = coroutine.create(mutate)
		local ok, message = coroutine.resume(thread, draft)
		if not ok then
			return false, tostring(message)
		end
		if coroutine.status(thread) ~= "dead" then
			return false, "mutate tidak boleh yield"
		end

		local valid, problem = PlayerDataSchema.validate(draft)
		if not valid then
			return false, problem
		end
		session.data = draft
		return true, nil
	end

	function manager.userIds(): { number }
		local ids: { number } = {}
		for userId in sessions do
			table.insert(ids, userId)
		end
		return ids
	end

	-- Untuk BindToClose: simpan semua sesi sekaligus, tunggu sampai selesai atau batas waktu.
	function manager.closeAll(spawn: (...any) -> ...any, timeout: number): boolean
		shuttingDown = true
		for _, userId in manager.userIds() do
			spawn(manager.close, userId)
		end

		local waited = 0
		while next(sessions) ~= nil and waited < timeout do
			deps.sleep(0.2)
			waited += 0.2
		end
		return next(sessions) == nil
	end

	return table.freeze(manager)
end

return table.freeze(SessionManager)
