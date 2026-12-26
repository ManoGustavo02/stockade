-- o cartão do rei, a linha de estado e as marcas em volta dele
assert(loadstring(PYCENA))()
local C = SK.C
MATCH(MIN or 9, 4, 1)
local s = M.factions[1].start
local function add(t, f, x, y, hp) local id = 5000 + table.Count(C.units) C.units[id] = {id = id, t = t, f = f, x = x, y = y, hp = hp or 100, anim = 0, carry = 0, idle = true, def = SK.Units[t], yaw = 0, ryaw = 0, phase = 0, at = CurTime(), born = 0, rx = x, ry = y, ox = x, oy = y} return C.units[id] end
local k = add("king", 1, s[1] + 7, s[2] + 6) k.cmd = "guard"
local near = add("swordsman", 1, s[1] + 9, s[2] + 7, 80) add("archer", 1, s[1] + 5, s[2] + 8, 60) add("spearman", 1, s[1] + 26, s[2] + 7, 70)
local e = add("king", 2, s[1] + 12, s[2] + 3) e.cmd = "war"
local function shot(n, x, y) MX, MY = x or 960, y or 400 Settle(2) Shot(n, "Stockade_HUD") end
C.sel = {[k.id] = true} shot("rei1")
local w, h = ScrW(), ScrH()
k.cmd = "war" k.cmdAt = C.t C.sel = {[k.id] = true} shot("rei2", w * 0.79, h * 0.88)
C.sel = {[near.id] = true} k.cmdAt = nil shot("rei3")
for id, u in pairs(C.units) do if u.f == 1 and u.t == "peasant" then C.sel[id] = true end end C.sel[k.id] = true shot("rei4")
for _, l in ipairs{"en", "es", "fr", "de", "pl", "ru", "uk", "tr", "zh"} do
    SK.LangCode = function() return l end
    C.sel = {[k.id] = true} k.cmd = "guard" shot("ling_" .. l)
end
