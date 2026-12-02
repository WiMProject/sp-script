-- WIM Hub - reset Flow state then load Sniper Arena v5
-- Use this if you still have stack overflow from queued auto-reload.
pcall(clear_teleport_queue)
pcall(cleardrawcache)

for _, key in ipairs({
  "__wim_arc", "__bpx_arc", "__SniperDuelHubCore", "__SniperDuelHubActive",
  "__BPHUB_THROWFOOD_QUEUED", "__WIMHUB_THROWFOOD_QUEUED",
}) do
  pcall(function()
    local g = getgenv()
    local v = g[key]
    if type(v) == "function" then v() end
    g[key] = nil
  end)
end

loadstring(game:HttpGet("https://raw.githubusercontent.com/WiMProject/sp-script/main/wimhub/sniper-arena-v5.lua"))()
