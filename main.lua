--[[
  Sniper Duel Hub - main loader
  Load this single file in your executor:

  loadstring(game:HttpGet("https://raw.githubusercontent.com/WiMProject/sp-script/main/main.lua"))()
]]

for _, key in ipairs({ "FREEDOM", "SNIPER48" }) do
  local other = rawget(_G, key)
  if type(other) == "table" and type(other.shutdown) == "function" then
    pcall(function() other.shutdown() end)
    rawset(_G, key, nil)
  end
end

local prevCore = rawget(_G, "__SniperDuelHubCore")
if prevCore then
  pcall(function() prevCore.Unload() end)
  rawset(_G, "__SniperDuelHubCore", nil)
end
rawset(_G, "__SniperDuelHubActive", nil)
_G.__SniperDuelHubActive = true

local BASE = "https://raw.githubusercontent.com/WiMProject/sp-script/main/"

local function fetch(path)
  local ok, src = pcall(function() return game:HttpGet(BASE .. path) end)
  if not ok or type(src) ~= "string" then
    pcall(warn, "[SniperDuelHub] gagal fetch: " .. path .. " -> " .. tostring(src))
    return nil
  end
  return src
end

local function loadFactory(path, ...)
  local src = fetch(path)
  if not src then return nil end
  local ok, factory = pcall(function() return loadstring(src)() end)
  if not ok or type(factory) ~= "function" then
    pcall(warn, "[SniperDuelHub] modul invalid: " .. path .. " -> " .. tostring(factory))
    return nil
  end
  local built, result = pcall(factory, ...)
  if not built then
    pcall(warn, "[SniperDuelHub] init gagal: " .. path .. " -> " .. tostring(result))
    return nil
  end
  return result
end

local configSrc = fetch("config.lua")
if not configSrc then return end

local okConfig, Config = pcall(function() return loadstring(configSrc)() end)
if not okConfig or type(Config) ~= "table" then
  pcall(warn, "[SniperDuelHub] config.lua invalid")
  return
end

local Core = loadFactory("core.lua", Config)
if not Core then
  rawset(_G, "__SniperDuelHubActive", nil)
  return
end

_G.__SniperDuelHubCore = Core
Core.Start()

local UI = loadFactory("ui.lua", Core, Config)
if not UI then
  Core.Unload()
  return
end

UI.Init()
pcall(warn, "[SniperDuelHub] ready | aim=" .. tostring(Config.Aimbot.Enabled)
  .. " trigger=" .. tostring(Config.TriggerBot.Enabled)
  .. " esp=" .. tostring(Config.ESP.Enabled)
  .. " silent=" .. tostring(Config.SilentAim.Enabled))
