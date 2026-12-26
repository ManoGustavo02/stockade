# O desenho do cliente inteiro (sem pintar) em cima de uma batalha com tudo da 1.4.0: água, ponte, estrada, navio com
# canhões, aríete na muralha, cavalo de Troia, caravana, pesca, ouro, baú, casa pegando fogo e caindo.
#   python t_cliente.py
import re, os, time
import cena, cena_140

src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cena_140.py"), encoding="utf-8").read()
fin = re.search(r'fin = "(.*)"\n', src).group(1)
L = cena.boot(0.05, 2, 7, W=120, H=100, mount=0, water=1, prep=fin + cena_140.PREP)
L.execute("""
VISTOS, BICHOS = {}, {}
local E = C_EVENT
function C_EVENT(ev) VISTOS[ev[1]] = (VISTOS[ev[1]] or 0) + 1 E(ev) end
for _, F in ipairs(M.factions) do F.cap = 400 F.res.gold = 900 end
M.factions[1].techs = M.factions[1].techs or {}
local X, Y = AX - 9, AY - 9
for id, n in pairs(M.nodes) do if math.abs(n.x - X) < 12 and math.abs(n.y - Y) < 7 then M:RemoveNode(n) end end
for id in pairs(SK.C.nodes) do if not M.nodes[id] then SK.C.nodes[id] = nil end end
local n = 0
for t, d in pairs(SK.Units) do
    if not d.naval and t ~= "king" then
        for f = 1, 2 do for k = 1, 3 do n = n + 1 M:AddUnit(f, t, X - 8 + n % 16, Y - 3 + (f - 1) * 5 + n % 3) end end
        BICHOS[#BICHOS + 1] = t
    end
end
CASAS = {}
for k, t in ipairs({"house", "smithy", "fishery", "coop", "market", "tower"}) do CASAS[k] = M:AddBuilding(1, t, X - 8 + (k - 1) * 4, Y - 7, 0, true) end
for k = 0, 5 do M:AddBuilding(1, "wall", X - 3 + k, Y + 6, 0, true) end
local ship = M:AddUnit(1, "warship", AX - 5.5, AY + AN / 2)
local alvo = M:AddUnit(2, "transport", AX - 9.5, AY + AN / 2)
NAVIO, ALVO = ship, alvo
for id, u in pairs(M.units) do if not u.def.naval and u.t ~= "peasant" then M:Give(u, {t = "amove", x = X, y = Y}) end end
""")
L.globals().EYE = L.eval("Vector(G0.ox + (AX - 4) * 48, G0.oy + (AY - 24) * 48, 700)")
L.globals().EYEA = L.eval("Angle(38, 100, 0)")
pior = air = 0
t0 = time.time()
Q = 900
for q in range(Q):
    if q == 60:
        L.execute("C_EVENT({'proj', 'ball', NAVIO.id, NAVIO.x, NAVIO.y, ALVO.id, ALVO.x, ALVO.y, 0.8}) C_EVENT({'land', ALVO.x, ALVO.y})")
    if q == 120:
        L.execute("CASAS[1].hp = CASAS[1].maxhp * 0.2 CASAS[2].hp = CASAS[2].maxhp * 0.4")
    if q == 200:
        L.execute("local c = {id = 9001, x = AX - 9, y = AY - 9, var = 1, unit = 0, by = 1, got = {}} for _, r in ipairs(SK.RES) do c.got[r] = 60 end c.opened = NOW SK.C.chests[9001] = c SK.FX.ChestOpen(c)")
    if q == 260:
        L.execute("for k, b in ipairs(CASAS) do M.blds[b.id] = nil end for k, b in pairs(M.blds) do if b.def.line then M.blds[k] = nil end end")
    if q == 320:
        L.execute("for _, r in ipairs(SK.RES) do SK.FX.Deliver(r, AX - 9, AY - 9) end local n = {id = 9100, t = 'gold', x = AX - 9, y = AY - 9, var = 1, amt = 5} SK.C.nodes[9100] = n")
    if q == 360:
        L.execute("local n = SK.C.nodes[9100] SK.C.nodes[9100] = nil SK.World.NodeGone(n)")
    if q == 420:
        L.execute("C_EVENT({'die', NAVIO.id, NAVIO.x, NAVIO.y, 0.4, 'warship', 1}) M.units[NAVIO.id] = nil")
    L.execute("FRAME(0.035)")
    pior, air = max(pior, L.eval("#DRAWS")), max(air, L.eval("SK.FX.Alive()"))
print("%d quadros em %.1f s, pior quadro %d desenhos, no máximo %d partículas vivas (teto %d)" % (Q, time.time() - t0, pior, air, L.eval("SK.FX.MOST")))
print({k: v for k, v in L.globals().VISTOS.items()})
assert air <= L.eval("SK.FX.MOST") + 60
L.execute("collectgarbage() collectgarbage('stop') local a = collectgarbage('count') for _ = 1, 40 do FRAME(0.001, true) end LIXO = (collectgarbage('count') - a) / 40 collectgarbage('restart')")
print("lixo por quadro parado: %.0f KB (o simulador de Vector e DRAWS conta junto)" % L.eval("LIXO"))
print("faltas:", L.eval("M.faults or 0"))
print("cliente ok")
