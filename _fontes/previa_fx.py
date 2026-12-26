# Prévia dos efeitos fora do jogo: monta uma cena pequena, dispara cada efeito e pinta as partículas com as
# texturas do próprio GMod (lidas direto do .vpk, nada é gravado). Uma faixa de quadros por efeito.
#   python previa_fx.py saida.png quais=canhao,mosquete,agua,terra,ariete tempos=0.05,0.2,0.6,1.4 [w=420 h=300]
import sys, os, glob, struct, io
import numpy as np
from PIL import Image
import cena, render

BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..")
_idx = {}


def vpks():
    if _idx:
        return _idx
    for d in glob.glob(os.path.join(BASE, "sourceengine", "*_dir.vpk")) + glob.glob(os.path.join(BASE, "garrysmod", "*_dir.vpk")):
        f = open(d, "rb")
        _, ver, ts = struct.unpack("<III", f.read(12))
        hd = 28 if ver == 2 else 12
        f.seek(hd)
        b, p = f.read(ts), 0

        def z():
            nonlocal p
            e = b.index(b"\0", p)
            s = b[p:e].decode("latin1")
            p = e + 1
            return s
        while True:
            ext = z()
            if not ext:
                break
            while True:
                path = z()
                if not path:
                    break
                while True:
                    n = z()
                    if not n:
                        break
                    _, pre, arc, off, ln = struct.unpack("<IHHII", b[p:p + 16])
                    p += 18
                    if ext in ("vmt", "vtf"):
                        _idx.setdefault((path + "/" + n + "." + ext).lower(), (d, arc, off + (hd + ts if arc == 0x7fff else 0), ln, b[p:p + pre]))
                    p += pre
    return _idx


def ler(nome):
    d, arc, off, ln, pre = vpks()[nome.lower()]
    with open(d if arc == 0x7fff else d.replace("_dir.vpk", "_%03d.vpk" % arc), "rb") as f:
        f.seek(off)
        return pre + f.read(ln)


def vtf(b):
    hs, w, h = struct.unpack("<I", b[12:16])[0], *struct.unpack("<HH", b[16:20])
    fmt = struct.unpack("<I", b[52:56])[0]
    blk = {13: (8, b"DXT1"), 14: (16, b"DXT3"), 15: (16, b"DXT5"), 20: (8, b"DXT1")}.get(fmt)
    if blk:
        n = max(1, (w + 3) // 4) * max(1, (h + 3) // 4) * blk[0]
        cab = b"DDS " + struct.pack("<IIIIIII44x", 124, 0x81007, h, w, n, 0, 1) + struct.pack("<II4sIIIII", 32, 4, blk[1], 0, 0, 0, 0, 0) + struct.pack("<IIIII", 0x1000, 0, 0, 0, 0)
        return Image.open(io.BytesIO(cab + b[-n:])).convert("RGBA")
    bpp, modo = {0: (4, "RGBA"), 12: (4, "BGRA"), 2: (3, "RGB"), 3: (3, "BGR"), 16: (4, "BGRX")}[fmt]
    d = np.frombuffer(b[-w * h * bpp:], np.uint8).reshape(h, w, bpp)
    if modo.startswith("BGR"):
        d = np.concatenate([d[..., 2::-1], d[..., 3:]], 2)
    if bpp == 3 or modo == "BGRX":
        d = np.concatenate([d[..., :3], np.full((h, w, 1), 255, np.uint8)], 2)
    return Image.fromarray(d, "RGBA")


SPR = {}


def sprite(nome):
    """(imagem 64x64 em float, soma na tela?)"""
    if nome not in SPR:
        import re
        t = ler("materials/" + nome + ".vmt").decode("latin1").lower()
        m = re.search(r'"?\$basetexture"?\s+"?([^"\s]+)', t)
        im = vtf(ler("materials/" + m.group(1).replace("\\", "/").replace(".vtf", "") + ".vtf"))
        SPR[nome] = (np.array(im.resize((64, 64)), float), bool(re.search(r'\$additive"?\s+"?1', t)))
    return SPR[nome]


def particulas(L, img, eye, tgt, fov, zmin=6):
    """por cima do quadro pronto; sem profundidade contra o cenário, que basta para julgar forma e cor"""
    H, W = img.shape[:2]
    cam = render.Cam(eye, tgt, fov, W, H)
    l = []
    for q in L.globals().PLIVE.values():
        r = np.array([q.p.x, q.p.y, q.p.z]) - cam.eye
        z = r @ cam.f
        if z > zmin:
            l.append((z, q, r))
    l.sort(key=lambda e: -e[0])
    for z, q, r in l:
        k = q.age / q.life
        s = (q.s0 + (q.s1 - q.s0) * k) * cam.k / z
        al = (q.a0 + (q.a1 - q.a0) * k) / 255
        x, y = W / 2 + cam.k * (r @ cam.r) / z, H / 2 - cam.k * (r @ cam.u) / z
        if s < 0.15 or al < 0.004:
            continue
        tx, som = sprite(q.m)
        larg, ang, comp = s, q.roll, s
        if q.l0 > 0:
            v = np.array([q.v.x, q.v.y, q.v.z])
            vx, vy = v @ cam.r, -(v @ cam.u)
            ang, comp, larg = np.arctan2(vy, vx) + np.pi / 2, max(s, (q.l0 + (q.l1 - q.l0) * k) * cam.k / z), max(s, 0.6)
        R = int(max(larg, comp) * 1.45) + 1
        a, b, c, d = max(0, int(x) - R), min(W, int(x) + R + 1), max(0, int(y) - R), min(H, int(y) + R + 1)
        if a >= b or c >= d:
            continue
        X, Y = np.arange(a, b) + 0.5 - x, (np.arange(c, d) + 0.5 - y)[:, None]
        co, si = np.cos(ang), np.sin(ang)
        u, w = (X * co + Y * si) / larg * 0.5 + 0.5, (-X * si + Y * co) / comp * 0.5 + 0.5
        m = (u >= 0) & (u < 1) & (w >= 0) & (w < 1)
        if not m.any():
            continue
        t = tx[(w[m] * 64).astype(int), (u[m] * 64).astype(int)]
        cor = t[:, :3] * np.array([q.r, q.gr, q.b]) / 255
        A = (t[:, 3] / 255 * al)[:, None]
        S = img[c:d, a:b]
        S[m] = np.minimum(255, S[m] + cor * al) if som else S[m] * (1 - A) + cor * A
    return len(l)


# x, y em volta da ponte da vitrine (AX, AY = primeira casa de água da travessia)
CASOS = {
    "canhao": ("FX.Muzzle(P(-6, -8, 33), Vector(1, 0, 0.06), true, P(-6, -8, 0).z)", (-6, -8), (60, -190, 90)),
    "mosquete": ("for k = 0, 2 do FX.Muzzle(P(-6 + k * 0.2, -8 - k * 0.9, 47), Vector(1, 0, 0.04), false) end", (-6, -8.5), (40, -150, 80)),
    "agua": ("local p = P(-3, AN / 2, 0) FX.Splash(p, 10, true)", (-3, "AN / 2"), (60, -200, 110)),
    "gotas": ("local p = P(-3, AN / 2, 0) FX.Struck('water', p.x, p.y, p.z, 1, 0, 0.6) FX.Struck('water', p.x + 40, p.y, p.z, 1, 0, 2)", (-3, "AN / 2"), (60, -140, 80)),
    "terra": ("local p = P(-6, -8, 0) FX.Crater(p.x, p.y, p.z)", (-6, -8), (60, -200, 110)),
    "ariete": ("local p = P(-6, -8, 36) FX.Breach(p.x, p.y, p.z, -1, 0, false, false)", (-6, -8), (60, -190, 80)),
    "muro": ("local p = P(-6, -8, 46) FX.Breach(p.x, p.y, p.z, -1, 0, true, true)", (-6, -8), (60, -190, 80)),
    "aco": ("FX.Sparks(P(-6, -8, 38), 7, 1, 0) local p = P(-6, -9, 38) FX.Blood(p.x, p.y, p.z, 1, 0, 3) p = P(-6, -7, 20) FX.Glint(p.x, p.y, p.z, 5, 6)", (-6, -8), (30, -110, 60)),
    "flecha": ("for k, t in ipairs({'soil', 'stone', 'wood'}) do local p = P(-7 + k * 0.7, -8, 4) FX.Struck(t, p.x, p.y, p.z, 1, 0, 0.6) FX.Struck(t, p.x, p.y + 60, p.z, 1, 0, 2) end", (-6, -8), (30, -120, 70)),
    "navio": ("C_EVENT({'proj', 'ball', NAV.id, NAV.x, NAV.y, ALV.id, ALV.x, ALV.y, 0.7})", (-7, "AN / 2 + 1"), (150, 330, 170)),
    "fogo": ("CASA.hp = CASA.maxhp * 0.2", (-6, -9), (230, -260, 200)),
    "queda": ("M.blds[CASA.id] = nil NEXT = 0", (-6, -9), (230, -260, 200)),
}

if __name__ == "__main__":
    o = dict(a.split("=") for a in sys.argv[2:])
    import re
    src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cena_140.py"), encoding="utf-8").read()
    fin = re.search(r'fin = "(.*)"\n', src).group(1)
    import cena_140
    w, h = int(o.get("w", 420)), int(o.get("h", 300))
    tempos = [float(t) for t in o.get("tempos", "0.05,0.2,0.6,1.4").split(",")]
    quais = o.get("quais", ",".join(CASOS)).split(",")
    L = cena.boot(0.05, 2, int(o.get("seed", 7)), W=120, H=100, mount=0, water=1, prep=fin + cena_140.PREP)
    L.execute("FX = SK.FX function P(x, y, z) local X, Y = AX + 0.5 + x, AY + 0.5 + y return Vector(G0.ox + X * 48, G0.oy + Y * 48, G0:Height(X, Y) + (z or 0)) end")
    for _ in range(12):
        L.execute("FRAME(0.05)")
    folha = Image.new("RGB", (w * len(tempos), h * len(quais)))
    for j, q in enumerate(quais):
        lua, (ax, ay), e = CASOS[q]
        L.execute("PLIVE = {}")
        if q in ("fogo", "queda"):
            L.execute("if not CASA or not M.blds[CASA.id] then CASA = M:AddBuilding(1, CASAT or 'house', AX - 8, AY - 11, 0, true) end")
            for _ in range(8):
                L.execute("FRAME(0.05)")
        if q == "navio":
            L.execute("NAV = M:AddUnit(1, 'warship', AX - 7, AY + AN / 2 + 1) NAV.yaw = 0 ALV = M:AddUnit(2, 'transport', AX - 6, AY + AN / 2 + 5) ALV.yaw = 0.4")
            for _ in range(8):
                L.execute("FRAME(0.05)")
        c = L.eval("P(%s, %s, 20)" % (ax, ay))
        tgt = (c.x, c.y, c.z)
        eye = (c.x + e[0], c.y + e[1], c.z + e[2])
        cena.look(L, eye, tgt)
        L.execute("FRAME(0.02)")
        L.execute(lua)
        t, npart = 0.0, []
        for i, alvo in enumerate(tempos):
            while t < alvo - 1e-6:
                L.execute("FRAME(0.025)")
                t += 0.025
            im = np.array(cena.paint(L, eye, tgt, w, h, 60, raio=300), float)
            npart.append(particulas(L, im, eye, tgt, 60))
            folha.paste(Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)), (i * w, j * h))
        print(q, "partículas por quadro:", npart, flush=True)
    folha.save(sys.argv[1])
