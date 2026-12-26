# Armas, ferramentas, escudos e projéteis. A mão segura na origem; o cabo corre em +x; o fio olha para -z.
from pecas import *

CABO, CABO2 = madeira((150, 112, 72), 91), madeira((112, 80, 52), 92)
FIO = aco((214, 220, 228), 93, 0.0, 0.03, 0.15)


def fio(f0, f1):
    return lambda P: f0(P)


def chapa(poly, t, k=0.0):
    """chapa com contorno em (x, z): polígono; meia espessura t(P)"""
    pts = np.array(poly, F)

    def f(P):
        p = P[:, [0, 2]]
        d = np.full(len(P), 1e9, F)
        s = np.ones(len(P), F)
        n = len(pts)
        j = n - 1
        for i in range(n):
            e = pts[j] - pts[i]
            w = p - pts[i]
            b = w - e * np.clip((w @ e) / (e @ e + 1e-9), 0, 1)[:, None]
            d = np.minimum(d, (b * b).sum(1))
            c0, c1 = p[:, 1] >= pts[i][1], p[:, 1] < pts[j][1]
            c2 = e[0] * w[:, 1] > e[1] * w[:, 0]
            fl = (c0 & c1 & c2) | (~c0 & ~c1 & ~c2)
            s = np.where(fl, -s, s)
            j = i
        d2 = s * np.sqrt(d)
        th = t(P, -d2) if callable(t) else t
        q = np.stack([d2, np.abs(P[:, 1]) - th], 1)
        return (np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0)) * 0.8
    return f


def punho(x0, x1, r=0.95, c=(84, 56, 38), seed=94):
    """tira de couro enrolada no cabo"""
    m = couro(c, seed)
    f = bump(cap((x0, 0, 0), (x1, 0, 0), r), lambda P: 0.16 * (np.abs(np.sin(P[:, 0] * 2.7 + np.arctan2(P[:, 2], P[:, 1]) * 0.5)) - 0.5))
    return f, m


def curvo(x0, x1, r0, r1, bow=0.35, seed=95):
    """cabo de madeira falquejada: leve curva e nós"""
    a = [(x0 + (x1 - x0) * t, 0, bow * math.sin(t * PI)) for t in (0, 0.2, 0.4, 0.6, 0.8, 1)]
    return bump(path(a, [r0 + (r1 - r0) * t for t in (0, 0.2, 0.4, 0.6, 0.8, 1)], k=0.1), lambda P: (noise(P, (0.35, 1.2, 1.2), seed) - 0.5) * 0.2)


@peca
def ar_machado():
    """machado de lenhador: cabo curvo com ressalto no fim, olho batido e lâmina em barba com fio polido"""
    cabo = union(curvo(-4.4, 19.4, 0.82, 0.72), ell((-4.5, 0, -0.2), (1.2, 0.95, 1.15)), k=0.6)
    out = [(14.7, 1.9), (18.2, 2.1), (18.7, -1.2), (20.2, -4.8), (21.3, -7.2), (17.2, -8.5), (12.6, -7.8), (13.9, -4.6), (14.5, -1.4)]
    z = lambda P: P[:, 2]
    head = chapa(out, lambda P, d: 0.12 + 0.95 * sstep(-7.8, 0.6, z(P)) ** 1.5 + 0.0 * d)
    eye = union(head, box((16.4, 0, 0.6), (1.85, 1.12, 1.75), 0.35), k=0.6)
    edge = inter(head, lambda P: z(P) + 6.3 + 0.12 * (P[:, 0] - 17) ** 2 * 0.3)
    return [obj([(cabo, CABO), (sub(eye, edge), FERRO), (edge, FIO)], ((-6, -1.8, -9), (22, 1.8, 3)), 300, h=0.12, den=6, soft=0.14)]


@peca
def ar_picareta():
    cabo = union(curvo(-4.4, 18.6, 0.82, 0.78, 0.2), ell((-4.4, 0, 0), (1.1, 0.95, 0.95)), k=0.5)
    arm = path([(12.4, 0, -10.2), (14.8, 0, -5.6), (16.3, 0, 0), (14.8, 0, 5.6), (12.6, 0, 9.6)], [0.14, 0.72, 1.12, 0.72, 0.42], k=0.4)
    chis = box((12.9, 0, 9.0), (0.4, 1.1, 1.6), 0.15, (0, -22, 0))
    eye = box((16.2, 0, 0), (1.5, 1.35, 1.75), 0.4)
    head = union(arm, chis, eye, k=0.7)
    tip = inter(head, lambda P: 7.6 - np.abs(P[:, 2]))
    return [obj([(cabo, CABO), (sub(head, tip), FERRO), (tip, FIO)], ((-6, -2, -11), (18.8, 2, 11)), 260, h=0.13, den=5.6, soft=0.14)]


@peca
def ar_martelo():
    cabo = union(curvo(-4, 12, 0.85, 0.7, 0.1), ell((-3.9, 0, 0), (0.9, 0.95, 0.95)), k=0.4)
    head = union(cyl((10.8, 0, -3.6), (10.8, 0, -2.0), 1.75, 1.75, 0.3), cyl((10.8, 0, -2.4), (10.8, 0, 2.0), 1.25, 1.3, 0.2), box((10.8, 0, 0), (1.4, 1.35, 1.2), 0.3), k=0.4)
    claw = mirror(path([(10.8, 0.5, 1.8), (10.6, 0.75, 3.2), (9.5, 0.85, 4.6)], [0.95, 0.65, 0.2], k=0.4))
    face = cyl((10.8, 0, -3.75), (10.8, 0, -3.35), 1.62, 1.7, 0.1)
    return [obj([(cabo, CABO), punho(-3.2, 0.4), (union(head, claw, k=0.4), FERRO), (face, FIO)], ((-5.2, -2.2, -4.4), (13, 2.2, 5.4)), 260, h=0.12, den=6.4, soft=0.14)]


@peca
def ar_foice():
    """foice: cabo torneado, espiga e lâmina em meia-lua com serrilha no fio de dentro"""
    cabo = lambda P: np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2) - (0.82 + 0.2 * np.cos((P[:, 0] + 1) * 0.9))
    cabo = inter(cabo, lambda P: np.abs(P[:, 0] - 1.4) - 4.4, k=0.5)
    C0, R0 = (7.4, 6.2), 6.7

    def blade(P):
        x, z = P[:, 0] - C0[0], P[:, 2] - C0[1]
        r = np.sqrt(x * x + z * z)
        a = np.mod(np.arctan2(z, x) + PI / 2 + 0.25, 2 * PI)           # 0 no cabo
        t = a / 3.75
        w = 0.95 * np.clip(1 - t, 0, 1) ** 0.6 + 0.05
        mid = R0 - w
        th = 0.08 + 0.26 * np.clip((r - mid) / w * 0.5 + 0.5, 0, 1)
        q = np.stack([np.maximum(np.abs(r - mid) - w, (t - 1) * 4), np.abs(P[:, 1]) - th], 1)
        return (np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0)) * 0.85
    edge = inter(blade, lambda P: np.sqrt((P[:, 0] - C0[0]) ** 2 + (P[:, 2] - C0[1]) ** 2) - 5.6)
    tang = cap((5.4, 0, 0), (7.6, 0, -0.4), 0.62, 0.42)
    return [obj([(cabo, CABO), (union(sub(blade, edge), tang, k=0.2), FERRO), (edge, FIO)], ((-3.8, -1.4, -1.6), (14.6, 1.4, 13.4)), 300, h=0.11, den=6.4, soft=0.12)]


@peca
def ar_lanca():
    """lança: haste de freixo, alvado rebitado, ponta em folha com nervura e conto de ferro"""
    haste = bump(cap((-19, 0, 0), (39, 0, 0), 0.78, 0.66), lambda P: (noise(P, (0.3, 1.5, 1.5), 96) - 0.5) * 0.14)
    leaf = chapa([(41.4, 0.7), (44.0, 2.25), (46.4, 1.9), (52.6, 0.0), (46.4, -1.9), (44.0, -2.25), (41.4, -0.7)], lambda P, d: 0.05 + 0.42 * np.clip(1 - np.abs(P[:, 2]) / 2.2, 0, 1))
    sock = union(cap((36.6, 0, 0), (42.6, 0, 0), 1.06, 0.62), torus((36.6, 0, 0), 0.95, 0.24, "x"), torus((38.4, 0, 0), 0.92, 0.16, "x"), k=0.12)
    butt = union(cap((-22.6, 0, 0), (-19, 0, 0), 0.12, 1.0), torus((-18.6, 0, 0), 0.86, 0.2, "x"), k=0.2)
    cord = bump(cap((-3, 0, 0), (3, 0, 0), 0.9), lambda P: 0.12 * np.sin(P[:, 0] * 7))
    return [obj([(haste, CABO), (union(sock, butt), FERRO), (leaf, FIO), (cord, couro((92, 62, 42), 97))], ((-23.4, -1.6, -2.8), (53.4, 1.6, 2.8)), 270, h=0.14, den=4.4, soft=0.12)]


def ESPADA(L, tris=330, gold=False):
    """espada: lâmina com canelura, guarda curva, punho de couro com arame e pomo facetado"""
    w = lambda x: 1.32 * (1 - 0.3 * np.clip((x - 2) / (L - 2), 0, 1))

    def blade(P):
        x = P[:, 0]
        W = np.where(x < L - 3, w(x), w(L - 3) * np.clip((L + 1.8 - x) / 4.8, 0, 1) ** 0.75)
        z = np.abs(P[:, 2])
        t = 0.04 + 0.44 * np.clip(1 - z / np.maximum(W, 0.05), 0, 1) ** 0.7
        t = t - 0.17 * np.exp(-(z / 0.34) ** 2) * (x < L * 0.68)
        d = np.maximum(np.maximum(z - W, np.abs(P[:, 1]) - t), np.maximum(1.6 - x, x - L - 1.8))
        return d * 0.8
    g = path([(2.35, 0, -4.4), (1.75, 0, -2.2), (1.6, 0, 0), (1.75, 0, 2.2), (2.35, 0, 4.4)], [0.62, 0.5, 0.62, 0.5, 0.62], k=0.3)
    g = union(g, box((1.7, 0, 0), (0.62, 0.8, 1.0), 0.2), k=0.3)
    pom = inter(ell((-5.2, 0, 0), (1.25, 0.95, 1.45)), box((-5.2, 0, 0), (1.2, 0.72, 1.4), 0.25), k=0.2)
    grip = union(cap((-4.2, 0, 0), (1.2, 0, 0), 0.68, 0.78), k=0)
    grip = bump(grip, lambda P: 0.13 * (np.abs(np.sin(P[:, 0] * 3.1 + np.arctan2(P[:, 2], P[:, 1]) * 0.5)) - 0.5))
    m = OURO if gold else FERRO
    return [obj([(blade, FIO), (union(g, pom), m), (grip, couro((74, 48, 34) if not gold else (112, 34, 36), 98))], ((-7, -1.6, -5.4), (L + 2.4, 1.6, 5.4)), tris, h=0.11, den=6.4, soft=0.1)]


@peca
def ar_espada():
    return ESPADA(25)


@peca
def ar_espada_rei():
    return ESPADA(25, 340, True)


@peca
def ar_montante():
    return ESPADA(30)


# ---------------------------------------------------------------- arco (medidas de unidades.py: BOW_H 22, BOW_D 7, BOW_Z 2)

def BA(z):
    t = z / 22
    return (1 - t * t) * 7 - 7


@peca
def ar_arco():
    """punho do arco: teixo com o couro enrolado e o começo das duas lâminas"""
    pts = [(BA(z), 0, z + 2) for z in (-4.6, -2, 0, 2, 4.6)]
    f = path(pts, [0.95, 1.02, 1.05, 1.02, 0.95], k=0.2)
    wrap = bump(path([(BA(z), 0, z + 2) for z in (-4.0, -2, 0)], 1.18, k=0.2), lambda P: 0.13 * np.sin(P[:, 2] * 6))
    return [obj([(f, madeira((150, 96, 54), 99, 2)), (wrap, couro((78, 52, 36), 100))], ((-2, -1.6, -3.8), (1.6, 1.6, 7.8)), 110, h=0.12, den=6)]


def LAMINA(s):
    x0, z0 = BA(22 * 0.18), 22 * 0.18
    zs = [22 * (0.18 + 0.82 * k / 8) for k in range(9)]
    pts = [(BA(z) - x0, 0, s * (z - z0)) for z in zs]
    f = path(pts, [0.95 - 0.066 * k for k in range(9)], k=0.15)
    f = inter(f, lambda P: np.abs(P[:, 1]) - 0.72, k=0.2)
    e = pts[-1]
    nock = union(path([(e[0], 0, e[2] - s * 1.3), (e[0] - 0.2, 0, e[2]), (e[0] + 0.5, 0, e[2] + s * 1.2)], [0.52, 0.58, 0.18], k=0.2), k=0)
    lo, hi = (-9, -1.2, -1.2 if s > 0 else -20.5), (1.4, 1.2, 20.5 if s > 0 else 1.2)
    return [obj([(f, madeira((158, 104, 60), 101, 2)), (nock, liso((216, 200, 168), 0.3, 102))], (lo, hi), 120, h=0.12, den=5.4)]


@peca
def ar_lamina_c():
    return LAMINA(1)


@peca
def ar_lamina_b():
    return LAMINA(-1)


# ---------------------------------------------------------------- projéteis

def FLECHA(L=22.0, tris=130):
    """flecha: vara reta, ponta barbelada, três penas (a guia na cor do reino) e nó de chifre. Centro no meio, ponta em +x"""
    a, b = -L / 2, L / 2
    vara = cap((a + 0.4, 0, 0), (b - 2, 0, 0), 0.3)
    tip = chapa([(b - 3.0, 0.32), (b - 3.6, 1.15), (b + 0.6, 0.0), (b - 3.6, -1.15), (b - 3.0, -0.32)], lambda P, d: 0.05 + 0.24 * np.clip(1 - np.abs(P[:, 2]) / 1.1, 0, 1))
    sock = cap((b - 5, 0, 0), (b - 2.2, 0, 0), 0.44, 0.32)
    nock = sub(cap((a, 0, 0), (a + 1.2, 0, 0), 0.44), box((a - 0.4, 0, 0), (0.7, 1, 0.13)))

    def pena(ang):
        ca, sa = math.cos(ang), math.sin(ang)

        def f(P):
            x = P[:, 0] - a
            u, v = P[:, 1] * ca + P[:, 2] * sa, -P[:, 1] * sa + P[:, 2] * ca
            H = 1.45 * np.clip((x - 1.2) / 1.1, 0, 1) * np.clip((6.8 - x) / 4.2, 0, 1) ** 0.6
            return np.maximum(np.maximum(np.abs(v) - 0.11, np.maximum(-u, u - 0.2 - H)), np.maximum(1.2 - x, x - 6.8)) * 0.7
        return f
    bind = union(cap((a + 1.0, 0, 0), (a + 1.6, 0, 0), 0.42), cap((a + 6.6, 0, 0), (a + 7.4, 0, 0), 0.4))
    bx = lambda x0, x1, r: ((x0, -r, -r), (x1, r, r))
    pm = fios((236, 230, 216), 103, (3.5, 0.5, 0.5), 0.05, cont=0.18)
    return [obj([(vara, CABO), (union(sock, tip, k=0.1), FERRO), (nock, liso((216, 200, 168), 0.2, 104)), (bind, corda((190, 170, 130), 105, 0, 0.25)), (union(pena(PI * 7 / 6), pena(-PI / 6)), pm)], bx(a - 0.8, b + 1, 2), tris, h=0.085, den=6, soft=0.08, hide=9),
            obj((pena(PI / 2), pm), bx(a, a + 8, 2), 14, h=0.085, den=6, soft=0.08, tint=True, hide=9)]


@peca
def pr_flecha():
    return FLECHA()


@peca
def pr_bala():
    """bala de ferro fundido: emenda do molde e poros"""
    f = bump(ball((0, 0, 0), 2.6), lambda P: 0.07 * np.exp(-(P[:, 2] / 0.12) ** 2) - 0.16 * sstep(0.7, 0.85, noise(P, 1.6, 5)))
    return [obj((f, aco((92, 94, 100), 106, 0.25, 0.1, 0.4)), ((-3, -3, -3), (3, 3, 3)), 90, h=0.13, den=5)]


@peca
def pr_pedra():
    """pedra de catapulta: bloco desbastado com quinas quebradas e marcas do cinzel"""
    r = np.random.RandomState(8)
    planes = [plane(n / np.linalg.norm(n), 5.0 + 0.7 * r.rand()) for n in r.normal(size=(15, 3))]
    f = inter(ball((0, 0, 0), 6.1), *planes, k=0.5)
    f = bump(f, lambda P: (fbm(P, 0.55, 7) - 0.5) * 0.9 - 0.12 * (np.abs(np.sin((P[:, 0] + P[:, 2] * 0.6) * 2.2)) > 0.92))
    c = rgb(150, 144, 134)
    m = Mat(lambda P, N: mix(c * (0.62 + 0.72 * fbm(P, 0.8, 9))[:, None], rgb(110, 116, 78), sstep(0.62, 0.8, fbm(P, 0.35, 12)) * 0.5), lambda P: (fbm(P, 1.6, 10) - 0.5) * 0.3)
    return [obj((f, m), ((-6.6, -6.6, -6.6), (6.6, 6.6, 6.6)), 130, h=0.24, den=4.4)]


# ---------------------------------------------------------------- escudos (o brasão continua sendo uma figura à parte, por cima)

def ripas(P, n=7, w=3.0):
    return np.abs(np.sin(P[:, 0] / w * PI))


@peca
def es_redondo():
    """escudo redondo: tábuas pintadas em gomos, aro de ferro cravejado e disco do brasão. Face para +y, bojo de verdade"""
    R = 9.9
    rad = lambda P: np.sqrt(P[:, 0] ** 2 + P[:, 2] ** 2)
    yf = lambda P: 2.4 - 1.6 * (rad(P) / R) ** 2
    disc = lambda P: np.maximum(np.abs(P[:, 1] - yf(P) + 0.45) - 0.45, rad(P) - R + 0.3) * 0.93
    disc = bump(disc, lambda P: -0.12 * (ripas(P) < 0.13))
    seg = lambda P: np.sin(np.arctan2(P[:, 2], P[:, 0]) * 4) > 0
    tinted = lambda P: ~(seg(P) & (rad(P) > 5.9)) & (P[:, 1] > yf(P) - 0.7)
    wear = lambda P: sstep(0.62, 0.72, fbm(P, 0.9, 14)) * sstep(3, 9, rad(P))
    wood = madeira((150, 114, 74), 111, 2)
    tint_c = Mat(lambda P, N: mix(np.tile(rgb(236, 232, 224), (len(P), 1)) * (0.86 + 0.24 * noise(P, (3, 3, 0.4), 15))[:, None], wood.cor(P, N), wear(P) * 0.75))
    bone = Mat(lambda P, N: mix(np.where(P[:, 1:2] > yf(P)[:, None] - 0.7, rgb(214, 200, 168), rgb(128, 94, 60)) * (0.8 + 0.34 * noise(P, (3, 3, 0.4), 16))[:, None], wood.cor(P, N), wear(P) * 0.8))
    rim = lambda P: np.sqrt((rad(P) - R + 0.15) ** 2 + ((P[:, 1] - 0.55) * 0.75) ** 2) - 0.62
    ring = lambda P: np.sqrt((rad(P) - 5.85) ** 2 + (P[:, 1] - yf(P) - 0.02) ** 2) - 0.32
    riv = rebites([((R - 0.2) * math.cos(k * PI / 6 + 0.2), 1.15, (R - 0.2) * math.sin(k * PI / 6 + 0.2)) for k in range(12)], 0.36)
    strap = union(cap((-3.4, -0.3, 1.6), (3.4, -0.3, 1.6), 0.5), cap((-3.4, -0.3, -1.6), (3.4, -0.3, -1.6), 0.5))
    bx = ((-10.8, -1.4, -10.8), (10.8, 3.6, 10.8))
    a = lambda P: np.maximum(disc(P), np.where(tinted(P), -1, 1) * 0.02)
    face = lambda P: np.maximum(disc(P), np.where(seg(P) & (rad(P) > 5.9), 0.4, -0.4))
    back = lambda P: np.maximum(disc(P), np.where(seg(P) & (rad(P) > 5.9), -0.4, 0.4))
    return [obj((disc, tint_c), bx, 150, h=0.2, den=5, tint=True, hide=9, gomo=1),
            obj([(union(rim, k=0), FERRO), (ring, OURO), (riv, ACO), (strap, couro((84, 56, 38), 112))], bx, 420, h=0.17, den=5, max=224, hide=9)]


def ESCUDO(w=14.0, h=18.6, tris=150):
    """escudo de cavaleiro: madeira forrada de couro pintado, bojo largo, aro de aço, cravos de latão e correias atrás"""
    top, bot, bow = h * 0.42, -h * 0.58, 2.5
    W = lambda z: np.where(z > top - h * 0.4, w / 2, w / 2 * np.clip(1 - np.clip((top - h * 0.4 - z) / (h * 0.6), 0, 1) ** 1.9, 0, 1) ** 0.72)
    y0 = lambda P: 1.5 + bow * (1 - (P[:, 0] / (w / 2)) ** 2)
    out = lambda P: np.maximum((np.abs(P[:, 0]) - W(P[:, 2])) * 0.8, np.maximum(P[:, 2] - top, bot - P[:, 2]))
    slab = lambda P: np.maximum(np.abs(P[:, 1] - y0(P) + 0.42) - 0.42, out(P)) * 0.8
    leather = Mat(lambda P, N: mix(np.where((P[:, 1] > y0(P) - 0.6)[:, None], rgb(238, 234, 226), rgb(206, 170, 130)) * (0.84 + 0.3 * fbm(P, 0.8, 17))[:, None], rgb(150, 120, 88), sstep(0.66, 0.74, fbm(P, 1.3, 18)) * 0.6), lambda P: (fbm(P, 1.5, 19) - 0.5) * 0.12, gloss=0.12, rough=0.4)
    rim = lambda P: np.sqrt(np.maximum(np.abs(out(P)) - 0.28, 0) ** 2 + np.maximum(np.abs(P[:, 1] - y0(P) + 0.3) - 0.62, 0) ** 2) - 0.2
    pts = [(w * 0.44, top - 0.7), (-w * 0.44, top - 0.7), (0, top - 0.6), (w * 0.455, top - h * 0.36), (-w * 0.455, top - h * 0.36), (w * 0.36, top - h * 0.7), (-w * 0.36, top - h * 0.7), (0, bot + 1.4)]
    riv = rebites([(x, 1.5 + bow * (1 - (x / (w / 2)) ** 2) + 0.25, z) for x, z in pts], 0.5)
    strap = union(*[cap((-3.4, 0.2, z), (3.4, 0.2, z), 0.5) for z in (2.0, -2.4)])
    bx = ((-w / 2 - 1, -1, bot - 1), (w / 2 + 1, 5.2, top + 1))
    return [obj((slab, leather), bx, tris, h=0.18, den=5.4, max=200, tint=True, hide=9),
            obj([(rim, ACO), (riv, OURO), (strap, couro((84, 56, 38), 113))], bx, 330, h=0.15, den=5, hide=9)]


@peca
def es_infante():
    return ESCUDO()


@peca
def es_cavaleiro():
    return ESCUDO(14.4, 20)


# ---------------------------------------------------------------- mosquete, vara de pesca, maleta

@peca
def ar_mosquete():
    """mosquete de mecha: cano oitavado, coronha de nogueira, braçadeiras, fecho com serpentina e vareta"""
    octo = lambda P: np.maximum(np.maximum(np.abs(P[:, 1]), np.abs(P[:, 2] - 0.95)), (np.abs(P[:, 1]) + np.abs(P[:, 2] - 0.95)) * 0.7071) - (0.92 - 0.007 * P[:, 0])
    barrel = sub(union(inter(octo, lambda P: np.maximum(0 - P[:, 0], P[:, 0] - 34)), torus((33.8, 0, 0.95), 0.72, 0.28, "x"), k=0.1), cap((30, 0, 0.95), (36, 0, 0.95), 0.42))
    fore = cap((-3, 0, -0.35), (24.6, 0, -0.35), 0.98, 0.76)
    butt = loft([(4, 0.4, 0, 0.75, 0.75), (8, 1.2, 0, 1.4, 0.85), (14.6, 3.1, 0, 2.75, 0.98)], pw=2.6, capr=0.25)
    # a coronha é montada em pé e deitada para trás
    butt = move(lambda P: butt_(P), (0, 0, 0)) if False else (lambda g: lambda P: g(np.stack([0.4 - P[:, 2], P[:, 1], -P[:, 0]], 1)))(butt)
    stock = union(fore, butt, cap((-4.6, 0, -0.2), (-1.0, 0, 0.0), 0.95, 1.05), k=0.6)
    bands = union(*[torus((x, 0, 0.3), 1.22, 0.24, "x", (1, 1.12)) for x in (9, 17, 23.6)])
    lock = union(box((-0.6, -1.12, 0.35), (2.5, 0.2, 0.8), 0.15), path([(0.6, -1.4, 0.9), (0.2, -1.5, 2.6), (-1.4, -1.45, 3.4)], [0.3, 0.28, 0.24], k=0.1), box((1.6, -1.35, 0.95), (0.7, 0.45, 0.24), 0.1), path([(-2.0, 0, -1.3), (-2.6, 0, -2.6), (-4.6, 0, -2.4), (-5.2, 0, -1.4)], 0.2), k=0.1)
    match = path([(-0.4, -1.5, 3.7), (-1.8, -1.5, 3.4), (-2.8, -1.7, 1.8), (-2.6, -1.8, -0.4)], 0.26, k=0.1)
    rod = cap((7, 0, -1.55), (32, 0, -1.2), 0.24)
    plate = inter(grow(butt, 0.1), lambda P: P[:, 0] + 14.1)
    return [obj([(stock, madeira((118, 76, 46), 115)), (union(barrel, bands, lock), FERRO), (plate, OURO), (match, corda((190, 168, 124), 116, 0, 0.5)), (rod, CABO2)], ((-15.4, -2.4, -7), (35, 1.8, 4.4)), 480, h=0.13, den=5.6, max=240, soft=0.12)]


@peca
def ac_maleta():
    """maleta do médico: couro cheio de marcas, boca de ferro, fecho de latão e faixa na cor do reino"""
    body = bump(loft([(-8.4, 0, 0, 4.0, 1.95), (-5.4, 0, 0, 4.15, 2.0), (-2.8, 0, 0, 3.7, 1.0), (-2.2, 0, 0, 3.5, 0.5)], pw=5, capr=0.35), lambda P: (noise(P, 0.6, 4) - 0.5) * 0.24)
    jaw = union(cap((-3.6, 0, -2.2), (3.6, 0, -2.2), 0.42), mirror(box((0, 0, 0), (0, 0, 0))) if False else cap((-3.7, 0, -2.2), (-3.9, 0, -4.4), 0.3), cap((3.7, 0, -2.2), (3.9, 0, -4.4), 0.3))
    hand = path([(-1.9, 0, -2.2), (-1.7, 0, -0.1), (0, 0, 0.35), (1.7, 0, -0.1), (1.9, 0, -2.2)], [0.3, 0.36, 0.5, 0.36, 0.3], k=0.2)
    lock = union(box((0, 0.75, -2.7), (0.62, 0.35, 0.7), 0.12), *[ball((x, s * 1.5, z), 0.28) for x in (-3.1, 3.1) for z in (-7.4,) for s in (1, -1)])
    st = lambda P: np.maximum(np.maximum(body(P) - 0.16, -(body(P) + 0.3)), np.abs(P[:, 2] + 6.1) - 0.55)
    bx = ((-5, -2.8, -9.2), (5, 2.8, 1.4))
    return [obj([(body, couro((112, 72, 44), 117, 0.25)), (jaw, FERRO), (hand, couro((74, 48, 34), 118)), (lock, OURO)], bx, 300, h=0.13, den=6),
            obj((st, pano(seed=119)), bx, 60, h=0.13, den=5, tint=True, hide=9)]


@peca
def ar_vara():
    """vara de pesca de bambu com nós, passadores e linha enrolada no punho"""
    pts = [(-5.4, 0, 0), (4, 0, 0), (13, 0, 0.05), (22, 0, -0.1), (29, 0, -0.45), (34, 0, -0.9)]
    f = bump(path(pts, [0.72, 0.62, 0.5, 0.38, 0.27, 0.16], k=0.05), lambda P: 0.1 * np.exp(-((np.mod(P[:, 0], 4.2) - 2.1) / 0.22) ** 2))
    line = bump(cap((1.8, 0, 0), (3.8, 0, 0), 0.86), lambda P: 0.07 * np.sin(P[:, 0] * 16))
    return [obj([(f, madeira((196, 164, 96), 120)), (line, corda((222, 214, 194), 121, 0, 0.22)), punho(-4.6, 1.2, 0.86)], ((-6.6, -1.2, -1.8), (34.8, 1.2, 1.2)), 200, h=0.1, den=4.6, soft=0.1)]
