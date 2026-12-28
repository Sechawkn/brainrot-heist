--!strict
-- Konfigurasi dasar yang dibaca server dan client.
-- Jangan simpan rahasia di sini: isi ReplicatedStorage bisa dibaca client.

local GameConfig = {
	Name = "Brainrot Heist",
	Version = "0.1.0",
	-- true untuk menampilkan log startup di Output.
	Debug = true,
}

return table.freeze(GameConfig)
