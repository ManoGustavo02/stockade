# Acessórios de roupa e cargas: ombreiras, gola de pele, capa, aljava, cinto, bandoleira, bolsa, mãos e luvas, cestos, lenha e trigo.
from pecas import *
from armas import CABO, FIO, chapa

E_ = (1.28, 0.84)                     # o oval do corpo em unidades.py: (largura, fundura)


def anel(z, h, r, t, ex=(0.84, 1.28)):
    """faixa que abraça o oval do corpo: raio r, altura h, espessura t"""
    return lambda P: np.maximum(np.abs(np.sqrt((P[:, 0] / ex[0]) ** 2 + (P[:, 1] / ex[1]) ** 2) - r) * 0.9 - t, np.abs(P[:, 2] - z) - h)


# ---------------------------------------------------------------- mãos

def MAO(s):
    """punho fechado em volta de um cabo que corre em x, no centro (0,0,-9). s = 1 mão esquerda (palma para -y)"""
    k = -s
    base = union(ell((0.1, -k * 0.78, -8.35), (1.24, 0.66, 1.4)), ell((0.15, -k * 0.45, -7.15), (1.05, 0.82, 0.9)), cap((0, 0, -5.6), (0.05, -k * 0.2, -7.2), 1.36, 1.12), k=0.6)
    d = base
    for i, (x, r) in enumerate(((1.02, 0.36), (0.35, 0.39), (-0.33, 0.38), (-0.96, 0.33))):
        L = (1.0, 1.06, 1.0, 0.88)[i]
        d = union(d, path([(x, -k * 1.0, -8.75), (x, -k * 0.86 * L, -9.95), (x * 0.97, k * 0.28 * L, -10.25), (x * 0.94, k * 0.92, -9.6), (x * 0.94, k * 0.56, -8.95)], [r * 1.1, r * 1.06, r, r * 0.95, r * 0.8], k=0.1), k=0.12)
    th = path([(0.95, -k * 0.35, -7.75), (1.6, k * 0.3, -8.3), (1.36, k * 1.02, -8.95)], [0.46, 0.42, 0.3], k=0.12)
    return union(d, th, k=0.22)


BXM = ((-2.4, -2.4, -11), (2.6, 2.4, -5.2))
corte = lambda P: -5.35 - P[:, 2]


def _mao(s, m, extra=()):
    return [obj([(MAO(s), m)] + list(extra), BXM, 190, h=0.09, den=8, soft=0.14, cut=corte, hide=9)]


PELE = pele((222, 168, 134), 4, [(0, 0.8, -10.0, 1.5, 0.4)])
LUVA = couro((104, 72, 48), 131, 0.16)


def _punho_luva(m2):
    f = bump(cyl((0, 0, -7.4), (0, 0, -4.6), 1.5, 2.05, 0.2), lambda P: 0.1 * np.sin(TH(P) * 6 + P[:, 2]))
    return (sub(f, cyl((0, 0, -6), (0, 0, -4), 1.2, 1.75)), m2)


@peca
def mao_e():
    return _mao(1, PELE)


@peca
def mao_d():
    return _mao(-1, PELE)


@peca
def luva_e():
    return _luva(1)


@peca
def luva_d():
    return _luva(-1)


def _luva(s):
    a, m = _punho_luva(couro((84, 56, 38), 132, 0.16))
    return [obj([(MAO(s), LUVA), (a, m)], ((-2.6, -2.6, -11), (2.6, 2.6, -4.2)), 220, h=0.1, den=7, soft=0.14, hide=9)]


def _manopla(s):
    """manopla: lâminas de aço nos dedos e punho em sino"""
    m = bump(MAO(s), lambda P: 0.09 * np.abs(np.sin(P[:, 2] * 4.4)) * (P[:, 2] < -7.6))
    bell = sub(cyl((0, 0, -7.3), (0, 0, -4.0), 1.45, 2.45, 0.15), cyl((0, 0, -6.4), (0, 0, -3), 1.2, 2.3))
    return [obj([(union(m, bell, k=0.15), ACO), (torus((0, 0, -4.1), 2.38, 0.16), OURO)], ((-3, -3, -11), (3, 3, -3.6)), 230, h=0.1, den=7, soft=0.12, hide=9)]


@peca
def manopla_e():
    return _manopla(1)


@peca
def manopla_d():
    return _manopla(-1)


# ---------------------------------------------------------------- armadura e pano

def OMBREIRA(borda, m2):
    """ombreira de três lâminas sobrepostas; serve nos dois ombros"""
    P_ = []
    for i, (z, r) in enumerate(((0.75, 2.75), (-0.35, 3.0), (-1.5, 3.1))):
        s = sub(ell((0, 0, z), (r, r, 2.7)), ell((0, 0, z - 0.1), (r - 0.28, r - 0.28, 2.42)))
        P_.append(inter(s, lambda P, z=z, i=i: (z + (0.05 if i == 0 else 0.0)) - P[:, 2] - 0.25, *([lambda P, z=z: P[:, 2] - z - 1.5] if i else []), k=0.1))
    rims = union(*[torus((0, 0, z - 0.2), r - 0.08, 0.17) for z, r in ((0.75, 2.75), (-0.35, 3.0), (-1.5, 3.1))])
    riv = rebites([(2.9 * math.cos(a), 2.9 * math.sin(a), 0.2) for a in (0.6, 2.54, -0.6, -2.54)], 0.24)
    return [obj([(union(*P_), ACO), (rims, m2), (riv, m2)], ((-3.7, -3.7, -2.4), (3.7, 3.7, 4)), 240, h=0.11, den=5.4, soft=0.16, hide=9)]


@peca
def ac_ombreira():
    return OMBREIRA(0, FERRO)


@peca
def ac_ombreira_ouro():
    return OMBREIRA(0, OURO)


@peca
def ac_gola():
    """gola de pele em volta dos ombros, com corrente e medalha"""
    f = union(*[ell((math.cos(a) * 5.0 - 0.3, math.sin(a) * 6.9, 15.4 - 0.9 * max(0, math.cos(a))), (1.9, 1.9, 2.1)) for a in [k * 2 * PI / 16 for k in range(16)]], k=1.4)
    f = union(f, loft([(14.2, -0.2, 0, 5.9, 7.6), (16.4, -0.3, 0, 5.4, 7.0), (18.2, -0.5, 0, 3.8, 4.2)]), k=1.0)
    f = bump(f, lambda P: (noise(P, (1.4, 1.4, 0.8), 141) - 0.5) * 1.0)
    fur = fios((206, 192, 168), 142, (1.7, 1.7, 0.9), 0.34, cont=0.45)
    spots = Mat(lambda P, N: mix(fur.cor(P, N), rgb(52, 40, 34), sstep(0.7, 0.78, noise(P, 0.75, 143))[:] * 0.9), fur.relevo)
    ch = union(*[ball((6.35 + 0.42 * math.cos(t * 1.2), 5.2 * math.sin(t), 14.2 - 3.0 * math.cos(t) ** 2), 0.36) for t in np.linspace(-1.1, 1.1, 21)])
    med = union(cyl((6.7, 0, 9.9), (7.2, 0, 9.9), 1.35, 1.25, 0.12), torus((7.1, 0, 9.9), 1.3, 0.2, "x"), k=0.1)
    return [obj([(f, spots)], ((-8, -10, 12), (8, 10, 19)), 420, h=0.2, den=5, max=200, hide=9),
            obj([(union(ch, med), OURO), (ball((7.2, 0, 9.9), 0.55), liso((150, 24, 34), 0.8))], ((5.6, -5.4, 8), (8, 5.4, 15)), 170, h=0.12, den=6, hide=9)]


@peca
def ac_capa():
    """capa pesada do rei: nasce nos ombros, cai em pregas fundas e abre na barra com galão dourado"""
    L = 32.0

    def sheet(P):
        v = np.clip(-P[:, 2] / L, 0, 1)
        w = 7.0 + 3.6 * v
        t = P[:, 1] / w
        fold = np.cos(t * PI * 3.5 + 0.6 * np.sin(v * 3)) * 1.25 * v ** 0.75 + np.sin(t * 17 + v * 2) * 0.3 * v
        x = 3.4 * t * t * (1 - v * 0.5) - 1.0 - 3.0 * v ** 1.2 + fold
        barra = -L - 0.8 * np.cos(t * PI * 3.5) * 0.4
        d = np.maximum(np.maximum((np.abs(P[:, 0] - x) - 0.32) * 0.5, (np.abs(t) - 1) * w * 0.8), np.maximum(P[:, 2] - 0.4, barra - P[:, 2]))
        return d * 0.8
    galao = lambda P: np.maximum(sheet(P) - 0.09, P[:, 2] + L - 1.7)
    pn = pano((236, 232, 226), 144, wear=0.2)
    trama = Mat(lambda P, N: rgb(226, 176, 84) * (0.7 + 0.42 * np.abs(np.sin(P[:, 1] * 3.2) * np.cos((P[:, 2] + L) * 3)))[:, None])
    bx = ((-8, -12, -33.6), (5.4, 12, 1))
    return [obj((sheet, pn), bx, 460, h=0.24, den=4.4, max=224, soft=0.3, tint=True, hide=0.6),
            obj((galao, trama), ((-8, -12, -33.8), (5.4, 12, -30)), 150, h=0.2, den=4.4, hide=9)]


@peca
def ac_aljava():
    """aljava de couro nas costas, alça no peito, flechas com penas de verdade"""
    a, b = np.array([-6.2, 2.4, 1.0]), np.array([-7.4, -2.6, 15.0])
    d = (b - a) / np.linalg.norm(b - a)
    tube = sub(cyl(a, b, 1.75, 2.35, 0.4), cyl(a + d * 6, b + d * 2, 1.7, 2.1))
    rim = union(*[cyl(a + d * q, a + d * (q + 0.9), r, r, 0.2) for q, r in ((13.6, 2.6), (1.2, 2.05), (7.2, 2.3))])
    rim = sub(rim, cyl(a + d * 6, b + d * 2, 1.7, 2.1))
    sh, pn = [], []
    rs = np.random.RandomState(4)
    u = np.cross(d, [1, 0, 0]); u /= np.linalg.norm(u)
    w = np.cross(d, u)
    for k in range(6):
        t = k * 1.047
        o = b + (u * math.cos(t) + w * math.sin(t)) * (1.25 if k else 0.2)
        e = o + d * (5.6 + rs.rand() * 1.6) + (u * math.cos(t) + w * math.sin(t)) * 0.4
        sh.append(cap(o - d * 3, e, 0.24))
        n = u * math.cos(t * 2.3) + w * math.sin(t * 2.3)

        def fe(P, e=e, n=n):
            q = P - V(*e)
            x = -(q @ V(*d))
            y, z = q @ V(*n), q @ V(*np.cross(d, n))
            H = 1.15 * np.clip(x / 0.8, 0, 1) * np.clip((4.0 - x) / 2.6, 0, 1) ** 0.6
            return np.minimum(np.maximum(np.abs(z) - 0.14, np.abs(y) - H), np.maximum(np.abs(y) - 0.14, np.abs(z) - H)) * 0.75
        pn.append(lambda P, f=fe, e=e: np.maximum(f(P), np.abs((P - V(*(e - d * 2))) @ V(*d)) - 2.1))
    return [obj([(tube, couro((112, 74, 46), 145, 0.2)), (rim, couro((70, 46, 32), 146, 0.2)), (union(*sh), CABO)], ((-10.4, -6.6, 0), (-3.4, 5.4, 24)), 330, h=0.13, den=5.6, hide=9),
            obj((union(*pn), fios((236, 230, 216), 147, (0.6, 0.6, 2.4), 0.05, cont=0.18)), ((-11, -8, 14), (-4, 2, 25)), 130, h=0.12, den=5, tint=True, hide=9, soft=0.1)]


@peca
def ac_cinto():
    """cinto de couro justo no oval do corpo, com fivela de latão, furos e ponta caída"""
    r = 4.86
    ring = anel(0.55, 0.95, r, 0.2)
    x = r * 0.84 + 0.2
    buck = union(sub(box((x + 0.12, 0, 0.55), (0.26, 1.3, 1.25), 0.2), box((x, 0, 0.55), (1, 0.78, 0.72), 0.12), k=0.05), cap((x + 0.32, -0.9, 0.55), (x + 0.32, 0.95, 0.55), 0.15))
    tail = inter(path([(x - 0.1, 1.3, 0.55), (x + 0.12, 2.5, 0.0), (x + 0.42, 2.9, -4.4)], 0.55), box((x + 0.1, 2.4, -1.8), (0.62, 1.7, 3.2)), k=0.12)
    holes = lambda P: -0.16 * (np.sqrt(np.mod(P[:, 1] * 1.0 + 0.5, 1) ** 2 * 0 + (np.mod(P[:, 1], 1.4) - 0.7) ** 2 + (P[:, 2] - 0.55) ** 2) < 0.2) * (P[:, 0] > 2)
    return [obj([(bump(union(ring, tail, k=0.12), holes), couro((104, 68, 42), 148, 0.24)), (buck, OURO)], ((-4.9, -7, -5.4), (5.8, 7, 2.2)), 250, h=0.13, den=5.6, hide=9)]


@peca
def ac_bolsa():
    """bolsa de cinto com aba, botão e cordão"""
    b = bump(union(ell((1.4, 6.5, -2.1), (1.95, 1.25, 1.95)), ell((1.4, 6.4, -0.8), (1.7, 1.1, 1.2)), k=0.8), lambda P: (noise(P, 0.9, 5) - 0.5) * 0.3)
    flap = inter(grow(b, 0.2), lambda P: -1.7 - P[:, 2] + 0.35 * np.abs(P[:, 0] - 1.4) * 0.8, lambda P: 6.2 - P[:, 1], k=0.15)
    loop = union(*[cap((1.4 + s * 0.9, 6.3, 0.2), (1.4 + s * 0.9, 6.35, 1.5), 0.32) for s in (1, -1)])
    return [obj([(b, couro((128, 86, 54), 149, 0.2)), (union(flap, loop), couro((96, 62, 40), 150, 0.24)), (ball((1.4, 7.85, -1.5), 0.32), OURO)], ((-1.2, 4.6, -4.6), (4, 8.6, 2)), 130, h=0.12, den=6, hide=9)]


@peca
def ac_bandoleira():
    """bandoleira do mosqueteiro: correia atravessada, cargas de madeira penduradas e o polvorinho de chifre"""
    ov = lambda P, r: (np.sqrt((P[:, 0] / 0.84) ** 2 + (P[:, 1] / 1.28) ** 2) - r) * 0.85
    R = lambda P: np.interp(P[:, 2], [0, 7, 15, 16.8, 18.4], [4.8, 4.75, 5.95, 5.2, 3.4])
    ln = lambda P: (P[:, 2] - 9.4) - 1.12 * P[:, 1]
    belt = lambda P: np.maximum(np.maximum(np.abs(ov(P, R(P)) - 0.2) - 0.24, np.abs(ln(P)) / 1.5 - 1.05), np.abs(P[:, 2] - 9) - 8.4) * 0.8
    fl = []
    for k in range(5):
        y = 4.0 - k * 2.05
        z = 9.4 + 1.12 * y - 1.0
        r = np.interp(z, [0, 7, 15, 16.8], [4.8, 4.75, 5.95, 5.2])
        x = 0.84 * math.sqrt(max(0.1, r * r - (y / 1.28) ** 2)) + 0.95
        fl.append((x, y, z))
    pots = union(*[union(cyl((x, y, z - 2.4), (x, y, z - 0.3), 0.6, 0.66, 0.15), cyl((x, y, z - 0.35), (x, y, z + 0.15), 0.45, 0.4, 0.1), k=0.1) for x, y, z in fl])
    caps = union(*[cap((x - 0.2, y, z), (x - 0.7, y, z + 0.9), 0.14) for x, y, z in fl])
    horn = path([(-0.8, -6.9, 0.8), (1.0, -7.4, -1.2), (3.0, -7.2, -2.4), (4.8, -6.6, -2.4)], [1.5, 1.25, 0.8, 0.35], k=0.3)
    tip = union(ball((5.1, -6.5, -2.35), 0.42), cyl((-1.7, -6.7, 1.7), (-1.2, -6.85, 1.1), 1.45, 1.5, 0.15))
    return [obj([(belt, couro((116, 76, 46), 151, 0.22)), (pots, madeira((150, 104, 60), 152, 2)), (caps, corda((190, 170, 130), 153, 2, 0.4)), (horn, liso((206, 178, 128), 0.4, 154, 0.5)), (tip, OURO)], ((-6.6, -9, -4), (7.6, 7.6, 18)), 560, h=0.15, den=5.2, max=240, hide=9)]


# ---------------------------------------------------------------- cargas

def vime(seed=155, c=(176, 132, 80)):
    c = rgb(*c)

    def t(P):
        a = TH(P) * 9
        row = np.floor(P[:, 2] / 0.8)
        return np.abs(np.sin(P[:, 2] / 0.8 * PI)) ** 0.6 * (0.6 + 0.4 * np.sign(np.sin(a + row * PI)) * np.abs(np.sin(a)) ** 0.5)
    return Mat(lambda P, N: c * ((0.5 + 0.6 * t(P)) * (0.8 + 0.4 * noise(P, 1.2, seed)))[:, None], lambda P: t(P) * 0.2)


def CESTO(z0=0.0, h=7.4, r0=4.4, r1=5.8):
    """cesto de vime oco, com a borda trançada e duas alças"""
    f = sub(cyl((0, 0, z0), (0, 0, z0 + h), r0, r1, 0.3), cyl((0, 0, z0 + 0.7), (0, 0, z0 + h + 1), r0 - 0.35, r1 - 0.45))
    rim = bump(torus((0, 0, z0 + h), r1 - 0.1, 0.5), lambda P: 0.14 * np.sin(TH(P) * 26 + P[:, 2] * 3))
    al = union(*[path([(-1.8, s * (r1 - 0.2), z0 + h), (-1.2, s * (r1 + 0.5), z0 + h + 1.8), (1.2, s * (r1 + 0.5), z0 + h + 1.8), (1.8, s * (r1 - 0.2), z0 + h)], 0.32, k=0.2) for s in (1, -1)])
    return (f, vime()), (union(rim, al), corda((150, 108, 64), 156, 2, 0.6))


def _cheio(z0, items):
    return [obj(list(CESTO(z0)), ((-7, -7, z0 - 0.4), (7, 7, z0 + 10)), 330, h=0.17, den=4.8, max=176, hide=9)] + items


def macas(z, n=9, seed=3):
    r = np.random.RandomState(seed)
    F_ = []
    for k in range(n):
        a, q = k * 2.4, 0 if k == 0 else 1.7 + 2.0 * (k % 2)
        F_.append(sub(ell((math.cos(a) * q, math.sin(a) * q, z + 0.9 - q * 0.22 + r.rand() * 0.4), (1.62, 1.62, 1.5)), ball((math.cos(a) * q, math.sin(a) * q, z + 2.7 - q * 0.22), 0.5), k=0.4))
    col = Mat(lambda P, N: mix(rgb(176, 34, 28) * (0.8 + 0.4 * noise(P, (1.4, 1.4, 0.4), 6))[:, None], rgb(206, 170, 62), sstep(0.5, 0.72, noise(P, 0.42, 7))), gloss=0.35, rough=0.3)
    stems = union(*[cap((math.cos(k * 2.4) * (0 if k == 0 else 1.7 + 2.0 * (k % 2)), math.sin(k * 2.4) * (0 if k == 0 else 1.7 + 2.0 * (k % 2)), z + 1.8), (math.cos(k * 2.4) * (0.2 if k == 0 else 1.9 + 2.0 * (k % 2)), math.sin(k * 2.4) * (0 if k == 0 else 1.7 + 2.0 * (k % 2)), z + 3.0), 0.12) for k in range(n)])
    return obj([(union(*F_), col), (stems, CABO)], ((-5.6, -5.6, z - 1), (5.6, 5.6, z + 4)), 300, h=0.16, den=4.8, hide=9)


def minerio(z, cor2, seed, metal=False):
    r = np.random.RandomState(seed)
    L = []
    for k in range(9):
        a, q = k * 2.4, 0 if k == 0 else 1.6 + 2.0 * (k % 2)
        s = 1.5 + r.rand() * 0.9
        pl = [plane(n, s * (0.7 + 0.28 * r.rand())) for n in r.normal(size=(10, 3))]
        L.append(move(inter(ball((0, 0, 0), s), *pl, k=0.12), (math.cos(a) * q, math.sin(a) * q, z + 0.8 - q * 0.2)))
    rock, ore = rgb(128, 122, 114), rgb(*cor2)

    def cor(P, N):
        v = 0.6 + 0.8 * fbm(P, 1.1, seed)
        m = sstep(0.5, 0.6, fbm(P, 0.8, seed + 2)) if metal else sstep(0.42, 0.6, fbm(P, 0.7, seed + 2)) * 0.8
        o = mix(rock * v[:, None], ore * (0.75 + 0.6 * noise(P, 2.0, seed + 3))[:, None], m)
        return o + (sstep(0.8, 0.9, noise(P, 3.2, seed + 4)) * m * 0.35)[:, None] * V(1, 0.9, 0.6) if metal else o
    return obj((union(*L), Mat(cor, lambda P: (fbm(P, 1.8, seed + 5) - 0.5) * 0.2, gloss=0.25 if metal else 0.05, rough=0.25)), ((-5.6, -5.6, z - 2), (5.6, 5.6, z + 4)), 240, h=0.18, den=4.8, hide=9)


@peca
def ca_cesto_fruta():
    return _cheio(0, [macas(5.4)])


@peca
def ca_comida():
    return _cheio(-4, [macas(1.4)])


@peca
def ca_ferro():
    return _cheio(-4, [minerio(1.6, (138, 78, 50), 21)])


@peca
def ca_ouro():
    return _cheio(-4, [minerio(1.6, (244, 190, 72), 31, True)])


@peca
def ca_pedra():
    """bloco de pedra lavrada, com marcas de cinzel"""
    r = np.random.RandomState(5)
    f = box((0, 0, 0), (4.3, 5.4, 3.7), 0.5)
    f = inter(f, *[plane(n / np.linalg.norm(n), 5.6 + r.rand() * 0.6) for n in r.normal(size=(7, 3))], k=0.3)
    f = bump(f, lambda P: (fbm(P, 0.7, 7) - 0.5) * 0.6 - 0.13 * (np.sin((P[:, 1] + P[:, 2] * 0.5) * 3.4) > 0.8))
    m = Mat(lambda P, N: rgb(168, 162, 150) * (0.62 + 0.7 * fbm(P, 0.9, 8))[:, None], lambda P: (fbm(P, 1.8, 9) - 0.5) * 0.2)
    return [obj((f, m), ((-5.4, -6.4, -4.8), (5.4, 6.4, 4.8)), 150, h=0.2, den=4.6, hide=9)]


def casca(seed=160):
    h = lambda P: noise(P, (0.32, 2.2, 2.2), seed) * 0.7 + noise(P, (0.9, 4.4, 4.4), seed + 1) * 0.3
    return Mat(lambda P, N: rgb(118, 88, 62) * (0.45 + 1.0 * h(P))[:, None], lambda P: h(P) * 0.42)


def topo(seed=161):
    """miolo claro da tora, com os anéis"""
    return Mat(lambda P, N: rgb(208, 168, 112) * (0.78 + 0.26 * np.abs(np.sin(5.4 * np.sqrt(((P[:, 1:] - np.round(P[:, 1:] / 4.1) * 4.1) ** 2).sum(1)) + 2 * noise(P, 0.8, seed))))[:, None])


@peca
def ca_lenha():
    """quatro toras com casca, tocos de galho e corda dando a volta"""
    L, C_ = [], []
    T = ((-2.05, 1.8, 2.15, -15, 14), (2.05, 2.0, 2.05, -13.5, 15), (0.05, 5.4, 2.2, -14, 13.5), (-3.7, 5.2, 1.65, -11, 12))
    for k, (y, z, r, x0, x1) in enumerate(T):
        e = 0.35 * (1 if k % 2 else -1)
        b = cyl((x0, y - e, z - 0.2), (x1, y + e, z + 0.2), r, r * 0.93, 0.12)
        g = cap((x0 + 8 + k * 4, y, z), (x0 + 9.4 + k * 4, y + (1.8 if y > 0 else -1.8), z + 2.3), 0.62, 0.42)
        L.append(union(b, g, k=0.5))
        C_ += [cyl((x0 - 0.12, y - e, z - 0.2), (x0 + 0.5, y - e, z - 0.2), r * 0.88, r * 0.88, 0.05), cyl((x1 - 0.5, y + e, z + 0.2), (x1 + 0.12, y + e, z + 0.2), r * 0.82, r * 0.82, 0.05)]
    hull = union(*[cap((-20, y, z), (20, y, z), r) for y, z, r, _, _ in T], k=2.4)
    rope = union(*[lambda P, x=x: np.sqrt(np.maximum(np.abs(hull(P) - 0.15), 0) ** 2 + (P[:, 0] - x) ** 2) - 0.42 for x in (-8, -7.1, 8, 8.9)])
    return [obj([(union(*L), casca()), (union(*C_), topo()), (rope, corda((190, 160, 108), 162, 1, 0.7))], ((-16, -6.6, -1), (16.2, 5.2, 8.6)), 440, h=0.18, den=4.4, max=224, hide=9)]


@peca
def ca_trigo():
    """feixe de trigo maduro: hastes apertadas pela corda e espigas pesadas atrás"""
    f = lambda P: np.sqrt(P[:, 1] ** 2 + P[:, 2] ** 2) - np.interp(P[:, 0], [-13, -9, -3, -1, 1, 3, 8, 11.5], [3.4, 4.7, 2.9, 2.3, 2.3, 2.8, 3.9, 4.2])
    body = inter(lambda P: f(P) * 0.75, lambda P: -11.4 + 1.6 * (noise(P, (0.1, 1.6, 1.6), 5) - 0.5) * 2 - P[:, 0], lambda P: P[:, 0] - 10.4 - 2.4 * (noise(P, (0.1, 1.8, 1.8), 6) - 0.5), k=0.3)
    st = fios((222, 184, 102), 163, (0.16, 2.6, 2.6), 0.24, cont=0.45)
    r = np.random.RandomState(17)
    ears = []
    for k in range(20):
        a, q = k * 2.4, 0.9 + 3.6 * math.sqrt(r.rand())
        y, z = math.cos(a) * q, math.sin(a) * q
        ears.append(cap((-10.2 - r.rand() * 1.4, y, z), (-14.4 - r.rand() * 2.0, y * 1.35, z * 1.3 - 1.0), 0.62, 0.26))
    grain = Mat(lambda P, N: rgb(232, 190, 96) * (0.62 + 0.5 * np.abs(np.sin(P[:, 0] * 4.6) * np.cos((P[:, 1] + P[:, 2]) * 3.2)))[:, None], lambda P: 0.16 * np.abs(np.sin(P[:, 0] * 4.6)))
    rope = bump(torus((0, 0, 0), 2.45, 0.5, "x"), lambda P: 0.12 * np.sin(np.arctan2(P[:, 2], P[:, 1]) * 14 + P[:, 0] * 4))
    return [obj([(body, st), (union(*ears), grain), (rope, corda((168, 128, 78), 164, 0, 0.7))], ((-17.6, -7.4, -7.4), (13, 7.4, 7)), 460, h=0.18, den=4.2, max=200, hide=9)]


# ---------------------------------------------------------------- calçados (espaço da canela: joelho na origem, sola em z = -12.5)

def PE(r=0.0, bico=5.1):
    """o pé dentro do couro: calcanhar, peito, bico redondo"""
    f = union(ell((-0.9, 0, -10.9), (2.0 + r, 1.75 + r, 2.1)), path([(-0.4, 0, -10.2), (1.7, 0, -10.9), (3.4, 0.05, -11.3)], [1.85 + r, 1.75 + r, 1.62 + r], k=0.6), k=0.8)
    return inter(f, lambda P: -12.3 - P[:, 2], k=0.3)


SOLA = lambda P: np.maximum(np.abs(P[:, 2] + 12.15) - 0.34, np.sqrt(np.maximum(np.abs(P[:, 0] - 1.25) - 2.5, 0) ** 2 + (P[:, 1] * 0.98) ** 2) - 1.95) * 0.9


@peca
def bo_bota():
    """bota de couro: cano mole com rugas no tornozelo, dobra em cima, correia com fivela, sola e salto"""
    leg_ = loft([(-10.6, -0.4, 0, 1.75, 1.6), (-8.6, -0.35, 0, 1.75, 1.6), (-6.2, -0.25, 0, 2.15, 2.0), (-3.4, -0.15, 0, 2.4, 2.3)])
    f = union(leg_, PE(), k=0.9)
    f = bump(f, lambda P: 0.2 * np.sin(P[:, 2] * 2.6 + 1.2 * np.sin(TH(P) * 2)) * np.exp(-((P[:, 2] + 8.7) / 1.5) ** 2) + (noise(P, 0.8, 5) - 0.5) * 0.18)
    cuff = bump(cyl((-0.15, 0, -5.6), (-0.1, 0, -3.1), 2.62, 2.72, 0.25), lambda P: 0.1 * np.sin(TH(P) * 5 + P[:, 2]))
    top = sub(union(f, cuff, k=0.12), cyl((-0.1, 0, -4.2), (-0.1, 0, -2), 2.2, 2.45))
    st = inter(grow(f, 0.2), lambda P: np.abs(P[:, 2] + 9.55 + 0.25 * P[:, 0]) - 0.42, k=0.1)
    heel = inter(box((-1.6, 0, -12.2), (1.25, 1.55, 0.42), 0.2), lambda P: -12.55 - P[:, 2])
    return [obj([(top, couro((92, 62, 42), 171, 0.24)), (st, couro((62, 42, 30), 172)), (union(SOLA, heel, k=0.1), couro((54, 40, 30), 173)), (box((0.6, -2.0, -9.7), (0.5, 0.3, 0.55), 0.1), FERRO)],
                ((-3.6, -3.2, -12.7), (5.6, 3.2, -2.8)), 230, h=0.12, den=5.6, hide=9)]


@peca
def bo_sapato():
    """sapato de couro amarrado e perneira de pano enrolada até a panturrilha"""
    f = union(PE(0.05), loft([(-10.6, -0.4, 0, 1.75, 1.6), (-9.2, -0.4, 0, 1.75, 1.65)]), k=0.6)
    f = inter(f, lambda P: P[:, 2] + 8.9 - 0.2 * P[:, 0], k=0.2)
    wrap = loft([(-10.0, -0.4, 0, 1.55, 1.45), (-7.6, -0.32, 0, 1.75, 1.65), (-5.2, -0.22, 0, 2.2, 2.05), (-3.2, -0.12, 0, 2.3, 2.15)])
    wrap = bump(wrap, lambda P: 0.16 * (np.mod((P[:, 2] + 0.55 * np.sin(TH(P) + 0.6)) / 1.25, 1.0) - 0.5))
    cord = union(*[inter(grow(wrap, 0.2), lambda P, s=s, z=z: np.abs(P[:, 2] - z - s * 0.72 * P[:, 1]) - 0.2, k=0.05) for z in (-8.6, -6.0) for s in (1, -1)])
    lace = union(*[cap((1.3 + k * 0.62, -0.75, -9.55 - k * 0.42), (1.3 + k * 0.62, 0.75, -9.55 - k * 0.42), 0.2) for k in range(3)])
    return [obj([(wrap, pano((196, 180, 146), 174, wear=0.35)), (f, couro((110, 74, 48), 175, 0.24)), (union(cord, lace), couro((74, 50, 34), 176)), (SOLA, couro((54, 40, 30), 177))],
                ((-3.6, -3.2, -12.7), (5.6, 3.2, -2.8)), 230, h=0.12, den=5.6, hide=9)]


@peca
def bo_greva():
    """greva de aço com vinco na canela, joelheira articulada e sapato de lâminas"""
    g = loft([(-10.4, -0.35, 0, 1.75, 1.6), (-8.4, -0.3, 0, 1.8, 1.65), (-5.4, -0.25, 0, 2.4, 2.25), (-2.4, 0.0, 0, 2.35, 2.25)])
    g = bump(g, lambda P: 0.22 * np.exp(-(P[:, 1] / 0.4) ** 2) * (P[:, 0] > 0))
    knee = union(ell((0.6, 0, 0.0), (2.35, 2.5, 2.3)), ell((0.4, 2.3, -0.1), (1.5, 0.6, 1.5)), ell((0.4, -2.3, -0.1), (1.5, 0.6, 1.5)), k=0.4)
    knee = bump(knee, lambda P: 0.2 * np.exp(-(P[:, 1] / 0.4) ** 2) * (P[:, 0] > 0) - 0.14 * (np.abs(np.abs(P[:, 2]) - 1.35) < 0.14))
    lame = lambda P: np.mod(P[:, 0] * 1.05 + 0.2, 1.0)
    foot = bump(PE(0.12), lambda P: 0.2 * (lame(P) - 0.5) * (P[:, 0] > 0.4))
    strap = inter(grow(g, 0.18), lambda P: np.minimum(np.abs(P[:, 2] + 4.0), np.abs(P[:, 2] + 8.2)) - 0.34, lambda P: P[:, 0] + 0.2, k=0.05)
    return [obj([(union(g, foot, k=0.3), ACO), (knee, ACO), (strap, couro((84, 56, 38), 178)), (SOLA, FERRO)], ((-3.4, -3.4, -12.7), (5.7, 3.4, 2.8)), 270, h=0.12, den=5.6, hide=9)]
