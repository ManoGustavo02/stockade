# Construções, muralhas, natureza e objetos do Stockade, em primitivas do construtor de malhas.
# Unidades do mundo (1 casa = 48). A frente das construções é +y. O chão (terra batida, horta)
# não entra aqui: o jogo estende por cima do terreno, para nada flutuar em ladeira.
import math, random
from malha import hsh, cross as vcross, norm as vnorm, sub as vsub, dot as vdot

PI = math.pi


# ------------------------------------------------------------------ peças básicas

def box(x0, y0, z0, x1, y1, z1, side, top=None, tint=False, **f):
    d = {"t": "box", "p": [x0, y0, z0, x1, y1, z1], "side": side}
    if top and top != side:
        d["top"] = top
    if tint:
        d["tint"] = True
    d.update(f)
    return d


def hexa(top4, bot4, top, side=None, bot=None, tint=False):
    d = {"t": "hexa", "h": [c for p in list(top4) + list(bot4) for c in p], "top": top}
    if side and side != top:
        d["side"] = side
    if bot and bot != (side or top):
        d["bot"] = bot
    if tint:
        d["tint"] = True
    return d


def cyl(c, a, r0, r1=None, side="timber", cap=None, n=8, tint=False, open_=False):
    d = {"t": "cyl", "c": list(c), "a": list(a), "r": [r0, r0 if r1 is None else r1], "n": n, "side": side}
    if cap and cap != side:
        d["cap"] = cap
    if tint:
        d["tint"] = True
    if open_:
        d["open"] = True
    return d


def ball(c, r, tile, n=(8, 5), seed=0, j=0.0, flat=False, top=None, lo=0, hi=1, tint=False):
    if not isinstance(r, (list, tuple)):
        r = (r, r, r)
    d = {"t": "ball", "c": list(c), "r": list(r), "tile": tile, "n": list(n)}
    if seed:
        d["seed"] = seed
    if j:
        d["j"] = j
    if flat:
        d["flat"] = True
    if top:
        d["top"] = top
    if lo:
        d["lo"] = lo
    if hi != 1:
        d["hi"] = hi
    if tint:
        d["tint"] = True
    return d


def quad(TL, TR, BR, BL, tile, tint=False, n=None, k=None, uv=None):
    """uv = (u0, v0, u1, v1): só um pedaço do desenho (para dobrar uma figura em várias faces)"""
    d = {"t": "quad", "q": [c for p in (TL, TR, BR, BL) for c in p], "tile": tile}
    if uv:
        d["uv"] = [round(c, 4) for c in uv]
    if k:
        d["k"] = list(k)
    if tint:
        d["tint"] = True
    if n:
        d["n"] = list(n)
    return d


def tuft(c, r, n, s, tile, seed, lo=-0.55):
    if not isinstance(r, (list, tuple)):
        r = (r, r, r)
    return {"t": "tuft", "c": list(c), "r": list(r), "n": n, "s": s, "tile": tile, "seed": seed, "lo": lo}


def beam(a, b, w, h, tile="timber", tint=False, end=None):
    """viga de a até b: w de largura, h de altura, o veio corre no comprimento"""
    d = vnorm(vsub(b, a))
    ref = (0, 0, 1) if abs(d[2]) < 0.95 else (0, 1, 0)
    s = vnorm(vcross(d, ref))
    u = vcross(s, d)

    def P(o, i, k):
        return tuple(o[m] + s[m] * i * w / 2 + u[m] * k * h / 2 for m in range(3))
    T = [P(a, 1, 1), P(a, -1, 1), P(b, -1, 1), P(b, 1, 1)]
    B = [P(a, 1, -1), P(a, -1, -1), P(b, -1, -1), P(b, 1, -1)]
    return hexa(T, B, tile, tile, None, tint)


def merge(*ls):
    out = []
    for l in ls:
        out += l if isinstance(l, list) else [l]
    return out


def moved(P, dx=0, dy=0, dz=0, yaw=0):
    """copia peças girando em torno da origem e deslocando (caixa girada vira bloco torto)"""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

    def V(x, y, z):
        return (x * c - y * s + dx, x * s + y * c + dy, z + dz)

    def R(x, y, z):
        return (x * c - y * s, x * s + y * c, z)
    out = []
    for d in P:
        d = dict(d)
        t = d["t"]
        if t == "box":
            x0, y0, z0, x1, y1, z1 = d["p"]
            if yaw % 360 == 0:
                d["p"] = [x0 + dx, y0 + dy, z0 + dz, x1 + dx, y1 + dy, z1 + dz]
            else:
                T = [V(x1, y1, z1), V(x1, y0, z1), V(x0, y0, z1), V(x0, y1, z1)]
                B = [V(x1, y1, z0), V(x1, y0, z0), V(x0, y0, z0), V(x0, y1, z0)]
                d = hexa(T, B, d.get("top") or d["side"], d["side"], None, d.get("tint", False))
        elif t == "hexa":
            h = d["h"]
            d["h"] = [c2 for k in range(8) for c2 in V(*h[k * 3:k * 3 + 3])]
        elif t == "quad":
            h = d["q"]
            d["q"] = [c2 for k in range(4) for c2 in V(*h[k * 3:k * 3 + 3])]
            if d.get("n"):
                d["n"] = list(R(*d["n"]))
        elif t == "cloth":
            p = d["p"]
            d["p"] = list(V(p[0], p[1], p[2])) + [p[3], p[4]]
        else:
            d["c"] = list(V(*d["c"]))
            if t == "cyl":
                d["a"] = list(R(*d["a"]))
        out.append(d)
    return out


# ------------------------------------------------------------------ fachadas

class Face:
    """uma parede vertical: u corre na horizontal, z para cima, 'o' é a distância para fora"""

    def __init__(self, side, at):
        self.s, self.at = side, at

    def p(self, u, z, o=0.0):
        if self.s == "+y":
            return (u, self.at + o, z)
        if self.s == "-y":
            return (u, self.at - o, z)
        if self.s == "+x":
            return (self.at + o, u, z)
        return (self.at - o, u, z)

    def flip(self):
        # olhando de fora, a direita é +u em -y e +x; é -u em +y e -x
        return self.s in ("+y", "-x")

    def quad(self, u0, z0, u1, z1, o, tile, tint=False):
        l, r = (u1, u0) if self.flip() else (u0, u1)
        return quad(self.p(l, z1, o), self.p(r, z1, o), self.p(r, z0, o), self.p(l, z0, o), tile, tint)

    def slab(self, u0, z0, u1, z1, o0, o1, side, top=None, tint=False):
        a, b = self.p(u0, z0, o0), self.p(u1, z1, o1)
        return box(min(a[0], b[0]), min(a[1], b[1]), z0, max(a[0], b[0]), max(a[1], b[1]), z1, side, top, tint)

    def beam(self, u0, z0, u1, z1, w=5, d=4, tile="timber", o=0.5):
        """viga rente à parede (w de largura na fachada, d de saliência)"""
        a, b = self.p(u0, z0, o), self.p(u1, z1, o)
        if abs(u0 - u1) < 0.01:
            return self.slab(u0 - w / 2, min(z0, z1), u0 + w / 2, max(z0, z1), o - d / 2, o + d / 2, tile)
        return beam(a, b, d, w, tile)


def door(F, u, z0, w, h, frame="timber", step=True, tile="door"):
    """porta encaixada: batentes, verga, folha recuada e soleira de pedra"""
    P = [F.quad(u - w / 2, z0, u + w / 2, z0 + h, 0.7, tile)]
    P.append(F.slab(u - w / 2 - 4, z0, u - w / 2, z0 + h + 4, -1, 2.6, frame))
    P.append(F.slab(u + w / 2, z0, u + w / 2 + 4, z0 + h + 4, -1, 2.6, frame))
    P.append(F.beam(u - w / 2 - 6, z0 + h + 2, u + w / 2 + 6, z0 + h + 2, 5, 4, frame, 1.4))
    if step:
        P.append(F.slab(u - w / 2 - 5, 0, u + w / 2 + 5, z0, 0, 12, "stone_d", "stone_top"))
    return P


def window(F, u, z, w, h, shutters=True, frame="timber", lit=False, box_=False):
    """janela com caixilho, peitoril e folhas abertas presas na parede. z = centro"""
    P = [F.quad(u - w / 2, z - h / 2, u + w / 2, z + h / 2, 0.7, "window_lit" if lit else "window")]
    for s in (-1, 1):
        P.append(F.slab(u + s * (w / 2 + 1) - 1.4, z - h / 2 - 2, u + s * (w / 2 + 1) + 1.4, z + h / 2 + 2, -1, 2, frame))
    P.append(F.beam(u - w / 2 - 3, z + h / 2 + 1.4, u + w / 2 + 3, z + h / 2 + 1.4, 3, 3.4, frame, 1))
    P.append(F.beam(u - w / 2 - 4, z - h / 2 - 1.4, u + w / 2 + 4, z - h / 2 - 1.4, 3, 5, frame, 1.8))
    if shutters:
        sw = w / 2
        for s in (-1, 1):
            c = u + s * (w / 2 + 2.6 + sw / 2)
            P.append(F.slab(c - sw / 2, z - h / 2, c + sw / 2, z + h / 2, 0, 1.8, "planks_d"))
    if box_:
        P.append(F.slab(u - w / 2 - 3, z - h / 2 - 9, u + w / 2 + 3, z - h / 2 - 3, 1, 7, "planks_d", "leafbed"))
    return P


def arch(F, u, z0, w, h, tile="planks_d", stone="stone", depth=4, bands=True, n=6):
    """porta em arco: folhas em tábuas seguindo a curva e aduelas de pedra em volta"""
    P = []
    r = w / 2
    zs = z0 + h - r
    for k in range(n):
        a, b = -r + w * k / n, -r + w * (k + 1) / n
        za, zb = zs + math.sqrt(max(0, r * r - a * a)), zs + math.sqrt(max(0, r * r - b * b))
        l, rr, zl, zr = (u + b, u + a, zb, za) if F.flip() else (u + a, u + b, za, zb)
        # começa pela base reta: assim a tábua fica em pé mesmo com o topo curvo
        P.append(quad(F.p(rr, z0, 0.6), F.p(l, z0, 0.6), F.p(l, zl, 0.6), F.p(rr, zr, 0.6), tile))
    if bands:
        for q in (0.22, 0.62):
            P.append(F.slab(u - r + 1, z0 + (h - r) * q + 4, u + r - 1, z0 + (h - r) * q + 8, 0, 1.6, "iron"))
        P.append(F.slab(u - 0.8, z0, u + 0.8, z0 + h - 1, 0, 1.2, "timber"))
    t = 8
    for s in (-1, 1):
        a, b = u + s * r, u + s * (r + t)
        P.append(F.slab(min(a, b), z0, max(a, b), zs, -1, depth, stone))
    m = 9
    for k in range(m):
        a0, a1 = PI * k / m, PI * (k + 1) / m
        q = []
        for (rad, o) in ((r + t + 1.5, depth + 0.6), (r, depth + 0.6)):
            q.append(F.p(u + math.cos(a0) * rad, zs + math.sin(a0) * rad, o))
            q.append(F.p(u + math.cos(a1) * rad, zs + math.sin(a1) * rad, o))
        b = []
        for (rad, o) in ((r + t + 1.5, -1), (r, -1)):
            b.append(F.p(u + math.cos(a0) * rad, zs + math.sin(a0) * rad, o))
            b.append(F.p(u + math.cos(a1) * rad, zs + math.sin(a1) * rad, o))
        if F.flip():
            P.append(hexa([q[0], q[1], q[3], q[2]], [b[0], b[1], b[3], b[2]], stone))
        else:
            P.append(hexa([q[1], q[0], q[2], q[3]], [b[1], b[0], b[2], b[3]], stone))
    return P


def sign_wall(F, u, z, s, kind):
    """placa presa na parede por duas cantoneiras de ferro"""
    P = [F.slab(u - s / 2, z - s / 2, u + s / 2, z + s / 2, 2, 5, "planks_d"),
         F.quad(u - s / 2, z - s / 2, u + s / 2, z + s / 2, 5.4, "sign_" + kind)]
    for q in (-1, 1):
        P.append(F.slab(u + q * s * 0.3 - 1.2, z + s / 2 - 1, u + q * s * 0.3 + 1.2, z + s / 2 + 4, 0, 6, "iron"))
    return P


def sign_hang(x, y, ztop, s, kind, drop=7):
    """placa pendurada de uma viga por duas correntes; virada para +y e -y"""
    z1 = ztop - drop
    P = [box(x - s / 2, y - 1.6, z1 - s, x + s / 2, y + 1.6, z1, "planks_d")]
    P.append(quad((x + s / 2, y + 1.9, z1), (x - s / 2, y + 1.9, z1), (x - s / 2, y + 1.9, z1 - s), (x + s / 2, y + 1.9, z1 - s), "sign_" + kind))
    P.append(quad((x - s / 2, y - 1.9, z1), (x + s / 2, y - 1.9, z1), (x + s / 2, y - 1.9, z1 - s), (x - s / 2, y - 1.9, z1 - s), "sign_" + kind))
    for q in (-1, 1):
        P.append(cyl((x + q * s * 0.36, y, z1 - 1), (0, 0, drop + 2), 0.8, None, "iron", None, 4))
    return P


def banner(F, u, ztop, w, h, o=3):
    """estandarte pendurado numa vara que sai da parede"""
    m = w * 0.74
    return [F.quad(u - w / 2, ztop - h, u + w / 2, ztop, o, "banner", True),
            F.quad(u - m / 2, ztop - h * 0.42 - m / 2, u + m / 2, ztop - h * 0.42 + m / 2, o + 0.3, "em1", True),
            F.beam(u - w / 2 - 3, ztop, u + w / 2 + 3, ztop, 2, 2, "timber", o)]


def emblema(c, s, off=0.35):
    """a insígnia do reino (cada cor tem a sua) num pano que corre em x: dos dois lados, sempre de frente"""
    x, y, z = c
    m = s / 2
    return [quad((x + m, y + off, z + m), (x - m, y + off, z + m), (x - m, y + off, z - m), (x + m, y + off, z - m), "em1", True, (0, 0.6, 0.6)),
            quad((x - m, y - off, z + m), (x + m, y - off, z + m), (x + m, y - off, z - m), (x - m, y - off, z - m), "em1", True, (0, 0.6, 0.6))]


def flag(x, y, z, pole=46, w=34, h=20):
    """mastro com bola; o pano é só o lugar dele ("cloth"): no jogo ele é tecido que ondula ao vento"""
    return [cyl((x, y, z), (0, 0, pole), 1.6, 1.1, "timber", None, 6),
            ball((x, y, z + pole + 1.5), 2.2, "rust", (6, 4)),
            {"t": "cloth", "p": [x, y, z + pole - 2, w, h]}]


def cloth_quads(x, y, zt, w, h):
    """o pano parado, para as prévias feitas fora do jogo"""
    return [quad((x + w, y, zt), (x, y, zt), (x, y, zt - h), (x + w, y, zt - h), "flag", True, (0, 0.6, 0.6))] + \
        emblema((x + w * 0.4, y, zt - h / 2), h * 0.82)


# ------------------------------------------------------------------ telhados

def gable_roof(x0, y0, x1, y1, ze, zr, tile, over=9, th=6, axis="x", end=None, wall=None, barge="timber", ridge="timber"):
    """duas águas com espessura, beiral, testeira e cumeeira. x0..y1 = paredes; ze = topo da parede."""
    P = []

    def V(a, b, z):
        return (a, b, z) if axis == "x" else (b, a, z)
    a0, a1, b0, b1 = (x0, x1, y0, y1) if axis == "x" else (y0, y1, x0, x1)
    bm = (b0 + b1) / 2
    half = (b1 - b0) / 2
    sl = (zr - ze) / half
    g0, g1 = a0 - over, a1 + over
    zl = ze - sl * over
    for s in (-1, 1):
        e = bm + s * (half + over)
        hi0, hi1 = V(g0, bm, zr + th), V(g1, bm, zr + th)
        lo0, lo1 = V(g0, e, zl + th), V(g1, e, zl + th)
        hb0, hb1 = V(g0, bm, zr), V(g1, bm, zr)
        lb0, lb1 = V(g0, e, zl), V(g1, e, zl)
        right = (s > 0) == (axis == "x")
        if right:
            P.append(hexa([hi1, hi0, lo0, lo1], [hb1, hb0, lb0, lb1], tile, tile, "planks_d"))
        else:
            P.append(hexa([hi0, hi1, lo1, lo0], [hb0, hb1, lb1, lb0], tile, tile, "planks_d"))
        if barge:
            for g in (g0 - 1, g1 + 1):
                P.append(beam(V(g, bm - s * 1, zr + th * 0.5), V(g, e, zl + th * 0.5 - 1), 3, th + 3, barge))
    if ridge == "roll":
        P.append(cyl(V(g0 - 2, bm, zr + th - 1), vsub(V(g1 + 2, bm, 0), V(g0 - 2, bm, 0)), 5.5, None, tile, "hay", 8))
    elif ridge:
        P.append(beam(V(g0 - 2, bm, zr + th), V(g1 + 2, bm, zr + th), 7, 4, ridge))
    if end:
        for g, s in ((a0, -1), (a1, 1)):
            t = 4
            top = V(g, bm, zr + 1)
            l, r = V(g, b0, ze - 1), V(g, b1, ze - 1)
            ti, li, ri = V(g - s * t, bm, zr + 1), V(g - s * t, b0, ze - 1), V(g - s * t, b1, ze - 1)
            if (s > 0) == (axis == "x"):
                P.append(hexa([top, top, r, l][::1] if False else [top, top, r, l], [ti, ti, ri, li], end))
            else:
                P.append(hexa([top, top, l, r], [ti, ti, li, ri], end))
    return P


def shed_roof(x0, y0, x1, y1, zb, zf, tile, over=9, th=5, rafters=4):
    """uma água: alta atrás (y0), baixa na frente (y1), com caibros aparentes por baixo"""
    sl = (zb - zf) / (y1 - y0)
    ya, yb = y0 - over, y1 + over
    za, ze = zb + sl * over, zf - sl * over
    T = [(x1 + over, ya, za + th), (x0 - over, ya, za + th), (x0 - over, yb, ze + th), (x1 + over, yb, ze + th)]
    B = [(p[0], p[1], p[2] - th) for p in T]
    P = [hexa(T, B, tile, "timber", "planks_d")]
    for k in range(rafters):
        x = x0 + (x1 - x0) * k / (rafters - 1)
        P.append(beam((x, ya + 2, za - 2.5), (x, yb - 2, ze - 2.5), 4, 5))
    for s in (x0 - over - 1, x1 + over + 1):
        P.append(beam((s, ya, za + th / 2), (s, yb, ze + th / 2), 3, th + 3))
    return P


def hip_roof(x0, y0, x1, y1, ze, zr, tile, over=8, th=5):
    """quatro águas até um ponto (ou uma cumeeira curta no eixo maior)"""
    xm, ym = (x0 + x1) / 2, (y0 + y1) / 2
    W, D = (x1 - x0) / 2, (y1 - y0) / 2
    rx, ry = max(0, W - D), max(0, D - W)
    a, b, c, d = (x0 - over, y0 - over), (x1 + over, y0 - over), (x1 + over, y1 + over), (x0 - over, y1 + over)
    A, B = (xm - rx, ym - ry), (xm + rx, ym + ry)
    drop = (zr - ze) / min(W, D) * over
    z = ze - drop

    def S(tl, tr, br, bl):
        T = [tl + (zr + th,), tr + (zr + th,), br + (z + th,), bl + (z + th,)]
        Bo = [tl + (zr,), tr + (zr,), br + (z,), bl + (z,)]
        return hexa(T, Bo, tile, tile, "planks_d")
    if rx >= ry:
        P = [S(B, A, d, c), S(A, B, b, a), S(A, A, a, d), S(B, B, c, b)]
    else:
        P = [S(B, B, d, c), S(A, A, b, a), S(A, B, a, d) if False else S(B, A, a, d), S(A, B, c, b)]
    for (p, q) in ((a, A), (b, B if rx >= ry else A), (c, B), (d, A if rx >= ry else B)):
        P.append(beam(p + (z + th,), q + (zr + th,), 4, 3, "timber"))
    return P


# ------------------------------------------------------------------ paredes

def timber_house(x0, y0, x1, y1, z0, z1, faces, plinth=10):
    """casa de enxaimel: base de pedra, reboco, e esqueleto de vigas montado em volta das aberturas.
    faces = {"+y": [(u, largura, altura_de_baixo, altura_de_cima, 'porta'|'janela')...], ...}"""
    P = [box(x0 - 3, y0 - 3, z0, x1 + 3, y1 + 3, z0 + plinth, "stone_d", "stone_top"),
         box(x0, y0, z0 + plinth, x1, y1, z1, "plaster")]
    zb = z0 + plinth
    for (px, py) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        P.append(box(px - 3.5, py - 3.5, zb, px + 3.5, py + 3.5, z1, "timber"))
    for side in ("+y", "-y", "+x", "-x"):
        F = Face(side, {"+y": y1, "-y": y0, "+x": x1, "-x": x0}[side])
        a, b = (x0, x1) if side[1] == "y" else (y0, y1)
        ops = sorted(faces.get(side, []), key=lambda o: o[0])
        P.append(F.beam(a, z1 - 3, b, z1 - 3, 6, 5))
        # travessa de baixo, interrompida nas portas
        cuts = [(o[0] - o[1] / 2 - 4, o[0] + o[1] / 2 + 4) for o in ops if o[4] == "porta"]
        u = a
        for (c0, c1) in cuts + [(b, b)]:
            if c0 - u > 2:
                P.append(F.beam(u, zb + 2.5, c0, zb + 2.5, 5, 4.4))
            u = c1
        # vãos livres entre as aberturas: poste no limite e uma escora diagonal quando há espaço
        edges = [a] + [e for o in ops for e in (o[0] - o[1] / 2 - 6, o[0] + o[1] / 2 + 6)] + [b]
        for k in range(0, len(edges), 2):
            l, r = edges[k], edges[k + 1]
            if k > 0:
                P.append(F.beam(l, zb + 4, l, z1 - 6, 4.6, 4))
            if k < len(edges) - 2:
                P.append(F.beam(r, zb + 4, r, z1 - 6, 4.6, 4))
            if r - l > 46:
                m = (l + r) / 2
                P.append(F.beam(m, zb + 4, m, z1 - 6, 4.6, 4))
                P.append(F.beam(l + 4, zb + 6, m - 3, z1 - 8, 4.4, 3.4))
                P.append(F.beam(r - 4, zb + 6, m + 3, z1 - 8, 4.4, 3.4))
            elif r - l > 14:
                up = (k // 2) % 2 == 0
                P.append(F.beam(l + 3, zb + 6 if up else z1 - 8, r - 3, z1 - 8 if up else zb + 6, 4.4, 3.4))
        for (u, w, o0, o1, kind) in ops:
            if kind == "porta":
                P += door(F, u, z0 + o0, w, o1 - o0)
            else:
                P += window(F, u, z0 + (o0 + o1) / 2, w, o1 - o0, True, "timber", False, kind == "janela+")
    return P


def merlon_row(a, b, z, w=10, gap=9, th=8, h=13, tile="stone", cap="stone_top"):
    """ameias ao longo de uma reta, com um parapeito baixo entre elas"""
    P = []
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    n = max(2, int((L + gap) // (w + gap)))
    step = (L - w) / (n - 1)

    def blk(t0, t1, z0, z1):
        if abs(uy) < 1e-6:
            x0, x1 = sorted((a[0] + ux * t0, a[0] + ux * t1))
            return box(x0, a[1] - th / 2, z0, x1, a[1] + th / 2, z1, tile, cap)
        y0, y1 = sorted((a[1] + uy * t0, a[1] + uy * t1))
        return box(a[0] - th / 2, y0, z0, a[0] + th / 2, y1, z1, tile, cap)
    P.append(blk(0, L, z, z + 5))
    for k in range(n):
        P.append(blk(k * step, k * step + w, z + 5, z + 5 + h))
    return P


def merlon_ring(cx, cy, r, z, n, w=9, th=6, h=12):
    P = []
    for k in range(n):
        t = (k + 0.5) / n * 2 * PI
        P += moved([box(-th / 2, -w / 2, 0, th / 2, w / 2, h, "stone", "stone_top")],
                   cx + math.cos(t) * r, cy + math.sin(t) * r, z, math.degrees(t))
    return P


def corbels(cx, cy, r, z, n, out=6, h=9, w=5):
    """cachorros de pedra segurando o passadiço de uma torre redonda"""
    P = []
    for k in range(n):
        t = k / n * 2 * PI
        P += moved([hexa([(out, w / 2, h), (out, -w / 2, h), (-2, -w / 2, h), (-2, w / 2, h)],
                         [(0, w / 2, 0), (0, -w / 2, 0), (-2, -w / 2, 0), (-2, w / 2, 0)], "stone_d")],
                   cx + math.cos(t) * r, cy + math.sin(t) * r, z, math.degrees(t))
    return P


def torch(F, u, z):
    a, b = F.p(u, z, 0), F.p(u, z + 8, 7)
    return [beam(a, b, 1.8, 1.8), cyl(b, (0, 0, 4), 1.8, 2.6, "iron", "coal", 6)]


# ------------------------------------------------------------------ objetos de cena

def barrel(x, y, z, r=7, h=19, top="planks_h"):
    return [cyl((x, y, z), (0, 0, h / 2), r * 0.84, r, "planks", None, 10),
            cyl((x, y, z + h / 2), (0, 0, h / 2), r, r * 0.84, "planks", top, 10),
            cyl((x, y, z + h * 0.2), (0, 0, 1.8), r * 0.97, None, "iron", None, 10),
            cyl((x, y, z + h * 0.72), (0, 0, 1.8), r * 0.98, None, "iron", None, 10)]


def crate(x, y, z, s=16, h=14, yaw=0):
    P = [box(-s / 2, -s / 2, 0, s / 2, s / 2, h, "planks", "planks_h")]
    for q in (-1, 1):
        for e in (-1, 1):
            P.append(box(q * s / 2 - 1.2, e * s / 2 - 1.2, 0, q * s / 2 + 1.2, e * s / 2 + 1.2, h + 0.6, "timber"))
    return moved(P, x, y, z, yaw)


def log(x, y, z, L, r, yaw=0, tile="bark"):
    return moved([cyl((-L / 2, 0, 0), (L, 0, 0), r, r * 0.96, tile, "logend", 9)], x, y, z, yaw)


def logpile(x, y, L, r, base, yaw=0):
    """pilha de toras deitadas, encaixadas uma na outra"""
    P = []
    for row in range(base):
        for k in range(base - row):
            P += log(0, (k - (base - row - 1) / 2) * r * 2.02, r + row * r * 1.74, L * (0.94 + hsh(row, k, L) * 0.1), r)
    for s in (-1, 1):
        for q in (-1, 1):
            P.append(cyl((q * L * 0.3, s * (base * r + 1.5), 0), (0, 0, r * 2.6), 1.6, 1.3, "pole", None, 6))
    return moved(P, x, y, 0, yaw)


def wheel(c, r, w, ax=(0, 1, 0), spokes=6, tile="timber"):
    """roda de carroça: aro, cubo e raios"""
    a = vnorm(ax)
    ref = (0, 0, 1)
    u = vnorm(vcross(ref, a))
    v = vcross(a, u)
    P = []
    n = 12
    for k in range(n):
        t0, t1 = k / n * 2 * PI, (k + 1) / n * 2 * PI

        def Q(rad, t, s):
            return tuple(c[m] + (u[m] * math.cos(t) + v[m] * math.sin(t)) * rad + a[m] * s * w / 2 for m in range(3))
        P.append(hexa([Q(r, t0, 1), Q(r, t0, -1), Q(r, t1, -1), Q(r, t1, 1)],
                      [Q(r * 0.8, t0, 1), Q(r * 0.8, t0, -1), Q(r * 0.8, t1, -1), Q(r * 0.8, t1, 1)], "iron", tile))
    for k in range(spokes // 2):
        t = k / spokes * 2 * PI
        e = tuple((u[m] * math.cos(t) + v[m] * math.sin(t)) * r * 0.84 for m in range(3))
        P.append(beam(tuple(c[m] - e[m] for m in range(3)), tuple(c[m] + e[m] for m in range(3)), w * 0.6, w * 0.6, tile))
    P.append(cyl(tuple(c[m] - a[m] * w * 0.8 for m in range(3)), tuple(a[m] * w * 1.6 for m in range(3)), r * 0.24, None, tile, "iron", 8))
    return P


def bale(x, y, z, L=26, w=15, h=14, yaw=0):
    P = [box(-L / 2, -w / 2, 0, L / 2, w / 2, h, "hay")]
    for q in (-0.28, 0.28):
        P.append(box(L * q - 0.8, -w / 2 - 0.4, 0, L * q + 0.8, w / 2 + 0.4, h + 0.4, "rope"))
    return moved(P, x, y, z, yaw)


def sack(x, y, z, r=7, seed=1):
    return [ball((x, y, z + r * 0.9), (r, r * 0.86, r * 1.05), "canvas", (8, 5), seed, 0.06),
            cyl((x, y, z + r * 1.75), (0, 0, 3), 1.6, 2.6, "canvas", None, 6)]


def rocks(x, y, spread, n, seed, tile="rock", top="rock_top", r0=7, r1=12):
    r = random.Random(seed)
    P = []
    for k in range(n):
        a, d = r.random() * 6.28, spread * math.sqrt(r.random())
        s = r.uniform(r0, r1)
        P.append(ball((x + math.cos(a) * d, y + math.sin(a) * d, s * 0.35), (s, s * r.uniform(0.75, 1), s * r.uniform(0.6, 0.85)),
                      tile, (7, 4), seed * 7 + k + 1, 0.17, True, top))
    return P


def N_boulder(seed):
    """matacão: um bloco grande meio enterrado, com lascas e musgo em cima"""
    r = random.Random(seed)
    P = [ball((r.uniform(-3, 3), r.uniform(-3, 3), 14), (25, 22, 27), "rock", (9, 6), seed, 0.17, True, "rock_top")]
    for k in range(3):
        a = r.random() * 6.28
        s = r.uniform(9, 14)
        P.append(ball((math.cos(a) * 19, math.sin(a) * 18, s * 0.35), (s, s * 0.86, s * 0.95), "rock", (7, 5), seed + k + 3, 0.18, True, "rock_top"))
    return P


def rail_fence(a, b, n, h=26, z=0):
    """cerca de paus: mourões redondos e duas varas"""
    P = []
    for k in range(n + 1):
        t = k / n
        x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        P.append(cyl((x, y, z - 2), (0, 0, h + 2), 2.4, 2, "pole", None, 6))
    for q in (0.42, 0.84):
        P.append(cyl((a[0], a[1], z + h * q), (b[0] - a[0], b[1] - a[1], 0), 1.5, None, "pole", None, 5))
    return P


def axe_prop(x, y, z, yaw=0, lean=0):
    """machado cravado no cepo: o fio entra na madeira e o cabo sobe inclinado"""
    P = [beam((-2.6, 0, 5.6), (21, 0, 12.6), 1.7, 2.3, "pole"),
         hexa([(1.8, 0.95, 7.8), (1.8, -0.95, 7.8), (-2.2, -0.95, 7), (-2.2, 0.95, 7)], [(4.2, 0.14, -1.4), (4.2, -0.14, -1.4), (-3.8, -0.14, -2.4), (-3.8, 0.14, -2.4)], "iron", "steel")]
    return moved(P, x, y, z, yaw)


# ------------------------------------------------------------------ construções

def B_keep():
    W = 288
    P = []
    a, b = 54, W - 54
    # cortina de muralha entre as torres
    P.append(hexa([(b + 2, b + 2, 14), (b + 2, a - 2, 14), (a - 2, a - 2, 14), (a - 2, b + 2, 14)],
                  [(b + 10, b + 10, -2), (b + 10, a - 10, -2), (a - 10, a - 10, -2), (a - 10, b + 10, -2)], "stone_top", "stone_d"))
    P.append(box(a, a, 12, b, b, 138, "stone", "stone_top"))
    P.append(box(a - 4, a - 4, 130, b + 4, b + 4, 138, "stone_d", "stone_top"))
    for (p, q) in (((a, b + 1), (b, b + 1)), ((a, a - 1), (b, a - 1)), ((a - 1, a), (a - 1, b)), ((b + 1, a), (b + 1, b))):
        P += merlon_row(p, q, 138, 11, 9, 8, 13)
    # torre de menagem no centro
    c0, c1 = 92, W - 92
    P.append(box(c0, c0 - 6, 138, c1, c1 - 6, 214, "stone", "stone_top"))
    P.append(box(c0 - 4, c0 - 10, 206, c1 + 4, c1 - 2, 214, "stone_d", "stone_top"))
    for k in range(5):
        x = c0 + 6 + k * (c1 - c0 - 12) / 4
        P.append(box(x - 3, c1 - 6, 196, x + 3, c1 - 1, 206, "stone_d"))
    P += hip_roof(c0 + 2, c0 - 4, c1 - 2, c1 - 8, 220, 278, "slate", 10, 5)
    for (x, y) in ((c0 + 4, c0 - 2), (c1 - 4, c0 - 2), (c0 + 4, c1 - 10), (c1 - 4, c1 - 10)):
        P.append(box(x - 4, y - 4, 214, x + 4, y + 4, 222, "timber"))
    Fm = Face("+y", c1 - 6)
    for x in (c0 + 24, c1 - 24):
        P += window(Fm, x, 176, 13, 22, False, "stone_d", True)
    # torres redondas nos cantos
    for k, (cx, cy) in enumerate(((a, a), (b, a), (a, b), (b, b))):
        P.append(cyl((cx, cy, -2), (0, 0, 22), 41, 35, "stone_d", None, 16))
        P.append(cyl((cx, cy, 20), (0, 0, 158), 34, 32, "stone", None, 16))
        P += corbels(cx, cy, 32, 168, 16, 6, 10, 5)
        P.append(cyl((cx, cy, 178), (0, 0, 12), 38.5, None, "stone", "stone_top", 16))
        P += merlon_ring(cx, cy, 35.5, 190, 11, 11, 6, 12)
        P.append(cyl((cx, cy, 190), (0, 0, 22), 27, None, "stone", None, 14))
        P.append(cyl((cx, cy, 208), (0, 0, 62), 36, 0.5, "slate", None, 16, open_=False))
        P.append(ball((cx, cy, 271), 2.6, "rust", (6, 4)))
        ox, oy = (-1 if cx < W / 2 else 1), (-1 if cy < W / 2 else 1)
        for z in (70, 130):
            F = Face("+y" if oy > 0 else "-y", cy + oy * 33.2)
            P.append(F.quad(cx - 4, z - 14, cx + 4, z + 14, 0.8, "slit"))
            F = Face("+x" if ox > 0 else "-x", cx + ox * 33.2)
            P.append(F.quad(cy - 4, z - 14, cy + 4, z + 14, 0.8, "slit"))
    # portaria saliente
    g0, g1 = W / 2 - 44, W / 2 + 44
    P.append(box(g0, b - 4, 0, g1, b + 22, 112, "stone", "stone_top"))
    P.append(box(g0 - 3, b - 4, 0, g1 + 3, b + 25, 12, "stone_d", "stone_top"))
    P.append(box(g0 - 3, b - 4, 106, g1 + 3, b + 25, 113, "stone_d", "stone_top"))
    P += merlon_row((g0 - 1, b + 21), (g1 + 1, b + 21), 113, 11, 9, 8, 12)
    Fg = Face("+y", b + 22)
    P += arch(Fg, W / 2, 2, 46, 68, "planks_d", "stone_d", 5)
    for x in (W / 2 - 33, W / 2 + 33):
        P += torch(Fg, x, 52)
    Fc = Face("+y", b)
    for x in (a + 42, b - 42):
        if abs(x - W / 2) > 46:
            P += window(Fc, x, 96, 12, 20, False, "stone_d", True)
    P += banner(Fg, W / 2 - 22, 104, 15, 30, 4)
    P += banner(Fg, W / 2 + 22, 104, 15, 30, 4)
    for (side, at) in (("-y", a), ("+x", b), ("-x", a)):
        F = Face(side, at)
        for u in (W / 2 - 34, W / 2 + 34):
            P += window(F, u, 92, 12, 20, False, "stone_d")
        P += banner(F, W / 2, 124, 26, 54, 3)
    # degraus e estandarte no alto
    P.append(box(W / 2 - 32, b + 22, -2, W / 2 + 32, b + 36, 2.5, "stone_d", "stone_top"))
    P += flag(W / 2, W / 2 - 6, 282, 54, 46, 26)
    return P


def B_house(kind=0):
    x0, y0, x1, y1 = 26, 34, 118, 106
    P = timber_house(x0, y0, x1, y1, -2, 60, {
        "+y": [(50, 20, 10, 46, "porta"), (90, 16, 26, 44, "janela+")],
        "-y": [(72, 16, 26, 44, "janela")],
        "+x": [(72, 14, 26, 44, "janela")],
        "-x": [(70, 14, 26, 44, "janela")]})
    if kind == 0:
        P += gable_roof(x0, y0, x1, y1, 60, 106, "thatch", 10, 8, "x", "plaster", ridge="roll")
    else:
        P += gable_roof(x0, y0, x1, y1, 60, 104, "shingle", 9, 5, "x", "planks")
    for s, at in (("+x", x1), ("-x", x0)):
        F = Face(s, at)
        # o pendural do frontão para na janelinha: um toco embaixo, outro em cima, nunca na frente do vidro
        P.append(F.beam(70, 60, 70, 70.5, 5, 4, "timber", 0.6))
        P.append(F.beam(70, 85.5, 70, 98, 5, 4, "timber", 0.6))
        P += window(F, 70 + 0.01, 78, 10, 12, False)
    # chaminé de pedra encostada no telhado de trás
    P.append(box(88, 40, 60, 104, 56, 122, "stone_d", "stone_top"))
    P.append(box(86, 38, 116, 106, 58, 121, "stone", "stone_top"))
    P.append(cyl((96, 48, 121.5), (0, 0, 6), 4.6, 4, "stone_d", "dark", 10))
    # lenha empilhada, barril e banco
    P += logpile(131, 62, 26, 4, 3, 90)
    P += barrel(22, 116, -1, 7, 18)
    P.append(box(70, 110, 9, 104, 118, 11.5, "planks_h"))
    for x in (74, 98):
        P.append(box(x, 111, -2, x + 3, 117, 9, "timber"))
    return P


def B_lumbercamp():
    P = []
    for (x, y) in ((24, 24), (120, 24), (24, 92), (120, 92)):
        h = 76 if y < 50 else 60
        P.append(box(x - 4, y - 4, -4, x + 4, y + 4, h, "timber"))
        P.append(box(x - 6, y - 6, -4, x + 6, y + 6, 5, "stone_d", "stone_top"))
        s = 1 if x < 72 else -1
        P.append(beam((x, y, h - 24), (x + s * 18, y, h - 3), 4, 4))
    P.append(beam((16, 24, 74), (128, 24, 74), 6, 7))
    P.append(beam((16, 92, 58), (128, 92, 58), 6, 7))
    P += shed_roof(22, 22, 122, 94, 80, 64, "shingle", 10, 5, 5)
    P += logpile(72, 56, 78, 8, 4)
    P += sign_hang(72, 92, 55, 28, "axe", 5)
    # cepo com machado, cavalete com tora e tábuas serradas
    P.append(cyl((26, 122, -2), (0, 0, 15), 9, 8.4, "bark", "logend", 10))
    P += axe_prop(26, 122, 14, 200)
    P += [beam((104, 112, 0), (112, 112, 20), 3, 3), beam((112, 112, 0), (104, 112, 20), 3, 3),
          beam((128, 112, 0), (136, 112, 20), 3, 3), beam((136, 112, 0), (128, 112, 20), 3, 3)]
    P += log(120, 112, 21, 44, 5)
    for k in range(4):
        P.append(box(56 + k % 2 * 2, 110 + k % 2, k * 3, 92 + k % 2 * 2, 128 + k % 2, k * 3 + 2.4, "planks_h"))
    return P


def B_minecamp():
    P = []
    for (x, y) in ((22, 22), (122, 22), (22, 84), (122, 84)):
        h = 74 if y < 50 else 58
        P.append(box(x - 4, y - 4, -4, x + 4, y + 4, h, "timber"))
        s = 1 if x < 72 else -1
        P.append(beam((x, y, h - 22), (x + s * 17, y, h - 3), 4, 4))
    P.append(beam((14, 22, 72), (130, 22, 72), 6, 7))
    P.append(beam((14, 84, 56), (130, 84, 56), 6, 7))
    P += shed_roof(20, 20, 124, 86, 78, 62, "planks_h", 10, 5, 5)
    P += sign_hang(72, 84, 53, 28, "pick", 5)
    # montes separados: pedra de um lado, minério do outro
    P += rocks(44, 48, 17, 7, 5, "rock", "rock_top", 8, 13)
    P += rocks(100, 46, 15, 7, 9, "ore", "ore", 7, 12)
    P.append(ball((100, 46, 12), (9, 8, 8), "rust", (7, 4), 31, 0.2, True))
    # trilho e vagonete
    for x in (80, 100):
        P.append(beam((x - 4, 100, 1.4), (x - 4, 142, 1.4), 2, 2.4, "iron"))
    for y in (104, 116, 128, 140):
        P.append(box(70, y - 2.4, -1, 102, y + 2.4, 1, "timber"))
    P.append(hexa([(102, 136, 30), (102, 104, 30), (70, 104, 30), (70, 136, 30)],
                  [(97, 132, 10), (97, 108, 10), (75, 108, 10), (75, 132, 10)], "ore", "planks_h"))
    P.append(box(69, 103, 27, 103, 106, 31, "iron"))
    P.append(box(69, 134, 27, 103, 137, 31, "iron"))
    P += rocks(86, 120, 9, 4, 12, "ore", "rust", 5, 7)
    P[-4:] = moved(P[-4:], 0, 0, 27)
    for y in (111, 129):
        for x in (75, 97):
            P.append(cyl((x - 2, y, 7), (4, 0, 0), 5.5, None, "iron", "iron", 10))
    # lanterna e barril de pregos
    P += barrel(22, 116, -1, 7, 17, "iron")
    # picareta encostada no poste da frente
    P += [cyl((122, 101, -1), (0, -11.4, 36), 1.2, 1.1, "pole", None, 7), box(120, 89, 31.4, 124, 92.4, 35, "iron")]
    for q in (-1, 1):
        P += [cyl((122 + q * 1.5, 90.6, 33.4), (q * 6.5, 0.2, -0.8), 1.5, 1.1, "iron", None, 7), cyl((122 + q * 7.8, 90.8, 32.65), (q * 5.4, 0.5, -3), 1.12, 0.15, "steel", None, 7)]
    return P


def B_mill():
    P = []
    cx, cy = 72, 66
    P.append(cyl((cx, cy, -3), (0, 0, 27), 46, 42, "stone_d", "stone_top", 14))
    P.append(cyl((cx, cy, 24), (0, 0, 100), 39, 27, "plaster", None, 14))
    for k in range(7):
        t = k / 7 * 2 * PI + 0.22
        c, s = math.cos(t), math.sin(t)
        P.append(beam((cx + c * 39.4, cy + s * 39.4, 24), (cx + c * 27.4, cy + s * 27.4, 124), 4.4, 4))
    for (z, r) in ((58, 35.6), (92, 31.6)):
        P.append(cyl((cx, cy, z), (0, 0, 5), r + 0.6, r, "timber", None, 14))
    P.append(cyl((cx, cy, 121), (0, 0, 6), 31, None, "timber", None, 14))
    P.append(cyl((cx, cy, 126), (0, 0, 46), 37, 1.5, "thatch", None, 14))
    P.append(ball((cx, cy, 172), 4, "hay", (7, 4)))
    # porta na base, janela no alto, varanda de madeira
    P.append(box(cx - 17, cy + 28, -4, cx + 17, cy + 45.4, 45, "stone_d", "stone_top"))
    F = Face("+y", cy + 45.4)
    P += door(F, cx, 2, 20, 36, "timber")
    P.append(hexa([(cx + 20, cy + 31, 55), (cx - 20, cy + 31, 55), (cx - 20, cy + 49, 46.5), (cx + 20, cy + 49, 46.5)], [(cx + 20, cy + 31, 51), (cx - 20, cy + 31, 51), (cx - 20, cy + 49, 42.5), (cx + 20, cy + 49, 42.5)], "thatch", "hay"))
    F2 = Face("+y", cy + 33.4)
    P += window(F2, cx, 80, 12, 14, False)
    # eixo das pás saindo do chapéu
    P.append(cyl((cx, cy + 18, 136), (0, 34, 0), 5, 4, "timber", "iron", 8))
    # sacos, fardo e placa no portal
    P += sack(116, 104, -1, 8, 3) + sack(128, 94, -1, 7.5, 5) + sack(121, 99, 13, 7, 8)
    P += bale(26, 116, -1, 26, 15, 14, 12)
    P += [box(104, 120, -4, 109, 125, 54, "timber"), box(135, 120, -4, 140, 125, 54, "timber"),
          beam((100, 122.5, 52), (144, 122.5, 52), 5, 5)]
    P += sign_hang(122, 122.5, 49.5, 24, "wheat", 4)
    return P


def SAILS():
    """pás do moinho: giram em torno do eixo Y"""
    P = [cyl((0, -6, 0), (0, 14, 0), 5.5, 4.5, "timber", "iron", 8)]
    for k in range(4):
        a = k * PI / 2
        c, s = math.cos(a), math.sin(a)

        def V(x, z, y=0):
            return (x * c - z * s, y, x * s + z * c)
        P.append(beam(V(0, 0, 2), V(0, 74, 2), 3.4, 3.4))
        q = [V(15, 72, 1.2), V(0.5, 72, 2.4), V(0.5, 20, 2.4), V(15, 20, 1.2)]
        P.append(quad(*q, "canvas", False, (0, 1, 0.3)))
        P.append(beam(V(15, 19, 1.6), V(15, 73, 1.6), 1.6, 1.6))
        for r in range(20, 74, 13):
            P.append(beam(V(-2, r, 3), V(16, r, 2), 1.6, 1.6))
    return P


def B_barracks():
    W = 192
    x0, y0, x1, y1 = 22, 30, 170, 122
    P = [box(x0 - 4, y0 - 4, -4, x1 + 4, y1 + 4, 8, "stone_d", "stone_top"),
         box(x0, y0, 8, x1, y1, 50, "stone", "stone_top"),
         box(x0 - 5, y0 - 5, 50, x1 + 5, y1 + 5, 94, "planks")]
    # andar de cima em balanço sobre barrotes
    for k in range(9):
        x = x0 + 2 + k * (x1 - x0 - 4) / 8
        P.append(box(x - 2.5, y1 - 2, 44, x + 2.5, y1 + 7, 50, "timber"))
    for (a, b) in (((x0 - 5, y1 + 5), (x1 + 5, y1 + 5)), ((x0 - 5, y0 - 5), (x1 + 5, y0 - 5))):
        for z in (52, 91):
            P.append(beam((a[0] - 2, a[1], z), (b[0] + 2, b[1], z), 5, 5))
    for s in (x0 - 5, x1 + 5):
        for z in (52, 91):
            P.append(beam((s, y0 - 5, z), (s, y1 + 5, z), 5, 5))
        for y in (y0 - 5, y1 + 5):
            P.append(box(s - 3.5, y - 3.5, 50, s + 3.5, y + 3.5, 94, "timber"))
    P += gable_roof(x0 - 5, y0 - 5, x1 + 5, y1 + 5, 94, 142, "shingle", 9, 5, "x", "planks_d")
    F = Face("+y", y1)
    P += arch(F, 96, 0, 34, 43, "planks_d", "stone_d", 4)
    P.append(F.slab(74, -4, 118, 0.5, 0, 12, "stone_d", "stone_top"))
    for x in (46, 146):
        P += window(F, x, 28, 12, 18, False, "stone_d")
    U = Face("+y", y1 + 5)
    for x in (44, 148):
        P += window(U, x, 72, 15, 18, True)
    P += sign_wall(U, 96, 72, 28, "swords")
    for x in (70, 122):
        P += banner(U, x, 88, 15, 32, 4)
    for s in ("+x", "-x"):
        G = Face(s, x1 + 5 if s == "+x" else x0 - 5)
        for y in (54, 98):
            P += window(G, y, 72, 13, 16, True)
    # armeiro com lanças e escudos
    P += [beam((20, 158, 24), (66, 158, 24), 3, 3), beam((20, 158, 6), (66, 158, 6), 3, 3)]
    for x in (21, 65):
        P.append(box(x - 2, 156, -2, x + 2, 160, 28, "timber"))
    for k in range(5):
        x = 27 + k * 8
        P.append(cyl((x, 164, -1), (0, -7, 58), 1, 0.9, "pole", None, 6))
        P.append(hexa([(x + 0.4, 156.4, 66), (x - 0.4, 156.4, 66), (x - 0.4, 156, 66), (x + 0.4, 156, 66)],
                      [(x + 2, 157.4, 57), (x - 2, 157.4, 57), (x - 2, 156.6, 57), (x + 2, 156.6, 57)], "steel"))
    # boneco de treino: poste, braço, corpo de palha com escudo
    P += [cyl((150, 158, -2), (0, 0, 34), 2.6, 2.4, "pole", None, 7), beam((130, 158, 35), (170, 158, 35), 3.4, 3.4, "pole"),
          cyl((150, 158, 20), (0, 0, 24), 8, 7, "canvas", "hay", 9), ball((150, 158, 50), (5.4, 5.4, 6.4), "canvas", (8, 5)),
          cyl((150, 158, 30), (0, 0, 2), 8.2, None, "rope", None, 9), cyl((150, 158, 40), (0, 0, 2), 7.6, None, "rope", None, 9)]
    P.append(quad((172, 161, 44), (160, 161, 44), (160, 161, 28), (172, 161, 28), "shield", True))
    P.append(quad((170.2, 161.3, 42), (161.8, 161.3, 42), (161.8, 161.3, 33.6), (170.2, 161.3, 33.6), "em1", True))
    P.append(box(160.5, 159.4, 30, 171.5, 160.6, 43, "planks_d"))
    return P


def target(x, y, yaw=0, arrows=3, seed=1):
    """alvo de palha trançada num cavalete, com flechas cravadas"""
    r = random.Random(seed)
    P = [cyl((0, -4, 27), (0, 7, 0), 17, None, "hay", "hay", 14)]
    P.append(quad((16, 3.5, 43), (-16, 3.5, 43), (-16, 3.5, 11), (16, 3.5, 11), "target"))
    P += [beam((-13, -2, -1), (-5, -6, 50), 3, 3), beam((13, -2, -1), (5, -6, 50), 3, 3), beam((0, -24, -1), (0, -7, 48), 3, 3),
          beam((-11, -4, 10), (11, -4, 10), 3, 3)]
    for k in range(arrows):
        a, d = r.random() * 6.28, r.random() * 9
        px, pz = math.cos(a) * d, 27 + math.sin(a) * d
        P.append(cyl((px, 3, pz), (r.uniform(-1.5, 1.5), 12, r.uniform(1, 3)), 0.45, None, "pole", None, 4))
        P.append(quad((px - 1.4, 11, pz + 3), (px + 1.4, 15.5, pz + 4), (px + 1.4, 15.5, pz + 1), (px - 1.4, 11, pz), "cloth", True))
    return moved(P, x, y, 0, yaw)


def B_range():
    P = []
    for (x, y) in ((22, 24), (96, 24), (170, 24), (22, 88), (170, 88)):
        P.append(box(x - 4, y - 4, -4, x + 4, y + 4, 66, "timber"))
        if y > 50:
            s = 1 if x < 96 else -1
            P.append(beam((x, y, 44), (x + s * 18, y, 63), 4, 4))
    P += [beam((14, 24, 66), (178, 24, 66), 6, 7), beam((14, 88, 66), (178, 88, 66), 6, 7)]
    P += gable_roof(20, 22, 172, 90, 68, 106, "thatch", 9, 8, "x", "planks", ridge="roll")
    P.append(box(24, 20, -3, 168, 24, 44, "planks_h"))
    P += sign_hang(96, 88, 62.5, 28, "bow", 5)
    # bancada com arcos pendurados e cestos de flechas
    P += [box(34, 32, 22, 92, 48, 25, "planks_h"), box(36, 34, -2, 40, 46, 22, "timber"), box(86, 34, -2, 90, 46, 22, "timber")]
    for x in (118, 134, 150):
        P += BOW(x, 26, 34)
    for (x, y) in ((48, 40), (66, 40)):
        P.append(cyl((x, y, 25), (0, 0, 11), 4.4, 5, "wicker", "dark", 8))
        for k in range(5):
            P.append(cyl((x + (k - 2) * 1.4, y + (k % 2) * 2 - 1, 30), ((k - 2) * 0.6, 0, 13), 0.5, None, "pole", None, 4))
            P.append(quad((x + (k - 2) * 1.9 - 1.3, y, 45), (x + (k - 2) * 1.9 + 1.3, y, 45), (x + (k - 2) * 1.8 + 1.3, y, 40), (x + (k - 2) * 1.8 - 1.3, y, 40), "cloth"))
    for k, x in enumerate((42, 96, 150)):
        P += target(x, 142, (8, 0, -8)[k], (2, 4, 3)[k], 20 + k)
    return P


def BOW(x, y, z, L=34):
    """arco comprido pendurado na parede"""
    P = []
    pts = []
    for k in range(7):
        t = (k / 6 - 0.5) * 2
        pts.append((x + (1 - t * t) * 7 - 3, y, z + t * L / 2))
    for k in range(6):
        P.append(beam(pts[k], pts[k + 1], 1.4, 1.4 + (1.2 if k in (2, 3) else 0), "timber"))
    P.append(beam(pts[0], pts[6], 0.4, 0.4, "rope"))
    return P


def B_stable():
    x0, y0, x1, y1 = 20, 26, 172, 106
    P = [box(x0 - 3, y0 - 3, -4, x1 + 3, y1 + 3, 5, "stone_d", "stone_top"),
         box(x0, y0, 5, x1, y1, 62, "planks")]
    F = Face("+y", y1)
    # quatro baias: vão escuro, porta de baixo em X e batentes; celeiro no meio
    for u in (40, 72, 120, 152):
        P.append(F.quad(u - 11, 6, u + 11, 48, 0.8, "dark"))
        P.append(F.slab(u - 11, 5, u + 11, 25, 0, 3, "planks_h"))
        P.append(F.beam(u - 10, 7, u + 10, 23, 3, 2, "timber", 3.4))
        P.append(F.beam(u - 10, 23, u + 10, 7, 3, 2, "timber", 3.4))
        for s in (-1, 1):
            P.append(F.slab(u + s * 13 - 2, 5, u + s * 13 + 2, 52, -1, 3.4, "timber"))
        P.append(F.beam(u - 16, 51, u + 16, 51, 5, 5, "timber", 1.4))
    P += HORSEHEAD(72, y1 + 2, 30) + HORSEHEAD(152, y1 + 2, 30)
    P.append(F.beam(x0 - 2, 60, x1 + 2, 60, 5, 5))
    for (px, py) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        P.append(box(px - 4, py - 4, 4, px + 4, py + 4, 62, "timber"))
    P += gable_roof(x0, y0, x1, y1, 62, 112, "thatch", 10, 8, "x", "planks_d", ridge="roll")
    P += sign_wall(F, 96, 34, 25, "horse")
    for s, at in (("+x", x1), ("-x", x0)):
        G = Face(s, at)
        P.append(G.quad(55, 70, 77, 92, 4, "dark"))
        P.append(G.beam(52, 68, 80, 68, 4, 5, "timber", 4))
        P.append(G.beam(52, 94, 80, 94, 4, 5, "timber", 4))
    # piquete, cocho com água e fardos
    P += rail_fence((100, 178), (180, 178), 3) + rail_fence((180, 178), (180, 128), 2)
    P += [box(112, 150, 0, 152, 164, 3, "planks_d"), box(112, 150, 3, 152, 153, 13, "planks_h"), box(112, 161, 3, 152, 164, 13, "planks_h"),
          box(112, 153, 3, 115, 161, 13, "planks_h"), box(149, 153, 3, 152, 161, 13, "planks_h"), box(115, 153, 3, 149, 161, 10, "water")]
    P += bale(34, 146, -1) + bale(34, 163, -1) + bale(35, 154, 13, yaw=86) + bale(66, 160, -1, yaw=20)
    return P


def HORSEHEAD(x, y, z):
    """cavalo espiando por cima da meia porta: pescoço, cabeça, focinho, crina e cabresto"""
    P = [cyl((x, y - 13, z - 12), (0, 12, 19), 5.6, 3.9, "hide", None, 10), ball((x, y + 1, z + 8), (3.5, 4.6, 4.5), "hide", (10, 7)),
         cyl((x, y + 2, z + 8.2), (0, 10.5, -6.4), 3.4, 2.3, "hide", None, 10), ball((x, y + 13, z + 1.6), (2.35, 2.6, 2.5), "boot", (9, 6)),
         beam((x, y - 13, z - 4), (x, y - 1.6, z + 13), 1.4, 4, "hair"), beam((x, y - 1, z + 13), (x, y + 5, z + 10), 1.6, 1.6, "hair"),
         cyl((x, y + 8.6, z + 4.2), (0, 0.9, -0.55), 2.95, 2.9, "leather", None, 10)]
    for q in (-1, 1):
        P += [cyl((x + q * 2, y - 0.6, z + 11.2), (q * 0.7, -0.4, 4.6), 1.25, 0.15, "hide", None, 6), ball((x + q * 3, y + 4.6, z + 8.2), (0.6, 0.85, 0.85), "boot", (7, 5)),
              beam((x + q * 3.1, y + 8.8, z + 4.6), (x + q * 3.3, y + 0.6, z + 7.4), 0.9, 0.4, "leather")]
    return P


def B_workshop():
    P = []
    for (x, y) in ((22, 24), (96, 24), (170, 24), (22, 120), (170, 120)):
        P.append(box(x - 5, y - 5, -4, x + 5, y + 5, 96, "timber"))
        P.append(box(x - 8, y - 8, -4, x + 8, y + 8, 6, "stone_d", "stone_top"))
        for s in ((1,) if x < 60 else ((-1,) if x > 130 else (-1, 1))):
            P.append(beam((x, y, 66), (x + s * 24, y, 93), 5, 5))
    P += [beam((10, 24, 96), (182, 24, 96), 8, 9), beam((10, 120, 96), (182, 120, 96), 8, 9)]
    for x in (22, 96, 170):
        P.append(beam((x, 16, 101), (x, 128, 101), 6, 6))
    P += gable_roof(18, 20, 174, 124, 104, 148, "shingle", 9, 5, "x", "planks_d")
    P.append(box(26, 20, -3, 166, 24, 50, "planks_h"))
    P += sign_hang(96, 120, 91.5, 32, "gear", 6)
    # aríete em montagem: chassi, duas rodas no lugar e o tronco suspenso
    P += [beam((54, 60, 13), (140, 60, 13), 6, 6), beam((54, 90, 13), (140, 90, 13), 6, 6)]
    for x in (62, 97, 132):
        P.append(beam((x, 57, 13), (x, 93, 13), 5, 5))
    for x in (66, 128):
        for s, y in ((-1, 60), (1, 90)):
            P.append(beam((x, y, 14), (x, y - s * -0 + s * 0, 14.1), 5, 5))
            P.append(beam((x, y, 14), (x, 75, 64), 5, 5))
    P.append(beam((58, 75, 64), (136, 75, 64), 6, 6))
    P += log(97, 75, 36, 84, 6, 0)
    P.append(cyl((139, 75, 36), (12, 0, 0), 7.5, 5, "iron", "iron", 9))
    for x in (74, 120):
        P.append(cyl((x, 75, 41), (0, 0, 22), 0.9, None, "rope", None, 5))
    P += wheel((66, 53, 11), 12, 5) + wheel((128, 53, 11), 12, 5) + wheel((66, 97, 11), 12, 5)
    P += moved(wheel((0, 0, 12), 12, 5), 120, 134, 0, 78)
    # bancada, toras e ferramentas
    P += logpile(54, 156, 60, 7, 3)
    P += [box(112, 150, 22, 166, 166, 25, "planks_h"), box(115, 152, -2, 119, 164, 22, "timber"), box(159, 152, -2, 163, 164, 22, "timber")]
    P += [beam((122, 158, 26.6), (140, 154, 26.6), 2, 2, "pole"), box(138, 151, 25, 146, 157, 29, "iron"), box(150, 152, 25, 162, 160, 27, "steel")]
    return P


def B_port():
    """cais: deque sobre estacas, guindaste de roda, armazém, rede secando e carga"""
    W = 192
    P = []
    for x in range(14, W, 41):
        for y in (12, 66, 126, W - 12):
            P.append(cyl((x, y, -40), (0, 0, 64 if y in (12, W - 12) else 58), 5.5, 5, "bark", "logend", 8))
    for y in (12, 66, 126, W - 12):
        P.append(beam((4, y, 14), (W - 4, y, 14), 7, 7))
    P.append(box(5, 5, 17, W - 5, W - 5, 21, "planks_h"))
    P += timber_house(20, 20, 104, 84, 20, 78, {"+y": [(62, 24, 8, 46, "porta")], "+x": [(52, 15, 22, 40, "janela")], "-x": [(52, 15, 22, 40, "janela")]}, 7)
    P += gable_roof(20, 20, 104, 84, 78, 122, "shingle", 9, 5, "x", "planks")
    P += sign_wall(Face("+y", 84), 88, 56, 22, "anchor")
    # guindaste: mastro, lança, escora, corda e caixa içada
    P += [box(138, 112, 20, 150, 124, 126, "timber"), box(134, 108, 20, 154, 128, 26, "stone_d", "stone_top"),
          beam((144, 118, 120), (144, 182, 138), 7, 8), beam((144, 118, 84), (144, 152, 126), 5, 6)]
    P += moved(wheel((0, 0, 0), 14, 5, (1, 0, 0)), 156, 118, 52)
    P += [cyl((144, 180, 84), (0, 0, 52), 0.9, None, "rope", None, 5), cyl((144, 124, 100), (0, 56, 37), 0.8, None, "rope", None, 5)]
    P += crate(144, 180, 66, 18, 16, 12)
    P += [beam((136, 180, 82), (144, 180, 90), 0.8, 0.8, "rope"), beam((152, 180, 82), (144, 180, 90), 0.8, 0.8, "rope")]
    P += crate(128, 34, 21, 20, 18) + crate(150, 38, 21, 17, 15, 14) + crate(131, 35, 39, 16, 13, 22)
    P += barrel(172, 28, 21) + barrel(174, 46, 21) + barrel(170, 60, 21)
    P += sack(122, 60, 21, 7.5, 3) + sack(134, 64, 21, 7, 6)
    # rede secando num cavalete
    P += [cyl((20, 112, 20), (0, 0, 40), 2, None, "pole", None, 6), cyl((20, 164, 20), (0, 0, 40), 2, None, "pole", None, 6),
          cyl((20, 108, 56), (0, 60, 0), 1.6, None, "pole", None, 6)]
    P.append(quad((21, 160, 55), (21, 116, 55), (30, 112, 24), (30, 164, 24), "wicker", False, (1, 0, 0.5)))
    # cabeços com corda
    for y in (150, 184):
        P += [cyl((182, y, 20), (0, 0, 13), 4, 4.6, "timber", "iron", 8), cyl((182, y, 25), (0, 0, 4), 5, None, "rope", None, 8)]
    P += flag(96, 178, 20, 78, 34, 20)
    return P


def PIER():
    """píer que sai do porto para dentro da água (frente +y): tábuas sobre estacas, cabeços, corda e lanterna"""
    r = random.Random(77)
    P = []
    L = 132
    for k in range(11):
        y = 2 + k * 12
        P.append(box(-21 + r.uniform(-1, 1), y, 5.2 + r.uniform(-.3, .3), 21 + r.uniform(-1, 1), y + 10.8, 8.4, "planks_h", "planks"))
    for x in (-17, 17):
        P.append(box(x - 2, 0, 1, x + 2, L, 5, "timber"))
        for y in (10, 68, L - 8):
            P.append(cyl((x * 1.12, y, -96), (0, 0, 118 if y == L - 8 else 108), 3.4, 3, "bark", "logend", 8))
    for x in (-17, 17):
        # cabeço com a volta da corda
        P.append(cyl((x, 44, 8), (0, 0, 10), 3, 3.4, "timber", "logend", 8))
        P.append(cyl((x, 44, 11), (0, 0, 2.6), 4, None, "rope", None, 10))
    # poste da lanterna na ponta
    P.append(cyl((19, L - 8, 20), (0, 0, 40), 1.8, 1.5, "pole", None, 7))
    P.append(box(9, L - 9, 56, 20, L - 7, 58, "pole"))
    P.append(box(7.6, L - 11, 45, 13.6, L - 5, 54, "gold"))
    P.append(cyl((10.6, L - 8, 54), (0, 0, 4), 4.4, 0.6, "iron", None, 6))
    # escada que desce até os barcos
    for k in range(5):
        P.append(box(-8, L + 1, 2 - k * 9, 8, L + 3, 4 - k * 9, "pole"))
    for x in (-8, 8):
        P.append(box(x - 1, L + 1, -44, x + 1, L + 3.4, 9, "pole"))
    return moved(P, 0, 0, 12.6)


def B_smithy():
    x0, y0, x1, y1 = 22, 26, 122, 92
    P = [box(x0 - 3, y0 - 3, -4, x1 + 3, y1 + 3, 7, "stone_d", "stone_top"),
         box(x0, y0, 7, x1, y1, 66, "stone", "stone_top")]
    P += gable_roof(x0, y0, x1, y1, 66, 104, "clay", 8, 5, "x", "stone")
    F = Face("+y", y1)
    P += door(F, 40, 3, 20, 40)
    # boca da forja com coifa de pedra e chaminé larga
    P.append(F.quad(72, 16, 102, 40, 0.9, "glow"))
    for u in (69, 105):
        P.append(F.slab(u - 3.5, 3, u + 3.5, 44, -1, 8, "stone_d"))
    P.append(F.slab(64, 42, 110, 50, -1, 10, "stone_d", "stone_top"))
    P.append(F.slab(66, 3, 108, 16, -1, 9, "stone_d", "coal"))
    P += [box(84, 32, 60, 110, 58, 128, "stone_d", "stone_top"), box(81, 29, 120, 113, 61, 127, "stone", "stone_top"), cyl((92, 45, 126.5), (0, 0, 7), 4.6, 4, "stone_d", "dark", 10), cyl((102, 45, 126.5), (0, 0, 7), 4.6, 4, "stone_d", "dark", 10)]
    P += window(Face("+x", x1), 58, 36, 14, 18, True) + window(Face("-x", x0), 58, 36, 14, 18, True)
    # toldo na cor do reino, apoiado em dois postes
    P.append(hexa([(124, 91, 65), (58, 91, 65), (58, 130, 53), (124, 130, 53)], [(124, 91, 63.4), (58, 91, 63.4), (58, 130, 51.4), (124, 130, 51.4)],
                  "cloth_trim", "cloth", None, True))
    for x in (60, 122):
        P.append(cyl((x, 128, -3), (0, 0, 56), 2.2, None, "pole", None, 7))
    P.append(cyl((58, 128, 52), (66, 0, 0), 1.6, None, "pole", None, 6))
    # bigorna sobre o cepo, tina, barras e carvão
    P.append(cyl((88, 114, -2), (0, 0, 14), 7.5, 7, "bark", "logend", 10))
    P += ANVIL(88, 114, 12)
    P += barrel(114, 112, -1, 7.5, 16, "water")
    P += rocks(66, 110, 5, 4, 41, "coal", "coal", 3.5, 5.5)
    P += [beam((24, 104, 2), (48, 110, 2), 2, 2, "iron"), beam((24, 107, 2), (48, 113, 2), 2, 2, "iron"), beam((25, 105, 4), (47, 111, 4), 2, 2, "iron")]
    # placa num poste próprio, à esquerda da porta, virada para a rua
    P += [box(12, 124, -4, 17, 129, 58, "timber"), beam((12, 126.5, 55), (44, 126.5, 55), 4, 4), beam((15, 126.5, 42), (27, 126.5, 54), 3, 3)]
    P += sign_hang(31, 126.5, 53, 22, "anvil", 4)
    return P


def ANVIL(x, y, z):
    P = [hexa([(5, 3, 3), (5, -3, 3), (-5, -3, 3), (-5, 3, 3)], [(6.5, 4, 0), (6.5, -4, 0), (-6.5, -4, 0), (-6.5, 4, 0)], "iron"),
         box(-3, -2, 3, 3, 2, 6, "iron"), box(-7, -3, 6, 7, 3, 10, "iron", "steel"),
         cyl((7, 0, 8.4), (8, 0, 0.8), 2.4, 0.4, "iron", None, 7)]
    return moved(P, x, y, z)


def B_tower():
    P = [hexa([(84, 84, 26), (84, 12, 26), (12, 12, 26), (12, 84, 26)], [(90, 90, -4), (90, 6, -4), (6, 6, -4), (6, 90, -4)], "stone_top", "stone_d"),
         box(14, 14, 22, 82, 82, 158, "stone", "stone_top")]
    # passadiço de madeira em balanço (hurdício), com seteiras
    for k in range(5):
        t = 18 + k * 15
        for (a, b) in (((t, 82), (t, 92)), ((t, 14), (t, 4)), ((82, t), (92, t)), ((14, t), (4, t))):
            P.append(beam((a[0], a[1], 140), (b[0], b[1], 155), 4, 5))
    P.append(box(3, 3, 154, 93, 93, 160, "timber", "planks_h"))
    for (x0, y0, x1, y1) in ((3, 89, 93, 93), (3, 3, 93, 7), (3, 7, 7, 89), (89, 7, 93, 89)):
        P.append(box(x0, y0, 160, x1, y1, 180, "planks"))
    for (x, y) in ((5, 5), (91, 5), (5, 91), (91, 91), (48, 91), (48, 5), (5, 48), (91, 48)):
        P.append(box(x - 3, y - 3, 158, x + 3, y + 3, 204, "timber"))
    for (a, b) in (((3, 91), (93, 91)), ((3, 5), (93, 5)), ((5, 3), (5, 93)), ((91, 3), (91, 93))):
        P.append(beam((a[0], a[1], 180), (b[0], b[1], 180), 5, 4))
        P.append(beam((a[0], a[1], 203), (b[0], b[1], 203), 6, 6))
    P += hip_roof(5, 5, 91, 91, 206, 252, "slate", 8, 5)
    P += flag(48, 48, 254, 40, 32, 19)
    for s, at in (("+y", 82), ("-y", 14), ("+x", 82), ("-x", 14)):
        F = Face(s, at)
        for z in (68, 116):
            P.append(F.quad(44, z - 14, 52, z + 14, 0.9, "slit"))
    P += [box(33, 78, -4, 63, 91, 44, "stone", "stone_top"), box(30.5, 78, 44, 65.5, 93.5, 48, "stone_d", "stone_top")]
    P += door(Face("+y", 91), 48, 2, 18, 34, "timber")
    P += banner(Face("+y", 82), 48, 106, 20, 42, 3) if False else []
    P += torch(Face("+y", 82), 73, 40)
    return P


# ------------------------------------------------------------------ muralhas e portões

def stake(x, y, r, h, seed):
    k = hsh(x, y, seed)
    hh = h + (k - 0.5) * 12
    return [cyl((x, y, -14), (0, 0, hh + 14), r, r * 0.94, "pole" if k > 0.35 else "bark", None, 7),
            cyl((x, y, hh), (0, 0, 13), r * 0.94, 0.3, "pole", None, 7)]


def WALL_PIECES(kind):
    """1 casa: 'mid' (trecho reto), 'post' (canto, ponta ou junção) e braços até o vizinho"""
    C = 24
    out = {}
    if kind == "palisade":
        h = 84
        out["mid"] = stake(0, 0, 5.4, h, 3)
        out["post"] = stake(0, 0, 7.4, h + 12, 5)

        def arm(L, n, seed):
            P = []
            for k in range(n):
                x = 10.4 + k * (L - 5) / n
                P += stake(x, (hsh(k, seed, 2) - 0.5) * 1.6, 5.2, h, seed + k)
            for z in (30, 64):
                for e in (-7.2, 7.2):
                    P.append(cyl((0, e, z), (L + 1, 0, 0), 2.2, None, "pole", None, 6))
            return P
        out["arm"] = arm(C, 2, 11)
        out["armd"] = arm(C * math.sqrt(2), 3, 17)
    else:
        h, th = 100, 30

        def seg(x0, x1, n):
            P = [hexa([(x1, th / 2, 14), (x1, -th / 2, 14), (x0, -th / 2, 14), (x0, th / 2, 14)],
                      [(x1, th / 2 + 5, -16), (x1, -th / 2 - 5, -16), (x0, -th / 2 - 5, -16), (x0, th / 2 + 5, -16)], "stone_top", "stone_d"),
                 box(x0, -th / 2, 12, x1, th / 2, h, "stone", "stone_top"),
                 box(x0, th / 2, h - 10, x1, th / 2 + 3, h, "stone_d", "stone_top"),
                 box(x0, -th / 2 - 3, h - 10, x1, -th / 2, h, "stone_d", "stone_top"),
                 box(x0, th / 2 - 4, h, x1, th / 2 + 3, h + 6, "stone", "stone_top"),
                 box(x0, -th / 2 - 3, h, x1, -th / 2 + 4, h + 6, "stone", "stone_top")]
            return P
        out["mid"] = [box(-5.5, th / 2 - 4, h + 6, 5.5, th / 2 + 3, h + 18, "stone", "stone_top"),
                      box(-5.5, -th / 2 - 3, h + 6, 5.5, -th / 2 + 4, h + 18, "stone", "stone_top")]
        p = 21
        out["post"] = [hexa([(p, p, 18), (p, -p, 18), (-p, -p, 18), (-p, p, 18)], [(p + 5, p + 5, -16), (p + 5, -p - 5, -16), (-p - 5, -p - 5, -16), (-p - 5, p + 5, -16)], "stone_top", "stone_d"),
                       box(-p, -p, 16, p, p, h + 12, "stone", "stone_top"),
                       box(-p - 3, -p - 3, h + 8, p + 3, p + 3, h + 15, "stone_d", "stone_top")]
        for sx in (-1, 1):
            for sy in (-1, 1):
                out["post"].append(box(sx * 17 - 6, sy * 17 - 6, h + 15, sx * 17 + 6, sy * 17 + 6, h + 29, "stone", "stone_top"))
        out["arm"] = seg(0, C, 1) + [box(18, th / 2 - 4, h + 6, C, th / 2 + 3, h + 18, "stone", "stone_top"),
                                     box(18, -th / 2 - 3, h + 6, C, -th / 2 + 4, h + 18, "stone", "stone_top")]
        L = C * math.sqrt(2)
        out["armd"] = seg(0, L, 2) + [box(14, th / 2 - 4, h + 6, 25, th / 2 + 3, h + 18, "stone", "stone_top"),
                                      box(14, -th / 2 - 3, h + 6, 25, -th / 2 + 4, h + 18, "stone", "stone_top")]
    return out


def B_gate(stone):
    # 3 casas em x (144 x 48). As folhas giram no Lua.
    W, D = 144, 48
    P = []
    if stone:
        for x0 in (0, W - 42):
            P.append(hexa([(x0 + 42, D + 6, 18), (x0 + 42, -6, 18), (x0, -6, 18), (x0, D + 6, 18)],
                          [(x0 + 45, D + 11, -16), (x0 + 45, -11, -16), (x0 - 3, -11, -16), (x0 - 3, D + 11, -16)], "stone_top", "stone_d"))
            P.append(box(x0, -6, 16, x0 + 42, D + 6, 140, "stone", "stone_top"))
            P.append(box(x0 - 3, -9, 133, x0 + 45, D + 9, 141, "stone_d", "stone_top"))
            for (a, b) in (((x0 - 2, D + 6), (x0 + 44, D + 6)), ((x0 - 2, -6), (x0 + 44, -6)), ((x0 + 1, -8), (x0 + 1, D + 8)), ((x0 + 41, -8), (x0 + 41, D + 8))):
                P += merlon_row(a, b, 141, 10, 8, 7, 11)
            for s, at in (("+y", D + 6), ("-y", -6)):
                F = Face(s, at)
                P.append(F.quad(x0 + 17, 78, x0 + 25, 106, 0.9, "slit"))
        P.append(box(40, 4, 106, W - 40, D - 4, 132, "stone", "stone_top"))
        P += merlon_row((42, D - 6), (W - 42, D - 6), 132, 10, 8, 7, 11) + merlon_row((42, 6), (W - 42, 6), 132, 10, 8, 7, 11)
        # grade levadiça recolhida e estandartes
        for x in range(48, 100, 8):
            P.append(box(x - 1, 33, 92, x + 1, 35, 108, "iron"))
        P.append(box(44, 32.6, 98, 100, 35.4, 100.5, "iron"))
        for x0 in (21, W - 21):
            P += banner(Face("+y", D + 6), x0, 72, 18, 38, 3)
    else:
        for x0 in (2, W - 24):
            for (dx, dy) in ((4, 8), (18, 8), (4, 40), (18, 40)):
                P.append(cyl((x0 + dx, dy, -14), (0, 0, 134), 6, 5.4, "bark", "logend", 8))
            P += [beam((x0 + 4, 8, 34), (x0 + 4, 40, 76), 4, 4), beam((x0 + 18, 40, 34), (x0 + 18, 8, 76), 4, 4),
                  beam((x0 + 4, 4, 80), (x0 + 4, 44, 80), 5, 5), beam((x0 + 18, 4, 80), (x0 + 18, 44, 80), 5, 5)]
        P += [cyl((-4, 8, 104), (W + 8, 0, 0), 4.6, None, "pole", "logend", 8), cyl((-4, 40, 104), (W + 8, 0, 0), 4.6, None, "pole", "logend", 8),
              box(0, 4, 108, W, 44, 111, "planks")]
        for y in (5, 43):
            for k in range(13):
                x = 4 + k * (W - 8) / 12
                P.append(cyl((x, y, 108), (0, 0, 20), 3.4, None, "pole", None, 6))
                P.append(cyl((x, y, 128), (0, 0, 6), 3.4, 0.2, "pole", None, 6))
        P += gable_roof(30, 8, W - 30, 40, 140, 160, "thatch", 6, 6, "x", None, ridge="roll")
        for (x, y) in ((34, 10), (W - 34, 10), (34, 38), (W - 34, 38)):
            P.append(box(x - 2.4, y - 2.4, 110, x + 2.4, y + 2.4, 142, "timber"))
        P += banner(Face("+y", 46), W / 2, 106, 24, 32, 3) if False else []
    return P


def GATE_LEAF(stone):
    """uma folha: dobradiça em x=0, abre girando em z. Tábuas, travessas, escora e ferragens"""
    L, H = (31, 104) if stone else (48, 98)
    n = 4 if stone else 6
    w = L / n
    # tábuas em pé, iguais dos dois lados: as duas folhas combinam abertas ou fechadas
    P = [box(0.6, -1.2, 3, L - 0.2, 1.2, H - 1, "dark")]
    for k in range(n):
        P.append(beam(((k + 0.5) * w, 0, 2), ((k + 0.5) * w, 0, H - (k % 2) * 0.8), w - 0.5, 4.8, "timber"))
    for y in (-3.3, 3.3):
        for z in (18, H / 2 + 4, H - 12):
            P.append(beam((0.6, y, z), (L - 0.6, y, z), 1.8, 6, "planks_d"))
            P.append(beam((0.6, y * 1.35, z), (L * 0.8, y * 1.35, z), 0.9, 2.8, "iron"))
            for q in (0.12, 0.4, 0.68):
                P.append(ball((L * q, y * 1.5, z), (0.9, 0.5, 0.9), "steel", (6, 4)))
        P.append(beam((3, y, 21), (L - 3, y, H / 2 + 1), 1.6, 5, "planks_d"))
        P.append(beam((3, y, H / 2 + 7), (L - 3, y, H - 15), 1.6, 5, "planks_d"))
        P.append(beam((L - 4, y * 1.5, H * 0.4), (L - 4, y * 1.5, H * 0.4 + 7), 1.2, 1.4, "iron"))
    return P


# ------------------------------------------------------------------ natureza

def SAPLING():
    """muda: montinho de terra, haste fina amarrada numa estaca e as primeiras folhas"""
    P = [ball((0, 0, -0.6), (6.4, 6.0, 2.6), "dirt", (8, 4), 71, 0.16, True), cyl((2.6, 1.6, -2), (-0.8, -0.4, 19), 0.6, 0.5, "pole", None, 5),
         cyl((0, 0, -1), (0.9, 0.4, 21), 0.75, 0.35, "bark", None, 5), cyl((1.4, 0.8, 11.6), (0.1, 0, 1.4), 1.25, None, "rope", None, 6)]
    for k in range(7):
        a, z = k * 2.4, 8 + k * 2.1
        c, s = math.cos(a), math.sin(a)
        L = 7.2 - k * 0.45
        w = L * 0.42
        x0, y0 = 0.5, 0.2
        P.append(quad((x0 - s * -w, y0 + c * -w, z + 2.2), (x0 + c * L - s * -w, y0 + s * L + c * -w, z + 3.4), (x0 + c * L - s * w, y0 + s * L + c * w, z + 3.4), (x0 - s * w, y0 + c * w, z + 2.2), "leaf_oak", False, (c * 0.4, s * 0.4, 0.9)))
    return P


def N_tree(kind, seed):
    r = random.Random(seed)
    P = []
    if kind in ("oak", "oak2"):
        h = r.uniform(40, 50)
        lean = (r.uniform(-4, 4), r.uniform(-4, 4))
        P.append(cyl((0, 0, -6), (lean[0] * 0.3, lean[1] * 0.3, 18), 8.5, 5.6, "bark", None, 6, open_=True))
        P.append(cyl((lean[0] * 0.3, lean[1] * 0.3, 11), (lean[0] * 0.7, lean[1] * 0.7, h - 11), 5.7, 4.2, "bark", None, 6, open_=True))
        for k in range(2):
            a = k * 2.8 + r.random()
            P.append(cyl((lean[0] * 0.9, lean[1] * 0.9, h - 8), (math.cos(a) * 17, math.sin(a) * 17, 16), 2.8, 1.4, "bark", None, 4, open_=True))
        R = r.uniform(27, 31)
        leaf = "leaf_oak" if kind == "oak" else "leaf_oak2"
        cz = h + R * 0.52
        P.append(ball((lean[0], lean[1], cz), (R * 0.72, R * 0.72, R * 0.56), "leafbed", (6, 3), seed, 0.12, True))
        P.append(tuft((lean[0], lean[1], cz), (R, R, R * 0.82), 21, R * 1.18, leaf, seed))
        for k in range(2):
            a = r.random() * 6.28
            x, y = lean[0] + math.cos(a) * R * 0.62, lean[1] + math.sin(a) * R * 0.62
            P.append(tuft((x, y, cz - 4), R * 0.56, 5, R * 0.98, leaf, seed + 9 + k))
    elif kind == "pine":
        h = r.uniform(104, 124)
        P.append(cyl((0, 0, -6), (0, 0, h * 0.5), 5.6, 3.6, "bark", None, 7))
        P.append(cyl((0, 0, h * 0.5 - 6), (0, 0, h * 0.5), 3.6, 0.6, "bark", None, 6))
        tiers = 6
        for t in range(tiers):
            q = t / (tiers - 1)
            z = 20 + q * (h - 34)
            L = (1 - q) ** 0.85 * 31 + 7
            n = 6 if t < 3 else 5
            for k in range(n):
                a = k / n * 2 * PI + t * 0.9 + r.uniform(-0.2, 0.2)
                c, s = math.cos(a), math.sin(a)
                ln = L * r.uniform(0.86, 1.12)
                w = ln * 0.52
                drop = ln * r.uniform(0.3, 0.46)
                # galho: a ponta do desenho fica para fora e cai; luz vem de cima
                P.append(quad((-s * -w + c * 1, c * -w + s * 1, z + 3), (c * ln - s * -w, s * ln + c * -w, z - drop),
                              (c * ln - s * w, s * ln + c * w, z - drop), (c * 1 - s * w, s * 1 + c * w, z + 3), "leaf_pine", False, (c * 0.75, s * 0.75, 0.5 + q * 0.3), (0.5, 1.22, 1.22, 0.5)))
        P.append(cyl((0, 0, 18), (0, 0, h - 34), 9, 1, "pinebed", None, 6))
        P.append(quad((-7, 0, h + 5), (7, 0, h + 5), (7, 0, h - 16), (-7, 0, h - 16), "leaf_pine", False, (0, 0.3, 0.8)))
        P.append(quad((0, -7, h + 5), (0, 7, h + 5), (0, 7, h - 16), (0, -7, h - 16), "leaf_pine", False, (0, 0.3, 0.8)))
    elif kind == "birch":
        h = r.uniform(62, 74)
        l = r.uniform(-6, 6)
        P.append(cyl((0, 0, -5), (l, 0, h + 5), 3.8, 2, "birch", None, 7))
        for k in range(3):
            a = k * 2.2 + r.random()
            P.append(cyl((l * 0.75, 0, h * 0.72), (math.cos(a) * 13, math.sin(a) * 13, 17), 1.4, 0.7, "birch", None, 5))
        P.append(tuft((l, 0, h + 4), (20, 20, 25), 17, 27, "leaf_birch", seed, -0.75))
        P.append(tuft((l * 0.8, 0, h - 8), (15, 15, 12), 8, 21, "leaf_birch", seed + 4, -0.6))
    return P


def N_stump(seed=0):
    r = random.Random(700 + seed)
    P = [cyl((0, 0, -4), (0, 0, 13), 7.6, 6.2, "bark", "logend", 9)]
    for k in range(4):
        a = k * 1.57 + r.random()
        P.append(cyl((math.cos(a) * 4, math.sin(a) * 4, 3), (math.cos(a) * 8, math.sin(a) * 8, -5), 2.6, 1, "bark", None, 5))
    return P


def N_rock(seed):
    """afloramento de pedra: três blocos grandes encostados e pedrisco em volta"""
    r = random.Random(seed)
    P = []
    a0 = r.random() * 6.28
    for k in range(3):
        a = a0 + k * 2.1
        s = (17, 13.5, 11)[k] * r.uniform(0.92, 1.08)
        d = 0 if k == 0 else 15
        P.append(ball((math.cos(a) * d, math.sin(a) * d, s * 0.42), (s, s * r.uniform(0.82, 1), s * r.uniform(0.82, 1.1)), "rock", (8, 5), seed * 3 + k, 0.17, True, "rock_top"))
    for k in range(5):
        a, d = r.random() * 6.28, r.uniform(18, 25)
        s = r.uniform(2.4, 5)
        P.append(ball((math.cos(a) * d, math.sin(a) * d, s * 0.3), (s, s * 0.9, s * 0.7), "rock", (6, 3), seed * 5 + k, 0.2, True, "rock_top"))
    return P


def N_iron(seed):
    """veio de ferro: rocha escura riscada de ferrugem, com torrões de minério puro soltos"""
    r = random.Random(seed)
    P = []
    a0 = r.random() * 6.28
    for k in range(3):
        a = a0 + k * 2.1
        s = (16, 13, 11)[k] * r.uniform(0.92, 1.08)
        d = 0 if k == 0 else 14
        x, y = math.cos(a) * d, math.sin(a) * d
        P.append(ball((x, y, s * 0.42), (s, s * r.uniform(0.82, 1), s * r.uniform(0.85, 1.15)), "ore", (8, 5), seed * 3 + k, 0.2, True))
        # torrões presos no topo e na quina da rocha
        for q in range(2):
            b = r.random() * 6.28
            P.append(ball((x + math.cos(b) * s * 0.55, y + math.sin(b) * s * 0.55, s * 1.06), (4.4, 3.8, 3.6), "rust", (6, 4), seed * 11 + k * 3 + q, 0.24, True))
    for k in range(5):
        a, d = r.random() * 6.28, r.uniform(17, 24)
        s = r.uniform(2.6, 4.6)
        P.append(ball((math.cos(a) * d, math.sin(a) * d, s * 0.4), (s, s * 0.9, s * 0.8), "rust" if k % 2 else "ore", (6, 3), seed * 5 + k, 0.22, True))
    return P


def N_bush(seed):
    """arbusto de frutas: moita baixa e cheia, com cachos vermelhos nas folhas"""
    r = random.Random(seed)
    P = []
    for k in range(2):
        a = r.random() * 6.28 + k * 3.1
        x, y = math.cos(a) * 8, math.sin(a) * 8
        s = r.uniform(12.5, 15)
        P.append(ball((x, y, s * 0.6), (s * 0.82, s * 0.82, s * 0.74), "leafbed", (7, 4), seed + k, 0.12, True))
        P.append(tuft((x, y, s * 0.62), (s * 1.12, s * 1.12, s), 13, s * 1.36, "leaf_bush", seed + k * 5, -0.3))
    return P


def N_grass(seed):
    r = random.Random(seed)
    P = []
    for k in range(4):
        a, d = r.random() * 6.28, r.uniform(0, 12)
        x, y, t = math.cos(a) * d, math.sin(a) * d, r.random() * 3.14
        w, h = r.uniform(8, 12), r.uniform(7, 11)
        c, s = math.cos(t) * w / 2, math.sin(t) * w / 2
        P.append(quad((x - c, y - s, h), (x + c, y + s, h), (x + c, y + s, -1), (x - c, y - s, -1), "grass", False, (0, 0.2, 0.95)))
    return P


# ------------------------------------------------------------------ peças soltas usadas pelo jogo

def FARM_PARTS():
    out = {}
    for v in range(3):
        r = random.Random(800 + v)
        P = []
        for k in range(3):
            y = (k - 1) * 8 + r.uniform(-1.5, 1.5)
            h = r.uniform(19, 24)
            P.append(quad((16, y, h), (-16, y, h), (-16, y + 0.5, -1), (16, y + 0.5, -1), "wheat", False, (0, 0.35, 0.9)))
        for x in (-9, 8):
            x += r.uniform(-2, 2)
            P.append(quad((x, -13, 21), (x + 1, 13, 21), (x + 1, 13, -1), (x, -13, -1), "wheat", False, (0.2, 0.3, 0.9)))
        out["farm_crop%d" % v] = P
    out["farm_post"] = [cyl((0, 0, -10), (0, 0, 36), 3, 2.5, "pole", None, 7)]
    # espantalho: túnica na cor do reino com mangas, recheio de palha saindo e chapéu assentado
    e = (0.72, 1.18)

    def C(*a, **f):
        d = cyl(*a, **f)
        d["e"] = list(e)
        return d
    S = [cyl((0, 0, -8), (0, 0, 54), 1.9, None, "pole", None, 7), cyl((-21, 0, 38.4), (42, 0, 0), 1.3, None, "pole", None, 7),
         C((0, 0, 27.4), (0, 0, 13.6), 5.2, 6.2, "cloth", None, 14, True), C((0, 0, 41), (0, 0, 3.4), 6.2, 2.4, "cloth", None, 14, True),
         C((0, 0, 28.4), (0, 0, -11.4), 5.3, 8, "cloth", None, 14, True), C((0, 0, 27.2), (0, 0, 2), 5.6, 5.5, "rope", None, 14),
         ball((0, 0, 49), (4.5, 4.5, 5.3), "canvas", (12, 8)), cyl((0, 0, 43.6), (0, 0, 1.4), 2.9, 2.8, "rope", None, 10),
         cyl((0, 0, 50.8), (0, 0, 1.6), 9.4, 4.7, "straw", "straw", 16), cyl((0, 0, 52.2), (0, 0, 4.4), 4.6, 3.5, "straw", "straw", 14), cyl((0, 0, 52.2), (0, 0, 1.3), 4.75, 4.55, "leather", None, 14),
         ball((-1.6, 4.1, 49.2), (0.7, 0.5, 0.7), "boot", (6, 4)), ball((1.6, 4.1, 49.2), (0.7, 0.5, 0.7), "boot", (6, 4)), beam((-1.7, 4.25, 46.8), (1.7, 4.25, 46.8), 0.4, 0.5, "boot")]
    for s in (-1, 1):
        S += [cyl((s * 5, 0, 39.4), (s * 12, 0, -1), 3, 2.6, "cloth", None, 10, True), cyl((s * 16, 0, 38.5), (s * 1, 0, 0), 2.75, None, "rope", None, 10)]
        for k in range(5):
            S.append(cyl((s * 16.4, 0, 38.4), (s * 5, (k - 2) * 1.5, -1.5 - (k % 2) * 1.6), 0.5, 0.2, "hay", None, 4))
    for k in range(9):
        t = k / 9 * 2 * PI
        S.append(cyl((math.cos(t) * 7.8, math.sin(t) * 4.8, 18), (math.cos(t), math.sin(t) * 0.8, -3.4 - k % 3), 0.6, 0.2, "hay", None, 4))
    out["farm_scare"] = S
    return out


def B_farm():
    """a horta inteira no plano: só para o retrato, o manual e a hora de escolher o lugar"""
    Q = FARM_PARTS()
    W = 192
    P = [box(4, 4, -0.4, W - 4, W - 4, 0.6, "soil")]
    for j in range(5):
        for i in range(5):
            if (i, j) != (2, 2):
                P += moved(Q["farm_crop%d" % ((i + j * 2) % 3)], 29 + i * 33.5, 29 + j * 33.5, 0, 180 * ((i * 3 + j) % 2))
    P += moved(Q["farm_scare"], W / 2, W / 2, 0, 24)
    for (a, b, n) in (((4, 4), (W - 4, 4), 4), ((W - 4, 4), (W - 4, W - 4), 4), ((4, 4), (4, W - 4), 4), ((4, W - 4), (60, W - 4), 1), ((132, W - 4), (W - 4, W - 4), 1)):
        P += rail_fence(a, b, n)
    return P


def ARROW():
    """flecha no eixo +X: haste, ponta de aço e três penas em volta"""
    P = [cyl((-11, 0, 0), (21, 0, 0), 0.42, None, "pole", None, 5), cyl((10, 0, 0), (1.4, 0, 0), 0.75, 0.75, "iron", None, 5),
         hexa([(15, 0, 0.1), (15, 0, 0.1), (11, -1.5, 0.35), (11, 1.5, 0.35)], [(15, 0, -0.1), (15, 0, -0.1), (11, -1.5, -0.35), (11, 1.5, -0.35)], "steel")]
    for k in range(3):
        t = k * 2 * PI / 3
        c, s = math.cos(t), math.sin(t)
        P.append(quad((-11, s * 2, c * 2), (-5.5, s * 1.1, c * 1.1), (-5, s * 0.2, c * 0.2), (-10.4, s * 0.2, c * 0.2), "cloth", k == 0, (0, 0.3, 0.8)))
    return P


def CHEST():
    """baú velho de tábuas com cintas de ferro. Frente para +X; a tampa é outra peça."""
    P = [box(-9, -15, 0, 9, 15, 3, "planks_d", "timber"), box(-9, -15, 3, 9, -13, 13, "planks_d"), box(-9, 13, 3, 9, 15, 13, "planks_d"),
         box(-9, -13, 3, -7, 13, 13, "planks_h"), box(7, -13, 3, 9, 13, 13, "planks_h"), box(-10, -16, -1, 10, 16, 2, "timber")]
    for y in (-11, 0, 9):
        P.append(box(9, y, 0, 9.9, y + 2, 13, "iron"))
        P.append(box(-9.9, y, 0, -9, y + 2, 13, "iron"))
    for x in (-9.8, 8.2):
        for y in (-15.8, 14.2):
            P.append(box(x, y, 0, x + 1.6, y + 1.6, 13.4, "iron"))
    P += [box(9.4, -2.6, 6, 10.8, 2.6, 13, "iron"), box(10.6, -0.9, 8, 11.2, 0.9, 10.6, "rust")]
    for s in (-1, 1):
        P += [cyl((-3, s * 15.6, 8), (6, 0, 0), 0.9, None, "rope", None, 5)]
    return P


def CHEST_LID():
    """tampa abaulada; a dobradiça fica em x = 0 (atrás) e ela gira em torno de Y"""
    P = []
    n, R = 6, 9.4

    def V(k, y, q=1.0):
        t = PI * (1 - k / n)
        return (9 + math.cos(t) * R * q, y, math.sin(t) * 7.6 * q + 0.2)
    for k in range(n):
        P.append(hexa([V(k, 15.5), V(k, -15.5), V(k + 1, -15.5), V(k + 1, 15.5)], [V(k, 15.5, .84), V(k, -15.5, .84), V(k + 1, -15.5, .84), V(k + 1, 15.5, .84)], "planks_h", "planks_d"))
        for y in (-11, 0, 9):
            P.append(hexa([V(k, y + 2, 1.06), V(k, y, 1.06), V(k + 1, y, 1.06), V(k + 1, y + 2, 1.06)], [V(k, y + 2), V(k, y), V(k + 1, y), V(k + 1, y + 2)], "iron"))
    # as duas pontas fechadas em meia-lua: sem elas o baú de lado mostrava o vazio por dentro
    for (ya, yb) in ((15.4, 13.4), (-13.4, -15.4)):
        for k in range(n):
            a, b = V(k, 0, 1.004), V(k + 1, 0, 1.004)
            P.append(hexa([(a[0], ya, a[2]), (a[0], yb, a[2]), (b[0], yb, b[2]), (b[0], ya, b[2])], [(a[0], ya, 0), (a[0], yb, 0), (b[0], yb, 0), (b[0], ya, 0)], "planks_h", "planks_d"))
    P += [box(18, -2, -4, 19.4, 2, 3, "iron")]
    return P


def LOOT():
    """o que salta do baú: cada material com a forma que ele tem no jogo"""
    return {
        "loot_wood": [cyl((-8, 0, 0), (16, 0, 0), 2.8, None, "bark", "logend", 8)],
        "loot_wood2": [box(-8, -3, -1, 8, 3, 1, "planks_h"), box(-7, -2, 1, 7, 4, 3, "planks_h")],
        "loot_stone": [ball((0, 0, 0), (5, 4.4, 3.8), "rock", (7, 4), 3, 0.18, True)],
        "loot_stone2": [box(-4.5, -3, -2.5, 4.5, 3, 2.5, "stone", "stone_top")],
        "loot_iron": [ball((0, 0, 0), (4.4, 4, 3.6), "rust", (6, 4), 7, 0.24, True)],
        "loot_iron2": [hexa([(5, 1.6, 1.6), (5, -1.6, 1.6), (-5, -1.6, 1.6), (-5, 1.6, 1.6)], [(6, 2.6, -1.4), (6, -2.6, -1.4), (-6, -2.6, -1.4), (-6, 2.6, -1.4)], "steel")],
        "loot_food": [cyl((0, 0, -3), (0, 0, 5), 4, 5, "wicker", "fruit", 9), ball((1, 0, 3), 1.9, "fruit", (6, 4)), ball((-2, 1, 3), 1.9, "fruit", (6, 4)), ball((0, -2, 3), 1.9, "fruit", (6, 4))],
        "loot_food2": [ball((0, 0, 0), (4.6, 4.2, 4.6), "canvas", (8, 5), 5, 0.06), cyl((0, 0, 4), (0, 0, 2), 1.2, 2, "canvas", None, 6)],
    }


def LINK_FLAG():
    return flag(0, 0, -4, 36, 22, 13)


def make_props():
    P = {"keep": B_keep(), "house": B_house(0), "house2": B_house(1), "lumbercamp": B_lumbercamp(), "minecamp": B_minecamp(),
         "mill": B_mill(), "farm": B_farm(), "mill_sails": SAILS(), "barracks": B_barracks(), "range": B_range(), "stable": B_stable(),
         "workshop": B_workshop(), "smithy": B_smithy(), "tower": B_tower(), "port": B_port(), "pier": PIER(),
         "pgate": B_gate(False), "sgate": B_gate(True), "pgate_leaf": GATE_LEAF(False), "sgate_leaf": GATE_LEAF(True),
         "chest": CHEST(), "chest_lid": CHEST_LID(), "link_flag": LINK_FLAG(), "arrow": ARROW(),
         "shot": [ball((0, 0, 0), 7.5, "rock", (8, 5), 5, 0.14, True)], "stump": N_stump(0), "sapling": SAPLING()}
    P.update(LOOT())
    P.update(FARM_PARTS())
    for kind in ("palisade", "wall"):
        for k, v in WALL_PIECES(kind).items():
            P[kind + "_" + k] = v
    for i in range(2):
        P["tree_oak%d" % i] = N_tree("oak", 100 + i)
    P["tree_oak2"] = N_tree("oak2", 102)
    for i in range(3):
        P["tree_pine%d" % i] = N_tree("pine", 200 + i)
        P["boulder%d" % i] = N_boulder(800 + i * 9)
        P["stone%d" % i] = N_rock(400 + i)
        P["iron%d" % i] = N_iron(500 + i)
        P["berries%d" % i] = N_bush(600 + i)
    P["tree_birch0"] = N_tree("birch", 300)
    P["grass0"], P["grass1"] = N_grass(900), N_grass(901)
    import obras2
    P.update(obras2.make())
    return P
