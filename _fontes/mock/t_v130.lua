-- 1.3.0: painel de missões, vilas, noite, pontos, casa com andares, botão de melhorar, menus novos
assert(loadstring(PYCENA))()
local C = SK.C
MATCH(MIN or 9, 4, 1)
local function shot(n, x, y) MX, MY = x or 960, y or 400 Settle(2) Shot(n, "Stockade_HUD") end
C.toasts = {}
C.set.missions, C.set.night, C.set.victory = true, true, "dom"
C.missions = {{w = 1, kind = "house", n = 2, have = 1, pay = {wood = 45, stone = 30}}, {w = 2, kind = "beast", n = 4, have = 3, pay = {iron = 130, food = 85}},
    {w = 3, kind = "raze", n = 7, have = 2, pay = {stone = 360, iron = 240}}}
C.points = {312, 140, 88, 0}
C.villages = {{id = 90001, f = 0, prog = 40, by = 1, x = 40, y = 40}, {id = 90002, f = 2, prog = 0, by = 0, x = 70, y = 60}, {id = 90003, f = 0, prog = 0, by = 0, x = 20, y = 80}}
PICK("house", 1) shot("casa1", 960, 960)
for id, b in pairs(C.blds) do if b.t == "house" and b.f == 1 then b.lvl = 1 end end
shot("casa2", 1500, 960)
PICK("peasant", 1) SK.Input.page = "eco" shot("eco", 1700, 900)
SK.Input.page = "mil" shot("mil", 1700, 900)
shot("missao", 120, 160)
SK.Input.page = nil
local real = SK.Now
SK.Now = function() return SK.DAY + SK.DUSK * 0.4 + 2 end
C.set.victory = "time" shot("noite", 1000, 30)
SK.Now = real
C.sel = {} C.myF = nil shot("espectador", 300, 500)
print("ok 130")
