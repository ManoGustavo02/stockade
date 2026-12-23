# Partidas da IA inteiras, com tudo ligado e em modo estrito (qualquer erro para o teste). Durante a partida mede:
# gente batendo sem ter árvore ou pedra na frente, obra sem ninguém por perto, camponês parado com serviço, quem
# manda marchar em cima de quem.      python t_caos.py [semente] [minutos] [modo] [reinos]
import os, sys, time
from lupa.luajit21 import LuaRuntime
import sim

seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
minutes = float(sys.argv[2]) if len(sys.argv) > 2 else 12
mode = sys.argv[3] if len(sys.argv) > 3 else "conquest"
n = int(sys.argv[4]) if len(sys.argv) > 4 else 4
L = LuaRuntime(unpack_returned_tuples=True)
load = L.eval("function(code, name) local f, e = loadstring(code, '@' .. name) if not f then error(e) end f() end")
for f in sim.CORE:
    with open(os.path.join(sim.GM, f), encoding="utf-8") as fh:
        load(fh.read(), f)
L.execute(sim.FIELD)
r = L.eval(r"""function(seed, minutes, mode, n)
local A = SK.ANIM
local G0 = SimField(150, 130, seed)
local s = SK.DefaultSettings() s.victory = mode s.mountains = 1 + seed % 2 s.minutes = minutes * 0.8
local lv = {"easy", "normal", "hard", "brutal"}
local slots = {}
for k = 1, n do slots[k] = {name = "R" .. k, col = k, team = 0, kind = k == 1 and "human" or "ai", ai = lv[(k + seed) % 4 + 1], sid = tostring(k)} end
M = SK.SetupMatch(G0, nil, slots, s, seed)
M.strict = true
-- o reino 1 é "gente": o computador joga por ele, mas as regras de jogador (missões, guarda) valem
M.factions[1].ai = "normal"
local nodes = {} for _, x in pairs(M.nodes) do nodes[x.t] = (nodes[x.t] or 0) + 1 end
local bad = {air = 0, idleSite = 0, stuck = 0, work = 0, samples = 0}
local waves, ev = {}, {}
local det, said = {}, {}
local left = {}
while not M.over and M.t < minutes * 60 do
    if M.factions[1].alive then
        local F = M.factions[1]
        if not F.brain then M:AISetup(F) end
        F.brain.t = F.brain.t - SK.TICK
        if F.brain.t <= 0 then F.brain.t = F.brain.P.think M:AIThink(F, F.brain) end
    end
    M:Step(SK.TICK)
    for _, e in ipairs(M.ev) do ev[e[1]] = (ev[e[1]] or 0) + 1 if e[1] == "aiwave" then waves[#waves + 1] = {M.t, e[2], M.factions[e[2]].brain.victim} end end
    M.ev = {}
    if M.tick % 10 == 0 then
        for _, u in pairs(M.units) do
            if u.anim == A.chop or u.anim == A.mine then
                bad.samples = bad.samples + 1
                local ok
                M:NodesNear(u.x, u.y, 2, function(x) if (x.t == "tree") == (u.anim == A.chop) and (x.x + 0.5 - u.x) ^ 2 + (x.y + 0.5 - u.y) ^ 2 < 2.6 then ok = true end end)
                if not ok then
                    bad.air = bad.air + 1
                    local o = u.ord[1]
                    if #det < 8 and not said[u.id] then said[u.id] = true det[#det + 1] = string.format("    ar: u%d (R%d) em %.1f,%.1f ordem %s id %s nó %s work %s spd t=%.0f carga %s", u.id, u.f, u.x, u.y, tostring(o and o.t), tostring(o and o.id), tostring(o and M.nodes[o.id] and (M.nodes[o.id].x .. "," .. M.nodes[o.id].y)), tostring(o and o.work), M.t, tostring(u.carry and u.carry.n)) end
                end
            end
        end
        for id, b in pairs(M.blds) do
            if not b.done and M.factions[b.f].alive then
                if left[id] and left[id][2] == b.prog then
                    if M.t - left[id][1] > 45 then bad.idleSite = bad.idleSite + 1 left[id] = {M.t, b.prog, left[id][3], k = left[id].k}
                        local who = 0 local how = ""
                        for _, u in pairs(M.units) do for q, o in ipairs(u.ord) do if o.t == "build" and o.id == b.id then who = who + 1 how = how .. string.format(" [u%d ordem %d/%d em %.0f,%.0f anim %d at %s tries %s turns %s]", u.id, q, #u.ord, u.x, u.y, u.anim, o.at and (o.at[1] .. "," .. o.at[2]) or "-", tostring(o.tries), tostring(o.turns)) end end end
                        if #det < 16 then det[#det + 1] = string.format("    obra: %s %d (R%d) em %d,%d prog %.2f t=%.0f gente %d%s", b.t, b.id, b.f, b.x, b.y, b.prog, M.t, who, how:sub(1, 260)) end
                    end
                    -- presa de verdade: dois minutos inteiros sem uma martelada, com o reino vivo
                    if M.t - left[id][3] > 120 and not left[id].k then left[id].k = true bad.stuck = bad.stuck + 1 end
                else left[id] = {M.t, b.prog, M.t} end
            end
        end
    end
end
local out = {}
out[#out + 1] = string.format("%s, %d reinos, semente %d: %.1f min%s | nós: árvores %d pedra %d ferro %d frutas %d | vilas %d", mode, n, seed, M.t / 60, M.over and " (acabou)" or "",
    nodes.tree or 0, nodes.stone or 0, nodes.iron or 0, nodes.berries or 0, #(M.villages or {}))
out[#out + 1] = string.format("  batidas sem nada na frente: %d de %d | obra parada mais de 45 s: %d, mais de 2 min: %d", bad.air, bad.samples, bad.idleSite, bad.stuck)
for _, F in ipairs(M.factions) do
    local c = M:AICensus(F)
    local hm = 0 for _, b in pairs(M.blds) do if b.f == F.i then hm = hm + (b.lvl or 0) end end
    out[#out + 1] = string.format("  %s[%s] %s pop %d/%d camp %d exérc %d | w%d s%d i%d f%d | vilas %d missões %d caça %d curou %d andares %d pontos %d abates %d perdas %d torres %d", F.name, F.ai, F.alive and "vivo" or string.format("caiu@%dm", (F.diedAt or 0) / 60),
        F.pop, F.cap, #c.peasants, #c.army, F.res.wood, F.res.stone, F.res.iron, F.res.food, F.stats.villages or 0, F.stats.missions or 0, F.stats.hunted or 0, F.stats.healed or 0, hm, F.points or 0, F.stats.kills, F.stats.lost, c.bld.tower or 0)
end
local w = {} for _, x in ipairs(waves) do w[#w + 1] = string.format("%d'R%d>%s", x[1] / 60, x[2], tostring(x[3])) end
out[#out + 1] = "  ondas: " .. table.concat(w, " ")
local wild = {} for _, u in pairs(M.units) do if u.f == 0 then wild[u.t] = (wild[u.t] or 0) + 1 end end
local ws = {} for k, v in pairs(wild) do ws[#ws + 1] = k .. " " .. v end
out[#out + 1] = "  soltos: " .. table.concat(ws, ", ")
for _, d in ipairs(det) do out[#out + 1] = d end
out.ok = bad.air <= bad.samples * 0.01 + 3 and bad.stuck <= math.ceil(minutes / 6)
return out end""")(seed, minutes, mode, n)
for k in range(1, len(r) + 1):
    print(r[k])
print("caos ok" if r["ok"] else "caos FALHOU")
sys.exit(0 if r["ok"] else 1)
