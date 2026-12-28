--!strict
-- Siklus hidup pemain: buka sesi data saat masuk, simpan dan bersihkan saat keluar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local FormatNumber = require(Shared.Modules.FormatNumber)

local DataService = require(script.Parent.DataService)

export type Profile = {
	userId: number,
	name: string,
	displayName: string,
	joinedAt: number,
}

local handled: { [Player]: boolean } = {}
local profiles: { [Player]: Profile } = {}

local PlayerService = {}

local function onPlayerAdded(player: Player)
	if handled[player] then
		return
	end
	handled[player] = true

	local userId = player.UserId
	local ok, reason = DataService.openSession(userId)
	if not ok then
		if reason ~= "cancelled" and player.Parent then
			player:Kick("Data Anda tidak bisa dimuat. Silakan coba masuk lagi beberapa menit lagi.")
		end
		return
	end

	if not player.Parent then
		if not Players:GetPlayerByUserId(userId) then
			DataService.closeSession(userId)
		end
		return
	end

	profiles[player] = {
		userId = userId,
		name = player.Name,
		displayName = player.DisplayName,
		joinedAt = os.time(),
	}

	local data = DataService.getData(userId)
	if GameConfig.Debug and data then
		local cash = FormatNumber.withCommas(data.currency)
		print(`[PlayerService] {player.Name} siap: ${cash}, kunjungan ke-{data.statistics.joinCount}`)
	end
end

local function onPlayerRemoving(player: Player)
	handled[player] = nil
	profiles[player] = nil
	DataService.closeSession(player.UserId)
end

-- nil selama data belum selesai dimuat.
function PlayerService.getProfile(player: Player): Profile?
	return profiles[player]
end

function PlayerService.getStatistics(player: Player)
	local data = DataService.getData(player.UserId)
	return if data then data.statistics else nil
end

function PlayerService.Start(_self: any)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return PlayerService
