-- 1.3.0: capítulos novos do livro, regras no lobby roladas até o fim, placa de vila
assert(loadstring(PYCENA))()
LOBBY()
local function one(name, open)
    open() Settle(8) Shot(name)
    for f in pairs(SK.UI.open) do if IsValid(f) then f:Close() end end
    Settle(1)
end
one("livro_mata", function() SK.Manual.Open("wilds") end)
one("livro_exercito", function() SK.Manual.Open("army") end)
one("livro_predios", function() SK.Manual.Open("buildings") end)
one("livro_modos", function() SK.Manual.Open("modes") end)
one("livro_tec", function() SK.Manual.Open("techs") end)
local C = SK.C
MATCH(6, 4, 1)
C.toasts = {}
SK.Cam.ToScreen = function(v) return v.sk and v.sk or 960, 420, true end
C.villages = {{id = 90001, f = 0, prog = 40, by = 1, x = 40, y = 40}}
C.sel = {}
MX, MY = 600, 700 Settle(2) Shot("vila", "Stockade_HUD")
C.villages = {{id = 90001, f = 2, prog = 0, by = 0, x = 40, y = 40}}
Settle(2) Shot("vila2", "Stockade_HUD")
for id, b in pairs(C.blds) do if b.t == "hall" then C.sel[id] = true C.villages[1].id = id break end end
Settle(2) Shot("vila3", "Stockade_HUD")
