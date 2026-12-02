-- Sniper Duel Hub - core engine
-- Usage: local Core = loadstring(src)()(Config)

return function(Config)
  local Players = game:GetService("Players")
  local RunService = game:GetService("RunService")
  local UserInputService = game:GetService("UserInputService")
  local LocalPlayer = Players.LocalPlayer
  local Camera = workspace.CurrentCamera

  local Core = { Config = Config }

  local uiRefs = {}
  local connections = {}
  local destroyed = false
  local flyBody = nil
  local uiRoot = nil
  local windLib = nil

  local mousePos = Vector2.new(0, 0)
  local CurrentTarget = nil
  local lastShot = 0
  local lockCFrame = nil

  local function track(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
  end

  local function warnLog(msg)
    pcall(warn, "[SniperDuelHub] " .. tostring(msg))
  end

  local function safeSet(obj, prop, value)
    pcall(function() obj[prop] = value end)
  end

  local function syncToggle(key, value)
    local ref = uiRefs[key]
    if ref then pcall(function() ref:Set(value) end) end
  end

  function Core.Track(signal, fn) return track(signal, fn) end
  function Core.Warn(msg) warnLog(msg) end
  function Core.SetUIRef(key, obj) uiRefs[key] = obj end
  function Core.SetUIRoot(root) uiRoot = root end
  function Core.SetWindLib(lib) windLib = lib end
  function Core.SyncToggle(key, value) syncToggle(key, value) end

  -- ==================== HELPERS ====================
  local function isAlive(plr)
    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    return hum ~= nil and hum.Health > 0
  end

  local function isEnemy(plr)
    if not Config.ESP.TeamCheck then return true end
    local myTeam, theirTeam = LocalPlayer.Team, plr.Team
    if not myTeam or not theirTeam then return true end
    return myTeam ~= theirTeam
  end

  local function getAimPart(plr)
    local char = plr.Character
    if not char then return nil end
    return char:FindFirstChild(Config.Aimbot.TargetPart) or char:FindFirstChild("HumanoidRootPart")
  end

  local function toScreen(pos)
    local p, onScreen = Camera:WorldToScreenPoint(pos)
    return Vector2.new(p.X, p.Y), onScreen and p.Z > 0
  end

  local function distanceTo(pos)
    return (pos - Camera.CFrame.Position).Magnitude
  end

  local function crosshairPos()
    return Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
  end

  local function visible(pos, targetChar)
    local origin = Camera.CFrame.Position
    local delta = pos - origin
    local ray = Ray.new(origin, delta.Unit * delta.Magnitude)
    local hit = workspace:FindPartOnRayWithIgnoreList(ray, { LocalPlayer.Character, Camera })
    if not hit then return true end
    if targetChar and hit:IsDescendantOf(targetChar) then return true end
    return false
  end

  local function fireShot(delay)
    local now = tick()
    if now - lastShot < delay then return end
    lastShot = now
    local function doFire()
      pcall(function()
        if typeof(mouse1click) == "function" then
          mouse1click()
        elseif typeof(mouse1press) == "function" then
          mouse1press()
          mouse1release()
        end
      end)
      pcall(function()
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool and typeof(tool.Activate) == "function" then tool:Activate() end
      end)
    end
    if typeof(task) == "table" and typeof(task.defer) == "function" then
      task.defer(doFire)
    else
      doFire()
    end
  end

  local function isAiming()
    if Config.Aimbot.AimKey == "RightMouse" then
      return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end
    return UserInputService:IsKeyDown(Enum.KeyCode[Config.Aimbot.AimKey])
  end

  -- ==================== TARGETING ====================
  local function acquireTarget()
    local best, bestScore = nil, Config.Aimbot.FOV
    local aimPoint = (Config.Aimbot.AlwaysLock or isAiming()) and crosshairPos() or mousePos
    for _, plr in ipairs(Players:GetPlayers()) do
      if plr ~= LocalPlayer and isAlive(plr) and isEnemy(plr) then
        local part = getAimPart(plr)
        if part then
          local sp, onScreen = toScreen(part.Position)
          if onScreen then
            local score = (sp - aimPoint).Magnitude
            if score < bestScore
               and (not Config.Aimbot.CheckVisibility or visible(part.Position, plr.Character)) then
              best, bestScore = plr, score
            end
          end
        end
      end
    end
    return best
  end

  local function crosshairTarget()
    local best, bestScore = nil, Config.TriggerBot.Radius
    local aimPoint = crosshairPos()
    for _, plr in ipairs(Players:GetPlayers()) do
      if plr ~= LocalPlayer and isAlive(plr) and isEnemy(plr) then
        local part = getAimPart(plr)
        if part then
          local sp, onScreen = toScreen(part.Position)
          if onScreen then
            local score = (sp - aimPoint).Magnitude
            if score < bestScore
               and (not Config.TriggerBot.CheckVisibility or visible(part.Position, plr.Character)) then
              best, bestScore = plr, score
            end
          end
        end
      end
    end
    return best
  end

  -- ==================== ESP ====================
  local espCache = {}

  local function hideAll(e)
    for _, obj in pairs(e) do obj.Visible = false end
  end

  local lobbyButton = nil
  local lobbyCache = { value = false, at = 0 }
  local function inLobby()
    if lobbyButton then
      if lobbyButton.Parent then return lobbyButton.Visible end
      lobbyButton = nil
    end

    local now = tick()
    if now - lobbyCache.at < 3 then return lobbyCache.value end
    lobbyCache.at = now

    local found = false
    pcall(function()
      for _, gui in ipairs(LocalPlayer.PlayerGui:GetDescendants()) do
        if gui:IsA("TextButton") or gui:IsA("TextLabel") then
          local t = tostring(gui.Text or ""):upper():gsub("%s+", "")
          if t == "BERMAIN" or t == "PLAY" or t == "PLAYAGAIN" or t == "MAINLAGI" then
            found = true
            lobbyButton = gui
            break
          end
        end
      end
    end)
    lobbyCache.value = found
    return found
  end

  local function projectBox(char)
    local points = {}
    local function addPart(name, yOffset)
      local p = char:FindFirstChild(name)
      if p and p:IsA("BasePart") then
        local sp, on = toScreen(p.Position + Vector3.new(0, yOffset or 0, 0))
        if on then table.insert(points, sp) end
      end
    end

    addPart("Head", 0.35)
    addPart("Head", -0.35)
    addPart("UpperTorso")
    addPart("LowerTorso")
    addPart("Torso")
    addPart("HumanoidRootPart")
    addPart("LeftFoot", -0.2)
    addPart("RightFoot", -0.2)
    addPart("Left Leg", -0.5)
    addPart("Right Leg", -0.5)

    if #points < 2 then return nil end

    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for _, sp in ipairs(points) do
      minX = math.min(minX, sp.X)
      minY = math.min(minY, sp.Y)
      maxX = math.max(maxX, sp.X)
      maxY = math.max(maxY, sp.Y)
    end

    local w, h = maxX - minX, maxY - minY
    local vp = Camera.ViewportSize
    if w < 4 or h < 8 or w > vp.X * 0.6 or h > vp.Y * 1.2 then return nil end
    return Vector2.new(minX, minY), Vector2.new(w, h)
  end

  local function newESP(plr)
    local square = Drawing.new("Square")
    square.Thickness = 1
    square.Filled = true

    local name = Drawing.new("Text")
    name.Size = 15
    name.Center = false
    safeSet(name, "Outline", true)

    local hpBg = Drawing.new("Square")
    hpBg.Thickness = 1
    hpBg.Filled = true
    hpBg.Color = Color3.fromRGB(20, 20, 20)

    local hp = Drawing.new("Square")
    hp.Thickness = 1
    hp.Filled = true

    local dist = Drawing.new("Text")
    dist.Size = 13
    dist.Center = false
    safeSet(dist, "Outline", true)
    dist.Color = Color3.fromRGB(210, 210, 210)

    local tracer = Drawing.new("Line")
    tracer.Thickness = 1
    tracer.Color = Color3.fromRGB(255, 255, 255)
    tracer.Transparency = 0.45

    espCache[plr] = { square = square, name = name, hpBg = hpBg, hp = hp, dist = dist, tracer = tracer }
  end

  local function clearESP(plr)
    local e = espCache[plr]
    if not e then return end
    for _, obj in pairs(e) do obj:Remove() end
    espCache[plr] = nil
  end

  local function updateESP()
    local show = Config.ESP.Enabled and not (Config.ESP.HideInLobby and inLobby())

    for _, plr in ipairs(Players:GetPlayers()) do
      local e = espCache[plr]
      if not show or plr == LocalPlayer or not isAlive(plr) or not isEnemy(plr) then
        if e then hideAll(e) end
        continue
      end

      if not e then
        newESP(plr)
        e = espCache[plr]
      end

      local char = plr.Character
      local hrp = char and char:FindFirstChild("HumanoidRootPart")
      local hum = char and char:FindFirstChildOfClass("Humanoid")
      if not hrp or not hum then
        hideAll(e)
        continue
      end

      local dist = distanceTo(hrp.Position)
      local hrpSp, hrpOn = toScreen(hrp.Position)
      local vp = Camera.ViewportSize
      local inView = hrpOn and hrpSp.X >= -40 and hrpSp.X <= vp.X + 40
        and hrpSp.Y >= -40 and hrpSp.Y <= vp.Y + 40
      local boxPos, boxSize = projectBox(char)
      if dist > Config.ESP.MaxDistance or not boxPos
         or (Config.ESP.OnScreenOnly and not inView)
         or (Config.ESP.VisibilityCheck and not visible(hrp.Position, char)) then
        hideAll(e)
        continue
      end

      local w, h = boxSize.X, boxSize.Y
      local color = isEnemy(plr) and Config.ESP.EnemyColor or Config.ESP.AllyColor

      e.square.Visible = Config.ESP.Boxes
      e.square.Position = boxPos
      e.square.Size = boxSize
      e.square.Color = color
      e.square.Transparency = Config.ESP.Fill

      e.name.Visible = Config.ESP.Names
      e.name.Text = plr.Name
      e.name.Position = Vector2.new(boxPos.X, boxPos.Y - 18)
      e.name.Color = color

      local hpFrac = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
      e.hpBg.Visible = Config.ESP.Health
      e.hpBg.Position = Vector2.new(boxPos.X - 6, boxPos.Y)
      e.hpBg.Size = Vector2.new(4, h)
      e.hp.Visible = Config.ESP.Health
      e.hp.Position = e.hpBg.Position + Vector2.new(0, h * (1 - hpFrac))
      e.hp.Size = Vector2.new(4, h * hpFrac)
      e.hp.Color = Color3.fromRGB(60 + 195 * (1 - hpFrac), 195 * hpFrac, 60)

      e.dist.Visible = Config.ESP.Distance
      e.dist.Text = tostring(math.floor(dist)) .. "m"
      e.dist.Position = Vector2.new(boxPos.X, boxPos.Y + h + 2)

      e.tracer.Visible = Config.ESP.Tracers
      e.tracer.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
      e.tracer.To = Vector2.new(boxPos.X + w / 2, boxPos.Y + h)
      e.tracer.Color = color
    end
  end

  -- ==================== SILENT AIM ====================
  if typeof(hookmetamethod) == "function" and typeof(getnamecallmethod) == "function" then
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
      if not destroyed and Config.SilentAim.Enabled and CurrentTarget and isAlive(CurrentTarget) then
        local method = getnamecallmethod()
        if method == "FireServer" or method == "InvokeServer" then
          local args = { ... }
          local part = getAimPart(CurrentTarget)
          if part then
            local function rewrite(v, depth)
              if depth > 3 then return v end
              local t = typeof(v)
              if t == "Vector3" and distanceTo(v) > 3 then
                return part.Position
              elseif t == "CFrame" then
                return CFrame.new(part.Position, part.Position + (Camera.CFrame.Position - part.Position).Unit)
              elseif t == "table" then
                for k, child in pairs(v) do v[k] = rewrite(child, depth + 1) end
              end
              return v
            end
            for i, v in pairs(args) do args[i] = rewrite(v, 0) end
          end
          return oldNamecall(self, unpack(args))
        end
      end
      return oldNamecall(self, ...)
    end)
  end

  -- ==================== MOUSE.HIT HOOK ====================
  if Config.Aimbot.HookMouseHit and typeof(hookmetamethod) == "function" then
    local mouseObj = LocalPlayer:GetMouse()
    local oldIndex
    local hooked = pcall(function()
      oldIndex = hookmetamethod(mouseObj, "__index", function(self, key)
        if key == "Hit" and not destroyed and Config.Aimbot.Enabled
           and CurrentTarget and isAlive(CurrentTarget) and not inLobby() then
          local part = getAimPart(CurrentTarget)
          if part then return CFrame.new(part.Position) end
        end
        return oldIndex(self, key)
      end)
    end)
    if not hooked then warnLog("mouse.Hit hook tidak tersedia") end
  end

  -- ==================== MOVEMENT ====================
  track(RunService.Heartbeat, function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
      if Config.Misc.WalkSpeed > 0 then hum.WalkSpeed = Config.Misc.WalkSpeed end
      if Config.Misc.JumpPower > 0 then hum.JumpPower = Config.Misc.JumpPower end
    end

    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if Config.Misc.Fly and hrp then
      if not flyBody or flyBody.Parent ~= hrp then
        flyBody = Instance.new("BodyVelocity", hrp)
        flyBody.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        flyBody.P = 1e5
      end
      local move = Vector3.new()
      if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += Camera.CFrame.LookVector end
      if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= Camera.CFrame.LookVector end
      if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= Camera.CFrame.RightVector end
      if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += Camera.CFrame.RightVector end
      if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0, 1, 0) end
      if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.new(0, 1, 0) end
      if move.Magnitude > 0 then move = move.Unit end
      flyBody.Velocity = move * Config.Misc.FlySpeed
    elseif flyBody then
      flyBody:Destroy()
      flyBody = nil
    end
  end)

  local noclipChar = nil
  local noclipParts = {}
  local lastNoclip = 0
  track(RunService.Stepped, function()
    if not Config.Misc.Noclip then return end
    local now = tick()
    if now - lastNoclip < 1 / 30 then return end
    lastNoclip = now

    local char = LocalPlayer.Character
    if not char then return end
    if char ~= noclipChar then
      noclipChar = char
      noclipParts = {}
      for _, obj in ipairs(char:GetDescendants()) do
        if obj:IsA("BasePart") then table.insert(noclipParts, obj) end
      end
    end
    for _, part in ipairs(noclipParts) do
      if part.Parent and part.CanCollide then part.CanCollide = false end
    end
  end)

  track(UserInputService.JumpRequest, function()
    if not Config.Misc.InfiniteJump then return end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
  end)

  -- ==================== HUD ====================
  local hud = Drawing.new("Text")
  hud.Size = 15
  hud.Position = Vector2.new(12, 78)
  hud.Color = Color3.fromRGB(120, 255, 190)
  safeSet(hud, "Outline", true)
  hud.Visible = true

  local lastHUDText = ""
  local function updateHUD()
    hud.Visible = Config.Misc.HUD
    if not Config.Misc.HUD then return end
    local function flag(on) return on and "ON" or "OFF" end
    local targetName = CurrentTarget and CurrentTarget.Name or "-"
    local text = string.format(
      "SNIPER DUEL  |  Aim %s  Trigger %s  ESP %s  Silent %s  Fly %s  Noclip %s\nTarget: %s",
      flag(Config.Aimbot.Enabled), flag(Config.TriggerBot.Enabled), flag(Config.ESP.Enabled),
      flag(Config.SilentAim.Enabled), flag(Config.Misc.Fly), flag(Config.Misc.Noclip), targetName
    )
    if text ~= lastHUDText then
      lastHUDText = text
      hud.Text = text
    end
  end

  -- ==================== INPUT ====================
  track(UserInputService.InputBegan, function(input, gpe)
    if gpe then return end
    local key = input.KeyCode.Name
    if key == "L" then
      Config.Aimbot.Enabled = not Config.Aimbot.Enabled
      syncToggle("aim", Config.Aimbot.Enabled)
    elseif key == "G" then
      Config.TriggerBot.Enabled = not Config.TriggerBot.Enabled
      syncToggle("trigger", Config.TriggerBot.Enabled)
    elseif key == "E" then
      Config.ESP.Enabled = not Config.ESP.Enabled
      syncToggle("esp", Config.ESP.Enabled)
    elseif key == "V" then
      Config.SilentAim.Enabled = not Config.SilentAim.Enabled
      syncToggle("silent", Config.SilentAim.Enabled)
    elseif key == "F" then
      Config.Misc.Fly = not Config.Misc.Fly
      syncToggle("fly", Config.Misc.Fly)
    elseif key == "N" then
      Config.Misc.Noclip = not Config.Misc.Noclip
      syncToggle("noclip", Config.Misc.Noclip)
    end
  end)

  -- ==================== MAIN LOOP ====================
  local lastEspUpdate = 0
  local tickCount = 0
  local nextDiag = 0
  track(RunService.RenderStepped, function()
    if destroyed then return end
    local now = tick()
    tickCount += 1
    if now >= nextDiag then
      nextDiag = now + 10
      warnLog("CORE OK ticks=" .. tickCount .. " players=" .. #Players:GetPlayers()
        .. " aim=" .. tostring(Config.Aimbot.Enabled)
        .. " trigger=" .. tostring(Config.TriggerBot.Enabled)
        .. " esp=" .. tostring(Config.ESP.Enabled)
        .. " target=" .. (CurrentTarget and CurrentTarget.Name or "-")
        .. " crosshair=" .. tostring(crosshairTarget() ~= nil))
    end
    mousePos = UserInputService:GetMouseLocation()

    if Config.Aimbot.Enabled and not inLobby() and (Config.Aimbot.AlwaysLock or isAiming()) then
      local target = acquireTarget()
      CurrentTarget = target
      if target then
        local part = getAimPart(target)
        if part then
          local pos = Camera.CFrame.Position
          local goal = CFrame.new(pos, pos + (part.Position - pos).Unit)
          lockCFrame = Camera.CFrame:Lerp(goal, Config.Aimbot.Smoothness)
          Camera.CFrame = lockCFrame
        end
      else
        lockCFrame = nil
      end
      if Config.Aimbot.AutoFire then fireShot(Config.Aimbot.FireDelay) end
    else
      CurrentTarget = nil
      lockCFrame = nil
    end

    if Config.TriggerBot.Enabled and crosshairTarget() then
      fireShot(Config.TriggerBot.Delay)
    end

    if now - lastEspUpdate >= 1 / 45 then
      lastEspUpdate = now
      updateESP()
    end
    updateHUD()
  end)

  track(RunService.Heartbeat, function()
    if destroyed or not lockCFrame then return end
    if Config.Aimbot.Enabled and not inLobby() and (Config.Aimbot.AlwaysLock or isAiming()) then
      Camera.CFrame = lockCFrame
    end
  end)

  for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= LocalPlayer then newESP(plr) end
  end
  track(Players.PlayerAdded, function(plr)
    if plr ~= LocalPlayer then newESP(plr) end
  end)
  track(Players.PlayerRemoving, function(plr)
    clearESP(plr)
  end)
  track(workspace:GetPropertyChangedSignal("CurrentCamera"), function()
    Camera = workspace.CurrentCamera
  end)

  -- ==================== PANIC / UNLOAD ====================
  local function panic()
    Config.Aimbot.Enabled = false
    Config.TriggerBot.Enabled = false
    Config.SilentAim.Enabled = false
    Config.ESP.Enabled = false
    Config.Misc.Fly = false
    Config.Misc.Noclip = false
    Config.Misc.InfiniteJump = false
    Config.Misc.WalkSpeed = 0
    Config.Misc.JumpPower = 0
    CurrentTarget = nil
    if flyBody then flyBody:Destroy(); flyBody = nil end
    for _, e in pairs(espCache) do hideAll(e) end
    for key in pairs(uiRefs) do syncToggle(key, false) end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum then
      hum.WalkSpeed = 16
      hum.JumpPower = 50
    end
  end

  local function unload()
    if destroyed then return end
    destroyed = true
    panic()
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for plr in pairs(espCache) do clearESP(plr) end
    pcall(function() hud:Remove() end)
    pcall(function() if uiRoot and uiRoot.Destroy then uiRoot:Destroy() end end)
    pcall(function() if uiRoot and uiRoot.Close then uiRoot:Close() end end)
    if windLib then
      pcall(function() if windLib.ScreenGui then windLib.ScreenGui:Destroy() end end)
    end
    rawset(_G, "__SniperDuelHubActive", nil)
    rawset(_G, "__SniperDuelHubCore", nil)
    pcall(collectgarbage, "collect")
  end

  function Core.Panic() panic() end
  function Core.Unload() unload() end
  function Core.Start() destroyed = false end

  return Core
end
