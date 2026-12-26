# Flechas e pedras fora do jogo: monta um campo de tiro e confere o voo, o que fica preso, quem recua
# e se a flecha nasce onde a mão do arqueiro a soltou.   python t_tiro.py [saida.png]
import sys
import cena

L = cena.boot(0.1, 2, 4, W=96, H=80, mount=0)
L.execute("""
local C, FX, W = SK.C, SK.FX, SK.World
C.units, C.nodes, W.natChunks = {}, {}, {}
local id = 9000
function PUT(t, f, x, y, yaw, anim)
    id = id + 1
    C.units[id] = {id = id, t = t, f = f, x = x, y = y, ox = x, oy = y, rx = x, ry = y, yaw = yaw, ryaw = yaw, anim = anim or 0, phase = 0, at = NOW, hp = 100, carry = 0}
    return C.units[id]
end
function TICK(n, dt) for _ = 1, n do FRAME(dt or 0.02, true) end end
local function near(a, b, e, m) assert(math.abs(a - b) <= e, (m or "") .. " " .. a .. " x " .. b) end
A1, V1 = PUT("archer", 1, 40, 40, 0, 2), PUT("spearman", 2, 47, 40, 180)
local TT, FF = PUT("catapult", 1, 30, 46, 0, 2), PUT("peasant", 2, 44.5, 46.2, 180)
TICK(3)
-- 1) flecha em alguém parado
FX.Projectile({what = "arrow", src = A1.id, x = 40, y = 40, tid = V1.id, tx = 47, ty = 40, dur = 0.6})
assert(#FX.flying == 1) local f = FX.flying[1]
local p = W.UnitPos(A1)
print(("flecha sai a (%.0f, %.0f, %.0f) do arqueiro, altura da curva %.0f em %.0f"):format(f.from.x - p.x, f.from.y - p.y, f.from.z - p.z, f.h, (f.to - f.from):Length()))
TICK(40)
assert(#FX.flying == 0 and #FX.pins == 1, "devia estar presa no corpo") assert(#FX.stuck == 0)
assert(V1.struck == nil or V1.struck.t, "recuo")
-- 2) o alvo morre no meio do voo: a flecha termina no chão, nunca no ar
FX.Projectile({what = "arrow", src = A1.id, x = 40, y = 40, tid = V1.id, tx = 47, ty = 40, dur = 0.6})
TICK(12) C.units[V1.id] = nil TICK(40)
assert(#FX.stuck == 1 and #FX.pins == 0, "presa no chão")
near(FX.stuck[1].pos.z, GROUND(FX.stuck[1].pos.x, FX.stuck[1].pos.y), 6, "altura no chão")
-- 3) salva do castelo
local keep for _, b in pairs(C.blds) do if b.t == "keep" and b.f == 1 then keep = b end end
FX.Projectile({what = "arrow", src = keep.id, x = keep.x, y = keep.y, tid = FF.id, tx = FF.x, ty = FF.y, dur = 1})
assert(#FX.flying == 3) TICK(80) assert(#FX.flying == 0 and #FX.pins == 1 and #FX.stuck == 3)
-- 4) pedra: some da cuia, voa, estoura uma vez só, e o aviso do servidor não repete
FX.Projectile({what = "stone", src = TT.id, x = 30, y = 46, tid = FF.id, tx = 44.5, ty = 46, dur = 2})
local s = FX.flying[1] print(("pedra: curva %.0f em %.0f"):format(s.h, (s.to - s.from):Length()))
TICK(50) SHOT1 = #FX.flying TICK(54) local n = FX.Chunks()
assert(n >= 1 and n <= 6 and #FX.marks == 1, "estouro " .. n) FX.Land({x = 44.5, y = 46}) TICK(3) assert(FX.Chunks() == n and #FX.marks == 1, "estourou duas vezes")
assert(FF.struck, "quem estava perto recua")
TICK(60) assert(#FX.flying == 0)
-- 5) pedra em prédio para na frente dele
local e for _, b in pairs(C.blds) do if b.t == "keep" and b.f == 2 then e = b end end
local T2 = PUT("catapult", 1, e.x + e.w + 9, e.y + e.h / 2, 180, 2)
FX.Projectile({what = "stone", src = T2.id, x = T2.x, y = T2.y, tid = e.id, tx = e.x + e.w / 2, ty = e.y + e.h / 2, dur = 1.5})
near(FX.flying[1].to.x, G0.ox + (e.x + e.w) * 48 - 8, 6, "frente do prédio") TICK(100)
-- 6) sem ninguém para atirar, a guarnição termina a recarga
TT.hitAt = NOW TT.anim = 0 TICK(2)
assert(W.UnitMoment(TT, NOW) == "attack", "recarga") TICK(250) assert(W.UnitMoment(TT, NOW) ~= "attack")
-- 7) golpes de perto, em todo tipo de alvo
for _, t in ipairs({"peasant", "spearman", "swordsman", "knight", "ram", "catapult"}) do
    local v = PUT(t, 2, 41, 40, 180) FX.Hit({src = A1.id, tid = v.id, dmg = 0}) TICK(2)
    assert((v.struck ~= nil) == (t ~= "ram" and t ~= "catapult"), t) C.units[v.id] = nil
end
print("tiro ok")
""")
if len(sys.argv) > 1:
    L.execute("""
    local C, FX = SK.C, SK.FX
    for id in pairs(C.units) do C.units[id] = nil end
    C.blds = {}
    local foe = {}
    for k = 1, 4 do foe[k] = PUT(k % 2 == 0 and "spearman" or "swordsman", 2, 47.2 + k % 2 * 0.6, 38.5 + k * 0.9, 180, 1) end
    local arc = {}
    for k = 1, 4 do arc[k] = PUT("archer", 1, 41.5 + k % 2 * 0.5, 38.5 + k * 0.9, 0, 2) end
    local cat = PUT("catapult", 1, 39.5, 45, 0, 2)
    TICK(2)
    for k = 1, 4 do arc[k].hitAt = NOW - k * 0.36 FX.Projectile({what = "arrow", src = arc[k].id, x = 0, y = 0, tid = foe[k].id, tx = foe[k].x, ty = foe[k].y, dur = 0.5 + k * 0.06}) end
    TICK(40) 
    for k = 1, 4 do FX.Projectile({what = "arrow", src = arc[k].id, x = 0, y = 0, tid = foe[k].id, tx = foe[k].x, ty = foe[k].y, dur = 0.6 + k * 0.1}) arc[k].hitAt = NOW - k * 0.4 end
    FX.Projectile({what = "stone", src = cat.id, x = 0, y = 0, tid = 1, tx = 48, ty = 45, dur = 1.3})
    TICK(17)
    """)
    cx, cy = 44.5 * 48, 41.5 * 48
    cz = L.eval("GROUND")(cx, cy)
    eye, tgt = (cx - 60, cy - 330, cz + 170), (cx, cy + 20, cz + 40)
    cena.look(L, eye, tgt)
    L.execute("TICK(1, 0.001)")
    cena.paint(L, eye, tgt, 1300, 640, 75).save(sys.argv[1])
