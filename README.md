# Sniper Duel Hub

Roblox executor script untuk game sniper duel. Struktur modular:

- `main.lua` — loader, fetch modul dari repo ini
- `config.lua` — semua pengaturan (fitur, warna, UI)
- `core.lua` — engine: aimbot, triggerbot, silent aim, ESP, movement, HUD
- `ui.lua` — WindUI + fallback panel kalau WindUI gagal / dinonaktifkan

## Load

```lua
script_key = "KEY"; -- optional, tidak dipakai hub ini
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiMProject/sp-script/main/main.lua"))()
```

Atau pakai `loader.lua` yang sudah disediakan:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiMProject/sp-script/main/loader.lua"))()
```

## Hotkey

- `L` — aimbot on/off
- `G` — triggerbot on/off
- `E` — ESP on/off
- `V` — silent aim on/off
- `F` — fly on/off
- `N` — noclip on/off
- `RMB` — tahan saat aimbot aktif
- `RightControl` — buka/tutup UI

## WIM Hub (game-specific)

- `wimhub/throw-food.lua` — versi remod BPHub untuk Throw Food For Animals, branding **WIM Hub**.
- `wimhub/throw-food-loader.lua` — loader satu baris.
- `wimhub/sniper-arena-v3.lua` — remod Sniper Arena Arcade, versi terbaru (pakai ini).
- `wimhub/sniper-arena-v3-loader.lua` — loader satu baris.
- `wimhub/sniper-arena-v2.lua` + loader — versi sebelumnya.
- `wimhub/sniper-arena.lua` + loader lama — versi sebelumnya.
- `lib/BPUI.lua` — UI library yang di-host sendiri (fallback ke repo aslinya kalau gagal).

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiMProject/sp-script/main/wimhub/throw-food-loader.lua"))()
```

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/WiMProject/sp-script/main/wimhub/sniper-arena-v3-loader.lua"))()
```

## Referensi

- `docs/flow-executor.md` + `docs/flow-executor.html` — snapshot docs Flow executor (https://executor.flowauth.net/docs).
- `references/throw-food-for-animals.lua` + `references/throw-food-analysis.md` — source BPHub untuk game Throw Food For Animals dan review-nya.

## Catatan performa

`config.lua` → `Config.UI.UseWindUI = false` memakai panel ringan tanpa fetch WindUI 1,3 MB.
Ganti `Config.UI.Folder` kalau mau nama folder WindUI lain.
