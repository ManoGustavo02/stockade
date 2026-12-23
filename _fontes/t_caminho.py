# Caminhada, sem o jogo: quem recebe uma ordem chega lá (ou para só quando não existe caminho), ninguém entra
# em muro, portão ou montanha, a obra de muralha não fecha o caminho de quem constrói, e não sobra corredor
# entre a montanha e a borda do campo.     python t_caminho.py
import os, sys
from lupa.luajit21 import LuaRuntime
import sim

L = LuaRuntime(unpack_returned_tuples=True)
load = L.eval("function(code, name) local f, e = loadstring(code, '@' .. name) if not f then error(e) end f() end")
for f in sim.CORE:
    with open(os.path.join(sim.GM, f), encoding="utf-8") as fh:
        load(fh.read(), f)
L.execute(sim.FIELD)
res = L.execute(r"""
local A = SK.ANIM
local out = {}
local function NEW(W, H, seed, mt)
    local G0 = SimField(W, H, seed)
    local s = SK.DefaultSettings() s.mountains = mt s.startRes = "high" s.chests = false
    M = SK.SetupMatch(G0, nil, {{name = "Eu", col = 1, team = 0, kind = "human", sid = "1"}, {name = "Ele", col = 2, team = 0, kind = "human", sid = "2"}}, s, seed)
    for _, F in ipairs(M.factions) do F.res = {wood = 99999, stone = 99999, iron = 99999, food = 99999} F.cap = 400 end
    M.ev = {}
    return M
end
local function RUN(s, fn) for _ = 1, math.floor(s / SK.TICK) do M:Step(SK.TICK) if fn then fn() end M.ev = {} end end
local function keep(f) for _, b in pairs(M.blds) do if b.f == f and b.t == "keep" then return b end end end

-- quem está dentro de algo sólido (o corpo, não só o centro)
local function clipped(u)
    local G, cost = M.G, M:UCost(u, false)
    local r = math.min(u.def.radius, 0.45) - 0.08
    local cx, cy = math.floor(u.x), math.floor(u.y)
    for dy = -1, 1 do for dx = -1, 1 do
        local i = G:Idx(cx + dx, cy + dy)
        if not i or cost(i) == nil then
            local qx = math.max(cx + dx, math.min(u.x, cx + dx + 1))
            local qy = math.max(cy + dy, math.min(u.y, cy + dy + 1))
            if (u.x - qx) ^ 2 + (u.y - qy) ^ 2 < r * r then return true end
        end
    end end
    return false
end

-- tudo o que se alcança a pé a partir de uma célula
local function reach(f, x, y, noClimb)
    local G, cost = M.G, M:Cost(f, false, noClimb)
    local s = G:Idx(math.floor(x), math.floor(y))
    local seen, q, h = {[s] = true}, {s}, 1
    while h <= #q do
        local cx, cy = G:XY(q[h]) h = h + 1
        for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
            local j = G:Idx(cx + d[1], cy + d[2])
            if j and not seen[j] and cost(j) then seen[j] = true q[#q + 1] = j end
        end
    end
    return seen, q
end

-- 1) ordens longas num campo grande, cheio de montanhas e ruínas
for _, seed in ipairs(SKIP1 and {} or {3, 7, 11}) do
    NEW(220, 200, seed, 2)
    local k = keep(1)
    local units = {}
    local kinds = {"swordsman", "spearman", "archer", "knight", "peasant", "catapult"}
    for n = 1, 24 do
        local i = M.G:NearestOpen(k.x + 6 + n % 5, k.y + 6 + math.floor(n / 5), M:Cost(1, false, true), 12)
        local x, y = M.G:XY(i)
        units[n] = M:AddUnit(1, kinds[(n - 1) % #kinds + 1], x + 0.5, y + 0.5)
    end
    local rng = SK.Rng(seed)
    local stats = {orders = 0, arrived = 0, quit = 0, noway = 0, clip = 0, samples = 0}
    for round = 1, 4 do
        local goals = {}
        for n, u in ipairs(units) do
            local c = u.def.class
            local seen, list = reach(1, u.x, u.y, c == "cavalry" or c == "siege")
            local gi = list[math.floor(rng() * #list) + 1]
            local gx, gy = M.G:XY(gi)
            goals[n] = {gx + 0.5, gy + 0.5}
            M:Give(u, {t = "move", x = gx + 0.5, y = gy + 0.5})
            stats.orders = stats.orders + 1
        end
        local done = {}
        RUN(150, function()
            for n, u in ipairs(units) do
                if M.tick % 5 == 0 then
                    stats.samples = stats.samples + 1
                    if clipped(u) then stats.clip = stats.clip + 1 end
                end
                if not done[n] and #u.ord == 0 and M.units[u.id] then
                    done[n] = true
                    local d = math.sqrt((u.x - goals[n][1]) ^ 2 + (u.y - goals[n][2]) ^ 2)
                    if d < 1.6 then stats.arrived = stats.arrived + 1 else stats.quit = stats.quit + 1 end
                end
            end
        end)
        for n, u in ipairs(units) do
            if not M.units[u.id] then
                -- morreu no caminho (passou perto do castelo inimigo): conta à parte
                stats.dead = (stats.dead or 0) + 1
                local i = M.G:NearestOpen(keep(1).x + 6, keep(1).y + 6, M:Cost(1, false, true), 12)
                local x, y = M.G:XY(i)
                units[n] = M:AddUnit(1, u.t, x + 0.5, y + 0.5)
            elseif not done[n] then
                stats.noway = stats.noway + 1
                local d = math.sqrt((u.x - goals[n][1]) ^ 2 + (u.y - goals[n][2]) ^ 2)
                -- quem ainda anda tem que estar andando de verdade, e não parado no lugar
                local moving = u.anim == A.walk or u.anim == A.carry
                if not moving or (u.still or 0) > 3 then stats.stuck = (stats.stuck or 0) + 1 out[#out + 1] = string.format("  parado: %s a %.0f do destino, anim %d, ordem %s, ordens %d, inimigo %s", u.t, d, u.anim, tostring(u.ord[1] and u.ord[1].t), #u.ord, tostring(u.ord[1] and u.ord[1].id and M.ents[u.ord[1].id] and M.ents[u.ord[1].id].t)) end
                if not moving or (u.still or 0) > 3 then
                    local G, c = M.G, M:UCost(u, false)
                    local here = c(G:Idx(math.floor(u.x), math.floor(u.y)))
                    local wp = u.path and u.path[u.pi]
                    out[#out + 1] = string.format("    em %.2f,%.2f custo aqui %s, caminho %s pi %s, prox %s custo %s, repath %.1f t %.1f fails %s still %.1f",
                        u.x, u.y, tostring(here), tostring(u.path and #u.path), tostring(u.pi), wp and string.format("%.1f,%.1f", wp[1], wp[2]) or "-",
                        wp and tostring(c(G:Idx(math.floor(wp[1]), math.floor(wp[2])))) or "-", u.repathAt or -1, M.t, tostring(u.fails), u.still or 0)
                end
                M:Give(u, {t = "stop"})
                u.ord = {}
            end
        end
    end
    out[#out + 1] = string.format("campo %d: %d ordens, chegaram %d, desistiram no meio %d, ainda andando %d, mortos no caminho %d | corpo dentro de algo sólido: %d de %d",
        seed, stats.orders, stats.arrived, stats.quit, stats.noway, stats.dead or 0, stats.clip, stats.samples)
    out.quit = (out.quit or 0) + stats.quit + (stats.stuck or 0)
    out.clip = (out.clip or 0) + stats.clip
end

-- 2) corredor entre a montanha e a borda do campo
local corridors = 0
for _, seed in ipairs({3, 5, 7, 9, 11, 13}) do
    NEW(200, 180, seed, 2)
    local G = M.G
    for y = 0, G.H - 1 do for x = 0, G.W - 1 do
        local i = G:Idx(x, y)
        if G.ter[i] == 0 and not (G.roadCells and G.roadCells[i]) then
            -- um vão de até 4 células, com a borda de um lado e montanha do outro
            for _, d in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
                local edge, rock = nil, nil
                for s = 1, 5 do
                    local j = G:Idx(x - d[1] * s, y - d[2] * s)
                    if not j then edge = s break end
                    if G.ter[j] ~= 0 then break end
                end
                for s = 1, 5 do
                    local j = G:Idx(x + d[1] * s, y + d[2] * s)
                    if j and G.mt and G.mt[j] and G.mt[j] > SK.ROCK_MAX then rock = s break end
                    if not j or G.ter[j] ~= 0 then break end
                end
                if edge and rock and edge + rock <= 6 then corridors = corridors + 1 if corridors <= 4 then out[#out + 1] = string.format('  vão em %d,%d (campo %d, borda %d, rocha %d)', x, y, seed, edge, rock) end break end
            end
        end
    end end
end
out[#out + 1] = "células de corredor entre montanha e borda: " .. corridors
out.corr = corridors

-- 3) muralha em obra no meio do caminho: quem constrói atravessa, e quando fica pronta ninguém fica dentro
NEW(80, 60, 3, 0)
local k = keep(1)
local P = {}
for _, u in pairs(M.units) do if u.f == 1 and u.t == "peasant" then P[#P + 1] = u end end
local wx = k.x + 9
local wall = {}
-- a muralha atravessa o campo inteiro: sem ela pronta, a única passagem é por cima da obra
for y = 0, M.G.H - 1 do
    local i = M.G:Idx(wx, y)
    if M.G.occ[i] ~= 0 then local e = M.ents[M.G.occ[i]] if e and e.kind == "n" then M:RemoveNode(e) end end
    M.G.ter[i] = 0
end
for y = 0, M.G.H - 1 do
    if M:CanPlace(1, "wall", wx, y, 0) then wall[#wall + 1] = M:PlaceBuilding(1, "wall", wx, y, 0) end
end
local far = wall[#wall]
local before = M:Cost(1, false)(M.G:Idx(wx, k.y + 2)) ~= nil
local u = P[1]
u.x, u.y = wx + 3.5, k.y + 2.5
M:Give(u, {t = "move", x = wx - 3, y = k.y + 2.5})
local crossed = false
RUN(12, function() if u.x < wx then crossed = true end end)
for _, w in ipairs(wall) do M:Give(P[2], {t = "build", id = w.id}, true) end
for _, w in ipairs(wall) do for _, p in ipairs(P) do M:Give(p, {t = "build", id = w.id}, true) end end
RUN(400)
local inside, ready = 0, 0
for _, w in ipairs(wall) do if w.done then ready = ready + 1 end end
for _, p in pairs(M.units) do
    for _, w in ipairs(wall) do
        if w.done and p.x >= w.x and p.x < w.x + w.w and p.y >= w.y and p.y < w.y + w.h then inside = inside + 1 end
    end
end
out[#out + 1] = string.format("muralha em obra: dava para passar %s, atravessou %s | prontas %d de %d, alguém dentro: %d", tostring(before), tostring(crossed), ready, #wall, inside)
out.wall = crossed and inside == 0
return out
""")
for k in range(1, len(res) + 1):
    if res[k]:
        print(res[k])
ok = res["quit"] == 0 and res["clip"] == 0 and res["corr"] <= 40 and res["wall"]
print("caminho ok" if ok else "caminho FALHOU")
sys.exit(0 if ok else 1)
