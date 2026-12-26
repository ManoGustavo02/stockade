# Novidades da 1.4.0 sem o jogo: ponte, estrada, muralha com arqueiros, cavalo de Troia, mercado, envio de recursos,
# carroças, caravanas, pesca, galinheiro, canhão no navio, porão maior.      python t_140.py
import os
from lupa.luajit21 import LuaRuntime
import sim

L = LuaRuntime(unpack_returned_tuples=True)
for f in sim.CORE:
    with open(os.path.join(sim.GM, f), encoding="utf-8") as fh:
        L.execute(fh.read())
L.execute("""
function NEW(kinds, o)
    o = o or {}
    local W, H = 120, 80
    local hz, ter = {}, {}
    for y = 0, H - 1 do for x = 0, W - 1 do
        local i = y * W + x + 1
        hz[i], ter[i] = 0, 0
        if o.canal and x >= 55 and x < 65 then ter[i] = 3 hz[i] = -20 end
    end end
    local G = SK.NewGrid(W, H, 0, 0, 0, hz, ter) G.tall = {}
    local s = SK.DefaultSettings() s.mountains = 0 s.water = 0 s.chests = false s.villages = o.vilas or false s.wild = 0 s.caravans = o.caravanas or false s.fog = false
    local sl = {}
    for k, kind in ipairs(kinds) do sl[k] = {name = "R" .. k, col = k, team = o.times and o.times[k] or 0, kind = kind, ai = "normal", sid = tostring(k)} end
    M = SK.SetupMatch(G, {starts = {{20, 40}, {100, 40}, {20, 12}}, nodes = {{"tree", 1, 1}}}, sl, s, 5)
    M.strict = true
    for _, F in ipairs(M.factions) do F.res = {wood = 9000, stone = 9000, iron = 9000, food = 9000, gold = 0} F.cap = 100 end
    M.ev = {}
    SEEN = {}
end
function RUN(s, fn) for _ = 1, math.floor(s / SK.TICK) do M:Step(SK.TICK) for _, e in ipairs(M.ev) do SEEN[e[1]] = (SEEN[e[1]] or 0) + 1 end M.ev = {} if fn and fn() then return M.t end end end
function MEN(f, t, n, x, y) local l, ids = {}, {} for k = 1, n do local u = M:AddUnit(f, t, x + (k - 1) % 4, y + math.floor((k - 1) / 4)) l[k], ids[k] = u, u.id end return l, ids end
function IDLE(f) for _, u in pairs(M.units) do if u.f == f then u.halt = true end end end
""")

T = {}
T["ponte"] = """
NEW({"human", "human"}, {canal = true})
local w, ids = MEN(1, "peasant", 5, 48, 38)
local n, placed, short, want = M:PlaceWall(1, "bridge", 50, 40, 70, 40, ids)
print("peças", n, "de", want) assert(n == 30)
local t = RUN(240, function() for _, b in ipairs(placed) do if not b.done then return false end end return true end)
print("ponte de 10 casas pronta em", t and math.floor(t) or "NUNCA", "s") assert(t)
local i = M.G:Idx(60, 40) assert(M.G.ter[i] == 2 and M.G.under[i][1] == 3)
print("altura no meio", M.G.hz[i], "na ponta", M.G.hz[M.G:Idx(55, 40)], "| na borda", M.G:Height(60.5, 39.02))
local s, sid = MEN(1, "swordsman", 6, 45, 38) M:Order(1, sid, {t = "move", x = 72, y = 40})
t = RUN(60, function() for _, u in ipairs(s) do if u.x < 66 then return false end end return true end) print("tropa atravessou:", t and "sim" or "NÃO") assert(t)
-- muralha em cima da ponte
local k = M:PlaceWall(1, "wall", 60, 39, 60, 41, ids) print("muralha na ponte:", k) assert(k == 3)
local wl t = RUN(90, function() wl = 0 for _, b in pairs(M.blds) do if b.t == "wall" and b.done then wl = wl + 1 end end return wl == 3 end) assert(t)
-- derruba o pedaço de baixo: muralha cai junto, quem está em cima se molha
local v = M:AddUnit(1, "archer", 58.5, 40.5) local hp = v.hp
local b = M.blds[M.G.lay[M.G:Idx(58, 40)]] M:DestroyBuilding(b, 2) RUN(1)
print("caiu na água e foi para", v.x, v.y, "vida", v.hp, "de", hp) assert(M.G.ter[M.G:Idx(58, 40)] == 3 and v.hp < hp)
b = M.blds[M.G.lay[i]] M:DestroyBuilding(b, 2) assert(M.G.occ[i] == 0) print("muralha de cima caiu junto")
-- navio não atravessa
local ship = M:AddUnit(1, "warship", 60.5, 20.5) M:Order(1, {ship.id}, {t = "move", x = 60.5, y = 60.5}) RUN(30) print("navio parou em y =", math.floor(ship.y)) assert(ship.y < 40)
"""
T["estrada"] = """
NEW({"human", "human"})
local w, ids = MEN(1, "peasant", 4, 26, 50)
local n, placed = M:PlaceWall(1, "road", 26, 52, 80, 52, ids) print("casas de estrada", n) assert(n == 110)
local t = RUN(400, function() local c = 0 for _ in pairs(M.G.road) do c = c + 1 end return c >= 110 end) print("estrada pronta em", t and math.floor(t) or "NUNCA") assert(t)
local a = M:AddUnit(1, "swordsman", 27, 53) local b = M:AddUnit(1, "swordsman", 27, 66)
M:Order(1, {a.id}, {t = "move", x = 79, y = 53}) M:Order(1, {b.id}, {t = "move", x = 79, y = 66}) local t0 = M.t local ta, tb
RUN(80, function() if not ta and a.x > 78 then ta = M.t - t0 end if not tb and b.x > 78 then tb = M.t - t0 end return ta and tb end)
print(("pela estrada %.0f s, pela terra %.0f s"):format(ta, tb)) assert(ta < tb * 0.76)
-- quem sai um pouco de lado procura a estrada
local c = M:AddUnit(1, "swordsman", 27, 57) M:Order(1, {c.id}, {t = "move", x = 79, y = 57}) local on, all = 0, 0 t0 = M.t
RUN(60, function() all = all + 1 if M.G.road[M.G:Idx(math.floor(c.x), math.floor(c.y))] then on = on + 1 end return c.x > 78 end)
print(("5 casas ao lado: %d%% do caminho na estrada"):format(on / all * 100)) assert(on / all > 0.5)
-- casa por cima da estrada: some a estrada
M:AddBuilding(1, "house", 40, 51, 0, true) assert(not M.G.road[M.G:Idx(40, 52)])
"""
T["muralha"] = """
NEW({"human", "human"})
for x = 40, 47 do M:AddBuilding(1, "wall", x, 30, 0, true) end
local wall = M.blds[M.G.occ[M.G:Idx(43, 30)]]
local a, ids = MEN(1, "archer", 5, 41, 35) local s, sid = MEN(1, "swordsman", 1, 44, 36) ids[6] = sid[1]
M:Smart(1, ids, 43, 30, wall.id, false)
local t = RUN(30, function() for _, u in ipairs(a) do if not u.wall then return false end end return true end) print("5 arqueiros na muralha:", t and "sim" or "NÃO") assert(t and not s[1].wall)
local seen = {} for _, u in ipairs(a) do assert(not seen[u.wall]) seen[u.wall] = true end
RUN(5) for _, u in ipairs(a) do assert(u.wall and math.abs(u.y - 30.5) < 0.01) end
-- inimigo a pé não alcança, e apanha
local e = MEN(2, "swordsman", 4, 42, 22) local hp = 0 for _, u in ipairs(a) do hp = hp + u.hp end
M:Order(2, {e[1].id, e[2].id, e[3].id, e[4].id}, {t = "amove", x = 44, y = 28}) RUN(40)
local hp2, vivos = 0, 0 for _, u in ipairs(a) do hp2 = hp2 + math.max(0, u.hp) end for _, u in ipairs(e) do if M.units[u.id] then vivos = vivos + 1 end end
print("arqueiros perderam", hp - hp2, "de vida; atacantes vivos", vivos) assert(hp2 == hp and vivos == 0)
for _, u in ipairs(a) do assert(u.wall) end
-- ordem de andar faz descer pelo lado de dentro
M:Order(1, {a[1].id}, {t = "move", x = 42, y = 40}) RUN(12) print("desceu:", not a[1].wall, math.floor(a[1].x), math.floor(a[1].y)) assert(not a[1].wall and a[1].y > 38)
-- muralha derrubada: cai junto
local id = a[2].wall local h = a[2].hp M:DestroyBuilding(M.blds[id], 2) assert(not a[2].wall and a[2].hp < h) RUN(2)
"""
T["cavalo"] = """
NEW({"human", "human"})
-- muralha fechada em volta do castelo 2, com um portão
local k for _, b in pairs(M.blds) do if b.f == 2 and b.t == "keep" then k = b end end
for x = k.x - 6, k.x + 11 do for y = k.y - 6, k.y + 11 do if (x == k.x - 6 or x == k.x + 11 or y == k.y - 6 or y == k.y + 11) and M.G.occ[M.G:Idx(x, y)] == 0 and not (x == k.x - 6 and y >= k.y and y <= k.y + 2) then M:AddBuilding(2, "wall", x, y, 0, true) end end end
local gw, gh = SK.Footprint("sgate", 1) local g = M:AddBuilding(2, "sgate", k.x - 6, k.y, 1, true)
local gd = MEN(2, "swordsman", 4, k.x + 1, k.y + 8)
local h = M:AddUnit(1, "trojan", 60, 40) local s, ids = MEN(1, "swordsman", 8, 55, 38) local kn = M:AddUnit(1, "knight", 55, 44) ids[9] = kn.id
local n, want = M:SendAboard(1, ids, h) print("entram", n, "de", want) assert(n == 8 and want == 8)
assert(RUN(30, function() return h.cargo and #h.cargo == 8 end))
M:Order(1, {h.id}, {t = "move", x = k.x - 2, y = k.y + 2}) local hp = h.hp
local t = RUN(120, function() return h.x > k.x - 4 end) print("cavalo passou pelo portão:", t and "sim" or "NÃO", "vida", h.hp, "de", hp) assert(t and h.hp == hp)
RUN(3) M:Give(h, {t = "unload", here = true}) RUN(1) print("do lado de dentro:", h.cargo and #h.cargo, "sobraram dentro do cavalo") assert(#h.cargo == 0)
RUN(20) local v = 0 for _, u in ipairs(gd) do if M.units[u.id] then v = v + 1 end end print("guardas vivos", v)
-- quebrado com gente dentro: metade sai
local h2 = M:AddUnit(1, "trojan", 40, 60) local s2, i2 = MEN(1, "spearman", 6, 38, 58) M:SendAboard(1, i2, h2) assert(RUN(20, function() return h2.cargo and #h2.cargo == 6 end))
local pop = M.factions[1].pop M:KillUnit(h2, 2) v = 0 for _, u in ipairs(s2) do if M.units[u.id] then v = v + 1 end end print("saíram vivos", v, "população", pop, "->", M.factions[1].pop) assert(v == 3 and M.factions[1].pop == pop - 3 - 3)
-- portão trancado não abre
g.mode = "locked" local h3 = M:AddUnit(1, "trojan", 60, 40) M:Order(1, {h3.id}, {t = "move", x = k.x - 2, y = k.y + 2}) RUN(60) assert(h3.x < k.x - 5) print("trancado: ficou do lado de fora")
"""
T["comercio"] = """
NEW({"human", "human", "ai"})
print("sem mercado:", M:Deal(1, "wood", false, 1))
local m1 = M:AddBuilding(1, "market", 30, 40, 0, true) local m2 = M:AddBuilding(2, "market", 84, 40, 0, true)
local g = M:Deal(1, "wood", false, 3) print("vendeu 300 de madeira por", g) assert(g and M.factions[1].res.gold == g and M.factions[1].res.wood == 8700)
local c = M:Deal(1, "iron", true, 1) print("comprou 100 de ferro por", c, "sobrou", M.factions[1].res.gold)
assert(not M:Deal(1, "iron", true, 1)) RUN(300) print("preço da madeira voltando:", M.prices.wood)
print("envio:", M:Tribute(1, 2, "food", 500)) assert(M.factions[2].res.food >= 9500 and SEEN)
print("mais do que tem:", M:Tribute(1, 2, "gold", 99999)) assert(not M:Tribute(1, 1, "food", 5))
-- pagar o reino do computador para ser deixado em paz
M:Tribute(1, 3, "food", 600) print("paz comprada:", M:PaidOff(M.factions[3], 1)) assert(M:PaidOff(M.factions[3], 1))
-- carroça com o mercado do outro (inimigo não é escolhido sozinho; mandada, vai)
IDLE(2) local cart = M:AddUnit(1, "cart", 35, 46) RUN(5) assert(#cart.ord == 0)
local g1, g2 = M.factions[1].res.gold, M.factions[2].res.gold
M:Smart(1, {cart.id}, m2.x, m2.y, m2.id, false)
local t0 = M.t local t = RUN(200, function() return M.factions[1].stats.trips == 1 end)
print(("viagem de %d casas: %d s, +%d para nós, +%d para o outro"):format(m2.x - m1.x, t and t - t0 or -1, M.factions[1].res.gold - g1, M.factions[2].res.gold - g2)) assert(t and M.factions[2].res.gold > g2)
RUN(20) assert(#cart.ord == 1)
local a = MEN(2, "swordsman", 2, cart.x + 1, cart.y) M:Order(2, {a[1].id, a[2].id}, {t = "attack", id = cart.id}) g2 = M.factions[2].res.gold
assert(RUN(60, function() return not M.units[cart.id] end)) print("carroça assaltada: +", M.factions[2].res.gold - g2, "de ouro") assert(M.factions[2].stats.raided == 1)
"""
T["caravana"] = """
NEW({"human", "human"}, {caravanas = true, vilas = true}) M.mainCount = 9600
IDLE(1) IDLE(2)
local t = RUN(420, function() return M.caravans and #M.caravans > 0 end) assert(t)
local c = M.units[M.caravans[1]] print("caravana saiu em", math.floor(t), "de", math.floor(c.x), math.floor(c.y), "para", math.floor(c.ord[1].x), math.floor(c.ord[1].y))
-- soldado parado perto não ataca sozinho
local s = MEN(1, "swordsman", 5, math.max(2, c.x - 2), math.max(2, c.y - 2)) RUN(5) for _, u in ipairs(s) do assert(#u.ord == 0 or u.ord[1].t ~= "attack" or not M.units[u.ord[1].id] or not M.units[u.ord[1].id].quiet) end
local ids = {} for k, u in ipairs(s) do ids[k] = u.id end
local g = M.factions[1].res.gold M:Order(1, ids, {t = "attack", id = c.id})
t = RUN(60, function() return not M.units[c.id] end) print("assalto:", t and "caiu" or "ESCAPOU", "ouro +", M.factions[1].res.gold - g) assert(t and M.factions[1].res.gold > g + 30)
-- a próxima, deixada em paz, chega e some
local id t = RUN(400, function() id = M.caravans[1] return id and id ~= c.id and M.units[id] end) assert(t)
t = RUN(300, function() return not M.units[id] end) assert(t) RUN(12) local n = 0 for _, u in pairs(M.units) do if u.f == 0 and u.ord[1] and u.ord[1].t == "escort" and not M.units[u.ord[1].id] then n = n + 1 end end
print("a outra chegou; escoltas perdidas pelo campo:", n) assert(n == 0)
"""
T["pesca"] = """
NEW({"human", "human"}, {canal = true})
M.factions[1].res.food = 0 M.factions[2].res.food = 0
local ok, why = M:CanPlace(1, "fishery", 40, 40, 0) print("longe da água:", ok, why) assert(why == "shore")
local b = M:PlaceBuilding(1, "fishery", 52, 40, 0, {}) assert(b) b.done, b.prog = true, 1
local w, ids = MEN(1, "peasant", 4, 48, 40) M:Smart(1, ids, 53, 41, b.id, false) RUN(6)
print("pescando:", (M:FarmHands(b)), "de", M:FarmRoom(b)) assert(M:FarmHands(b) == 3)
local f = M:AddBuilding(2, "farm", 90, 56, 0, true) M:AddBuilding(2, "mill", 86, 56, 0, true) local p = M:AddUnit(2, "peasant", 91, 57) M:Give(p, {t = "farm", id = f.id})
local a0, b0 = M.factions[1].res.food, M.factions[2].res.food RUN(240)
local fish, farm = (M.factions[1].res.food - a0) / 3 / 4, (M.factions[2].res.food - b0) / 4
print(("por pessoa, por minuto: peixe %.1f, lavoura com moinho %.1f"):format(fish, farm)) assert(fish > farm * 1.0 and fish < farm * 1.6)
print("galinheiro longe da lavoura:", M:CanPlace(2, "coop", 70, 20, 0))
local c = M:PlaceBuilding(2, "coop", 90 + f.w, 57, 0, {}) assert(c) c.done, c.prog = true, 1 M:Give(p, {t = "stop"}) p.ord = {} M:ReleaseFarm(p)
b0 = M.factions[2].res.food RUN(121) print("galinheiro rende por minuto:", (M.factions[2].res.food - b0) / 2) assert(M.factions[2].res.food > b0)
assert(not M:CanPlace(2, "coop", 90, 56 + f.h, 0)) print("um por lavoura: sim")
"""
T["navios"] = """
NEW({"human", "human"}, {canal = true})
local ship = M:AddUnit(1, "transport", 60.5, 40.5) print("porão", M:CargoRoom(ship)) M:ApplyTech(M.factions[1], "holds") print("com a melhoria", M:CargoRoom(ship)) assert(M:CargoRoom(ship) == 22)
local s, ids = MEN(1, "swordsman", 24, 44, 38) local n, want = M:SendAboard(1, ids, ship) assert(n == 22 and want == 24)
local t = RUN(80, function() return ship.cargo and #ship.cargo == 22 end) print("22 a bordo em", t and math.floor(t)) assert(t)
local w = M:AddUnit(1, "warship", 60.5, 60.5) local e = M:AddBuilding(2, "tower", 68, 60, 0, true) e.def = setmetatable({shoot = false}, {__index = e.def}) M:Order(1, {w.id}, {t = "attack", id = e.id})
local h = e.hp RUN(30) local d1 = h - e.hp M:ApplyTech(M.factions[1], "shipguns") h = e.hp RUN(30) print(("na torre, em 30 s: flechas %d, canhão %d"):format(d1, h - e.hp)) assert(h - e.hp > d1 * 5)
-- aríete num portão
local r = M:AddUnit(1, "ram", 80, 30) local g = M:AddBuilding(2, "sgate", 84, 30, 0, true) h = g.hp M:Order(1, {r.id}, {t = "attack", id = g.id}) RUN(30) print("aríete tira", h - g.hp, "de", h, "do portão de pedra em 30 s")
"""
import sys
want = [a for a in sys.argv[1:] if a in T] or list(T)
bad = 0
for k in want:
    print("== " + k)
    try: L.execute(T[k])
    except Exception as e: bad += 1; print("FALHOU:", str(e)[:400])
print("tudo certo" if not bad else "%d teste(s) falharam" % bad)
