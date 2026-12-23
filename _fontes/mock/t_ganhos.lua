-- o "+10" de cada entrega: sobre o campo e no contador de cima; e a névoa escondendo prédio e baú
assert(loadstring(PYCENA))()
local C = SK.C
MATCH(4, 4, 1)
C.gains, C.gained, C.toasts = {}, {}, {}
VMT = getmetatable(Vector(0, 0, 0))
local at = {}
SK.Cam.ToScreen = function(v) local x, y = (v.x - C.G.ox) / SK.CELL, (v.y - C.G.oy) / SK.CELL return 300 + x * 11, 250 + y * 6, true end
local function go(n) MX, MY = 960, 900 Shot(n, "Stockade_HUD") end
SK.Gain("wood", 10, 30, 30) SK.Gain("wood", 10, 30.5, 30) SK.Gain("stone", 12, 31, 30) SK.Gain("iron", 10, 55, 50) SK.Gain("food", 100, 80, 40)
assert(#C.gains == 4, "soma na mesma porta: " .. #C.gains)
assert(C.gains[1].n == 20 and C.gains[2].lane == 1, "pista")
Settle(0) NOW = NOW + 0.3 go("ganho1") NOW = NOW + 0.9 go("ganho2")
NOW = NOW + 2 go("ganho3") assert(#C.gains == 0, "sobrou aviso")
C.set.peace = 10 C.t = 5 SK.Gain("food", 10, 60, 40) SK.Gain("iron", 10, 40, 40) NOW = NOW + 0.3 go("ganho_paz")
C.fogOff = false
for _, b in pairs(C.blds) do rawset(b, "out", b.f ~= 1 and true or nil) end
for _, c in pairs(C.chests) do c.out = true end
go("nevoa_hud")
print("ok ganhos")
