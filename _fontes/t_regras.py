# Regras novas, sem o jogo: mudas e veios, lenhador que não fica batendo no ar, obra sem parar, fila de
# obras, escudo e área explorada.   python t_regras.py
import os
from lupa.luajit21 import LuaRuntime
import sim

L = LuaRuntime(unpack_returned_tuples=True)
for f in sim.CORE:
    with open(os.path.join(sim.GM, f), encoding="utf-8") as fh:
        L.execute(fh.read())
L.execute(sim.FIELD)
L.execute("""
local A = SK.ANIM
function NEW(seed)
    G0 = SimField(96, 80, seed or 3)
    local s = SK.DefaultSettings() s.mountains = 0 s.startRes = "high" s.chests = false
    M = SK.SetupMatch(G0, nil, {{name = "Eu", col = 1, team = 0, kind = "human", sid = "1"}, {name = "Ele", col = 2, team = 0, kind = "human", sid = "2"}}, s, 5)
    for _, F in ipairs(M.factions) do F.res = {wood = 9000, stone = 9000, iron = 9000, food = 9000} F.cap = 100 end
    M.ev = {}
    return M
end
function RUN(s, fn) for _ = 1, math.floor(s / SK.TICK) do M:Step(SK.TICK) if fn then fn() end M.ev = {} end end
local function mine(f, t) local l = {} for _, u in pairs(M.units) do if u.f == f and (not t or u.t == t) then l[#l + 1] = u end end table.sort(l, function(a, b) return a.id < b.id end) return l end
local function keep(f) for _, b in pairs(M.blds) do if b.f == f and b.t == "keep" then return b end end end
local function free(t, f, near)
    local k = keep(f)
    for r = 4, 24 do for dy = -r, r do for dx = -r, r do
        local x, y = k.x + dx, k.y + dy
        if math.max(math.abs(dx), math.abs(dy)) == r and M:CanPlace(f, t, x, y, 0) then return x, y end
    end end end
end
-- 1) acaba a madeira à vista: ninguém fica batendo no ar
NEW()
local P = mine(1, "peasant")
local ts = {} for _, n in pairs(M.nodes) do if n.t == "tree" then ts[#ts + 1] = n end end
local k = keep(1) table.sort(ts, function(a, b) return (a.x - k.x) ^ 2 + (a.y - k.y) ^ 2 < (b.x - k.x) ^ 2 + (b.y - k.y) ^ 2 end)
for q = 3, #ts do M:RemoveNode(ts[q]) end
for q = 1, 2 do ts[q].amt = 12 end
for _, u in ipairs(P) do M:Give(u, {t = "gather", id = ts[1].id}) end
local air = 0
RUN(120, function() for _, u in ipairs(P) do if u.anim == A.chop then local ok for _, n in pairs(M.nodes) do if n.t == "tree" and (n.x + 0.5 - u.x) ^ 2 + (n.y + 0.5 - u.y) ^ 2 < 4 then ok = true end end if not ok then air = air + 1 end end end end)
print("batidas no ar:", air, "| depois de acabar:", P[1].anim == A.idle and "parado" or P[1].anim)
assert(air <= #P * 3)     -- só o instante em que a árvore cai
-- uma árvore fechada no meio de outras coisas, que ninguém alcança
NEW()
P = mine(1, "peasant") k = keep(1)
for _, n in pairs(M.nodes) do if n.t == "tree" then M:RemoveNode(n) end end
local cx, cy = k.x + 12, k.y + 3
local far
for dy = -2, 2 do for dx = -2, 2 do local i = M.G:Idx(cx + dx, cy + dy) if M.G.occ[i] == 0 then if dx == 0 and dy == 0 then far = M:AddNode("tree", cx, cy) elseif math.max(math.abs(dx), math.abs(dy)) == 2 then M:AddNode("stone", cx + dx, cy + dy) end end end end
assert(far)
M:Give(P[1], {t = "gather", id = far.id})
local bad = 0
RUN(40, function() if P[1].anim == A.chop then bad = bad + 1 end end)
print("árvore fechada: batidas", bad, "ordens", #P[1].ord)
assert(bad == 0)
-- 2) a casa de lenhador planta, cresce, e quem esperava volta a cortar
NEW()
P = mine(1, "peasant")
for _, n in pairs(M.nodes) do if n.t == "tree" then M:RemoveNode(n) end end
local x, y = free("lumbercamp", 1) local camp = M:AddBuilding(1, "lumbercamp", x, y, 0, true)
x, y = free("minecamp", 1) local mina = M:AddBuilding(1, "minecamp", x, y, 0, true)
local t1 = M:AddNode("tree", camp.x - 3, camp.y - 3) or M:AddNode("tree", camp.x + 5, camp.y + 5)
t1.amt = 3
M:Give(P[1], {t = "gather", id = t1.id})
local w0 = M.factions[1].stats.gathered.wood
local most, waited = 0, false
RUN(420, function() local n = 0 for _, s in pairs(M.sprouts or {}) do n = n + 1 end most = math.max(most, n) if P[1].ord[1] and P[1].ord[1].t == "gather" and P[1].anim == A.idle then waited = true end end)
local cnt = {} for _, n in pairs(M.born) do cnt[n.t] = (cnt[n.t] or 0) + 1 end
print(("em 7 min: %d árvores, %d pedras, %d ferros plantados de pé; esperou a muda: %s; madeira colhida %d"):format(cnt.tree or 0, cnt.stone or 0, cnt.iron or 0, tostring(waited), M.factions[1].stats.gathered.wood - w0))
assert((cnt.tree or 0) >= 4 and (cnt.tree or 0) <= 8 and (cnt.stone or 0) + (cnt.iron or 0) <= 5 and waited and M.factions[1].stats.gathered.wood - w0 > 60)
for _, n in pairs(M.born) do for _, b in pairs(M.blds) do assert(not (n.x >= b.x - 1 and n.x <= b.x + b.w and n.y >= b.y - 1 and n.y <= b.y + b.h), "muda colada na parede") end end
-- 3) obra: cada um no seu lugar e sem parar; a segunda espera a vez
NEW()
P = mine(1, "peasant")
local ids = {} for _, u in ipairs(P) do ids[#ids + 1] = u.id end
x, y = free("barracks", 1) local b1 = M:PlaceBuilding(1, "barracks", x, y, 1, ids, false)
RUN(2)
x, y = free("house", 1) local b2 = M:PlaceBuilding(1, "house", x, y, 3, ids, false)
assert(b1 and b2)
local work, idle, same, moved, first = 0, 0, 0, {}, nil
RUN(60, function()
    if not b1.done then
        for a, u in ipairs(P) do
            -- conta depois que a pessoa chegou e bateu o primeiro prego
            if u.anim == A.build then work = work + 1 u.came = true elseif u.came then idle = idle + 1 end
            local c = math.floor(u.x) .. ":" .. math.floor(u.y) moved[u.id] = moved[u.id] or {} moved[u.id][c] = true
            for q = a + 1, #P do if (P[q].x - u.x) ^ 2 + (P[q].y - u.y) ^ 2 < 0.2 then same = same + 1 end end
        end
        assert(b2.prog == 0, "a segunda começou antes")
    end
    if b1.done and not first then first = M.t end
end)
local places = 0 for _ in pairs(moved[P[1].id]) do places = places + 1 end
print(("obra: %d%% do tempo martelando, %d instantes um em cima do outro, %d lugares por onde passou; quartel pronto aos %.0f s, casa pronta: %s"):format(work / (work + idle) * 100, same, places, first or -1, tostring(b2.done)))
assert(work / (work + idle) > 0.8 and same < 30 and b1.done and b2.done)
-- 4) escudo
NEW()
local function duel(tech, dt)
    local hits, saved, hurt = 0, 0, 0
    M.factions[1].mods.guard = tech and 1 or 0
    for k = 1, 60 do
        local a, d = M:AddUnit(2, dt or "swordsman", 48, 20), M:AddUnit(1, "swordsman", 49, 20)
        d.yaw = math.pi d.hp, d.maxhp = 9999, 9999
        local h0 = d.hp
        for q = 1, 10 do M.t = M.t + 2 local h = d.hp M:Hurt(d, 10, "m", 2, a) hits = hits + 1 if d.hp == h then saved = saved + 1 end end
        M:KillUnit(a) M:KillUnit(d)
    end
    return saved / hits
end
print(("golpes aparados: sem treino %.0f%%, com treino %.0f%%"):format(duel(false) * 100, duel(true) * 100))
assert(duel(false) == 0 and math.abs(duel(true) - SK.GUARD.m) < 0.1)
local a, d = M:AddUnit(2, "swordsman", 48, 20), M:AddUnit(1, "swordsman", 49, 20) d.yaw = 0 d.hp, d.maxhp = 9999, 9999
for q = 1, 40 do M.t = M.t + 2 local h = d.hp M:Hurt(d, 10, "m", 2, a) assert(d.hp < h, "aparou pelas costas") end
-- 5) terreno explorado continua aberto
NEW()
local u = mine(1, "peasant")[1] k = keep(1)
local ex, ey = 48, 40 local i = M.G:Idx(ex, ey)
local ux, uy = u.x, u.y u.x, u.y = ex + 0.5, ey + 0.5 RUN(1) assert(M:Visible(1, ex, ey)) u.ord = {} u.x, u.y = ux, uy RUN(2)
assert(M:Visible(1, ex, ey), "fechou") M.set.refog = true assert(not M:Visible(1, ex, ey), "devia fechar com a regra")
print("explorado: ok")
""")
print("regras ok")
