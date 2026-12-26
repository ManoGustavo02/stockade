# Veículos e máquinas de guerra. As medidas e os pivôs são os de unidades.py, unidades2.py e unidades3.py:
# aqui só muda a forma e a textura de cada peça, nunca onde ela está.
from pecas import *
from armas import CABO, FIO

CARV = lambda seed, ax=0, c=(140, 104, 68): madeira(c, seed, ax, 0.9)
FERRO2 = aco((112, 114, 120), 205, 0.3, 0.12, 0.4)
BRONZE = Mat(lambda P, N: rgb(176, 128, 66) * (0.78 + 0.4 * fbm(P, 0.6, 211))[:, None] + (sstep(0.6, 0.8, fbm(P, 0.35, 212)) * 0.12)[:, None] * V(-0.5, 0.35, 0.35), lambda P: (noise(P, 1.6, 213) - 0.5) * 0.08, metal=0.75, rough=0.3)


def viga(a, b, w, h, r=0.35, gasto=0.3):
    """viga de seção w por h entre dois pontos, com quinas gastas"""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    L = np.linalg.norm(d)
    d /= L
    ref = np.array([0, 0, 1.0]) if abs(d[2]) < 0.9 else np.array([1.0, 0, 0])
    s = np.cross(ref, d); s /= np.linalg.norm(s)
    u = np.cross(d, s)
    M_, c = np.stack([d, s, u], 1).astype(F), V(*((a + b) / 2))
    hf = V(L / 2 - r, w / 2 - r, h / 2 - r)

    def f(P):
        q = np.abs((P - c) @ M_) - hf
        o = np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - r
        return o + np.maximum(0, noise(P, 0.4, 61) - 0.62) * gasto
    return f


def deitado(f):
    """gira uma forma feita ao longo de z para correr ao longo de x"""
    return lambda P: f(np.stack([-P[:, 2], P[:, 1], P[:, 0]], 1))


def torneado(prof):
    """sólido de revolução em volta de x: [(x, raio)...]"""
    xs, rs = [p[0] for p in prof], [p[1] for p in prof]

    def f(P):
        r = np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2)
        return np.maximum((r - np.interp(P[:, 0], xs, rs)) * 0.8, np.maximum(xs[0] - P[:, 0], P[:, 0] - xs[-1]))
    return f


def amarra(c, R_, r=0.5, n=3, ax="x", e=(1, 1)):
    """voltas de corda em volta de uma junta"""
    k = "xyz".index(ax)
    return union(*[torus(tuple(c[i] + ((j - (n - 1) / 2) * r * 1.7 if i == k else 0) for i in range(3)), R_, r, ax, e) for j in range(n)])


def pregos(pts, r=0.55):
    return union(*[ball(p, r) for p in pts])


def reg(x0, x1, y, z0, z1):
    return ((x0, -y, z0), (x1, y, z1))


# ================================================================ roda (raio 13, largura 5; as outras são a mesma em escala)

@peca
def ve_roda():
    rad = lambda P: np.sqrt(P[:, 0] ** 2 + P[:, 2] ** 2)
    an = lambda P: np.arctan2(P[:, 2], P[:, 0])
    rim = lambda P: np.maximum(np.abs(rad(P) - 10.9) - 1.35, np.abs(P[:, 1]) - 1.9)
    rim = bump(rim, lambda P: -0.25 * np.exp(-((np.abs(np.mod(an(P) / (2 * PI) * 4 + 0.5, 1) - 0.5) * 2 * PI / 4 * 11) / 0.22) ** 2))
    tyre = lambda P: np.maximum(np.abs(rad(P) - 12.5) - 0.5, np.abs(P[:, 1]) - 2.2)
    sp = []
    for k in range(8):
        a = k * PI / 4 + 0.2
        sp.append(cap((math.cos(a) * 2, 0, math.sin(a) * 2), (math.cos(a) * 10.4, 0, math.sin(a) * 10.4), 1.0, 0.74))
    hub = lambda P: np.maximum(rad(P) - np.interp(np.abs(P[:, 1]), [0, 1.2, 2.0, 3.6, 3.9], [3.2, 3.1, 2.6, 2.0, 1.7]), np.abs(P[:, 1]) - 3.9) * 0.85
    bands = union(*[(lambda P, y=y: np.sqrt((rad(P) - 2.55) ** 2 + (P[:, 1] - y) ** 2) - 0.34) for y in (-2.0, 2.0)], cap((0, -4.6, 0), (0, 4.6, 0), 0.95))
    nails = pregos([(12.9 * math.cos(k * PI / 6), 0, 12.9 * math.sin(k * PI / 6)) for k in range(12)], 0.35)
    return [obj([(union(*sp, k=0.1), madeira((158, 120, 80), 201, 0, 1.0)), (union(rim, hub), madeira((136, 100, 64), 202, 1, 0.8)), (union(tyre, bands, nails), FERRO2)], reg(-13.6, 13.6, 5.2, -13.6, 13.6), 640, h=0.24, den=3.2, max=200, hide=9)]


# ================================================================ aríete

@peca
def ve_ariete():
    W, L = 19, 42
    LX = [viga((-L, y, 13), (L, y, 13), 5, 6) for y in (-W, W)] + [viga((-L - 4, 0, 74), (L + 4, 0, 74), 5, 5)]
    LY = [viga((x, -W, 13), (x, W, 13), 4.6, 5) for x in (-34, 0, 34)] + [viga((x, -6.5, 62), (x, 6.5, 62), 3.4, 3.4) for x in (-36, -12, 12, 36)]
    LZ = [viga((x, s * W, 14), (x, 0, 73), 4.4, 4.4) for x in (-36, -12, 12, 36) for s in (1, -1)]
    fe = [box((x, s * (W + 0.2), 14), (2.9, 3.0, 3.5), 0.2) for x in (-36, 36) for s in (1, -1)] + [ball((x, s * (W + 3.2), 14), 0.8) for x in (-36, -12, 12, 36) for s in (1, -1)]
    rp = [amarra((x, 0, 71), 4.6, 0.55, 4, "x", (0.9, 1.1)) for x in (-36, -12, 12, 36)]
    return [obj([(union(*LX, k=0.1), CARV(221, 0)), (union(*LY), CARV(222, 1)), (union(*LZ), CARV(223, 2, (150, 112, 74))), (union(*fe), FERRO2), (union(*rp), corda((186, 158, 108), 224, 0, 0.6))], reg(-48, 48, 23.5, 8, 78), 1150, h=0.55, den=1.75, max=288, hide=9, soft=0.3)]


@peca
def ve_ariete_couro():
    """couros crus costurados, molhados contra o fogo: cedem entre os caibros e têm a barra irregular"""
    def sheet(P):
        q = np.abs(P[:, 1]) / 29.0
        z = 77.6 - q * 58
        sag = 1.1 * np.abs(np.sin((P[:, 0] + 13) / 25.5 * PI)) ** 1.5 * np.sin(np.clip(q / 0.8, 0, 1) * PI)
        roll = 2.4 * np.exp(-(q / 0.09) ** 2)
        d = np.abs(P[:, 2] - z - 1.0 + sag * 1.6 + roll) * 0.44 - 0.42
        bar = 0.8 + 0.022 * np.sin(P[:, 0] * 0.35) + 0.012 * np.sin(P[:, 0] * 1.1 + 2)
        return np.maximum(d, np.maximum((q - bar) * 26, np.abs(P[:, 0]) - 46.6 - 0.8 * np.sin(q * 11)))
    cols = lambda P: np.floor((P[:, 0] + 47 + 2.5 * np.sin(P[:, 2] * 0.14)) / 19)
    rows = lambda P: np.floor((np.abs(P[:, 1]) + 1.6 * np.sin(P[:, 0] * 0.2)) / 11.8)

    def seam(P):
        a = np.abs(np.mod((P[:, 0] + 47 + 2.5 * np.sin(P[:, 2] * 0.14)) / 19 + 0.5, 1) - 0.5) * 19
        b = np.abs(np.mod((np.abs(P[:, 1]) + 1.6 * np.sin(P[:, 0] * 0.2)) / 11.8 + 0.5, 1) - 0.5) * 11.8 * 1.8
        return np.minimum(a, b)

    def cor(P, N):
        t = 0.72 + 0.2 * np.mod(cols(P) * 0.618 + rows(P) * 0.37 + (P[:, 1] > 0) * 0.23, 1)
        v = t * (0.78 + 0.45 * fbm(P, 0.22, 231))
        s = seam(P)
        st = (s < 1.1) & (np.mod((P[:, 0] + P[:, 1] * 1.7 + P[:, 2]) * 0.55, 1) < 0.4)
        o = rgb(236, 226, 214) * v[:, None]
        o = mix(o, rgb(120, 100, 82) * v[:, None], sstep(0.55, 0.75, fbm(P, 0.12, 232)) * 0.45)
        return mix(mix(o, rgb(92, 74, 60), (s < 0.35) * 0.8), rgb(210, 190, 150), st * 0.7)
    m = Mat(cor, lambda P: (fbm(P, 0.7, 233) - 0.5) * 0.3 - 0.3 * np.exp(-(seam(P) / 0.4) ** 2), gloss=0.1, rough=0.5)
    rp = []
    for s in (1, -1):
        for x in (-38, -13, 13, 38):
            rp.append(viga((x, s * 1.4, 79), (x, s * 23.2, 35.6), 2.6, 1.8))
        rp.append(viga((-48, s * 23.2, 33.6), (48, s * 23.2, 33.6), 2.6, 3))
    return [obj((sheet, m), reg(-48.5, 48.5, 25.5, 27, 79.5), 620, h=0.6, den=1.9, max=288, soft=0.4, tint=True, hide=9),
            obj((union(*rp, viga((-48, 0, 79.4), (48, 0, 79.4), 3.4, 2.4)), CARV(234, 0, (126, 92, 60))), reg(-49, 49, 26, 31, 81.5), 330, h=0.5, den=1.6, max=200, soft=0.3, hide=9)]


@peca
def ve_tronco():
    """o tronco suspenso, com casca, cintas de ferro, travessas de empurrar e a cabeça de carneiro forjada"""
    log_ = bump(cyl((-46, 0, 0), (44, 0, 0), 6.0, 6.4, 0.5), lambda P: (noise(P, (0.12, 0.9, 0.9), 241) - 0.5) * 0.9)
    cx = casca_x(242)
    knots = union(cap((-34, 3, 4), (-33, 5, 7.6), 1.6, 1.1), cap((6, -4, 3), (7.4, -7.6, 5), 1.5, 1.0))
    bars = union(*[cyl((x, -13, 1), (x, 13, 1), 1.15, 1.15, 0.3) for x in (-13, 10)])
    band = union(*[torneado([(x - 1.6, 6.6), (x - 1.5, 7.1), (x + 1.5, 7.1), (x + 1.6, 6.6)]) for x in (-25, 22, 36)])
    nails = pregos([(x, 7.1 * math.cos(a), 7.1 * math.sin(a)) for x in (-25, 22, 36) for a in [k * PI / 3 for k in range(6)]], 0.55)
    sock = torneado([(39, 7.0), (42, 7.7), (47, 7.4), (50, 6.0)])
    skull = union(ell((52, 0, 1.6), (7.6, 5.4, 6.2)), ell((59.5, 0, -1.8), (6.0, 3.7, 4.2)), ell((63.4, 0, -3.0), (3.0, 3.3, 3.3)), k=2.6)
    skull = union(skull, mirror(ell((56.5, 3.6, 3.0), (3.2, 1.5, 1.3))), ell((55, 0, 5.2), (4.2, 2.2, 1.8)), k=0.9)
    skull = sub(skull, mirror(ell((57.8, 4.7, 1.5), (1.5, 1.0, 1.0))), mirror(ell((66.0, 1.6, -2.6), (1.0, 0.8, 0.8))), path([(66.6, 0, -4.6), (62, 3.4, -4.9), (58, 4.2, -4.4)], 0.32), path([(66.6, 0, -4.6), (62, -3.4, -4.9), (58, -4.2, -4.4)], 0.32), k=0.35)
    eye = mirror(ball((57.6, 4.0, 1.6), 0.95))
    pts, rs = [], []
    for k in range(17):
        t = k / 16
        a = -0.5 - t * 5.6
        q = 7.0 - 4.0 * t
        pts.append((51.0 - math.cos(a) * q * 0.95 + 3.6 * t, 4.6 + 1.6 * math.sin(min(1, t * 3) * PI / 2) + 4.0 * t, 2.2 - math.sin(a) * q * 0.95 - 1.2 * t))
        rs.append(2.9 - 2.45 * t)
    horn = mirror(path(pts, rs, k=0.5))
    horn = bump(horn, lambda P: 0.34 * np.sin(np.arctan2(P[:, 2] - 1.6, P[:, 0] - 52.4) * 15))
    return [obj([(union(log_, knots, k=0.8), cx), (bars, CABO), (union(band, nails, sock), FERRO2), (skull, aco((134, 134, 140), 243, 0.25, 0.14, 0.3)), (horn, aco((150, 132, 104), 244, 0.35, 0.1, 0.35)), (eye, OURO)], reg(-47, 67.5, 14, -9.6, 12.6), 1500, h=0.36, den=2.4, max=288, hide=9)]


def casca_x(seed=241):
    h = lambda P: noise(P, (0.12, 0.8, 0.8), seed) * 0.7 + noise(P, (0.4, 1.8, 1.8), seed + 1) * 0.3
    end = lambda P: P[:, 0] < -45.4
    ring = lambda P: rgb(196, 156, 104) * (0.76 + 0.26 * np.abs(np.sin(np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2) * 2.6)))[:, None]
    return Mat(lambda P, N: np.where(end(P)[:, None], ring(P), rgb(112, 84, 60) * (0.46 + 0.95 * h(P))[:, None]), lambda P: h(P) * 0.5 * ~end(P))


# ================================================================ catapulta

@peca
def ve_catapulta():
    W = 14
    LX = [viga((-52, s * W, 15), (40, s * W, 15), 6, 8) for s in (1, -1)] + [viga((-50, s * 6.5, 11), (-71, s * 6.5, 11), 2.8, 2.8) for s in (1, -1)]
    LY = [viga((x, -W, 15), (x, W, 15), 5, 6) for x in (-38, -14, 8, 36)] + [viga((8, -W - 5, 55), (8, W + 5, 55), 7, 7)]
    LZ = []
    for s in (1, -1):
        LZ += [viga((8, s * W, 17), (8, s * W, 57), 6, 6), viga((-16, s * W, 18), (8, s * W, 47), 4.8, 4.8), viga((32, s * W, 18), (9, s * W, 51), 4.8, 4.8), viga((-47, s * W, 17), (-47, s * W, 29), 5, 5)]
    pad = bump(cyl((4.0, -8.6, 54), (4.0, 8.6, 54), 4.6, 4.6, 0.9), lambda P: (noise(P, 0.5, 251) - 0.5) * 0.6 - 0.35 * np.exp(-((np.abs(P[:, 1]) - 5) / 0.5) ** 2))
    # feixe torcido: cordões em espiral, e as catracas dos dois lados
    skein = cyl((2, -W - 5, 20), (2, W + 5, 20), 4.5, 4.5, 0.2)
    skein = bump(skein, lambda P: 0.55 * np.abs(np.sin(np.arctan2(P[:, 2] - 20, P[:, 0] - 2) * 4 + P[:, 1] * 0.42)))
    tooth = lambda P: 0.7 * (np.mod(np.arctan2(P[:, 2] - 20, P[:, 0] - 2) / (2 * PI) * 14, 1) - 0.5)
    ratch = union(*[bump(cyl((2, s * (W + 3.2), 20), (2, s * (W + 5.6), 20), 7, 7, 0.1), tooth) for s in (1, -1)], *[box((2, s * (W + 6.4), 20), (1.0, 0.9, 5.2), 0.2, (0, 30, 0)) for s in (1, -1)])
    fe = union(*[box((x, s * W, 15), (2.4, 3.4, 4.4), 0.2) for x in (-36, 30) for s in (1, -1)], *[ball((8, s * (W + 3.3), z), 0.9) for z in (24, 34, 48) for s in (1, -1)])
    bask = sub(cyl((-62, 0, 11), (-62, 0, 19), 7.4, 9.2, 0.3), cyl((-62, 0, 14.5), (-62, 0, 21), 7.6, 8.4))
    rim = torus((-62, 0, 19), 9.0, 0.7)
    rs = np.random.RandomState(5)
    st = [inter(ball((x, y, z), 4.4), *[(lambda P, n=n, c=(x, y, z): (P - V(*c)) @ V(*n) - 3.7) for n in [q / np.linalg.norm(q) for q in rs.normal(size=(9, 3))]], k=0.3) for x, y, z in ((-65.5, 2.6, 17.5), (-58.8, -3.4, 17.5), (-59.5, 4, 17), (-65, -4, 17))]
    vm = vime_em(-62, 252)
    return [obj([(union(*LX), CARV(253, 0)), (union(*LY), CARV(254, 1)), (union(*LZ, k=0.1), CARV(255, 2, (150, 112, 74))), (pad, pano((206, 188, 150), 256, wear=0.4)), (skein, corda((190, 162, 112), 257, 1, 0.5)), (union(ratch, fe), FERRO2),
                 (bask, vm), (rim, corda((150, 108, 64), 258, 2, 0.5)), (union(*st), pedra_(259))], reg(-73, 43.5, 21.6, 8.5, 60), 1700, h=0.5, den=1.9, max=320, hide=9, soft=0.3)]


def vime_em(x, seed):
    from acess import vime
    m = vime(seed)
    return Mat(lambda P, N: m.cor(P - V(x, 0, 0), N), lambda P: m.relevo(P - V(x, 0, 0)) * 1.4)


def pedra_(seed, c=(152, 146, 136)):
    return Mat(lambda P, N: rgb(*c) * (0.6 + 0.74 * fbm(P, 0.6, seed))[:, None], lambda P: (fbm(P, 1.2, seed + 1) - 0.5) * 0.3)


@peca
def ve_catapulta_braco():
    """braço da catapulta: viga que afina, cintas de ferro, gancho e a concha de couro cravejado"""
    arm_ = bump(path([(3, 0, 0), (-20, 0, 0), (-49, 0, 0)], [3.0, 2.8, 2.2], k=0.4), lambda P: (noise(P, (0.15, 1, 1), 261) - 0.5) * 0.3)
    wrap = union(*[torus((x, 0, 0), 2.75, 0.5, "x") for x in (-22, -23, -24, -25, -26)])
    band = union(*[torneado([(x - 1.4, 3.0), (x - 1.3, 3.3), (x + 1.3, 3.3), (x + 1.4, 3.0)]) for x in (-8.5, -33)], path([(-44, 0, -2.0), (-44, 0, -4.0), (-42.6, 0, -4.6), (-41.6, 0, -3.8)], 0.6))
    cup = sub(loft([(0.6, -53, 0, 4.4, 4.4), (3.0, -53, 0, 6.3, 6.3), (5.6, -53, 0, 7.4, 7.4)], capr=0.6), loft([(2.2, -53, 0, 3.8, 3.8), (4, -53, 0, 5.9, 5.9), (7, -53, 0, 7.1, 7.1)]))
    rim = torus((-53, 0, 5.4), 7.1, 0.55)
    nails = pregos([(-53 + 7.4 * math.cos(k * PI / 5), 7.4 * math.sin(k * PI / 5), 4.4) for k in range(10)], 0.45)
    return [obj([(arm_, CARV(262, 0, (158, 120, 78))), (wrap, corda((190, 162, 112), 263, 0, 0.6)), (union(band, rim, nails), FERRO2), (cup, couro((110, 74, 48), 264, 0.15))], reg(-61.4, 6.6, 8.4, -6, 7.4), 560, h=0.34, den=2.5, hide=9, soft=0.3)]


# ================================================================ canhão

@peca
def ve_cano():
    """cano de bronze fundido: molduras, asas em golfinho, culatra com botão, ouvido e boca funda"""
    prof = [(-23.4, 0.6), (-23, 4.6), (-21.4, 6.4), (-19.4, 6.5), (-19.2, 7.3), (-17.6, 7.3), (-17.4, 6.6), (-11.4, 6.4), (-11.2, 7.1), (-9.2, 7.1), (-9.0, 6.3), (8.8, 5.6), (9.0, 6.4), (11, 6.4), (11.2, 5.45), (23.8, 4.75), (24, 5.4), (25.4, 5.4), (25.6, 4.65), (34, 4.3), (36.4, 5.0), (38, 6.1), (39.4, 6.1), (40.2, 5.2)]
    b = sub(torneado(prof), cap((20, 0, 0), (44, 0, 0), 3.05))
    knob = union(ball((-26.6, 0, 0), 2.35), cap((-23, 0, 0), (-26, 0, 0), 1.4), k=0.7)
    tr = cyl((0, -9.6, 0), (0, 9.6, 0), 2.15, 2.15, 0.25)
    dol = mirror(path([(-4.4, 2.4, 5.2), (-3.2, 2.7, 8.0), (0, 2.8, 8.9), (3.4, 2.7, 7.6), (5.0, 2.3, 5.0)], [1.0, 0.8, 0.72, 0.85, 1.05], k=0.5))
    crest = move(inter(ell((0, 0, 0), (3.6, 3.2, 1.0)), lambda P: np.abs(P[:, 1]) - 2.6 + 0.12 * P[:, 0] ** 2 * (P[:, 0] < 0)), (15.5, 0, 5.1))
    vent = cyl((-15, 0, 6), (-15, 0, 7.6), 0.95, 0.8, 0.1)
    hole = union(cap((-15, 0, 6.6), (-15, 0, 9), 0.4))
    inside = lambda P: np.maximum(np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2) - 3.4, 20 - P[:, 0])
    return [obj([(sub(union(b, knob, tr, dol, crest, k=0.35), hole), BRONZE), (vent, FERRO2), (inter(inside, lambda P: -grow(sub(torneado(prof), cap((20, 0, 0), (44, 0, 0), 3.05)), 0.02)(P) - 0.0), liso((26, 22, 20), 0.0, 271))], reg(-29.4, 41, 10.2, -7.8, 10.2), 900, h=0.3, den=3.0, max=256, hide=9, soft=0.16)]


@peca
def ve_reparo():
    """reparo de carvalho: bochechas inteiriças, conteira, eixo, ferragens e três balas no berço"""
    def cheek(P):
        x = P[:, 0]
        top = np.interp(x, [-54, -16, -14, 16, 18], [8, 25, 26, 30, 28])
        bot = np.interp(x, [-54, -16, 0, 18], [0.6, 12.6, 14, 15])
        yc = np.interp(x, [-54, -15, 18], [5.9, 8, 8])
        return np.maximum(np.maximum(np.abs(np.abs(P[:, 1]) - yc) - 1.55, np.maximum(P[:, 2] - top, bot - P[:, 2]) * 0.86), np.maximum(-54 - x, x - 18)) * 0.94
    ch = bump(cheek, lambda P: -np.maximum(0, noise(P, 0.4, 63) - 0.62) * 0.5)
    cross = [viga((-50, -6, 4), (-50, 6, 4), 6, 6), viga((-24, -8, 16), (-24, 8, 16), 5, 5), viga((-6, -8, 16), (-6, 8, 16), 4, 5), viga((-46, 0, 7), (-46, 0, 10), 3.4, 3.4)]
    axle = union(cyl((4, -20, 15), (4, 20, 15), 2.1, 2.1, 0.2), box((4, 0, 15), (3, 12, 3), 0.4))
    st = lambda P: np.abs(np.abs(P[:, 1]) - np.interp(P[:, 0], [-54, -15, 18], [5.9, 8, 8])) - 1.95
    straps = union(*[inter(st, lambda P, a=a, b=b: np.maximum(a - P[:, 0], P[:, 0] - b), grow(cheek, 0.45)) for a, b in ((9, 12), (-20, -17.4), (-40, -37.6), (-53.4, -51))])
    cap_ = mirror(union(box((4, 8, 30.6), (4.4, 2.2, 1.0), 0.3), cyl((4, 6.2, 29.6), (4, 9.8, 29.6), 2.8, 2.8, 0.2), k=0.3))
    ring = union(torus((-57.4, 0, 4), 2.2, 0.55, "z"), cap((-53, 0, 4), (-55.4, 0, 4), 0.9), *[ball((x, s * 9.9, z), 0.6) for x, z in ((10.5, 18), (10.5, 26), (-18.7, 14.6), (-18.7, 21)) for s in (1, -1)])
    balls = union(*[ball(p, 2.6) for p in ((-34, 2.6, 13.5), (-34, -2.6, 13.5), (-30, 0, 15.2))])
    rack = viga((-37.5, 0, 11.2), (-27, 0, 12.6), 9.5, 1.4)
    return [obj([(ch, CARV(281, 0, (150, 108, 68))), (union(*cross, rack), CARV(282, 1)), (union(axle, straps, cap_, ring), FERRO2), (balls, aco((92, 94, 100), 283, 0.25, 0.1, 0.4))], ((-60.5, -20.5, -0.4), (19, 20.5, 34)), 980, h=0.42, den=2.4, max=280, hide=9, soft=0.25)]


# ================================================================ carroça

CX = -34


@peca
def ve_carroca():
    LX = [viga((CX - 24, s * 9, 15.5), (CX + 22, s * 9, 15.5), 3, 3.4) for s in (1, -1)]
    for s in (1, -1):
        LX += [viga((CX + 16, s * 9, 16), (6, s * 9.4, 23.5), 2.5, 2.5), viga((6, s * 9.4, 23.5), (43, s * 9.4, 27), 2.4, 2.4)]
        for z0, w0 in ((20, 12.6), (24.7, 13.5), (29.4, 14.4)):
            LX.append(box((CX - 1, s * w0, z0 + 1.7), (21, 0.75, 1.75), 0.25, (-s * 11, 0, 0)))
    fl = bump(box((CX - 1, 0, 18), (21, 12, 1.0), 0.15), lambda P: -0.28 * np.exp(-((np.abs(np.mod(P[:, 1] / 4 + 0.5, 1) - 0.5) * 4) / 0.2) ** 2))
    seat = box((CX + 19, 0, 32), (5, 13, 1.0), 0.3)
    LY = [seat, box((CX - 21, 0, 24), (0.8, 12, 5), 0.2), box((CX + 19, 0, 26), (0.8, 12, 7), 0.2), box((CX + 14, 0, 25), (1, 11, 6), 0.2)]
    LZ = [viga((x, s * 12.4, 15), (x, s * 15.8, 35), 2.2, 2.2) for x in (CX - 20, CX - 1, CX + 17) for s in (1, -1)]
    pole = cap((CX - 21, 13.5, 33), (CX - 21, 13.5, 50), 0.85)
    arm_ = viga((CX - 21, 13.5, 49), (CX - 27.5, 13.5, 49), 1.1, 1.1, 0.1)
    lamp = union(cyl((CX - 26.4, 13.5, 46.4), (CX - 26.4, 13.5, 47.8), 1.9, 0.6, 0.1), cyl((CX - 26.4, 13.5, 42.2), (CX - 26.4, 13.5, 43), 1.7, 1.7, 0.1), *[cap((CX - 26.4 + 1.3 * math.cos(a), 13.5 + 1.3 * math.sin(a), 42.6), (CX - 26.4 + 1.3 * math.cos(a), 13.5 + 1.3 * math.sin(a), 46.8), 0.2) for a in (0.8, 2.36, 3.9, 5.5)])
    glow = cyl((CX - 26.4, 13.5, 43), (CX - 26.4, 13.5, 46.5), 1.1, 1.1, 0.3)
    fe = union(cyl((CX, -15.5, 14), (CX, 15.5, 14), 1.5, 1.5, 0.2), *[box((x, s * 9, 15.5), (1.1, 2.0, 2.2), 0.1) for x in (CX - 20, CX + 16) for s in (1, -1)])
    return [obj([(union(*LX), CARV(291, 0, (156, 118, 78))), (fl, CARV(292, 0, (134, 100, 66))), (union(*LY), CARV(293, 1, (148, 110, 72))), (union(*LZ, pole, arm_), CARV(294, 2, (128, 94, 60))), (union(fe, lamp), FERRO2), (glow, liso((255, 206, 110), 0.2, 295, 0.05))],
                reg(CX - 29, 44.5, 17.5, 11.5, 51.5), 1250, h=0.4, den=2.1, max=288, hide=9, soft=0.25)]


@peca
def ve_carga():
    """mercadoria da carroça cheia: caixote, barril, sacos, rolos de tecido e o cofre aberto com moedas"""
    cr = box((CX - 13, -5, 25), (7, 6, 6), 0.3, (0, 0, 6))
    cr = bump(cr, lambda P: -0.3 * np.exp(-((np.abs(np.mod(P[:, 2] / 3 + 0.33, 1) - 0.5) * 3) / 0.22) ** 2))
    bars = union(*[move(box((0, 0, 0), (0.9, 6.5, 6.4), 0.2), (CX - 13 + x, -5, 25), (0, 0, 6)) for x in (-5.6, 5.6)])
    bz = lambda P: np.interp(P[:, 2], [19, 22, 26.5, 31, 34], [4.7, 5.5, 5.9, 5.5, 4.7])
    rb = lambda P: np.sqrt((P[:, 0] - CX - 4) ** 2 + (P[:, 1] - 6) ** 2)
    bar = lambda P: np.maximum(rb(P) - bz(P), np.abs(P[:, 2] - 26.5) - 7.5) * 0.9
    bar = bump(sub(bar, cyl((CX + 4, 6, 33.2), (CX + 4, 6, 36), 4.1)), lambda P: -0.2 * (np.abs(np.sin(np.arctan2(P[:, 1] - 6, P[:, 0] - CX - 4) * 7)) < 0.09))
    hoops = union(*[(lambda P, z=z: np.sqrt((rb(P) - bz(P)) ** 2 + ((P[:, 2] - z) * 0.5) ** 2) - 0.34) for z in (20.4, 23.4, 29.6, 32.6)])
    sk = []
    for x, y, z, r in ((CX + 5, -6, 19, 6.2), (CX - 3, -4.8, 24.5, 5.4)):
        b = union(ell((x, y, z + r * 0.8), (r, r * 0.86, r * 0.95)), ell((x, y, z + r * 1.75), (r * 0.36, r * 0.36, r * 0.5)), k=2.0)
        sk.append(bump(b, lambda P, x=x, y=y, z=z, r=r: 0.4 * np.sin(np.arctan2(P[:, 1] - y, P[:, 0] - x) * 9) * sstep(z + r * 0.9, z + r * 1.6, P[:, 2]) + (noise(P, 0.35, 301) - 0.5) * 0.8))
    ties = union(*[torus((x, y, z + r * 1.62), r * 0.33, 0.4) for x, y, z, r in ((CX + 5, -6, 19, 6.2), (CX - 3, -4.8, 24.5, 5.4))])
    spir = lambda P, c: 0.28 * np.sin(np.sqrt((P[:, 1] - c[0]) ** 2 + (P[:, 2] - c[1]) ** 2) * 5)
    r1 = bump(cyl((CX - 18, 8, 33.2), (CX + 7, 4.6, 34.4), 3.2, 3.2, 0.3), lambda P: spir(P, (8, 33.2)) * (P[:, 0] < CX - 17.4))
    r2 = bump(cyl((CX - 19, 1.8, 33.4), (CX + 4, 3.2, 38.6), 2.9, 2.9, 0.3), lambda P: spir(P, (1.8, 33.4)) * (P[:, 0] < CX - 18.4))
    bowl = sub(cyl((CX - 15.5, -5, 31), (CX - 15.5, -5, 33.4), 2.8, 3.4, 0.3), cyl((CX - 15.5, -5, 32.2), (CX - 15.5, -5, 35), 2.4, 3))
    coins = union(*[move(cyl((0, 0, -0.18), (0, 0, 0.18), 0.85, 0.85, 0.08), (CX - 15.5 + math.cos(k * 2.4) * 0.52 * math.sqrt(k), -5 + math.sin(k * 2.4) * 0.52 * math.sqrt(k), 33.5 - k * 0.06), (k * 37 % 40 - 20, k * 53 % 40 - 20, 0)) for k in range(16)])
    bx = reg(CX - 21, CX + 13, 13, 18.4, 42)
    return [obj([(cr, CARV(302, 0, (170, 130, 84))), (bars, CARV(303, 2, (124, 90, 58))), (bar, CARV(304, 2, (140, 96, 58))), (hoops, FERRO2), (union(*sk), pano((206, 184, 140), 305, wear=0.35)), (union(ties), corda((150, 116, 72), 306, 2, 0.6)), (r1, pano((224, 214, 190), 307, wear=0.2)), (bowl, couro((112, 74, 48), 308)), (coins, OURO)], bx, 1000, h=0.34, den=2.5, max=280, hide=9, soft=0.25),
            obj((r2, pano(seed=309, wear=0.2)), bx, 90, h=0.34, den=2.4, tint=True, hide=9)]


@peca
def ve_coleira():
    """coleira acolchoada do cavalo de tração, com hastes de madeira, guizos e fivelas (espaço do corpo do cavalo)"""
    pad = move(torus((0, 0, 0), 7.6, 1.75, "x", (0.94, 1.12)), (14.6, 0, 1.4), (0, -14, 0))
    pad = bump(pad, lambda P: 0.22 * np.sin(np.arctan2(P[:, 2] - 1.4, P[:, 1]) * 16) + (noise(P, 0.7, 311) - 0.5) * 0.2)
    ham = mirror(path([(16.8, 4.2, 9.6), (16.8, 8.2, 4.4), (16.6, 8.6, -1.2), (16.2, 5.2, -6.6)], [0.7, 0.9, 0.9, 0.7], k=0.3))
    ham = union(ham, mirror(cap((16.8, 4.2, 9.6), (17.4, 3.4, 12.8), 0.65, 0.5)))
    metal = union(mirror(ball((17.4, 3.4, 13.0), 0.85)), mirror(torus((16.4, 9.2, -0.4), 1.1, 0.3, "y")), *[ball((17.0, y, -8.0 + 0.12 * y * y), 0.85) for y in (-3, 0, 3)])
    return [obj([(pad, couro((116, 74, 46), 312, 0.22)), (ham, CARV(313, 2)), (metal, OURO)], reg(11, 19.6, 11.2, -10.6, 14.6), 460, h=0.28, den=3.0, hide=9)]


@peca
def ve_testeira():
    """testeira de aço do cavalo do cavaleiro: segue a cara, com abas nos olhos, crista e rebites"""
    def plate(P):
        x, z = P[:, 0], P[:, 2]
        t = np.clip((x + 2.4) / 14, 0, 1)
        top = 5.5 - 5.0 * t + 0.6 * np.sin(t * PI)
        w = 3.9 - 1.5 * t
        surf = top - 0.16 * P[:, 1] ** 2 * (1 + t * 0.7)
        return np.maximum(np.abs(z - surf) * 0.72 - 0.26, np.maximum(np.abs(P[:, 1]) - w, np.abs(x - 4.7) - 7.4))
    f = sub(plate, mirror(ell((4.4, 3.5, 1.4), (1.7, 1.6, 2.0))), k=0.1)
    rims = mirror(move(torus((0, 0, 0), 1.75, 0.3, "y", (1, 1.1)), (4.5, 3.45, 1.7), (24, 0, 0)))
    crest = inter(grow(plate, 0.55), lambda P: np.abs(P[:, 1]) - 0.4)
    riv = union(*[mirror(ball((x, y, z), 0.32)) for x, y, z in ((-1.6, 2.8, 4.4), (9.4, 1.6, 1.0), (7.6, 2.0, 1.6), (0.6, 3.0, 3.6))])
    spike = cap((2.0, 0, 4.6), (4.4, 0, 9.2), 0.95, 0.12)
    disc = cyl((1.6, 0, 4.3), (2.1, 0, 5.3), 1.9, 1.7, 0.2)
    return [obj([(union(f, crest, k=0.15), ACO), (union(rims, riv, disc), OURO), (spike, ACO)], ((-3.6, -4.8, -4), (12.8, 4.8, 9.8)), 300, h=0.17, den=5, hide=9, soft=0.16)]
