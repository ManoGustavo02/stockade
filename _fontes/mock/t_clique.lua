-- o clique direito em cima do próprio navio tem de chegar ao servidor com o número do navio
assert(loadstring(PYCENA))()
local C, I, Cam = SK.C, SK.Input, SK.Cam
MATCH(MIN or 4, 4, 1)
C.toasts = {} C.set.missions = false C.shots = {}
local ids = {} for q, u in pairs(C.units) do if u.f == 1 then ids[#ids + 1] = q end end table.sort(ids)
local base = C.units[ids[1]]
local s = table.Copy(base) s.x, s.y = s.x + 6, s.y + 6 s.id, s.t, s.def, s.carry = 99801, "transport", SK.Units.transport, 3 C.units[s.id] = s
Cam.Pick = function() return s.x, s.y end
local at = SK.World.UnitPos(s)
Cam.ToScreen = function(p) local d = math.abs(p.x - at.x) + math.abs(p.y - at.y) return 500 + (d < 30 and 0 or 4000), 500, true end
local sent
I.Order = function(op, fn) sent = {op = op, v = {}} local w = net.WriteUInt net.WriteUInt = function(v, b) if b == SK.ID_BITS then sent.v[#sent.v + 1] = v end end fn() net.WriteUInt = w end
C.sel = {[ids[1]] = true, [ids[2]] = true}
I.Command(500, 500, false)
print("ordem", sent.op, "alvo", sent.v[#sent.v]) assert(sent.op == "smart" and sent.v[#sent.v] == s.id)
C.sel = {[s.id] = true} I.Command(500, 500, false)
print("só o navio escolhido: alvo", sent.v[#sent.v]) assert(sent.v[#sent.v] == 0)
C.sel = {[ids[1]] = true}
I.ClickSelect(500, 500, false, false) print("clique esquerdo escolheu", (next(C.sel)))
C.sel = {[ids[1]] = true}
I.hover, I.hoverKind, I.hx, I.hy, I.hoverFerry = I.Hover(500, 500)
MX, MY = 960, 400 Settle(1) Shot("navio_" .. (LANG or "pt"), "Stockade_HUD")
I.hover, I.hoverKind = nil, nil
local k for _, b in pairs(C.blds) do if b.f == 1 and b.t == "keep" then k = b end end
k.q = {} C.sel = {[k.id] = true} Settle(1) Shot("castelo2_" .. (LANG or "pt"), "Stockade_HUD")
C.units[ids[1]].t, C.units[ids[1]].def = "catapult", SK.Units.catapult C.sel = {[ids[1]] = true} C.shots[ids[1]] = SK.Now() - 0.1 Settle(1) Shot("cata_" .. (LANG or "pt"), "Stockade_HUD")
print("ok clique")
