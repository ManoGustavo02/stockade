# Escultura por campos de distância: cada forma é uma função que recebe pontos (N,3) e devolve a distância até a
# superfície (negativa por dentro). Somando formas com emenda macia sai carne, pano e metal sem emenda visível.
import math
import numpy as np

PI = math.pi
F = np.float32


def V(*a):
    return np.array(a, F)


# ---------------------------------------------------------------- formas

def ell(c, r):
    c, r = V(*c), V(*r)

    def f(P):
        q = (P - c) / r
        k0 = np.sqrt((q * q).sum(1)) + 1e-6
        k1 = np.sqrt(((q / r) ** 2).sum(1)) + 1e-6
        return k0 * (k0 - 1) / k1
    return f


def ball(c, r):
    c = V(*c)
    return lambda P: np.sqrt(((P - c) ** 2).sum(1)) - r


def cap(a, b, ra, rb=None):
    """cápsula que afina de ra para rb"""
    a, b = V(*a), V(*b)
    rb = ra if rb is None else rb
    ba = b - a
    L = float(ba @ ba) + 1e-9

    def f(P):
        t = np.clip((P - a) @ ba / L, 0, 1)
        return np.sqrt(((P - a - t[:, None] * ba) ** 2).sum(1)) - (ra + (rb - ra) * t)
    return f


def path(pts, rs, k=0.0):
    """fio de cápsulas por vários pontos (dedo, corda, galho)"""
    rs = [rs] * len(pts) if np.isscalar(rs) else rs
    return union(*[cap(pts[i], pts[i + 1], rs[i], rs[i + 1]) for i in range(len(pts) - 1)], k=k)


def box(c, h, r=0.0, rot=None):
    c, h = V(*c), V(*h) - r
    R = None if rot is None else eul(*rot).astype(F)

    def f(P):
        q = P - c
        if R is not None:
            q = q @ R
        q = np.abs(q) - h
        return np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - r
    return f


def cyl(a, b, ra, rb=None, r=0.0):
    """tronco de cone de pontas retas, quina arredondada r"""
    a, b = V(*a), V(*b)
    rb = ra if rb is None else rb
    ax = b - a
    L = float(np.sqrt(ax @ ax))
    ax = ax / L

    def f(P):
        q = P - a
        h = q @ ax
        rad = np.sqrt(np.maximum(((q - h[:, None] * ax) ** 2).sum(1), 0))
        R = ra + (rb - ra) * np.clip(h / L, 0, 1)
        s = 1 / math.sqrt(1 + ((ra - rb) / L) ** 2)
        d = np.stack([(rad - R) * s + r, np.abs(h - L / 2) - L / 2 + r], 1)
        return np.sqrt((np.maximum(d, 0) ** 2).sum(1)) + np.minimum(d.max(1), 0) - r
    return f


def torus(c, R, r, ax="z", e=(1, 1)):
    c = V(*c)
    i, j, k = {"z": (0, 1, 2), "x": (1, 2, 0), "y": (0, 2, 1)}[ax]

    def f(P):
        q = P - c
        d = np.sqrt((q[:, i] / e[0]) ** 2 + (q[:, j] / e[1]) ** 2) - R
        return np.sqrt(d * d + q[:, k] ** 2) - r
    return f


def loft(S, fold=None, capr=0.4, pw=2.0):
    """corpo por seções elípticas empilhadas em z. S = [(z, cx, cy, rx, ry), ...] de baixo para cima.
    fold(teta, z) soma no raio (pregas, sobras de pano)"""
    S = np.array(sorted(S), float)
    z0, z1 = S[0, 0], S[-1, 0]
    zs = np.linspace(z0, z1, 96)
    C = np.stack([smooth(zs, S[:, 0], S[:, i]) for i in (1, 2, 3, 4)], 1)

    def f(P):
        z = np.clip(P[:, 2], z0, z1)
        cx, cy, rx, ry = [np.interp(z, zs, C[:, i]) for i in range(4)]
        x, y = P[:, 0] - cx, P[:, 1] - cy
        th = np.arctan2(y / ry, x / rx)
        g = fold(th, z) if fold else 0.0
        rx, ry = rx + g, ry + g
        if pw == 2:
            k0 = np.sqrt((x / rx) ** 2 + (y / ry) ** 2) + 1e-6
        else:
            k0 = (np.abs(x / rx) ** pw + np.abs(y / ry) ** pw) ** (1 / pw) + 1e-6
        k1 = np.sqrt((x / rx ** 2) ** 2 + (y / ry ** 2) ** 2) + 1e-6
        side = np.clip(k0 * (k0 - 1) / k1, -np.minimum(rx, ry), None)
        d = np.stack([side + capr, np.abs(P[:, 2] - (z0 + z1) / 2) - (z1 - z0) / 2 + capr], 1)
        return (np.sqrt((np.maximum(d, 0) ** 2).sum(1)) + np.minimum(d.max(1), 0) - capr) * 0.85
    return f


def smooth(x, xp, yp):
    """interpolação cúbica monótona (sem barriga entre as seções)"""
    xp, yp = np.asarray(xp, float), np.asarray(yp, float)
    if len(xp) < 3:
        return np.interp(x, xp, yp)
    h, s = np.diff(xp), np.diff(yp) / np.diff(xp)
    m = np.zeros_like(yp)
    m[1:-1] = np.where(s[:-1] * s[1:] > 0, 2 * s[:-1] * s[1:] / (s[:-1] + s[1:] + 1e-12), 0)
    m[0], m[-1] = s[0], s[-1]
    i = np.clip(np.searchsorted(xp, x) - 1, 0, len(h) - 1)
    t = (x - xp[i]) / h[i]
    return (2 * t ** 3 - 3 * t ** 2 + 1) * yp[i] + (t ** 3 - 2 * t ** 2 + t) * h[i] * m[i] + (-2 * t ** 3 + 3 * t ** 2) * yp[i + 1] + (t ** 3 - t ** 2) * h[i] * m[i + 1]


# ---------------------------------------------------------------- contas

def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def union(*fs, k=0.0):
    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            d = smin(d, g(P), k)
        return d
    return f


def sub(a, *bs, k=0.0):
    def f(P):
        d = a(P)
        for b in bs:
            d = -smin(-d, b(P), k)
        return d
    return f


def inter(*fs, k=0.0):
    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            d = -smin(-d, -g(P), k)
        return d
    return f


def grow(a, r):
    return lambda P: a(P) - r


def shell(a, t):
    return lambda P: np.abs(a(P)) - t


def plane(n, d):
    """metade do espaço: dentro é onde p·n < d"""
    n = V(*n)
    n = n / math.sqrt(float(n @ n))
    return lambda P: P @ n - d


def mirror(f):
    """a mesma forma dos dois lados (y e -y)"""
    def g(P):
        Q = P.copy()
        Q[:, 1] = np.abs(Q[:, 1])
        return f(Q)
    return g


def eul(rx, ry, rz):
    a, b, c = math.radians(rx), math.radians(ry), math.radians(rz)
    ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
    return np.array([[cc * cb, cc * sb * sa - sc * ca, cc * sb * ca + sc * sa], [sc * cb, sc * sb * sa + cc * ca, sc * sb * ca - cc * sa], [-sb, cb * sa, cb * ca]])


def move(f, at=(0, 0, 0), rot=None, s=1.0):
    at = V(*at)
    R = None if rot is None else eul(*rot).astype(F)

    def g(P):
        q = P - at
        if R is not None:
            q = q @ R
        return f(q / s) * s
    return g


def bump(f, h):
    """relevo: h(P) sobe a superfície"""
    return lambda P: f(P) - h(P)


# ---------------------------------------------------------------- ruído

def _h(i, j, k, s):
    n = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + k.astype(np.int64) * 2147483647 + s * 974711) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffff).astype(F) / 65535


def noise(P, scale=1.0, seed=1):
    """ruído suave de 0 a 1"""
    Q = P * scale if np.isscalar(scale) else P * V(*scale)
    I = np.floor(Q).astype(np.int64)
    f = (Q - I).astype(F)
    f = f * f * (3 - 2 * f)
    i, j, k = I[:, 0], I[:, 1], I[:, 2]
    out = 0
    for a in (0, 1):
        wa = f[:, 0] if a else 1 - f[:, 0]
        for b in (0, 1):
            wb = f[:, 1] if b else 1 - f[:, 1]
            for c in (0, 1):
                wc = f[:, 2] if c else 1 - f[:, 2]
                out = out + _h(i + a, j + b, k + c, seed) * wa * wb * wc
    return out


def fbm(P, scale=1.0, seed=1, n=4):
    out, a, t = 0, 1.0, 0
    s = V(scale, scale, scale) if np.isscalar(scale) else V(*scale)
    for o in range(n):
        out = out + noise(P, s * 2 ** o, seed + o * 17) * a
        t += a
        a *= 0.5
    return out / t


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[:, None] if np.ndim(t) == 1 else t
    return np.asarray(a, F) * (1 - t) + np.asarray(b, F) * t


# ---------------------------------------------------------------- materiais: (P, N) -> cor 0..1, relevo

def rgb(r, g, b):
    return V(r / 255, g / 255, b / 255)


class Mat:
    """cor(P, N) e relevo(P) em unidades; spec: brilho de metal ou couro pintado na textura"""

    def __init__(self, cor, relevo=None, metal=0.0, gloss=0.0, rough=0.35):
        self.cor, self.relevo, self.metal, self.gloss, self.rough = cor, relevo, metal, gloss, rough


def pano(c=(228, 224, 214), seed=1, dirt=None, wear=0.12, grao=0.03):
    """pano liso de lã ou linho: manchas leves de uso, sem trama desenhada (ela listra de longe)"""
    c = rgb(*c)

    def cor(P, N):
        v = 0.95 + (fbm(P, 0.45, seed) - 0.5) * wear * 2.4 + (noise(P, 3.0, seed + 5) - 0.5) * 0.07
        o = c * v[:, None]
        if dirt:
            z0, z1, dc = dirt
            m = (1 - sstep(z0, z1, P[:, 2] + (fbm(P, 0.7, seed + 9) - 0.5) * 4)) * 0.55
            o = mix(o, rgb(*dc) * v[:, None], m)
        return o
    return Mat(cor, lambda P: (noise(P, 4.5, seed + 2) - 0.5) * grao * 2 + (fbm(P, 1.3, seed + 3, 2) - 0.5) * 0.09)


def couro(c=(98, 66, 42), seed=2, gloss=0.18):
    c = rgb(*c)

    def cor(P, N):
        f = fbm(P, 0.6, seed)
        v = 0.78 + f * 0.5
        o = c * v[:, None]
        # quinas gastas ficam mais claras
        return mix(o, c * 1.55 + 0.03, sstep(0.56, 0.8, fbm(P, 1.7, seed + 4)) * 0.45)
    return Mat(cor, lambda P: (fbm(P, 2.4, seed + 2, 3) - 0.5) * 0.11, gloss=gloss, rough=0.5)


def pele(c=(205, 150, 118), seed=3, red=None):
    c = rgb(*c)

    def cor(P, N):
        v = 0.93 + (fbm(P, 0.8, seed) - 0.5) * 0.22 + (noise(P, 4.0, seed + 1) - 0.5) * 0.05
        o = c * v[:, None]
        if red:
            for (x, y, z, r, a) in red:
                d = np.sqrt((P[:, 0] - x) ** 2 + (np.abs(P[:, 1]) - y) ** 2 + (P[:, 2] - z) ** 2)
                o = mix(o, c * V(1.02, 0.74, 0.7), (1 - sstep(0, r, d)) * a)
        return o
    return Mat(cor, lambda P: (noise(P, 3.4, seed + 7) - 0.5) * 0.03, gloss=0.1, rough=0.6)


def aco(c=(176, 182, 190), seed=4, rust=0.12, dent=0.10, rough=0.22):
    c = rgb(*c)

    def cor(P, N):
        s = noise(P, (0.7, 0.7, 9.0), seed) * 0.5 + noise(P, (8.0, 0.8, 0.8), seed + 3) * 0.5
        v = 0.88 + (s - 0.5) * 0.22 + (fbm(P, 0.6, seed + 1) - 0.5) * 0.2
        o = c * v[:, None]
        m = sstep(0.6, 0.86, fbm(P, 0.9, seed + 8)) * rust * 4
        return mix(o, rgb(104, 72, 50), np.clip(m, 0, 0.7))
    return Mat(cor, lambda P: (noise(P, 0.75, seed + 5) - 0.5) * dent, metal=1.0, rough=rough)


def ouro(seed=6):
    m = aco((226, 172, 78), seed, 0.0, 0.05, 0.2)
    return m


def ferro(seed=5):
    return aco((104, 106, 112), seed, 0.3, 0.12, 0.35)


def malha(seed=7, c=(150, 154, 162), ax="z", s=0.86):
    """cota de malha: argolas entrelaçadas em fileiras alternadas"""
    c = rgb(*c)

    def rings(P):
        i, j, k = {"z": (0, 1, 2), "x": (1, 2, 0)}[ax]
        r = np.sqrt(P[:, i] ** 2 + P[:, j] ** 2)
        R = np.maximum(np.round(r / 1.6) * 1.6, 1.6)
        n = np.maximum(np.round(2 * PI * R / s), 6)
        u = np.arctan2(P[:, j], P[:, i]) / (2 * PI) * n
        w = P[:, k] / (s * 0.72)
        out = np.zeros(len(P), F)
        for o in (0, 1):
            vv = (w + o) / 2
            v = (vv - np.floor(vv) - 0.5) * 2 * 0.72
            row = np.floor(vv) * 2 + o
            uu = u + 0.5 * (row % 2)
            q = uu - np.floor(uu) - 0.5
            d = np.abs(np.sqrt(q * q + v * v) - 0.4)
            out = np.maximum(out, np.clip(1 - d / 0.17, 0, 1) * (0.86 + 0.14 * np.sign(v)))
        return out

    def cor(P, N):
        h = rings(P)
        v = (0.24 + 0.86 * h) * (0.86 + fbm(P, 0.5, seed) * 0.28)
        return mix(c * v[:, None], rgb(96, 70, 52) * v[:, None], sstep(0.62, 0.85, fbm(P, 0.7, seed + 3)) * 0.4)
    return Mat(cor, lambda P: rings(P) * 0.1, metal=0.55, rough=0.35)


def matelasse(c=(196, 182, 150), seed=8, n=18, seg=3.0):
    """gibão acolchoado: gomos verticais costurados"""
    c = rgb(*c)

    def g(P):
        u = np.arctan2(P[:, 1], P[:, 0]) / (2 * PI) * n
        return np.abs(np.sin(u * PI)) ** 0.6

    def cor(P, N):
        v = (0.66 + 0.34 * sstep(0, 0.5, g(P))) * (0.88 + (fbm(P, 0.6, seed) - 0.5) * 0.35)
        st = (np.abs(np.sin(P[:, 2] * 2 * PI / 0.9)) > 0.5) & (g(P) < 0.32)
        return c * (v * np.where(st, 0.75, 1))[:, None]
    return Mat(cor, lambda P: g(P) * 0.42 + (fbm(P, 1.2, seed + 1) - 0.5) * 0.1)


def fios(c, seed=9, flow="z", amp=0.16, s=2.6, cont=0.5, at=None, rgh=0.45):
    """cabelo, barba e pelo: mechas que correm numa direção"""
    c = rgb(*c)
    sc = {"z": (s, s, 0.28), "x": (0.28, s, s)}.get(flow, flow)
    ax = {"z": 2, "x": 0}.get(flow, 2)

    def warp(P):
        Q = P.copy()
        w = (fbm(P, 0.42, seed + 11, 2) - 0.5) * 1.7
        for i in range(3):
            if i != ax:
                Q[:, i] = Q[:, i] + w
        return Q

    def h(P):
        Q = warp(P)
        return noise(Q, sc, seed) * 0.6 + noise(Q, tuple(v * 2.3 for v in sc), seed + 1) * 0.4

    def cor(P, N):
        v = 1 - cont + 2 * cont * h(P)
        v = v * (0.88 + 0.24 * noise(P, 0.5, seed + 6))
        return c * v[:, None] + V(0.02, 0.018, 0.015) * sstep(0.6, 0.9, h(P))[:, None]
    return Mat(cor, lambda P: (h(P) - 0.5) * amp * 2, gloss=0.16, rough=rgh)


def madeira(c=(134, 98, 62), seed=10, ax=0, s=1.6):
    c = rgb(*c)
    sc = [s * 1.6] * 3
    sc[ax] = 0.12

    def h(P):
        return noise(P, tuple(sc), seed) * 0.65 + noise(P, tuple(v * 2.6 for v in sc), seed + 1) * 0.35

    def cor(P, N):
        v = 0.66 + 0.6 * h(P)
        return c * (v * (0.9 + 0.2 * noise(P, 0.3, seed + 4)))[:, None]
    return Mat(cor, lambda P: (h(P) - 0.5) * 0.12, gloss=0.08, rough=0.6)


def palha(c=(214, 176, 100), seed=11, ring=0.62):
    """palha trançada em voltas"""
    c = rgb(*c)

    def t(P):
        r = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)
        q = r + np.abs(P[:, 2]) * 0.9
        a = np.arctan2(P[:, 1], P[:, 0]) * np.maximum(r, 1) / 0.8
        row = np.floor(q / ring)
        return np.abs(np.sin(q / ring * PI)) ** 0.7 * (0.72 + 0.28 * np.sin(a * PI + row * PI))

    def cor(P, N):
        h = t(P)
        v = 0.56 + 0.52 * h
        return c * (v * (0.82 + 0.36 * noise(P, 1.1, seed)))[:, None]
    return Mat(cor, lambda P: t(P) * 0.12, gloss=0.08, rough=0.6)


def corda(c=(172, 142, 96), seed=12, ax=2, s=1.0):
    c = rgb(*c)

    def t(P):
        i, j = [q for q in range(3) if q != ax]
        return np.abs(np.sin(np.arctan2(P[:, j], P[:, i]) + P[:, ax] / s * PI))
    return Mat(lambda P, N: c * ((0.55 + 0.5 * t(P)) * (0.85 + 0.3 * noise(P, 2.0, seed)))[:, None], lambda P: t(P) * 0.12)


def liso(c, gloss=0.0, seed=13, v=0.12):
    c = rgb(*c)
    return Mat(lambda P, N: c * (1 - v / 2 + v * fbm(P, 0.9, seed))[:, None], gloss=gloss, rough=0.3)
