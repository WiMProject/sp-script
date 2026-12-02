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
    HookMouseHit = true,       -- paksa mouse.Hit ke target (banyak game sniper pakai ini)
    AimKey = "RightMouse",     -- "RightMouse" or a KeyCode name, e.g. "Z"
    FOV = 260,
    Smoothness = 0.28,
    TargetPart = "Head",       -- "Head" or "HumanoidRootPart"
    CheckVisibility = false,   -- matiin biar viewmodel/tembok gak ngeblok lock
    AutoFire = false,          -- matiin.default: pakai TriggerBot buat nembak
    FireDelay = 0.25,
  },

  TriggerBot = {
    Enabled = true,
    Radius = 45,
    Delay = 0.15,
    CheckVisibility = false,
  },

  SilentAim = {
    Enabled = true,            -- rewrite aim point di remote biar tembakan kena
  },

  ESP = {
    Enabled = true,
    HideInLobby = true,
    TeamCheck = false,         -- semua player dianggap musuh (FFA)
    VisibilityCheck = true,    -- sembunyiin ESP yang keblokir tembok
    OnScreenOnly = true,       -- sembunyiin ESP yang di luar layar
    MaxDistance = 800,
    Boxes = true,
    Names = true,
    Health = true,
    Distance = true,
    Tracers = false,
    Fill = 0.05,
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
