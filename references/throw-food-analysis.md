# Throw Food For Animals - source review

Script: `throw-food-for-animals.lua` (pasted by Mahi)
PlaceId: `120219252362013`

## Verdict

Keliatan asli dan ditulis rapi. Bukan placeholder. Tapi **bukan jaminan jalan** — sangat bergantung pada remote/config internal game.

## Kenapa keliatan bener

- Guard PlaceId + `game.Loaded` + singleton via `getgenv()._BPHubThrowFood`.
- Remote dipanggil lewat `ReplicatedStorage.Remotes` dengan nama yang spesifik (`Throw_Start`, `Throw_Resolve`, `Throw_Complete`, `Training_Start`, `Training_TapBonus`, `Stand_Upgrade`, `Shop_Buy`, `Plot_SellAnimal`, `Plot_SellAll`, `IndexRewards_Claim`, `Dreamland_Action`). Ini bukan nama generik — biasanya diambil dari game asli.
- Config dibaca dari `ReplicatedStorage.Config` (`FoodsConfig`, `StandsConfig`, `AnimalEconomy`, `LevelConfig`, `AreasConfig`, `FenceConfig`, `DreamlandConfig`, `IndexRewardsConfig`).
- Data player diambil dari `DataController` di `PlayerScripts.Client.Controllers` dengan fallback `leaderstats`.
- Ada unload, auto-save config, anti-AFK, auto-reload setelah teleport, dan status UI.

## Titik rawan

1. **Semua `inv()` pakai `InvokeServer`** — kalau remote-nya `RemoteEvent`, `InvokeServer` error dan semua fitur gagal. Perlu cek `ClassName` remote di explorer.
2. **`THROW_SPOT = Vector3.new(0, 5, -45)` hardcode** — kalau lokasi throw di map bukan itu, `Throw_Start` bakal balas `TooFar`.
3. **`DataController.Get()` / `GetData()`** — kalau modul private atau nama method beda, `pdata()` nil dan fitur beli/jual gak jalan.
4. **`require()` config dari ReplicatedStorage** — bisa gagal kalau modul tidak ReplicatedFirst/ter-protect.
5. **External code**: `SRC` default `pastefy.app/i50x5XOj/raw` dan UI dari `bypasshubpremium/BPUINEW`. Isi bisa berubah kapan aja.
6. **`VirtualUser:ClickButton2(Vector2.new())`** — di beberapa versi Roblox sudah deprecated; anti-AFK bisa gagal tanpa error.
7. **`queueSelf()` flag `G.__BPHUB_THROWFOOD_QUEUED`** gak di-reset setelah teleport, jadi reload hanya/work sekali dalam session executor.
8. **`Throw_Complete` dipanggil langsung** setelah `Throw_Resolve` tanpa delay — server bisa nolak kalau animasi belum selesai.

## Cara cek cepat di executor

- Cetak `Remotes:GetChildren()` dan class tiap remote.
- Cetak `Config:GetChildren()`.
- Cek apakah `DataController` ke-require dan `Get()` manggil.
- Lihat `st.lastFail` / `st.trainReason` di UI Status kalau ada.

## Catatan

Disimpan sebagai referensi. Tidak di-load oleh `main.lua` hub kita.
