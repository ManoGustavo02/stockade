# Navios de transporte, névoa das obras e limite de torres, sem o jogo.   python t_barco.py
import os
from lupa.luajit21 import LuaRuntime
import sim

L = LuaRuntime(unpack_returned_tuples=True)
for f in sim.CORE:
    with open(os.path.join(sim.GM, f), encoding="utf-8") as fh:
        L.execute(fh.read())
L.execute("""
-- duas terras separadas por um canal de 14 casas; ledge = faixa de barranco que ninguém pisa na beira da água; e uma poça
function NEW(ledge, vic)
    local W, H = 120, 80
    local hz, ter = {}, {}
    for y = 0, H - 1 do for x = 0, W - 1 do
        local i = y * W + x + 1
        hz[i], ter[i] = 0, 0
        if x >= 53 and x < 67 then ter[i] = 3
        elseif x >= 53 - ledge and x < 67 + ledge then ter[i] = 1 end
        if (x - 100) ^ 2 + (y - 40) ^ 2 < 5 then ter[i] = 3 end
    end end
    local G = SK.NewGrid(W, H, 0, 0, 0, hz, ter) G.tall = {}
    local s = SK.DefaultSettings() s.mountains = 0 s.chests = false s.villages = false s.wild = 0 s.victory = vic or "conquest"
    M = SK.SetupMatch(G, nil, {{name = "Eu", col = 1, team = 0, kind = "human", sid = "1"}, {name = "Ele", col = 2, team = 0, kind = "human", sid = "2"}}, s, 5)
    for _, F in ipairs(M.factions) do F.res = {wood = 9000, stone = 9000, iron = 9000, food = 9000} F.cap = 100 end
    for _, n in pairs(M.nodes) do M:RemoveNode(n) end
    M.ev = {}
end
function RUN(s, fn) for _ = 1, math.floor(s / SK.TICK) do M:Step(SK.TICK) if fn and fn() then return M.t end M.ev = {} end end
local function men(t, n, x, y) local l, ids = {}, {} for k = 1, n do local u = M:AddUnit(1, t, x + (k - 1) % 4, y + math.floor((k - 1) / 4)) l[k], ids[k] = u, u.id end return l, ids end
local function on(ship) return ship.cargo and #ship.cargo or 0 end
for ledge = 0, 2 do
    for _, from in ipairs({50, 20}) do
        NEW(ledge)
        local ship = M:AddUnit(1, "transport", 60.5, 12.5)
        local l, ids = men("swordsman", 14, from - ledge, 60)
        local pop = M.factions[1].pop
        M:Smart(1, ids, ship.x, ship.y, ship.id, false)
        local t0 = M.t
        local t = RUN(90, function() return on(ship) == 14 end)
        print(("barranco %d, tropa em x=%d: %d a bordo em %s s"):format(ledge, from, on(ship), t and math.floor(t - t0) or "-"))
        assert(on(ship) == 14 and ship.cargoPop == 14 and M.factions[1].pop == pop)
        -- mais um não cabe
        local x = M:AddUnit(1, "archer", 45, 60)
        local n, why = M:SendAboard(1, {x.id}, ship) assert(n == nil and why == "full")
        -- desembarca lá do outro lado, bem para dentro da terra e do lado da poça
        M:Smart(1, {ship.id}, 98, 44, nil, false)
        t0 = M.t
        t = RUN(150, function() for _, u in ipairs(l) do if not M.units[u.id] or (u.x - 98) ^ 2 + (u.y - 44) ^ 2 > 36 then return false end end return true end)
        print("   do outro lado, no lugar pedido, em", t and math.floor(t - t0) or "NUNCA", "s")
        assert(t and on(ship) == 0 and ship.cargoPop == 0)
    end
end
-- dois cavaleiros e a infantaria que couber enchem o porão; a tecla U solta ali mesmo; grupo grande: vai quem cabe
NEW(1)
local ship = M:AddUnit(1, "transport", 60.5, 40.5)
local a, ia = men("knight", 2, 40, 40) local b, ib = men("archer", 16, 40, 44)
for _, i in ipairs(ib) do ia[#ia + 1] = i end
local n, want = M:SendAboard(1, ia, ship)
print("cabem", n, "de", want)
RUN(60, function() return ship.cargoPop == 14 end) assert(ship.cargoPop == 14)
M:Give(ship, {t = "unload", x = ship.x, y = ship.y, here = true})
RUN(20) assert(on(ship) == 0) print("U soltou todo mundo") 
-- o navio é mandado para outro canto no meio do caminho: a tropa combina outra praia
NEW(0)
ship = M:AddUnit(1, "transport", 60.5, 10.5)
a, ia = men("archer", 5, 30, 40)
M:SendAboard(1, ia, ship) RUN(3) M:Give(ship, {t = "move", x = 60, y = 74}) 
local t = RUN(150, function() return on(ship) == 5 end) print("desviado, embarcam mesmo assim:", t and "sim" or "NÃO") assert(t)
-- o rei a bordo não perde a guerra; se o navio afunda, perde
NEW(0, "king")
local F = M.factions[1] local king = M.units[F.kingId]
assert(king)
ship = M:AddUnit(1, "transport", 60.5, 40.5)
M:SendAboard(1, {king.id}, ship)
RUN(120, function() return on(ship) == 1 end) assert(on(ship) == 1)
RUN(10) print("rei a bordo: reino", F.alive and "de pé" or "CAIU", M.over and "ACABOU" or "") assert(F.alive and not M.over)
M:KillUnit(ship, 2) RUN(3) print("navio afundou com o rei: reino", F.alive and "DE PÉ" or "caiu") assert(not F.alive)
-- obra não enxerga; chão nunca visto não aceita obra; torre pronta enxerga
NEW(0)
local vg = M:VGroup(M.factions[1])
local ek for _, b in pairs(M.blds) do if b.f == 2 and b.t == "keep" then ek = b end end
RUN(1)
local function seenN() local n = 0 for _ in pairs(M.seen[vg]) do n = n + 1 end return n end
local s0 = seenN()
print("colocar perto do inimigo:", M:PlaceBuilding(1, "tower", ek.x + 8, ek.y + 2, 0, {}))
assert(not M:CanPlace(1, "tower", ek.x + 8, ek.y + 2, 0))
local tw = M:AddBuilding(1, "tower", ek.x + 8, ek.y + 2, 0, false) RUN(2)
print("área vista antes e depois da obra:", s0, seenN()) assert(seenN() == s0)
tw.done = true tw.prog = 1 RUN(2) assert(seenN() > s0 + 50) print("torre pronta:", seenN())
-- limite de torres
local k for _, b in pairs(M.blds) do if b.f == 1 and b.t == "keep" then k = b end end
M.set.towers = 3 local ok, why, made = true, nil, 0
for dy = -9, 9 do for dx = -9, 9 do local b, w = M:PlaceBuilding(1, "tower", k.x + dx, k.y + dy, 0, {}) if b then made = made + 1 elseif w == "towers" then why = w end end end
print("limite 3: ergueu mais", made, why) assert(made == 2 and why == "towers")
M.set.towers = 0 assert(select(2, M:Towers(1)) == nil)
local a0 = os.clock() M.G.sea = nil M.G:Waters() print(("mares e praias: %.0f ms"):format((os.clock() - a0) * 1000))
print("faltas:", M.faults or 0)
""")
