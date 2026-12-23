# As tropas da 1.3.0: médico da peste, mosqueteiro, canhão com dois homens, e os bichos (lobo, urso, cervo).
# Mesmas regras de unidades.py: frente = +X, esquerda = +Y, poses-chave em graus.
import math
import numpy as np
from obras import box, hexa, cyl, ball, quad, beam, wheel, moved
from unidades import (Rig, ecyl, E, head, body, HAND, K, mg, anim, steps, base_of, work, crew, stand, rot, reach, PI, PEITO, WH)


# ------------------------------------------------------------------ médico da peste

def doctor():
    R = Rig("doctor")
    # máscara de couro claro: bico longo curvado para baixo, vidros redondos com aro de latão, capuz até o ombro
    beak = [((3.2, 0, 4.2), (3.6, 0, -0.7), 2.2, 1.65), ((6.7, 0, 3.55), (3.4, 0, -1.5), 1.65, 1.05), ((10, 0, 2.1), (3.0, 0, -2.3), 1.05, 0.28)]
    H = [ball((0, 0, 4.6), (4.1, 3.9, 4.95), "canvas", (14, 9))] + [cyl(c, a, r0, r1, "canvas", None, 11) for c, a, r0, r1 in beak]
    H += [cyl((6.3, 0, 3.72), (0.7, 0, -0.2), 1.86, 1.8, "leather", None, 11), cyl((9.6, 0, 2.35), (0.5, 0, -0.32), 1.24, 1.16, "leather", None, 11)]
    for s in (1, -1):
        H += [cyl((3.0, s * 1.7, 5.7), (1.15, s * 0.42, 0.1), 1.35, 1.3, "gold", "dark", 12), cyl((3.1, s * 1.75, 5.7), (1.12, s * 0.4, 0.1), 1.0, 0.95, "dark", "steel", 10)]
    H += [ball((-0.7, 0, 4.5), (4.35, 4.3, 5.4), "dark", (16, 8), lo=0.22, hi=0.92), cyl((-0.4, 0, -2.4), (0.1, 0, 3.6), 5.2, 3.7, "dark", None, 16),
          # chapéu preto de aba larga e copa baixa, com fita
          cyl((0, 0, 8.1), (0, 0, 0.55), 8.3, 8.1, "dark", "dark", 20), cyl((0, 0, 8.5), (0, 0, 3.6), 4.5, 3.9, "dark", "dark", 16), cyl((0, 0, 8.6), (0, 0, 1.1), 4.62, 4.5, "leather", None, 16)]
    body(R, {"torso": "dark", "sleeve": "dark", "cuff": "leather", "glove": "leather", "legs": "dark", "shins": "boot", "skirt": "dark", "skirtL": 19,
             "head": H,
             "chest": [ecyl((0, 0, 13.6), (0, 0, 3.6), 7.0, 5.4, (1.24, 1.0), "dark", None, 16),
                       # faixa na cor do reino, atravessada no peito, com a insígnia
                       hexa([(5.3, 4.2, 15.4), (5.3, 1.6, 16.6), (4.9, -5.2, 5.0), (4.9, -5.4, 2.2)], [(4.4, 4.2, 15.4), (4.4, 1.6, 16.6), (4.0, -5.2, 5.0), (4.0, -5.4, 2.2)], "cloth", "cloth", None, True),
                       # frascos no cinto
                       cyl((4.9, 2.2, 0.4), (0, 0, 2.2), 0.75, 0.65, "water", None, 8), cyl((4.9, 2.2, 2.6), (0, 0, 0.7), 0.35, None, "pole", None, 6),
                       cyl((4.7, 3.9, 0.4), (0, 0, 2.0), 0.7, 0.6, "rust", None, 8), cyl((4.7, 3.9, 2.4), (0, 0, 0.7), 0.35, None, "pole", None, 6)]})
    # maleta de couro na mão esquerda, com fecho e a fita da cor do reino
    R.part("bag", "foreL", HAND, [box(-3.8, -1.7, -8.2, 3.8, 1.7, -2.4, "leather", "leather"), cyl((-3.8, 0, -2.4), (7.6, 0, 0), 1.7, None, "leather", "leather", 10),
                                  cyl((-1.7, 0, -1.2), (0.5, 0, 1.6), 0.35, None, "iron", None, 6), cyl((1.7, 0, -1.2), (-0.5, 0, 1.6), 0.35, None, "iron", None, 6), cyl((-1.3, 0, 0.3), (2.6, 0, 0), 0.5, None, "leather", None, 7),
                                  box(-0.7, 1.7, -5.4, 0.7, 2.0, -3.4, "gold"), box(-3.9, -1.8, -6.6, 3.9, 1.8, -5.7, "cloth", None, True)])
    # pano e frasco que aparecem quando ele trata alguém
    R.part("cloth", "foreR", HAND, [box(-1.2, -1.6, -2.6, 1.8, 1.4, -1.4, "canvas"), ball((2.4, 0, -2.2), (1.2, 1.1, 1.3), "canvas", (7, 5))])
    return R


def anims_doctor():
    B = mg(base_of("doctor"), {"armL": (4, 2, 0), "foreL": (0, -10, 0), "armR": (-6, -20, 0), "foreR": (0, -62, 26)})
    tool = ["cloth"]
    A = {}
    up = mg(B, {"torso": (0, 1.4, 0, 0, 0, 0.35), "head": (0, 2, 5)})
    side = mg(B, {"torso": (1.8, 0.6, -2, 0, 0.4, -0.2), "head": (-2, 4, -7), "legL": (5, -4, 0), "shinL": (0, 10, 0)})
    A["idle"] = anim([K(0, B), K(0.25, up), K(0.5, side), K(0.75, up), K(1, B)], 14, 4.6, True, None, tool)
    ks = steps(B, 25, True, 4)
    for k in ks:
        # a maleta quase não balança
        a = math.sin(k["t"] * 2 * PI)
        k["pose"]["armL"], k["pose"]["foreL"], k["pose"]["bag"] = (4, a * 9, 0), (0, -10, 0), (0, -a * 9 + 10, 0)
    A["walk"] = anim(ks, 12, 1.0, True, None, tool)
    # curvado sobre o ferido: uma mão segura, a outra limpa e enfaixa
    low = {"torso": (0, 38, 0), "head": (0, -8, 0), "legL": (4, -40, 0), "shinL": (0, 62, 0), "legR": (-4, 6, 0), "shinR": (0, 50, 0), "root": (0, 0, 0, 0, 0, -6), "armL": (2, -44, -8), "foreL": (0, -34, 6), "bag": (0, 60, 0)}
    g = mg(B, low)
    H = [mg(g, {"armR": (-2, -58 + d, 6 + e), "foreR": (0, -30 - d, -10 + e), "head": (0, -8 + d * 0.3, e * 0.5)}) for d, e in ((0, 0), (14, 14), (-4, 22), (10, -4))]
    A["attack"] = anim([K(0, H[0]), K(0.25, H[1]), K(0.5, H[2]), K(0.75, H[3]), K(1, H[0])], 16, 1.8, True, 0.5, ["bag"])
    n1 = mg(B, {"armR": (-2, -72, 20), "foreR": (0, -88, 0), "head": (0, 16, 10), "torso": (0, 4, 4)})
    A["fid1"] = anim([K(0, B), K(0.2, mg(B, {"head": (0, 4, 44), "torso": (0, 0, 10)})), K(0.45, mg(B, {"head": (0, 6, 44), "torso": (0, 0, 10)})), K(0.62, mg(B, {"head": (0, 4, -40)})), K(0.85, mg(B, {"head": (0, 4, -40)})), K(1, B)], 20, 3.6, False, None, tool)
    A["fid2"] = anim([K(0, B), K(0.3, n1), K(0.5, mg(n1, {"head": (0, 20, 4), "foreR": (0, -96, 6)})), K(0.72, n1), K(1, B)], 18, 3.0, False, None, tool)
    A["dead"] = fall(B, tool)
    return A


def fall(B, hide=()):
    f1 = mg(B, {"legL": (0, -40, 0), "shinL": (0, 84, 0), "legR": (0, -22, 0), "shinR": (0, 80, 0), "root": (0, 0, 0, 0, 0, -10), "torso": (0, 20, 0), "head": (0, 24, 0), "armL": (20, -30, 0), "armR": (-20, -10, 0)})
    f2 = mg(B, {"root": (0, -88, 8, 4, 0, 4.6), "legL": (6, -10, 0), "shinL": (0, 14, 0), "legR": (-8, -24, 0), "shinR": (0, 40, 0), "armL": (62, -6, 0), "foreL": (0, -20, 0), "armR": (-70, -20, 0), "foreR": (0, -30, 0), "head": (0, 6, 34), "torso": (0, -2, 0)})
    return anim([K(0, B), K(0.4, f1), K(0.8, f2, 2), K(0.88, mg(f2, {"root": (0, -86, 8, 4, 0, 5.4)})), K(1, f2)], 14, 0.9, False, None, hide)


# ------------------------------------------------------------------ mosqueteiro

def MUSKET():
    """mosquete de mecha: cano ao longo de +X, coronha para trás e para baixo, fecho de ferro, vareta por baixo"""
    P = [cyl((3, 0, 0.9), (31, 0, 0), 0.78, 0.66, "iron", "dark", 9), cyl((33.2, 0, 0.9), (0.9, 0, 0), 0.9, None, "iron", "dark", 9),
         beam((-4, 0, -0.4), (24, 0, -0.35), 1.5, 1.7, "timber"),
         hexa([(-3.6, 0.75, 0.5), (-3.6, -0.75, 0.5), (-14, -0.8, -0.6), (-14, 0.8, -0.6)], [(-3.6, 0.75, -1.3), (-3.6, -0.75, -1.3), (-14, -0.8, -5.4), (-14, 0.8, -5.4)], "timber"),
         box(-14.7, -0.85, -5.5, -13.9, 0.85, -0.5, "iron"), cyl((6, 0, -1.6), (25, 0, 0), 0.24, None, "pole", None, 5)]
    for x in (9, 17, 23):
        P.append(cyl((x, 0, 0.3), (1, 0, 0), 1.35, None, "iron", None, 8))
    P += [box(-2.6, -1.5, -0.3, 1.8, -0.7, 1.1, "iron"), beam((0.4, -1.2, 1), (-1.6, -1.2, 3.2), 0.5, 0.5, "iron"), cyl((-1.4, -1.2, 3.2), (0.9, 0, 0.4), 0.28, None, "rope", None, 5),
          beam((-2.2, 0, -1.4), (-3.4, 0, -3), 0.35, 0.6, "iron")]
    return P


def musketeer():
    R = Rig("musketeer")
    hat = [cyl((0, 0, 7.3), (0, 0, 0.6), 7.7, 7.4, "leather", "leather", 20), cyl((0, 0, 7.7), (0, 0, 3.7), 4.5, 3.7, "leather", "leather", 16), cyl((0, 0, 7.8), (0, 0, 1.2), 4.66, 4.5, "cloth", None, 16, True),
           # aba virada de um lado e pluma na cor do reino
           hexa([(4.6, 7.0, 11.6), (-4.6, 7.0, 11.6), (-5.4, 5.6, 7.8), (5.4, 5.6, 7.8)], [(4.6, 6.6, 11.6), (-4.6, 6.6, 11.6), (-5.4, 5.0, 7.8), (5.4, 5.0, 7.8)], "leather"),
           ball((-2.2, 6.6, 12.2), (4.2, 0.7, 1.7), "cloth", (9, 5), tint=True), ball((-6.4, 6.2, 11.2), (2.8, 0.6, 1.4), "cloth", (8, 5), tint=True)]
    body(R, {"torso": "cloth", "torsoTint": True, "sleeve": "canvas", "cuff": "leather", "glove": "leather", "legs": "trouser", "shins": "boot", "skirt": "cloth", "skirtTint": True, "skirtL": 11,
             "head": head(True) + hat, "shoulder": [ball((0, 0, 0.5), (3.0, 3.0, 2.6), "cloth", (12, 5), lo=0, hi=0.6, tint=True)],
             "chest": [ecyl((0, 0, 15.6), (0, 0, 2.6), 6.0, 3.3, (1.2, 1.0), "canvas", None, 16),
                       # bandoleira com as cargas de pólvora penduradas, polvorinho no quadril
                       hexa([(5.6, 5.4, 15.6), (5.6, 3.6, 16.2), (5.0, -4.4, 3.4), (5.0, -5.6, 2.0)], [(4.8, 5.4, 15.6), (4.8, 3.6, 16.2), (4.2, -4.4, 3.4), (4.2, -5.6, 2.0)], "leather")] +
                      [cyl((5.7 - k * 0.1, 3.4 - k * 2.0, 12.4 - k * 2.6), (0, 0, -2.2), 0.55, 0.5, "pole", "gold", 7) for k in range(4)] +
                      [cyl((0.5, -6.2, 1.2), (3.2, 0, -3.2), 1.3, 0.5, "hide", "gold", 9)] + PEITO(9.6, 4.2)[:0]})
    R.part("musket", "foreR", HAND, MUSKET())
    # vareta solta, para socar a carga
    R.part("rod", "foreR", HAND, [cyl((-3, 0, 0), (26, 0, 0), 0.32, None, "pole", None, 6), cyl((22, 0, 0), (1.6, 0, 0), 0.62, None, "iron", None, 7)])
    return R


def anims_musketeer():
    B = base_of("musketeer")
    A = {}
    # em descanso: mosquete em pé, encostado no ombro direito
    REST = {"G": (6.5, -8.5, 24.5), "d": (-0.06, 0.02, 0.998), "b": (0.998, 0, 0.06), "pR": (-0.4, -0.9, -0.1)}
    up = mg(B, {"torso": (0, 1.2, 0, 0, 0, 0.35), "head": (0, -1, 4)})
    side = mg(B, {"torso": (2, 0.4, -2, 0, 0.4, -0.2), "head": (-1.5, 0, -4), "legL": (5, -4, 0), "shinL": (0, 10, 0)})
    rod = ["rod"]
    A["idle"] = work("mosqueteiro parado", "musket", [dict(REST, t=0, body=B), dict(REST, t=0.25, body=up), dict(REST, t=0.5, body=side), dict(REST, t=0.75, body=up), dict(REST, t=1, body=B)], 14, 4.2, None, rod, 12)
    # marcha: arma no ombro, coronha na mão
    ks = []
    for k in steps(B, 27, True):
        b = math.sin(k["t"] * 4 * PI) * 0.4
        ks.append(dict(t=k["t"], body=k["pose"], G=(7.5, -7.2, 27 + b), d=(-0.62, -0.02, 0.78), b=(0.78, 0, 0.62), pR=(-0.5, -0.8, -0.2)))
    A["walk"] = work("mosqueteiro andando", "musket", ks, 12, 1.0, None, rod, 16)
    # mira, tiro com coice, baixa a arma, soca a carga, volta a mirar. O tiro sai no começo do ciclo de 4 s
    st = {"legL": (4, -26, 0), "shinL": (0, 20, 0), "legR": (-5, 18, 0), "shinR": (0, 8, 0)}
    aimB = mg(B, st, {"torso": (0, 5, -34), "head": (4, 6, 34)})
    kick = mg(aimB, {"torso": (0, -5, -40), "head": (2, 2, 38)})
    AIM = dict(body=aimB, G=(9.5, -5.6, 43.2), d=(0.998, 0.03, 0.05), b=(-0.05, 0, 0.998), l=15, pR=(-0.2, -0.95, -0.3))
    HOLD = dict(body=mg(B, st, {"torso": (0, 6, -10), "head": (0, 10, 8)}), G=(10, -5, 20.5), d=(0.34, 0.16, 0.93), b=(-0.93, 0, 0.34), l=16, pR=(-0.3, -0.9, -0.2))
    seq = [dict(AIM, t=0), dict(AIM, t=0.268), dict(AIM, t=0.29, e=0, body=kick, G=(5.6, -5.8, 44.6), d=(0.975, 0.03, 0.22), b=(-0.22, 0, 0.975)), dict(AIM, t=0.37, e=3),
           dict(HOLD, t=0.47)]
    for k in range(4):
        # a mão esquerda sobe e desce com a vareta ao lado do cano
        seq.append(dict(HOLD, t=0.53 + k * 0.07, l=(27 if k % 2 == 0 else 18)))
    seq += [dict(HOLD, t=0.84, l=15), dict(AIM, t=1)]
    A["attack"] = work("mosqueteiro atira", "musket", seq, 34, 4.0, 0.275, rod, 34, False)
    l = mg(B, {"head": (0, -3, 42), "torso": (0, 0, 10)})
    r = mg(B, {"head": (0, -3, -40), "torso": (0, 0, -9)})
    A["fid1"] = work("mosqueteiro olha", "musket", [dict(REST, t=0, body=B), dict(REST, t=0.2, body=l), dict(REST, t=0.42, body=l), dict(REST, t=0.62, body=r), dict(REST, t=0.84, body=r), dict(REST, t=1, body=B)], 20, 3.4, None, rod, 14, False)
    chk = dict(body=mg(B, {"head": (0, 16, 6), "torso": (0, 3, -6)}), G=(9, -5, 30), d=(0.8, 0.3, 0.5), b=(-0.5, 0, 0.8), l=12)
    A["fid2"] = work("mosqueteiro confere", "musket", [dict(REST, t=0, body=B, l=(7, 4, 26)), dict(chk, t=0.3), dict(chk, t=0.7, d=(0.84, 0.24, 0.46)), dict(REST, t=1, body=B, l=(7, 4, 26))], 18, 3.0, None, rod, 14, False)
    A["dead"] = fall(mg(B, {"musket": (0, -70, 0)}), rod)
    return A


# ------------------------------------------------------------------ canhão

PIV = (4, 0, 27)                # munhões do cano
CREW = {"m1": (-40, 22), "m2": (30, -25)}


def cannon():
    R = Rig("cannon")
    R.part("root", None, (0, 0, 0))
    P = []
    for s in (-1, 1):
        # duas bochechas de carvalho que viram a conteira atrás
        P.append(hexa([(16, s * 9.5, 30), (16, s * 6.5, 30), (-16, s * 6.5, 25), (-16, s * 9.5, 25)], [(18, s * 9.5, 15), (18, s * 6.5, 15), (-16, s * 6.5, 13), (-16, s * 9.5, 13)], "timber", "timber"))
        P.append(hexa([(-15, s * 9.5, 25), (-15, s * 6.5, 25), (-54, s * 4.6, 8), (-54, s * 7.2, 8)], [(-15, s * 9.5, 13), (-15, s * 6.5, 13), (-54, s * 4.6, 0.6), (-54, s * 7.2, 0.6)], "timber", "timber"))
        P.append(box(0, s * 6.2 - 0.5, 28.6, 8, s * 9.8 + 0.5, 31.4, "iron"))
        P.append(box(9, s * 9.4 - 0.4, 15, 12, s * 9.4 + 0.5, 30, "iron"))
    P += [beam((-50, -6, 4), (-50, 6, 4), 6, 6), beam((-24, -8, 16), (-24, 8, 16), 5, 5), cyl((4, -20, 15), (0, 40, 0), 2.1, None, "iron", "iron", 9), cyl((-54, 0, 4), (-5, 0, 1), 1.6, 1.2, "iron", "iron", 8),
          # bandeirola do reino na conteira
          cyl((-46, 0, 7), (0, 0, 30), 1.0, 0.8, "pole", None, 6), quad((-59, 0, 36), (-46, 0, 36), (-46, 0, 27), (-59, 0, 27), "flag", True, (0, 0.5, 0.7))]
    # balas empilhadas entre as bochechas
    for k, (x, y, z) in enumerate(((-34, 2.6, 13.5), (-34, -2.6, 13.5), (-30, 0, 15.2))):
        P.append(ball((x, y, z), 2.6, "iron", (9, 6)))
    R.part("frame", "root", (0, 0, 0), P)
    G = [cyl((-19, 0, 0), (9, 0, 0), 6.9, 6.6, "bronze", "bronze", 16), cyl((-10, 0, 0), (20, 0, 0), 6.4, 5.6, "bronze", None, 16), cyl((10, 0, 0), (27, 0, 0), 5.5, 4.4, "bronze", None, 16), cyl((36.4, 0, 0), (3.6, 0, 0), 5.5, 5.8, "bronze", "dark", 16),
         cyl((40.02, 0, 0), (0.06, 0, 0), 3.2, None, "dark", "dark", 14), ball((-21, 0, 0), (3.4, 5.6, 5.6), "bronze", (12, 7)), ball((-25.2, 0, 0), 2.3, "bronze", (9, 6)), cyl((0, -9.4, 0), (0, 18.8, 0), 2.1, None, "bronze", "bronze", 10),
         cyl((-13, 0, 6.4), (2, 0, 0), 0.9, None, "iron", "dark", 7)]
    for x in (-11, 9, 24):
        G.append(cyl((x, 0, 0), (1.7, 0, 0), 7.0 - (x + 11) * 0.05, None, "gold", "gold", 16))
    R.part("barrel", "frame", PIV, G)
    for n, s in (("wFL", 1), ("wFR", -1)):
        R.part(n, "frame", (4, s * 17, 15), wheel((0, 0, 0), 15, 4.6, spokes=8))
    crew(R, "m1", *CREW["m1"])
    crew(R, "m2", *CREW["m2"])
    # soquete do segundo homem e a mecha acesa do primeiro
    R.part("ramrod", "root", (0, 0, 0), [cyl((-24, 0, 0), (44, 0, 0), 0.8, None, "pole", None, 7), cyl((20, 0, 0), (6, 0, 0), 2.7, 2.7, "canvas", "canvas", 10)])
    R.part("match", "root", (0, 0, 0), [cyl((-9, 0, 0), (24, 0, 0), 0.65, None, "pole", None, 6), cyl((14, 0, 0), (2.6, 0, 1.2), 0.5, 0.4, "rope", "glow", 6)])
    return R


def anims_cannon():
    A = {}
    D, HIT = 7.2, 0.7
    ez = lambda f: max(0, min(1, f)) ** 2 * (3 - 2 * max(0, min(1, f)))
    ramp = lambda t, a, b: ez((t - a) / (b - a))
    UP = -5
    worst = [0]

    def hold(p, name, c, yaw, pitch):
        """uma vara nas mãos: c = o meio dela no mundo"""
        T = rot(0, pitch, yaw)
        p[name] = (0, pitch, yaw, c[0], c[1], c[2])
        return lambda x: tuple(np.array(c) + T @ np.array([x, 0, 0]))

    def pose(t, near=None, push=0.0):
        p = {"barrel": (0, UP, 0)}
        hide = []
        # o primeiro homem: atrás, com a mecha; encosta no ouvido da peça, protege o rosto, depois traz a pólvora
        w = ramp(t, 0.3, 0.62) * (1 - ramp(t, HIT + 0.05, HIT + 0.35))
        x1, y1 = CREW["m1"]
        cm = (x1 + 14 + 6 * w, y1 - 7 - 8 * w, 33 + 2 * w)
        at = hold(p, "match", cm, -58 + 6 * w, 14 - 10 * w)
        worst[0] = max(worst[0], stand(p, "m1", (x1, y1), (0, 5 + 7 * w, -52), (3 * w, -3 * w, 0), None, at(-6), near, 4 * w))
        # o segundo: com o soquete ao lado da boca; entra depois do tiro, soca três vezes e sai
        go = ramp(t, HIT + 0.9, HIT + 1.7) * (1 - ramp(t, 5.7, 6.5))
        soc = 0
        if HIT + 1.7 <= t <= 5.6:
            soc = 0.5 - 0.5 * math.cos((t - HIT - 1.7) / (5.6 - HIT - 1.7) * 3 * 2 * PI)
        mx, mz = PIV[0] + 40, PIV[2] + 40 * math.sin(math.radians(-UP))
        x2, y2 = CREW["m2"]
        c = np.array([x2 + 4, y2 + 7, 33.0]) * (1 - go) + np.array([mx + 27 - 24 * soc, 0.0, mz + 1]) * go
        yaw = 90 + (180 - 90) * go
        pitch = 62 * (1 - go) + (UP * -1) * go
        at2 = hold(p, "ramrod", c, yaw, pitch)
        off = np.array([41 * go - 19 * soc * go, 13.5 * go, 0])
        L, R_ = (at2(-1), at2(-12)) if go > 0.5 else (at2(4), at2(-8))
        worst[0] = max(worst[0], stand(p, "m2", (x2, y2), (0, 6 + 12 * soc * go, 60 + 70 * go), tuple(off), L, R_, near, 5 + 6 * soc * go))
        if t >= HIT:
            q = t - HIT
            back = -15 * math.exp(-q * 0.9) * (1 - math.exp(-q * 26))
            jump = math.exp(-q * 5)
            p["frame"] = (0, -3.6 * jump * abs(math.cos(q * 12)), 0, back, 0, 1.2 * jump)
            p["barrel"] = (0, UP - 4 * jump, 0)
            for n in ("wFL", "wFR"):
                p[n] = (0, back * 3.8, 0)
        return p, hide
    r0, _ = pose(0)
    b = mg(r0, {"m1": tuple(np.array(r0["m1"]) + np.array([0, 1.5, 4, 0, 0, 0])), "m2": tuple(np.array(r0["m2"]) + np.array([0, 1.5, -5, 0, 0, 0]))})
    A["idle"] = anim([K(0, r0), K(0.5, b), K(1, r0)], 10, 3.8)
    ks = []
    for k in range(9):
        # os dois empurram pelas rodas; a conteira vai erguida
        t = k / 8
        a = math.sin(t * 2 * PI)
        p = {"barrel": (0, UP + 3, 0), "frame": (0, 4, 0, 0, 0, 2 + abs(a) * 0.4), "wFL": (0, t * 90, 0), "wFR": (0, t * 90, 0)}
        for s, n in ((1, "m1"), (-1, "m2")):
            hx, hy = -20, s * 18
            stand(p, n, CREW[n], (0, 26, -s * 6), (-34 - CREW[n][0], s * 22 - CREW[n][1], 0), (hx, hy + 3, 30), (hx, hy - 3, 31), None, 0, 2)
            p[n + "la"], p[n + "lb"] = (0, -26 - s * a * 27, 0), (0, -26 + s * a * 27, 0)
        ks.append(K(t, p, 0))
    A["walk"] = anim(ks, 12, 1.1, True, None, ["ramrod", "match"])
    ks, near = [], {}
    for k in range(61):
        t = k / 60 * D
        p, h = pose(t, near)
        ks.append(K(t / D, p, 0))
    ks.insert(6, K((HIT + 0.02) / D, pose(HIT + 0.02, near)[0], 0))
    ks.insert(7, K((HIT + 0.06) / D, pose(HIT + 0.06, near)[0], 0))
    ks.sort(key=lambda k: k["t"])
    A["attack"] = anim(ks, 46, D, False, HIT / D)
    if worst[0] > 1.5:
        print("canhão: falta %.1f de braço" % worst[0])
    l = mg(r0)
    A["dead"] = anim([K(0, l), K(0.6, mg(l, {"root": (0, 0, 0, 0, 0, -3), "frame": (13, -4, 6, 0, 0, -4), "wFL": (72, 0, 0, 4, 12, -12), "barrel": (0, 12, 0), "m1": (0, -86, 0, -10, 8, -20), "m2": (0, 86, 0, 0, -10, -20)}), 2),
                      K(1, mg(l, {"root": (0, 0, 0, 0, 0, -3), "frame": (14, -4, 6, 0, 0, -5), "wFL": (82, 0, 0, 4, 14, -13), "barrel": (0, 15, 0), "m1": (0, -88, 0, -12, 8, -20), "m2": (0, 88, 0, 0, -10, -20)}))], 10, 1.0, False, None, ["ramrod", "match"])
    return A


# ------------------------------------------------------------------ bichos de quatro patas

def beast(name, o):
    """o: medidas. Corpo em três volumes, pescoço, cabeça com focinho, orelhas, cauda e patas de duas juntas"""
    R = Rig(name)
    F, D = o["fur"], o.get("fur2", o["fur"])
    h, L, w = o["h"], o["L"], o["w"]
    R.part("root", None, (0, 0, 0))
    B = [ball((0, 0, 0), (L * 0.62, w, w * 1.08), F, (14, 9)), ball((L * 0.42, 0, o.get("chest", 0.6)), (L * 0.34, w * 1.02, w * 1.24), F, (12, 8)),
         ball((-L * 0.46, 0, o.get("rump", 0.2)), (L * 0.3, w * 0.96, w * 1.06), F, (12, 8)), ball((L * 0.1, 0, -w * 0.42), (L * 0.55, w * 0.72, w * 0.72), D, (12, 6))]
    if o.get("hump"):
        B.append(ball((L * 0.32, 0, w * 0.75), (L * 0.3, w * 0.7, w * 0.62), F, (10, 6)))
    if o.get("mane"):
        # pelo do lombo e do pescoço, mais escuro, em tufos deitados para trás
        for k in range(6):
            x = L * (0.44 - k * 0.17)
            B.append(cyl((x, 0, w * (0.98 - abs(k - 2) * 0.05)), (-L * 0.24, 0, w * 0.14), w * 0.42, 0.15, F, None, 7))
    R.part("body", "root", (0, 0, h), B)
    nx, nz = o["neck"]
    N = [cyl((-1.5, 0, -1), (nx + 1.5, 0, nz + 1), o["nr"][0], o["nr"][1], F, None, 11)]
    if o.get("mane"):
        N += [ball((0.5, 0, 0.5), (o["nr"][0] * 1.0, o["nr"][0] * 1.16, o["nr"][0] * 1.2), F, (12, 7)), ball((1.0, 0, -o["nr"][0] * 0.5), (o["nr"][0] * 0.9, o["nr"][0] * 0.85, o["nr"][0] * 0.9), D, (10, 6))]
    R.part("neck", "body", (L * 0.62, 0, o.get("neckZ", w * 0.55)), N)
    s = o["head"]
    sl, sr = o["snout"]
    H = [ball((s * 0.1, 0, 0), (s * 1.12, s * 0.92, s * 0.95), F, (12, 8)),
         cyl((s * 0.6, 0, -s * 0.12), (sl, 0, -sl * 0.16), sr * 1.25, sr * 0.82, o.get("snoutF", F), None, 10), ball((s * 0.6 + sl, 0, -s * 0.12 - sl * 0.16), (sr * 0.8, sr * 0.82, sr * 0.76), o.get("snoutF", F), (9, 6)),
         ball((s * 0.6 + sl + sr * 0.62, 0, -s * 0.02 - sl * 0.14), (sr * 0.42, sr * 0.5, sr * 0.4), "coal", (8, 5))]
    for e in (1, -1):
        # olho com brilho e orelha com a parte de dentro
        H += [ball((s * 0.86, e * s * 0.5, s * 0.3), s * 0.17, "coal", (8, 5)), ball((s * 0.97, e * s * 0.55, s * 0.37), s * 0.055, "steel", (5, 4))]
        ex, ez, er = o["ear"]
        if o.get("round"):
            H += [ball((-s * 0.12, e * s * 0.72, s * 0.86), (er * 0.55, er, er), F, (9, 6)), ball((s * 0.02, e * s * 0.72, s * 0.86), (er * 0.5, er * 0.62, er * 0.62), D, (8, 5))]
        else:
            H += [cyl((-s * 0.18, e * s * 0.55, s * 0.6), (ex, e * er * 0.55, ez), er, 0.12, F, None, 7), cyl((-s * 0.02, e * s * 0.56, s * 0.66), (ex, e * er * 0.5, ez * 0.8), er * 0.55, 0.08, D, None, 6)]
    H += o.get("extra", [])
    R.part("head", "neck", (nx, 0, nz), H)
    # mandíbula com dentes: abre na mordida
    J = [cyl((0, 0, 0), (sl * 0.95, 0, -sl * 0.1), sr * 0.78, sr * 0.52, D, None, 9), ball((sl * 0.95, 0, -sl * 0.1), sr * 0.52, D, (8, 5))]
    if o.get("fang"):
        for e in (1, -1):
            J += [cyl((sl * 0.86, e * sr * 0.32, 0.1), (0.15, 0, o["fang"]), 0.2, 0.03, "canvas", None, 5)]
    R.part("jaw", "head", (s * 0.55, 0, -s * 0.12 - sr * 0.72), J)
    R.part("tail", "body", (-L * 0.72, 0, o.get("tailZ", w * 0.4)), o["tail"])
    t, k = o["leg"]
    for n, x, y in (("FL", L * 0.44, w * 0.62), ("FR", L * 0.44, -w * 0.62), ("BL", -L * 0.5, w * 0.6), ("BR", -L * 0.5, -w * 0.6)):
        back = n[0] == "B"
        up = h * 0.52
        lo = h + o.get("drop", 0) - up
        R.part("h" + n, "body", (x, y, -w * 0.1), [ball((0, 0, 0), (t * (1.75 if back else 1.45), t * 1.05, t * (2.1 if back else 1.9)), F, (9, 6)), cyl((0, 0, 0), (0, 0, -up + w * 0.1), t * 1.12, k * 1.12, F, None, 9)])
        R.part("k" + n, "h" + n, (0, 0, -up + w * 0.1), [ball((0, 0, 0), k * 1.14, F, (7, 5)), cyl((0, 0, 0), (0, 0, -lo + k), k * 1.08, k * 0.82, o.get("sock", F), None, 8)] + o["foot"](k, lo))
    return R


def PAW(tile="coal", s=1.0):
    def f(k, lo):
        P = [ball((k * 0.55, 0, -lo + k * 0.62), (k * 1.55 * s, k * 1.12 * s, k * 0.66), "fur_w" if tile == "wolf" else "fur_b", (9, 5))]
        for e in (-1, 0, 1):
            P.append(cyl((k * 1.75 * s, e * k * 0.55, -lo + k * 0.5), (k * 0.65 * s, 0, -k * 0.32), k * 0.17 * s, 0.03, "coal", None, 5))
        return P
    return f


def HOOF(k, lo):
    return [cyl((0.1, 0, -lo + 2.0), (0.35, 0, -2.0), k * 0.86, k * 1.12, "coal", "coal", 8)]


def wolf():
    return beast("wolf", {"fur": "fur_w", "fur2": "fur_wl", "snoutF": "fur_wl", "h": 23, "L": 15, "w": 5.4, "chest": 0.4, "mane": True, "neck": (6.5, 6.2), "nr": (4.7, 3.6), "neckZ": 2.4, "head": 4.0, "snout": (6.0, 1.75), "ear": (-0.8, 4.0, 1.35),
                          "fang": 1.2, "tail": [cyl((0, 0, 0), (-5, 0, -6), 1.5, 2.5, "fur_w", None, 9), cyl((-5, 0, -6), (-2.6, 0, -8), 2.5, 0.5, "fur_w", None, 9)], "leg": (2.3, 1.45), "sock": "fur_wl", "foot": PAW("wolf")})


def bear():
    return beast("bear", {"fur": "fur_b", "fur2": "fur_b", "snoutF": "fur_bl", "h": 31, "L": 23, "w": 11.4, "chest": 0.8, "rump": 0.6, "hump": True, "neck": (9, 3.2), "nr": (8.8, 6.6), "neckZ": 4.4, "head": 6.6, "snout": (6.6, 2.7), "ear": (0, 0, 2.2),
                          "round": True, "fang": 1.5, "tail": [ball((-1.2, 0, 0), (2.2, 1.9, 1.9), "fur_b", (8, 5))], "leg": (4.9, 3.5), "foot": PAW("bear", 1.12)})


def deer():
    # galhada: duas hastes curvas com pontas
    H = []
    for e in (1, -1):
        pts = [(-1.0, e * 1.2, 3.0), (-3.2, e * 3.6, 7.5), (-3.4, e * 6.0, 12.5), (-1.2, e * 6.6, 17.0)]
        for k in range(3):
            H.append(beam(pts[k], pts[k + 1], 0.95 - k * 0.18, 0.95 - k * 0.18, "canvas"))
        for a, b in ((pts[0], (3.0, 1.6, 3.4)), (pts[1], (3.6, 0.8, 3.6)), (pts[2], (3.6, 0.4, 3.0))):
            H.append(cyl(a, (b[0], e * b[1], b[2]), 0.45, 0.08, "canvas", None, 6))
    return beast("deer", {"fur": "fur_d", "fur2": "fur_dl", "h": 30, "L": 15.5, "w": 5.6, "neck": (7.0, 13.5), "nr": (4.2, 2.6), "neckZ": 2.6, "head": 3.1, "snout": (4.8, 1.5), "ear": (-1.6, 2.6, 1.1), "extra": H,
                          "tail": [cyl((0, 0, 0), (-1.6, 0, -4.6), 1.4, 0.5, "fur_dl", None, 8)], "leg": (2.1, 1.15), "foot": HOOF})


def anims_beast(name):
    big, tame = name == "bear", name == "deer"
    A = {}
    neck = {"wolf": (0, 8, 0), "bear": (0, 14, 0), "deer": (0, -4, 0)}[name]
    B = {"hBL": (0, 10, 0), "kBL": (0, -16, 0), "hBR": (0, 10, 0), "kBR": (0, -16, 0), "hFL": (0, -3, 0), "kFL": (0, 5, 0), "hFR": (0, -3, 0), "kFR": (0, 5, 0), "neck": neck, "head": (0, -neck[1] * 0.7 + 4, 0), "tail": (0, 6, 0)}
    b1 = mg(B, {"body": (0, 0, 0, 0, 0, 0.35), "head": (0, B["head"][1] - 3, 9), "tail": (0, 10, 12)})
    b2 = mg(B, {"body": (0.8, 0, 0, 0, 0.3, -0.15), "head": (0, B["head"][1] + 2, -8), "tail": (0, 6, -12), "jaw": (0, 7, 0)})
    A["idle"] = anim([K(0, B), K(0.25, b1), K(0.5, B), K(0.75, b2), K(1, B)], 14, 3.6 if big else 3.0)
    # passo: trote cruzado para o lobo e o cervo, andar pesado para o urso
    amp = 24 if big else 34
    ks = []
    for k in range(9):
        t = k / 8
        p = dict(B)
        for n, ph in (("FL", 0.0), ("BR", 0.06 if not big else 0.25), ("FR", 0.5), ("BL", 0.56 if not big else 0.75)):
            a, c = math.sin((t + ph) * 2 * PI), math.cos((t + ph) * 2 * PI)
            back = n[0] == "B"
            p["h" + n] = (0, -a * amp + (8 if back else 0), 0)
            p["k" + n] = (0, (-max(0, c) * 52 - 12) if back else (max(0, c) * 58 + 4), 0)
        s2 = math.sin(t * 4 * PI)
        p["body"] = (math.sin(t * 2 * PI) * (3 if big else 1.2), s2 * 1.6, 0, 0, 0, s2 * (0.5 if big else 0.9))
        p["neck"] = (0, neck[1] + (6 if not tame else 2) + s2 * 3, 0)
        p["head"] = (0, B["head"][1] - 3 - s2 * 2, 0)
        p["tail"] = (0, 26 + s2 * 6, math.sin(t * 2 * PI) * 10)
        ks.append(K(t, p, 0))
    A["walk"] = anim(ks, 12, 0.95 if big else 0.6)
    if big:
        # ergue-se nas patas de trás e desce as duas da frente
        up = mg(B, {"body": (0, -46, 0, -9, 0, 9), "neck": (0, 30, 0), "head": (0, 14, 0), "jaw": (0, 26, 0), "hFL": (10, -58, 0), "kFL": (0, 40, 0), "hFR": (-10, -70, 0), "kFR": (0, 34, 0), "hBL": (0, 48, 0), "kBL": (0, -8, 0), "hBR": (0, 48, 0), "kBR": (0, -8, 0)})
        dn = mg(B, {"body": (0, 9, 0, 9, 0, -3), "neck": (0, 24, 0), "head": (0, -20, 0), "jaw": (0, 30, 0), "hFL": (4, -34, 0), "kFL": (0, 14, 0), "hFR": (-4, -30, 0), "kFR": (0, 12, 0), "hBL": (0, 0, 0), "kBL": (0, -14, 0), "hBR": (0, 2, 0), "kBR": (0, -16, 0)})
        A["attack"] = anim([K(0, B), K(0.2, up), K(0.3, up), K(0.42, dn, 2), K(0.56, dn), K(1, B)], 20, 1.45, False, 0.42)
    elif tame:
        A["attack"] = anim([K(0, B), K(0.5, mg(B, {"neck": (0, 60, 0)})), K(1, B)], 12, 1.2, False, 0.5)
    else:
        # agacha, salta com a boca aberta, sacode
        cr = mg(B, {"body": (0, -5, 0, -5, 0, -4.5), "neck": (0, 24, 0), "head": (0, -20, 0), "jaw": (0, 12, 0), "hFL": (0, -26, 0), "kFL": (0, 46, 0), "hFR": (0, -26, 0), "kFR": (0, 46, 0), "hBL": (0, -22, 0), "kBL": (0, 26, 0), "hBR": (0, -22, 0), "kBR": (0, 26, 0), "tail": (0, 40, 0)})
        bt = mg(B, {"body": (0, -10, 0, 9, 0, 3), "neck": (0, 6, 0), "head": (0, 4, 0), "jaw": (0, 34, 0), "hFL": (0, -52, 0), "kFL": (0, 34, 0), "hFR": (0, -44, 0), "kFR": (0, 30, 0), "hBL": (0, 36, 0), "kBL": (0, -10, 0), "hBR": (0, 32, 0), "kBR": (0, -10, 0), "tail": (0, 50, 0)})
        sh = mg(B, {"body": (0, 2, 0, 5, 0, -1), "neck": (0, 22, 22), "head": (18, -6, 10), "jaw": (0, 2, 0)})
        A["attack"] = anim([K(0, B), K(0.18, cr), K(0.35, bt, 2), K(0.45, mg(bt, {"jaw": (0, 0, 0)})), K(0.6, sh), K(0.72, mg(sh, {"neck": (0, 22, -20), "head": (-18, -6, -10)})), K(1, B)], 18, 0.95, False, 0.38)
    if tame:
        z = mg(B, {"neck": (0, 92, 0), "head": (0, -34, 0), "body": (0, 3, 0)})
        A["fid1"] = anim([K(0, B), K(0.2, z), K(0.36, mg(z, {"head": (0, -28, 8)})), K(0.52, z), K(0.66, mg(z, {"head": (0, -28, -8)})), K(0.8, z), K(1, B)], 22, 5.0, False)
        A["fid2"] = anim([K(0, B), K(0.12, mg(B, {"neck": (0, -16, 0), "head": (0, 0, 40), "tail": (0, 40, 0)})), K(0.5, mg(B, {"neck": (0, -16, 0), "head": (0, 0, 40)})), K(0.62, mg(B, {"neck": (0, -16, 0), "head": (0, 0, -40)})), K(0.88, mg(B, {"neck": (0, -16, 0), "head": (0, 0, -40)})), K(1, B)], 18, 3.2, False)
    else:
        sn = mg(B, {"neck": (0, neck[1] + 40, 0), "head": (0, -18, 0), "body": (0, 3, 0)})
        A["fid1"] = anim([K(0, B), K(0.22, sn), K(0.4, mg(sn, {"head": (0, -14, 16)})), K(0.6, mg(sn, {"head": (0, -14, -16)})), K(0.8, sn), K(1, B)], 20, 3.6, False)
        # o lobo uiva; o urso se levanta para olhar
        if big:
            up = mg(B, {"body": (0, -58, 0, -12, 0, 13), "neck": (0, 40, 0), "head": (0, 16, 0), "hFL": (8, 10, 0), "kFL": (0, 30, 0), "hFR": (-8, 10, 0), "kFR": (0, 30, 0), "hBL": (0, 60, 0), "kBL": (0, -8, 0), "hBR": (0, 60, 0), "kBR": (0, -8, 0)})
            A["fid2"] = anim([K(0, B), K(0.25, up), K(0.45, mg(up, {"head": (0, 16, 28)})), K(0.65, mg(up, {"head": (0, 16, -28)})), K(0.78, up), K(1, B)], 22, 4.4, False)
        else:
            hw = mg(B, {"neck": (0, -44, 0), "head": (0, -34, 0), "jaw": (0, 16, 0), "body": (0, -4, 0), "tail": (0, 14, 0)})
            A["fid2"] = anim([K(0, B), K(0.2, hw), K(0.5, mg(hw, {"head": (0, -38, 5), "jaw": (0, 20, 0)})), K(0.76, hw), K(1, B)], 20, 3.4, False)
    d1 = mg(B, {"body": (30, 4, 0, 0, 0, -9), "neck": (0, 30, 0), "hFL": (0, -40, 0), "kFL": (0, 80, 0), "hFR": (0, -30, 0), "kFR": (0, 70, 0), "hBL": (0, -20, 0), "kBL": (0, 20, 0)})
    h = {"wolf": 23, "bear": 31, "deer": 30}[name]
    w = {"wolf": 5.4, "bear": 11.4, "deer": 5.6}[name]
    d2 = mg(B, {"body": (88, 0, 0, 0, 0, -h + w * 0.92), "neck": (0, 10, -12), "head": (0, 6, -8), "jaw": (0, 10, 0), "hFL": (0, -34, 0), "kFL": (0, 24, 0), "hFR": (0, -16, 0), "kFR": (0, 16, 0), "hBL": (0, 26, 0), "kBL": (0, -30, 0), "hBR": (0, 8, 0), "kBR": (0, -20, 0), "tail": (0, 20, 30)})
    A["dead"] = anim([K(0, B), K(0.4, d1), K(0.85, d2, 2), K(1, d2)], 14, 0.95, False)
    return A


def make():
    return ({"doctor": doctor(), "musketeer": musketeer(), "cannon": cannon(), "wolf": wolf(), "bear": bear(), "deer": deer()},
            {"doctor": anims_doctor(), "musketeer": anims_musketeer(), "cannon": anims_cannon(), "wolf": anims_beast("wolf"), "bear": anims_beast("bear"), "deer": anims_beast("deer")})


STRIDE = {"cannon": 0.7, "wolf": 1.15, "bear": 1.35, "deer": 1.3}
