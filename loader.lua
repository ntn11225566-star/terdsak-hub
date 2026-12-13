-- ROB RUSH | RapWare Hub loader
local URL = "https://raw.githubusercontent.com/ntn11225566-star/terdsak-hub/master/RobRush.obf.lua"
local ok, src = pcall(function() return game:HttpGet(URL, true) end)
if not ok or type(src) ~= "string" or #src < 100 then
    warn("[RapWare Hub] failed to fetch script")
    return
end
local fn, err = loadstring(src)
if not fn then
    warn("[RapWare Hub] compile error: " .. tostring(err))
    return
end
fn()
