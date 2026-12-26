# Roda o desenho do cliente fora do GMod (cena_stub.lua) sobre uma partida de verdade só de IA e
# pinta o quadro em PNG. Serve para achar erro de Lua e conferir o visual sem abrir o jogo.
#   python cena.py saida.png minutos=12 olho=x,y,z alvo=x,y
import sys, os, math, time
import numpy as np
from PIL import Image
from lupa.luajit21 import LuaRuntime
import sim, render

HERE = os.path.dirname(os.path.abspath(__file__))
GM = sim.GM
MAT = os.path.join(HERE, "..", "stockade", "materials", "stockade")
# STOCKADE_MODELOS: pasta com modelos ainda não gravados no jogo (sh_rigs*.lua, sh_props*.lua, atlas.png, meshes.txt)
NOVOS = os.environ.get("STOCKADE_MODELOS")


def boot(minutes=10, n=2, seed=4, W=96, H=80, fog=False, diff="hard", hills=True, mount=1, water=0, prep=""):
    L = LuaRuntime(unpack_returned_tuples=True)
    L.execute("MOUNT, AGUA = %d, %d" % (mount, water))
    if NOVOS and os.path.exists(os.path.join(NOVOS, "meshes.txt")):
        L.globals().PECAS = open(os.path.join(NOVOS, "meshes.txt"), encoding="ascii").read()
    elif os.path.exists(os.path.join(MAT, "..", "..", "data_static", "stockade", "meshes.txt")):
        L.globals().PECAS = open(os.path.join(MAT, "..", "..", "data_static", "stockade", "meshes.txt"), encoding="ascii").read()
    load = L.eval("function(code, name) local f, e = loadstring(code, '@' .. name) if not f then error(e) end f() end")

    def inc(f, base=GM):
        if NOVOS and f.startswith(("sh_rigs", "sh_props")) and os.path.exists(os.path.join(NOVOS, f)):
            base = NOVOS
        elif not os.path.exists(os.path.join(base, f)):
            return
        with open(os.path.join(base, f), encoding="utf-8") as fh:
            load(fh.read(), f)
    inc("cena_stub.lua", HERE)
    for f in sim.CORE:
        inc(f)
    L.execute(sim.FIELD)
    L.execute("""
    G0 = SimField(%d, %d, %d)
    -- o chão do mapa de verdade: água gerada, ponte e estrada não mexem nele
    do
        local hz, ter = {}, {}
        for i = 1, G0.N do hz[i], ter[i] = G0.hz[i], G0.ter[i] end
        MAPA = SK.NewGrid(G0.W, G0.H, G0.ox, G0.oy, G0.oz, hz, ter)
    end
    function GROUND(x, y) return MAPA:Height(math.max(0, math.min(G0.W - 0.01, (x - G0.ox) / SK.CELL)), math.max(0, math.min(G0.H - 0.01, (y - G0.oy) / SK.CELL))) end
    local slots = {}
    local d = {%s}
    for k = 1, %d do slots[k] = {name = "AI" .. k, col = k, team = 0, kind = "ai", ai = d[(k - 1) %% #d + 1]} end
    M = SK.SetupMatch(G0, nil, slots, (function() local s = SK.DefaultSettings() s.mountains = MOUNT or 1 s.water = AGUA return s end)(), %d)
    """ % (W, H, seed, ",".join('"%s"' % d for d in diff.split(",")), n, seed))
    t0 = time.time()
    if prep:
        L.execute(prep)
    L.execute("local lim = %f while not M.over and M.t < lim do M:Step(SK.TICK) M.ev = {} end" % (minutes * 60))
    print("partida até %.1f min em %.0f s" % (minutes, time.time() - t0))
    L.execute("""
    SK.C = {units = {}, blds = {}, nodes = {}, chests = {}, factions = {}, sel = {}, occ = {}, set = M.set, alerts = {}, alive = true}
    SK.Snd = {Play3D = function() end, Play = function() end}
    SK.T = function(k) return k end
    SK.F = function() return "f" end
    function SK.DrawKings() end
    SK.Cam = {Active = function() return not WALK end}
    SK.Allied = function(f) return f == 1 end
    """)
    L.execute("SK.C.visList, SK.C.visStamp, SK.C.nodeAt = {}, 0, {}")
    with open(os.path.join(GM, "cl_state.lua"), encoding="utf-8") as fh:
        st = fh.read()
    # só o pedaço da visão: o resto do arquivo espera a rede do jogo
    load("local C = SK.C local floor, max = math.floor, math.max " + st[st.index("function SK.Growth(n)"):st.index('net.Receive("sk_nodes"')] + st[st.index("function SK.UpdateClientVision()"):st.index("-- ask the server for everything")], "cl_state.lua")
    for f in ("sh_net.lua", "sh_rigs.lua", "sh_rigs2.lua", "sh_rigs3.lua", "sh_props.lua", "sh_props2.lua", "cl_assets.lua", "cl_mountain.lua", "cl_world.lua", "cl_water.lua", "cl_works.lua", "cl_life.lua", "cl_smoke.lua", "cl_fx.lua"):
        inc(f)
    L.execute("""
    local C = SK.C
    C.G = G0
    C.set.fog = %s
    C.myF = 1
    for i, F in ipairs(M.factions) do C.factions[i] = {name = F.name, col = F.col, sx = F.start[1], sy = F.start[2], i = i} end
    C.visible, C.explored = {}, {}
    local RI = {}
    for i, r in ipairs(SK.RES) do RI[r] = i end
    function SYNC()
        for id, b in pairs(M.blds) do
            local c = C.blds[id]
            if not c then c = {id = id} C.blds[id] = c end
            local was = c.done
            c.t, c.def, c.f, c.x, c.y, c.w, c.h, c.rot, c.hp, c.maxhp, c.prog, c.done, c.open, c.linked = b.t, b.def, b.f, b.x, b.y, b.w, b.h, b.rot, b.hp, b.maxhp, b.prog, b.done, b.open, b.linked
            c.z, c.lvl, c.village = b.z, b.lvl, b.village
            if not b.def.line then for y = b.y, b.y + b.h - 1 do for x = b.x, b.x + b.w - 1 do C.occ[G0:Idx(x, y)] = id end end end
            if SK.World then SK.World.BuildingChanged(c, was) end
        end
        for id, c in pairs(C.blds) do if not M.blds[id] then SK.World.BuildingGone(c) C.blds[id] = nil SK.FX.Collapse(c) end end
        for id, u in pairs(M.units) do
            local c = C.units[id]
            if not c then c = {id = id, phase = (id * 0.37) %% 4, ox = u.x, oy = u.y, rx = u.x, ry = u.y, ryaw = math.deg(u.yaw)} C.units[id] = c end
            c.ox, c.oy = c.rx, c.ry
            c.t, c.f, c.x, c.y, c.yaw, c.anim, c.at = u.t, u.f, u.x, u.y, math.deg(u.yaw), u.anim or 0, NOW
            c.carry = u.def.cargo and (u.cargo and #u.cargo or 0) or u.carry and u.carry.n > 0.5 and RI[u.carry.r] or 0
            c.up = u.wall ~= nil
        end
        for id, c in pairs(C.units) do if not M.units[id] then C.units[id] = nil end end
        local land = 0
        for i in pairs(G0.under) do land = land + i end
        for i in pairs(G0.road) do land = land + i * 3 end
        if land ~= LANDSUM and SK.World.LandChanged then LANDSUM = land SK.World.LandChanged() end
        for id, c in pairs(M.chests) do if not C.chests[id] then C.chests[id] = {id = id, x = c.x, y = c.y, var = c.var} end end
    end
    for id, n in pairs(M.nodes) do C.nodes[id] = {id = id, t = n.t, x = n.x, y = n.y, var = n.var, amt = n.amt} C.nodeAt[G0:Idx(n.x, n.y)] = id end
    function C_EVENT(ev)
        local k = ev[1]
        if k == "gone" then
            local n = C.nodes[ev[2]]
            if n then C.nodes[ev[2]] = nil SK.World.NodeGone(n) end
        elseif k == "proj" then SK.FX.Projectile({what = ev[2], src = ev[3], x = ev[4], y = ev[5], tid = ev[6], tx = ev[7], ty = ev[8], dur = ev[9]})
        elseif k == "hit" then SK.FX.Hit({src = ev[2], tid = ev[3], dmg = ev[4] == "s" and 2 or (ev[4] == "p" and 1 or 0)})
        elseif k == "land" then SK.FX.Land({x = ev[2], y = ev[3]})
        elseif k == "die" then SK.FX.Corpse({id = ev[2], x = ev[3], y = ev[4], yaw = math.deg(ev[5]), t = ev[6], f = ev[7]}, C.units[ev[2]]) end
    end
    SYNC()
    SK.World.OnInit()
    function FRAME(dt, still)
        NOW = NOW + dt
        PSTEP(dt)
        ACC = (ACC or 0) + dt
        if not still then
            while ACC >= SK.TICK do ACC = ACC - SK.TICK M:Step(SK.TICK) end
            local ev = M.ev M.ev = {}
            for _, e in ipairs(ev) do C_EVENT(e) end
            if NOW >= (NEXT or 0) then NEXT = NOW + 0.2 SYNC() end
        end
        DRAWS = {}
        FRAMEN = FRAMEN + 1
        hook.Run("Think")
        -- o segundo valor vem sempre true em mapa sem céu 3D: foi assim que tudo sumiu no gm_flatgrass
        hook.Run("PostDrawOpaqueRenderables", false, true, false)
        hook.Run("PostDrawTranslucentRenderables", false, false, false)
        assert(STACKDEPTH() == 0, "matriz sobrando na pilha")
    end
    """ % ("true" if fog else "false"))
    return L


def look(L, eye, target, fov=75):
    L.globals().EYE = L.eval("Vector(%f,%f,%f)" % tuple(eye))
    d = [target[k] - eye[k] for k in range(3)]
    L.globals().EYEA = L.eval("Angle(%f,%f,0)" % (-math.degrees(math.atan2(d[2], math.hypot(d[0], d[1]))), math.degrees(math.atan2(d[1], d[0]))))


TEX, FEITAS = {}, {}


def tex(name):
    if name == "color/white":
        return np.full((4, 4, 4), 255.0)
    if name not in TEX:
        p = os.path.join(NOVOS if NOVOS and "atlas" in name else MAT, os.path.basename(name))
        TEX[name] = np.array(Image.open(p).convert("RGBA"), float) if name.startswith("stockade/") and os.path.exists(p) else None
    return TEX[name]


def paint(L, eye, target, W=1200, H=675, fov=75, sky=(150, 176, 205), raio=0):
    """terreno do simulador + tudo que o cliente mandou desenhar"""
    cam = render.Cam(eye, target, fov, W, H)
    cam.perto = raio and (np.array(target[:2]), raio)
    g = L.globals().G0
    atlas = tex("stockade/atlas.png")
    import modelos
    img = np.zeros((H, W, 3))
    img[:] = sky
    zb = np.full((H, W), np.inf)
    # chão: grama simples, só para dar contexto
    w, h, CS = g.W, g.H, 48
    hz = np.array(list(L.eval("MAPA.hz").values())).reshape(h, w)
    P, UV, C = [], [], []
    gt = np.array(grass(), float)
    for y in range(h - 1):
        for x in range(w - 1):
            if raio and max(abs(x * CS - target[0]), abs(y * CS - target[1])) > raio + 60:
                continue
            q = [(x + .5 + dx, y + .5 + dy, hz[y + dy, x + dx]) for dx, dy in ((0, 0), (1, 0), (1, 1), (0, 1))]
            for t in ((0, 1, 2), (0, 2, 3)):
                P.append([(q[k][0] * CS, q[k][1] * CS, q[k][2]) for k in t])
                UV.append([(q[k][0] / 3 % 1 if False else q[k][0] / 4, q[k][1] / 4) for k in t])
                C.append([(255, 255, 255, 255)] * 3)
    raster(img, zb, cam, np.array(P), np.array(UV), np.array(C, float), gt, False, True)
    tr = np.array(list(L.eval("G0.ter").values())).reshape(h, w)
    gw = L.eval("G0.gw") or {}
    if (tr == 3).any() and not len(list(gw.keys())):
        P, UV, C = [], [], []
        for y in range(h):
            for x in range(w):
                if tr[y, x] == 3:
                    q = [(x, y), (x + 1, y), (x + 1, y + 1), (x, y + 1)]
                    for t in ((0, 1, 2), (0, 2, 3)):
                        P.append([(q[k][0] * CS, q[k][1] * CS, hz[y, x] + 6) for k in t]); UV.append([(0, 0)] * 3); C.append([(58, 104, 132, 255)] * 3)
        raster(img, zb, cam, np.array(P, float), np.array(UV, float), np.array(C, float), np.full((4, 4, 4), 255.0), False, True)
    for dr in L.globals().DRAWS.values():
        if raio and dr.m and max(abs(dr.m[4] - target[0]), abs(dr.m[8] - target[1])) > raio + 300:
            continue
        a = FEITAS.get(dr.id) if dr.id else None
        if a is None:
            a = np.array(list(dr.d.values()), float).reshape(-1, 3, 9)
            if dr.id:
                FEITAS[dr.id] = a
        P = a[..., :3]
        if dr.m:
            m = np.array([dr.m[k] for k in range(1, 17)]).reshape(4, 4)
            P = P @ m[:3, :3].T + m[:3, 3]
        name = dr.mat
        t = tex(name)
        blend = dr.tr or name not in ("stockade/atlas.png", "stockade/rock.jpg")
        wrap = any(k in name for k in ("mist", "rock", "turf", "water", "mud", "road", "glint"))
        if t is None:
            continue
        uv, cv = a[..., 3:5], a[..., 5:9].copy()
        if dr.uv:
            uv = uv * [dr.uv[1], dr.uv[2]] + [dr.uv[3], dr.uv[4]]
        if dr.col and blend:
            cv[..., :3] *= [dr.col[1], dr.col[2], dr.col[3]]
        if dr.al:
            cv[..., 3] *= dr.al
        raster(img, zb, cam, P, uv, cv, t, blend, wrap, dr.clip, dr.dep)
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def grass():
    import tex2
    n, f = tex2.noise(5, 1.4), tex2.noise(6, 0.4)
    return tex2.out(tex2.col((96, 112, 58), 0.72 + n * 0.3 + f * 0.25))


def raster(img, zb, cam, P, UV, C, tx, blend, wrap, clip=None, dep_w=False):
    H, W = zb.shape
    rel = P - cam.eye
    z = rel @ cam.f
    ok = (z > 4).all(1)
    if cam.perto:
        ok &= (np.abs(P[..., :2].mean(1) - cam.perto[0]) < cam.perto[1]).all(1)
    if clip:
        ok &= (P[..., 2] < clip).any(1)
    P, UV, C, rel, z = P[ok], UV[ok], C[ok], rel[ok], z[ok]
    if not len(P):
        return
    sx = W / 2 + cam.k * (rel @ cam.r) / z
    sy = H / 2 - cam.k * (rel @ cam.u) / z
    x0, x1 = np.maximum(0, np.floor(sx.min(1))).astype(int), np.minimum(W - 1, np.ceil(sx.max(1))).astype(int)
    y0, y1 = np.maximum(0, np.floor(sy.min(1))).astype(int), np.minimum(H - 1, np.ceil(sy.max(1))).astype(int)
    TH, TW = tx.shape[:2]
    for i in np.nonzero((x0 <= x1) & (y0 <= y1))[0]:
        a, b, c, d = x0[i], x1[i] + 1, y0[i], y1[i] + 1
        X, Y = np.arange(a, b) + 0.5, (np.arange(c, d) + 0.5)[:, None]
        ax, bx, cx = sx[i]
        ay, by, cy = sy[i]
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        w0 = ((by - cy) * (X - cx) + (cx - bx) * (Y - cy)) / den
        w1 = ((cy - ay) * (X - cx) + (ax - cx) * (Y - cy)) / den
        w2 = 1 - w0 - w1
        m = (w0 >= -1e-5) & (w1 >= -1e-5) & (w2 >= -1e-5)
        if not m.any():
            continue
        q0, q1, q2 = w0 / z[i, 0], w1 / z[i, 1], w2 / z[i, 2]
        dep = 1 / np.where(m, q0 + q1 + q2, 1)
        sub = zb[c:d, a:b]
        m &= dep < sub
        if not m.any():
            continue
        q0, q1, q2 = (q0 * dep)[m], (q1 * dep)[m], (q2 * dep)[m]
        u = q0 * UV[i, 0, 0] + q1 * UV[i, 1, 0] + q2 * UV[i, 2, 0]
        v = q0 * UV[i, 0, 1] + q1 * UV[i, 1, 1] + q2 * UV[i, 2, 1]
        if wrap:
            u, v = u % 1, v % 1
        t = tx[np.clip((v * TH).astype(int), 0, TH - 1), np.clip((u * TW).astype(int), 0, TW - 1)]
        col = q0[:, None] * C[i, 0] + q1[:, None] * C[i, 1] + q2[:, None] * C[i, 2]
        rgb = t[:, :3] * col[:, :3] / 255
        if blend:
            al = (t[:, 3] * col[:, 3] / 65025)[:, None]
            R = img[c:d, a:b]
            R[m] = R[m] * (1 - al) + rgb * al
            if dep_w:
                sub[m] = dep[m]
        else:
            k = t[:, 3] > 107
            if clip:
                wz = q0 * P[i, 0, 2] + q1 * P[i, 1, 2] + q2 * P[i, 2, 2]
                k &= wz < clip
            mm = m.copy()
            mm[m] = k
            img[c:d, a:b][mm] = rgb[k]
            sub[mm] = dep[mm]


if __name__ == "__main__":
    o = dict(a.split("=") for a in sys.argv[2:])
    L = boot(float(o.get("minutos", 10)), int(o.get("n", 2)), int(o.get("seed", 4)), fog=o.get("nevoa") == "1", diff=o.get("diff", "hard"), W=int(o.get("gw", 96)), H=int(o.get("gh", 80)), mount=int(o.get("mt", 1)), water=int(o.get("agua", 0)))
    t0 = time.time()
    for _ in range(int(o.get("quadros", 40))):
        L.execute("FRAME(0.05)")
    print("quadros em %.1f s, %d malhas, %d triângulos feitos" % (time.time() - t0, L.globals().MESHES, L.globals().TRISBUILT))
    F = L.globals().M.factions[int(o.get("reino", 1))]
    cx, cy = F.start[1] * 48, F.start[2] * 48
    if "alvo" in o:
        cx, cy = [float(v) * 48 for v in o["alvo"].split(",")]
    cz = L.eval("GROUND")(cx, cy)
    e = [float(v) for v in o.get("olho", "0,620,620").split(",")]
    eye, tgt = (cx + e[0], cy + e[1], cz + e[2]), (cx, cy, cz + float(o.get("alt", 30)))
    look(L, eye, tgt)
    for _ in range(12):
        L.execute("FRAME(0.05)")
    paint(L, eye, tgt, int(o.get("w", 1200)), int(o.get("h", 675)), float(o.get("fov", 75))).save(sys.argv[1])
