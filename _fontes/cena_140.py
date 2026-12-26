# Vitrine da 1.4.0 fora do jogo: rio ou lago gerado, ponte com muralha, estrada, pesca, galinhas, mercado, navio.
#   python cena_140.py saida.png vista=ponte|pesca|galinha|navio|longe   (veja VISTAS)
import sys, time
import cena

PREP = """
local G = M.G
assert(G.gw, "sem água gerada neste mapa")
local function wet(x, y) local i = G:Idx(x, y) return i and G.gw[i] == 1 end
-- a travessia mais curta com terra dos dois lados, longe das bordas
local best
for x = 16, G.W - 17 do
    local y = 12
    while y < G.H - 12 do
        if wet(x, y) then
            local y1 = y
            while wet(x, y1 + 1) do y1 = y1 + 1 end
            local n, ok = y1 - y + 1, y1 < G.H - 9
            for dx = -2, 2 do for d = 1, 4 do
                local a, b = G:Idx(x + dx, y - 1 - d), G:Idx(x + dx, y1 + 1 + d)
                if not a or not b or G.ter[a] ~= 0 or G.ter[b] ~= 0 then ok = false end
            end end
            if ok and n >= 4 and n <= 16 and (not best or n > best[3]) then best = {x, y, n} end
            y = y1 + 1
        else y = y + 1 end
    end
end
assert(best, "sem travessia")
AX, AY, AN = best[1], best[2], best[3]
for _, id in ipairs((function() local l = {} for id, n in pairs(M.nodes) do if math.abs(n.x - AX) < 9 and n.y > AY - 14 and n.y < AY + AN + 16 then l[#l + 1] = id end end return l end)()) do local n = M.nodes[id] M.nodes[id] = nil G.occ[G:Idx(n.x, n.y)] = 0 if G.blk then G.blk[G:Idx(n.x, n.y)] = 0 end end
M.factions[1].res = {wood = 9000, stone = 9000, iron = 9000, food = 9000, gold = 900}
local n, placed, short, want = M:PlaceWall(1, "bridge", AX, AY - 2, AX, AY + AN + 1, {})
print("ponte", n, want, "em", AX, AY, AN)
BRIDGE = placed
local last = placed[#placed]
for k, b in ipairs(placed) do
    if OBRA and k > #placed - 9 then b.prog = 0.15 + (k % 3) * 0.25 else FINISH(b) end
end
local r, rp = M:PlaceWall(1, "road", AX, AY + AN + 1, AX, AY + AN + 14, {}) print("estrada", r)
for _, b in ipairs(rp or {}) do FINISH(b) end
"""

VISTAS = {
    "ponte": ("AX", "AY + AN / 2", (420, 330, 300)),
    "longe": ("AX", "AY + AN / 2", (900, 1300, 1300)),
    "baixo": ("AX", "AY + AN / 2", (300, 160, 80)),
}

if __name__ == "__main__":
    o = dict(a.split("=") for a in sys.argv[2:])
    t0 = time.time()
    v = VISTAS[o.get("vista", "ponte")]
    fin = "function FINISH(b) b.prog, b.hp, b.done = 1, b.maxhp, true if b.def.deck then M:DeckLaid(b) elseif b.def.road then M.G:SetRoad(M.G:Idx(b.x, b.y), 0) M.blds[b.id] = nil end end "
    pre = ("OBRA = true " if o.get("obra") else "") + fin + PREP + (open(o["mais"], encoding="utf-8").read() if "mais" in o else "")
    L = cena.boot(float(o.get("minutos", 0.05)), int(o.get("n", 2)), int(o.get("seed", 4)), W=int(o.get("gw", 120)), H=int(o.get("gh", 100)), mount=0, water=int(o.get("agua", 1)), prep=pre)
    for _ in range(int(o.get("quadros", 60))):
        L.execute("FRAME(0.05)")
    cx, cy = (L.eval(o.get("ax", v[0])) + 0.5) * 48, (L.eval(o.get("ay", v[1])) + 0.5) * 48
    cz = L.eval("GROUND")(cx, cy)
    e = [float(q) for q in o["olho"].split(",")] if "olho" in o else v[2]
    eye, tgt = (cx + e[0], cy + e[1], cz + e[2]), (cx, cy, cz + float(o.get("alt", 10)))
    cena.look(L, eye, tgt)
    for _ in range(int(o.get("mais_quadros", 40))):
        L.execute("FRAME(0.05)")
    print("%.0f s, %d desenhos no quadro, %d malhas vivas" % (time.time() - t0, len(L.globals().DRAWS), L.globals().MESHES))
    cena.paint(L, eye, tgt, int(o.get("w", 1200)), int(o.get("h", 675)), float(o.get("fov", 75)), raio=float(o.get("raio", 0))).save(sys.argv[1])
