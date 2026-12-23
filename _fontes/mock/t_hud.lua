assert(loadstring(PYCENA))()
SK.T = SK.T
local C = SK.C
MATCH(MIN or 9, 4, 1)
local function shot(n, x, y) MX, MY = x or 960, y or 400 Settle(2) Shot(n, "Stockade_HUD") end
C.toasts = {{t = CurTime() + 0.8, text = "O seu castelo está sob ataque!", kind = "alert", at = {x = 5, y = 5}}, {t = CurTime() + 0.8, text = "Baú aberto: +120 Madeira, +60 Pedra", kind = "done"}, {t = CurTime() + 0.8, text = "Recursos insuficientes.", kind = "bad"}}
local function fresh() for _, t in ipairs(C.toasts) do t.t = CurTime() + 0.8 end end
fresh() PICK("peasant", 1) SK.Input.page = "eco" shot("hud1", 1700, 900)
PICK("barracks", 1) SK.Input.page = nil shot("hud2", 1600, 1000)
local n = 0 C.sel = {} for id, u in pairs(C.units) do if u.f == 1 then C.sel[id] = true u.hp = 30 + id % 70 end end shot("hud3", 300, 700)
PICK("keep", 1) shot("hud4", 960, 30)
PICK("archer", 1) shot("hud5", 850, 1000)
C.sel = {} C.alive = false SK.HUD.fellAt = CurTime() shot("spec1", 120, 80)
C.myF = nil C.alive = true PICK("keep", 2) shot("spec2", 900, 980)
