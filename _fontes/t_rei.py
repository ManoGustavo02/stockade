# Comandos do rei: combate e defesa, alcance, espera, quem ouve, e o computador trocando sozinho.      python t_rei.py
import os
from lupa.luajit21 import LuaRuntime
import sim

L = LuaRuntime(unpack_returned_tuples=True)
for f in sim.CORE:
    with open(os.path.join(sim.GM, f), encoding="utf-8") as fh:
        L.execute(fh.read())
L.execute("""
function NEW(kinds, vic, times, ai)
    local W, H = 120, 80
    local hz, ter = {}, {}
    for i = 1, W * H do hz[i], ter[i] = 0, 0 end
    local G = SK.NewGrid(W, H, 0, 0, 0, hz, ter) G.tall = {}
    local s = SK.DefaultSettings() s.mountains = 0 s.water = 0 s.chests = false s.villages = false s.wild = 0 s.caravans = false s.fog = false s.victory = vic or "king" s.peace = 0
    local sl = {}
    for k, kind in ipairs(kinds) do sl[k] = {name = "R" .. k, col = k, team = times and times[k] or 0, kind = kind, ai = ai or "normal", sid = tostring(k)} end
    M = SK.SetupMatch(G, {starts = {{20, 40}, {100, 40}, {20, 12}}, nodes = {{"tree", 1, 1}}}, sl, s, 5)
    M.strict = true M.ev = {}
end
function RUN(s, fn) for _ = 1, math.floor(s / SK.TICK) do M:Step(SK.TICK) M.ev = {} if fn and fn() then return M.t end end end
function KING(f) return M.units[M.factions[f].kingId] end
function PUT(f, t, x, y) local u = M:AddUnit(f, t, x, y) u.halt = true return u end
function HIT(e, by) local h = e.hp M:Hurt(e, 20, "m", by) local d = h - e.hp e.hp = h return d end
""")
L.execute("""
NEW({"human", "human", "human"}, "king", {1, 2, 1})
local k = KING(1) assert(k and KING(2) and KING(3))
local foe = PUT(2, "swordsman", 60, 60)
local near, far = PUT(1, "swordsman", k.x + 3, k.y + 2), PUT(1, "swordsman", k.x + SK.KING_R + 6, k.y)
local wk, ally = PUT(1, "peasant", k.x + 2, k.y + 3), PUT(3, "swordsman", k.x - 3, k.y + 2)
RUN(1.2)
print("começa em", k.cmd or "guard", "| perto:", near.led, "longe:", far.led, "camponês:", wk.led, "aliado:", ally.led)
assert(near.led == "guard" and not far.led and not wk.led and not ally.led and not k.led)
local a, b = HIT(near, foe), HIT(far, foe)
print(("dano recebido: perto %.2f, longe %.2f"):format(a, b)) assert(math.abs(a / b - (1 - SK.KING_GUARD)) < 0.08)
assert(M:AttackPower(near, foe) == M:AttackPower(far, foe))
assert(M:KingOrder(1, "war")) assert(near.led == "war")
a, b = M:AttackPower(near, foe), M:AttackPower(far, foe)
print(("força do golpe: perto %.2f, longe %.2f"):format(a, b)) assert(math.abs(a / b - (1 + SK.KING_WAR)) < 0.001)
assert(HIT(near, foe) == HIT(far, foe))
assert(not M:KingOrder(1, "guard")) print("trocar de novo na hora: não deixa")
assert(not M:KingOrder(1, "xyz") and not M:KingOrder(1, nil) and not M:KingOrder(99, "war"))
RUN(SK.KING_WAIT + 0.2) assert(M:KingOrder(1, "guard")) print("depois da espera: deixa")
near.x, near.y = k.x + 30, k.y RUN(2.5) a, b = HIT(near, foe), HIT(far, foe) print("saiu de perto, perde o bônus:", a == b and "sim" or "NÃO") assert(a == b)
M:KillUnit(k, 2) RUN(1) assert(not M:KingOrder(1, "war")) print("rei morto não manda")
NEW({"human", "human"}, "conquest") RUN(1) assert(not M.factions[1].kingId and not M:KingOrder(1, "war")) print("outros modos: sem rei, sem comando")
-- o bônus pesa numa luta de iguais, sem virar massacre: vida que sobra de cada lado, dos dois lados do campo
local function fight(cmd)
    local x, y = 0, 0
    for side = 1, 2 do for off = 0, 2 do
        NEW({"human", "human"}) local o = 3 - side local k = KING(side) k.x, k.y, k.halt = 60, side == 1 and 34 or 46, true k.cmd = cmd
        k.def = setmetatable({atk = 0, speed = 0}, {__index = k.def})
        if cmd == "none" then M.KingTick = function() end end
        local all = {}
        for i = 0, 9 do
            all[#all + 1] = M:AddUnit(1, "swordsman", 56 + i, 39 - off * 0.3) all[#all + 1] = M:AddUnit(2, "swordsman", 56 + i, 41 + off * 0.3)
        end
        RUN(40, function() k.hp = k.maxhp local a, b = 0, 0 for _, u in ipairs(all) do if M.units[u.id] then if u.f == 1 then a = a + 1 else b = b + 1 end end end return a == 0 or b == 0 end)
        for _, u in ipairs(all) do if M.units[u.id] then if u.f == side then x = x + u.hp else y = y + u.hp end end end
        M.KingTick = nil
    end end
    return x, y
end
for _, c in ipairs{"none", "war", "guard"} do local x, y = fight(c) print(("10 contra 10, %s: vida que sobra %d contra %d"):format(c, x, y)) end
-- o computador troca sozinho
NEW({"ai", "human"}, "king", nil, "hard") k = KING(1)
local function THINK() M:BuildBuckets() M:AIKing(M.factions[1]) end
for i = 1, 6 do PUT(1, "swordsman", k.x + i % 3, k.y + 2) end
THINK() assert((k.cmd or "guard") == "guard")
PUT(2, "spearman", k.x + 5, k.y + 4) THINK() print("computador com vantagem:", k.cmd) assert(k.cmd == "war")
for i = 1, 12 do PUT(2, "knight", k.x + 5, k.y - 3 + i % 4) end k.cmdAt = -99 THINK() print("computador em desvantagem:", k.cmd) assert(k.cmd == "guard")
""")
print("tudo certo")
