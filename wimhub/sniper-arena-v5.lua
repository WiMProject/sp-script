-- WIM Hub - Sniper Arena (Arcade)
-- Remod of the BPHub arcade script, rebranded and self-hosted.
-- Loader: https://raw.githubusercontent.com/WiMProject/sp-script/main/wimhub/sniper-arena-loader.lua
local SCRIPT_URL = "https://raw.githubusercontent.com/WiMProject/sp-script/main/wimhub/sniper-arena-v5.lua"
local VER = "2026.10.17-arcade"

if not game:IsLoaded() then game.Loaded:Wait() end
while not game:GetService("Players").LocalPlayer do task.wait() end

local Hs = game:GetService("HttpService")
local mk = "__wim_arc"

do
    local g = getgenv()
    local prev = g[mk]
    if type(prev) == "function" then pcall(prev) end
    for k, v in pairs(g) do
        if type(k) == "string" and #k == 13 and k:match("^_%x+$") and type(v) == "function" then
            pcall(v)
            g[k] = nil
        end
    end
end
getgenv()[mk] = function() end

-- Flow's cloneref returns a distinct Instance reference; some methods
-- (GetAttributeChangedSignal, IsA, task.delay helpers) error on it.
-- Use the original services directly.
local gclone = function(x) return x end
local function httpGet(url)
    local fn = game.HttpGet
    if type(fn) == "function" then
        local ok, body = pcall(fn, game, url)
        if ok and type(body) == "string" then return body end
    end
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if ok then return body end
    return nil
end
local svcCache = setmetatable({}, {
    __index = function(t, k)
        local ok, s = pcall(function() return gclone(game:GetService(k)) end)
        if ok and s then rawset(t, k, s); return s end
    end,
})

local plrs = svcCache.Players
local run = svcCache.RunService
local uis = svcCache.UserInputService
local ws = svcCache.Workspace
local rs = svcCache.ReplicatedStorage
local ts = svcCache.TeleportService
local sg = svcCache.StarterGui
local Lighting = svcCache.Lighting
local lp = plrs.LocalPlayer
local cam = ws.CurrentCamera
local vim = svcCache.VirtualInputManager
local vu = svcCache.VirtualUser

local hookfn = hookfunction or replaceclosure or detourfunction
local hookmm = hookmetamethod
local getrmt = getrawmetatable or (debug and debug.getmetatable)
local setro = setreadonly or make_writeable or function() end
local newcc = newcclosure or function(f) return f end
local chkc = checkcaller or function() return false end
local setidf = setthreadidentity or setidentity or function() end
local reqfn = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
local wfile = writefile
local rfile = readfile
local ifile = isfile
local dfile = delfile
local setclip = setclipboard or toclipboard
local qt = function() end -- dimatikan: Flow mengeksekusi queued code segera -> recursive reload
local idex = identifyexecutor or function() return "unknown", "0" end

local execName = select(1, pcall(idex)) and ({pcall(idex)})[2] or "unknown"
if type(execName) ~= "string" then execName = "unknown" end
execName = string.lower(execName)
local onPotassium = execName:find("potassium") ~= nil

local mobile = uis.TouchEnabled and not uis.KeyboardEnabled
local hasKb = uis.KeyboardEnabled

local hasDraw = type(Drawing) == "table" and type(Drawing.new) == "function"
local hasHui = type(gethui) == "function"
local uiroot = (hasHui and gethui()) or gclone(svcCache.CoreGui)

local sunc = 0
for _, s in {"hookfunction","hookmetamethod","getconnections","getrawmetatable","setrawmetatable","getgc","getgenv","getrenv","getnilinstances","newcclosure","checkcaller","getnamecallmethod"} do
    if type(_G[s] or getfenv()[s]) == "function" then sunc = sunc + 1 end
end
sunc = sunc / 12

local tier = (mobile and (sunc >= 0.75 and "mobile-high" or "mobile-low"))
    or (sunc >= 0.9 and "pc-high" or "pc-low")

local tcfg = ({
    ["pc-high"]     = { refreshHz = 60, drawCap = math.huge, acrylic = true },
    ["pc-low"]      = { refreshHz = 45, drawCap = 60, acrylic = true },
    ["mobile-high"] = { refreshHz = 30, drawCap = 30, acrylic = false },
    ["mobile-low"]  = { refreshHz = 20, drawCap = 12, acrylic = false },
})[tier]

local Reg = { hooks = {}, mm = {}, conns = {}, inst = {}, draws = {} }
local Guard = {}
local function guard(name, install)
    Guard[#Guard + 1] = { name = name, install = install, check = nil, fixes = 0 }
end
local loadT = os.clock()
local function safeReq(mod)
    if typeof(mod) ~= "Instance" or not mod:IsA("ModuleScript") or not game:IsLoaded() then return nil end
    local ready = os.clock() - loadT > 45
    if not ready and type(getloadedmodules) == "function" then
        local ok, list = pcall(getloadedmodules)
        if ok and type(list) == "table" then
            local fn = mod:GetFullName()
            for _, x in list do
                if x == mod or (typeof(x) == "Instance" and x:GetFullName() == fn) then ready = true break end
            end
        else
            ready = os.clock() - loadT > 12
        end
    elseif not ready then
        ready = os.clock() - loadT > 12
    end
    if not ready then return nil end
    local ok, m = pcall(require, mod)
    if ok then return m end
    return nil
end

local function regCon(sig, cb)
    if not sig then return nil end
    local ok, c = pcall(function() return sig:Connect(cb) end)
    if not ok or not c then
        ok, c = pcall(function() return sig:connect(cb) end)
    end
    if ok and c then Reg.conns[#Reg.conns+1] = c end
    return c
end

local instN = 0
local function regInst(x)
    Reg.inst[x] = true
    instN = instN + 1
    if instN % 150 == 0 then
        for i in Reg.inst do
            if typeof(i) ~= "Instance" or not i.Parent then Reg.inst[i] = nil end
        end
    end
    return x
end

local function regDraw(d)
    Reg.draws[d] = true
    return d
end

local function reqSafe(opts)
    local fn = reqfn
    if fn then
        local ok, r = pcall(fn, opts)
        if ok then return r end
    end
    local ok, body = pcall(game.HttpGet, game, opts.Url)
    if ok then return { StatusCode = 200, Body = body, Success = true } end
    return { StatusCode = 0, Body = "", Success = false }
end

local function writeS(path, data)
    if wfile then pcall(wfile, path, data) end
end

local function readS(path)
    if ifile and rfile and pcall(ifile, path) and ifile(path) then
        local ok, r = pcall(rfile, path)
        if ok then return r end
    end
end

local function newGuid(len)
    local g = Hs:GenerateGUID(false):gsub("-", "")
    return g:sub(1, len or 10)
end

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function v2(a, b) return Vector2.new(a, b) end

local function hum(p)
    local c = p and p.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function hrpOf(p)
    local c = p and p.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function ramp(target, prop, dest, dur)
    local start = target[prop]
    local t0 = os.clock()
    local c
    c = run.Heartbeat:Connect(function()
        local a = math.min((os.clock() - t0) / dur, 1)
        pcall(function() target[prop] = start + (dest - start) * a end)
        if a >= 1 and c then c:Disconnect() end
    end)
    Reg.conns[#Reg.conns+1] = c
end

local shimGui
local shimDirty = {}
local function shimRoot()
    if shimGui and shimGui.Parent then return shimGui end
    shimGui = Instance.new("ScreenGui")
    shimGui.Name = newGuid(10)
    shimGui.IgnoreGuiInset = true
    shimGui.ResetOnSpawn = false
    shimGui.DisplayOrder = 999
    shimGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
    shimGui.Parent = uiroot
    regInst(shimGui)
    local bindName = "bp" .. newGuid(8)
    run:BindToRenderStep(bindName, Enum.RenderPriority.Last.Value + 10, function()
        for o, f in shimDirty do
            shimDirty[o] = nil
            pcall(f)
        end
    end)
    Reg.conns[#Reg.conns+1] = { Connected = true, Disconnect = function() pcall(run.UnbindFromRenderStep, run, bindName) end }
    return shimGui
end

local function shimLine(f, a, b, t)
    local d = b - a
    f.Position = UDim2.fromOffset((a.X + b.X) * 0.5, (a.Y + b.Y) * 0.5)
    f.Size = UDim2.fromOffset(d.Magnitude, t)
    f.Rotation = math.deg(math.atan2(d.Y, d.X))
end

local function shimDraw(kind)
    local P = {
        Visible = false, Color = Color3.new(1, 1, 1), Transparency = 1, Thickness = 1, Filled = false,
        Position = Vector2.zero, Size = kind == "Text" and 13 or Vector2.zero, From = Vector2.zero, To = Vector2.zero,
        Radius = 10, Text = "", Center = false, Outline = false, OutlineColor = Color3.new(0, 0, 0), ZIndex = 1,
        PointA = Vector2.zero, PointB = Vector2.zero, PointC = Vector2.zero, NumSides = 32, Font = 2,
    }
    local root = shimRoot()
    local g, stroke, parts
    if kind == "Text" then
        g = Instance.new("TextLabel")
        g.BackgroundTransparency = 1
        g.AutomaticSize = Enum.AutomaticSize.XY
        g.Size = UDim2.new()
        g.Font = Enum.Font.GothamMedium
    elseif kind == "Triangle" then
        g = Instance.new("Frame")
        g.BackgroundTransparency = 1
        g.Size = UDim2.fromScale(1, 1)
        parts = {}
        for i = 1, 3 do
            local l = Instance.new("Frame")
            l.BorderSizePixel = 0
            l.AnchorPoint = Vector2.new(0.5, 0.5)
            l.Parent = g
            parts[i] = l
        end
    else
        g = Instance.new("Frame")
        g.BorderSizePixel = 0
        if kind ~= "Square" then g.AnchorPoint = Vector2.new(0.5, 0.5) end
        if kind == "Circle" then
            local cr = Instance.new("UICorner")
            cr.CornerRadius = UDim.new(1, 0)
            cr.Parent = g
        end
        if kind == "Square" or kind == "Circle" then
            stroke = Instance.new("UIStroke")
            stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            stroke.LineJoinMode = Enum.LineJoinMode.Miter
            stroke.Parent = g
        end
    end
    g.Visible = false
    g.Parent = root
    local obj = {}
    local function apply()
        g.Visible = P.Visible
        if not P.Visible then return end
        local a = 1 - math.clamp(P.Transparency, 0, 1)
        local z = math.clamp(math.floor(P.ZIndex) + 2, 1, 50)
        g.ZIndex = z
        if kind == "Line" then
            g.BackgroundColor3 = P.Color
            g.BackgroundTransparency = a
            shimLine(g, P.From, P.To, math.max(P.Thickness, 1))
        elseif kind == "Square" or kind == "Circle" then
            g.Position = UDim2.fromOffset(P.Position.X, P.Position.Y)
            if kind == "Square" then
                g.Size = UDim2.fromOffset(P.Size.X, P.Size.Y)
            else
                g.Size = UDim2.fromOffset(P.Radius * 2, P.Radius * 2)
            end
            g.BackgroundColor3 = P.Color
            g.BackgroundTransparency = P.Filled and a or 1
            stroke.Enabled = not P.Filled
            stroke.Color = P.Color
            stroke.Thickness = math.max(P.Thickness, 1)
            stroke.Transparency = a
        elseif kind == "Text" then
            g.Text = tostring(P.Text)
            g.TextSize = P.Size
            g.TextColor3 = P.Color
            g.TextTransparency = a
            g.TextStrokeColor3 = P.OutlineColor
            g.TextStrokeTransparency = P.Outline and math.max(a, 0.2) or 1
            g.AnchorPoint = Vector2.new(P.Center and 0.5 or 0, 0)
            g.Position = UDim2.fromOffset(P.Position.X, P.Position.Y)
        elseif kind == "Triangle" then
            local pts = { P.PointA, P.PointB, P.PointC }
            for i = 1, 3 do
                local l = parts[i]
                l.ZIndex = z
                l.BackgroundColor3 = P.Color
                l.BackgroundTransparency = a
                shimLine(l, pts[i], pts[i % 3 + 1], math.max(P.Thickness, 2))
            end
        end
    end
    local function remove()
        shimDirty[obj] = nil
        pcall(function() g:Destroy() end)
    end
    setmetatable(obj, {
        __index = function(_, k)
            if k == "Remove" or k == "Destroy" then return remove end
            return P[k]
        end,
        __newindex = function(_, k, v)
            if P[k] == v then return end
            P[k] = v
            if k == "Visible" and not v then
                g.Visible = false
                shimDirty[obj] = nil
                return
            end
            shimDirty[obj] = apply
        end,
    })
    return obj
end

local function makeDraw(kind, props)
    local d = hasDraw and Drawing.new(kind) or shimDraw(kind)
    for k, v in props or {} do
        pcall(function() d[k] = v end)
    end
    regDraw(d)
    return d
end

local xorK = 0x5A
local function dx(t)
    local o = {}
    for i = 1, #t do o[i] = string.char(bit32.bxor(t[i], xorK)) end
    return table.concat(o)
end

local BLOCK = {
    [dx({0x1C,0x33,0x30,0x3F,0x29,0x33,0x3A,0x3D,0x29,0x30})] = true,
    [dx({0x1C,0x33,0x30,0x3F,0x29,0x29,0x33,0x3A,0x3D,0x29,0x30,0x6B})] = true,
    [dx({0x23,0x3D,0x3E,0x29,0x29})] = true,
    [dx({0x08,0x29,0x3C,0x3B,0x36,0x38})] = true,
    [dx({0x11,0x33,0x3C,0x3B,0x36,0x38})] = true,
    [dx({0x08,0x3F,0x3B,0x30})] = true,
    [dx({0x02,0x29,0x38})] = true,
}

local S = {
    aim = {
        on = false, fov = 150, smooth = 0.18, part = "Head", pred = true, predMult = 1.0, grav = true,
        teamCk = true, friendCk = false, wallCk = false, invisCk = true, aliveCk = true,
        drawFov = true, fovCol = rgb(255,60,60),
        holdKey = (not mobile and Enum.UserInputType.MouseButton2) or Enum.KeyCode.T,
        toggle = false,
        priority = "FOV",
        maxDist = 2500,
        onlyNpc = false, onlyPlr = false,
        mode = "Camera", always = false,
    },
    sa = {
        on = false, part = "Head", pred = true, predMult = 1.0,
        teamCk = true, friendCk = false, wallCk = true,
    },
    trig = { on = false, delay = 0.05, jitter = 0.04, hold = false, teamCk = true },
    hb = { on = false, size = 5, trans = 0.6, part = "Head" },
    aura = { on = false, range = 20, tick = 0.1, teamCk = true, onlyNpc = false },
    esp = {
        box = false, box3d = false, name = false, dist = false, health = false,
        tracer = false, chams = false, skel = false, fov = false, offArrow = false,
        teamCol = rgb(60,180,255), enemyCol = rgb(255,60,60),
        friendCol = rgb(255,200,60), deadCol = rgb(140,140,140),
        tracerOrigin = "Bottom", maxDist = 2500,
        chamsThrough = true, teamCk = true,
        fovRad = 150, fovCol = rgb(255,60,60),
    },
    mv = {
        fly = false, flySpeed = 90, flyMode = "LinearVelocity",
        speed = false, speedVal = 32, speedMode = "cframe",
        noclip = false, ij = false, spider = false, spiderSpd = 50,
        jp = 50, flyKey = Enum.KeyCode.F,
        camUnlock = false, fovVal = 70,
    },
    feat = {
        antiAfk = true, antiKick = true,
        fpsBoost = false, autoParry = false, parryKey = Enum.KeyCode.F, autoRejoin = true,
        spectate = false, specTarget = nil,
    },
    ui = { toggleKey = Enum.KeyCode.RightShift },
}

local function teamOf(p)
    return p.Team or nil
end

local function sameTeam(a, b)
    local ta, tb = teamOf(a), teamOf(b)
    if not ta or not tb then return false end
    return ta.TeamColor == tb.TeamColor
end

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.IgnoreWater = true

local function refreshIgnore()
    local ig = { cam }
    if lp.Character then ig[#ig + 1] = lp.Character end
    local tmp = ws:FindFirstChild("_Temp")
    if tmp then ig[#ig + 1] = tmp end
    raycastParams.FilterDescendantsInstances = ig
end
refreshIgnore()
regCon(lp.CharacterAdded, function() task.wait(0.3); refreshIgnore() end)
regCon(ws:GetPropertyChangedSignal("CurrentCamera"), function()
    local c = ws.CurrentCamera
    if c then cam = c; refreshIgnore() end
end)
regCon(ws.ChildAdded, function(c) if c.Name == "_Temp" then refreshIgnore() end end)

local friendCache = {}
local function cacheFriend(p)
    if p == lp then return end
    task.spawn(function()
        local ok, r = pcall(lp.IsFriendsWith, lp, p.UserId)
        friendCache[p] = ok and r or false
    end)
end
for _, p in plrs:GetPlayers() do cacheFriend(p) end
regCon(plrs.PlayerAdded, cacheFriend)
regCon(plrs.PlayerRemoving, function(p) friendCache[p] = nil end)

local npcSet = {}
local function npcOk(m)
    if not m or not m:IsA("Model") or m == lp.Character then return false end
    if plrs:GetPlayerFromCharacter(m) then return false end
    if not m:FindFirstChildOfClass("Humanoid") then return false end
    local a = m.Parent
    while a and a.ClassName ~= "Workspace" do
        if a:IsA("Camera") or a.Name == "_Temp" or a.Name == "Lobby" then return false end
        if a:IsA("Model") and a:FindFirstChildOfClass("Humanoid") then return false end
        a = a.Parent
    end
    return a ~= nil
end
local function trackHum(h)
    local m = h.Parent
    if npcOk(m) then npcSet[m] = true end
end
task.spawn(function()
    for _, d in ws:GetDescendants() do
        pcall(function()
            if typeof(d) == "Instance" and d:IsA("Humanoid") then trackHum(d) end
        end)
    end
end)
regCon(ws.DescendantAdded, function(d)
    pcall(function()
        if typeof(d) == "Instance" and d.Parent and d:IsA("Humanoid") then
            task.delay(0.1, trackHum, d)
        end
    end)
end)

local entL, entT, entCheckT = {}, 0, 0
local function entList()
    local now = os.clock()
    if now - entT < 0.008 then return entL end
    entT = now
    table.clear(entL)
    local own = lp.Character
    local recheck = now - entCheckT > 1
    if recheck then entCheckT = now end
    for _, p in plrs:GetPlayers() do
        local c = p ~= lp and p.Character
        if c and c.Parent then entL[#entL + 1] = c end
    end
    for m in npcSet do
        if not m.Parent or m == own or (recheck and not npcOk(m)) then
            npcSet[m] = nil
        elseif not plrs:GetPlayerFromCharacter(m) then
            entL[#entL + 1] = m
        end
    end
    return entL
end

local partCache = setmetatable({}, { __mode = "k" })
local function cached(m, k, fn)
    local c = partCache[m]
    if not c then c = {}; partCache[m] = c end
    local v = c[k]
    if v and v.Parent then return v end
    v = fn()
    c[k] = v
    return v
end

local function entRig(m)
    return cached(m, "rig", function()
        if m:FindFirstChild("Head") then return m end
        for _, c in m:GetChildren() do
            if c:IsA("Model") and c.Name ~= "Collider" and c:FindFirstChild("Head") then return c end
        end
        return m
    end)
end

local function entRoot(m)
    return cached(m, "root", function()
        return m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChild("HumanoidRootPart", true)
    end)
end

local function entHead(m)
    return cached(m, "head", function()
        local r = entRig(m)
        return r:FindFirstChild("Head") or m:FindFirstChild("Head", true)
    end)
end

local PARTMAP = { Head = "Head", UpperTorso = "Body", LowerTorso = "Body", Torso = "Body", HumanoidRootPart = "HumanoidRootPart" }
local function entPart(m, name)
    name = name or "Head"
    return cached(m, "p_" .. name, function()
        local col = m:FindFirstChild("Collider")
        local alt = PARTMAP[name]
        if col and alt then
            local cp = col:FindFirstChild(alt)
            if cp then return cp end
        end
        local r = entRig(m)
        return r:FindFirstChild(name) or (name == "UpperTorso" and r:FindFirstChild("Torso")) or entHead(m) or entRoot(m)
    end)
end

local function entHum(m)
    local r = entRig(m)
    return r:FindFirstChildOfClass("Humanoid") or m:FindFirstChildOfClass("Humanoid")
end

local function entHealth(m)
    local hp, mx = m:GetAttribute("Health"), m:GetAttribute("MaxHealth")
    if type(hp) ~= "number" then
        local p = plrs:GetPlayerFromCharacter(m)
        if p then hp, mx = p:GetAttribute("Health"), p:GetAttribute("MaxHealth") end
    end
    if type(hp) == "number" then return hp, (type(mx) == "number" and mx > 0) and mx or 100 end
    local h = m:FindFirstChildOfClass("Humanoid") or entHum(m)
    if h then return h.Health, math.max(h.MaxHealth, 1) end
    return 0, 100
end

local function entAlive(m)
    if not m.Parent or not entRoot(m) then return false end
    return (entHealth(m)) > 0
end

local function entPlayer(m)
    return plrs:GetPlayerFromCharacter(m)
end

local function entIsBot(m)
    return m:GetAttribute("FakeUserId") ~= nil or m:GetAttribute("_entity") ~= nil
end

local function entTeam(m)
    local p = entPlayer(m)
    if p and sameTeam(p, lp) then return true end
    local a = m.Parent
    while a and a.ClassName ~= "Workspace" do
        if a.Name:sub(1, 8) == "Friendly" then return true end
        a = a.Parent
    end
    return false
end

local function entFriend(m)
    local p = entPlayer(m)
    return p ~= nil and friendCache[p] == true
end

local function entName(m)
    local p = entPlayer(m)
    return p and p.DisplayName or m.Name, p and p.Name or m.Name
end

local function entOf(inst)
    if not inst then return nil end
    local list = entList()
    local a = inst
    while a and a.ClassName ~= "Workspace" do
        if a:IsA("Model") then
            for _, m in list do
                if m == a then return m end
            end
        end
        a = a.Parent
    end
    return nil
end

local function predictLead(m, part, mult)
    local r = entRoot(m)
    local tgt = entPart(m, part or S.aim.part) or r
    if not r or not tgt then return nil end
    local vel = r.AssemblyLinearVelocity
    local t = lp:GetNetworkPing() + 1 / 60
    local lead = tgt.Position + vel * t * (mult or S.aim.predMult)
    if S.aim.grav and vel.Y < -1 then
        lead = lead - Vector3.new(0, 0.5 * ws.Gravity * t * t, 0)
    end
    return lead
end

local function visibleTo(m, part)
    local r = entPart(m, part or "Head")
    if not r then return false end
    local origin = cam.CFrame.Position
    local hit = ws:Raycast(origin, r.Position - origin, raycastParams)
    if not hit then return true end
    return hit.Instance:IsDescendantOf(m)
end

local function screenCenter()
    local vs = cam.ViewportSize
    return v2(vs.X / 2, vs.Y / 2)
end

local function mouseLoc()
    local m = uis:GetMouseLocation()
    return v2(m.X, m.Y)
end

local function meActive()
    local hp = lp:GetAttribute("Health")
    if type(hp) == "number" and hp <= 0 then return false end
    if lp:GetAttribute("combatPaused") == true then return false end
    return true
end

local function pickFrom(part, teamCk, wallCk, fov, maxDist, priority)
    if not meActive() then return nil end
    local best, bestScore = nil, -math.huge
    local center = screenCenter()
    local lpos = cam.CFrame.Position
    for _, m in entList() do
        if teamCk and entTeam(m) then continue end
        if not entAlive(m) then continue end
        if S.aim.friendCk and entFriend(m) then continue end
        local tgt = entPart(m, part)
        if not tgt then continue end
        if S.aim.invisCk then
            local hd = entHead(m)
            if hd and hd.Transparency >= 1 and hd.LocalTransparencyModifier >= 1 then continue end
        end
        local sp, on = cam:WorldToViewportPoint(tgt.Position)
        if not on then continue end
        local d2 = (v2(sp.X, sp.Y) - center).Magnitude
        if d2 > fov then continue end
        local worldD = (tgt.Position - lpos).Magnitude
        if worldD > maxDist or worldD < 4 then continue end
        if wallCk and not visibleTo(m, part) then continue end
        local score
        if priority == "Dist" then score = -worldD
        elseif priority == "LowHP" then score = -(entHealth(m))
        else score = -d2 end
        if score > bestScore then best = m; bestScore = score end
    end
    return best
end

local function pickTarget()
    return pickFrom(S.aim.part, S.aim.teamCk, S.aim.wallCk, S.aim.fov, S.aim.maxDist, S.aim.priority)
end

local function pickWorldTarget()
    if not meActive() then return nil end
    local best, bestD = nil, math.huge
    local me = hrpOf(lp)
    local lpos = (me and me.Position) or cam.CFrame.Position
    for _, m in entList() do
        if S.aura.teamCk and entTeam(m) then continue end
        if not entAlive(m) then continue end
        local r = entRoot(m)
        local d = (r.Position - lpos).Magnitude
        if d <= S.aura.range and d < bestD and visibleTo(m, "Head") then best = m; bestD = d end
    end
    return best
end

S.threatAngle = 6
do
    local thrT, thrSet = 0, {}
    S.threats = thrSet
    local function yawOf(m)
        local p = entPlayer(m)
        local v = (p and p:GetAttribute("PitchYaw")) or m:GetAttribute("PitchYaw")
        if type(v) ~= "number" then return nil end
        return math.rad(bit32.rshift(v, 16) / 100)
    end
    S.updThreats = function()
        local now = os.clock()
        if now - thrT < 0.1 then return thrSet end
        thrT = now
        table.clear(thrSet)
        local me = hrpOf(lp)
        if not me or not meActive() then return thrSet end
        for _, m in entList() do
            if not entTeam(m) and entAlive(m) then
                local y, r = yawOf(m), entRoot(m)
                if y and r then
                    local to = me.Position - r.Position
                    local flat = Vector3.new(to.X, 0, to.Z)
                    local dist = flat.Magnitude
                    if dist > 3 and dist < 600 then
                        local want = math.atan2(-flat.X, -flat.Z)
                        local diff = math.abs((want - y + math.pi) % (2 * math.pi) - math.pi)
                        if diff < math.rad(S.threatAngle) + math.atan(2.5 / dist) and visibleTo(m, "Head") then thrSet[m] = true end
                    end
                end
            end
        end
        return thrSet
    end
end

local fovCircle
local function ensureFov()
    if S.aim.drawFov and S.aim.on and not fovCircle then
        if hasDraw then
            fovCircle = Drawing.new("Circle")
            fovCircle.Thickness = 1
            fovCircle.NumSides = 48
            fovCircle.Transparency = 1
            fovCircle.Filled = false
            regDraw(fovCircle)
        else
            fovCircle = makeDraw("Circle", { Thickness = 1, Filled = false })
        end
    elseif (not S.aim.on or not S.aim.drawFov) and fovCircle then
        pcall(function() fovCircle.Visible = false end)
    end
end

local aimWant, ciHooked = nil, false
do
    local lastT = os.clock()
    guard("Camera", function()
        ciHooked = false
        local ps = lp:FindFirstChild("PlayerScripts")
        local pm = ps and ps:FindFirstChild("PlayerModule")
        local cmod = pm and pm:FindFirstChild("CameraModule")
        local cim = cmod and cmod:FindFirstChild("CameraInput")
        if not cim then return nil end
        local CI = safeReq(cim)
        if type(CI) ~= "table" then return nil end
        local orig = CI.getRotation
        if type(orig) ~= "function" then return nil end
        CI.getRotation = function(...)
            local r = orig(...)
            local now = os.clock()
            local dt = math.min(now - lastT, 0.1)
            lastT = now
            local want = aimWant
            if want then
                local look = cam.CFrame.LookVector
                local d = (want - cam.CFrame.Position).Unit
                local dy = (math.atan2(-d.X, -d.Z) - math.atan2(-look.X, -look.Z) + math.pi) % (2 * math.pi) - math.pi
                local dp = math.asin(math.clamp(d.Y, -1, 1)) - math.asin(math.clamp(look.Y, -1, 1))
                local a = 1 - (1 - math.clamp(S.aimSpeedOverride or S.aim.smooth, 0.01, 1)) ^ (dt * 60)
                r = r + Vector2.new(-dy * a, -dp * a)
            end
            return r
        end
        local mineRot = CI.getRotation
        Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() if CI.getRotation == mineRot then CI.getRotation = orig end end }
        ciHooked = true
        return function() return CI.getRotation == mineRot end
    end)
end

local aimActive = false
local touches = {}
regCon(uis.TouchStarted, function(io, gp) if not gp then touches[io] = true end end)
regCon(uis.TouchEnded, function(io) touches[io] = nil end)
local function aimLoop(dt)
    ensureFov()
    if fovCircle then
        pcall(function()
            fovCircle.Radius = S.aim.fov
            fovCircle.Position = screenCenter()
            fovCircle.Color = S.aim.fovCol
            fovCircle.Visible = S.aim.drawFov and (S.aim.on or S.sa.on)
        end)
    end
    aimWant = nil
    S.aimSpeedOverride = nil
    if S.knifeTarget and S.knifeTarget.Parent then
        local kp = entRoot(S.knifeTarget)
        if kp then
            aimWant = kp.Position
            S.aimSpeedOverride = 1
        end
        return
    end
    if S.farm and S.farm.on then
        local ft = S.farmTarget
        if ft and ft.Parent then
            local sp = S.farm.shotPart
            local fp = (sp and sp.Parent and sp:IsDescendantOf(ft) and sp) or entPart(ft, S.farm.legit and S.farm.aimPart or "Head") or entPart(ft, "Head")
            if fp then
                local k = S.farm.legit and math.max(0, 1 - (os.clock() - S.farm.acqT) / 0.35) or 0
                aimWant = fp.Position + S.farm.aimOff * k
                S.aimSpeedOverride = S.farm.legit and S.farm.aimSpeed or 0.6
            end
            return
        elseif S.farm.legit and S.farm.lookAt then
            aimWant = S.farm.lookAt
            S.aimSpeedOverride = 0.09
            return
        end
    end
    if not S.aim.on then aimActive = false; return end
    local holding = false
    if S.aim.toggle then
        holding = aimActive
    else
        local k = S.aim.holdKey
        if typeof(k) == "EnumItem" then
            if k.EnumType == Enum.UserInputType then
                holding = uis:IsMouseButtonPressed(k)
            else
                holding = uis:IsKeyDown(k)
            end
        end
        if S.aim.always then holding = true end
        if mobile and next(touches) ~= nil then holding = true end
    end
    if not holding then return end
    local m = pickTarget()
    if not m then return end
    local tp = entPart(m, S.aim.part)
    local pos = S.aim.pred and predictLead(m, S.aim.part) or (tp and tp.Position)
    if not pos then return end
    local sm = math.clamp(S.aim.smooth, 0.01, 1)
    if S.aim.mode == "Mouse" and mousemoverel then
        local sp, on = cam:WorldToViewportPoint(pos)
        if not on then return end
        local from = uis.MouseBehavior == Enum.MouseBehavior.LockCenter and screenCenter() or mouseLoc()
        mousemoverel((sp.X - from.X) * sm, (sp.Y - from.Y) * sm)
    elseif ciHooked then
        aimWant = pos
    else
        local cur = cam.CFrame
        cam.CFrame = cur:Lerp(CFrame.lookAt(cur.Position, pos), sm)
    end
end

regCon(run.RenderStepped, aimLoop)

regCon(uis.InputBegan, function(io, gp)
    if gp then return end
    local k = S.aim.holdKey
    if S.aim.toggle and typeof(k) == "EnumItem" and (io.KeyCode == k or io.UserInputType == k) then
        aimActive = not aimActive
    end
end)

local GAME = {}
guard("Game", function()
    local cl, rm = rs:FindFirstChild("Client"), rs:FindFirstChild("Remote")
    local AC = cl and safeReq(cl:FindFirstChild("ActionController"))
    local Const = safeReq(rs:FindFirstChild("Constant"))
    if type(AC) == "table" and type(Const) == "table" and type(Const.InputAction) == "table" then
        GAME.AC = AC
        GAME.IA = Const.InputAction
    end
    local CS = rm and safeReq(rm:FindFirstChild("CombatService"))
    if type(CS) == "table" then GAME.CS = CS end
    if type(Const) == "table" and type(Const.EquipmentSlot) == "table" then GAME.EQ = Const.EquipmentSlot end
    local Sv = rm and safeReq(rm:FindFirstChild("Server"))
    if type(Sv) == "table" then GAME.Server = Sv end
    if not (GAME.AC and GAME.IA and GAME.CS and GAME.EQ and GAME.Server) then return nil end
    return function() return true end
end)

S.act = function(name, down, utype, key, extra)
    if not (GAME.AC and GAME.IA and GAME.IA[name]) then return false end
    task.spawn(function()
        pcall(setidf, 2)
        local inp = { KeyCode = key or Enum.KeyCode.Unknown, UserInputType = utype or Enum.UserInputType.MouseButton1, Position = Vector3.zero }
        pcall(GAME.AC.Call, GAME.IA[name], down and Enum.UserInputState.Begin or Enum.UserInputState.End, inp, extra)
    end)
    return true
end

local function fireClick()
    S.lastFireT = os.clock()
    if GAME.AC and GAME.IA.PrimaryAction then
        task.spawn(function()
            pcall(setidf, 2)
            if GAME.CS and GAME.IA.SwitchPrimary and not S.knifeTarget then
                local okW, slot = pcall(GAME.CS.GetWeaponSlot)
                if okW and slot and slot ~= "Primary" then
                    local kb = { KeyCode = Enum.KeyCode.One, UserInputType = Enum.UserInputType.Keyboard, Position = Vector3.zero }
                    pcall(GAME.AC.Call, GAME.IA.SwitchPrimary, Enum.UserInputState.Begin, kb)
                    task.wait(0.04)
                    pcall(GAME.AC.Call, GAME.IA.SwitchPrimary, Enum.UserInputState.End, kb)
                    task.wait(0.25)
                end
            end
            local inp = { KeyCode = Enum.KeyCode.Unknown, UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.zero }
            pcall(GAME.AC.Call, GAME.IA.PrimaryAction, Enum.UserInputState.Begin, inp)
            task.wait(0.04)
            pcall(GAME.AC.Call, GAME.IA.PrimaryAction, Enum.UserInputState.End, inp)
        end)
        return
    end
    if mouse1press and mouse1release then
        mouse1press(); task.wait(0.03); mouse1release()
    elseif vim then
        local vs = cam.ViewportSize
        vim:SendMouseButtonEvent(vs.X / 2, vs.Y / 2, 0, true, game, 0)
        task.wait(0.03)
        vim:SendMouseButtonEvent(vs.X / 2, vs.Y / 2, 0, false, game, 0)
    end
end

do
local trigLast, trigBusy = 0, false
regCon(run.Heartbeat, function()
    if not S.trig.on or trigBusy or not meActive() then return end
    if os.clock() - trigLast < 0.08 then return end
    local origin = cam.CFrame.Position
    local hit = ws:Raycast(origin, cam.CFrame.LookVector * 1500, raycastParams)
    local m = hit and entOf(hit.Instance)
    if not m or not entAlive(m) then return end
    if S.trig.teamCk and entTeam(m) then return end
    trigLast = os.clock()
    trigBusy = true
    task.spawn(function()
        task.wait(S.trig.delay + math.random() * S.trig.jitter)
        fireClick()
        trigBusy = false
    end)
end)
end

local hbOrig = {}
local function applyHb(m)
    local part = entPart(m, S.hb.part)
    if not part then return end
    if not hbOrig[part] then
        hbOrig[part] = { Size = part.Size, Transparency = part.Transparency, CanCollide = part.CanCollide, Massless = part.Massless }
    end
    pcall(function()
        part.Size = Vector3.new(S.hb.size, S.hb.size, S.hb.size)
        part.Transparency = S.hb.trans
        part.CanCollide = false
        part.Massless = true
    end)
end

local function restoreHb()
    for part, o in hbOrig do
        if part and part.Parent then
            pcall(function()
                part.Size = o.Size
                part.Transparency = o.Transparency
                part.CanCollide = o.CanCollide
                part.Massless = o.Massless
            end)
        end
    end
    table.clear(hbOrig)
end

local hbN = 0
regCon(run.Stepped, function()
    if not S.hb.on then
        if next(hbOrig) then restoreHb() end
        return
    end
    hbN = hbN + 1
    if hbN % 300 == 0 then
        for part in hbOrig do if not part.Parent then hbOrig[part] = nil end end
    end
    for _, m in entList() do
        if entAlive(m) and not (S.hb.teamCk ~= false and entTeam(m)) then applyHb(m) end
    end
end)

local auraTarget
do
local auraTicker = 0
regCon(run.Heartbeat, function(dt)
    if not S.aura.on then auraTarget = nil; return end
    auraTicker = auraTicker + dt
    auraTarget = pickWorldTarget()
    if not auraTarget or auraTicker < S.aura.tick then return end
    auraTicker = 0
    task.spawn(fireClick)
end)
end

local saCache, saT, saRoll, saRollT = nil, 0, true, 0
local function saAim()
    local now = os.clock()
    if now - saT < 0.01 then return saCache end
    saT = now
    saCache = nil
    local part = S.sa.part
    local m = auraTarget or (S.farm and S.farm.on and S.farmTarget and S.farmTarget.Parent and S.farmTarget) or nil
    if m and S.farm and m == S.farmTarget and S.farm.legit then part = S.farm.aimPart end
    if not m and S.sa.on then
        if now - saRollT > 0.25 then
            saRollT = now
            saRoll = math.random(1, 100) <= (S.sa.hitChance or 100)
        end
        if saRoll then
            m = pickFrom(part, S.sa.teamCk, S.sa.wallCk, S.aim.fov, S.aim.maxDist, "FOV")
        end
    end
    if m then
        local tp = entPart(m, part)
        local pos = (S.sa.pred or S.sa.resolver == "dynamic") and predictLead(m, part, S.sa.predMult or 1) or (tp and tp.Position)
        local sp = S.farm and m == S.farmTarget and S.farm.shotPart
        if sp and sp.Parent and sp:IsDescendantOf(m) then
            local r = entRoot(m)
            tp = sp
            pos = sp.Position + ((r and S.sa.pred) and r.AssemblyLinearVelocity * (lp:GetNetworkPing() + 1 / 60) or Vector3.zero)
        end
        if pos then saCache = { m = m, pos = pos, part = tp } end
    end
    return saCache
end

guard("Silent", function()
        local ccm = rs:FindFirstChild("Client") and rs.Client:FindFirstChild("CameraController")
        local CC = safeReq(ccm)
        if type(CC) ~= "table" then return nil end
        local u = debug.getupvalue(CC.GetCombatOriginFn(), 1)
        if type(u) ~= "table" or type(u.Get) ~= "function" then return nil end
        local origGet = u.Get
        u.Get = function(...)
            local cf, pos, extra = origGet(...)
            if cf and (S.sa.on or S.aura.on or (S.farm and S.farm.on)) then
                local t = saAim()
                if t then cf = CFrame.lookAt(cf.Position, t.pos) end
            end
            return cf, pos, extra
        end
        local mineGet = u.Get
        Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() if u.Get == mineGet then u.Get = origGet end end }
        return function() return u.Get == mineGet and debug.getupvalue(CC.GetCombatOriginFn(), 1) == u end
end)
do
    local gtiDone = false
    guard("Target", function()
        if gtiDone then return function() return true end end
        local ccm = rs:FindFirstChild("Client") and rs.Client:FindFirstChild("CameraController")
        if not hookfn then return nil end
        local CC = safeReq(ccm)
        if type(CC) ~= "table" then return nil end
        local gti = debug.getupvalue(CC.GetTargetingFn(), 1)
        if type(gti) == "function" then
            local old
            old = hookfn(gti, function(...)
                if S.sa.on or S.aura.on or (S.farm and S.farm.on) then
                    local t = saAim()
                    if t and t.part then return t.pos, t.part end
                end
                return old(...)
            end)
            if old then
                Reg.hooks[#Reg.hooks + 1] = { tgt = gti, orig = old }
                gtiDone = true
                return function() return true end
            end
        end
        return nil
    end)
end

if (hookmm or getrmt) and not onPotassium then
    local mt = getrmt(game)
    local oldNc = mt and mt.__namecall
    local gnm = getnamecallmethod
    if oldNc and gnm then
        local function nchook(self, ...)
            if S.feat.antiKick and not chkc() then
                local mcall = gnm()
                if mcall == "Kick" and self == lp then return nil end
                if (mcall == "FireServer" or mcall == "InvokeServer") and typeof(self) == "Instance" and BLOCK[self.Name] then return nil end
            end
            return oldNc(self, ...)
        end
        if hookmm then
            local ok, orig = pcall(hookmm, game, "__namecall", newcc(nchook))
            if ok then Reg.mm[#Reg.mm + 1] = { obj = game, mm = "__namecall", orig = orig } end
        else
            pcall(setro, mt, false)
            mt.__namecall = newcc(nchook)
            pcall(setro, mt, true)
            Reg.mm[#Reg.mm + 1] = { obj = game, mm = "__namecall", orig = oldNc, raw = true, mt = mt }
        end
    end
end

S.farm = {
    on = false, queue = true, range = 250, fireInt = 0.25, state = "Off",
    legit = true, quickscope = true, strafe = true, aimSpeed = 0.32, headRate = 75, fireAngle = 2.2,
    melee = true, strafeWidth = 7, jumpRate = 40, mode = "Arcade",
    threatFirst = true, stopMin = 0, stopKills = 0,
    aimPart = "Head", acqT = 0, aimOff = Vector3.zero, lookAt = nil,
    stats = { kills = 0, deaths = 0, rounds = 0, start = 0 },
}
S.farmTarget = nil

do
    local pfs = svcCache.PathfindingService
    local wps, wpI, pathT, pathGoal = nil, 0, 0, nil
    local lastPos, stuckT, lastTick = nil, 0, os.clock()
    local fireT, shotBusy, reactT, shotBusyT = 0, false, 0, 0
    local dbg = { fails = 0, lastShot = 0, lastErr = "", heals = 0, stuckJumps = 0 }
    S.farm.dbg = dbg
    local huntBad = {}
    local tpT, padT, padOutUntil, padOutPos = 0, 0, 0, nil

    local function curWeapon()
        if not GAME.CS then return nil end
        local ok, w = pcall(GAME.CS.GetCurrentWeapon)
        return ok and type(w) == "table" and w or nil
    end

    local function weaponReady(w)
        local sh = w and rawget(w, "_Shootable")
        if not sh then return true end
        local nt = rawget(sh, "_NextShootTime")
        return not nt or nt <= workspace:GetServerTimeNow() + 0.03
    end

    local function lastShotOf(w)
        local sh = w and rawget(w, "_Shootable")
        return sh and sh._LastShootTime or 0
    end

    local function healWeapon(hard)
        dbg.heals = dbg.heals + 1
        task.spawn(function()
            pcall(setidf, 2)
            local w = curWeapon()
            local aim = w and rawget(w, "_Aimable")
            if aim then pcall(function() if aim:IsLocalAiming() then aim:ClearLocalAim() end end) end
            S.act("SecondaryAction", false, Enum.UserInputType.MouseButton2)
            if GAME.CS and GAME.EQ then
                local okW, slot = pcall(GAME.CS.GetWeaponSlot)
                if hard then
                    pcall(GAME.CS.SwitchSlot, GAME.EQ.Secondary)
                    task.wait(0.35)
                    pcall(GAME.CS.SwitchSlot, GAME.EQ.Primary)
                elseif okW and slot ~= GAME.EQ.Primary then
                    pcall(GAME.CS.SwitchSlot, GAME.EQ.Primary)
                end
            end
            local am = w and rawget(w, "_Ammo")
            if am and type(am.Ammo) == "number" and am.Ammo <= 0 then
                S.act("Reload", true, Enum.UserInputType.Keyboard, Enum.KeyCode.R)
                task.wait(0.05)
                S.act("Reload", false, Enum.UserInputType.Keyboard, Enum.KeyCode.R)
            end
        end)
    end
    local strafeDir, slideT, nextStrafeT = 1, 0, 0
    local stall = {}
    local hunt, huntT = nil, 0
    local glanceT, glanceUntil, glanceYaw = 0, 0, 0
    S.farm.moveOv = nil
    guard("Move", function()
            local ps = lp:FindFirstChild("PlayerScripts")
            local pm = ps and ps:FindFirstChild("PlayerModule")
            local PM = safeReq(pm)
            if type(PM) ~= "table" then return nil end
            local ctl = PM:GetControls()
            local orig = ctl and ctl.moveFunction
            if type(orig) ~= "function" then return nil end
            ctl.moveFunction = function(pl, v, rel, ...)
                local o = S.farm.on and S.farm.moveOv
                if o then return orig(pl, o, true, ...) end
                return orig(pl, v, rel, ...)
            end
            local mineMove = ctl.moveFunction
            Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() if ctl.moveFunction == mineMove then ctl.moveFunction = orig end end }
            return function() return ctl.moveFunction == mineMove end
    end)

    local function eyeLook(target)
        local eye = cam.CFrame.Position
        local flat = Vector3.new(target.X - eye.X, 0, target.Z - eye.Z)
        if flat.Magnitude < 0.5 then return nil end
        local dir = flat.Unit
        local now = os.clock()
        if now > glanceUntil and now - glanceT > 2.2 + math.random() * 2 then
            glanceT = now
            glanceUntil = now + 0.5 + math.random() * 0.4
            glanceYaw = math.rad((math.random() < 0.5 and -1 or 1) * (12 + math.random() * 18))
        end
        if now < glanceUntil then dir = CFrame.Angles(0, glanceYaw, 0):VectorToWorldSpace(dir) end
        return eye + dir * 30
    end
    local wasAlive, wasLobby = true, nil
    local tracked = {}
    local running = true
    local MB2 = Enum.UserInputType.MouseButton2
    Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() running = false; S.farmTarget = nil; S.farm.lookAt = nil end }

    local function walkTo(pos, dt)
        local h, r = hum(lp), hrpOf(lp)
        if not h or not r then return end
        local now = os.clock()
        if not wps or now - pathT > 1.5 or not pathGoal or (pathGoal - pos).Magnitude > 8 then
            pathT = now
            pathGoal = pos
            local p = pfs:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 6 })
            local ok = pcall(function() p:ComputeAsync(r.Position, pos) end)
            if ok and p.Status == Enum.PathStatus.Success then
                wps = p:GetWaypoints()
                wpI = 2
            else
                wps = nil
            end
        end
        local w = wps and wps[wpI]
        if w and (Vector3.new(w.Position.X, r.Position.Y, w.Position.Z) - r.Position).Magnitude < 3 then
            wpI = wpI + 1
            w = wps[wpI]
        end
        S.farm.moveOv = nil
        if w then
            h:MoveTo(w.Position)
            if w.Action == Enum.PathWaypointAction.Jump then h.Jump = true end
            local ahead = wps[math.min(wpI + 3, #wps)] or w
            S.farm.lookAt = eyeLook(ahead.Position)
        else
            h:MoveTo(pos)
            S.farm.lookAt = eyeLook(pos)
        end
        if S.farm.legit and now - slideT > 2.5 and (pos - r.Position).Magnitude > 30 and math.random() < 0.12 then
            slideT = now
            S.act("Slide", true, Enum.UserInputType.Keyboard, Enum.KeyCode.LeftControl)
            task.delay(0.15, function() S.act("Slide", false, Enum.UserInputType.Keyboard, Enum.KeyCode.LeftControl) end)
        end
        if lastPos and (r.Position - lastPos).Magnitude < 0.25 then
            stuckT = stuckT + dt
            if stuckT > 1.5 then
                h.Jump = true
                wps = nil
                stuckT = 0
                dbg.stuckJumps = dbg.stuckJumps + 1
                if dbg.stuckJumps >= 3 and hunt then
                    huntBad[hunt] = now + 5
                    hunt = nil
                    dbg.stuckJumps = 0
                end
            end
        else
            stuckT = 0
        end
        lastPos = r.Position
    end

    local function stopWalk()
        local h, r = hum(lp), hrpOf(lp)
        if h and r and wps then h:MoveTo(r.Position) end
        wps = nil
        S.farm.lookAt = nil
    end

    local function releaseMove()
        S.farm.moveOv = nil
    end

    local function shoot(recheck)
        shotBusy = true
        shotBusyT = os.clock()
        releaseMove()
        local before = lastShotOf(curWeapon())
        task.spawn(function()
            if S.farm.quickscope then
                S.act("SecondaryAction", true, MB2)
                task.wait(0.07 + math.random() * 0.09)
            end
            if recheck then
                local okR, cp = pcall(recheck)
                if not okR or not cp then
                    if S.farm.quickscope then S.act("SecondaryAction", false, MB2) end
                    dbg.cancels = (dbg.cancels or 0) + 1
                    shotBusy = false
                    return
                end
                S.farm.shotPart = cp
            end
            fireClick()
            task.wait(0.06 + math.random() * 0.06)
            if S.farm.quickscope then S.act("SecondaryAction", false, MB2) end
            task.wait(0.35)
            local after = lastShotOf(curWeapon())
            if after ~= before and after ~= 0 then
                dbg.fails = 0
                dbg.lastShot = os.clock()
            else
                dbg.fails = dbg.fails + 1
                if dbg.fails >= 2 then healWeapon(dbg.fails >= 4) end
                if dbg.fails >= 6 then dbg.fails = 0 end
            end
            shotBusy = false
        end)
    end

    local function strafeStep(me)
        if not (S.farm.legit and S.farm.strafe) then return end
        local now = os.clock()
        if now < nextStrafeT then return end
        nextStrafeT = now + 0.45 + math.random() * 0.3
        local h = hum(lp)
        if not h then return end
        strafeDir = -strafeDir
        local hold = 0.18 + S.farm.strafeWidth * 0.045 * (0.75 + math.random() * 0.5)
        nextStrafeT = now + hold + 0.05 + math.random() * 0.12
        local d = strafeDir
        S.farm.moveOv = Vector3.new(d, 0, 0)
        if math.random(1, 100) <= S.farm.jumpRate then
            h.Jump = true
            task.delay(0.14 + math.random() * 0.1, function()
                if S.farm.moveOv and S.farm.moveOv.X == d then S.farm.moveOv = Vector3.new(-d, 0, math.random() < 0.3 and -0.4 or 0) end
            end)
        end
        task.delay(hold, function()
            if S.farm.moveOv and math.abs(S.farm.moveOv.X) > 0 then S.farm.moveOv = nil end
        end)
    end

    local clearOf = {}
    local function rayClear(m, part, origin)
        if not part then return false end
        local hit = ws:Raycast(origin, part.Position - origin, raycastParams)
        return not hit or hit.Instance:IsDescendantOf(m)
    end
    local function clearShot(m)
        local origin = cam.CFrame.Position
        local hd = entPart(m, "Head")
        if rayClear(m, hd, origin) then return hd end
        local pref = entPart(m, S.farmTarget == m and S.farm.aimPart or "UpperTorso")
        if pref ~= hd and rayClear(m, pref, origin) then return pref end
        local bd = entPart(m, "UpperTorso")
        if bd ~= pref and bd ~= hd and rayClear(m, bd, origin) then return bd end
        local col = m:FindFirstChild("Collider")
        if col then
            for _, cp in col:GetChildren() do
                if cp:IsA("BasePart") and cp ~= pref and cp ~= hd and cp ~= bd and rayClear(m, cp, origin) then return cp end
            end
        end
        return nil
    end

    local engM, engLast, visT = nil, 0, 0
    local function engage(best, me, dt, cpart)
        local t0 = os.clock()
        local fresh = engM ~= best or t0 - engLast > 1
        engM, engLast = best, t0
        S.farmTarget = best
        S.farm.shotPart = cpart
        if fresh then
            S.farm.acqT = t0
            reactT = 0.04 + math.random() * 0.05
            S.farm.aimPart = math.random(1, 100) <= S.farm.headRate and "Head" or "UpperTorso"
            S.farm.aimOff = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6
        end
        if tracked[best] == nil then tracked[best] = entHealth(best) end
        S.farm.lookAt = nil
        if wps then stopWalk() end
        S.farm.state = "Shooting " .. best.Name
        local now = os.clock()
        local hpNow = entHealth(best)
        local st = stall[best]
        if not st or hpNow < st.hp or hpNow > st.hp + 1 or (st.skip and now > st.skip) then
            stall[best] = { hp = hpNow, t = now }
        elseif now - st.t > 4 then
            st.skip = now + 3
        end
        strafeStep(me)
        if shotBusy and now - shotBusyT > 1.5 then shotBusy = false end
        if shotBusy then dbg.why = "busy"; return end
        if now - fireT < S.farm.fireInt then dbg.why = "int"; return end
        if not cpart then dbg.why = "cover"; return end
        if not weaponReady(curWeapon()) then dbg.why = "notready"; return end
        if not S.farm.legit then
            fireT = now
            fireClick()
            return
        end
        if now - S.farm.acqT < reactT then dbg.why = "react"; return end
        local dir = (cpart.Position - cam.CFrame.Position).Unit
        local ang = math.deg(math.acos(math.clamp(dir:Dot(cam.CFrame.LookVector), -1, 1)))
        if ang > S.farm.fireAngle and now - S.farm.acqT < 0.3 + reactT then dbg.why = "angle"; return end
        dbg.why = "fire"
        fireT = now
        shoot(function() return clearShot(best) end)
        nextStrafeT = now + 0.18
    end

    local function tick(dt)
        dbg.tickT = os.clock()
        local want = S.farm.mode
        if S.farm.queue and want and want ~= "Stay Here" and GAME.Server then
            local okM, cur = pcall(GAME.Server.GetRawMode)
            if okM and cur ~= want then
                releaseMove()
                S.farmTarget = nil
                if os.clock() - tpT > 20 then
                    tpT = os.clock()
                    pcall(function() rs.Remote.Any.ServerTeleport:FireServer(want) end)
                end
                S.farm.state = "Teleporting to " .. want
                return
            end
        end
        if ws:FindFirstChild("Lobby") then
            S.farmTarget = nil
            if wasLobby == false then S.farm.stats.rounds = S.farm.stats.rounds + 1 end
            wasLobby = true
            table.clear(tracked)
            releaseMove()
            if not S.farm.queue then S.farm.state = "Waiting in lobby"; return end
            local st = ws.Lobby:FindFirstChild("Start")
            local tch = st and st:FindFirstChild("Touch")
            if tch then
                local hr = hrpOf(lp)
                local now = os.clock()
                if hr and padOutUntil > now and padOutPos then
                    S.farm.state = "Re-entering queue pad"
                    local h = hum(lp)
                    if h then h:MoveTo(padOutPos) end
                    return
                end
                if hr then
                    local flat = Vector3.new(hr.Position.X - tch.Position.X, 0, hr.Position.Z - tch.Position.Z)
                    if flat.Magnitude < 6 then
                        if padT == 0 then padT = now end
                        if now - padT > 2.5 then
                            padT = 0
                            local away = flat.Magnitude > 0.5 and flat.Unit or Vector3.new(tch.CFrame.LookVector.X, 0, tch.CFrame.LookVector.Z).Unit
                            local out = tch.Position + away * 16
                            padOutPos = Vector3.new(out.X, hr.Position.Y, out.Z)
                            padOutUntil = now + 1.4
                            return
                        end
                    else
                        padT = 0
                    end
                end
                S.farm.state = "Walking to queue pad"
                walkTo(tch.Position, dt)
            end
            return
        end
        wasLobby = false
        local hp = lp:GetAttribute("Health")
        if type(hp) == "number" and hp <= 0 then
            if wasAlive then S.farm.stats.deaths = S.farm.stats.deaths + 1 end
            wasAlive = false
            S.farmTarget = nil
            S.farm.lookAt = nil
            wps = nil
            table.clear(stall)
            table.clear(huntBad)
            shotBusy = false
            dbg.fails = 0
            releaseMove()
            S.farm.state = "Dead, respawning"
            return
        end
        wasAlive = true
        if lp:GetAttribute("combatPaused") then
            S.farmTarget = nil
            S.farm.lookAt = nil
            S.farm.state = "Round paused"
            return
        end
        for m, prev in tracked do
            if not m.Parent then
                tracked[m] = nil
            else
                local now = entHealth(m)
                if prev > 0 and now <= 0 then S.farm.stats.kills = S.farm.stats.kills + 1 end
                tracked[m] = now
            end
        end
        for m in stall do if not m.Parent then stall[m] = nil end end
        for m, t in huntBad do if not m.Parent or os.clock() > t then huntBad[m] = nil end end
        local me = hrpOf(lp)
        if not me then return end
        if S.knifeTarget and S.knifeTarget.Parent then
            S.farmTarget = nil
            S.farm.lookAt = nil
            local h = hum(lp)
            if h then h:MoveTo(me.Position) end
            wps = nil
            releaseMove()
            S.farm.state = "Knifing " .. S.knifeTarget.Name
            return
        end
        local best, bestScore, bestVis
        local nowT = os.clock()
        table.clear(clearOf)
        local thr = S.farm.threatFirst and S.updThreats()
        for _, m in entList() do
            local stl = stall[m]
            if stl and stl.skip and nowT < stl.skip then continue end
            local hb = huntBad[m]
            if hb and nowT < hb then continue end
            if entAlive(m) and not entTeam(m) then
                local d = (entRoot(m).Position - me.Position).Magnitude
                local cpart = d <= S.farm.range and clearShot(m) or nil
                local v = cpart ~= nil
                if cpart then clearOf[m] = cpart end
                if cpart and cpart.Name == "Head" then d = d - 1000 end
                local score = v and d - 100000 or d
                if engM == m and v then score = score - 50 end
                if thr and v and thr[m] then score = score - 400 end
                if not bestScore or score < bestScore then best, bestScore, bestVis = m, score, v end
            end
        end
        if not best then
            S.farmTarget = nil
            S.farm.shotPart = nil
            stopWalk()
            S.farm.state = "No enemies"
            return
        end
        if bestVis then
            visT = nowT
            hunt = nil
            engage(best, me, dt, clearOf[best])
        elseif engM and engM.Parent and entAlive(engM) and nowT - visT < 0.45 then
            engage(engM, me, dt, nil)
        else
            S.farmTarget = nil
            S.farm.shotPart = nil
            releaseMove()
            local now2 = os.clock()
            if not hunt or not hunt.Parent or not entAlive(hunt) or now2 - huntT > 3 then
                if hunt ~= best then dbg.stuckJumps = 0 end
                hunt = best
                huntT = now2
            end
            S.farm.state = "Moving to " .. hunt.Name
            walkTo(entRoot(hunt).Position, dt)
        end
    end

    task.spawn(function()
        while running do
            task.wait(0.05)
            local now = os.clock()
            local dt = math.min(now - lastTick, 0.5)
            lastTick = now
            if S.farm.on then
                if S.farm.stats.start == 0 then S.farm.stats.start = now end
                local fs = S.farm.stats
                if (S.farm.stopMin > 0 and now - fs.start > S.farm.stopMin * 60) or (S.farm.stopKills > 0 and fs.kills - (S.farm.stopBase or 0) >= S.farm.stopKills) then
                    if S.farmStop then pcall(S.farmStop) else S.farm.on = false end
                end
                local ok, e = pcall(tick, dt)
                if not ok then dbg.lastErr = tostring(e) end
            else
                if S.farmTarget then S.farmTarget = nil end
                if wps then stopWalk() end
                S.farm.moveOv = nil
                S.farm.lookAt = nil
                S.farm.state = "Off"
            end
        end
    end)
end

S.knife = { on = false, range = 7, stab = 5.5 }
S.knifeTarget = nil
do
    local lastStab, running, lockT, ignore = 0, true, 0, {}
    Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() running = false; S.knifeTarget = nil end }
    local KB, F = Enum.UserInputType.Keyboard, Enum.KeyCode.F
    local function knifeStep()
            local active = S.knife.on or (S.farm.on and S.farm.melee)
            local me = hrpOf(lp)
            if not active or not me or ws:FindFirstChild("Lobby") or not meActive() then
                S.knifeTarget = nil
                return
            end
            local best, bd
            local now = os.clock()
            for _, m in entList() do
                local ig = ignore[m]
                if (not ig or now > ig) and entAlive(m) and not entTeam(m) then
                    local d = (entRoot(m).Position - me.Position).Magnitude
                    if d <= S.knife.range and (not bd or d < bd) then best, bd = m, d end
                end
            end
            if best ~= S.knifeTarget then lockT = now end
            if best and now - lockT > 0.8 then
                ignore[best] = now + 2
                best = nil
            end
            S.knifeTarget = best
            local r = best and entRoot(best)
            if r then
                local flat = Vector3.new(r.Position.X - me.Position.X, 0, r.Position.Z - me.Position.Z)
                local look = cam.CFrame.LookVector
                local fl = Vector3.new(look.X, 0, look.Z)
                local ang = 0
                if flat.Magnitude > 0.1 and fl.Magnitude > 0.1 then ang = math.deg(math.acos(math.clamp(flat.Unit:Dot(fl.Unit), -1, 1))) end
                if bd <= S.knife.stab and ang < 22 and os.clock() - lastStab > 0.9 then
                    lastStab = os.clock()
                    S.act("QuickMelee", true, KB, F, true)
                    task.delay(0.06, function() S.act("QuickMelee", false, KB, F, true) end)
                end
            end
    end
    task.spawn(function()
        local n = 0
        while running do
            task.wait(0.05)
            local ok = pcall(knifeStep)
            if not ok then S.knifeTarget = nil end
            n = n + 1
            if n % 200 == 0 then
                local now = os.clock()
                for m, t in ignore do if now > t or not m.Parent then ignore[m] = nil end end
            end
        end
    end)
end

S.aa = { on = false, yawMode = "Spin", pitchMode = "Down", speed = 720, faceShot = true }
S.lastFireT = 0
do
    guard("AntiAim", function()
            local cm = rs:FindFirstChild("Common")
            local nh = cm and cm:FindFirstChild("NetworkHelper")
            local pk = nh and nh:FindFirstChild("Packets")
            local esm = pk and pk:FindFirstChild("EntityService")
            local P = safeReq(esm)
            if type(P) ~= "table" then return nil end
            local q
            local function find(t, d)
                if d > 5 or type(t) ~= "table" or q then return end
                for k, v in pairs(t) do
                    if k == "PitchYaw" and type(v) == "table" and type(rawget(v, "invoke")) == "function" then q = v return end
                    if type(v) == "table" then find(v, d + 1) end
                end
            end
            find(P, 0)
            if not q then return nil end
            local orig = q.invoke
            local TAU = math.pi * 2
            local function wrapYaw(y) return (y + math.pi) % TAU - math.pi end
            q.invoke = function(data, ...)
                S.aaSent = os.clock()
                if S.aa.on and type(data) == "table" and type(data.Yaw) == "number" then
                    local t = os.clock()
                    local yaw, pitch = data.Yaw, data.Pitch or 0
                    local tgt
                    if S.aa.faceShot and t - S.lastFireT < 0.35 then
                        local m = S.farmTarget or S.knifeTarget
                        if not m and S.sa.on then
                            local c = saAim()
                            m = c and c.m
                        end
                        local part = m and m.Parent and (entPart(m, "Head") or entRoot(m))
                        if part then
                            local d = (part.Position - cam.CFrame.Position).Unit
                            tgt = true
                            yaw = math.atan2(-d.X, -d.Z)
                            pitch = math.asin(math.clamp(d.Y, -1, 1))
                        end
                    end
                    if not tgt then
                        local ym = S.aa.yawMode
                        if ym == "Spin" then yaw = (t * math.rad(S.aa.speed)) % TAU
                        elseif ym == "Backwards" then yaw = yaw + math.pi
                        elseif ym == "Sideways" then yaw = yaw + math.pi / 2
                        elseif ym == "Jitter" then yaw = yaw + ((math.floor(t * 12) % 2 == 0) and 1 or -1) * math.rad(70) end
                        local pm = S.aa.pitchMode
                        if pm == "Down" then pitch = -1.5
                        elseif pm == "Up" then pitch = 1.5
                        elseif pm == "Jitter" then pitch = (math.floor(t * 10) % 2 == 0) and -1.5 or 1.5 end
                    end
                    data.Yaw = wrapYaw(yaw)
                    data.Pitch = math.clamp(pitch, -1.55, 1.55)
                end
                return orig(data, ...)
            end
            local mineInv = q.invoke
            Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() if q.invoke == mineInv then q.invoke = orig end end }
            S.aaPump = function()
                local lk = cam.CFrame.LookVector
                task.spawn(pcall, mineInv, { Time = ws:GetServerTimeNow(), Pitch = math.asin(math.clamp(lk.Y, -1, 1)), Yaw = math.atan2(-lk.X, -lk.Z) })
            end
            return function() return q.invoke == mineInv end
    end)
    regCon(run.Heartbeat, function()
        if S.aa.on and S.aaPump and os.clock() - (S.aaSent or 0) > 0.05 then
            S.aaSent = os.clock()
            S.aaPump()
        end
    end)
    local gRun = true
    S.hooks = Guard
    Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() gRun = false end }
    task.spawn(function()
        pcall(setidf, 2)
        while gRun do
            for _, g in Guard do
                local okC, alive = false, false
                if g.check then okC, alive = pcall(g.check) end
                if not (okC and alive) then
                    if g.check then g.fixes = g.fixes + 1 end
                    local okI, chk = pcall(g.install)
                    g.check = okI and type(chk) == "function" and chk or nil
                    if not okI then g.err = tostring(chk) end
                end
            end
            task.wait(2)
        end
    end)
end

do
local E = S.esp
E.on = false
E.players = true
E.npcs = false
E.showTeam = false
E.showFriends = true
E.maxDist = 2500
E.fade = true
E.box = false
E.boxStyle = "Full"
E.boxFill = false
E.fillAlpha = 0.15
E.outline = true
E.thick = 1
E.name = false
E.nameMode = "Display"
E.dist = false
E.weapon = false
E.textSize = 13
E.health = false
E.healthText = false
E.hpSmooth = true
E.tracer = false
E.tracerOrigin = "Bottom"
E.tracerTo = "Feet"
E.arrows = false
E.arrowRadius = 140
E.arrowSize = 14
E.skel = false
E.headDot = false
E.look = false
E.chams = false
E.chamsThrough = true
E.chamsFill = 0.55
E.chamsOutline = 0
E.visCheck = false
E.targetHL = true
E.rainbow = false
E.npcCol = rgb(255, 170, 60)
E.visCol = rgb(90, 255, 130)
E.targetCol = rgb(255, 235, 70)
E.xhair = false
E.xSize = 8
E.xGap = 4
E.xThick = 2
E.xDot = false
E.xCol = rgb(255, 255, 255)
E.threat = false
E.threatCol = rgb(255, 130, 20)

local BLACK = rgb(0, 0, 0)
local WHITE = rgb(255, 255, 255)
local TXT = { Center = true, Outline = true, OutlineColor = BLACK, Font = 2, ZIndex = 3 }

local R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"},
}
local R6 = {
    {"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},
    {"Torso","Left Leg"},{"Torso","Right Leg"},
}

local SKEY, CKEY, COKEY = {}, {}, {}
for i = 1, 14 do SKEY[i] = "s" .. i end
for i = 1, 8 do CKEY[i] = "c" .. i; COKEY[i] = "co" .. i end

local pool = {}

local function use(o, k, kind, props)
    local d = o.d[k]
    if not d then
        d = makeDraw(kind, props)
        o.d[k] = d
    end
    o.cur[d] = true
    return d
end

local function flushEntry(o)
    for d in o.prev do
        if not o.cur[d] then pcall(function() d.Visible = false end) end
    end
    o.prev, o.cur = o.cur, o.prev
    table.clear(o.cur)
end

local function hideEntry(o)
    for d in o.prev do pcall(function() d.Visible = false end) end
    table.clear(o.prev)
    table.clear(o.cur)
    if o.hl then pcall(function() o.hl.Enabled = false end) end
    if o.b3 then pcall(function() o.b3.Visible = false end) end
end

local function freePool(key)
    local o = pool[key]
    if not o then return end
    for _, d in o.d do Reg.draws[d] = nil; pcall(function() d.Visible = false; d:Remove() end) end
    if o.hl then Reg.inst[o.hl] = nil; pcall(function() o.hl:Destroy() end) end
    if o.b3 then Reg.inst[o.b3] = nil; pcall(function() o.b3:Destroy() end) end
    pool[key] = nil
end


local function pSq(d, x, y, w, h, col, a)
    d.Position = v2(x, y); d.Size = v2(w, h); d.Color = col; d.Transparency = a; d.Visible = true
end

local function pLn(d, p1, p2, col, th, a)
    d.From = p1; d.To = p2; d.Color = col; d.Thickness = th; d.Transparency = a; d.Visible = true
end

local function pTx(d, s, x, y, col, size, a)
    d.Text = s; d.Position = v2(x, y); d.Color = col; d.Size = size; d.Transparency = a; d.Visible = true
end

local function proj(p)
    local s = cam:WorldToViewportPoint(p)
    return v2(s.X, s.Y), s.Z
end

local function boxOf(h, root, head)
    local top = head and (head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.2, 0)) or (root.Position + Vector3.new(0, 2.5, 0))
    local legs = (h.RigType == Enum.HumanoidRigType.R15) and h.HipHeight or 2
    local bot = root.Position - Vector3.new(0, root.Size.Y * 0.5 + legs + 0.1, 0)
    local t, tz = proj(top)
    local b, bz = proj(bot)
    if tz <= 0 or bz <= 0 then return nil end
    local r = proj(root.Position)
    local hh = math.max(b.Y - t.Y, 4)
    local ww = math.max(hh * 0.55, 3)
    return r.X - ww * 0.5, t.Y, ww, hh
end

local function rayVis(model, part)
    local origin = cam.CFrame.Position
    local hit = ws:Raycast(origin, part.Position - origin, raycastParams)
    return (not hit) or hit.Instance:IsDescendantOf(model)
end

local chamsQueue = {}
local curTarget

local function drawTarget(key, model, isNpc, now, fdt)
    local root = entRoot(model)
    if not root or not entAlive(model) then return false end
    local h = entHum(model)
    if not h then return false end
    local head = entHead(model)
    local rigM = entRig(model)
    local dist = (root.Position - cam.CFrame.Position).Magnitude
    if dist > E.maxDist then return false end
    local friend = entFriend(model)
    local team = entTeam(model)
    if team and not E.showTeam then return false end
    if friend and not E.showFriends then return false end

    local o = pool[key]
    if not o then
        o = { d = {}, cur = {}, prev = {}, hpS = 1, vis = true, visT = 0, extT = 0 }
        pool[key] = o
    end

    if E.visCheck and now - o.visT > 0.12 then
        o.visT = now
        o.vis = rayVis(model, head or root)
    end

    local col
    if E.rainbow then col = Color3.fromHSV((now * 0.2) % 1, 0.8, 1)
    elseif isNpc then col = E.npcCol
    elseif team then col = E.teamCol
    elseif friend then col = E.friendCol
    else col = E.enemyCol end
    if E.targetHL and curTarget ~= nil and curTarget == key then
        col = E.targetCol
    elseif E.visCheck and o.vis and not team then
        col = E.visCol
    end
    local threat = E.threat and S.threats[model]
    if threat then col = E.threatCol end

    local a = 1
    if E.fade then a = math.clamp(1 - (dist / E.maxDist) * 0.75, 0.25, 1) end
    local th = E.thick
    local ts = E.textSize
    local hpv, hpm = entHealth(model)
    local frac = math.clamp(hpv / hpm, 0, 1)
    if E.hpSmooth then
        o.hpS = o.hpS + (frac - o.hpS) * math.min(1, fdt * 8)
    else
        o.hpS = frac
    end

    if E.box and E.boxStyle == "3D" then
        if not o.b3 or not o.b3.Parent then
            local b = Instance.new("BoxHandleAdornment")
            b.Name = newGuid(8)
            b.AlwaysOnTop = true
            b.ZIndex = 5
            b.Parent = model
            o.b3 = regInst(b)
            o.extT = 0
        end
        if now - o.extT > 2 then
            o.extT = now
            local ok, cf, size = pcall(model.GetBoundingBox, model)
            if ok then
                o.ext = size
                o.extCf = root.CFrame:ToObjectSpace(cf)
            else
                o.ext = Vector3.new(4, 6, 2)
                o.extCf = CFrame.new()
            end
        end
        o.b3.Adornee = root
        o.b3.Size = o.ext
        o.b3.CFrame = o.extCf
        o.b3.Color3 = col
        o.b3.Transparency = 1 - 0.45 * a
        o.b3.Visible = true
    elseif o.b3 then
        o.b3.Visible = false
    end

    local x, y, w, hh = boxOf(h, root, head)
    local vs = cam.ViewportSize
    local onScreen = x ~= nil and not (x + w < 0 or x > vs.X or y + hh < 0 or y > vs.Y)

    if onScreen then
        if E.box and E.boxStyle ~= "3D" then
            if E.boxFill then
                pSq(use(o, "bf", "Square", { Filled = true, ZIndex = 0 }), x, y, w, hh, col, E.fillAlpha * a)
            end
            if E.boxStyle == "Corner" then
                local cl = math.max(math.min(w, hh) * 0.28, 3)
                local x2, y2 = x + w, y + hh
                local P1 = { v2(x, y), v2(x, y), v2(x2, y), v2(x2, y), v2(x, y2), v2(x, y2), v2(x2, y2), v2(x2, y2) }
                local P2 = { v2(x + cl, y), v2(x, y + cl), v2(x2 - cl, y), v2(x2, y + cl), v2(x + cl, y2), v2(x, y2 - cl), v2(x2 - cl, y2), v2(x2, y2 - cl) }
                for i = 1, 8 do
                    if E.outline then pLn(use(o, COKEY[i], "Line", { ZIndex = 1 }), P1[i], P2[i], BLACK, th + 2, a) end
                    pLn(use(o, CKEY[i], "Line", { ZIndex = 2 }), P1[i], P2[i], col, th, a)
                end
            else
                if E.outline then
                    local bo = use(o, "bo", "Square", { Filled = false, ZIndex = 1 })
                    pSq(bo, x, y, w, hh, BLACK, a)
                    bo.Thickness = th + 2
                end
                local b = use(o, "b", "Square", { Filled = false, ZIndex = 2 })
                pSq(b, x, y, w, hh, col, a)
                b.Thickness = th
            end
        end

        if E.health then
            local bx = x - 5 - th
            pSq(use(o, "ho", "Square", { Filled = true, ZIndex = 1 }), bx - 1, y - 1, 4, hh + 2, BLACK, a)
            local fh = hh * o.hpS
            pSq(use(o, "hb", "Square", { Filled = true, ZIndex = 2 }), bx, y + hh - fh, 2, fh, Color3.fromHSV(0.33 * o.hpS, 0.9, 1), a)
            if E.healthText and frac < 0.999 then
                pTx(use(o, "ht", "Text", TXT), tostring(math.floor(hpv + 0.5)), bx, y + hh - fh - ts + 1, WHITE, ts - 2, a)
            end
        end

        if E.name then
            local dn, un = entName(model)
            local nm = E.nameMode == "Username" and un or dn
            pTx(use(o, "nm", "Text", TXT), nm, x + w * 0.5, y - ts - 3, col, ts, a)
        end

        local info
        if E.dist then info = ("%dm"):format(math.floor(dist + 0.5)) end
        if E.weapon then
            local tool = model:FindFirstChildOfClass("Tool")
            local wn = (tool and tool.Name) or model:GetAttribute("Weapon") or model:GetAttribute("EquippedWeapon")
            if wn then info = info and (info .. "  " .. tostring(wn)) or tostring(wn) end
        end
        if info then
            pTx(use(o, "in", "Text", TXT), info, x + w * 0.5, y + hh + 2, WHITE, ts - 1, a)
        end
        if threat then
            pTx(use(o, "tw", "Text", TXT), "AIMING AT YOU", x + w * 0.5, y + hh + (info and ts + 3 or 2), E.threatCol, ts - 1, 1)
        end

        if E.skel then
            local rig = h.RigType == Enum.HumanoidRigType.R15 and R15 or R6
            for i, sg in rig do
                local p1, p2 = rigM:FindFirstChild(sg[1]), rigM:FindFirstChild(sg[2])
                if p1 and p2 then
                    local s1, z1 = proj(p1.Position)
                    local s2, z2 = proj(p2.Position)
                    if z1 > 0 and z2 > 0 then
                        pLn(use(o, SKEY[i], "Line", { ZIndex = 2 }), s1, s2, col, th, a)
                    end
                end
            end
        end

        if E.headDot and head then
            local c, cz = proj(head.Position)
            if cz > 0 then
                local e = proj(head.Position + cam.CFrame.UpVector * head.Size.Y * 0.5)
                local cd = use(o, "hd", "Circle", { Filled = false, NumSides = 24, ZIndex = 3 })
                cd.Position = c
                cd.Radius = math.max((e - c).Magnitude, 2)
                cd.Color = col
                cd.Thickness = th
                cd.Transparency = a
                cd.Visible = true
            end
        end

        if E.look and head then
            local s1, z1 = proj(head.Position)
            local s2, z2 = proj(head.Position + head.CFrame.LookVector * 6)
            if z1 > 0 and z2 > 0 then
                pLn(use(o, "lk", "Line", { ZIndex = 2 }), s1, s2, col, th, a)
            end
        end

        if E.tracer then
            local from
            if E.tracerOrigin == "Top" then from = v2(vs.X * 0.5, 0)
            elseif E.tracerOrigin == "Center" then from = v2(vs.X * 0.5, vs.Y * 0.5)
            elseif E.tracerOrigin == "Mouse" then from = mouseLoc()
            else from = v2(vs.X * 0.5, vs.Y) end
            local to = E.tracerTo == "Head" and v2(x + w * 0.5, y) or v2(x + w * 0.5, y + hh)
            pLn(use(o, "tr", "Line", { ZIndex = 1 }), from, to, col, th, a)
        end
    elseif E.arrows then
        local s, z = proj(root.Position)
        local c = v2(vs.X * 0.5, vs.Y * 0.5)
        local dir = s - c
        if z < 0 then dir = -dir end
        if dir.Magnitude < 1 then dir = v2(0, -1) end
        dir = dir.Unit
        local pos = c + dir * E.arrowRadius
        local sz = E.arrowSize
        local perp = v2(-dir.Y, dir.X)
        local tri = use(o, "ar", "Triangle", { Filled = true, ZIndex = 4 })
        tri.PointA = pos + dir * sz
        tri.PointB = pos - dir * sz * 0.5 + perp * sz * 0.7
        tri.PointC = pos - dir * sz * 0.5 - perp * sz * 0.7
        tri.Color = col
        tri.Transparency = math.max(a, 0.6)
        tri.Visible = true
        if E.dist then
            local lp2 = pos - dir * (sz + 10)
            pTx(use(o, "ad", "Text", TXT), ("%dm"):format(math.floor(dist + 0.5)), lp2.X, lp2.Y - ts * 0.5, WHITE, ts - 2, a)
        end
    end

    if E.chams then
        if not o.hl or not o.hl.Parent then
            local hl = Instance.new("Highlight")
            hl.Name = newGuid(8)
            hl.Enabled = false
            hl.Parent = model
            o.hl = regInst(hl)
        end
        o.hl.Adornee = model
        o.hl.FillColor = col
        o.hl.OutlineColor = col:Lerp(WHITE, 0.55)
        o.hl.FillTransparency = E.chamsFill
        o.hl.OutlineTransparency = E.chamsOutline
        o.hl.DepthMode = E.chamsThrough and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
        chamsQueue[#chamsQueue + 1] = { o = o, d = dist }
    elseif o.hl then
        o.hl.Enabled = false
    end

    flushEntry(o)
    return true
end

local espOff = true
local espAcc = 0
local seen = {}
regCon(run.RenderStepped, function(dt)
    espAcc = espAcc + dt
    if mobile and espAcc < 1 / math.max(tcfg.refreshHz, 20) then return end
    local fdt = espAcc
    espAcc = 0
    if not E.on then
        if not espOff then
            for _, o in pool do hideEntry(o) end
            espOff = true
        end
        return
    end
    espOff = false
    local now = os.clock()
    curTarget = nil
    if E.targetHL and S.aim.on then
        local ok, t = pcall(pickTarget)
        if ok then curTarget = t end
    end
    table.clear(chamsQueue)
    table.clear(seen)
    if E.threat then S.updThreats() end
    for _, m in entList() do
        local isNpc = not entPlayer(m) and not entIsBot(m)
        if (isNpc and E.npcs) or ((not isNpc) and E.players) then
            local ok, shown = pcall(drawTarget, m, m, isNpc, now, fdt)
            if ok and shown then seen[m] = true end
        end
    end
    for k, o in pool do
        if not seen[k] then
            hideEntry(o)
            if typeof(k) == "Instance" and k:IsA("Model") and not k.Parent then freePool(k) end
        end
    end
    table.sort(chamsQueue, function(p, q) return p.d < q.d end)
    for i, c in chamsQueue do
        pcall(function() c.o.hl.Enabled = i <= 30 end)
    end
end)

local XDIRS = { v2(1, 0), v2(-1, 0), v2(0, 1), v2(0, -1) }
local xd, xOn = {}, false
regCon(run.RenderStepped, function()
    if not E.xhair then
        if xOn then
            for _, d in xd do pcall(function() d.Visible = false end) end
            xOn = false
        end
        return
    end
    xOn = true
    local vs = cam.ViewportSize
    local c = v2(vs.X * 0.5, vs.Y * 0.5)
    local g, s = E.xGap, E.xSize
    for i, d in XDIRS do
        local ok = "o" .. i
        local lk = "l" .. i
        xd[ok] = xd[ok] or makeDraw("Line", { ZIndex = 4 })
        xd[lk] = xd[lk] or makeDraw("Line", { ZIndex = 5 })
        local p1, p2 = c + d * g, c + d * (g + s)
        pLn(xd[ok], p1 - d, p2 + d, BLACK, E.xThick + 2, 1)
        pLn(xd[lk], p1, p2, E.xCol, E.xThick, 1)
    end
    xd.dot = xd.dot or makeDraw("Circle", { Filled = true, NumSides = 12, ZIndex = 5 })
    if E.xDot then
        xd.dot.Position = c
        xd.dot.Radius = math.max(E.xThick * 0.75, 1.5)
        xd.dot.Color = E.xCol
        xd.dot.Transparency = 1
        xd.dot.Visible = true
    else
        xd.dot.Visible = false
    end
end)

end


S.hud = { warn = false, radar = false, rRange = 150, rSize = 105, rCorner = "Top Right", info = false, autoReload = false }
do
    local H = S.hud
    local K, W, ORANGE = rgb(0, 0, 0), rgb(255, 255, 255), rgb(255, 130, 20)
    local warnTx, rBg, rRing, rH, rV, rMe
    local dots, infoTx, infoLines = {}, {}, {}
    local hudOn, infoT, reloadT = false, 0, 0
    local st = { lastK = nil, lastD = nil, streak = 0 }
    local function hideAll()
        for _, d in { warnTx, rBg, rRing, rH, rV, rMe } do pcall(function() d.Visible = false end) end
        for _, d in dots do pcall(function() d.Visible = false end) end
        for _, d in infoTx do pcall(function() d.Visible = false end) end
    end
    local function curTarget()
        local t = S.farmTarget or auraTarget
        if not t and S.sa.on then
            local c = saAim()
            t = c and c.m
        end
        if not t and S.aim.on then t = pickTarget() end
        return t
    end
    local function refreshInfo()
        local k, d = lp:GetAttribute("Killed"), lp:GetAttribute("Death")
        k, d = tonumber(k) or 0, tonumber(d) or 0
        if st.lastK and k > st.lastK then st.streak = st.streak + (k - st.lastK) end
        if st.lastD and d > st.lastD then st.streak = 0 end
        if st.lastK and k < st.lastK then st.streak = 0 end
        st.lastK, st.lastD = k, d
        local best = tonumber(lp:GetAttribute("MaxKillStreak")) or 0
        table.clear(infoLines)
        infoLines[1] = ("Kills %d   Deaths %d   K/D %.2f"):format(k, d, d > 0 and k / d or k)
        infoLines[2] = ("Streak %d   Best %d"):format(st.streak, math.max(best, st.streak))
        local t = curTarget()
        local me = hrpOf(lp)
        if t and t.Parent and entAlive(t) and me then
            local hp = entHealth(t)
            infoLines[3] = ("Target %s   %d HP   %d m"):format(t.Name, math.floor(hp + 0.5), math.floor((entRoot(t).Position - me.Position).Magnitude + 0.5))
        else
            infoLines[3] = "Target none"
        end
        local ammo = "-"
        if GAME.CS then
            local ok, w = pcall(GAME.CS.GetCurrentWeapon)
            local am = ok and type(w) == "table" and rawget(w, "_Ammo")
            if am and am.InfAmmo then ammo = "unlimited"
            elseif am and type(am.Ammo) == "number" then ammo = ("%d / %d"):format(am.Ammo, tonumber(am.AmmoClipSize) or am.Ammo) end
        end
        infoLines[4] = "Ammo " .. ammo
    end
    regCon(run.RenderStepped, function()
        if not (H.warn or H.radar or H.info) then
            if hudOn then hideAll(); hudOn = false end
            return
        end
        hudOn = true
        local vs = cam.ViewportSize
        local thr = (H.warn or H.radar) and S.updThreats() or {}
        if H.warn then
            local n = 0
            for _ in thr do n = n + 1 end
            warnTx = warnTx or makeDraw("Text", { Center = true, Outline = true, OutlineColor = K, Font = 2, ZIndex = 8 })
            if n > 0 then
                warnTx.Text = n == 1 and "1 ENEMY AIMING AT YOU" or (n .. " ENEMIES AIMING AT YOU")
                warnTx.Position = v2(vs.X * 0.5, vs.Y * 0.2)
                warnTx.Size = 20
                warnTx.Color = ORANGE
                warnTx.Transparency = 0.6 + 0.4 * math.abs(math.sin(os.clock() * 5))
                warnTx.Visible = true
            else
                warnTx.Visible = false
            end
        elseif warnTx then
            warnTx.Visible = false
        end
        if H.radar then
            local R = H.rSize
            local left = H.rCorner == "Top Left" or H.rCorner == "Bottom Left"
            local top = H.rCorner == "Top Left" or H.rCorner == "Top Right"
            local c = v2(left and R + 16 or vs.X - R - 16, top and vs.Y * 0.34 + R or vs.Y * 0.86 - R)
            rBg = rBg or makeDraw("Circle", { Filled = true, NumSides = 48, ZIndex = 1 })
            rRing = rRing or makeDraw("Circle", { Filled = false, NumSides = 48, ZIndex = 2, Thickness = 1.5 })
            rH = rH or makeDraw("Line", { ZIndex = 2, Thickness = 1 })
            rV = rV or makeDraw("Line", { ZIndex = 2, Thickness = 1 })
            rMe = rMe or makeDraw("Triangle", { Filled = true, ZIndex = 4 })
            rBg.Position = c; rBg.Radius = R; rBg.Color = rgb(12, 12, 16); rBg.Transparency = 0.6; rBg.Visible = true
            rRing.Position = c; rRing.Radius = R; rRing.Color = S.aim.fovCol; rRing.Transparency = 0.9; rRing.Visible = true
            rH.From = c - v2(R, 0); rH.To = c + v2(R, 0); rH.Color = W; rH.Transparency = 0.15; rH.Visible = true
            rV.From = c - v2(0, R); rV.To = c + v2(0, R); rV.Color = W; rV.Transparency = 0.15; rV.Visible = true
            rMe.PointA = c + v2(0, -7); rMe.PointB = c + v2(-5, 5); rMe.PointC = c + v2(5, 5); rMe.Color = W; rMe.Transparency = 1; rMe.Visible = true
            local look = cam.CFrame.LookVector
            local f = Vector3.new(look.X, 0, look.Z)
            f = f.Magnitude > 0.01 and f.Unit or Vector3.new(0, 0, -1)
            local rt = f:Cross(Vector3.yAxis)
            local me = hrpOf(lp)
            local mp = me and me.Position or cam.CFrame.Position
            local scale = R / math.max(H.rRange, 10)
            local i = 0
            for _, m in entList() do
                local team = entTeam(m)
                if (not team or S.esp.showTeam) and entAlive(m) then
                    local r = entRoot(m)
                    local rel = r.Position - mp
                    local pt = v2(rel:Dot(rt), -rel:Dot(f)) * scale
                    if pt.Magnitude > R - 5 then pt = pt.Unit * (R - 5) end
                    i = i + 1
                    local d = dots[i]
                    if not d then d = makeDraw("Circle", { Filled = true, NumSides = 12, ZIndex = 3 }); dots[i] = d end
                    d.Position = c + pt
                    d.Radius = thr[m] and 4.5 or 3.5
                    d.Color = thr[m] and ORANGE or (team and S.esp.teamCol or S.esp.enemyCol)
                    d.Transparency = 1
                    d.Visible = true
                end
            end
            for j = i + 1, #dots do dots[j].Visible = false end
        elseif rBg then
            for _, d in { rBg, rRing, rH, rV, rMe } do d.Visible = false end
            for _, d in dots do d.Visible = false end
        end
        if H.info then
            local now = os.clock()
            if now - infoT > 0.25 then infoT = now; pcall(refreshInfo) end
            local y0 = (S.hud.radar and S.hud.rCorner == "Top Left") and vs.Y * 0.36 + S.hud.rSize * 2 or vs.Y * 0.42
            for i2 = 1, 4 do
                local d = infoTx[i2]
                if not d then d = makeDraw("Text", { Center = false, Outline = true, OutlineColor = K, Font = 2, ZIndex = 8 }); infoTx[i2] = d end
                d.Text = infoLines[i2] or ""
                d.Position = v2(16, y0 + (i2 - 1) * 18)
                d.Size = 15
                d.Color = i2 == 3 and S.esp.targetCol or W
                d.Transparency = 1
                d.Visible = true
            end
        else
            for _, d in infoTx do d.Visible = false end
        end
    end)
    regCon(run.Heartbeat, function()
        if not H.autoReload or not GAME.CS or not meActive() then return end
        local now = os.clock()
        if now - reloadT < 2.5 or now - (S.lastFireT or 0) < 1.2 or S.knifeTarget then return end
        local ok, w = pcall(GAME.CS.GetCurrentWeapon)
        local am = ok and type(w) == "table" and rawget(w, "_Ammo")
        if not am or am.InfAmmo or type(am.Ammo) ~= "number" or type(am.AmmoClipSize) ~= "number" or am.Ammo >= am.AmmoClipSize then return end
        local me = hrpOf(lp)
        if not me then return end
        for _, m in entList() do
            if not entTeam(m) and entAlive(m) and (entRoot(m).Position - me.Position).Magnitude < 220 and visibleTo(m, "Head") then return end
        end
        reloadT = now
        S.act("Reload", true, Enum.UserInputType.Keyboard, Enum.KeyCode.R)
        task.delay(0.06, function() S.act("Reload", false, Enum.UserInputType.Keyboard, Enum.KeyCode.R) end)
    end)
end


S.lo = { on = false, pick = { Primary = "Rarest", Secondary = "Rarest", Glove = "Rarest" }, status = "Off", bad = {}, lastEquip = "" }
do
    local L = S.lo
    local SLOTS = { "Primary", "Secondary", "Glove" }
    local M = {}
    guard("Loadout", function()
        local rm, cf = rs:FindFirstChild("Remote"), rs:FindFirstChild("Config")
        local WSv = rm and safeReq(rm:FindFirstChild("WeaponService"))
        local BSv = rm and safeReq(rm:FindFirstChild("BackpackService"))
        local LSv = rm and safeReq(rm:FindFirstChild("LoadoutService"))
        local SSv = rm and safeReq(rm:FindFirstChild("StatusService"))
        local WCf = cf and safeReq(cf:FindFirstChild("WeaponConfig"))
        local Const = safeReq(rs:FindFirstChild("Constant"))
        if type(WSv) ~= "table" or type(BSv) ~= "table" or type(LSv) ~= "table" or type(WCf) ~= "table" or type(Const) ~= "table" then return nil end
        if type(LSv.SetSlot) ~= "function" or type(LSv.GetLoadouts) ~= "function" or type(WSv.GetContent) ~= "function" then return nil end
        M.WS, M.BS, M.LS, M.SS, M.WC, M.RO = WSv, BSv, LSv, SSv, WCf, Const.RarityOrder or {}
        M.StLoadout = Const.Status and Const.Status.Loadout
        return function() return true end
    end)
    local function slotsOf(cfg)
        local t = {}
        local acc = cfg.AcceptSlots
        if type(acc) == "table" then
            for a, b in pairs(acc) do t[type(a) == "number" and b or a] = true end
        end
        return t
    end
    local function rarityOf(cfg)
        return cfg.SecondaryRarity or cfg.Rarity or "Common"
    end
    local function usable(cfg)
        local okN, need = pcall(M.WS.IsBaseWeaponNeedly, cfg)
        if okN and need then
            local okB, base = pcall(M.WC.GetFamilyBaseWeapon, cfg.Family)
            local okC, cnt = pcall(M.WS.GetWeaponCount, okB and base or cfg.Family)
            if not okC or (tonumber(cnt) or 0) <= 0 then return false end
        end
        return true
    end
    local function content()
        if not M.WS then return nil end
        local ok, c = pcall(M.WS.GetContent)
        return ok and type(c) == "table" and c or nil
    end
    local function candidates(slot, all)
        local list = {}
        local c = content()
        if not c then return list end
        local now = os.clock()
        for key, v in pairs(c) do
            local cfg = type(v) == "table" and M.WC[v.Name]
            if cfg and slotsOf(cfg)[slot] and usable(cfg) and (all or not (L.bad[key] and now < L.bad[key])) then
                list[#list + 1] = { key = key, name = v.Name, rank = tonumber(M.RO[rarityOf(cfg)]) or 99, rarity = rarityOf(cfg) }
            end
        end
        table.sort(list, function(a, b)
            if a.rank ~= b.rank then return a.rank < b.rank end
            return a.name < b.name
        end)
        return list
    end
    local function loadouts()
        if not M.LS or M.LS.Inited == false then return nil end
        local ok, l = pcall(M.LS.GetLoadouts)
        return ok and type(l) == "table" and l or nil
    end
    local function activeId()
        local id
        if M.SS and M.StLoadout then
            local ok, v = pcall(M.SS.GetStatus, M.StLoadout)
            id = ok and tonumber(v)
        end
        return id or 1
    end
    local function current()
        local l = loadouts()
        if not l then return nil end
        local id = activeId()
        local lo = l[id]
        if type(lo) ~= "table" then return nil end
        return id, lo.Slots or {}
    end
    L.options = function(slot)
        local out, seen = { "Rarest", "Keep Current" }, {}
        if not M.WS then return out end
        for _, c in candidates(slot, true) do
            if not seen[c.name] then seen[c.name] = true; out[#out + 1] = c.name end
        end
        return out
    end
    L.summary = function()
        local id, bp = current()
        local c = content()
        if not id or not c then return "Waiting for the game to load your inventory." end
        local lines = {}
        for _, slot in SLOTS do
            local v = bp[slot] and c[bp[slot]]
            local cfg = v and M.WC[v.Name]
            lines[#lines + 1] = ("%s   %s%s"):format(slot == "Secondary" and "Knife" or slot, v and v.Name or "empty", cfg and ("  (" .. rarityOf(cfg) .. ")") or "")
        end
        return "Loadout " .. id .. "\n" .. table.concat(lines, "\n")
    end
    local lastTry = {}
    local function wantFor(slot, list, cur)
        local pick = L.pick[slot] or "Rarest"
        if pick == "Keep Current" then
            if cur == nil then return list[1] end
            return nil
        elseif pick ~= "Rarest" then
            for _, c in list do if c.name == pick then return c end end
        end
        return list[1]
    end
    L.step = function(force)
        local all = loadouts()
        if not all then L.status = "Waiting for the game"; return end
        local now = os.clock()
        local changed, failed = 0, 0
        for _, slot in SLOTS do
            local list = candidates(slot)
            for i, lo in pairs(all) do
                if type(lo) == "table" and lo.Unlocked then
                    local cur = lo.Slots and lo.Slots[slot]
                    local want = wantFor(slot, list, cur)
                    local tk = i .. slot
                    if want and cur ~= want.key and (force or now - (lastTry[tk] or 0) > 4) then
                        lastTry[tk] = now
                        pcall(M.LS.SetSlot, i, slot, want.key)
                        local after = loadouts()
                        local nowSlot = after and after[i] and after[i].Slots and after[i].Slots[slot]
                        if nowSlot == want.key then
                            changed = changed + 1
                            L.lastEquip = want.name
                        else
                            failed = failed + 1
                            L.bad[want.key] = now + 60
                        end
                    end
                end
            end
            if M.BS and M.BS.Inited ~= false then
                local okI, bid = pcall(M.BS.GetBackpackIdSelected)
                local okB, bp = pcall(M.BS.GetBackpack, okI and bid or 1)
                local want = okB and type(bp) == "table" and wantFor(slot, list, bp[slot])
                if want and bp[slot] ~= want.key then pcall(M.BS.TryEquip, bid, slot, want.key) end
            end
        end
        if changed > 0 then
            L.status = "Equipped " .. L.lastEquip .. ". It shows up in your hands after the next respawn."
        elseif failed > 0 then
            L.status = "The game refused one item, trying the next best one."
        else
            L.status = "Everything is already equipped."
        end
    end
    local running = true
    Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() running = false end }
    task.spawn(function()
        pcall(setidf, 2)
        while running do
            if L.on then
                local ok, e = pcall(L.step)
                if not ok then L.status = "Error: " .. tostring(e):sub(1, 80) end
            end
            task.wait(L.on and 5 or 1)
        end
    end)
end

local flyLV, flyAtt
local function flyApply()
    local ch = lp.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local h = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hrp or not h then return end
    if flyLV then Reg.inst[flyLV] = nil; pcall(function() flyLV:Destroy() end) end
    if flyAtt then Reg.inst[flyAtt] = nil; pcall(function() flyAtt:Destroy() end) end
    flyAtt = Instance.new("Attachment", hrp)
    flyLV = Instance.new("LinearVelocity")
    flyLV.Attachment0 = flyAtt
    flyLV.MaxForce = math.huge
    flyLV.RelativeTo = Enum.ActuatorRelativeTo.World
    flyLV.VectorVelocity = Vector3.new()
    flyLV.Parent = hrp
    regInst(flyLV); regInst(flyAtt)
    h.PlatformStand = false
end

S.feat.safe = true
S.feat.guardNote = 0
S.guarded = function(what)
    if S.feat.safe == false then return false end
    if ws:FindFirstChild("Lobby") then return false end
    if os.clock() - S.feat.guardNote > 6 then
        S.feat.guardNote = os.clock()
        pcall(function()
            sg:SetCore("SendNotification", { Title = "WIM Hub", Text = what .. " is off in matches (server kicks for teleport). Turn off Safe Mode to force it.", Duration = 5 })
        end)
    end
    return true
end

local function flyKill()
    if flyLV then Reg.inst[flyLV] = nil; pcall(function() flyLV:Destroy() end); flyLV = nil end
    if flyAtt then Reg.inst[flyAtt] = nil; pcall(function() flyAtt:Destroy() end); flyAtt = nil end
end

local flyTouch = Vector3.new()
regCon(run.RenderStepped, function()
    if not S.mv.fly or S.guarded("Fly") then flyKill(); return end
    if not flyLV then flyApply() end
    if not flyLV then return end
    local look = cam.CFrame.LookVector
    local right = cam.CFrame.RightVector
    local up = Vector3.new(0,1,0)
    local dir = Vector3.new()
    if hasKb then
        if uis:IsKeyDown(Enum.KeyCode.W) then dir = dir + look end
        if uis:IsKeyDown(Enum.KeyCode.S) then dir = dir - look end
        if uis:IsKeyDown(Enum.KeyCode.A) then dir = dir - right end
        if uis:IsKeyDown(Enum.KeyCode.D) then dir = dir + right end
        if uis:IsKeyDown(Enum.KeyCode.Space) then dir = dir + up end
        if uis:IsKeyDown(Enum.KeyCode.LeftControl) or uis:IsKeyDown(Enum.KeyCode.LeftShift) then dir = dir - up end
    end
    if mobile then
        local ch = lp.Character
        local h = ch and ch:FindFirstChildOfClass("Humanoid")
        if h and h.MoveDirection.Magnitude > 0 then
            dir = dir + Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z) * 1.5
            dir = dir + Vector3.new(0, look.Y, 0) * (dir.Magnitude > 0 and 1 or 0)
        end
        dir = dir + flyTouch
    end
    if dir.Magnitude > 0 then dir = dir.Unit end
    flyLV.VectorVelocity = dir * S.mv.flySpeed
end)

local wsBase
local function speedApply()
    local h = hum(lp)
    if not h then return end
    if S.mv.speedMode == "walkspeed" then
        wsBase = wsBase or 16
        ramp(h, "WalkSpeed", S.mv.speedVal, 0.3)
    end
end

local function speedOff()
    local h = hum(lp)
    if h and wsBase then ramp(h, "WalkSpeed", wsBase, 0.3) end
end

regCon(run.Heartbeat, function(dt)
    if not S.mv.speed or (S.mv.speedMode ~= "walkspeed" and S.guarded("Speed")) then return end
    local h = hum(lp)
    local hrp = hrpOf(lp)
    if not h or not hrp then return end
    if S.mv.speedMode == "cframe" then
        if h.MoveDirection.Magnitude > 0 then
            hrp.CFrame = hrp.CFrame + h.MoveDirection * S.mv.speedVal * dt
        end
    elseif S.mv.speedMode == "velocity" then
        if h.MoveDirection.Magnitude > 0 then
            local v = hrp.AssemblyLinearVelocity
            hrp.AssemblyLinearVelocity = Vector3.new(h.MoveDirection.X * S.mv.speedVal, v.Y, h.MoveDirection.Z * S.mv.speedVal)
        end
    end
end)

regCon(run.Stepped, function()
    if not S.mv.noclip or S.guarded("Noclip") then return end
    local ch = lp.Character
    if not ch then return end
    for _, part in ch:GetDescendants() do
        if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
    end
end)

regCon(uis.JumpRequest, function()
    if S.mv.ij then
        local h = hum(lp)
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

regCon(run.Heartbeat, function()
    if not S.mv.spider or S.guarded("Spider") then return end
    local ch = lp.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local h = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hrp or not h then return end
    local rp = RaycastParams.new()
    rp.FilterDescendantsInstances = { ch }
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local hit = ws:Raycast(hrp.Position, cam.CFrame.LookVector * 3, rp)
    if hit then hrp.CFrame = hrp.CFrame + Vector3.new(0, S.mv.spiderSpd * (1/60), 0) end
end)

local waypoints = {}
local wpFile = ("bphub_wp_%d.json"):format(game.PlaceId)
local function loadWp()
    local raw = readS(wpFile)
    if raw then
        local ok, d = pcall(Hs.JSONDecode, Hs, raw)
        if ok and type(d) == "table" then
            for k, v in d do waypoints[k] = Vector3.new(v.x, v.y, v.z) end
        end
    end
end
local function saveWp()
    local d = {}
    for k, v in waypoints do d[k] = { x = v.X, y = v.Y, z = v.Z } end
    writeS(wpFile, Hs:JSONEncode(d))
end
loadWp()

local tp = {}
function tp.player(p)
    if S.guarded("Teleport") then return end
    local a, b = hrpOf(lp), hrpOf(p)
    if a and b then a.CFrame = b.CFrame + Vector3.new(0, 3, 0) end
end
function tp.click()
    if S.guarded("Teleport") then return end
    local m = lp:GetMouse()
    local a = hrpOf(lp)
    if m.Target and a then a.CFrame = CFrame.new(m.Hit.Position + Vector3.new(0, 3, 0)) end
end
function tp.wp(name)
    if S.guarded("Teleport") then return end
    local v = waypoints[name]; local a = hrpOf(lp)
    if v and a then a.CFrame = CFrame.new(v) end
end
function tp.saveWp(name)
    local a = hrpOf(lp); if not a then return end
    waypoints[name] = a.Position; saveWp()
end
function tp.delWp(name)
    waypoints[name] = nil; saveWp()
end

local savedFov
regCon(run.RenderStepped, function()
    if S.mv.camUnlock then
        savedFov = savedFov or cam.FieldOfView
        pcall(function() cam.FieldOfView = S.mv.fovVal end)
        local okZoom, zoom = pcall(function() return lp.CameraMaxZoomDistance end)
        if okZoom and zoom < 400 then
            pcall(function() lp.CameraMaxZoomDistance = 400 end)
        end
    else
        if savedFov then pcall(function() cam.FieldOfView = savedFov end); savedFov = nil end
    end
end)

pcall(function()
    regCon(lp:GetAttributeChangedSignal("MovementCorrection"), function()
        local ok, mc = pcall(function() return lp:GetAttribute("MovementCorrection") end)
        if ok and mc then
            S.mv.fly = false; S.mv.speed = false; flyKill(); speedOff()
        end
    end)
end)

regCon(lp.CharacterAdded, function(ch)
    ch:WaitForChild("HumanoidRootPart", 10)
    task.wait(0.4)
    refreshIgnore()
    if S.mv.speed then speedApply() end
    if S.mv.fly then flyApply() end
    local h = ch:FindFirstChildOfClass("Humanoid")
    if h and S.mv.jp ~= 50 then pcall(function() h.JumpPower = S.mv.jp end) end
end)

do
    S.feat.autoRespawn = true
    local running = true
    Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() running = false end }
    task.spawn(function()
        pcall(setidf, 2)
        while running do
            local act = GAME.IA and GAME.IA.Respawn
            if S.feat.autoRespawn and GAME.AC and act then
                local hp = lp:GetAttribute("Health")
                if type(hp) == "number" and hp <= 0 then
                    pcall(GAME.AC.Call, act, Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Space, UserInputType = Enum.UserInputType.Keyboard, Position = Vector3.zero })
                end
            end
            task.wait(0.4)
        end
    end)
end

do
local afkAcc, afkNext = 0, 40 + math.random() * 45
regCon(run.Heartbeat, function(dt)
    if not S.feat.antiAfk then return end
    afkAcc = afkAcc + dt
    if afkAcc < afkNext then return end
    afkAcc = 0
    afkNext = 40 + math.random() * 45
    pcall(function()
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end)
end)
end

if S.feat.antiKick then
    pcall(function()
        if hookfn then
            local orig
            orig = hookfn(lp.Kick, newcc(function(self, ...)
                if self == lp then return end
                return orig(self, ...)
            end))
            if orig then Reg.hooks[#Reg.hooks+1] = { tgt = lp.Kick, orig = orig } end
        end
    end)
end

S.rootPlace = game.GameId == 9534705677 and 122446657157717 or game.PlaceId

local function serverHop()
    local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(S.rootPlace)
    local res = reqSafe({ Url = url })
    if not res or not res.Body or res.Body == "" then return end
    local ok, data = pcall(Hs.JSONDecode, Hs, res.Body)
    if not ok then return end
    for _, srv in data.data or {} do
        if srv.id ~= game.JobId and srv.playing < srv.maxPlayers then
            pcall(function() ts:TeleportToPlaceInstance(S.rootPlace, srv.id, lp) end)
            return
        end
    end
end

local function doRejoin()
    pcall(function() ts:Teleport(S.rootPlace, lp) end)
end

local fpsOn = false
local function fpsBoost(on)
    fpsOn = on
    if not on then return end
    for _, v in ws:GetDescendants() do
        if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") or v:IsA("Smoke") or v:IsA("Fire") or v:IsA("Sparkles") then
            v.Enabled = false
        elseif v:IsA("Decal") or v:IsA("Texture") then
            v.Transparency = 1
        elseif v:IsA("MeshPart") then
            pcall(function() v.TextureID = "" end)
        end
    end
    pcall(function()
        local t = ws.Terrain
        t.WaterWaveSize = 0; t.WaterWaveSpeed = 0
        t.WaterReflectance = 0; t.WaterTransparency = 1; t.Decoration = false
    end)
    for _, e in Lighting:GetChildren() do
        if e:IsA("BlurEffect") or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("ColorCorrectionEffect") then
            e.Enabled = false
        end
    end
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
end

regCon(ws.DescendantAdded, function(v)
    if not fpsOn then return end
    task.wait()
    if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") or v:IsA("Smoke") or v:IsA("Fire") then
        pcall(function() v.Enabled = false end)
    end
end)

local specOrig
local function specStop()
    local was = S.feat.specTarget
    S.feat.specTarget = nil
    if not was then return end
    local o = specOrig
    specOrig = nil
    local lc = lp.Character
    if o and o.Parent and (not lc or o:IsDescendantOf(lc)) then
        cam.CameraSubject = o
    elseif lc then
        cam.CameraSubject = lc:FindFirstChildOfClass("Humanoid") or lc
    end
end

local function specStart(target)
    if not S.feat.specTarget then specOrig = cam.CameraSubject end
    S.feat.specTarget = target
end

regCon(run.RenderStepped, function()
    local t = S.feat.specTarget
    if not t then return end
    local m = t:IsA("Player") and t.Character or t
    if not t.Parent or (not t:IsA("Player") and not m.Parent) then specStop(); return end
    local h = m and (m:FindFirstChildOfClass("Humanoid") or entHum(m))
    if h and cam.CameraSubject ~= h then cam.CameraSubject = h end
end)

local BPUI, Win
local killed = false
local function kill()
    if killed then return end
    killed = true
    S.unloaded = true
    for _, h in Reg.hooks do pcall(function() hookfn(h.tgt, h.orig) end) end
    for _, m in Reg.mm do
        if m.raw then
            pcall(function() setro(m.mt, false); m.mt[m.mm] = m.orig; setro(m.mt, true) end)
        else
            pcall(function() hookmm(m.obj, m.mm, m.orig) end)
        end
    end
    for _, c in Reg.conns do pcall(function() if c and c.Connected then c:Disconnect() end end) end
    flyKill(); restoreHb(); specStop()
    for i in Reg.inst do pcall(function() if typeof(i) == "Instance" then i:Destroy() end end) end
    for d in Reg.draws do pcall(function() d:Remove() end) end
    local h = hum(lp); if h and wsBase then pcall(function() h.WalkSpeed = wsBase end) end
    if savedFov then pcall(function() cam.FieldOfView = savedFov end) end
    if BPUI and Win and Win.Destroy then pcall(function() Win:Destroy() end) end
    if getgenv()[mk] == kill then getgenv()[mk] = nil end
    getgenv().__wimhub_arc = nil
    table.clear(Reg.hooks); table.clear(Reg.mm); table.clear(Reg.conns); table.clear(Reg.inst); table.clear(Reg.draws)
end

getgenv()[mk] = kill
S.kill = kill


do
    local urls = {
        "https://raw.githubusercontent.com/WiMProject/sp-script/main/lib/BPUI2.lua",
        "https://raw.githubusercontent.com/bypasshubpremium/BPUINEW/main/BPUI.lua",
    }
    for _, url in ipairs(urls) do
        for i = 1, 4 do
            local ok, lib = pcall(function() return loadstring(httpGet(url))() end)
            if ok and type(lib) == "table" then BPUI = lib; break end
            local res = reqSafe({ Url = url, Method = "GET" })
            if res and res.Body and res.Body ~= "" then
                local ok2, fn = pcall(loadstring, res.Body)
                if ok2 and type(fn) == "function" then
                    local ok3, inst = pcall(fn)
                    if ok3 and type(inst) == "table" then BPUI = inst; break end
                end
            end
            task.wait(i * 2)
        end
        if BPUI then break end
    end
end

if not BPUI then
    pcall(function()
        sg:SetCore("SendNotification", { Title = "WIM Hub", Text = "Could not download the UI. Check your connection and run it again.", Duration = 8 })
    end)
    kill()
    return
end



Win = BPUI:CreateWindow({
    Title = "WIM Hub",
    Subtitle = "Arcade",
    Icon = "crosshair",
    Theme = "Nocturne",
    Accent = rgb(255, 60, 60),
    ToggleKey = Enum.KeyCode.RightShift,
    ConfigFolder = "WIMHub_Arcade",
    Watermark = true,
    ShowSettings = true,
    ConfirmClose = false,
    OnDestroy = function() if S.kill then S.kill() end end,
})

if not Win then kill(); return end

local gStart = Win:CreateGroup({ Name = "Start", Icon = "zap", Open = true })
local gCombat = Win:CreateGroup({ Name = "Combat", Icon = "sword", Open = true })
local gVisual = Win:CreateGroup({ Name = "Visuals", Icon = "eye", Open = true })
local gMove = Win:CreateGroup({ Name = "Movement", Icon = "footprints", Open = true })
local gFarm = Win:CreateGroup({ Name = "Farm", Icon = "trophy", Open = true })
local gSys = Win:CreateGroup({ Name = "System", Icon = "wrench", Open = false })

local tBest = gStart:CreateTab({ Name = "Best Settings", Icon = "zap", Subtitle = "One tap setups for PC and mobile" })
local tCombat = gCombat:CreateTab({ Name = "Aimbot", Icon = "crosshair", Subtitle = "Camera lock on the best target" })
local tAssist = gCombat:CreateTab({ Name = "Silent Aim", Icon = "target", Subtitle = "Silent aim, auto shoot and trigger" })
local tHit = gCombat:CreateTab({ Name = "Hitbox", Icon = "box", Subtitle = "Bigger hitboxes and kill aura" })
local tAA = gCombat:CreateTab({ Name = "Anti-Aim", Icon = "refresh-cw", Subtitle = "What other players see your character do" })
local tLoad = gCombat:CreateTab({ Name = "Loadout", Icon = "shield", Subtitle = "Equips your best weapons on its own" })
local tVisuals = gVisual:CreateTab({ Name = "ESP", Icon = "scan", Subtitle = "Targets, filters and boxes" })
local tLabels = gVisual:CreateTab({ Name = "Labels", Icon = "tag", Subtitle = "Names, distance, weapon, health" })
local tLines = gVisual:CreateTab({ Name = "Lines", Icon = "route", Subtitle = "Tracers, arrows, skeleton" })
local tChams = gVisual:CreateTab({ Name = "Chams", Icon = "layers", Subtitle = "Highlight overlay and colors" })
local tWorldV = gVisual:CreateTab({ Name = "World", Icon = "sun", Subtitle = "Lighting, performance, crosshair" })
local tRadar = gVisual:CreateTab({ Name = "Radar & HUD", Icon = "radar", Subtitle = "Mini map, warnings and match info" })
local tMove = gMove:CreateTab({ Name = "Fly & Speed", Icon = "wind", Subtitle = "Flying, walk speed and sprint" })
local tJumpT = gMove:CreateTab({ Name = "Jumping", Icon = "arrow-up", Subtitle = "Jumps, noclip and camera" })
local tTp = gMove:CreateTab({ Name = "Teleport", Icon = "map-pin", Subtitle = "Players and saved spots" })
local tFarm = gFarm:CreateTab({ Name = "Auto Farm", Icon = "repeat", Subtitle = "Queues, hunts and shoots on its own" })
local tMisc = gSys:CreateTab({ Name = "Misc", Icon = "sliders", Subtitle = "Protection and spectate" })
local tSrvT = gSys:CreateTab({ Name = "Server", Icon = "globe", Subtitle = "Rejoin, hop and chat commands" })
local tCfg = gSys:CreateTab({ Name = "Config", Icon = "save", Subtitle = "Save and load profiles" })
local tInfo = gSys:CreateTab({ Name = "Info", Icon = "info", Subtitle = "About WIM Hub" })

S.aim.autoShoot = false
S.aim.autoShootDelay = 0.08
S.aim.rainbow = false
S.sa.hitChance = 100
S.sa.resolver = "static"
S.esp.fovFilled = false
S.esp.outline = true
S.esp.outlineCol = rgb(0, 0, 0)
S.esp.chamsMat = "ForceField"
S.esp.chamsOutlineCol = rgb(255, 255, 255)
S.mv.bhop = false
S.mv.doubleJump = false
S.mv.noFall = false
S.mv.fullBright = false
S.mv.sprint = false
S.mv.sprintVal = 24
S.mv.sprintKey = Enum.KeyCode.LeftShift
S.feat.chat = true

do
local djCount = 0
regCon(uis.JumpRequest, function()
    if S.mv.doubleJump then
        local h = hum(lp)
        if h and (h.FloorMaterial == Enum.Material.Air or h:GetState() == Enum.HumanoidStateType.Freefall) then
            if djCount < 1 then
                djCount = djCount + 1
                h:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        else djCount = 0 end
    end
end)

regCon(run.Heartbeat, function()
    if not S.mv.bhop then return end
    local h = hum(lp)
    if h and uis:IsKeyDown(Enum.KeyCode.Space) then
        if h:GetState() == Enum.HumanoidStateType.Landed or h.FloorMaterial ~= Enum.Material.Air then
            h:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

local noFallCon
local function applyNoFall(c)
    if noFallCon then noFallCon:Disconnect(); noFallCon = nil end
    local h = c:FindFirstChildOfClass("Humanoid")
    if not h then return end
    noFallCon = h.StateChanged:Connect(function(_, new)
        if not S.mv.noFall then return end
        if new == Enum.HumanoidStateType.Freefall or new == Enum.HumanoidStateType.FallingDown then
            local hrp = c:FindFirstChild("HumanoidRootPart")
            if hrp then
                local v = hrp.AssemblyLinearVelocity
                hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, -5), v.Z)
            end
        end
    end)
    Reg.conns[#Reg.conns+1] = noFallCon
end
if lp.Character then applyNoFall(lp.Character) end
regCon(lp.CharacterAdded, function(c) task.wait(0.3); applyNoFall(c) end)
end

local fbOrig
local function applyFullBright(on)
    if on then
        fbOrig = fbOrig or {
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            Brightness = Lighting.Brightness,
            FogEnd = Lighting.FogEnd,
            ClockTime = Lighting.ClockTime,
        }
        pcall(function()
            Lighting.Ambient = rgb(255, 255, 255)
            Lighting.OutdoorAmbient = rgb(255, 255, 255)
            Lighting.Brightness = 2
            Lighting.FogEnd = 1e6
            Lighting.ClockTime = 14
        end)
    else
        if fbOrig then
            pcall(function()
                Lighting.Ambient = fbOrig.Ambient
                Lighting.OutdoorAmbient = fbOrig.OutdoorAmbient
                Lighting.Brightness = fbOrig.Brightness
                Lighting.FogEnd = fbOrig.FogEnd
                Lighting.ClockTime = fbOrig.ClockTime
            end)
            fbOrig = nil
        end
    end
end

do
local autoShootAcc = 0
regCon(run.Heartbeat, function(dt)
    if not S.aim.autoShoot then return end
    autoShootAcc = autoShootAcc + dt
    if autoShootAcc < S.aim.autoShootDelay then return end
    local p = (S.aim.on and pickTarget()) or (S.sa.on and saAim())
    if not p then return end
    autoShootAcc = 0
    fireClick()
end)

local rainbowH = 0
regCon(run.Heartbeat, function(dt)
    if not S.aim.rainbow then return end
    rainbowH = (rainbowH + dt * 0.3) % 1
    S.aim.fovCol = Color3.fromHSV(rainbowH, 1, 1)
end)

local sprintBase
regCon(uis.InputBegan, function(io, gp)
    if gp then return end
    if S.mv.sprint and io.KeyCode == S.mv.sprintKey then
        local h = hum(lp)
        if h then sprintBase = sprintBase or h.WalkSpeed; ramp(h, "WalkSpeed", S.mv.sprintVal, 0.15) end
    end
end)
regCon(uis.InputEnded, function(io)
    if S.mv.sprint and io.KeyCode == S.mv.sprintKey then
        local h = hum(lp)
        if h and sprintBase then ramp(h, "WalkSpeed", sprintBase, 0.15) end
    end
end)
end

if S.feat.chat then
    local function handle(msg)
        local m = msg:lower()
        if m:sub(1, 1) ~= "/" then return end
        local args = {}
        for w in m:gmatch("%S+") do args[#args+1] = w end
        local cmd = args[1]
        if cmd == "/tp" and args[2] then
            local p
            for _, pl in plrs:GetPlayers() do if pl.Name:lower():find(args[2]) then p = pl; break end end
            if p then tp.player(p) end
        elseif cmd == "/hop" then serverHop()
        elseif cmd == "/rejoin" then doRejoin()
        elseif cmd == "/speed" and args[2] then
            local n = tonumber(args[2])
            if n then S.mv.speedVal = n; local h = hum(lp); if h then ramp(h, "WalkSpeed", n, 0.2) end end
        elseif cmd == "/jp" and args[2] then
            local n = tonumber(args[2])
            if n then S.mv.jp = n; local h = hum(lp); if h then ramp(h, "JumpPower", n, 0.2) end end
        elseif cmd == "/fov" and args[2] then
            local n = tonumber(args[2])
            if n then S.mv.fovVal = n; S.mv.camUnlock = true end
        elseif cmd == "/wp" and args[2] then
            tp.wp(args[2])
        elseif cmd == "/sw" and args[2] then
            tp.saveWp(args[2])
        end
    end
    local tcs = svcCache.TextChatService
    if tcs and tcs.MessageReceived then
        regCon(tcs.MessageReceived, function(m) if m.TextSource and m.TextSource.UserId == lp.UserId then handle(m.Text) end end)
    end
end

local function twoCol(tab, gap)
    gap = gap or 10
    local wrap = Instance.new("Frame")
    wrap.Name = "pair_" .. newGuid(6)
    wrap.BackgroundTransparency = 1
    wrap.AutomaticSize = Enum.AutomaticSize.Y
    wrap.Size = UDim2.new(1, 0, 0, 0)
    local lay = Instance.new("UIListLayout", wrap)
    lay.FillDirection = Enum.FillDirection.Horizontal
    lay.Padding = UDim.new(0, gap)
    lay.SortOrder = Enum.SortOrder.LayoutOrder
    lay.VerticalAlignment = Enum.VerticalAlignment.Top
    local function makeCol(order)
        local col = Instance.new("Frame", wrap)
        col.BackgroundTransparency = 1
        col.AutomaticSize = Enum.AutomaticSize.Y
        col.Size = UDim2.new(0.5, -gap/2, 0, 0)
        col.LayoutOrder = order
        local cl = Instance.new("UIListLayout", col)
        cl.Padding = UDim.new(0, gap)
        cl.SortOrder = Enum.SortOrder.LayoutOrder
        return col
    end
    local L, R = makeCol(1), makeCol(2)
    wrap.Parent = tab._page
    local function placeIn(col, section)
        if not section or not section._holder then return end
        section._holder.AutomaticSize = Enum.AutomaticSize.Y
        section._holder.Size = UDim2.new(1, 0, 0, 0)
        section._holder.Parent = col
    end
    return function(leftS, rightS)
        placeIn(L, leftS)
        placeIn(R, rightS)
    end
end



local function buildUI()
local E = S.esp

local function mkSection(tab, name, open)
    return tab:CreateSection({ Name = name, Collapsible = true, Open = open ~= false })
end

do
    local OFF = {
        aim_on = false, aim_alw = false, aim_toggle = false, sa_on = false, aim_as = false, trig_on = false,
        hb_on = false, au_on = false, kn_on = false, aa_on = false, fm_on = false,
        e_on = false, e_box = false, e_nm = false, e_ds = false, e_hb = false, e_hn = false, e_tr = false,
        e_ar = false, e_sk = false, e_hd = false, e_lk = false, e_ch = false, e_thr = false, e_vc = false,
        rd_on = false, hd_warn = false, hd_info = false, x_on = false, wp_ar = false,
    }
    local SAFE = { ft_safe = true, ft_ar = true, ft_aa = true, ft_rj = true, lo_on = true, aim_tc = true, sa_tc = true }
    local P = {}
    P["Best Farm"] = {
        PC = {
            fm_on = true, fm_q = true, fm_mode = "Arcade", fm_rg = 300, fm_fi = 0.2, fm_pro = true, fm_qs = true,
            fm_st = true, fm_ml = true, fm_thr = true, fm_sw = 7, fm_jr = 40, fm_as = 0.45, fm_hr = 100, fm_fa = 3,
            fm_smin = 0, fm_skill = 0, sa_wc = true, sa_pred = true,
            e_on = true, e_box = true, e_bs = "Corner", e_nm = true, e_hb = true, e_thr = true,
            rd_on = true, rd_sz = 95, rd_rg = 200, hd_warn = true, hd_info = true,
        },
        Mobile = {
            fm_on = true, fm_q = true, fm_mode = "Arcade", fm_rg = 300, fm_fi = 0.2, fm_pro = true, fm_qs = true,
            fm_st = true, fm_ml = true, fm_thr = true, fm_sw = 7, fm_jr = 40, fm_as = 0.45, fm_hr = 100, fm_fa = 3,
            fm_smin = 0, fm_skill = 0, sa_wc = true, sa_pred = true,
            rd_on = true, rd_sz = 70, rd_rg = 200, rd_cn = "Top Right", hd_info = true,
        },
    }
    P["Rage"] = {
        PC = {
            sa_on = true, sa_part = "Head", sa_hc = 100, sa_wc = true, sa_pred = true,
            aim_fov = 400, aim_wc = true, aim_dfov = true, aim_as = true, aim_asd = 0.05,
            trig_on = true, trig_d = 0, trig_j = 0.02,
            hb_on = true, hb_sz = 6, hb_pt = "Head", hb_tr = 0.7,
            kn_on = true, kn_r = 8, au_on = true, au_r = 150, au_t = 0.1,
            aa_on = true, aa_yaw = "Spin", aa_pitch = "Down", aa_spd = 900, aa_face = true,
            e_on = true, e_box = true, e_bs = "Corner", e_nm = true, e_ds = true, e_hb = true, e_ch = true, e_thr = true, e_ar = true,
            rd_on = true, rd_sz = 95, rd_rg = 250, hd_warn = true, hd_info = true,
        },
        Mobile = {
            sa_on = true, sa_part = "Head", sa_hc = 100, sa_wc = true, sa_pred = true,
            aim_fov = 300, aim_wc = true, aim_dfov = true, aim_as = true, aim_asd = 0.05,
            trig_on = true, trig_d = 0, trig_j = 0.02,
            hb_on = true, hb_sz = 6, hb_pt = "Head", hb_tr = 0.7,
            kn_on = true, kn_r = 8, au_on = true, au_r = 150, au_t = 0.1,
            aa_on = true, aa_yaw = "Spin", aa_pitch = "Down", aa_spd = 900, aa_face = true,
            e_on = true, e_nm = true, e_hb = true, e_ch = true, e_thr = true,
            rd_on = true, rd_sz = 70, rd_rg = 250, hd_warn = true,
        },
    }
    P["Legit"] = {
        PC = {
            aim_on = true, aim_fov = 90, aim_smooth = 0.12, aim_part = "Head", aim_wc = true, aim_pred = true, aim_dfov = false,
            sa_on = true, sa_part = "Head", sa_hc = 60, sa_wc = true, sa_pred = true,
            kn_on = true, kn_r = 6,
            e_on = true, e_box = true, e_bs = "Corner", e_nm = true, e_hb = true, e_thr = true, e_fade = true,
            hd_warn = true,
        },
        Mobile = {
            aim_on = true, aim_fov = 130, aim_smooth = 0.15, aim_part = "Head", aim_wc = true, aim_pred = true, aim_dfov = false,
            sa_on = true, sa_part = "Head", sa_hc = 60, sa_wc = true, sa_pred = true,
            kn_on = true, kn_r = 6,
            e_on = true, e_nm = true, e_hb = true, e_thr = true, e_fade = true,
            hd_warn = true,
        },
    }
    P["Clear All"] = { PC = {}, Mobile = {} }
    local device = "Auto"
    local function devName()
        if device ~= "Auto" then return device end
        return mobile and "Mobile" or "PC"
    end
    S.applyPreset = function(name)
        local set = P[name]
        if not set then return false end
        local cfg = set[devName()] or set.PC
        for k, v in OFF do pcall(BPUI.SetFlag, BPUI, k, v) end
        for k, v in SAFE do pcall(BPUI.SetFlag, BPUI, k, v) end
        for k, v in cfg do pcall(BPUI.SetFlag, BPUI, k, v) end
        return true
    end
    local sBest = mkSection(tBest, "One Tap Setups")
    local devPara = sBest:AddParagraph({ Title = "Device", Content = "Detected " .. (mobile and "Mobile" or "PC") .. ". Each setup has its own PC and mobile version." })
    sBest:AddDropdown({ Name = "Use Settings For", Flag = "ps_dev", Options = { "Auto", "PC", "Mobile" }, Default = "Auto", Callback = function(v)
        device = v
        pcall(function() devPara:SetContent("Detected " .. (mobile and "Mobile" or "PC") .. ". Using the " .. devName() .. " version.") end)
    end })
    for _, name in { "Best Farm", "Rage", "Legit", "Clear All" } do
        sBest:AddButton({ Name = name, Style = name == "Clear All" and "Danger" or "Accent", Callback = function()
            S.applyPreset(name)
            BPUI:Notify({ Title = "WIM Hub", Content = name == "Clear All" and "Everything turned off" or (name .. " applied for " .. devName()), Type = "Success", Duration = 4 })
        end })
    end
    local sBestI = mkSection(tBest, "What You Get")
    sBestI:AddParagraph({ Title = "Best Farm", Content = "AFK kills. Auto farm with clear-shot headshots, threat priority, knife on close enemies, quick scope and strafing, rarest skins, auto respawn and auto rejoin. PC adds ESP, radar and warnings; mobile keeps only the radar and match info to save frames." })
    sBestI:AddParagraph({ Title = "Rage", Content = "You play, the script wins fights. Kill aura shoots any enemy in sight within 150 studs in every direction, plus silent aim on heads, auto shoot, instant trigger, big head hitboxes, knife defense, spin anti-aim and full ESP. Easy to spot for anyone watching." })
    sBestI:AddParagraph({ Title = "Legit", Content = "Looks like a good player. Soft aimbot while you aim, silent aim on 60 percent of shots, knife defense, light ESP and the aim warning. No anti-aim, no hitbox." })
    sBestI:AddParagraph({ Title = "Clear All", Content = "Turns every combat, visual and farm option off. Safe Mode, auto respawn, anti AFK and auto rejoin stay on." })
    twoCol(tBest)(sBest, sBestI)
end

local sTarget = mkSection(tCombat, "Target Lock")
sTarget:AddToggle({ Name = "Enabled", Flag = "aim_on", Default = false, Callback = function(v) S.aim.on = v end })
sTarget:AddToggle({ Name = "Toggle Mode", Flag = "aim_toggle", Default = false, Callback = function(v) S.aim.toggle = v end })
sTarget:AddToggle({ Name = "Always Active", Flag = "aim_alw", Default = false, Callback = function(v) S.aim.always = v end })
sTarget:AddDropdown({ Name = "Aim Method", Flag = "aim_mth", Options = { "Camera", "Mouse" }, Default = "Camera", Callback = function(v) S.aim.mode = v end })
sTarget:AddSlider({ Name = "FOV", Flag = "aim_fov", Min = 20, Max = 500, Default = S.aim.fov, Increment = 5, Suffix = " px", Callback = function(v) S.aim.fov = v end })
sTarget:AddSlider({ Name = "Smoothness", Flag = "aim_smooth", Min = 0.02, Max = 1, Default = S.aim.smooth, Increment = 0.01, Callback = function(v) S.aim.smooth = v end })
sTarget:AddDropdown({ Name = "Target Part", Flag = "aim_part", Options = { "Head", "HumanoidRootPart", "UpperTorso", "LowerTorso" }, Default = S.aim.part, Callback = function(v) S.aim.part = v end })
sTarget:AddDropdown({ Name = "Priority", Flag = "aim_pri", Options = { "FOV", "Dist", "LowHP" }, Default = "FOV", Callback = function(v) S.aim.priority = v end })
sTarget:AddSlider({ Name = "Max Distance", Flag = "aim_md", Min = 100, Max = 10000, Default = S.aim.maxDist, Increment = 50, Suffix = " s", Callback = function(v) S.aim.maxDist = v end })

local sChecks = mkSection(tCombat, "Filters")
sChecks:AddToggle({ Name = "Team Check", Flag = "aim_tc", Default = true, FireOnCreate = false, Callback = function(v) S.aim.teamCk = v end })
sChecks:AddToggle({ Name = "Friend Check", Flag = "aim_fc", Default = false, Callback = function(v) S.aim.friendCk = v end })
sChecks:AddToggle({ Name = "Wall Check", Flag = "aim_wc", Default = false, Callback = function(v) S.aim.wallCk = v end })
sChecks:AddToggle({ Name = "Visibility", Flag = "aim_vc", Default = true, FireOnCreate = false, Callback = function(v) S.aim.invisCk = v end })
sChecks:AddToggle({ Name = "Prediction", Flag = "aim_pred", Default = true, FireOnCreate = false, Callback = function(v) S.aim.pred = v end })
sChecks:AddSlider({ Name = "Pred Mult", Flag = "aim_pm", Min = 0, Max = 3, Default = 1, Increment = 0.05, Suffix = "x", Callback = function(v) S.aim.predMult = v end })
sChecks:AddToggle({ Name = "FOV Circle", Flag = "aim_dfov", Default = true, FireOnCreate = false, Callback = function(v) S.aim.drawFov = v end })
sChecks:AddColorPicker({ Name = "FOV Color", Flag = "aim_fcol", Default = S.aim.fovCol, Callback = function(c) S.aim.fovCol = c end })
sChecks:AddToggle({ Name = "Rainbow FOV", Flag = "aim_rb", Default = false, Callback = function(v) S.aim.rainbow = v end })

twoCol(tCombat)(sTarget, sChecks)

local sAssist = mkSection(tAssist, "Silent Aim")
sAssist:AddToggle({ Name = "Silent Aim", Flag = "sa_on", Default = false, Callback = function(v) S.sa.on = v end })
sAssist:AddDropdown({ Name = "Part", Flag = "sa_part", Options = { "Head", "HumanoidRootPart", "UpperTorso" }, Default = "Head", Callback = function(v) S.sa.part = v end })
sAssist:AddSlider({ Name = "Hit Chance", Flag = "sa_hc", Min = 1, Max = 100, Default = 100, Increment = 1, Suffix = "%", Callback = function(v) S.sa.hitChance = v end })
sAssist:AddToggle({ Name = "Wall Check", Flag = "sa_wc", Default = true, FireOnCreate = false, Callback = function(v) S.sa.wallCk = v end })
sAssist:AddToggle({ Name = "Prediction", Flag = "sa_pred", Default = true, FireOnCreate = false, Callback = function(v) S.sa.pred = v end })
sAssist:AddToggle({ Name = "Team Check", Flag = "sa_tc", Default = true, FireOnCreate = false, Callback = function(v) S.sa.teamCk = v end })
sAssist:AddToggle({ Name = "Auto Shoot", Flag = "aim_as", Default = false, Callback = function(v) S.aim.autoShoot = v end })
sAssist:AddSlider({ Name = "Shoot Delay", Flag = "aim_asd", Min = 0.02, Max = 1, Default = 0.08, Increment = 0.01, Suffix = " s", Callback = function(v) S.aim.autoShootDelay = v end })

local sTrig = mkSection(tAssist, "Trigger")
sTrig:AddToggle({ Name = "Enabled", Flag = "trig_on", Default = false, Callback = function(v) S.trig.on = v end })
sTrig:AddSlider({ Name = "Delay", Flag = "trig_d", Min = 0, Max = 0.5, Default = 0.05, Increment = 0.01, Suffix = " s", Callback = function(v) S.trig.delay = v end })
sTrig:AddSlider({ Name = "Jitter", Flag = "trig_j", Min = 0, Max = 0.3, Default = 0.04, Increment = 0.01, Suffix = " s", Callback = function(v) S.trig.jitter = v end })

local sWeap = mkSection(tAssist, "Weapon")
sWeap:AddToggle({ Name = "Auto Reload", Flag = "wp_ar", Default = false, Callback = function(v) S.hud.autoReload = v end })
sWeap:AddParagraph({ Title = "", Content = "Tops up the clip when no enemy is in sight, so you never peek with one bullet left. Modes with unlimited ammo skip it." })

local pairAssist = twoCol(tAssist)
pairAssist(sAssist, sTrig)
pairAssist(nil, sWeap)

local sHb = mkSection(tHit, "Hitbox")
sHb:AddToggle({ Name = "Enabled", Flag = "hb_on", Default = false, Callback = function(v) S.hb.on = v end })
sHb:AddSlider({ Name = "Size", Flag = "hb_sz", Min = 1, Max = 25, Default = 5, Increment = 0.5, Suffix = " s", Callback = function(v) S.hb.size = v end })
sHb:AddSlider({ Name = "Transparency", Flag = "hb_tr", Min = 0, Max = 1, Default = 0.6, Increment = 0.05, Callback = function(v) S.hb.trans = v end })
sHb:AddDropdown({ Name = "Part", Flag = "hb_pt", Options = { "Head", "HumanoidRootPart", "UpperTorso" }, Default = "Head", Callback = function(v) S.hb.part = v end })

local sAura = mkSection(tHit, "Kill Aura")
sAura:AddToggle({ Name = "Enabled", Flag = "au_on", Default = false, Callback = function(v) S.aura.on = v end })
sAura:AddSlider({ Name = "Range", Flag = "au_r", Min = 5, Max = 150, Default = 20, Increment = 1, Suffix = " s", Callback = function(v) S.aura.range = v end })
sAura:AddToggle({ Name = "Knife Defense", Flag = "kn_on", Default = false, Callback = function(v) S.knife.on = v end })
sAura:AddSlider({ Name = "Knife Range", Flag = "kn_r", Min = 4, Max = 10, Default = 7, Increment = 0.5, Suffix = " s", Callback = function(v) S.knife.range = v end })
sAura:AddSlider({ Name = "Tick", Flag = "au_t", Min = 0.05, Max = 1, Default = 0.1, Increment = 0.05, Suffix = " s", Callback = function(v) S.aura.tick = v end })

twoCol(tHit)(sHb, sAura)

local sEspG = mkSection(tVisuals, "General")
sEspG:AddToggle({ Name = "Enabled", Flag = "e_on", Default = false, Callback = function(v) E.on = v end })
sEspG:AddToggle({ Name = "Players", Flag = "e_pl", Default = true, FireOnCreate = false, Callback = function(v) E.players = v end })
sEspG:AddToggle({ Name = "NPCs", Flag = "e_npc", Default = false, Callback = function(v) E.npcs = v end })
sEspG:AddToggle({ Name = "Show Team", Flag = "e_team", Default = false, Callback = function(v) E.showTeam = v end })
sEspG:AddToggle({ Name = "Show Friends", Flag = "e_fr", Default = true, FireOnCreate = false, Callback = function(v) E.showFriends = v end })
sEspG:AddToggle({ Name = "Distance Fade", Flag = "e_fade", Default = true, FireOnCreate = false, Callback = function(v) E.fade = v end })
sEspG:AddToggle({ Name = "Mark Who Aims At You", Flag = "e_thr", Default = false, Callback = function(v) E.threat = v end })
sEspG:AddSlider({ Name = "Max Distance", Flag = "e_md", Min = 100, Max = 10000, Default = 2500, Increment = 50, Suffix = " s", Callback = function(v) E.maxDist = v end })

local sEspB = mkSection(tVisuals, "Box")
sEspB:AddToggle({ Name = "Box", Flag = "e_box", Default = false, Callback = function(v) E.box = v end })
sEspB:AddDropdown({ Name = "Style", Flag = "e_bs", Options = { "Full", "Corner", "3D" }, Default = "Full", Callback = function(v) E.boxStyle = v end })
sEspB:AddToggle({ Name = "Outline", Flag = "e_bo", Default = true, FireOnCreate = false, Callback = function(v) E.outline = v end })
sEspB:AddToggle({ Name = "Fill", Flag = "e_bf", Default = false, Callback = function(v) E.boxFill = v end })
sEspB:AddSlider({ Name = "Fill Opacity", Flag = "e_bfa", Min = 0.05, Max = 0.8, Default = 0.15, Increment = 0.05, Callback = function(v) E.fillAlpha = v end })
sEspB:AddSlider({ Name = "Line Thickness", Flag = "e_th", Min = 1, Max = 4, Default = 1, Increment = 1, Suffix = " px", Callback = function(v) E.thick = v end })

twoCol(tVisuals)(sEspG, sEspB)

local sEspT = mkSection(tLabels, "Text")
sEspT:AddToggle({ Name = "Name", Flag = "e_nm", Default = false, Callback = function(v) E.name = v end })
sEspT:AddDropdown({ Name = "Name Type", Flag = "e_nmt", Options = { "Display", "Username" }, Default = "Display", Callback = function(v) E.nameMode = v end })
sEspT:AddToggle({ Name = "Distance", Flag = "e_ds", Default = false, Callback = function(v) E.dist = v end })
sEspT:AddSlider({ Name = "Text Size", Flag = "e_ts", Min = 9, Max = 20, Default = 13, Increment = 1, Suffix = " px", Callback = function(v) E.textSize = v end })

local sEspH = mkSection(tLabels, "Health")
sEspH:AddToggle({ Name = "Health Bar", Flag = "e_hb", Default = false, Callback = function(v) E.health = v end })
sEspH:AddToggle({ Name = "Health Number", Flag = "e_hn", Default = false, Callback = function(v) E.healthText = v end })
sEspH:AddToggle({ Name = "Smooth Bar", Flag = "e_hs", Default = true, FireOnCreate = false, Callback = function(v) E.hpSmooth = v end })

twoCol(tLabels)(sEspT, sEspH)

local sEspL = mkSection(tLines, "Tracers")
sEspL:AddToggle({ Name = "Tracer", Flag = "e_tr", Default = false, Callback = function(v) E.tracer = v end })
sEspL:AddDropdown({ Name = "From", Flag = "e_tro", Options = { "Bottom", "Top", "Center", "Mouse" }, Default = "Bottom", Callback = function(v) E.tracerOrigin = v end })
sEspL:AddDropdown({ Name = "To", Flag = "e_trt", Options = { "Feet", "Head" }, Default = "Feet", Callback = function(v) E.tracerTo = v end })
sEspL:AddToggle({ Name = "Off-Screen Arrows", Flag = "e_ar", Default = false, Callback = function(v) E.arrows = v end })
sEspL:AddSlider({ Name = "Arrow Radius", Flag = "e_arr", Min = 60, Max = 400, Default = 140, Increment = 10, Suffix = " px", Callback = function(v) E.arrowRadius = v end })
sEspL:AddSlider({ Name = "Arrow Size", Flag = "e_ars", Min = 8, Max = 30, Default = 14, Increment = 1, Suffix = " px", Callback = function(v) E.arrowSize = v end })

local sEspK = mkSection(tLines, "Body")
sEspK:AddToggle({ Name = "Skeleton", Flag = "e_sk", Default = false, Callback = function(v) E.skel = v end })
sEspK:AddToggle({ Name = "Head Dot", Flag = "e_hd", Default = false, Callback = function(v) E.headDot = v end })
sEspK:AddToggle({ Name = "Look Direction", Flag = "e_lk", Default = false, Callback = function(v) E.look = v end })

twoCol(tLines)(sEspL, sEspK)

local sEspC = mkSection(tChams, "Chams")
sEspC:AddToggle({ Name = "Enabled", Flag = "e_ch", Default = false, Callback = function(v) E.chams = v end })
sEspC:AddToggle({ Name = "Through Walls", Flag = "e_cht", Default = true, FireOnCreate = false, Callback = function(v) E.chamsThrough = v end })
sEspC:AddSlider({ Name = "Fill Transparency", Flag = "e_chf", Min = 0, Max = 1, Default = 0.55, Increment = 0.05, Callback = function(v) E.chamsFill = v end })
sEspC:AddSlider({ Name = "Outline Transparency", Flag = "e_cho", Min = 0, Max = 1, Default = 0, Increment = 0.05, Callback = function(v) E.chamsOutline = v end })

local sEspCol = mkSection(tChams, "Colors")
sEspCol:AddToggle({ Name = "Visible Color", Flag = "e_vc", Default = false, Callback = function(v) E.visCheck = v end })
sEspCol:AddToggle({ Name = "Highlight Aim Target", Flag = "e_tg", Default = true, FireOnCreate = false, Callback = function(v) E.targetHL = v end })
sEspCol:AddToggle({ Name = "Rainbow", Flag = "e_rb", Default = false, Callback = function(v) E.rainbow = v end })
sEspCol:AddColorPicker({ Name = "Enemy", Flag = "e_c_en", Default = E.enemyCol, Callback = function(c) E.enemyCol = c end })
sEspCol:AddColorPicker({ Name = "Team", Flag = "e_c_tm", Default = E.teamCol, Callback = function(c) E.teamCol = c end })
sEspCol:AddColorPicker({ Name = "Friend", Flag = "e_c_fr", Default = E.friendCol, Callback = function(c) E.friendCol = c end })
sEspCol:AddColorPicker({ Name = "NPC", Flag = "e_c_npc", Default = E.npcCol, Callback = function(c) E.npcCol = c end })
sEspCol:AddColorPicker({ Name = "Visible", Flag = "e_c_vis", Default = E.visCol, Callback = function(c) E.visCol = c end })
sEspCol:AddColorPicker({ Name = "Aim Target", Flag = "e_c_tg", Default = E.targetCol, Callback = function(c) E.targetCol = c end })
sEspCol:AddColorPicker({ Name = "Aiming At You", Flag = "e_c_thr", Default = E.threatCol, Callback = function(c) E.threatCol = c end })

twoCol(tChams)(sEspC, sEspCol)

local sWorld = mkSection(tWorldV, "Lighting")
sWorld:AddToggle({ Name = "Full Bright", Flag = "mv_fb", Default = false, Callback = function(v) S.mv.fullBright = v; applyFullBright(v) end })
sWorld:AddToggle({ Name = "FPS Boost", Flag = "ft_fps", Default = false, Callback = function(v) S.feat.fpsBoost = v; fpsBoost(v) end })

local sXh = mkSection(tWorldV, "Crosshair")
sXh:AddToggle({ Name = "Enabled", Flag = "x_on", Default = false, Callback = function(v) E.xhair = v end })
sXh:AddSlider({ Name = "Size", Flag = "x_sz", Min = 2, Max = 30, Default = 8, Increment = 1, Suffix = " px", Callback = function(v) E.xSize = v end })
sXh:AddSlider({ Name = "Gap", Flag = "x_gp", Min = 0, Max = 20, Default = 4, Increment = 1, Suffix = " px", Callback = function(v) E.xGap = v end })
sXh:AddSlider({ Name = "Thickness", Flag = "x_th", Min = 1, Max = 6, Default = 2, Increment = 1, Suffix = " px", Callback = function(v) E.xThick = v end })
sXh:AddToggle({ Name = "Center Dot", Flag = "x_dot", Default = false, Callback = function(v) E.xDot = v end })
sXh:AddColorPicker({ Name = "Color", Flag = "x_col", Default = E.xCol, Callback = function(c) E.xCol = c end })

twoCol(tWorldV)(sWorld, sXh)

local sRadar = mkSection(tRadar, "Radar")
sRadar:AddToggle({ Name = "Enabled", Flag = "rd_on", Default = false, Callback = function(v) S.hud.radar = v end })
sRadar:AddSlider({ Name = "Range", Flag = "rd_rg", Min = 50, Max = 600, Default = 150, Increment = 10, Suffix = " s", Callback = function(v) S.hud.rRange = v end })
sRadar:AddSlider({ Name = "Size", Flag = "rd_sz", Min = 60, Max = 200, Default = 105, Increment = 5, Suffix = " px", Callback = function(v) S.hud.rSize = v end })
sRadar:AddDropdown({ Name = "Corner", Flag = "rd_cn", Options = { "Top Right", "Top Left", "Bottom Right", "Bottom Left" }, Default = "Top Right", Callback = function(v) S.hud.rCorner = v end })

local sHud = mkSection(tRadar, "HUD")
sHud:AddToggle({ Name = "Aim Warning", Flag = "hd_warn", Default = false, Callback = function(v) S.hud.warn = v end })
sHud:AddSlider({ Name = "Warning Angle", Flag = "hd_ang", Min = 2, Max = 15, Default = 6, Increment = 1, Suffix = " deg", Callback = function(v) S.threatAngle = v end })
sHud:AddToggle({ Name = "Match Info", Flag = "hd_info", Default = false, Callback = function(v) S.hud.info = v end })
sHud:AddParagraph({ Title = "Aim Warning", Content = "Reads where every enemy is facing and warns you when one is lined up on you with a clear view. Orange dots on the radar are the same enemies." })

twoCol(tRadar)(sRadar, sHud)

local sFly = mkSection(tMove, "Fly")
sFly:AddToggle({ Name = "Enabled", Flag = "mv_fly", Default = false, Callback = function(v) S.mv.fly = v; if not v then flyKill() end end })
sFly:AddSlider({ Name = "Speed", Flag = "mv_fs", Min = 10, Max = 500, Default = 90, Increment = 5, Suffix = " s/s", Callback = function(v) S.mv.flySpeed = v end })
sFly:AddKeybind({ Name = "Toggle Key", Flag = "mv_fk", Default = S.mv.flyKey, Mode = "Toggle", Callback = function(state) S.mv.fly = state; if not state then flyKill() end end })

local sSp = mkSection(tMove, "Speed")
sSp:AddToggle({ Name = "Enabled", Flag = "mv_sp", Default = false, Callback = function(v) S.mv.speed = v; if v then speedApply() else speedOff() end end })
sSp:AddSlider({ Name = "Value", Flag = "mv_sv", Min = 16, Max = 500, Default = 32, Increment = 2, Suffix = " s/s", Callback = function(v) S.mv.speedVal = v; if S.mv.speed and S.mv.speedMode == "walkspeed" then local h = hum(lp); if h then ramp(h, "WalkSpeed", v, 0.2) end end end })

twoCol(tMove)(sFly, sSp)

local sJump = mkSection(tJumpT, "Jumping")
sJump:AddToggle({ Name = "Noclip", Flag = "mv_nc", Default = false, Callback = function(v) S.mv.noclip = v end })
sJump:AddToggle({ Name = "Infinite Jump", Flag = "mv_ij", Default = false, Callback = function(v) S.mv.ij = v end })
sJump:AddToggle({ Name = "Double Jump", Flag = "mv_dj", Default = false, Callback = function(v) S.mv.doubleJump = v end })
sJump:AddToggle({ Name = "Bhop", Flag = "mv_bh", Default = false, Callback = function(v) S.mv.bhop = v end })
sJump:AddToggle({ Name = "No Fall Damage", Flag = "mv_nf", Default = false, Callback = function(v) S.mv.noFall = v end })
sJump:AddToggle({ Name = "Spider Climb", Flag = "mv_spd", Default = false, Callback = function(v) S.mv.spider = v end })
sJump:AddSlider({ Name = "Jump Power", Flag = "mv_jp", Min = 50, Max = 500, Default = 50, Increment = 5, Callback = function(v) S.mv.jp = v; local h = hum(lp); if h then ramp(h, "JumpPower", v, 0.2) end end })

local sCam = mkSection(tJumpT, "Camera")
sCam:AddToggle({ Name = "Unlock Zoom", Flag = "cm_u", Default = false, Callback = function(v) S.mv.camUnlock = v end })
sCam:AddSlider({ Name = "FOV", Flag = "cm_fov", Min = 40, Max = 120, Default = 70, Increment = 1, Suffix = " deg", Callback = function(v) S.mv.fovVal = v end })

twoCol(tJumpT)(sJump, sCam)

local sAA = mkSection(tAA, "Anti-Aim")
sAA:AddToggle({ Name = "Enabled", Flag = "aa_on", Default = false, Callback = function(v) S.aa.on = v end })
sAA:AddDropdown({ Name = "Yaw", Flag = "aa_yaw", Options = { "Spin", "Backwards", "Sideways", "Jitter", "Normal" }, Default = "Spin", Callback = function(v) S.aa.yawMode = v end })
sAA:AddDropdown({ Name = "Pitch", Flag = "aa_pitch", Options = { "Down", "Up", "Jitter", "Normal" }, Default = "Down", Callback = function(v) S.aa.pitchMode = v end })
sAA:AddSlider({ Name = "Spin Speed", Flag = "aa_spd", Min = 90, Max = 2160, Default = 720, Increment = 30, Suffix = " deg/s", Callback = function(v) S.aa.speed = v end })
sAA:AddToggle({ Name = "Face Target On Shot", Flag = "aa_face", Default = true, FireOnCreate = false, Callback = function(v) S.aa.faceShot = v end })

local sAAi = mkSection(tAA, "How it looks")
sAAi:AddParagraph({ Title = "Your screen does not move", Content = "Only the look direction sent to the server changes, so other players see you spinning or staring at the floor while your own camera and aim stay normal. With Face Target On Shot your character turns to the target for a split second each time you fire, so kills still line up for anyone watching." })

twoCol(tAA)(sAA, sAAi)

local sLo = mkSection(tLoad, "Auto Loadout")
sLo:AddToggle({ Name = "Enabled", Flag = "lo_on", Default = false, Callback = function(v) S.lo.on = v end })
local loDrops = {}
for _, slot in { "Primary", "Secondary", "Glove" } do
    loDrops[slot] = sLo:AddDropdown({ Name = slot == "Secondary" and "Knife" or slot, Flag = "lo_" .. slot:lower(), Options = S.lo.options(slot), Default = "Rarest", Callback = function(v) S.lo.pick[slot] = v end })
end
sLo:AddButton({ Name = "Apply Now", Style = "Accent", Callback = function()
    task.spawn(function()
        pcall(setidf, 2)
        local ok = pcall(S.lo.step, true)
        pcall(setidf, 8)
        BPUI:Notify({ Title = "WIM Hub", Content = ok and S.lo.status or "Inventory not ready yet", Type = ok and "Success" or "Warning", Duration = 4 })
    end)
end })

local sLoS = mkSection(tLoad, "Equipped")
local loPara = sLoS:AddParagraph({ Title = "Off", Content = "Turn on Auto Loadout or press Apply Now." })
sLoS:AddParagraph({ Title = "How it picks", Content = "Every sniper in this game has the same damage, fire rate and reload, so Rarest simply wears your rarest skin. Pick a weapon by name to lock it in. Items the game refuses are skipped for a minute and the next best one is used. The new weapon shows up in your hands after your next respawn." })

twoCol(tLoad)(sLo, sLoS)

do
    local loRun = true
    local lastOpts = {}
    Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() loRun = false end }
    task.spawn(function()
        while loRun do
            task.wait(2)
            pcall(setidf, 2)
            local okS, sum = pcall(S.lo.summary)
            local opts = {}
            for _, slot in { "Primary", "Secondary", "Glove" } do
                local okO, o = pcall(S.lo.options, slot)
                opts[slot] = okO and o or nil
            end
            pcall(setidf, 8)
            pcall(function()
                loPara:SetTitle(S.lo.on and S.lo.status or "Off")
                loPara:SetContent(okS and sum or "Waiting for the game to load your inventory.")
            end)
            for slot, o in opts do
                local sig = table.concat(o, "\0")
                if sig ~= lastOpts[slot] then
                    lastOpts[slot] = sig
                    pcall(function() loDrops[slot]:Refresh(o, true) end)
                end
            end
        end
    end)
end

local sFarm = mkSection(tFarm, "Auto Farm")
local farmFile = "bphub_arcade_farm.txt"
local farmToggle = sFarm:AddToggle({ Name = "Enabled", Flag = "fm_on", Default = false, Callback = function(v)
    S.farm.on = v
    writeS(farmFile, v and "1" or "0")
end })
sFarm:AddToggle({ Name = "Auto Queue", Flag = "fm_q", Default = true, FireOnCreate = false, Callback = function(v) S.farm.queue = v end })
sFarm:AddDropdown({ Name = "Mode", Flag = "fm_mode", Options = { "Arcade", "FFA_Skill", "FFA_GunGame", "Stay Here" }, Default = "Arcade", Callback = function(v) S.farm.mode = v end })
sFarm:AddSlider({ Name = "Engage Range", Flag = "fm_rg", Min = 50, Max = 600, Default = 250, Increment = 10, Suffix = " s", Callback = function(v) S.farm.range = v end })
sFarm:AddSlider({ Name = "Fire Interval", Flag = "fm_fi", Min = 0.1, Max = 1.5, Default = 0.25, Increment = 0.05, Suffix = " s", Callback = function(v) S.farm.fireInt = v end })
sFarm:AddDivider()
sFarm:AddToggle({ Name = "Pro Mode", Flag = "fm_pro", Default = true, FireOnCreate = false, Callback = function(v) S.farm.legit = v end })
sFarm:AddToggle({ Name = "Quick Scope", Flag = "fm_qs", Default = true, FireOnCreate = false, Callback = function(v) S.farm.quickscope = v end })
sFarm:AddToggle({ Name = "Peek Strafe", Flag = "fm_st", Default = true, FireOnCreate = false, Callback = function(v) S.farm.strafe = v end })
sFarm:AddToggle({ Name = "Knife Close Enemies", Flag = "fm_ml", Default = true, FireOnCreate = false, Callback = function(v) S.farm.melee = v end })
sFarm:AddSlider({ Name = "Strafe Width", Flag = "fm_sw", Min = 2, Max = 12, Default = 7, Increment = 0.5, Suffix = " s", Callback = function(v) S.farm.strafeWidth = v end })
sFarm:AddSlider({ Name = "Jump Strafe", Flag = "fm_jr", Min = 0, Max = 100, Default = 40, Increment = 5, Suffix = "%", Callback = function(v) S.farm.jumpRate = v end })
sFarm:AddSlider({ Name = "Aim Speed", Flag = "fm_as", Min = 0.05, Max = 0.8, Default = 0.32, Increment = 0.01, Callback = function(v) S.farm.aimSpeed = v end })
sFarm:AddSlider({ Name = "Headshot Rate", Flag = "fm_hr", Min = 0, Max = 100, Default = 75, Increment = 5, Suffix = "%", Callback = function(v) S.farm.headRate = v end })
sFarm:AddToggle({ Name = "Shoot Threats First", Flag = "fm_thr", Default = true, FireOnCreate = false, Callback = function(v) S.farm.threatFirst = v end })
sFarm:AddSlider({ Name = "Stop After", Flag = "fm_smin", Min = 0, Max = 240, Default = 0, Increment = 5, Suffix = " min", Callback = function(v) S.farm.stopMin = v end })
sFarm:AddSlider({ Name = "Stop After Kills", Flag = "fm_skill", Min = 0, Max = 1000, Default = 0, Increment = 10, Callback = function(v) S.farm.stopKills = v end })
sFarm:AddSlider({ Name = "Fire Angle", Flag = "fm_fa", Min = 0.5, Max = 5, Default = 2.2, Increment = 0.1, Suffix = " deg", Callback = function(v) S.farm.fireAngle = v end })
sFarm:AddButton({ Name = "Reset Stats", Callback = function()
    S.farm.stats.kills, S.farm.stats.deaths, S.farm.stats.rounds = 0, 0, 0
    S.farm.stats.start = S.farm.on and os.clock() or 0
end })

local sFarmS = mkSection(tFarm, "Status")
local farmPara = sFarmS:AddParagraph({ Title = "Off", Content = "Turn on Auto Farm to start." })
sFarmS:AddParagraph({ Title = "How it works", Content = "Walks to the queue pad, then hunts the nearest enemy. Pro Mode turns the camera like a player would, waits a human reaction time, quick scopes and only fires once the crosshair is on the target. It peeks left and right between shots, looks where it walks and slides on long runs. Movement is plain walking, so Safe Mode stays on." })

twoCol(tFarm)(sFarm, sFarmS)
S.farmStop = function()
    pcall(function() farmToggle:Set(false) end)
    S.farm.on = false
    S.farm.stopBase = S.farm.stats.kills
    S.farm.stats.start = 0
    writeS(farmFile, "0")
    pcall(function() BPUI:Notify({ Title = "WIM Hub", Content = "Auto Farm stopped by your limit", Type = "Info", Duration = 5 }) end)
end
if readS(farmFile) == "1" then pcall(function() farmToggle:Set(true) end) end

do
    local farmRun = true
    Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() farmRun = false end }
    task.spawn(function()
        while farmRun do
            task.wait(1)
            local st = S.farm.stats
            local mins = st.start > 0 and (os.clock() - st.start) / 60 or 0
            local kpm = mins > 0.05 and st.kills / mins or 0
            pcall(function()
                farmPara:SetTitle(S.farm.state)
                farmPara:SetContent(("Kills %d   Deaths %d   Rounds %d\nRuntime %d min   %.1f kills per min"):format(st.kills, st.deaths, st.rounds, math.floor(mins), kpm))
            end)
        end
    end)
end

local tpNames = {}
local function listNames()
    local out, seenN = {}, {}
    for _, m in entList() do
        if not seenN[m.Name] then seenN[m.Name] = true; out[#out + 1] = m.Name end
    end
    table.sort(out)
    return out
end
local function findEnt(name)
    if not name or name == "" then return nil end
    for _, m in entList() do
        if m.Name == name then return m end
    end
    return nil
end
tpNames = listNames()

local selectedPlr
local sTpP = mkSection(tTp, "Players")
local plrDrop = sTpP:AddDropdown({ Name = "Player", Flag = "tp_pl", Options = tpNames, Default = tpNames[1] or "", Callback = function(v) selectedPlr = v end })
sTpP:AddButton({ Name = "Teleport To", Style = "Accent", Callback = function()
    if S.guarded("Teleport") then return end
    local m = findEnt(selectedPlr)
    local a, b = hrpOf(lp), m and entRoot(m)
    if a and b then a.CFrame = b.CFrame + Vector3.new(0, 3, 0) else BPUI:Notify({ Title = "WIM Hub", Content = "Pick a target first", Type = "Warning", Duration = 2 }) end
end })
sTpP:AddButton({ Name = "Teleport Behind", Callback = function()
    if S.guarded("Teleport") then return end
    local m = findEnt(selectedPlr)
    local a, b = hrpOf(lp), m and entRoot(m)
    if a and b then a.CFrame = b.CFrame * CFrame.new(0, 0, 4) end
end })
sTpP:AddButton({ Name = "Teleport To Click", Callback = tp.click })

local sWp = mkSection(tTp, "Waypoints")
local wpName = "wp1"
sWp:AddInput({ Name = "Name", Placeholder = "wp1", Default = "wp1", Flag = "wp_nm", Callback = function(v) wpName = v ~= "" and v or "wp1" end })
sWp:AddButton({ Name = "Save Position", Style = "Accent", Callback = function() tp.saveWp(wpName); BPUI:Notify({ Title = "WIM Hub", Content = "Saved " .. wpName, Type = "Success", Duration = 2 }) end })
sWp:AddButton({ Name = "Teleport To", Callback = function() tp.wp(wpName) end })
sWp:AddButton({ Name = "Delete", Style = "Danger", Callback = function() tp.delWp(wpName); BPUI:Notify({ Title = "WIM Hub", Content = "Deleted " .. wpName, Type = "Warning", Duration = 2 }) end })

twoCol(tTp)(sTpP, sWp)

local sFeat = mkSection(tMisc, "Protection")
sFeat:AddToggle({ Name = "Safe Mode", Flag = "ft_safe", Default = true, FireOnCreate = false, Callback = function(v) S.feat.safe = v end })
sFeat:AddToggle({ Name = "Auto Respawn", Flag = "ft_ar", Default = true, FireOnCreate = false, Callback = function(v) S.feat.autoRespawn = v end })
sFeat:AddToggle({ Name = "Anti AFK", Flag = "ft_aa", Default = true, FireOnCreate = false, Callback = function(v) S.feat.antiAfk = v end })
sFeat:AddToggle({ Name = "Anti Kick", Flag = "ft_ak", Default = true, FireOnCreate = false, Callback = function(v) S.feat.antiKick = v end })
sFeat:AddToggle({ Name = "Chat Commands", Flag = "ft_cc", Default = true, FireOnCreate = false, Callback = function(v) S.feat.chat = v end })

local specChoice
local sSpec = mkSection(tMisc, "Spectate")
local specDrop = sSpec:AddDropdown({ Name = "Target", Flag = "sp_t", Options = tpNames, Default = tpNames[1] or "", Callback = function(v) specChoice = v end })
sSpec:AddButton({ Name = "Spectate", Style = "Accent", Callback = function()
    local m = findEnt(specChoice)
    if not m then return end
    specStart(entPlayer(m) or m)
    BPUI:Notify({ Title = "WIM Hub", Content = "Watching " .. m.Name, Type = "Info", Duration = 2 })
end })
sSpec:AddButton({ Name = "Stop", Callback = specStop })

twoCol(tMisc)(sFeat, sSpec)

local sSrv = mkSection(tSrvT, "Server")
sSrv:AddToggle({ Name = "Auto Rejoin On Kick", Flag = "ft_rj", Default = true, FireOnCreate = false, Callback = function(v) S.feat.autoRejoin = v end })
sSrv:AddButton({ Name = "Rejoin", Callback = doRejoin })
sSrv:AddButton({ Name = "Server Hop", Style = "Accent", Callback = serverHop })

local sChat = mkSection(tSrvT, "Chat Commands")
sChat:AddParagraph({ Title = "", Content = "/tp name  /speed n  /jp n  /fov n\n/wp name  /sw name  /hop  /rejoin" })

twoCol(tSrvT)(sSrv, sChat)

local function refreshPlayerDrops()
    local fresh = listNames()
    if table.concat(fresh, "\0") == table.concat(tpNames, "\0") then return end
    tpNames = fresh
    pcall(function() if plrDrop and plrDrop.Refresh then plrDrop:Refresh(tpNames, true) end end)
    pcall(function() if specDrop and specDrop.Refresh then specDrop:Refresh(tpNames, true) end end)
end
local dropsRun = true
Reg.conns[#Reg.conns + 1] = { Connected = true, Disconnect = function() dropsRun = false end }
task.spawn(function()
    while dropsRun do
        task.wait(4)
        pcall(refreshPlayerDrops)
    end
end)
sTpP:AddButton({ Name = "Refresh List", Callback = refreshPlayerDrops })

local cfgName = "default"
local cfgPath = function(n) return ("bphub_arcade_%s_%d.json"):format(n, game.PlaceId) end

local function saveCfg(n)
    local data = {}
    for k, v in BPUI.Flags or {} do
        if type(v) == "table" then v = v.Value end
        local t = typeof(v)
        if t == "Color3" then data[k] = { __t = "C", r = v.R, g = v.G, b = v.B }
        elseif t == "EnumItem" then data[k] = { __t = "E", n = tostring(v) }
        elseif t == "boolean" or t == "number" or t == "string" then data[k] = v end
    end
    writeS(cfgPath(n), Hs:JSONEncode(data))
end

local function loadCfg(n)
    local raw = readS(cfgPath(n))
    if not raw then return false end
    local ok, d = pcall(Hs.JSONDecode, Hs, raw)
    if not ok then return false end
    for k, v in d do
        if type(v) == "table" and v.__t == "C" then v = Color3.new(v.r, v.g, v.b) end
        if type(v) == "table" and v.__t == "E" then
            local a, b = tostring(v.n):match("^Enum%.(%w+)%.(%w+)$")
            local okE, e = pcall(function() return Enum[a][b] end)
            v = okE and e or nil
        end
        if v == nil or type(v) == "table" then continue end
        if BPUI.SetFlag then pcall(BPUI.SetFlag, BPUI, k, v) end
    end
    return true
end

local sCfgS = mkSection(tCfg, "Profile")
sCfgS:AddInput({ Name = "Name", Placeholder = "default", Default = "default", Flag = "cf_nm", Callback = function(v) cfgName = v ~= "" and v or "default" end })
sCfgS:AddButton({ Name = "Save", Style = "Accent", Callback = function()
    saveCfg(cfgName)
    BPUI:Notify({ Title = "WIM Hub", Content = "Saved " .. cfgName, Type = "Success", Duration = 3 })
end })
sCfgS:AddButton({ Name = "Load", Callback = function()
    if loadCfg(cfgName) then BPUI:Notify({ Title = "WIM Hub", Content = "Loaded " .. cfgName, Type = "Success", Duration = 3 })
    else BPUI:Notify({ Title = "WIM Hub", Content = "Not found", Type = "Error", Duration = 3 }) end
end })
sCfgS:AddButton({ Name = "Delete", Style = "Danger", Callback = function()
    if dfile then pcall(dfile, cfgPath(cfgName)) end
    BPUI:Notify({ Title = "WIM Hub", Content = "Deleted " .. cfgName, Type = "Warning", Duration = 3 })
end })

local sI = mkSection(tInfo, "WIM Hub")
sI:AddParagraph({ Title = "Build", Content = VER .. "   tier " .. tier .. "   exec " .. execName })
sI:AddParagraph({ Title = "Game", Content = "9D [Arcade][Beginner]   modes: FFA, TDM, Duel, Boss, CTF" })
local hookPara = sI:AddParagraph({ Title = "Game hooks", Content = "Checking..." })
task.spawn(function()
    while not S.unloaded do
        local parts, okN = {}, 0
        for _, g in Guard do
            if g.check then okN = okN + 1 end
            parts[#parts + 1] = g.name .. (g.check and " ok" or " waiting") .. (g.fixes > 0 and (" (fixed " .. g.fixes .. ")") or "")
        end
        pcall(function()
            hookPara:SetTitle(("Game hooks %d/%d"):format(okN, #Guard))
            hookPara:SetContent(table.concat(parts, "\n"))
        end)
        task.wait(2)
    end
end)
sI:AddButton({ Name = "Copy Discord Invite", Style = "Accent", Callback = function()
    if setclip then pcall(setclip, "https://discord.gg/K3N2HuTAB5") end
    BPUI:Notify({ Title = "WIM Hub", Content = "Copied", Type = "Success", Duration = 3 })
end })
sI:AddButton({ Name = "Unload Hub", Style = "Danger", Callback = function()
    Win:Dialog({
        Title = "Unload WIM Hub?",
        Content = "All hooks and visuals will be restored.",
        Buttons = {
            { Text = "Cancel" },
            { Text = "Unload", Style = "Danger", Callback = function() if S.kill then S.kill() end end },
        },
    })
end })
end
do
    local okUI, uiErr = pcall(buildUI)
    if not okUI then
        S.uiErr = tostring(uiErr)
        pcall(function() BPUI:Notify({ Title = "WIM Hub", Content = "Part of the menu failed to build: " .. S.uiErr:sub(1, 120), Type = "Error", Duration = 8 }) end)
    end
end



if getgenv().__wimhub_arcest then
    getgenv().__wimhub_arc = { S = S, entList = entList, pickTarget = pickTarget, entPart = entPart, entHealth = entHealth, entAlive = entAlive, visibleTo = visibleTo, fireClick = fireClick, saAim = saAim, npcSet = npcSet, BPUI = BPUI }
end

do
    local rootPlace = S.rootPlace
    local rejoining = false
    local function rejoinLoop()
        if rejoining then return end
        rejoining = true
        S.rejoinT = os.clock()
        task.wait(1.5)
        for i = 1, 30 do
            pcall(function() ts:Teleport(rootPlace, lp) end)
            task.wait(math.min(4 + i * 2, 20))
        end
        rejoining = false
    end
    S.rejoinNow = function() task.spawn(rejoinLoop) end
    local function onKick(msg)
        if S.unloaded or not S.feat.autoRejoin then return end
        if type(msg) ~= "string" or msg == "" then return end
        task.spawn(rejoinLoop)
    end
    local gs = svcCache.GuiService
    if gs then
        regCon(gs.ErrorMessageChanged, onKick)
    end
    pcall(function()
        local po = game:GetService("CoreGui"):FindFirstChild("RobloxPromptGui")
        po = po and po:FindFirstChild("promptOverlay")
        if po then
            regCon(po.ChildAdded, function(c)
                if c.Name == "ErrorPrompt" then onKick("prompt") end
            end)
        end
    end)
    regCon(plrs.PlayerRemoving, function(p)
        if p ~= lp then return end
        local again = S.feat.autoRejoin
        kill()
        if again then task.spawn(rejoinLoop) end
    end)

    local file = getgenv().WIMHUB_FILE
    local src
    if SCRIPT_URL ~= "" then
        src = ("pcall(function() local f = loadstring((game.HttpGet)(game, %q)); if f then f() end end)"):format(SCRIPT_URL)
    elseif type(file) == "string" and file ~= "" then
        src = ("getgenv().WIMHUB_FILE = %q pcall(function() if isfile(%q) then local f = loadstring(readfile(%q)); if f then f() end end end)"):format(file, file, file)
    end
    if src and type(qt) == "function" then pcall(qt, src) end
end

BPUI:Notify({ Title = "WIM Hub", Content = "Loaded " .. tier, Type = "Success", Duration = 4 })
