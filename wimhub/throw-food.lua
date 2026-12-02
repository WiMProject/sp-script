-- WIM Hub - Throw Food For Animals
-- Remod of the BPHub reference script, rebranded and self-hosted.
-- Loader: https://raw.githubusercontent.com/WiMProject/sp-script/main/wimhub/throw-food-loader.lua
-- Reference script pasted by Mahi for PlaceId 120219252362013 (Throw Food For Animals).
-- Saved for analysis. Not loaded by this hub.

if not game:IsLoaded() then game.Loaded:Wait() end
if game.PlaceId ~= 120219252362013 then return end
local G = (getgenv and getgenv()) or _G
local mkey = "_WIMHubThrowFood"
if G[mkey] then pcall(function() G[mkey].Destroy() end) end
local cc = cloneref or function(x) return x end
local Players = cc(game:GetService("Players"))
local RS = cc(game:GetService("ReplicatedStorage"))
local UIS = cc(game:GetService("UserInputService"))
local HttpService = cc(game:GetService("HttpService"))
local TeleportService = cc(game:GetService("TeleportService"))
local VirtualUser = cc(game:GetService("VirtualUser"))
local Workspace = cc(game:GetService("Workspace"))
local LP = Players.LocalPlayer
local CFG_FILE = "WIMHub_ThrowFood.json"
local SRC = (type(G.WIMHUB_URL) == "string" and G.WIMHUB_URL ~= "" and G.WIMHUB_URL) or (type(shared.WIMHUB_URL) == "string" and shared.WIMHUB_URL) or "https://raw.githubusercontent.com/WiMProject/sp-script/main/wimhub/throw-food.lua"
local SRC_FILE = type(G.WIMHUB_FILE) == "string" and G.WIMHUB_FILE or ""
local S = {
    autoThrow = true, autoTrain = true, throwEvery = 30, smart = true, burstSize = 4, idleThrow = 120,
    autoEquip = true, autoClaim = true,
    autoSell = true, autoIndex = true, autoDream = true,
    sellRarities = {Common = true, Uncommon = true, Rare = true, Epic = true, Legendary = true, Mythic = true},
    keepMuts = {Gold = true, Diamond = true, Emerald = true, Ruby = true, Rainbow = true, Champion = true, Lucid = true},
    buyWhat = {Stands = true, Foods = true, Plot = true}, maxStand = 0, maxFood = 0, keepCash = 0,
    dreamBuy = {CashBoost = true, TrainingBoost = true}, claimWhat = {Offline = true, ["Free Shop"] = true},
    upkeepEvery = 20,
    walkSpeed = false, speed = 32,
    antiAfk = true, reload = true, uiKey = "RightShift",
}
local function readJson(file)
    local ok, raw = pcall(function() return isfile and isfile(file) and readfile(file) end)
    if not ok or type(raw) ~= "string" then return nil end
    local ok2, t = pcall(HttpService.JSONDecode, HttpService, raw)
    return ok2 and type(t) == "table" and t or nil
end
local function writeJson(file, t)
    pcall(function() if writefile then writefile(file, HttpService:JSONEncode(t)) end end)
end
do
    local t = readJson(CFG_FILE)
    if t then for k, v in pairs(t) do if S[k] ~= nil and type(S[k]) == type(v) then S[k] = v end end end
end
local saveAt
local function save() saveAt = os.clock() + 1 end
local function flush() saveAt = nil writeJson(CFG_FILE, S) end
local conns = {}
local alive = true
local function bind(sig, fn)
    if not sig then return end
    local c = sig:Connect(fn)
    conns[#conns + 1] = c
    return c
end
local function queueSelf()
    local q = queue_on_teleport or queueonteleport or queueteleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if type(q) ~= "function" or G.__WIMHUB_THROWFOOD_QUEUED then return end
    if SRC == "" and SRC_FILE == "" then return end
    G.__WIMHUB_THROWFOOD_QUEUED = true
    local code = "repeat task.wait() until game:IsLoaded() "
        .. "local ok, c = pcall(function() return readfile(%q) end) "
        .. "if ok and type(c) == 'string' and c:find('\"reload\":false', 1, true) then return end "
        .. "getgenv().BPHUB_URL = %q getgenv().BPHUB_FILE = %q "
        .. "if %q ~= '' then loadstring(game:HttpGet(%q))() else loadstring(readfile(%q))() end"
    pcall(q, code:format(CFG_FILE, SRC, SRC_FILE, SRC, SRC, SRC_FILE))
end
if S.reload then queueSelf() end
bind(LP.OnTeleport, function(stt)
    if stt == Enum.TeleportState.Started then
        flush()
        if S.reload then queueSelf() end
    end
end)
local slot = {}
local function unload()
    if not alive then return end
    alive = false
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    flush()
    if G[mkey] == slot then G[mkey] = nil end
    table.clear(conns)
end
slot.Destroy = unload
slot.S = S
slot.save = save
G[mkey] = slot
task.spawn(function()
    while alive do
        if saveAt and os.clock() >= saveAt then flush() end
        task.wait(0.5)
    end
end)
local Remotes = RS:WaitForChild("Remotes")
local THROW_SPOT = Vector3.new(0, 5, -45)
local SETTLE = 0.45
local Config = RS:WaitForChild("Config")
local function cfg(name)
    local ok, m = pcall(require, Config:WaitForChild(name, 10))
    return ok and type(m) == "table" and m or nil
end
local FoodsConfig = cfg("FoodsConfig")
local StandsConfig = cfg("StandsConfig")
local AnimalEconomy = cfg("AnimalEconomy")
local IndexRewardsConfig = cfg("IndexRewardsConfig")
local LevelConfig = cfg("LevelConfig")
local AreasConfig = cfg("AreasConfig")
local FenceConfig = cfg("FenceConfig")
local DreamlandConfig = cfg("DreamlandConfig")
local DataController
pcall(function() DataController = require(LP:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("Controllers"):WaitForChild("DataController", 10)) end)
local function pdata()
    if not DataController then return nil end
    local ok, d = pcall(function() return DataController.Get() end)
    if ok and type(d) == "table" then return d end
    ok, d = pcall(function() return DataController.GetData() end)
    return ok and type(d) == "table" and d or nil
end
local RARITIES = {"Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Celestial", "Eternal", "Cosmic", "Supreme", "Sovereign"}
local MUTATIONS = {"Gold", "Diamond", "Emerald", "Ruby", "Rainbow", "Champion", "Lucid"}
local function toSet(v)
    local s = {}
    if type(v) == "table" then for k, x in pairs(v) do if type(k) == "number" then s[x] = true elseif x == true then s[k] = true end end end
    return s
end
local function fromSet(s) local t = {} for k, v in pairs(s) do if v then t[#t + 1] = k end end return t end
local st = {
    status = "starting", throws = 0, fails = 0, lastAnimal = "-", lastRarity = "-",
    trains = 0, upkeepAt = 0, lastThrow = 0, cooldown = 2,
    money0 = nil, t0 = os.clock(), stand = 0, fence = 0, foods = 0,
}
slot.st = st
local SUFFIX = {K = 1e3, M = 1e6, B = 1e9, T = 1e12, Qa = 1e15, Qi = 1e18, Sx = 1e21, Sp = 1e24, Oc = 1e27, No = 1e30, Dc = 1e33}
local function parseNum(raw)
    if type(raw) == "number" then return raw end
    local num, suf = tostring(raw):match("([%d%.,]+)%s*(%a*)")
    local clean = (num or ""):gsub(",", "")
    num = tonumber(clean) or 0
    return num * (SUFFIX[suf or ""] or 1)
end
local function stat(name)
    local ls = LP:FindFirstChild("leaderstats")
    local v = ls and ls:FindFirstChild(name)
    return v and parseNum(v.Value) or nil
end
local function money()
    return stat("Money") or 0
end
local function hrp()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function shortNum(n)
    n = tonumber(n) or 0
    local units = {"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"}
    local i = 1
    while math.abs(n) >= 1000 and i < #units do n = n / 1000 i += 1 end
    return (i == 1 and tostring(math.floor(n)) or ("%.2f%s"):format(n, units[i]))
end
local function inv(name, ...)
    local rem = Remotes:FindFirstChild(name)
    if not rem then return {Ok = false, Reason = "NoRemote"} end
    local args = table.pack(...)
    local ok, res = pcall(function() return rem:InvokeServer(table.unpack(args, 1, args.n)) end)
    if ok and type(res) == "table" then return res end
    return {Ok = false, Reason = ok and "Bad" or "Error"}
end
local function goto(pos)
    local r = hrp()
    if not r then return false end
    pcall(function() LP.Character:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0))) end)
    task.wait(SETTLE)
    return true
end
local function plotProp(name)
    local props = Workspace:FindFirstChild("LocalPlotProps")
    return props and props:FindFirstChild(name)
end
local function propPos(name, sub)
    local o = plotProp(name)
    if not o then return nil end
    if sub then o = o:FindFirstChild(sub) or o end
    if o:IsA("BasePart") then return o.Position end
    if o:IsA("Model") then return o:GetPivot().Position end
    return nil
end
local training = false
local function stopTraining()
    if training then
        inv("Training_Stop")
        training = false
    end
end
local function throwOnce()
    stopTraining()
    if not goto(THROW_SPOT) then return false end
    local a = inv("Throw_Start")
    if not a.Ok then
        if a.Reason == "TooFar" then
            goto(THROW_SPOT)
            a = inv("Throw_Start")
        end
    end
    if not a.Ok then
        st.fails += 1
        st.lastFail = tostring(a.Reason)
        return false, a.Reason
    end
    local b = inv("Throw_Resolve", 1)
    st.flying = true
    st.lastThrow = os.clock() + 30
    task.spawn(function()
        inv("Throw_Complete")
        st.lastThrow = os.clock()
        st.flying = false
    end)
    if b.Ok then
        st.throws += 1
        st.lastAnimal = tostring(b.DisplayName or "?")
        st.lastRarity = tostring(b.Rarity or "?")
        return true
    end
    st.fails += 1
    return false, b.Reason
end
do
    local ev = Remotes:FindFirstChild("Training_Bonus")
    if ev and ev:IsA("RemoteEvent") then
        bind(ev.OnClientEvent, function(p)
            if not S.autoTrain or type(p) ~= "table" or p.Id == nil then return end
            task.spawn(function()
                local r = inv("Training_TapBonus", p.Id)
                if r.Ok then st.bonus = (st.bonus or 0) + 1 end
            end)
        end)
    end
end
local function startTraining()
    local p = propPos("TrainingArea", "TrainingSpot")
    if not p then return false end
    goto(p)
    local r = inv("Training_Start")
    st.trainReason = tostring(r.Reason)
    if r.Ok then
        training = true
        st.trains += 1
        return true
    end
    return false
end
local function cash()
    local d = pdata()
    local m = (d and tonumber(d.Money)) or money()
    return m * (1 - math.clamp(S.keepCash, 0, 95) / 100)
end
local function has(set, key) return type(set) == "table" and set[key] == true end
local function nextStandPrice()
    local d = pdata()
    local list = StandsConfig and StandsConfig.List
    if not (d and type(list) == "table") then return 0 end
    local want = (tonumber(d.Stand) or 0) + 1
    if S.maxStand > 0 and want > S.maxStand then return nil end
    local nxt = list[want]
    return nxt and (tonumber(nxt.Price) or 0) or nil
end
local function nextFood()
    local list = FoodsConfig and FoodsConfig.List
    if type(list) ~= "table" then return nil end
    local d = pdata()
    local owned = d and d.OwnedFoods or {}
    local have = {}
    for k, v in pairs(owned) do
        if v == true then have[tonumber(k) or k] = true elseif type(v) == "number" then have[v] = true end
    end
    for i, f in ipairs(list) do
        if S.maxFood > 0 and i > S.maxFood then return nil end
        if not have[i] and not have[tostring(i)] then return i, tonumber(f.Price) or 0 end
    end
    return nil
end
local function buyStands()
    local price = nextStandPrice()
    if price == nil or cash() < price then return end
    local p = propPos("TrainingArea", "TrainingSpot")
    if not p then return end
    goto(p)
    for _ = 1, 10 do
        local r = inv("Stand_Upgrade")
        if not r.Ok then break end
        st.stand += 1
        task.wait(0.3)
    end
end
local function buyFoods()
    local i, price = nextFood()
    if not i or cash() < price then return end
    local p = propPos("FoodShop")
    if not p then return end
    goto(p)
    for _ = 1, 10 do
        i, price = nextFood()
        if not i or cash() < price then break end
        local r = inv("Shop_Buy", i)
        if not r.Ok then break end
        st.foods += 1
        task.wait(0.3)
    end
end
local function sellAnimals()
    local all = true
    for _, r in ipairs(RARITIES) do if not has(S.sellRarities, r) then all = false break end end
    if all and next(S.keepMuts) == nil then
        local r = inv("Plot_SellAll")
        if r.Ok then st.sold = (st.sold or 0) + (tonumber(r.Count) or 0) end
        return
    end
    local d = pdata()
    if not (d and type(d.Animals) == "table" and AnimalEconomy) then return end
    for id, a in pairs(d.Animals) do
        if not alive then return end
        if type(a) == "table" and not a.Placed then
            local info = a.ModelName and AnimalEconomy.Get(a.ModelName)
            local rarity = info and info.Rarity or "?"
            local mut = a.Mutation
            local keepMut = type(mut) == "string" and mut ~= "" and has(S.keepMuts, mut)
            if has(S.sellRarities, rarity) and not keepMut then
                local r = inv("Plot_SellAnimal", id)
                if r.Ok then st.sold = (st.sold or 0) + 1 end
                task.wait(0.15)
            end
        end
    end
end
local lastIndex = 0
local function claimIndex()
    if os.clock() - lastIndex < 120 or not IndexRewardsConfig then return end
    lastIndex = os.clock()
    for k, v in pairs(IndexRewardsConfig.Collections or {}) do
        if not alive then return end
        local key = type(v) == "table" and (v.Key or v.Id or v.Name) or k
        local r = inv("IndexRewards_Claim", tostring(key))
        if r.Reason == "Busy" then task.wait(2) r = inv("IndexRewards_Claim", tostring(key)) end
        if r.Ok then st.index = (st.index or 0) + 1 end
        task.wait(1.2)
    end
end
local function dreamland()
    if not DreamlandConfig then return end
    for i = 1, #(DreamlandConfig.Milestones or {}) do
        local r = inv("Dreamland_Action", "Claim", i)
        if r.Ok then st.dream = (st.dream or 0) + 1 end
    end
    local d = pdata()
    local tokens = d and d.Dreamland and tonumber(d.Dreamland.Tokens) or 0
    for _, item in ipairs(DreamlandConfig.Shop or {}) do
        if has(S.dreamBuy, item.Key) and tokens >= (tonumber(item.Price) or math.huge) then
            local r = inv("Dreamland_Action", "Buy", item.Key)
            if r.Ok then st.dream = (st.dream or 0) + 1 tokens -= item.Price end
        end
    end
end
local smartAt = 0
local smartCache = false
local function smartDue()
    if os.clock() < smartAt then return smartCache end
    smartAt = os.clock() + 2
    local d = pdata()
    if not d then smartCache = os.clock() - (st.throwStart or 0) >= S.throwEvery return smartCache end
    local level = tonumber(d.Level) or 0
    local maxLevel = LevelConfig and LevelConfig.MaxLevel or math.huge
    if level >= maxLevel then st.smart = "max level, throwing nonstop" smartCache = true return true end
    local placed = 0
    for _, a in pairs(d.Animals or {}) do if type(a) == "table" and a.Placed then placed += 1 end end
    local slots = FenceConfig and FenceConfig.SlotsFor and FenceConfig.SlotsFor(tonumber(d.FenceLevel) or 1) or 12
    local unplaced = 0
    for _, a in pairs(d.Animals or {}) do if type(a) == "table" and not a.Placed then unplaced += 1 end end
    if placed + unplaced < slots then st.smart = ("plot %d/%d, getting animals"):format(placed, slots) smartCache = true return true end
    local area = 0
    if LevelConfig and AreasConfig then
        local ok, p = pcall(LevelConfig.ThrowPowerForLevel, level)
        local ok2, prog = pcall(AreasConfig.ProgressForDistance, ok and p or 0)
        area = ok2 and math.floor(tonumber(prog) or 0) or 0
    end
    st.area = area
    if area > (st.burstArea or -1) then
        if st.burstArea ~= nil then st.burstLeft = math.max(S.burstSize, 1) end
        st.burstArea = area
    end
    if (st.burstLeft or 0) > 0 then st.smart = ("new area %d, throwing %d"):format(area, st.burstLeft) smartCache = true return true end
    local idle = S.idleThrow > 0 and os.clock() - (st.throwStart or 0) >= S.idleThrow
    st.smart = idle and "idle throw" or ("training, area %d"):format(area)
    smartCache = idle
    return idle
end
local function doUpkeep()
    stopTraining()
    if S.autoClaim then
        if has(S.claimWhat, "Offline") then inv("Offline_Claim") end
        if has(S.claimWhat, "Free Shop") then inv("Shop_ClaimFree") end
    end
    if has(S.buyWhat, "Plot") then
        local d = pdata()
        local lv = d and tonumber(d.FenceLevel) or 1
        local up = FenceConfig and FenceConfig.Upgrades and FenceConfig.Upgrades[lv + 1]
        if not up or cash() >= (tonumber(up.Price) or 0) then
            local r = inv("Plot_UpgradeFence")
            if r.Ok then st.fence += 1 end
        end
    end
    if has(S.buyWhat, "Stands") then pcall(buyStands) end
    if has(S.buyWhat, "Foods") then pcall(buyFoods) end
end
task.spawn(function()
    task.wait(5)
    while alive do
        if S.autoEquip then inv("Plot_EquipBest") end
        if S.autoSell then pcall(sellAnimals) end
        if S.autoDream then pcall(dreamland) end
        if S.autoIndex then pcall(claimIndex) end
        task.wait(15)
    end
end)
task.spawn(function()
    task.wait(2)
    st.money0 = money()
    while alive do
        local did = false
        if os.clock() >= st.upkeepAt and (st.flying or not S.autoThrow) and (next(S.buyWhat) ~= nil or S.autoClaim) then
            st.status = "upkeep"
            pcall(doUpkeep)
            st.upkeepAt = os.clock() + math.max(S.upkeepEvery, 5)
            did = true
        end
        local since = os.clock() - st.lastThrow
        local due
        if S.smart and S.autoTrain then
            due = smartDue()
        else
            due = not S.autoTrain or S.throwEvery <= 0 or os.clock() - (st.throwStart or 0) >= S.throwEvery
        end
        if S.autoThrow and since >= st.cooldown and not st.flying and due then
            st.throwStart = os.clock()
            if (st.burstLeft or 0) > 0 then st.burstLeft -= 1 end
            smartAt = 0
            st.status = "throwing"
            local ok, why = pcall(throwOnce)
            did = true
            if why == "Cooldown" then st.cooldown = math.min(st.cooldown + 0.2, 8) st.lastThrow = os.clock() - st.cooldown + 0.4 end
        elseif S.autoTrain then
            if not training and not st.flying then
                st.status = "training"
                pcall(startTraining)
            end
            did = true
        else
            stopTraining()
            st.status = "idle"
        end
        task.wait(did and 0.25 or 0.5)
    end
end)
task.spawn(function()
    while alive do
        task.wait(0.5)
        if S.walkSpeed then
            local c = LP.Character
            local h = c and c:FindFirstChildOfClass("Humanoid")
            if h and h.WalkSpeed ~= S.speed then h.WalkSpeed = S.speed end
        end
    end
end)
bind(LP.Idled, function()
    if not S.antiAfk then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)
local function loadBPUI()
    local BPUI = G.BPUI_WIMHubFix
    if BPUI then return BPUI end
    local urls = {
        "https://raw.githubusercontent.com/WiMProject/sp-script/main/lib/BPUI.lua",
        "https://raw.githubusercontent.com/bypasshubpremium/BPUINEW/main/BPUI.lua",
    }
    local okH, src = false, nil
    for _, url in ipairs(urls) do
        okH, src = pcall(game.HttpGet, game, url)
        if okH and type(src) == "string" and #src > 1000 then break end
    end
    if not okH or type(src) ~= "string" or #src < 1000 then return nil end
    local ok, fn = pcall(loadstring, src)
    if ok and type(fn) == "function" then
        local okR, r = pcall(fn)
        if okR and type(r) == "table" then BPUI = r G.BPUI_WIMHubFix = r end
    end
    return BPUI
end
local function buildUI()
    local BPUI = loadBPUI()
    if not BPUI or not alive then return end
    if G._WIMThrowFood_Win then pcall(function() G._WIMThrowFood_Win:Destroy() end) G._WIMThrowFood_Win = nil end
    local narrow = UIS.TouchEnabled and not UIS.KeyboardEnabled and not UIS.MouseEnabled
    local okKey, keyEnum = pcall(function() return Enum.KeyCode[tostring(S.uiKey)] end)
    local win = BPUI:CreateWindow({
        Title = "WIM Hub", Subtitle = "Throw Food For Animals", Theme = "Void",
        Accent = Color3.fromRGB(80, 200, 110), Size = UDim2.fromOffset(820, 540),
        ToggleKey = okKey and keyEnum or Enum.KeyCode.RightShift, Acrylic = false,
        Search = true, ShowSettings = true, OnDestroy = unload,
    })
    G._WIMThrowFood_Win = win
    slot.Destroy = function()
        G._WIMThrowFood_Win = nil
        pcall(function() win:Destroy() end)
        unload()
    end
    local function tog(sec, name, key, desc)
        return sec:AddToggle({Name = name, Flag = key, Default = S[key], Description = desc, Callback = function(v) S[key] = v save() end})
    end
    local function sld(sec, name, key, min, max, inc, suffix)
        sec:AddSlider({Name = name, Flag = key, Min = min, Max = max, Increment = inc, Default = S[key], Suffix = suffix, Callback = function(v) S[key] = v save() end})
    end
    local function pick(sec, name, key, options, desc)
        sec:AddDropdown({Name = name, Flag = key, Options = options, Default = S[key], Description = desc, Callback = function(v)
            if type(v) == "table" then v = v[1] end
            if v ~= nil then S[key] = tostring(v) save() end
        end})
    end
    local cols = {}
    local function column(tab, side)
        if narrow or not tab._page then return nil end
        local c = cols[tab]
        if not c then
            local row = Instance.new("Frame")
            row.Name = "Columns"
            row.BackgroundTransparency = 1
            row.Size = UDim2.new(1, 0, 0, 0)
            row.AutomaticSize = Enum.AutomaticSize.Y
            row.LayoutOrder = 0
            local hl = Instance.new("UIListLayout")
            hl.FillDirection = Enum.FillDirection.Horizontal
            hl.Padding = UDim.new(0, 14)
            hl.SortOrder = Enum.SortOrder.LayoutOrder
            hl.Parent = row
            c = {}
            for i = 1, 2 do
                local f = Instance.new("Frame")
                f.Name = i == 1 and "Left" or "Right"
                f.BackgroundTransparency = 1
                f.Size = UDim2.new(0.5, -7, 0, 0)
                f.AutomaticSize = Enum.AutomaticSize.Y
                f.LayoutOrder = i
                local vl = Instance.new("UIListLayout")
                vl.Padding = UDim.new(0, 14)
                vl.SortOrder = Enum.SortOrder.LayoutOrder
                vl.Parent = f
                f.Parent = row
                c[i] = f
            end
            row.Parent = tab._page
            cols[tab] = c
        end
        return c[side]
    end
    local function pair(tab, nameA, nameB)
        local a = tab:CreateSection({Name = nameA, Collapsible = true})
        local b = nameB and tab:CreateSection({Name = nameB, Collapsible = true})
        local l, r = column(tab, 1), column(tab, 2)
        if l and a and a._holder then a._holder.Parent = l end
        if r and b and b._holder then b._holder.Parent = r end
        return a, b
    end
    local function para(sec, title) return sec:AddParagraph({Title = title, Content = "-"}) end
    local function setPara(p, text) if p then pcall(function() p:SetContent(text) end) end end
    local gMain = win:CreateGroup({Name = "Main", Icon = "zap"})
    local tFarm = gMain:CreateTab({Name = "Farm", Icon = "drumstick"})
    local tPlayer = gMain:CreateTab({Name = "Player", Icon = "user"})
    local gSys = win:CreateGroup({Name = "System", Icon = "settings-2"})
    local tMisc = gSys:CreateTab({Name = "Script", Icon = "sliders-horizontal"})
    local sThrow, sTrain = pair(tFarm, "Throwing", "Training")
    tog(sThrow, "Auto Throw", "autoThrow", "throws food as soon as the cooldown is over and keeps the animal")
    tog(sTrain, "Auto Train", "autoTrain", "trains your throw power between throws")
    tog(sTrain, "Smart Mode", "smart", "trains most of the time, throws when your plot has room or you reach a new area")
    sld(sTrain, "Throws Per New Area", "burstSize", 1, 15, 1, nil)
    sld(sTrain, "Extra Throw Every", "idleThrow", 0, 600, 10, "s")
    sld(sTrain, "Throw Every (smart off)", "throwEvery", 0, 300, 5, "s")
    sTrain:AddParagraph({Title = "Tip", Content = "training levels you up fast, throws only give animals. smart off + 0 = throw nonstop"})
    local sUp, sInfo = pair(tFarm, "Upkeep", "Status")
    tog(sUp, "Equip Best Animals", "autoEquip", "puts your best animals on the plot")
    local function multi(sec, name, key, options, desc)
        sec:AddDropdown({Name = name, Flag = key, Multi = true, Options = options, Default = fromSet(S[key]), Description = desc, Callback = function(v) S[key] = toSet(v) save() end})
    end
    multi(sUp, "Auto Buy", "buyWhat", {"Stands", "Foods", "Plot"}, "pick what the script buys with your cash")
    sld(sUp, "Stop Stand At", "maxStand", 0, 58, 1, nil)
    sld(sUp, "Stop Food At", "maxFood", 0, 50, 1, nil)
    sld(sUp, "Keep Cash", "keepCash", 0, 95, 5, "%")
    sld(sUp, "Upkeep Every", "upkeepEvery", 5, 120, 5, "s")
    local pStatus = para(sInfo, "Now")
    local sSell, sRew = pair(tFarm, "Selling", "Rewards")
    tog(sSell, "Auto Sell Animals", "autoSell", "only animals that are not on your plot")
    multi(sSell, "Sell Rarities", "sellRarities", RARITIES, "only these rarities get sold")
    multi(sSell, "Never Sell Mutations", "keepMuts", MUTATIONS, "keeps these mutations whatever the rarity")
    tog(sRew, "Auto Claim", "autoClaim")
    multi(sRew, "Claim", "claimWhat", {"Offline", "Free Shop"}, "offline cash and the free shop gift")
    tog(sRew, "Claim Index Rewards", "autoIndex", "claims every finished index page")
    tog(sRew, "Dreamland Rewards", "autoDream", "claims milestones and buys from the dream shop")
    multi(sRew, "Dream Shop", "dreamBuy", {"CashBoost", "TrainingBoost", "DreamPotion"}, "bought with dream tokens")
    local sMove = pair(tPlayer, "Movement")
    tog(sMove, "Walk Speed", "walkSpeed")
    sld(sMove, "Speed", "speed", 16, 120, 1, nil)
    local sScript, sStats = pair(tMisc, "Script", "Session")
    pick(sScript, "Menu Key", "uiKey", {"RightShift", "RightControl", "LeftShift", "LeftControl", "Insert", "P", "Delete"})
    tog(sScript, "Anti AFK", "antiAfk")
    tog(sScript, "Reload After Teleport", "reload")
    sScript:AddButton({Name = "Rejoin", Callback = function()
        flush()
        if S.reload then queueSelf() end
        pcall(TeleportService.Teleport, TeleportService, game.PlaceId, LP)
    end})
    sScript:AddButton({Name = "Unload", Style = "Danger", Callback = function() slot.Destroy() end})
    local pSess = para(sStats, "Live")
    local function refresh()
        local mins = math.max((os.clock() - st.t0) / 60, 0.05)
        local gain = money() - (st.money0 or money())
        setPara(pStatus, ("%s" .. (S.smart and st.smart and (" (" .. st.smart .. ")") or "") .. "\ncash %s  |  power %s\nlast: %s (%s)"):format(st.status, shortNum(money()), shortNum(stat("Throw Power") or 0), st.lastAnimal, st.lastRarity))
        setPara(pSess, ("throws %d  |  trainings %d  |  fails %d\nplot %d  stand %d  foods %d  sold %d\ncash +%s (%s/min)"):format(st.throws, st.trains, st.fails, st.fence, st.stand, st.foods, st.sold or 0, shortNum(gain), shortNum(gain / mins)))
    end
    task.spawn(function() while alive do if rawget(win, "_visible") ~= false then pcall(refresh) end task.wait(1) end end)
    pcall(function() BPUI:Notify({Title = "WIM Hub", Content = "Throw Food For Animals loaded", Type = "Success", Duration = 4}) end)
end
buildUI()
