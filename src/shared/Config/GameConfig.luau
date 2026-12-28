--!strict
-- Konfigurasi dasar yang dibaca server dan client.
-- Jangan simpan rahasia di sini: isi ReplicatedStorage bisa dibaca client.

local GameConfig = {
	Name = "Brainrot Heist",
	Version = "0.2.0",
	-- true untuk menampilkan log startup di Output.
	Debug = true,
	StartingCurrency = 500,
	Data = table.freeze({
		StoreName = "PlayerData",
		AutoSaveSeconds = 60,
		-- Lock dianggap mati jika tidak diperbarui selama ini. Harus jauh di atas AutoSaveSeconds.
		LockTimeoutSeconds = 180,
		-- false: di Studio data hanya disimpan di memori, sehingga data asli tidak tersentuh.
		UseDataStoreInStudio = false,
	}),
}

return table.freeze(GameConfig)
