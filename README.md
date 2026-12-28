# Brainrot Heist

Game Roblox yang ditulis dengan Luau dan disinkronkan ke Studio menggunakan Rojo.

**Status:** Phase 1 (fondasi project). Belum ada gameplay.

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
    ServerBootstrap.server.luau
    Services/               Logika server (masih kosong)
  client/                   -> StarterPlayer.StarterPlayerScripts.Client
    ClientBootstrap.client.luau
    Controllers/            Logika client (masih kosong)
tests/run.luau              Unit test modul murni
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

Unit test membutuhkan [Luau CLI](https://github.com/luau-lang/luau/releases): `luau tests/run.luau`.
