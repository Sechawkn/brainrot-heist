# Brainrot Heist

Game Roblox yang ditulis dengan Luau dan disinkronkan ke Studio menggunakan Rojo.

**Status:** Phase 2 (sistem pemain dan data). Belum ada gameplay.

## Struktur

```
default.project.json        Pemetaan Rojo
src/
  shared/                   -> ReplicatedStorage.Shared
    Config/GameConfig.luau  Konfigurasi dasar
    Modules/Loader.luau     Siklus hidup Service dan Controller
    Modules/Utility.luau    deepCopy, deepFreeze, reconcile
    Modules/FormatNumber.luau  abbreviate, withCommas
  server/                   -> ServerScriptService.Server
    Data/                   Schema, migrasi, ProfileStore, SessionManager
    ServerBootstrap.server.luau
    Services/               DataService, PlayerService
  client/                   -> StarterPlayer.StarterPlayerScripts.Client
    ClientBootstrap.client.luau
    Controllers/            Logika client (masih kosong)
tests/                      Unit test (run.luau, phase2.luau)
.github/workflows/checks.yml  Static check otomatis
```

## Menjalankan

1. Pasang [Rokit](https://github.com/rojo-rbx/rokit), lalu jalankan `rokit install`.
2. Pasang plugin Rojo di Roblox Studio (versi 7.4.x).
3. Jalankan `rojo serve`, lalu klik **Connect** pada plugin.
4. Tekan **Play**. Output menampilkan pesan "siap" dari server dan client.

Untuk membuat file place tanpa Studio: `rojo build -o BrainrotHeist.rbxlx`.

## Menambah Service atau Controller

Buat ModuleScript langsung di `Services/` atau `Controllers/`. Loader memuatnya otomatis.

```lua
--!strict
local ExampleService = {}

function ExampleService.Init(_self: any)
	-- Siapkan state. Tidak boleh yield.
end

function ExampleService.Start(_self: any)
	-- Sambungkan event. Boleh yield.
end

return ExampleService
```

`Init` semua modul selesai sebelum `Start` pertama dipanggil. Urutannya mengikuti nama modul.
Loader hanya membaca anak langsung; subfolder tidak dimuat otomatis.

## Data pemain

Disimpan di DataStore `PlayerData`, key `player_<UserId>`:

| Field | Isi |
|---|---|
| `schemaVersion` | Versi bentuk data |
| `currency` | Uang, awal $500 |
| `ownedBrainrots` | Array `{ uid, id }` |
| `rebirths` | Jumlah rebirth |
| `baseUpgrades` | `id upgrade -> level` |
| `statistics` | `joinCount`, `playTimeSeconds`, `firstJoinedAt`, `lastJoinedAt` |

Kode server membaca dengan `DataService.getData(userId)` (salinan) dan mengubah dengan
`DataService.updateData(userId, function(data) ... end)` (tidak boleh yield, hasilnya divalidasi).

Perlindungan data:

- Data yang gagal dimuat atau tidak valid tidak pernah ditimpa; pemain dikeluarkan.
- Session lock mencegah dua server menulis data yang sama. Setelah server crash, pemain bisa ditolak sampai 3 menit.
- Auto-save tiap 60 detik, save saat keluar, dan `BindToClose`. Kegagalan dicoba ulang dengan jeda 1, 2, 4 detik.

Menambah field: ubah `PlayerDataSchema`, naikkan `VERSION`, lalu tambahkan langkah di `Migrations.steps`.

### Menguji DataStore

Di Studio, data secara default hanya disimpan di memori. Untuk menguji DataStore sungguhan: publish
ke place khusus percobaan, aktifkan **Game Settings > Security > Enable Studio Access to API Services**,
lalu set `GameConfig.Data.UseDataStoreInStudio = true`.

## Aturan

- Server yang berwenang atas state game. Jangan percaya data dari client.
- Kode di `shared` bisa dibaca client, jadi jangan simpan rahasia di sana.
- Pakai `--!strict` di setiap file Luau.

## Pemeriksaan

GitHub Actions menjalankan Rojo build, StyLua, Selene, type check luau-lsp, dan unit test di setiap push.

Secara lokal:

```sh
rojo build -o BrainrotHeist.rbxlx
stylua --check src tests
selene src
```

Unit test membutuhkan [Luau CLI](https://github.com/luau-lang/luau/releases): `luau tests/run.luau` dan `luau tests/phase2.luau`.
