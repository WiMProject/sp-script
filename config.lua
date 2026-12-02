-- Sniper Duel Hub - configuration
-- Loaded by main.lua

local Config = {
  UI = {
    UseWindUI = true,          -- false = lightweight panel (no 1.3 MB WindUI fetch)
    Title = "Sniper Duel Hub",
    Folder = "SniperDuelHub",
    ToggleKey = "RightControl",
  },

  Aimbot = {
    Enabled = true,
    AlwaysLock = true,         -- lock tanpa nahan aim key
    HookMouseHit = false,      -- referensi script pakai manual fire, hook ini opsional
    AimKey = "RightMouse",     -- "RightMouse" or a KeyCode name, e.g. "Z"
    FOV = 35,                  -- derajat (setengah sudut cone), bukan pixel
    Smoothness = 14,           -- makin besar makin cepat nyasar
    TargetPart = "Head",
    CheckVisibility = true,    -- raycast already ignores viewmodel + target
    IncludeBots = false,       -- jangan lock ke Dummy/Collider
    AutoFire = false,          -- referensi: manual fire only
    FireDelay = 0.25,
  },

  TriggerBot = {
    Enabled = false,           -- game ini manual fire; triggerbot sering gak nembak
    Radius = 6,                -- derajat
    Delay = 0.15,
    CheckVisibility = true,
  },

  SilentAim = {
    Enabled = false,           -- nyalain kalau game kirim aim lewat remote
  },

  ESP = {
    Enabled = true,
    HideInLobby = true,
    TeamCheck = false,         -- semua player dianggap musuh (FFA)
    VisibilityCheck = false,   -- true = raycast tiap model (berat), default mati
    OnScreenOnly = true,       -- sembunyiin ESP yang di luar layar
    MaxDistance = 4000,
    Boxes = true,
    Names = true,
    Health = true,
    Distance = true,
    Tracers = false,
    Fill = 0.05,
    ShowFovCircle = true,      -- lingkaran cone lock-on (seperti referensi)
    PlayersOnly = true,        -- ESP cuma player asli, bukan Dummy/Collider
    EnemyColor = Color3.fromRGB(255, 80, 80),
    AllyColor = Color3.fromRGB(80, 180, 255),
  },

  Misc = {
    WalkSpeed = 0,             -- 0 = game default
    JumpPower = 0,             -- 0 = game default
    InfiniteJump = false,
    FlySpeed = 130,
    Fly = false,
    Noclip = false,
    HUD = true,
  },
}

return Config
