# Navios e cavalo de Troia. Medidas de unidades.py (ship) e unidades3.py (trojan).
from veiculos import *


def tabua(c, seed, ax=0):
    return madeira(c, seed, ax, 0.7)


# ================================================================ cavalo de Troia

def aduelas(P, z0=72, n=22):
    """emendas das tábuas em volta do lombo e pregos nas pontas"""
    a = np.arctan2(P[:, 1], P[:, 2] - z0) / (2 * PI) * n
    e = np.abs(np.mod(a, 1) - 0.5)
    return -0.55 * sstep(0.44, 0.5, e) + 0.3 * (np.mod(np.floor(a) * 0.618, 1) - 0.5)


@peca
def tr_corpo():
    HW, HL = 17, 40
    LX = [viga((-HL - 4, s * HW, 14), (HL, s * HW, 14), 5, 6) for s in (1, -1)] + [viga((-HL, s * HW, 15), (-HL - 9, s * HW, 33), 3.4, 3.4) for s in (1, -1)] + [viga((-HL + 12, s * HW, 16), (-HL - 7, s * HW, 29), 2.6, 2.6) for s in (1, -1)]
    floor_ = bump(box((-1, 0, 17.4), (38, 14, 1.0), 0.2), lambda P: -0.35 * np.exp(-((np.abs(np.mod(P[:, 1] / 5 + 0.5, 1) - 0.5) * 5) / 0.3) ** 2))
    LY = [viga((x, -HW, 14), (x, HW, 14), 5, 5) for x in (-HL + 2, -14, 12, HL - 4)] + [cyl((-HL - 9, -HW - 3, 33), (-HL - 9, HW + 3, 33), 1.7, 1.7, 0.2)]
    prof = [(-46, 3), (-43, 9), (-38, 14), (-30, 17.6), (-14, 19.6), (4, 19.4), (20, 18.4), (30, 15.6), (36, 10), (38.5, 3)]
    body = lambda P: (np.sqrt(P[:, 1] ** 2 + ((P[:, 2] - 72) / 1.04) ** 2) - np.interp(P[:, 0], [p[0] for p in prof], [p[1] for p in prof])) * 0.8
    body = inter(body, lambda P: np.maximum(-46 - P[:, 0], P[:, 0] - 38.5))
    legs = []
    for x, y, lean in ((21, 9.8, 2), (21, -9.8, 2), (-22, 9.8, -3), (-22, -9.8, -3)):
        a = 8.2 if x < 0 else 7.2
        legs.append(union(path([(x, y, 62), (x + lean * 0.6, y, 48), (x + lean, y, 37), (x + lean * 0.4, y, 29), (x, y, 22)], [a, a * 0.8, 4.4, 3.5, 4.0], k=0.8)))
    legs_ = union(*legs, k=0.1)
    f = union(body, legs_, k=2.4)
    f = bump(f, lambda P: np.where(P[:, 2] > 54, aduelas(P), -0.45 * sstep(0.42, 0.5, np.abs(np.mod(np.arctan2(np.abs(P[:, 1]) - 9.8, P[:, 0] - 21 * np.sign(P[:, 0])) / (2 * PI) * 9, 1) - 0.5))))
    hoof = union(*[loft([(18.4, x + 0.6, y, 5.6, 4.9), (21, x + 0.4, y, 4.9, 4.4), (24.4, x, y, 4.3, 4.1)]) for x, y in ((21, 9.8), (21, -9.8), (-22, 9.8), (-22, -9.8))])
    fe = [inter(grow(body, 0.55), lambda P, x=x: np.abs(P[:, 0] - x) - 1.3, lambda P: 55 - P[:, 2]) for x in (-30, -13, 20)]
    fe += [inter(grow(legs_, 0.6), lambda P: np.abs(P[:, 2] - 37) - 1.2)]
    fe += [ball((x, math.sin(a) * r, 72 + math.cos(a) * r * 1.04), 0.65) for x, r in ((-30, 18.4), (-13, 20.4), (20, 19.2)) for a in [k * 0.52 - 1.8 for k in range(8)]]
    # alçapão dos dois lados, com dobradiças
    hatch = mirror(inter(sub(grow(body, 0.75), grow(body, -0.4)), box((-21.5, 17, 64), (6.2, 8, 6.4), 0.2)))
    hinge = mirror(inter(sub(grow(body, 1.3), grow(body, 0.2)), union(box((-21.5, 17, 68), (6.8, 8, 0.8)), box((-21.5, 17, 60.4), (6.8, 8, 0.8)), box((-15.6, 17, 64), (0.9, 8, 1.2)))))
    tail = path([(-43, 0, 80), (-49, 0, 77), (-52, 0, 66), (-52.6, 0, 54), (-51.6, 0, 44)], [2.4, 3.3, 3.5, 2.6, 0.8], k=1.0)
    knot = torus((-46.6, 0, 78.4), 3.0, 0.8, "x")
    return [obj([(f, tabua((176, 134, 86), 321)), (union(*LX), CARV(322, 0)), (floor_, CARV(323, 0, (128, 94, 62))), (union(*LY), CARV(324, 1)), (hoof, CARV(325, 2, (98, 70, 48))), (hatch, tabua((132, 96, 60), 326)), (union(*fe, hinge), FERRO2), (tail, corda((196, 164, 112), 327, 2, 2.0)), (knot, couro((104, 68, 44), 328))],
                ((-57, -21.5, 10), (42, 21.5, 95)), 1900, h=0.62, den=1.75, max=336, hide=9, soft=0.4)]


@peca
def tr_pescoco():
    """pescoço e cabeça: tábuas em camadas, crina de corda, olhos de bronze, arreio de couro e testeira do reino"""
    neck = path([(-2, 0, 2), (6, 0, 18), (14, 0, 34), (20, 0, 47)], [13.2, 11.0, 8.4, 6.8], k=1.0)
    neck = (lambda g: lambda P: g(P * V(1, 1.12, 1)) * 0.9)(neck)
    skull = union(ell((23, 0, 51.5), (10.5, 6.0, 8.6)), path([(28, 0, 51), (38, 0, 47.4), (47.6, 0, 43.2)], [6.0, 5.0, 4.5], k=1.0), ell((26, 0, 45.4), (6.6, 4.8, 5.4)), k=2.4)
    skull = sub(skull, mirror(ell((51.2, 2.4, 44.4), (1.3, 1.0, 1.2))), box((47, 0, 40.4), (6.4, 6, 0.32), 0.2, (0, 14, 0)), k=0.3)
    f = union(neck, skull, k=2.0)
    lam = lambda P: np.mod((P[:, 2] * 0.86 - P[:, 0] * 0.5) / 5.4, 1)
    f = bump(f, lambda P: 0.6 * (lam(P) - 0.5) * sstep(48, 42, P[:, 2]) - 0.4 * sstep(0.42, 0.5, np.abs(np.mod(P[:, 1] / 3.4, 1) - 0.5)) * sstep(44, 48, P[:, 2]))
    ears = mirror(union(path([(16.4, 3.6, 57), (17.4, 4.4, 64), (18.6, 4.6, 70.4)], [2.4, 1.9, 0.4], k=0.5)))
    ears = sub(ears, mirror(path([(18.4, 3.8, 59), (19.2, 4.6, 64), (19.8, 4.8, 68)], [1.0, 1.1, 0.2])))
    mane = []
    for k in range(13):
        t = k / 12
        x, z = -13.5 + 28 * t, 13 + 45 * t
        s = 1 if k % 2 else -1
        mane.append(path([(x + 2, 0, z), (x - 4.5, s * 1.8, z + 3.2), (x - 8.6, s * 3.0, z - 1.0), (x - 9.6, s * 3.4, z - 7.0)], [2.0, 2.2, 1.7, 0.5], k=0.4))
    mane.append(path([(17, 0, 60), (23, 0, 62), (28.6, 0, 59), (31, 0, 55.6)], [1.8, 2.1, 1.7, 0.5], k=0.4))
    eye = mirror(union(ell((28.4, 5.2, 53.4), (2.3, 1.1, 1.9))))
    lid = mirror(path([(25.2, 5.3, 53), (28.0, 6.0, 55.6), (31.4, 5.0, 54)], 0.75, k=0.2))
    pup = mirror(ell((28.9, 6.2, 53.3), (1.1, 0.5, 1.2)))
    g = grow(f, 0.42)
    har = union(inter(g, lambda P: np.abs(P[:, 0] - 39.4 + 0.25 * (P[:, 2] - 47)) - 0.8), inter(g, lambda P: np.abs(P[:, 0] - 22.4) - 0.8, lambda P: 42 - P[:, 2]), inter(g, lambda P: np.abs(P[:, 2] - 49.0 + 0.1 * (P[:, 0] - 22)) - 0.75, lambda P: 22 - P[:, 0], lambda P: P[:, 0] - 40))
    rings = mirror(union(torus((39.2, 5.4, 47.4), 1.5, 0.5, "y"), ball((22.4, 6.4, 49), 1.0)))
    fe = union(inter(grow(f, 0.5), lambda P: np.minimum(np.abs(P[:, 2] * 0.86 - P[:, 0] * 0.5 - 13), np.abs(P[:, 2] * 0.86 - P[:, 0] * 0.5 - 26)) - 1.0, lambda P: P[:, 2] - 40))
    front = inter(grow(f, 0.5), lambda P: np.abs(P[:, 1]) - np.interp(P[:, 0], [24, 40], [4.2, 0.8]), lambda P: 24.4 - P[:, 0], lambda P: P[:, 0] - 40, lambda P: 46 - P[:, 2])
    bx = ((-26, -15.5, -9), (54, 15.5, 72))
    return [obj([(union(f, ears), tabua((182, 140, 90), 331)), (union(*mane), corda((200, 168, 116), 332, 0, 1.8)), (union(eye, rings), OURO), (union(pup, k=0), liso((34, 26, 20), 0.4, 333)), (lid, CARV(334, 0, (120, 86, 54))), (har, couro((104, 66, 42), 335, 0.2)), (fe, FERRO2)], bx, 1300, h=0.48, den=2.1, max=288, hide=9, soft=0.35),
            obj((front, pano(seed=336)), bx, 60, h=0.4, den=2.4, tint=True, hide=9)]


@peca
def tr_manta():
    """manta do reino no lombo: cai com peso, prega na barra e tem galão e franja"""
    def sh(P):
        a = np.arctan2(P[:, 1], P[:, 2] - 72)
        q = np.abs(a) / math.radians(112)
        fold = 0.75 * np.cos(P[:, 0] * 0.95 + 0.7 * np.sign(P[:, 1])) * sstep(0.55, 1, q)
        r = np.sqrt(P[:, 1] ** 2 + ((P[:, 2] - 72) / 1.04) ** 2)
        return np.maximum((np.abs(r - 21.0 - fold) - 0.42) * 0.85, np.maximum((q - 1) * 38, np.abs(P[:, 0] - 2) - 12.2))
    gal = lambda P: np.maximum(sh(P) - 0.16, np.minimum(-(np.abs(P[:, 0] - 2) - 10.4), -(np.abs(np.arctan2(P[:, 1], P[:, 2] - 72)) - math.radians(105)) * 21))
    fr = Mat(lambda P, N: rgb(228, 178, 84) * (0.62 + 0.5 * np.abs(np.sin((P[:, 0] + P[:, 2] + P[:, 1]) * 2.6)))[:, None])
    bx = ((-11.5, -23, 61), (15.5, 23, 95))
    return [obj((sh, pano(seed=341, wear=0.25)), bx, 420, h=0.45, den=2.3, max=224, tint=True, soft=0.3, hide=0.8),
            obj((gal, fr), bx, 260, h=0.42, den=2.0, hide=0.8)]


# ================================================================ navios

def casco(L, W, H, sheer, war):
    top = lambda t: H + sheer * np.abs(t) ** 2.4 * np.where(t > 0, 1.25, 1)
    bot = lambda t: -6 + np.maximum(0, t) ** 4 * 12 + np.maximum(0, -t) ** 5 * 7
    wd = lambda t: np.maximum(0.8, W * (1 - np.maximum(0, t) ** 3.2) * (1 - np.maximum(0, -t) ** 5 * 0.5))

    def hw(P):
        t = np.clip(P[:, 0] / L, -1, 1)
        u = np.clip((P[:, 2] - bot(t)) / (top(t) - bot(t)), 0, 1)
        return wd(t) * np.interp(u, [0, 0.12, 0.3, 0.5, 0.75, 1], [0.3, 0.52, 0.8, 0.94, 0.99, 1.0]), u, t
    n = 8

    def out(P):
        w, u, t = hw(P)
        st = np.mod(u * n, 1)
        step = 0.85 * (0.5 - st) * (u < 0.97)               # tábuas sobrepostas, como nos navios de verdade
        return np.maximum((np.abs(P[:, 1]) - w - step) * 0.82, np.maximum(np.maximum(P[:, 2] - top(t), bot(t) - P[:, 2]), np.abs(P[:, 0]) - L) * 0.8)
    deck = lambda t: np.minimum(top(t) - 8, H - 7)

    def hole(P):
        w, u, t = hw(P)
        return np.maximum(np.abs(P[:, 1]) - w + 1.9, np.maximum(deck(t) - P[:, 2], np.abs(P[:, 0]) - L + 3))
    f = sub(out, hole)

    def rail(P):
        w, u, t = hw(P)
        return np.maximum(np.abs(np.abs(P[:, 1]) - wd(t) + 0.3) - 1.8, np.maximum(np.abs(P[:, 2] - top(t)) - 1.4, np.abs(P[:, 0]) - L)) * 0.8

    def wale(P):
        w, u, t = hw(P)
        return np.maximum(np.maximum(np.abs(np.abs(P[:, 1]) - w) - 1.5, np.abs(u - 0.69) * (top(t) - bot(t)) - 1.0), np.abs(P[:, 0]) - L) * 0.8

    def ribs(P):
        w, u, t = hw(P)
        return np.maximum(np.maximum(np.abs(np.abs(P[:, 1]) - w + 2.2) - 1.0, np.abs(np.mod(P[:, 0] / 11 + 0.5, 1) - 0.5) * 11 - 1.0), np.maximum(deck(t) - P[:, 2], np.maximum(P[:, 2] - top(t), np.abs(P[:, 0]) - L + 8))) * 0.8

    def nails(P):
        w, u, t = hw(P)
        q = np.stack([(np.mod(P[:, 0] / 11 + 0.5, 1) - 0.5) * 11, np.abs(P[:, 1]) - w, (np.mod(u * n, 1) - 0.22) * (top(t) - bot(t)) / n], 1)
        return np.maximum(np.sqrt((q ** 2).sum(1)) - 0.62, np.abs(P[:, 0]) - L + 6)
    hulltex = tabua((204, 154, 102) if war else (220, 174, 118), 351)
    wet = Mat(lambda P, N: mix(hulltex.cor(P, N), rgb(92, 78, 58), sstep(1, -4, P[:, 2] + (noise(P, 0.4, 352) - 0.5) * 4) * 0.8), hulltex.relevo, gloss=0.12, rough=0.5)
    dk = lambda P: np.maximum(np.abs(P[:, 2] - deck(np.clip(P[:, 0] / L, -1, 1)) + 0.4) - 0.7, hole(P) - 1)
    dk = bump(dk, lambda P: -0.4 * np.exp(-((np.abs(np.mod(P[:, 1] / 4.6 + 0.5, 1) - 0.5) * 4.6) / 0.32) ** 2))
    return f, rail, wale, ribs, nails, dk, wet


def castelo(x0, x1, w, z0, z1, seed):
    """castelo de madeira: assoalho, parapeito de tábuas com ameias e postes"""
    c, h = ((x0 + x1) / 2, 0, (z0 + z1) / 2), ((x1 - x0) / 2, w, (z1 - z0) / 2)
    b = bump(box(c, h, 0.3), lambda P: -0.4 * np.exp(-((np.abs(np.mod(np.where(np.abs(P[:, 1]) > w - 1.4, P[:, 0], P[:, 1]) / 4.4 + 0.5, 1) - 0.5) * 4.4) / 0.32) ** 2))
    post = [box((x, s * w, (z0 + z1) / 2 + 3), (1.7, 1.7, (z1 - z0) / 2 + 6.5), 0.3) for x in (x0, x1) for s in (1, -1)]
    knob = [ball((x, s * w, z1 + 10.4), 1.7) for x in (x0, x1) for s in (1, -1)]
    n = max(2, int((x1 - x0) // 8))
    mer = [box((x0 + (k + 0.5) * (x1 - x0) / n, s * w, z1 + 3.5), (2.8, 0.85, 4.2), 0.3) for k in range(n) for s in (1, -1)]
    m2 = max(2, int(w * 2 // 9))
    mer += [box((x, -w + (k + 0.5) * 2 * w / m2, z1 + 3.5), (0.85, 2.8, 4.2), 0.3) for k in range(m2) for x in (x0, x1)]
    ra = [viga((x0, s * w, z1 + 8), (x1, s * w, z1 + 8), 2.4, 2.4) for s in (1, -1)] + [viga((x, -w, z1 + 8), (x, w, z1 + 8), 2.4, 2.4) for x in (x0, x1)]
    return union(b, *mer), union(*post, *knob, *ra)


@peca
def na_casco_g():
    """navio de guerra: casco trincado, carranca de dragão na proa, esporão de ferro, castelos na popa e na proa"""
    L, W, H = 84, 19, 17
    f, rail, wale, ribs, nails, dk, wet = casco(L, W, H, 15, True)
    stem = path([(L - 8, 0, -1), (L + 2, 0, 10), (L + 6, 0, 26), (L + 10, 0, 40), (L + 17, 0, 48)], [2.6, 3.0, 2.9, 2.7, 2.9], k=1.0)
    stem = (lambda g: lambda P: g(P * V(1, 1.35, 1)) * 0.85)(stem)
    head_ = union(stem, ell((L + 20, 0, 48.6), (5.4, 3.0, 3.6)), ell((L + 26, 0, 46.8), (4.4, 2.1, 2.1)), k=1.4)
    head_ = sub(head_, move(box((0, 0, 0), (5, 4, 0.7), 0.3), (L + 28, 0, 45.6), (0, 16, 0)), mirror(ell((L + 21, 2.8, 50), (1.1, 0.8, 0.9))), k=0.3)
    head_ = union(head_, *[path([(L + 8 + k * 2.4, 0, 38 + k * 3.4), (L + 4 + k * 2.4, 0, 42 + k * 3.6)], [1.5, 0.3]) for k in range(4)], mirror(path([(L + 17, 2.0, 51), (L + 13, 3.2, 54.6), (L + 9, 3.4, 55)], [1.2, 0.9, 0.2], k=0.3)), k=0.5)
    head_ = bump(head_, lambda P: 0.3 * np.abs(np.sin(P[:, 2] * 0.9 + P[:, 0] * 0.4)) * (P[:, 2] > 24))
    teeth = union(*[mirror(cap((L + 25 + k * 1.7, 1.3, 46.2 - k * 0.5), (L + 25 + k * 1.7, 1.3, 44.8 - k * 0.5), 0.5, 0.1)) for k in range(3)], mirror(ball((L + 21.4, 2.7, 50), 0.8)))
    sternp = path([(-L + 4, 0, 0), (-L - 1, 0, 14), (-L - 4, 0, 32), (-L + 1, 0, 42), (-L + 7, 0, 41)], [2.4, 2.8, 2.5, 2.0, 1.0], k=1.0)
    rud = box((-L - 3.4, 0, 8), (3.6, 1.0, 16), 0.4, (0, 4, 0))
    ramp_ = union(cap((L - 4, 0, 1), (L + 21, 0, 2), 3.5, 0.8), *[torus((L + x, 0, 1.4), 3.4 - x * 0.1, 0.6, "x") for x in (2, 8)], k=0.4)
    c1, p1 = castelo(-L + 5, -L + 30, W * 0.72, H - 2, H + 16, 1)
    c2, p2 = castelo(L * 0.52, L * 0.78, W * 0.56, H - 2, H + 14, 2)
    mst = union(cyl((2, 0, 6), (2, 0, H + 3), 5.0, 3.8, 0.4))
    return [obj([(f, wet), (dk, tabua((188, 150, 104), 361)), (union(rail, wale, ribs), CARV(362, 0, (150, 106, 68))), (nails, FERRO2), (union(c1, c2, rud), tabua((192, 146, 96), 363, 2)), (union(p1, p2, mst), CARV(364, 0, (156, 112, 72))), (union(head_, sternp), CARV(365, 2, (178, 122, 68))), (teeth, OURO), (ramp_, FERRO2)],
                ((-92, -22, -8.5), (116, 22, 60)), 2900, h=0.72, den=1.45, max=416, hide=9, soft=0.45)]


@peca
def na_casco_t():
    """navio de carga: bojudo, com a mercadoria amarrada no convés"""
    L, W, H = 70, 22, 20
    f, rail, wale, ribs, nails, dk, wet = casco(L, W, H, 11, False)
    stem = path([(L - 8, 0, -1), (L + 1, 0, 10), (L + 4, 0, 26), (L + 5, 0, 38), (L + 1, 0, 43)], [2.6, 3.0, 2.8, 2.3, 2.0], k=1.0)
    sternp = path([(-L + 4, 0, 0), (-L - 1, 0, 14), (-L - 3, 0, 34)], [2.4, 2.8, 2.2], k=1.0)
    rud = box((-L - 3.4, 0, 9), (3.6, 1.0, 17), 0.4, (0, 4, 0))
    c1, p1 = castelo(-L + 5, -L + 26, W * 0.72, H - 2, H + 16, 1)
    mst = cyl((2, 0, 8), (2, 0, H + 1), 5.0, 3.8, 0.4)
    z = H - 7
    cr, br = [], []
    for x, y, zz, s, w, a in ((20, 6, z, 7.5, 6.5, 8), (37, -5, z, 6.5, 6, 22), (21, 6, z + 13.4, 5.5, 5, 30), (20, -9, z, 6, 5, -6)):
        cr.append(bump(box((x, y, zz + w), (s, s * 0.9, w), 0.3, (0, 0, a)), lambda P: -0.35 * np.exp(-((np.abs(np.mod(P[:, 2] / 3.6, 1) - 0.5) * 3.6) / 0.3) ** 2)))
        br += [move(box((0, 0, 0), (1.0, s * 0.9 + 0.5, w + 0.4), 0.2), (x + d * math.cos(math.radians(a)), y + d * math.sin(math.radians(a)), zz + w), (0, 0, a)) for d in (-s + 1.6, s - 1.6)]
    bar, hoop = [], []
    for x, y in ((35, 9.4), (-18, -11), (-29, -10.5)):
        rb = lambda P, x=x, y=y: np.sqrt((P[:, 0] - x) ** 2 + (P[:, 1] - y) ** 2)
        bz = lambda P: np.interp(P[:, 2] - z, [0, 3.6, 7.5, 11.4, 15], [4.6, 5.4, 5.9, 5.4, 4.6])
        bar.append(lambda P, rb=rb: np.maximum(rb(P) - bz(P), np.abs(P[:, 2] - z - 7.5) - 7.5) * 0.9)
        hoop += [(lambda P, q=q, rb=rb: np.sqrt((rb(P) - bz(P)) ** 2 + ((P[:, 2] - z - q) * 0.45) ** 2) - 0.45) for q in (1.6, 4.8, 10.2, 13.4)]
    sk = []
    for x, y, r in ((-22, 9, 6.4), (-11, 12, 5.6), (-31, 10.5, 5.6)):
        sk.append(bump(union(ell((x, y, z + r * 0.8), (r, r * 0.86, r * 0.95)), ell((x, y, z + r * 1.7), (r * 0.36, r * 0.36, r * 0.5)), k=2.0), lambda P: (noise(P, 0.35, 371) - 0.5) * 1.2))
    coil = union(*[torus((-6, -13, z + 0.8 + k * 1.3), 4.0 - k * 0.3, 0.8) for k in range(3)])
    return [obj([(f, wet), (dk, tabua((196, 158, 110), 372)), (union(rail, wale, ribs), CARV(373, 0, (156, 112, 74))), (union(nails, *hoop), FERRO2), (union(c1, rud, *cr), tabua((208, 162, 108), 374, 2)), (union(p1, mst, *br), CARV(375, 0, (156, 112, 72))), (union(stem, sternp), CARV(376, 2, (134, 98, 62))), (union(*bar), CARV(377, 2, (142, 98, 60))), (union(*sk), pano((206, 184, 140), 378, wear=0.35)), (coil, corda((190, 162, 112), 379, 2, 1.6))],
                ((-78, -25, -8.5), (79, 25, 48)), 2900, h=0.68, den=1.5, max=416, hide=9, soft=0.45)]


def VELA(w, h):
    """vela enfunada em gomos costurados, com cabos na barra. Base em z = 0"""
    def sh(P):
        v, u = np.clip(P[:, 2] / h, 0, 1), P[:, 1] / (w / 2)
        bow = np.sin((1 - v) * PI * 0.86 + 0.18) * 9.5 * (1 - 0.35 * u * u)
        ribs_ = 0.6 * np.abs(np.sin(u * PI * 3))
        low = 2.6 * (1 - u * u)
        return np.maximum((np.abs(P[:, 0] - bow - ribs_) - 0.42) * 0.8, np.maximum(np.abs(P[:, 1]) - w / 2 + 1.6 * np.sin(v * PI), np.maximum(P[:, 2] - h, low - P[:, 2])))
    seams = lambda P: np.minimum(np.abs(np.mod(P[:, 1] / (w / 6) + 0.5, 1) - 0.5) * w / 6, np.abs(np.mod(P[:, 2] / (h / 4) + 0.5, 1) - 0.5) * h / 4)
    base = pano((255, 253, 248), 381, wear=0.15)
    m = Mat(lambda P, N: base.cor(P, N) * (1 - 0.24 * np.exp(-(seams(P) / 0.35) ** 2))[:, None], base.relevo)
    return obj((sh, m), ((-3, -w / 2 - 1, -1), (12, w / 2 + 1, h + 1)), 330, h=0.5, den=1.6, max=224, tint=True, soft=0.35, hide=0.8)


@peca
def na_vela():
    return [VELA(58, 56)]


@peca
def na_canhoneira():
    """portinhola aberta do navio, com a boca do canhão para fora (+y), moldura, tampa erguida e dobradiças"""
    fr = sub(box((0, 0.2, 0), (6.6, 1.6, 5.8), 0.3), box((0, 0, 0), (4.6, 4, 3.9), 0.2))
    back = box((0, -0.9, 0), (5, 0.4, 4.2))
    lid = box((0, 4.9, 7.4), (5.6, 4.4, 0.7), 0.3, (17, 0, 0))
    hin = union(*[box((x, 4.2, 7.9), (0.7, 4.4, 0.5), 0.2, (17, 0, 0)) for x in (-3.4, 3.4)], *[cap((x, 8.4, 7.8), (x, 0.8, 1.0), 0.25) for x in (-5.4, 5.4)])
    g = lambda P: torneado([(-3, 3.2), (3.4, 3.0), (3.6, 3.6), (4.8, 3.6), (5.0, 2.8), (10.4, 2.5), (11.4, 3.2), (12.8, 3.5), (13.4, 3.0)])(np.stack([P[:, 1], P[:, 0], P[:, 2] - 0.05 * P[:, 1]], 1))
    gun = sub(g, cap((0, 7, 0.4), (0, 16, 0.8), 1.8))
    return [obj([(fr, CARV(391, 0, (112, 80, 52))), (back, liso((24, 20, 18), 0, 392)), (hin, FERRO2), (gun, BRONZE)], ((-7.4, -2.6, -6.6), (7.4, 14, 11)), 330, h=0.3, den=2.8, hide=9, soft=0.2),
            obj((lid, tabua((236, 230, 220), 393)), ((-7, 0, 4), (7, 10, 11)), 30, h=0.3, den=2.8, tint=True, hide=9)]
