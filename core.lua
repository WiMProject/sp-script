-- Sniper Duel Hub - core engine
-- Ported targeting/ESP logic from the FREEDOM sniper-arena reference:
--   - players + bots + head rigs
--   - corpse / ragdoll / invisible rig filtering
--   - angular FOV, line-of-sight raycast, frame-rate independent smoothing
--   - head/foot projection boxes
-- Usage: local Core = loadstring(src)()(Config)

return function(Config)
  local Players = game:GetService("Players")
  local RunService = game:GetService("RunService")
  local UserInputService = game:GetService("UserInputService")
  local GuiService = game:GetService("GuiService")
  local Workspace = game:GetService("Workspace")
  local LocalPlayer = Players.LocalPlayer
  local Camera = Workspace.CurrentCamera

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
  local sweepCache = {}
  local sweepAt = 0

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

  local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
  end

  -- ==================== MODEL FILTERS ====================
  local DEAD_STATES = {
    [Enum.HumanoidStateType.Dead] = true,
    [Enum.HumanoidStateType.Physics] = true,
    [Enum.HumanoidStateType.FallingDown] = true,
    [Enum.HumanoidStateType.PlatformStanding] = true,
  }
  local CORPSE_WORDS = { "ragdoll", "corpse", "deadbody", "dead_body" }
  local HIDDEN_PARTS = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" }

  local function looksLikeCorpse(model)
    local name = string.lower(tostring(model.Name or ""))
    for _, word in ipairs(CORPSE_WORDS) do
      if string.find(name, word, 1, true) then return true end
    end
    return false
  end

  local function isHidden(model)
    local found = false
    for _, partName in ipairs(HIDDEN_PARTS) do
      local part = model:FindFirstChild(partName)
      if part and part:IsA("BasePart") then
        found = true
        if part.Transparency < 0.85 then return false end
      end
    end
    return found
  end

  local function partsOf(model)
    local head = model:FindFirstChild("Head")
    local root = model:FindFirstChild("HumanoidRootPart")
      or model:FindFirstChild("UpperTorso")
      or model:FindFirstChild("Torso")
      or model.PrimaryPart
    return head, root
  end

  local function isAliveModel(model)
    if not model or not model.Parent then return false end
    if looksLikeCorpse(model) or isHidden(model) then return false end
    local head, root = partsOf(model)
    if not root then return false end

    local hum = model:FindFirstChildOfClass("Humanoid")
    if hum then
      local player = Players:GetPlayerFromCharacter(model)
      if player then
        if hum.Health <= 0 then return false end
        if DEAD_STATES[hum:GetState()] then return false end
        return true
      end
      -- bots: a visible rig with a body part is a target
      return true
    end
    return head ~= nil
  end

  local function sweepCharacters()
    local found, seen = {}, {}
    for _, other in ipairs(Players:GetPlayers()) do
      if other ~= LocalPlayer then
        local character = other.Character
        if character and character.Parent then
          found[#found + 1] = character
          seen[character] = true
        end
      end
    end
    pcall(function()
      for _, item in ipairs(Workspace:GetDescendants()) do
        local model = nil
        if item:IsA("Humanoid") then
          model = item.Parent
        elseif item:IsA("BasePart") and item.Name == "Head" then
          model = item.Parent
        end
        if model and not seen[model] and model ~= LocalPlayer.Character and model.Parent then
          if model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
             or model:FindFirstChild("UpperTorso") then
            seen[model] = true
            found[#found + 1] = model
          end
        end
      end
    end)
    sweepCache = found
    sweepAt = tick()
    return found
  end

  local function getSweep()
    if tick() - sweepAt > 1 then sweepCharacters() end
    return sweepCache
  end

  local visCache = setmetatable({}, { __mode = "k" })
  local function canSeeCached(model, part)
    if not Config.ESP.VisibilityCheck then return true end
    local entry = visCache[model]
    local now = tick()
    if entry and now - entry.at < 0.5 then return entry.value end
    local value = canSee(model, part)
    visCache[model] = { at = now, value = value }
    return value
  end

  local rayParams = RaycastParams.new()
  rayParams.FilterType = Enum.RaycastFilterType.Exclude
  rayParams.IgnoreWater = true

  local function canSee(model, part)
    if not part then return false end
    local ignored = { model }
    if LocalPlayer.Character then ignored[#ignored + 1] = LocalPlayer.Character end
    rayParams.FilterDescendantsInstances = ignored
    local origin = Camera.CFrame.Position
    local result = Workspace:Raycast(origin, part.Position - origin, rayParams)
    if not result then return true end
    if result.Instance:IsDescendantOf(model) then return true end
    if result.Instance:IsA("BasePart") and result.Instance.Transparency >= 0.85 then return true end
    return false
  end

  local function isAlly(model)
    if not Config.TeamCheck then return false end
    local player = Players:GetPlayerFromCharacter(model)
    if not player then return false end
    if LocalPlayer.Team and player.Team then
      return LocalPlayer.Team == player.Team
    end
    return false
  end

  local function toScreen(pos)
    local p, on = Camera:WorldToScreenPoint(pos)
    return Vector2.new(p.X, p.Y), on and p.Z > 0
  end

  local function screenCenter()
    local vp = Camera.ViewportSize
    local inset = GuiService:GetGuiInset()
    return Vector2.new(vp.X / 2 + inset.X / 2, (vp.Y + inset.Y) / 2)
  end

  local function isPlayerModel(model)
    return Players:GetPlayerFromCharacter(model) ~= nil
  end

  local function distanceTo(pos)
    return (pos - Camera.CFrame.Position).Magnitude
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
            return
          end
        end
      end
    end)
    lobbyCache.value = found
    return found
  end

  local function nameOf(model)
    local player = Players:GetPlayerFromCharacter(model)
    if player then return player.Name end
    local n = tostring(model.Name or "bot")
    if #n > 20 then return string.sub(n, 1, 18) .. ".." end
    return n
  end

  -- ==================== TARGETING (ANGULAR FOV) ====================
  local function acquireTarget()
    local best, bestScore = nil, math.huge
    local origin = Camera.CFrame.Position
    local look = Camera.CFrame.LookVector
    local maxDist = Config.ESP.MaxDistance
    local fov = Config.Aimbot.FOV

    for _, model in ipairs(getSweep()) do
      if isAliveModel(model) and not isAlly(model)
         and (Config.Aimbot.IncludeBots or isPlayerModel(model)) then
        local head, root = partsOf(model)
        local aimPart = head or root
        if aimPart then
          local delta = aimPart.Position - origin
          local dist = delta.Magnitude
          if dist <= maxDist and dist > 0.1 then
            local angle = math.deg(math.acos(clamp(look:Dot(delta.Unit), -1, 1)))
            if angle <= fov then
              if not Config.Aimbot.CheckVisibility or canSee(model, aimPart) then
                local score = angle * 0.7 + (dist / maxDist) * 30
                if score < bestScore then
                  best, bestScore = { model = model, aim = aimPart, name = nameOf(model) }, score
                end
              end
            end
          end
        end
      end
    end
    return best
  end

  local function crosshairTarget()
    local best, bestAngle = nil, Config.TriggerBot.Radius
    local origin = Camera.CFrame.Position
    local look = Camera.CFrame.LookVector
    for _, model in ipairs(getSweep()) do
      if isAliveModel(model) and not isAlly(model)
         and (Config.Aimbot.IncludeBots or isPlayerModel(model)) then
        local head, root = partsOf(model)
        local aimPart = head or root
        if aimPart then
          local delta = aimPart.Position - origin
          if delta.Magnitude > 0.1 then
            local angle = math.deg(math.acos(clamp(look:Dot(delta.Unit), -1, 1)))
            if angle < bestAngle and (not Config.TriggerBot.CheckVisibility or canSee(model, aimPart)) then
              best, bestAngle = model, angle
            end
          end
        end
      end
    end
    return best
  end

  -- ==================== ESP ====================
  local espCache = setmetatable({}, { __mode = "k" })

  local function hideAll(e)
    for _, obj in pairs(e) do pcall(function() obj.Visible = false end) end
  end

  local function newESP()
    local square = Drawing.new("Square")
    square.Thickness = 1
    square.Filled = true

    local name = Drawing.new("Text")
    name.Size = 13
    name.Center = true
    safeSet(name, "Outline", true)

    local hpBg = Drawing.new("Square")
    hpBg.Thickness = 0
    hpBg.Filled = true
    hpBg.Color = Color3.fromRGB(8, 9, 12)
    hpBg.Transparency = 0.45

    local hp = Drawing.new("Square")
    hp.Thickness = 0
    hp.Filled = true

    local dist = Drawing.new("Text")
    dist.Size = 12
    dist.Center = true
    safeSet(dist, "Outline", true)
    dist.Color = Color3.fromRGB(210, 210, 210)

    local tracer = Drawing.new("Line")
    tracer.Thickness = 1
    tracer.Color = Color3.fromRGB(255, 255, 255)
    tracer.Transparency = 0.7

    return { square = square, name = name, hpBg = hpBg, hp = hp, dist = dist, tracer = tracer }
  end

  local function updateESP()
    local show = Config.ESP.Enabled and not (Config.ESP.HideInLobby and inLobby())
    local active = {}

    if show then
      local vp = Camera.ViewportSize
      local models = getSweep()
      for _, model in ipairs(models) do
        if model.Parent and model ~= LocalPlayer.Character and not looksLikeCorpse(model)
           and (not Config.ESP.PlayersOnly or isPlayerModel(model)) then
          local head, root = partsOf(model)
          local anchor = head or root
          if anchor and anchor.Parent then
            local headHidden = (not head) or head.Transparency >= 0.85
            local bodyHidden = (not root) or root.Transparency >= 0.85
            if not (headHidden and bodyHidden) then
              local dist = distanceTo(anchor.Position)
              if dist <= Config.ESP.MaxDistance
                 and canSeeCached(model, anchor) then
                local screen, on = toScreen(anchor.Position)
                if on and screen.X > -200 and screen.X < vp.X + 200
                   and screen.Y > -200 and screen.Y < vp.Y + 200 then
                  local e = espCache[model]
                  if not e then e = newESP(); espCache[model] = e end

                  local headSP, hOn = toScreen((head or anchor).Position + Vector3.new(0, 0.5, 0))
                  local footSP, fOn = toScreen((root or anchor).Position - Vector3.new(0, 2.2, 0))
                  if hOn and fOn then
                    local height = math.abs(footSP.Y - headSP.Y)
                    local width = height * 0.5
                    if height > 8 and height < vp.Y * 1.2 then
                      local top = math.min(headSP.Y, footSP.Y)
                      local left = headSP.X - width / 2
                      local color = isAlly(model) and Config.ESP.AllyColor or Config.ESP.EnemyColor
                      local hum = model:FindFirstChildOfClass("Humanoid")
                      local hpFrac = hum and clamp(hum.Health / hum.MaxHealth, 0, 1) or 1

                      active[model] = true
                      e.square.Visible = Config.ESP.Boxes
                      e.square.Position = Vector2.new(left, top)
                      e.square.Size = Vector2.new(width, height)
                      e.square.Color = color
                      e.square.Transparency = Config.ESP.Fill

                      e.name.Visible = Config.ESP.Names
                      e.name.Text = nameOf(model)
                      e.name.Position = Vector2.new(left + width / 2, top - 16)
                      e.name.Color = color

                      e.hpBg.Visible = Config.ESP.Health
                      e.hpBg.Position = Vector2.new(left - 6, top)
                      e.hpBg.Size = Vector2.new(4, height)
                      e.hp.Visible = Config.ESP.Health
                      e.hp.Position = e.hpBg.Position + Vector2.new(0, height * (1 - hpFrac))
                      e.hp.Size = Vector2.new(4, height * hpFrac)
                      e.hp.Color = Color3.fromRGB(60 + 195 * (1 - hpFrac), 195 * hpFrac, 60)

                      e.dist.Visible = Config.ESP.Distance
                      e.dist.Text = tostring(math.floor(dist / 3.571)) .. "m"
                      e.dist.Position = Vector2.new(left + width / 2, top + height + 10)
                      e.dist.Color = color

                      e.tracer.Visible = Config.ESP.Tracers
                      e.tracer.From = screenCenter()
                      e.tracer.To = Vector2.new(left + width / 2, top + height)
                      e.tracer.Color = color
                    end
                  end
                end
              end
            end
          end
        end
      end
    end

    for model, e in pairs(espCache) do
      if not active[model] then hideAll(e) end
    end
  end

  -- ==================== SHOOTING ====================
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

  -- ==================== SILENT AIM ====================
  if typeof(hookmetamethod) == "function" and typeof(getnamecallmethod) == "function" then
    local oldNamecall
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
      if not destroyed and Config.SilentAim.Enabled and CurrentTarget then
        local method = getnamecallmethod()
        if method == "FireServer" or method == "InvokeServer" then
          local args = { ... }
          local part = CurrentTarget.aim
          if part and part.Parent then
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
           and CurrentTarget and CurrentTarget.aim and CurrentTarget.aim.Parent then
          return CFrame.new(CurrentTarget.aim.Position)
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

  local fovCircle = Drawing.new("Circle")
  fovCircle.Thickness = 1
  fovCircle.NumSides = 64
  fovCircle.Filled = false
  fovCircle.Transparency = 0.5
  fovCircle.Color = Color3.fromRGB(124, 255, 138)
  fovCircle.Visible = false

  local function updateFovCircle()
    local on = Config.ESP.ShowFovCircle and Config.Aimbot.Enabled and not inLobby()
    fovCircle.Visible = on
    if not on then return end
    local vp = Camera.ViewportSize
    local halfFov = math.max(math.rad(Camera.FieldOfView) / 2, 0.01)
    local radius = math.tan(math.rad(Config.Aimbot.FOV)) * (vp.Y / 2) / math.tan(halfFov)
    fovCircle.Position = screenCenter()
    fovCircle.Radius = clamp(radius, 4, vp.Y)
  end

  local lastHUDText = ""
  local function updateHUD()
    hud.Visible = Config.Misc.HUD
    if not Config.Misc.HUD then return end
    local function flag(on) return on and "ON" or "OFF" end
    local text = string.format(
      "SNIPER DUEL  |  Aim %s  Trigger %s  ESP %s  Silent %s  Fly %s  Noclip %s\nTarget: %s",
      flag(Config.Aimbot.Enabled), flag(Config.TriggerBot.Enabled), flag(Config.ESP.Enabled),
      flag(Config.SilentAim.Enabled), flag(Config.Misc.Fly), flag(Config.Misc.Noclip),
      CurrentTarget and CurrentTarget.name or "-"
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
  track(RunService.RenderStepped, function(dt)
    if destroyed then return end
    local now = tick()
    tickCount += 1
    if now >= nextDiag then
      nextDiag = now + 10
      warnLog("CORE OK ticks=" .. tickCount .. " models=" .. #getSweep()
        .. " aim=" .. tostring(Config.Aimbot.Enabled)
        .. " esp=" .. tostring(Config.ESP.Enabled)
        .. " target=" .. (CurrentTarget and CurrentTarget.name or "-"))
    end
    mousePos = UserInputService:GetMouseLocation()

    if Config.Aimbot.Enabled and not inLobby() and (Config.Aimbot.AlwaysLock or isAiming()) then
      CurrentTarget = acquireTarget()
      if CurrentTarget then
        local pos = Camera.CFrame.Position
        local desired = CFrame.lookAt(pos, CurrentTarget.aim.Position)
        local alpha = 1 - math.exp(-Config.Aimbot.Smoothness * dt)
        lockCFrame = Camera.CFrame:Lerp(desired, clamp(alpha, 0, 1))
        Camera.CFrame = lockCFrame
        if Config.Aimbot.AutoFire then fireShot(Config.Aimbot.FireDelay) end
      else
        lockCFrame = nil
      end
    else
      CurrentTarget = nil
      lockCFrame = nil
    end

    if Config.TriggerBot.Enabled and not inLobby() and crosshairTarget() then
      fireShot(Config.TriggerBot.Delay)
    end

    if now - lastEspUpdate >= 1 / 30 then
      lastEspUpdate = now
      updateESP()
    end
    updateHUD()
    updateFovCircle()
  end)

  track(RunService.Heartbeat, function()
    if destroyed or not lockCFrame then return end
    Camera.CFrame = lockCFrame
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
    lockCFrame = nil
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
    for model, e in pairs(espCache) do
      for _, obj in pairs(e) do pcall(function() obj:Remove() end) end
      espCache[model] = nil
    end
    pcall(function() hud:Remove() end)
    pcall(function() fovCircle:Remove() end)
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
