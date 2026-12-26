# As peças esculpidas: cabelo, barba, chapéus, elmos, armas, escudos e acessórios. O corpo das pessoas continua em unidades.py.
# Cada peça vive no espaço da junta em que é presa (as mesmas de unidades.py): frente = +x, esquerda = +y.
# Uma peça é uma lista de objetos: {mats: [(campo, material)...], box, tris, tint (cor do reino), h (fineza), den (texels por unidade)}
# Cabeça: ovo no centro (0,0,4.6) com raios 3.95, 3.75, 4.85. Armas: a mão segura na origem, o cabo corre em +x.
import math
import numpy as np
from campo import *

PECAS = {}


def peca(f):
    PECAS[f.__name__] = f
    return f


def obj(mats, box, tris, **k):
    return dict(mats=mats if isinstance(mats, list) else [mats], box=box, tris=tris, **k)


def TH(P):
    return np.arctan2(P[:, 1], P[:, 0])


# ================================================================ cabelo e barba

TONS = {"castanho": (92, 62, 40), "preto": (44, 36, 32), "loiro": (190, 148, 88), "branco": (214, 210, 202)}
ORELHA = mirror(ell((-0.2, 4.0, 4.5), (1.15, 0.9, 1.5)))


def CABELO(c, tris=260, seed=21, bald=False, baixo=2.0):
    """cabelo em mechas, rente à orelha e mais comprido atrás"""
    base = union(ell((-0.55, 0, 5.1), (4.35, 4.2, 5.0)), ell((-1.6, 0, 3.9), (3.55, 4.05, 3.7)), k=1.0)
    front = lambda P: P[:, 0] - (0.9 + 0.7 * (P[:, 2] - 7.4) + 1.1 * (noise(P, (0.1, 0.9, 0.1), 5) - 0.5) - 0.12 * np.abs(P[:, 1]))
    low = lambda P: (baixo + 0.6 * np.clip(P[:, 0] + 2.4, 0, 4) + 0.8 * (noise(P, (1.2, 1.2, 0.1), 6) - 0.5)) - P[:, 2]
    f = sub(inter(base, front, low, k=0.5), ORELHA, k=0.35)
    if bald:
        # calva: sobra só a coroa em volta da nuca
        f = inter(f, lambda P: P[:, 2] - (6.3 + 0.5 * noise(P, 0.9, 8)), lambda P: P[:, 0] - 0.4, ell((-0.15, 0, 4.6), (4.55, 4.35, 5.4)), k=0.4)
    return obj((bump(f, lambda P: (noise(P, (1.3, 1.3, 0.32), 9) - 0.5) * 0.55), fios(TONS[c], seed, "z", 0.2)), ((-6.2, -5, 0), (4.6, 5, 10.8)), tris, h=0.15, den=7, hide=9)


@peca
def cabelo_castanho():
    return [CABELO("castanho")]


@peca
def cabelo_loiro():
    return [CABELO("loiro", seed=25)]


@peca
def cabelo_calvo():
    return [CABELO("branco", 200, 27, True)]


@peca
def cabelo_coque():
    """cabelo repartido no meio, puxado para trás das orelhas e preso num coque com fita na cor do reino"""
    base = union(ell((-0.55, 0, 5.1), (4.3, 4.12, 4.95)), ell((-1.7, 0, 4.3), (3.3, 3.95, 3.7)), k=1.0)
    f = inter(base, lambda P: P[:, 0] - (0.1 + 0.95 * np.abs(P[:, 1]) ** 0.8 * 0.55 + 0.72 * (P[:, 2] - 6.6)), lambda P: (2.2 + 0.5 * np.clip(P[:, 0] + 2, 0, 4)) - P[:, 2], k=0.5)
    f = sub(f, ORELHA, k=0.35)
    f = sub(f, lambda P: np.maximum(np.abs(P[:, 1]) - 0.05, 7.2 - P[:, 2]) - 0.05, k=0.25)
    bun = bump(ell((-5.0, 0, 7.3), (2.15, 2.3, 2.15)), lambda P: 0.2 * np.sin(np.arctan2(P[:, 2] - 7.3, P[:, 1]) * 3 + 2.2 * np.sqrt(P[:, 1] ** 2 + (P[:, 2] - 7.3) ** 2)))
    flow = fios(TONS["preto"], 29, "x", 0.17)
    return [obj([(f, flow), (bun, fios(TONS["preto"], 30, "z", 0.15))], ((-7.6, -5, 0.6), (4.4, 5, 10.6)), 330, h=0.14, den=7, hide=9),
            obj((torus((-4.05, 0, 6.75), 1.45, 0.34, "x"), pano(seed=62)), ((-5, -2.4, 4.4), (-3, 2.4, 9)), 70, h=0.12, den=6, tint=True, hide=9)]


def BARBA(c, L=0.6, tris=230, seed=23):
    """barba cheia com bigode: desce das orelhas, fecha no queixo e termina em mechas"""
    skin = ell((0, 0, 4.6), (3.95, 3.75, 4.85))
    vol = union(inter(grow(skin, 0.55), lambda P: P[:, 2] - (3.55 + 0.42 * np.abs(P[:, 1]) - 0.25 * noise(P, 1.2, 4)), lambda P: -0.2 - P[:, 0], k=0.5),
                ell((2.35, 0, 0.6 - L * 0.7), (1.75, 1.95, 1.5 + L)), k=1.1)
    vol = sub(vol, ell((4.4, 0, 2.55), (0.95, 0.85, 0.34)), k=0.25)
    big = mirror(path([(4.15, 0.05, 3.35), (3.95, 1.0, 3.05), (3.35, 1.9, 2.05)], [0.42, 0.46, 0.2], k=0.25))
    f = union(vol, big, k=0.2)
    return obj((bump(f, lambda P: (noise(P, (1.5, 1.5, 0.3), 12) - 0.5) * 0.5), fios(TONS[c], seed, "z", 0.18)), ((-1, -4.8, -3.4), (5.4, 4.8, 6.6)), tris, h=0.13, den=8, hide=9)


@peca
def barba_castanha():
    return [BARBA("castanho")]


@peca
def barba_branca():
    return [BARBA("branco", 1.9, 250, 24)]


@peca
def barba_rei():
    return [BARBA("castanho", 1.1, 260, 26)]


# ================================================================ chapéus e panos de cabeça

@peca
def ch_palha():
    """chapéu de palha empurrado para trás: testa livre, aba caída sobre a nuca e a copa cobrindo a cabeça"""
    def brim(P):
        r = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)
        a = TH(P)
        z = 7.6 - 0.02 * np.clip(r - 3, 0, 9) ** 2 + 0.34 * np.sin(a * 3 + 1) * (r / 8.6) ** 2 + 0.18 * np.sin(a * 7) * (r / 8.6) ** 3
        return np.maximum(np.abs(P[:, 2] - z) - 0.17, r - 8.6 - 0.2 * np.sin(a * 9 + 2 * np.sin(a * 4))) * 0.9
    crown = sub(loft([(7.2, 0, 0, 4.85, 4.7), (9.6, 0, 0, 4.5, 4.3), (11.5, 0, 0, 3.8, 3.6)], capr=1.0), ell((0.2, 0, 12.3), (2.6, 1.1, 1.0)), k=0.8)
    # oco por dentro, para assentar na cabeça em vez de ficar apoiado em cima dela
    crown = sub(crown, ell((0, 0, 5.4), (4.4, 4.2, 4.9)), k=0.2)
    brim_ = sub(brim, cyl((0, 0, 5), (0, 0, 8.4), 4.15, 4.15), k=0.1)
    band = lambda P: np.maximum(np.abs(np.sqrt((P[:, 0] / 4.82) ** 2 + (P[:, 1] / 4.65) ** 2) - 1) * 4.7 - 0.24, np.abs(P[:, 2] - 8.35) - 0.62)
    back = lambda f: move(f, (1.25, 0, -0.35), (0, -14, 0))
    return [obj([(back(union(brim_, crown, k=0.3)), palha()), (back(band), couro((84, 56, 38), 71))], ((-11.5, -9.2, 2.2), (9.6, 9.2, 13.6)), 460, h=0.15, den=5.6, max=224, hide=9)]


@peca
def ch_lenco():
    """lenço amarrado: dobra na testa, pano justo com rugas que correm para o nó atrás"""
    f = inter(union(ell((-0.5, 0, 5.15), (4.55, 4.35, 5.15)), ell((-2.4, 0, 4.0), (3.0, 3.9, 3.6)), k=1.2), lambda P: P[:, 0] - (3.0 + 0.55 * (P[:, 2] - 7.6)), lambda P: (5.2 - 0.5 * np.clip(2.6 - P[:, 0], 0, 7.5)) - P[:, 2], k=0.3)
    f = bump(f, lambda P: 0.16 * np.sin(np.arctan2(P[:, 1], P[:, 2] - 2.4) * 11 + noise(P, 0.6, 3) * 4) * sstep(3, -4, P[:, 0]))
    fold = inter(bump(torus((-0.75, 0, 0), 4.62, 0.62, "z", (1.02, 0.965)), lambda P: 0.08 * np.sin(TH(P) * 14)), lambda P: P[:, 0] - 9)
    fold = move(fold, (0.1, 0, 5.9), (0, -20, 0))
    knot = union(ell((-5.6, 0, 3.4), (0.95, 1.15, 0.95)), *[path([(-5.7, s * 0.4, 3.2), (-6.4, s * 1.5, 1.4), (-6.2, s * 2.3, -1.4)], [0.5, 0.75, 0.55], k=0.4) for s in (1, -1)], k=0.35)
    return [obj((union(f, fold, knot, k=0.25), pano((226, 218, 198), 63)), ((-8, -5.6, -2.6), (5.2, 5.6, 11)), 420, h=0.15, den=6, hide=9)]


@peca
def ch_gorro():
    """gorro de feltro com a barra virada e a ponta caída"""
    f = union(ell((-0.4, 0, 6.6), (4.5, 4.35, 4.5)), path([(-1.0, 0, 9.8), (-3.4, 0.5, 11.2), (-5.6, 1.2, 9.6)], [2.4, 1.6, 0.75], k=0.6), k=1.6)
    f = inter(f, lambda P: 6.1 - P[:, 2], k=0.3)
    f = bump(f, lambda P: 0.2 * np.sin(P[:, 0] * 1.5 + P[:, 2] * 1.1 + 3 * noise(P, 0.5, 4)) * sstep(8, 10, P[:, 2]))
    cuff = bump(lambda P: np.maximum(np.abs(np.sqrt(((P[:, 0] + 0.3) / 4.78) ** 2 + (P[:, 1] / 4.58) ** 2) - 1) * 4.7 - 0.5, np.abs(P[:, 2] - 6.75 - 0.12 * np.sin(TH(P) * 3)) - 0.95) - 0.12, lambda P: 0.06 * np.sin(TH(P) * 22))
    return [obj((union(f, cuff, k=0.15), pano((236, 232, 224), 64)), ((-7, -5.6, 5), (5.4, 5.6, 12.6)), 330, h=0.15, den=6, tint=True, hide=9)]


def CAPUZ(col, tint, seed, gola=True, tris=430):
    """capuz de lã: abraça o crânio, borda dobrada em volta do rosto, ponta caída nas costas e gola solta"""
    f = union(ell((-0.9, 0, 5.0), (4.75, 4.7, 5.75)), path([(-3.4, 0, 8.4), (-6.4, 0, 7.2), (-8.4, 0, 3.4)], [2.4, 1.6, 0.5], k=0.8), k=1.8)
    neck = loft([(-3.2, -0.6, 0, 5.4, 6.9), (-1.2, -0.7, 0, 4.7, 5.4), (1.6, -0.9, 0, 4.0, 4.3)], pregas(7, 0.4, -3.2, 1))
    f = inter(union(f, neck, k=1.5), lambda P: -1.7 - P[:, 2], k=0.2)
    hole = union(ell((4.2, 0, 4.7), (3.7, 3.25, 4.35)), ell((0.2, 0, 4.6), (3.95, 3.75, 4.85)), k=0.6)
    f = sub(f, hole, k=0.45)
    f = bump(f, lambda P: 0.17 * np.sin(np.arctan2(P[:, 1], P[:, 2] - 2) * 6 + P[:, 0] * 1.2 + 4 * noise(P, 0.4, seed)))
    rim = torus((2.0, 0, 4.75), 3.85, 0.62, "x", (0.98, 1.16))
    return obj((union(f, inter(rim, lambda P: 0.6 - P[:, 2] - 0 * P[:, 0], k=0.4), k=0.4), pano(col, seed)), ((-9.4, -7.6, -3.6), (5.6, 7.6, 11.4)), tris, h=0.17, den=5.4, tint=tint, hide=9)


def pregas(n=9, amp=0.34, z0=-8, z1=2, seed=1):
    def g(th, z):
        t = np.clip((z1 - z) / (z1 - z0), 0, 1)
        return (np.sin(th * n + np.sin(th * 2 + seed) * 1.3) * 0.7 + np.sin(th * (n * 2 + 1) + seed) * 0.3) * amp * t ** 0.8
    return g


@peca
def ch_capuz():
    return [CAPUZ((236, 232, 224), True, 65)]


@peca
def ch_capuz_la():
    return [CAPUZ((108, 118, 74), False, 66)]


# ================================================================ elmos e coroa

ACO, FERRO, OURO = aco((196, 202, 210), 4), aco((156, 158, 164), 5, 0.25, 0.12, 0.35), ouro(6)


def rebites(pts, r=0.26):
    return union(*[ball(p, r) for p in pts])


@peca
def el_chapeu():
    """chapéu de ferro: copa martelada com crista, aba larga caída, rebites e jugular de couro"""
    def brim(P):
        r = np.sqrt((P[:, 0] / 1.02) ** 2 + P[:, 1] ** 2)
        z = 7.5 - 0.42 * np.clip(r - 4.2, 0, 4) - 0.0 * r
        return np.maximum(np.abs(P[:, 2] - z) - 0.2, r - 7.4) * 0.88
    cup = sub(ell((0, 0, 6.6), (4.85, 4.7, 4.9)), ell((0, 0, 6.2), (4.4, 4.25, 4.5)), k=0.05)
    cup = inter(cup, lambda P: 6.9 - P[:, 2], k=0.1)
    ridge = inter(sub(ell((0, 0, 6.6), (5.25, 0.55, 5.35)), ell((0, 0, 6.4), (4.5, 4, 4.6))), lambda P: 7.2 - P[:, 2])
    rim = torus((0, 0, 6.18), 7.35, 0.26, "z", (1.02, 1))
    riv = rebites([(4.95 * math.cos(a), 4.85 * math.sin(a), 7.75) for a in [k * PI / 5 for k in range(10)]])
    strap = mirror(path([(0.5, 4.35, 7.0), (0.9, 4.0, 3.2), (1.9, 2.4, 0.0), (2.4, 0, -0.5)], 0.24))
    return [obj([(union(brim, cup, ridge, k=0.18), ACO), (union(rim, riv), FERRO)], ((-8, -8, 5.4), (8, 8, 12.4)), 470, h=0.13, den=5.8, max=224, hide=9),
            obj((strap, couro((78, 52, 36), 72)), ((-0.4, -5, -1.2), (3.2, 5, 7.6)), 60, h=0.12, den=4, hide=9)]


@peca
def el_nasal():
    """elmo nasal com faixas rebitadas, sobre um camal de malha que cobre nuca, orelhas e garganta"""
    prof = loft([(5.6, 0, 0, 4.85, 4.68), (7.6, 0, 0, 4.55, 4.4), (9.6, 0, 0, 3.3, 3.2), (11.2, 0, 0, 1.5, 1.45), (12.1, 0, 0, 0.3, 0.3)], capr=0.2)
    cup = sub(prof, ell((0, 0, 5.4), (4.3, 4.15, 5.1)), k=0.05)
    band = inter(grow(prof, 0.24), lambda P: np.abs(P[:, 2] - 6.25) - 0.72, k=0.12)
    band = sub(band, ell((0, 0, 5.4), (4.5, 4.35, 5.0)))
    x = inter(grow(prof, 0.2), lambda P: np.minimum(np.abs(P[:, 0]), np.abs(P[:, 1])) - 0.55, lambda P: 6 - P[:, 2], k=0.1)
    nasal = union(box((5.0, 0, 4.9), (0.24, 0.72, 1.7), 0.18, (0, -4, 0)), box((5.08, 0, 3.35), (0.24, 0.98, 0.4), 0.18), k=0.3)
    riv = rebites([(5.15 * math.cos(a), 4.98 * math.sin(a), 6.25) for a in [k * PI / 6 + 0.26 for k in range(12)]], 0.23)
    coif = union(ell((-0.75, 0, 4.4), (4.6, 4.75, 5.4)), loft([(-3.2, -0.3, 0, 6.2, 8.3), (-1.2, -0.5, 0, 5.1, 6.5), (1.8, -0.7, 0, 4.1, 4.4)], pregas(6, 0.3, -3.2, 1)), k=1.4)
    coif = sub(coif, ell((4.5, 0, 4.6), (3.7, 2.95, 3.3)), ell((0.1, 0, 4.6), (4.0, 3.8, 4.9)), k=0.3)
    coif = inter(coif, lambda P: P[:, 2] - 6.6)
    return [obj([(cup, ACO), (union(band, x, nasal, k=0.1), FERRO), (riv, ACO)], ((-5.6, -5.6, 2.6), (5.8, 5.6, 12.6)), 430, h=0.12, den=6.4, hide=9),
            obj((coif, malha(81)), ((-7.2, -9.2, -3.6), (6.6, 9.2, 7)), 330, h=0.16, den=6.4, max=224, hide=9)]


@peca
def el_calota():
    """calota simples da guarnição: gomos de ferro, aro e couro por dentro"""
    cup = sub(ell((0, 0, 6.0), (4.75, 4.6, 5.0)), ell((0, 0, 5.8), (4.3, 4.15, 4.6)))
    cup = inter(cup, lambda P: 6.1 - P[:, 2], k=0.1)
    seam = inter(sub(ell((0, 0, 6.0), (4.95, 4.8, 5.2)), ell((0, 0, 5.8), (4.4, 4.2, 4.7))), lambda P: np.abs(np.sin(TH(P) * 2)) * np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2) * 0.5 - 0.3, lambda P: 6.2 - P[:, 2], k=0.08)
    rim = torus((0, 0, 6.35), 4.8, 0.42, "z", (1, 0.97))
    return [obj([(cup, FERRO), (union(seam, rim, ball((0, 0, 11.0), 0.55), k=0.12), ACO)], ((-5.6, -5.6, 5.4), (5.6, 5.6, 12)), 260, h=0.13, den=5.6, hide=9)]


@peca
def el_grande():
    """grande elmo do cavaleiro: chapas sobrepostas, cruz de latão na visão, respiros e penacho na cor do reino"""
    b = loft([(-1.6, 0.35, 0, 4.7, 4.7), (1.5, 0.35, 0, 5.05, 4.95), (6.4, 0.1, 0, 5.1, 4.95), (9.2, 0, 0, 4.7, 4.6), (10.6, 0, 0, 3.7, 3.6), (11.1, 0, 0, 2.6, 2.5)], capr=0.35)
    b = sub(b, loft([(-3, 0.3, 0, 4.3, 4.3), (8, 0, 0, 4.4, 4.3)]))
    plate = inter(grow(b, 0.16), lambda P: P[:, 2] - 5.0 - 0.12 * np.abs(P[:, 1]), lambda P: -1.1 - P[:, 2], lambda P: -0.2 - P[:, 0], k=0.1)
    slit = box((5, 0, 5.85), (2.2, 3.7, 0.3), 0.1)
    holes = union(*[ball((5.0, s * (1.1 + 0.85 * i), 3.6 - 0.95 * j), 0.24) for s in (1, -1) for i in range(3) for j in range(3)])
    cross = union(box((5.35, 0, 4.4), (0.3, 0.42, 5.6), 0.1), mirror(box((4.95, 1.9, 6.45), (0.55, 2.2, 0.26), 0.1, (0, 0, 14))), mirror(box((4.95, 1.9, 5.25), (0.55, 2.2, 0.26), 0.1, (0, 0, 14))), k=0.1)
    cross = inter(cross, grow(b, 0.42))
    f = sub(union(b, plate), slit, holes)
    riv = rebites([(5.2 * math.cos(a), 5.1 * math.sin(a), z) for a in [k * PI / 6 + 0.5 for k in range(10)] for z in (-0.6, 9.0)], 0.22)
    pl = path([(-0.5, 0, 11.0), (-1.4, 0, 14.6), (-4.8, 0, 16.6), (-8.4, 0, 14.6), (-10.2, 0, 10.6)], [0.5, 1.5, 1.9, 1.6, 0.4], k=1.0)
    plume = bump(lambda P: pl(P * V(1, 1.35, 1)) * 0.8, lambda P: 0.34 * np.sin(np.arctan2(P[:, 2] - 9.5, P[:, 0] + 4) * 26 + 3 * np.abs(P[:, 1])))
    return [obj([(f, ACO), (sub(cross, slit), OURO), (riv, FERRO)], ((-5.8, -5.8, -2.2), (6.4, 5.8, 11.6)), 460, h=0.13, den=6.4, max=224, hide=9),
            obj((plume, fios((240, 236, 228), 83, (1.0, 2.0, 1.0), 0.2, cont=0.3)), ((-12, -2.4, 9.8), (1.6, 2.4, 19)), 200, h=0.16, den=5, tint=True, hide=9)]


@peca
def el_coroa():
    """coroa: aro com duas bordas, oito flores-de-lis, pedras engastadas e forro de veludo na cor do reino"""
    ring = lambda P: np.maximum(np.abs(np.sqrt(P[:, 0] ** 2 + (P[:, 1] * 1.03) ** 2) - (4.55 + 0.09 * (P[:, 2] - 6.4))) - 0.2, np.abs(P[:, 2] - 7.4) - 1.05)
    rims = union(torus((0, 0, 6.4), 4.62, 0.3, "z", (1, 0.97)), torus((0, 0, 8.45), 4.8, 0.26, "z", (1, 0.97)))
    P_, G = [], []
    for k in range(8):
        a = k * PI / 4
        big = k % 2 == 0
        at = lambda u, z, o=0.0: ((4.82 + o + 0.07 * (z - 8)) * math.cos(a) - u * math.sin(a), ((4.82 + o + 0.07 * (z - 8)) * math.sin(a) + u * math.cos(a)) * 0.97, z)
        h = 11.9 if big else 10.6
        P_.append(union(cap(at(0, 8.4), at(0, h - 0.7), 0.5, 0.42), cap(at(0, h - 0.9), at(0, h + 0.5), 0.5, 0.1), *([cap(at(0, h - 2.2), at(s * 1.05, h - 1.15), 0.3, 0.36) for s in (1, -1)] if big else [ball(at(0, h), 0.5)]), k=0.25))
        G.append(ell(at(0, 7.42, -0.12), (0.62, 0.62, 0.7)) if big else ball(at(0, 7.42, -0.1), 0.42))
    f = union(ring, rims, *P_, k=0.15)
    gem = Mat(lambda P, N: mix(np.tile(rgb(150, 24, 34), (len(P), 1)), rgb(36, 74, 148), (np.abs(np.sin(TH(P) * 2)) > 0.6) * 1.0), gloss=0.8, rough=0.15)
    velvet = inter(bump(ell((0, 0, 7.6), (4.5, 4.4, 3.6)), lambda P: 0.3 * np.abs(np.sin(TH(P) * 4)) - 0.2), lambda P: 7.2 - P[:, 2])
    return [obj([(f, OURO), (union(*G), gem)], ((-6, -6, 5.8), (6, 6, 12.8)), 620, h=0.11, den=7.4, max=224, hide=9),
            obj((velvet, pano(seed=67)), ((-5, -5, 7), (5, 5, 11.6)), 90, h=0.16, den=4, tint=True, hide=9)]


@peca
def ch_medico():
    """chapéu preto de aba larga e a máscara de bico: couro costurado, vidros em aro de latão"""
    bk = path([(3.0, 0, 4.4), (6.6, 0, 3.9), (10.2, 0, 2.4), (13.0, 0, -0.2)], [2.35, 1.8, 1.15, 0.3], k=0.8)
    face = union(ell((0.25, 0, 4.6), (4.1, 3.95, 4.95)), bk, k=1.2)
    stitch = lambda P: 0.1 * np.exp(-(P[:, 1] / 0.14) ** 2) - 0.14 * np.exp(-((np.abs(P[:, 1]) - 0.42) / 0.12) ** 2) * (np.sin(P[:, 0] * 9) > 0)
    face = bump(face, stitch)
    goggles = mirror(move(torus((0, 0, 0), 1.12, 0.32, "x"), (3.75, 1.9, 5.75), (0, 0, 24)))
    glass = mirror(move(ell((0, 0, 0), (0.4, 1.05, 1.05)), (3.7, 1.88, 5.75), (0, 0, 24)))
    straps = union(torus((-0.1, 0, 5.75), 4.12, 0.3, "z", (1, 0.96)), cyl((6.0, 0, 4.1), (6.7, 0, 3.86), 2.0, 1.95, 0.1), cyl((9.9, 0, 2.6), (10.4, 0, 2.3), 1.3, 1.24, 0.1))

    def brim(P):
        r = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)
        a = TH(P)
        z = 8.4 + 0.42 * np.cos(a * 2) * (r / 8.4) ** 2 - 0.02 * (r - 4) ** 2
        return np.maximum(np.abs(P[:, 2] - z) - 0.22, r - 8.5) * 0.9
    crown = loft([(8.2, 0, 0, 4.7, 4.5), (11.0, 0, 0, 4.3, 4.1), (12.3, 0, 0, 3.7, 3.5)], capr=0.7)
    crown = sub(crown, ell((0, 0, 12.9), (2.4, 1.4, 0.9)), k=0.7)
    band = lambda P: np.maximum(np.abs(np.sqrt((P[:, 0] / 4.75) ** 2 + (P[:, 1] / 4.55) ** 2) - 1) * 4.6 - 0.22, np.abs(P[:, 2] - 9.2) - 0.6)
    felt = pano((52, 48, 50), 68, wear=0.3)
    return [obj([(face, couro((172, 142, 104), 73, 0.14)), (straps, couro((74, 50, 36), 74)), (goggles, OURO), (glass, liso((34, 48, 52), 0.9))], ((-4.6, -4.8, -1), (13.8, 4.8, 9.8)), 560, h=0.14, den=6.4, max=240, hide=9),
            obj([(union(brim, crown, k=0.3), felt), (band, couro((96, 66, 42), 75))], ((-9, -9, 6.6), (9, 9, 12.8)), 360, h=0.16, den=4.6, hide=9)]


@peca
def ch_mosqueteiro():
    """chapéu de feltro com um lado virado para cima, fita e pluma comprida na cor do reino"""
    def brim(P):
        r = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)
        up = sstep(0.15, 0.95, P[:, 1] / np.maximum(r, 0.1)) * np.clip(r - 4.4, 0, 5)
        z = 7.75 + up * 1.15 - 0.012 * np.clip(r - 4, 0, 6) ** 2 + 0.25 * np.sin(TH(P) * 3 + 2) * (r / 8) ** 2
        return np.maximum((np.abs(P[:, 2] - z) - 0.24) * (0.95 - 0.3 * (up > 0)), r - 8.2 + up * 0.32) * 0.85
    crown = sub(loft([(7.4, 0, 0, 4.75, 4.6), (10.4, 0, 0, 4.2, 4.0), (12.0, 0, 0, 3.5, 3.3)], capr=0.9), ell((0.3, 0, 12.7), (2.9, 0.9, 1.2)), k=0.8)
    felt = pano((96, 72, 52), 69, wear=0.25)
    band = lambda P: np.maximum(np.abs(np.sqrt((P[:, 0] / 4.85) ** 2 + (P[:, 1] / 4.7) ** 2) - 1) * 4.7 - 0.2, np.abs(P[:, 2] - 8.6) - 0.62)
    quill = [(1.8, 5.1, 8.8), (0.0, 6.0, 11.4), (-3.4, 6.2, 12.9), (-7.4, 5.7, 12.0), (-10.4, 5.0, 9.4)]
    pl = path(quill, [0.35, 1.15, 1.6, 1.4, 0.3], k=0.8)
    plume = bump(lambda P: pl(V(0, 5.8, 0) + (P - V(0, 5.8, 0)) * V(1, 1.7, 1)) * 0.7, lambda P: 0.28 * np.sin(np.arctan2(P[:, 2] - 6, P[:, 0] + 4) * 30))
    return [obj((union(brim, crown, k=0.3), felt), ((-8.8, -8.8, 6.4), (8.8, 8.8, 13.6)), 420, h=0.16, den=5, max=200, hide=9),
            obj([(band, pano(seed=70)), (plume, fios((240, 236, 228), 84, (1.0, 2.0, 1.0), 0.18, cont=0.28))], ((-12, -5.2, 7.6), (5.4, 7.8, 15.4)), 260, h=0.15, den=5, tint=True, hide=9),
            obj((box((3.3, 3.6, 8.6), (0.85, 0.22, 0.85), 0.15, (0, 0, 47)), OURO), ((2, 2.4, 7.4), (4.8, 5, 9.8)), 14, h=0.12, den=6, hide=9)]
