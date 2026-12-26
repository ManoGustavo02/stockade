# Simulador: roda partidas só de IA fora do GMod, com o mesmo Lua do gamemode.
# Uso:
#   python sim.py                         -> 4 partidas 1x1 normal, resumo
#   python sim.py 6 n=4 diff=hard         -> 6 partidas de 4 facções no difícil
#   python sim.py 1 log seed=3            -> uma partida com o estado a cada minuto
#   python sim.py 2 diff=easy,brutal       -> uma facção de cada dificuldade
#   python sim.py 3 teams                  -> 2x2 em times
import sys, os, io, time
from lupa.luajit21 import LuaRuntime

if hasattr(sys.stdout, "buffer"):
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", line_buffering=True)
HERE = os.path.dirname(os.path.abspath(__file__))
GM = os.path.join(HERE, "..", "stockade", "gamemodes", "stockade", "gamemode")
CORE = ["core/sh_defs.lua", "core/sh_grid.lua", "core/sh_works.lua", "core/sh_match.lua", "core/sh_terrain.lua", "core/sh_sim.lua", "core/sh_men.lua",
        "core/sh_wild.lua", "core/sh_trade.lua", "core/sh_ai.lua", "core/sh_water.lua",
        "core/sh_scenario.lua"]


FIELD = r"""
    function SimField(W, H, seed)
        -- gentle hills and a pond, like a real map
        local hz, ter = {}, {}
        local rng = SK.Rng(seed * 31 + 7)
        local px, py = W * (0.3 + rng() * 0.4), H * (0.3 + rng() * 0.4)
        for y = 0, H - 1 do
            for x = 0, W - 1 do
                local i = y * W + x + 1
                hz[i] = math.sin(x / 13) * 18 + math.cos(y / 17) * 14
                ter[i] = 0
                if (x - px) ^ 2 + (y - py) ^ 2 < 16 then ter[i] = 1 end
            end
        end
        -- ruins of the map: tall wall segments that block walking, sight and arrows
        local tall = {}
        for k = 1, math.floor(W * H / 700) do
            local x, y = math.floor(rng() * W), math.floor(rng() * H)
            local horiz = rng() < 0.5
            for s = 0, 5 + math.floor(rng() * 6) do
                local xx, yy = horiz and x + s or x, horiz and y or y + s
                if xx < W and yy < H then
                    local i = yy * W + xx + 1
                    ter[i] = 1
                    tall[i] = true
                end
            end
        end
        local G = SK.NewGrid(W, H, 0, 0, 0, hz, ter)
        G.tall = tall
        return G
    end
"""


def runtime():
    L = LuaRuntime(unpack_returned_tuples=True)
    load = L.eval("function(code, name) local f, e = loadstring(code, '@' .. name) if not f then error(e) end f() end")
    for f in CORE:
        with open(os.path.join(GM, f), encoding="utf-8") as fh:
            load(fh.read(), f)
    L.execute(FIELD)
    L.execute(r"""
    function SimGame(o)
        local G = SimField(o.W, o.H, o.seed)
        local slots = {}
        for k = 1, o.n do
            slots[k] = {name = "AI" .. k, col = k, team = o.teams and ((k - 1) % 2 + 1) or 0, kind = "ai", ai = o.diffs[(k - 1) % #o.diffs + 1]}
        end
        local set = SK.DefaultSettings()
        if o.mt then set.mountains = o.mt end
        local M = SK.SetupMatch(G, nil, slots, set, o.seed)
        local st = {ev = {}}
        M.listen = function(ev)
            st.ev[ev[1]] = (st.ev[ev[1]] or 0) + 1
        end
        local logs = {}
        local limit = o.minutes * 60
        local t0 = os.clock()
        while not M.over and M.t < limit do
            M:Step(SK.TICK)
            M.ev = {}
            if o.log and M.tick % 600 == 0 then
                local line = string.format("%3d min |", math.floor(M.t / 60))
                for _, F in ipairs(M.factions) do
                    local c = M:AICensus(F)
                    local blds = 0
                    for _, b in pairs(M.blds) do if b.f == F.i then blds = blds + 1 end end
                    line = line .. string.format(" %s[%s] pop %d/%d peas %d army %d bld %d w%d s%d i%d f%d %s|",
                        F.name, F.ai, F.pop, F.cap, #c.peasants, #c.army, blds, F.res.wood, F.res.stone, F.res.iron, F.res.food,
                        F.alive and (F.brain.attacking and "ATK" or "") or "DEAD")
                end
                logs[#logs + 1] = line
            end
        end
        local res = {t = M.t, over = M.over, cpu = os.clock() - t0, logs = logs, fac = {}, ev = st.ev, winners = {}}
        for _, w in ipairs(M.winners or {}) do res.winners[#res.winners + 1] = w end
        for _, F in ipairs(M.factions) do
            local g = F.stats.gathered
            local bl = {}
            for _, b in pairs(M.blds) do if b.f == F.i then bl[b.t] = (bl[b.t] or 0) + 1 end end
            local bs = ""
            for _, id in ipairs(SK.BuildingList) do if bl[id] then bs = bs .. id .. "=" .. bl[id] .. " " end end
            local lk, mn = 0, 0
            for _, b in pairs(M.blds) do
                if b.f == F.i and b.linked then lk = lk + 1 end
                if b.f == F.i and (b.links or 0) >= SK.LINK_MIN then mn = mn + 1 end
            end
            bs = bs .. string.format("| muralha ligada %d, torres guarnecidas %d, baús %d", lk, mn, F.stats.chests or 0)
            local tc = 0
            for _ in pairs(F.techs) do tc = tc + 1 end
            res.fac[#res.fac + 1] = string.format("%s[%s] %s pop %d gathered w%d s%d i%d f%d trained %d lost %d kills %d razed %d techs %d | %s",
                F.name, F.ai, F.alive and "alive" or ("died@" .. math.floor((F.diedAt or 0) / 60) .. "m"), F.pop,
                g.wood, g.stone, g.iron, g.food, F.stats.trained, F.stats.lost, F.stats.kills, F.stats.razed, tc, bs)
        end
        return res
    end
    """)
    return L


def main():
    args = sys.argv[1:]
    games = 4
    o = {"n": 2, "diffs": ["normal"], "seed": 1, "minutes": 45, "W": 96, "H": 96, "log": False, "teams": False}
    for a in args:
        if a.isdigit():
            games = int(a)
        elif a == "log":
            o["log"] = True
        elif a == "teams":
            o["teams"] = True
            o["n"] = 4
        elif a.startswith("n="):
            o["n"] = int(a[2:])
        elif a.startswith("diff="):
            o["diffs"] = a[5:].split(",")
        elif a.startswith("seed="):
            o["seed"] = int(a[5:])
        elif a.startswith("min="):
            o["minutes"] = int(a[4:])
        elif a.startswith("mt="):
            o["mt"] = int(a[3:])
        elif a.startswith("size="):
            o["W"] = o["H"] = int(a[5:])
    L = runtime()
    for g in range(games):
        oo = dict(o)
        oo["seed"] = o["seed"] + g
        t = time.time()
        lo = L.table_from({k: (L.table_from(v) if isinstance(v, list) else v) for k, v in oo.items()})
        r = L.globals().SimGame(lo)
        print("partida %d (semente %d): %s em %.1f min de jogo, %.1fs de CPU, vencedores %s" % (
            g + 1, oo["seed"], "acabou" if r.over else "NÃO acabou", r.t / 60, r.cpu, list(r.winners.values())))
        for line in r.logs.values():
            print("   ", line)
        for line in r.fac.values():
            print("    ", line)
        print("     eventos:", dict(r.ev.items()))


if __name__ == "__main__":
    main()
