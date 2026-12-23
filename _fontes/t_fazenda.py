# Fazendas, sem o jogo: um fazendeiro por fazenda; com Rotação de Culturas, dois; com Campos Abertos, três.
# Perto de um moinho a fazenda rende mais. Os treinos dos acampamentos plantam mais cedo.   python t_fazenda.py
import os, sys
from lupa.luajit21 import LuaRuntime
import sim

L = LuaRuntime(unpack_returned_tuples=True)
for f in sim.CORE:
    with open(os.path.join(sim.GM, f), encoding="utf-8") as fh:
        L.execute(fh.read())
L.execute(sim.FIELD)
r = L.execute(r"""
local out = {}

local function NEW()
    local G0 = SimField(96, 80, 3)
    local s = SK.DefaultSettings() s.mountains = 0 s.startRes = "high" s.chests = false
    M = SK.SetupMatch(G0, nil, {{name = "Eu", col = 1, team = 0, kind = "human", sid = "1"}, {name = "Ele", col = 2, team = 0, kind = "human", sid = "2"}}, s, 5)
    for _, F in ipairs(M.factions) do F.res = {wood = 9000, stone = 9000, iron = 9000, food = 9000} F.cap = 100 end
    M.ev = {}
end
local function RUN(s) for _ = 1, math.floor(s / SK.TICK) do M:Step(SK.TICK) M.ev = {} end end
local function keep(f) for _, b in pairs(M.blds) do if b.f == f and b.t == "keep" then return b end end end
local function spot(t, near, r0)
    local k = near
    for r = r0 or 4, 30 do for dy = -r, r do for dx = -r, r do
        local x, y = k.x + dx, k.y + dy
        if math.max(math.abs(dx), math.abs(dy)) == r and M:CanPlace(1, t, x, y, 0) then return x, y end
    end end end
end
local function peasants(n)
    local k, l = keep(1), {}
    for q = 1, n do l[q] = M:AddUnit(1, "peasant", k.x + 7 + q * 0.3, k.y + 7) end
    return l
end
-- quantos trabalham de fato numa fazenda, dando a ordem a quatro
local function crowd(techs)
    NEW()
    local F = M.factions[1]
    for _, t in ipairs(techs) do F.techs[t] = true for _, e in ipairs(SK.Techs[t].eff) do F.mods[e[1]] = (F.mods[e[1]] or 0) + e[2] end end
    local x, y = spot("farm", keep(1), 8)
    local b = M:AddBuilding(1, "farm", x, y, 0, true)
    local P = peasants(4)
    local ids = {} for _, u in ipairs(P) do ids[#ids + 1] = u.id end
    M:Smart(1, ids, x + 1, y + 1, b.id)
    RUN(40)
    local n = 0
    for _, u in ipairs(P) do
        if u.farm == b.id then n = n + 1 end
        if DBG then out[#out + 1] = string.format("   u%d farm %s ord %s anim %d", u.id, tostring(u.farm), tostring(u.ord[1] and u.ord[1].t), u.anim) end
    end
    return n
end
local a, b2, c = crowd({}), crowd({"rotation"}), crowd({"rotation", "openfield"})
out[#out + 1] = string.format("fazendeiros trabalhando: sem treino %d, com Rotação %d, com Campos Abertos %d", a, b2, c)
out.hands = a == 1 and b2 == 2 and c == 3
-- moinho perto: mais comida no mesmo tempo
local function yield(mill)
    NEW()
    local k = keep(1)
    local x, y = spot("farm", k, 12)
    local b = M:AddBuilding(1, "farm", x, y, 0, true)
    if mill then
        local mx, my = spot("mill", b, 2)
        M:AddBuilding(1, "mill", mx, my, 0, true)
    end
    local u = M:AddUnit(1, "peasant", x + 2, y + 2)
    local food0 = M.factions[1].stats.gathered.food
    M:Give(u, {t = "farm", id = b.id})
    RUN(240)
    return M.factions[1].stats.gathered.food - food0, M:MillNear(b)
end
local far, n1 = yield(false)
local near, n2 = yield(true)
out[#out + 1] = string.format("comida em 4 min: longe do moinho %d, perto %d (bônus %s/%s)", far, near, tostring(n1), tostring(n2))
out.mill = near > far * 1.12 and n2 and not n1
-- treino da serraria: mudas mais cedo
local function sprouts(tech)
    NEW()
    for _, n in pairs(M.nodes) do if n.t == "tree" then M:RemoveNode(n) end end
    local F = M.factions[1]
    if tech then F.techs[tech] = true F.mods.grove = 1 end
    local x, y = spot("lumbercamp", keep(1), 8)
    M:AddBuilding(1, "lumbercamp", x, y, 0, true)
    RUN(180)
    local n = 0 for _ in pairs(M.born or {}) do n = n + 1 end
    return n
end
local s0, s1 = sprouts(nil), sprouts("nursery")
out[#out + 1] = string.format("mudas em 3 min: sem Viveiro %d, com Viveiro %d", s0, s1)
out.grove = s1 > s0
return out
""")
for k in range(1, len(r) + 1):
    print(r[k])
ok = r["hands"] and r["mill"] and r["grove"]
print("fazenda ok" if ok else "fazenda FALHOU")
sys.exit(0 if ok else 1)
