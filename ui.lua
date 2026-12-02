-- Sniper Duel Hub - UI layer (WindUI + lightweight fallback)
-- Usage: local UI = loadstring(src)()(Core, Config)

return function(Core, Config)
  local UI = {}
  local UserInputService = game:GetService("UserInputService")
  local LocalPlayer = game:GetService("Players").LocalPlayer

  local function warnLog(msg) Core.Warn(msg) end

  local function loadWindUI()
    local existing = rawget(_G, "WindUI")
    if type(existing) == "table" and type(existing.CreateWindow) == "function" then
      pcall(function()
        if existing.ScreenGui then existing.ScreenGui:Destroy() end
        existing.Window = nil
      end)
      return existing
    end

    local urls = {
      "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
      "https://raw.githubusercontent.com/Footagesus/WindUI/refs/heads/main/dist/main.lua",
    }
    for _, url in ipairs(urls) do
      local ok, lib = pcall(function()
        local src = rawget(_G, "__WindUISource")
        if type(src) ~= "string" then
          src = game:HttpGet(url)
          rawset(_G, "__WindUISource", src)
        end
        return loadstring(src)()
      end)
      if ok and type(lib) == "table" and type(lib.CreateWindow) == "function" then
        return lib
      end
      warnLog("WindUI fetch gagal: " .. tostring(url))
    end
    return nil
  end

  local function elem(section, method, props)
    if not section then return nil end
    local ok, obj = pcall(function() return section[method](section, props) end)
    if not ok or not obj then
      warnLog("UI element failed: " .. tostring(method))
      return nil
    end
    return obj
  end

  local function buildWindUI(lib)
    local ok, window = pcall(function()
      return lib.CreateWindow(lib, {
        Title = Config.UI.Title,
        Icon = "crosshair",
        Author = "Mahi",
        Folder = Config.UI.Folder,
        Size = UDim2.fromOffset(580, 460),
        Transparent = true,
        Theme = "Dark",
        SideBarWidth = 195,
        HasOutline = true,
      })
    end)
    if not ok or not window then return false end

    Core.SetUIRoot(window)
    Core.SetWindLib(lib)
    pcall(function()
      window:SetToggleKey(Enum.KeyCode[Config.UI.ToggleKey])
    end)

    local function tab(title, icon)
      local tOk, result = pcall(function()
        return window.Tab(window, { Title = title, Icon = icon })
      end)
      if not tOk then warnLog("tab failed: " .. title); return nil end
      return result
    end

    local function section(t, title)
      if not t then return nil end
      local sOk, result = pcall(function() return t.Section(t, { Title = title }) end)
      if not sOk then warnLog("section failed: " .. title); return nil end
      return result
    end

    local function toggle(sec, key, title, desc, default, setter)
      local obj = elem(sec, "Toggle", {
        Title = title, Desc = desc, Default = default,
        Callback = function(v) setter(v) end,
      })
      if obj then Core.SetUIRef(key, obj) end
      return obj
    end

    local function slider(sec, title, desc, min, max, def, step, setter)
      return elem(sec, "Slider", {
        Title = title, Desc = desc, Step = step,
        Value = { Min = min, Max = max, Default = def },
        Callback = function(v) setter(v) end,
      })
    end

    local function dropdown(sec, title, values, def, setter)
      return elem(sec, "Dropdown", {
        Title = title, Values = values, Value = def,
        Callback = function(v) setter(v) end,
      })
    end

    local tAim = tab("Aimbot", "crosshair")
    local sAim = section(tAim, "Aimbot")
    toggle(sAim, "aim", "Aimbot", "Hold aim key to lock", Config.Aimbot.Enabled,
      function(v) Config.Aimbot.Enabled = v end)
    toggle(sAim, "alwayslock", "Always Lock", "Lock without holding aim key", Config.Aimbot.AlwaysLock,
      function(v) Config.Aimbot.AlwaysLock = v end)
    toggle(sAim, "mousehit", "Hook Mouse Hit", "Force mouse.Hit to target", Config.Aimbot.HookMouseHit,
      function(v) Config.Aimbot.HookMouseHit = v end)
    toggle(sAim, "bots", "Include Bots", "Lock onto Dummy/NPC rigs", Config.Aimbot.IncludeBots,
      function(v) Config.Aimbot.IncludeBots = v end)
    dropdown(sAim, "Aim Key", { "RightMouse", "Z", "X", "C", "T", "B" }, Config.Aimbot.AimKey,
      function(v) Config.Aimbot.AimKey = v end)
    slider(sAim, "FOV", "Lock-on cone (degrees)", 5, 80, Config.Aimbot.FOV, 1,
      function(v) Config.Aimbot.FOV = v end)
    slider(sAim, "Smoothing", "Higher = snappier", 4, 40, Config.Aimbot.Smoothness, 1,
      function(v) Config.Aimbot.Smoothness = v end)
    dropdown(sAim, "Target Part", { "Head", "HumanoidRootPart" }, Config.Aimbot.TargetPart,
      function(v) Config.Aimbot.TargetPart = v end)
    toggle(sAim, "aimvis", "Visibility Check", "Skip targets behind walls", Config.Aimbot.CheckVisibility,
      function(v) Config.Aimbot.CheckVisibility = v end)
    toggle(sAim, "autofire", "Auto Fire", "Shoot while locked on", Config.Aimbot.AutoFire,
      function(v) Config.Aimbot.AutoFire = v end)
    slider(sAim, "Fire Delay", "Seconds between shots", 0.02, 0.5, Config.Aimbot.FireDelay, 0.01,
      function(v) Config.Aimbot.FireDelay = v end)

    local sTrig = section(tAim, "Trigger Bot")
    toggle(sTrig, "trigger", "Trigger Bot", "Fire when crosshair on enemy", Config.TriggerBot.Enabled,
      function(v) Config.TriggerBot.Enabled = v end)
    slider(sTrig, "Trigger Radius", "Cone angle (degrees)", 2, 20, Config.TriggerBot.Radius, 1,
      function(v) Config.TriggerBot.Radius = v end)
    slider(sTrig, "Trigger Delay", "Seconds between shots", 0.02, 0.5, Config.TriggerBot.Delay, 0.01,
      function(v) Config.TriggerBot.Delay = v end)
    toggle(sTrig, "trigvis", "Visibility Check", "Skip targets behind walls", Config.TriggerBot.CheckVisibility,
      function(v) Config.TriggerBot.CheckVisibility = v end)

    local sSilent = section(tAim, "Silent Aim")
    toggle(sSilent, "silent", "Silent Aim", "Rewrite Vector3 args in remotes", Config.SilentAim.Enabled,
      function(v) Config.SilentAim.Enabled = v end)

    local tEsp = tab("ESP", "eye")
    local sEspMain = section(tEsp, "ESP")
    toggle(sEspMain, "esp", "ESP", "Show players", Config.ESP.Enabled,
      function(v) Config.ESP.Enabled = v end)
    toggle(sEspMain, "lobby", "Hide In Lobby", "Off while BERMAIN/PLAY visible", Config.ESP.HideInLobby,
      function(v) Config.ESP.HideInLobby = v end)
    toggle(sEspMain, "team", "Team Check", "Hide allies", Config.ESP.TeamCheck,
      function(v) Config.ESP.TeamCheck = v end)
    toggle(sEspMain, "espvis", "Visibility Check", "Hide players behind walls", Config.ESP.VisibilityCheck,
      function(v) Config.ESP.VisibilityCheck = v end)
    toggle(sEspMain, "onscreen", "On Screen Only", "Hide off-screen players", Config.ESP.OnScreenOnly,
      function(v) Config.ESP.OnScreenOnly = v end)
    toggle(sEspMain, "playersonly", "Players Only", "Skip Dummy/Collider models", Config.ESP.PlayersOnly,
      function(v) Config.ESP.PlayersOnly = v end)
    slider(sEspMain, "Max Distance", "Render range (studs)", 200, 6000, Config.ESP.MaxDistance, 100,
      function(v) Config.ESP.MaxDistance = v end)

    local sEspDraw = section(tEsp, "Drawings")
    toggle(sEspDraw, "boxes", "Boxes", "Bounding box", Config.ESP.Boxes,
      function(v) Config.ESP.Boxes = v end)
    toggle(sEspDraw, "names", "Names", "Player name", Config.ESP.Names,
      function(v) Config.ESP.Names = v end)
    toggle(sEspDraw, "health", "Health Bar", "HP bar", Config.ESP.Health,
      function(v) Config.ESP.Health = v end)
    toggle(sEspDraw, "distance", "Distance", "Meters", Config.ESP.Distance,
      function(v) Config.ESP.Distance = v end)
    toggle(sEspDraw, "tracers", "Tracers", "Line to feet", Config.ESP.Tracers,
      function(v) Config.ESP.Tracers = v end)
    toggle(sEspDraw, "fovcircle", "FOV Circle", "Show lock-on cone", Config.ESP.ShowFovCircle,
      function(v) Config.ESP.ShowFovCircle = v end)
    slider(sEspDraw, "Box Fill", "Box transparency", 0, 0.8, Config.ESP.Fill, 0.05,
      function(v) Config.ESP.Fill = v end)
    elem(sEspDraw, "Colorpicker", {
      Title = "Enemy Color", Color = Config.ESP.EnemyColor,
      Callback = function(c) Config.ESP.EnemyColor = c end,
    })
    elem(sEspDraw, "Colorpicker", {
      Title = "Ally Color", Color = Config.ESP.AllyColor,
      Callback = function(c) Config.ESP.AllyColor = c end,
    })

    local tMove = tab("Movement", "wind")
    local sMove = section(tMove, "Movement")
    slider(sMove, "Walk Speed", "0 = game default", 0, 200, Config.Misc.WalkSpeed, 5,
      function(v) Config.Misc.WalkSpeed = v end)
    slider(sMove, "Jump Power", "0 = game default", 0, 200, Config.Misc.JumpPower, 5,
      function(v) Config.Misc.JumpPower = v end)
    toggle(sMove, "infjump", "Infinite Jump", "Jump mid-air", Config.Misc.InfiniteJump,
      function(v) Config.Misc.InfiniteJump = v end)
    toggle(sMove, "fly", "Fly", "WASD + Space / Ctrl", Config.Misc.Fly,
      function(v) Config.Misc.Fly = v end)
    slider(sMove, "Fly Speed", "Movement speed", 20, 300, Config.Misc.FlySpeed, 10,
      function(v) Config.Misc.FlySpeed = v end)
    toggle(sMove, "noclip", "Noclip", "Pass through walls", Config.Misc.Noclip,
      function(v) Config.Misc.Noclip = v end)

    local tMisc = tab("Misc", "settings")
    local sMisc = section(tMisc, "Misc")
    toggle(sMisc, "hud", "Status HUD", "Show state on screen", Config.Misc.HUD,
      function(v) Config.Misc.HUD = v end)
    elem(sMisc, "Button", { Title = "Panic", Desc = "Turn everything off", Callback = Core.Panic })
    elem(sMisc, "Button", { Title = "Unload", Desc = "Disconnect all features", Callback = Core.Unload })
    elem(sMisc, "Paragraph", {
      Title = "Hotkeys",
      Desc = "L aim | G trigger | E esp | V silent | F fly | N noclip | RMB hold to aim | " .. Config.UI.ToggleKey .. " UI",
    })

    return true
  end

  -- ==================== FALLBACK UI ====================
  local function buildFallbackUI()
    local sg = Instance.new("ScreenGui")
    sg.Name = "SniperDuelHubFallback"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = LocalPlayer.PlayerGui
    Core.SetUIRoot(sg)

    local frame = Instance.new("Frame", sg)
    frame.Size = UDim2.fromOffset(320, 520)
    frame.Position = UDim2.new(0, 20, 0.25, 0)
    frame.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    frame.BorderSizePixel = 0

    local scroll = Instance.new("ScrollingFrame", frame)
    scroll.Size = UDim2.new(1, -16, 1, -52)
    scroll.Position = UDim2.new(0, 8, 0, 44)
    scroll.BackgroundTransparency = 1
    scroll.ScrollBarThickness = 4
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    local title = Instance.new("TextLabel", frame)
    title.Size = UDim2.new(1, -16, 0, 34)
    title.Position = UDim2.new(0, 8, 0, 6)
    title.BackgroundTransparency = 1
    title.Text = "SNIPER DUEL HUB"
    title.TextColor3 = Color3.fromRGB(120, 255, 190)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Font = Enum.Font.GothamBold
    title.TextSize = 16

    local y = 4
    local function row(text)
      local label = Instance.new("TextLabel", scroll)
      label.Size = UDim2.new(1, 0, 0, 26)
      label.Position = UDim2.new(0, 0, 0, y)
      label.BackgroundTransparency = 1
      label.Text = text
      label.TextColor3 = Color3.fromRGB(225, 225, 235)
      label.TextXAlignment = Enum.TextXAlignment.Left
      label.Font = Enum.Font.Gotham
      label.TextSize = 13
      y += 28
      return label
    end

    local function button(text, callback, width)
      local btn = Instance.new("TextButton", scroll)
      btn.Size = UDim2.new(0, width or 60, 0, 26)
      btn.Position = UDim2.new(1 - (width or 60) / 320, -4, 0, y - 28)
      btn.BackgroundColor3 = Color3.fromRGB(50, 50, 62)
      btn.TextColor3 = Color3.fromRGB(255, 255, 255)
      btn.Font = Enum.Font.Gotham
      btn.TextSize = 12
      btn.Text = text
      btn.BorderSizePixel = 0
      btn.MouseButton1Click:Connect(callback)
      return btn
    end

    local function addToggle(key, text, get, set)
      local label = row(text)
      local btn
      btn = button(get() and "ON" or "OFF", function()
        set(not get())
        btn.Text = get() and "ON" or "OFF"
        label.TextColor3 = get() and Color3.fromRGB(120, 255, 190) or Color3.fromRGB(225, 225, 235)
      end, 58)
      Core.SetUIRef(key, { Set = function(_, v) btn.Text = v and "ON" or "OFF" end })
    end

    local function addNumber(text, get, set, min, max, step)
      row(text)
      local rowY = y - 28
      local value = Instance.new("TextLabel", scroll)
      value.Size = UDim2.new(0, 40, 0, 26)
      value.Position = UDim2.new(1 - 60 / 320, -4, 0, rowY)
      value.BackgroundTransparency = 1
      value.Text = tostring(get())
      value.TextColor3 = Color3.fromRGB(255, 255, 255)
      value.Font = Enum.Font.Gotham
      value.TextSize = 12

      local function shift(delta)
        local v = math.clamp(get() + delta, min, max)
        set(v)
        value.Text = tostring(math.floor(v * 100) / 100)
      end

      local minus = button("-", function() shift(-step) end, 30)
      minus.Position = UDim2.new(1 - 100 / 320, -8, 0, rowY)
      local plus = button("+", function() shift(step) end, 30)
      plus.Position = UDim2.new(1 - 30 / 320, -4, 0, rowY)
    end

    addToggle("aim", "Aimbot", function() return Config.Aimbot.Enabled end,
      function(v) Config.Aimbot.Enabled = v end)
    addToggle("alwayslock", "Always Lock", function() return Config.Aimbot.AlwaysLock end,
      function(v) Config.Aimbot.AlwaysLock = v end)
    addToggle("mousehit", "Hook Mouse Hit", function() return Config.Aimbot.HookMouseHit end,
      function(v) Config.Aimbot.HookMouseHit = v end)
    addToggle("bots", "Include Bots", function() return Config.Aimbot.IncludeBots end,
      function(v) Config.Aimbot.IncludeBots = v end)
    addNumber("FOV deg", function() return Config.Aimbot.FOV end,
      function(v) Config.Aimbot.FOV = v end, 5, 80, 1)
    addNumber("Smooth", function() return Config.Aimbot.Smoothness end,
      function(v) Config.Aimbot.Smoothness = v end, 4, 40, 1)
    addToggle("autofire", "Auto Fire", function() return Config.Aimbot.AutoFire end,
      function(v) Config.Aimbot.AutoFire = v end)
    addToggle("aimvis", "Visibility Check", function() return Config.Aimbot.CheckVisibility end,
      function(v) Config.Aimbot.CheckVisibility = v end)
    addToggle("trigger", "Trigger Bot", function() return Config.TriggerBot.Enabled end,
      function(v) Config.TriggerBot.Enabled = v end)
    addNumber("Trigger deg", function() return Config.TriggerBot.Radius end,
      function(v) Config.TriggerBot.Radius = v end, 2, 20, 1)
    addToggle("silent", "Silent Aim", function() return Config.SilentAim.Enabled end,
      function(v) Config.SilentAim.Enabled = v end)
    addToggle("esp", "ESP", function() return Config.ESP.Enabled end,
      function(v) Config.ESP.Enabled = v end)
    addToggle("lobby", "Hide In Lobby", function() return Config.ESP.HideInLobby end,
      function(v) Config.ESP.HideInLobby = v end)
    addToggle("team", "Team Check", function() return Config.ESP.TeamCheck end,
      function(v) Config.ESP.TeamCheck = v end)
    addToggle("espvis", "Visibility Check", function() return Config.ESP.VisibilityCheck end,
      function(v) Config.ESP.VisibilityCheck = v end)
    addToggle("onscreen", "On Screen Only", function() return Config.ESP.OnScreenOnly end,
      function(v) Config.ESP.OnScreenOnly = v end)
    addToggle("playersonly", "Players Only", function() return Config.ESP.PlayersOnly end,
      function(v) Config.ESP.PlayersOnly = v end)
    addToggle("boxes", "Boxes", function() return Config.ESP.Boxes end,
      function(v) Config.ESP.Boxes = v end)
    addToggle("names", "Names", function() return Config.ESP.Names end,
      function(v) Config.ESP.Names = v end)
    addToggle("health", "Health Bar", function() return Config.ESP.Health end,
      function(v) Config.ESP.Health = v end)
    addToggle("distance", "Distance", function() return Config.ESP.Distance end,
      function(v) Config.ESP.Distance = v end)
    addToggle("tracers", "Tracers", function() return Config.ESP.Tracers end,
      function(v) Config.ESP.Tracers = v end)
    addToggle("fovcircle", "FOV Circle", function() return Config.ESP.ShowFovCircle end,
      function(v) Config.ESP.ShowFovCircle = v end)
    addToggle("infjump", "Infinite Jump", function() return Config.Misc.InfiniteJump end,
      function(v) Config.Misc.InfiniteJump = v end)
    addToggle("fly", "Fly", function() return Config.Misc.Fly end,
      function(v) Config.Misc.Fly = v end)
    addNumber("Fly Speed", function() return Config.Misc.FlySpeed end,
      function(v) Config.Misc.FlySpeed = v end, 20, 300, 10)
    addToggle("noclip", "Noclip", function() return Config.Misc.Noclip end,
      function(v) Config.Misc.Noclip = v end)
    addToggle("hud", "Status HUD", function() return Config.Misc.HUD end,
      function(v) Config.Misc.HUD = v end)

    row("")
    local panicBtn = button("PANIC", Core.Panic, 280)
    panicBtn.Position = UDim2.new(0, 0, 0, y)
    y += 30
    local unloadBtn = button("UNLOAD", Core.Unload, 280)
    unloadBtn.Position = UDim2.new(0, 0, 0, y)
    y += 30

    scroll.CanvasSize = UDim2.new(0, 0, 0, y + 10)

    local open = true
    Core.Track(UserInputService.InputBegan, function(input, gpe)
      if gpe then return end
      if input.KeyCode == Enum.KeyCode[Config.UI.ToggleKey] then
        open = not open
        frame.Visible = open
      end
    end)
  end

  function UI.Init()
    local built = false
    if Config.UI.UseWindUI then
      local lib = loadWindUI()
      if lib then
        warnLog("WindUI loaded, building hub")
        built = buildWindUI(lib)
      end
    end
    if not built then
      warnLog("using lightweight panel")
      buildFallbackUI()
    end
  end

  return UI
end
