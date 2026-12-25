-- 1.3.1: cadência e recarga no painel, limite de torres, aviso de embarque
assert(loadstring(PYCENA))()
local C = SK.C
MATCH(MIN or 4, 4, 1)
local L0 = LANG or "pt"
local function shot(n, x, y) MX, MY = x or 960, y or 400 Settle(2) Shot(n .. "_" .. L0, "Stockade_HUD") end
C.toasts = {} C.set.missions = false C.shots = {}
C.set.towers = 3
local id for q, u in pairs(C.units) do if u.f == 1 then id = q end end
C.units[id].t, C.units[id].def = "archer", SK.Units.archer C.units[id].carry = 0 C.sel = {[id] = true}
C.shots[id] = SK.Now() - 0.6
shot("arqueiro", 960, 400)
local k for _, b in pairs(C.blds) do if b.f == 1 and b.t == "keep" then k = b end end
C.sel = {[k.id] = true} C.shots[k.id] = SK.Now() - 0.9
shot("castelo", 960, 400)
local t = table.Copy(k) t.id, t.t, t.def, t.linked, t.q, t.own = 99901, "tower", SK.Buildings.tower, true, {}, true
C.blds[t.id] = t C.techs.arrowslits = true C.sel = {[t.id] = true}
shot("torre", 960, 400)
PICK("peasant", 1) SK.Input.page = "mil" shot("militar", 1700, 900)
for q = 2, 3 do local z = table.Copy(t) z.id = 99900 + q C.blds[z.id] = z end
shot("militar_cheio", 1700, 900)
SK.Input.page = nil
print("ok relatos")
