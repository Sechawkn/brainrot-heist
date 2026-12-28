--!strict
-- Menghubungkan SessionManager dengan DataStoreService, auto-save, dan BindToClose.
-- Data hanya ada di server dan tidak ada remote yang bisa mengubahnya.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Utility = require(Shared.Modules.Utility)

local MemoryStore = require(script.Parent.Parent.Data.MemoryStore)
local PlayerDataSchema = require(script.Parent.Parent.Data.PlayerDataSchema)
local ProfileStore = require(script.Parent.Parent.Data.ProfileStore)
local SessionManager = require(script.Parent.Parent.Data.SessionManager)

local RETRY_DELAYS = { 1, 2, 4 }
-- BindToClose dibatasi Roblox 30 detik.
local SHUTDOWN_TIMEOUT = 28

local manager: any = nil

local DataService = {}

local function report(userId: number, action: string, reason: string?, detail: string?)
	warn(`[DataService] {action} gagal untuk {userId}: {reason} {detail or ""}`)
end

function DataService.Init(_self: any)
	local store: any
	if RunService:IsStudio() and not GameConfig.Data.UseDataStoreInStudio then
		warn("[DataService] Studio: data hanya disimpan di memori (UseDataStoreInStudio = false)")
		store = MemoryStore.new(Utility.deepCopy)
	else
		store = DataStoreService:GetDataStore(GameConfig.Data.StoreName)
	end

	manager = SessionManager.new({
		profiles = ProfileStore.new({
			store = store,
			now = os.time,
			sleep = task.wait,
			copy = Utility.deepCopy,
			startingCurrency = GameConfig.StartingCurrency,
			lockTimeout = GameConfig.Data.LockTimeoutSeconds,
			retryDelays = RETRY_DELAYS,
		}),
		now = os.time,
		sleep = task.wait,
		copy = Utility.deepCopy,
		newSessionId = function()
			return HttpService:GenerateGUID(false)
		end,
	})

	game:BindToClose(function()
		if not manager.closeAll(task.spawn, SHUTDOWN_TIMEOUT) then
			warn("[DataService] Sebagian data belum tersimpan saat server ditutup")
		end
	end)
end

local function autoSave(userId: number)
	local ok, reason, detail = manager.save(userId)
	if reason == "lost_lock" then
		local player = Players:GetPlayerByUserId(userId)
		if player then
			player:Kick("Sesi data Anda diambil alih. Silakan masuk kembali.")
		end
	end
	if not ok and reason ~= "busy" and reason ~= "closed" then
		report(userId, "auto-save", reason, detail)
	end
end

function DataService.Start(_self: any)
	while true do
		task.wait(GameConfig.Data.AutoSaveSeconds)
		for _, userId in manager.userIds() do
			task.spawn(autoSave, userId)
		end
	end
end

function DataService.openSession(userId: number): (boolean, string?)
	local ok, reason, detail = manager.open(userId)
	if not ok and reason ~= "cancelled" then
		report(userId, "load", reason, detail)
	end
	return ok, reason
end

function DataService.closeSession(userId: number)
	local ok, reason, detail = manager.close(userId)
	if not ok then
		report(userId, "save saat keluar", reason, detail)
	end
end

-- Salinan data, atau nil jika belum dimuat.
function DataService.getData(userId: number): PlayerDataSchema.PlayerData?
	return manager.get(userId)
end

function DataService.updateData(userId: number, mutate: (data: PlayerDataSchema.PlayerData) -> ()): (boolean, string?)
	return manager.update(userId, mutate)
end

return DataService
