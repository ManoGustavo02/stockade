# Unidades do Stockade: esqueleto (peças com pivô), armas e animações por poses-chave.
# Frente = +X, esquerda = +Y, unidades do mundo. Cada pose diz só o que muda; o jogo interpola.
#   rotação (rx, ry, rz) em graus. Braço pendurado: ry negativo leva para a frente.
#   Cotovelo dobra com ry negativo no antebraço; joelho dobra com ry positivo na canela.
import math, random
import numpy as np
from obras import box, hexa, cyl, ball, quad, beam, wheel, moved, log, rocks, emblema, ARROW

PI = math.pi


class Rig:
    def __init__(self, name):
        self.name, self.parts, self.idx = name, [], {}

    def part(self, name, parent, piv, g=()):
        self.parts.append({"n": name, "par": self.idx[parent] if parent else 0, "piv": list(piv), "g": list(g)})
        self.idx[name] = len(self.parts)
        return self


def ecyl(c, a, r0, r1, e, side, cap=None, n=10, tint=False):
    """cilindro achatado: e = (largura em y, fundura em x)"""
    d = cyl(c, a, r0, r1, side, cap, n, tint)
    d["e"] = list(e)
    return d


# ------------------------------------------------------------------ gente

def mask(tile, r, w, zt, zb, a=78, n=(10, 7), c=(0, 0, 4.6)):
    return {"t": "mask", "c": list(c), "r": list(r), "tile": tile, "w": w, "zt": zt, "zb": zb, "a": a, "n": list(n)}


def head(beard=False, hair="hair", ears=True):
    """crânio oval; o rosto é pintado sobre a própria curva. Nariz, orelhas, cabelo e barba têm volume."""
    R = (3.95, 3.75, 4.85)
    P = [ball((0, 0, 4.6), R, "skin", (14, 9)), cyl((0, 0, -1.8), (0, 0, 3.4), 2.0, 1.9, "skin", None, 9)]
    P.append(mask("face", [v + 0.05 for v in R], 4, 4, -4))
    # nariz: ponte fina que abre na ponta
    P.append(hexa([(4.08, 0.2, 5.5), (4.08, -0.2, 5.5), (3.6, -0.3, 5.6), (3.6, 0.3, 5.6)], [(4.62, 0.4, 4.0), (4.62, -0.4, 4.0), (3.7, -0.6, 3.6), (3.7, 0.6, 3.6)], "skin"))
    P.append(ball((4.2, 0, 3.95), (0.55, 0.62, 0.5), "skin", (7, 5)))
    if ears:
        for s in (1, -1):
            P.append(ball((-0.2, s * 3.75, 4.6), (0.85, 0.42, 1.25), "skin", (6, 5)))
    if hair == "under":
        P.append(ball((-1.25, 0, 4.3), (3.5, 3.95, 4.5), "hair", (14, 6), lo=0.36, hi=0.76))
    elif hair:
        # calota que desce mais atrás do que na testa
        P.append(ball((-0.55, 0, 5.1), (4.15, 4.1, 4.9), hair, (14, 6), lo=0, hi=0.36))
        P.append(ball((-1.35, 0, 4.7), (3.5, 4.05, 4.7), hair, (14, 6), lo=0.2, hi=0.74))
    if beard:
        P.append(mask("beard", [v + f for v, f in zip(R, (0.45, 0.3, 0.5))], 4.1, 4, -5.2, 84, (12, 8)))
    return P


def arm(sleeve, cuff, glove="skin"):
    up = [ball((0, 0, 0), (2.6, 2.7, 2.6), sleeve, (12, 7)), cyl((0, 0, 0), (0, 0, -8.5), 2.3, 1.75, sleeve, None, 10)]
    # cotovelo fechado, antebraço que afina no punho, mão com dedos e polegar
    lo = [ball((0, 0, 0), 1.85, cuff, (9, 6)), cyl((0, 0, 0), (0, 0, -7.6), 1.85, 1.3, cuff, None, 10)]
    if glove != "skin":
        lo.append(cyl((0, 0, -5.2), (0, 0, -2), 1.95, 1.45, glove, None, 10))
    lo += [ball((0, 0, -8.6), (1.25, 0.95, 1.55), glove, (8, 6)), ball((0.15, 0, -10), (1.0, 0.85, 1.0), glove, (7, 5)), ball((1.05, 0, -8.3), (0.6, 0.5, 0.95), glove, (6, 4))]
    return up, lo


def leg(th, sh, boot="boot"):
    up = [cyl((0, 0, 1), (0, 0, -13.6), 2.95, 2.1, th, None, 10)]
    lo = [ball((0, 0, 0), 2.15, th, (9, 6)), cyl((0, 0, 0), (0, 0, -2.4), 2.2, 2.3, th, None, 10), cyl((0, 0, -2), (0, 0, -3), 2.05, 2.1, sh, None, 10),
          # cano da bota com a dobra em cima, peito do pé e bico redondo
          cyl((0, 0, -4.6), (0, 0, -1), 2.45, 2.4, boot, None, 10), cyl((0, 0, -5.4), (0, 0, -5.6), 2.2, 1.75, boot, None, 10),
          hexa([(1.5, 1.35, -9.3), (1.5, -1.35, -9.3), (-1.9, -1.5, -9.3), (-1.9, 1.5, -9.3)], [(3.6, 1.75, -12.4), (3.6, -1.75, -12.4), (-2.1, -1.65, -12.4), (-2.1, 1.65, -12.4)], boot),
          ball((3.3, 0, -11.55), (1.9, 1.72, 0.95), boot, (9, 5))]
    return up, lo


E = (1.28, 0.84)


def body(R, o, seated=False):
    """monta o corpo. o: roupas. Pivô do tronco no quadril."""
    root = "root"
    if not seated:
        R.part("root", None, (0, 0, 0))
    hip = o.get("hip", (0, 0, 25))
    sk = o.get("skirt", o["torso"])
    tt = o.get("torsoTint", False)
    # quadril, cintura, peito e a queda dos ombros até o pescoço
    g = [ecyl((0, 0, 0), (0, 0, 7), 4.55, 4.5, E, o["torso"], None, 16, tt), ecyl((0, 0, 7), (0, 0, 8), 4.5, 5.35, E, o["torso"], None, 16, tt),
         ecyl((0, 0, 15), (0, 0, 1.8), 5.35, 4.6, E, o["torso"], None, 16, tt), ecyl((0, 0, 16.8), (0, 0, 1.6), 4.6, 2.2, E, o["torso"], None, 16, tt),
         ecyl((0, 0, -0.4), (0, 0, 1.9), 4.78, 4.74, E, o.get("belt", "leather"), None, 16),
         box(3.75, -1.1, -0.2, 4.3, 1.1, 1.5, "rust"), box(3.9, -0.65, 0.2, 4.42, 0.65, 1.1, "leather")]
    g.append(ecyl((0, 0, 0.6), (0, 0, -o.get("skirtL", 8)), 4.6, 6.2, E, sk, None, 12, o.get("skirtTint", False)))
    g += o.get("chest", [])
    R.part("torso", o.get("parent", root), hip, g)
    R.part("head", "torso", (0, 0, 18), o["head"])
    for s, n in ((1, "L"), (-1, "R")):
        up, lo = arm(o["sleeve"], o.get("cuff", o["sleeve"]), o.get("glove", "skin"))
        R.part("arm" + n, "torso", (0, s * 7.4, 14.8), up + o.get("shoulder", []))
        R.part("fore" + n, "arm" + n, (0, 0, -8.5), lo)
    if not seated:
        for s, n in ((1, "L"), (-1, "R")):
            up, lo = leg(o["legs"], o.get("shins", o["legs"]), o.get("boot", "boot"))
            R.part("leg" + n, "root", (0, s * 2.9, 25), up)
            R.part("shin" + n, "leg" + n, (0, 0, -12.6), lo)


HAND = (0, 0, -9)


def straw_hat():
    """chapéu de palha assentado: aba que cai um pouco, copa redonda e fita"""
    return [cyl((0, 0, 6.75), (0, 0, 1.25), 8.7, 4.55, "straw", "straw", 18), cyl((0, 0, 6.6), (0, 0, 0.2), 8.75, 8.75, "straw", "straw", 18),
            cyl((0, 0, 7.9), (0, 0, 2.5), 4.5, 4.05, "straw", None, 16), ball((0, 0, 10.4), (4.05, 4.05, 1.5), "straw", (16, 5), lo=0, hi=0.5),
            cyl((0, 0, 7.8), (0, 0, 1.3), 4.62, 4.42, "leather", None, 16)]


def peasant():
    R = Rig("peasant")
    body(R, {"torso": "wool", "sleeve": "wool_l", "cuff": "wool_l", "legs": "trouser", "shins": "canvas", "skirtL": 8,
             "head": head(False, "under") + straw_hat(),
             # lenço amarrado no pescoço com a cor do reino, bolsa no cinto
             "chest": [ecyl((0, 0, 16.5), (0, 0, 2.2), 5.0, 2.75, (1.27, 0.95), "cloth", None, 14, True),
                       quad((4.35, -3, 17.1), (4.35, 3, 17.1), (5.05, 0.3, 12.2), (5.05, -0.3, 12.2), "cloth", True, (1, 0, 0.35)),
                       ball((1.4, 5.9, -1.6), (1.7, 1.1, 1.9), "leather", (8, 5)), ball((1.4, 6.1, -0.9), (1.8, 1.2, 1), "leather", (8, 4), lo=0, hi=0.6)]})
    h = HAND
    R.part("axe", "foreR", h, AXE())
    R.part("pick", "foreR", h, [cyl((-4, 0, 0), (21, 0, 0), 0.8, None, "pole", None, 6), cyl((16, 0, 0), (-3.4, 0, -9.5), 1.2, 0.2, "iron", None, 6),
                                cyl((16, 0, 0), (-3.4, 0, 8.5), 1.2, 0.4, "iron", None, 6), box(14.8, -1.2, -1.4, 17.2, 1.2, 1.4, "iron")])
    R.part("hammer", "foreR", h, [cyl((-3.4, 0, 0), (15.6, 0, 0), 0.85, 0.7, "pole", None, 8), cyl((10.6, 0, -3.5), (0, 0, 2.2), 1.75, None, "iron", "steel", 10), cyl((10.6, 0, -1.4), (0, 0, 2.8), 1.35, None, "iron", None, 8),
                                  cyl((10.6, 0, 1.3), (0, 0, 2.2), 1.75, None, "iron", "steel", 10), cyl((-3.6, 0, 0), (3.4, 0, 0), 0.98, None, "leather", None, 8)])
    R.part("sickle", "foreR", h, [cyl((-3, 0, 0), (9, 0, 0.1), 0.95, 0.8, "pole", None, 8), ball((-3, 0, 0), 1.1, "pole", (8, 5))] + SICKLE())
    # cesto no chão, na frente de quem colhe frutas
    R.part("basket", "root", (10.5, 0, 0), [cyl((0, 0, 0), (0, 0, 7), 4.6, 5.8, "wicker", "leafbed", 16), cyl((0, 0, 6.3), (0, 0, 1.2), 6.15, 6.2, "rope", "leafbed", 16)] +
           [ball((math.cos(k * 1.05) * 3.1 * (k > 0), math.sin(k * 1.05) * 3.1 * (k > 0), 7.4), 1.7, "fruit", (9, 6)) for k in range(7)])
    # lenha no ombro direito, no sentido de quem anda: quatro toras amarradas com corda, a mão por cima
    R.part("bwood", "torso", (1.5, -7.6, 18.2), LENHA())
    # feixe de trigo no ombro: hastes amarradas no meio, espigas para trás
    R.part("bwheat", "torso", (2.5, -5.5, 19.5), FEIXE())
    R.part("bstone", "torso", (8.2, 0, 6), [ball((0, 0, 0), (5, 6, 4.6), "rock", (8, 5), 3, 0.16, True)])
    R.part("biron", "torso", (8, 0, 5), [cyl((0, 0, -4), (0, 0, 6), 5, 5.8, "wicker", "ore", 14), cyl((0, 0, 1.2), (0, 0, 1.1), 6.15, 6.2, "rope", "ore", 14), ball((1, 1, 3), 2.8, "rust", (6, 4), 5, 0.2, True), ball((-1.5, -2, 2.8), 2.6, "rust", (6, 4), 8, 0.2, True)])
    R.part("bfood", "torso", (8, 0, 5), [cyl((0, 0, -4), (0, 0, 6), 5, 5.8, "wicker", "leafbed", 14), cyl((0, 0, 1.2), (0, 0, 1.1), 6.15, 6.2, "rope", "leafbed", 14)] +
           [ball((math.cos(k * 1.25) * 3 * (k > 0), math.sin(k * 1.25) * 3 * (k > 0), 2.8), 1.9, "fruit", (10, 6)) for k in range(6)])
    return R


def LENHA():
    P = []
    for k, (y, z, r, x0, x1) in enumerate(((-1.9, 1.7, 2.1, -15, 14), (2.0, 1.9, 2.0, -13.5, 15), (0.1, 5.1, 2.2, -14, 13.5), (-3.4, 4.9, 1.6, -11, 12))):
        P.append(cyl((x0, y, z), (x1 - x0, 0.6 * (1 if k % 2 else -1), 0.5 * (1 if k < 2 else -1)), r, r * 0.92, "bark", "logend", 9))
        # um toco de galho em cada tora, para não parecer cano
        P.append(cyl((x0 + 7 + k * 4, y, z), (1.6, 1.2 * (1 if y > 0 else -1), 2.4), 0.6, 0.35, "bark", "logend", 5))
    for x in (-8, 8):
        for (a, b) in (((-4.4, 0.2), (3.9, 0.0)), ((3.9, 0.0), (4.1, 3.4)), ((4.1, 3.4), (0.3, 7.5)), ((0.3, 7.5), (-4.9, 6.2)), ((-4.9, 6.2), (-4.4, 0.2))):
            P.append(beam((x, a[0], a[1]), (x, b[0], b[1]), 0.7, 0.7, "rope"))
    return P


def FEIXE():
    """trigo colhido: um maço apertado pela corda que abre nas duas pontas"""
    r = random.Random(17)
    P = [cyl((-3, 0, 0), (6, 0, 0), 2.5, 2.5, "straw", "straw", 9), cyl((-1, 0, 0), (2, 0, 0), 2.8, 2.8, "rope", "rope", 9),
         cyl((3, 0, 0), (8, 0, 0), 2.5, 4.2, "straw", "hay", 9), cyl((-3, 0, 0), (-9, 0, 0), 2.5, 4.6, "straw", "hay", 9)]
    for k in range(13):
        a, q = k * 2.4, 1.2 + 3.2 * math.sqrt(r.random())
        y, z = math.cos(a) * q, math.sin(a) * q
        P.append(cyl((-11, y * 0.9, z * 0.9), (-4.6 - r.random() * 2, y * 0.35, z * 0.35 - 0.6), 0.85, 0.35, "straw", None, 5))
    return P


def AXE():
    """machado de lenhador: olho de ferro no cabo e lâmina que abre em meia-lua com fio de aço"""
    P = [cyl((-4, 0, 0), (12, 0, 0.5), 0.95, 0.8, "pole", None, 8), cyl((8, 0, 0.5), (11.4, 0, -0.4), 0.8, 0.75, "pole", None, 8), ball((-4, 0, 0), 1.15, "pole", (8, 5)),
         hexa([(17.8, 0.95, 2.3), (17.8, -0.95, 2.3), (14.8, -0.95, 2.3), (14.8, 0.95, 2.3)], [(17.8, 0.85, -1.6), (17.8, -0.85, -1.6), (14.8, -0.85, -1.6), (14.8, 0.85, -1.6)], "iron")]
    n = 5

    def at(k, q):                 # q: 0 no olho, 1 no fio
        t = k / n
        a = (14.9 + 2.8 * t, -1.5)
        b = (11.9 + 8.8 * t, -5.4 - math.sin(t * PI) * 2.3)
        w = q ** 1.3
        return a[0] + (b[0] - a[0]) * w, a[1] + (b[1] - a[1]) * q
    for (q0, q1, y0, y1, tile) in ((0, 0.45, 0.8, 0.5, "iron"), (0.45, 0.8, 0.5, 0.34, "iron"), (0.8, 1, 0.34, 0.05, "steel")):
        for k in range(n):
            (ax, az), (bx, bz), (cx, cz), (dx, dz) = at(k, q0), at(k + 1, q0), at(k, q1), at(k + 1, q1)
            P.append(hexa([(bx, y0, bz), (bx, -y0, bz), (ax, -y0, az), (ax, y0, az)], [(dx, y1, dz), (dx, -y1, dz), (cx, -y1, cz), (cx, y1, cz)], tile))
    return P


def SICKLE():
    """foice: lâmina em meia-lua que afina até a ponta, fio por dentro"""
    P, n = [cyl((5.6, 0, 0.2), (1.6, 0, 0), 0.95, None, "iron", None, 8)], 9

    def at(k):
        t = k / n
        a = -PI / 2 + t * 3.5 - 0.1
        r0, r1 = 6.6, 6.6 - 1.75 * (1 - t) ** 0.7 - 0.04
        c = (7.4, 6.2)
        return (c[0] + math.cos(a) * r0, c[1] + math.sin(a) * r0), (c[0] + math.cos(a) * r1, c[1] + math.sin(a) * r1)
    for k in range(n):
        (a, b), (c, d) = at(k), at(k + 1)
        P.append(hexa([(d[0], 0.06, d[1]), (d[0], -0.06, d[1]), (b[0], -0.06, b[1]), (b[0], 0.06, b[1])], [(c[0], 0.36, c[1]), (c[0], -0.36, c[1]), (a[0], -0.36, a[1]), (a[0], 0.36, a[1])], "steel"))
    return P


def SURCOAT():
    """túnica sem mangas na cor do reino, aberta dos lados e fechada nos ombros"""
    e = (1.31, 0.93)
    return [ecyl((0, 0, 1.2), (0, 0, 13.6), 4.75, 5.55, e, "cloth", None, 16, True), ecyl((0, 0, 14.8), (0, 0, 2.1), 5.55, 4.75, e, "cloth", None, 16, True),
            ecyl((0, 0, 16.9), (0, 0, 1.5), 4.75, 2.6, e, "cloth", None, 16, True)]


def PEITO(z=9.2, s=5.2):
    """a insígnia do reino bordada no peito"""
    m = s / 2
    x = lambda v: 4.62 + v * 0.0504 + 0.3
    return [quad((x(z + m), -m, z + m), (x(z + m), m, z + m), (x(z - m), m, z - m), (x(z - m), -m, z - m), "em1", True)]


def spearman():
    R = Rig("spearman")
    # chapéu de ferro: copa, aba inclinada acima dos olhos, nervuras e jugular
    helm = [ball((0, 0, 6.3), (4.6, 4.5, 4.7), "steel", (16, 5), lo=0, hi=0.5), cyl((0, 0, 5.95), (0, 0, 1.15), 7.3, 4.65, "iron", None, 18),
            beam((4.55, 0, 6.9), (0, 0, 11.05), 0.8, 0.5, "iron"), beam((-4.55, 0, 6.9), (0, 0, 11.05), 0.8, 0.5, "iron"), ball((0, 0, 11), 0.6, "iron", (7, 4))]
    for q in (1, -1):
        helm.append(beam((0.6, q * 4.05, 6.6), (1.5, q * 2.9, 0.4), 0.7, 0.25, "leather"))
    body(R, {"torso": "canvas", "sleeve": "canvas", "cuff": "leather", "glove": "leather", "legs": "trouser", "shins": "trouser", "skirt": "cloth", "skirtTint": True,
             "head": head(True, "under") + helm,
             "chest": SURCOAT() + [cyl((0, 0, 17.4), (0, 0, 1.9), 2.75, 2.5, "canvas", None, 14),
                       quad((5.3, -3.2, 14), (5.3, 3.2, 14), (4.74, 3, 3), (4.74, -3, 3), "tabard", True)] + PEITO()})
    R.part("spear", "foreR", HAND, [cyl((-19, 0, 0), (58, 0, 0), 0.85, 0.75, "pole", None, 6), cyl((37, 0, 0), (3, 0, 0), 1.2, 1, "iron", None, 6),
                                    hexa([(51, 0, 0.1), (51, 0, 0.1), (43, -2.1, 0.5), (43, 2.1, 0.5)], [(51, 0, -0.1), (51, 0, -0.1), (43, -2.1, -0.5), (43, 2.1, -0.5)], "steel"),
                                    hexa([(43, 2.1, 0.5), (43, -2.1, 0.5), (39.5, -0.6, 0.6), (39.5, 0.6, 0.6)], [(43, 2.1, -0.5), (43, -2.1, -0.5), (39.5, -0.6, -0.6), (39.5, 0.6, -0.6)], "steel"),
                                    cyl((-22, 0, 0), (3.4, 0, 0), 0.4, 1, "iron", None, 6)])
    # escudo redondo de tábuas com umbo de ferro
    R.part("shield", "foreL", (0, 2.6, -5), ROUND())
    return R


def ROUND(emblem=True):
    """escudo redondo de tábuas: gomos pintados com a cor do reino e osso, aro de ferro cravejado e, no
    meio, a insígnia numa roda lisa. A face é bojuda: cada volta fica mais para a frente"""
    r, n = 9.8, 24
    P = [cyl((0, -0.4, 0), (0, 1.3, 0), r - 0.2, None, "planks_d", "planks_d", n)]

    def at(k, q, y):
        t = k / n * 2 * PI
        return (math.cos(t) * q, y, math.sin(t) * q)
    for k in range(n):
        a, b = k, k + 1
        claro = (k // 3) % 2 == 1
        P.append(quad(at(a, r - 0.9, 1.0), at(b, r - 0.9, 1.0), at(b, 5.9, 2.1), at(a, 5.9, 2.1), "canvas" if claro else "cloth", not claro))
        # aro: face, quina e lado
        P.append(hexa([at(a, r - 1.2, 1.5), at(a, r, 1.2), at(b, r, 1.2), at(b, r - 1.2, 1.5)], [at(a, r - 1.2, -0.6), at(a, r, -0.6), at(b, r, -0.6), at(b, r - 1.2, -0.6)], "iron"))
        # friso que fecha a roda do meio
        P.append(hexa([at(a, 5.6, 2.45), at(a, 6.2, 2.25), at(b, 6.2, 2.25), at(b, 5.6, 2.45)], [at(a, 5.6, 1.8), at(a, 6.2, 1.8), at(b, 6.2, 1.8), at(b, 5.6, 1.8)], "gold"))
    P.append(cyl((0, 1.9, 0), (0, 0.35, 0), 5.7, 5.6, "cloth", "cloth", n, True))
    for k in range(8):
        t = k / 8 * 2 * PI + PI / 8
        P.append(ball((math.cos(t) * (r - 0.6), 1.45, math.sin(t) * (r - 0.6)), (0.5, 0.42, 0.5), "steel", (6, 4)))
    if emblem:
        m = 4.1
        P.append(quad((m, 2.45, m), (-m, 2.45, m), (-m, 2.45, -m), (m, 2.45, -m), "em1", True, (0.2, 0.9, 0.4)))
    P.append(beam((-3, -0.9, 0), (3, -0.9, 0), 1.4, 1, "leather"))
    return P


def HEATER(w=14, h=18.6):
    """escudo de cavaleiro: face de couro pintado que abraça o corpo, aro de aço grosso com cravos de latão
    e a insígnia do reino em relevo. O bojo é de verdade: seis gomos em arco"""
    P, n = [], 6
    top, bot = h * 0.42, -h * 0.58
    bow = 2.5                                    # quanto o meio fica à frente das bordas

    def front(x):
        return 1.5 + bow * (1 - (x / (w / 2)) ** 2)

    for k in range(n):
        xa, xb = w / 2 - k * w / n, w / 2 - (k + 1) * w / n
        ya, yb = front(xa), front(xb)
        nn = ((xa + xb) / w * 0.75, 1, 0.35)
        P.append(quad((xa, ya, top), (xb, yb, top), (xb, yb, bot), (xa, ya, bot), "shield", True, nn, None, (k / n, 0, (k + 1) / n, 1)))
        P.append(quad((xb, yb - 0.9, top), (xa, ya - 0.9, top), (xa, ya - 0.9, bot), (xb, yb - 0.9, bot), "shield_back", False, None, None, (1 - (k + 1) / n, 0, 1 - k / n, 1)))
    # a insígnia acompanha o bojo
    e, ez, m = w * 0.64, h * 0.07, 4
    for k in range(m):
        xa, xb = e / 2 - k * e / m, e / 2 - (k + 1) * e / m
        P.append(quad((xa, front(xa) + 0.32, ez + e / 2), (xb, front(xb) + 0.32, ez + e / 2), (xb, front(xb) + 0.32, ez - e / 2), (xa, front(xa) + 0.32, ez - e / 2), "em1", True, ((xa + xb) / w * 0.6, 1, 0.4), None, (k / m, 0, (k + 1) / m, 1)))
    # aro de aço que segue o recorte, com a face virada para fora
    L = [(w / 2 * max(0, math.cos(t / 7 * PI / 2)) ** 0.78, top - h * 0.4 - h * 0.6 * math.sin(t / 7 * PI / 2)) for t in range(8)]
    C = [(w / 2, top)] + L
    C = C + [(-x, z) for x, z in reversed(C[:-1])]
    cz = -h * 0.04
    for k in range(len(C)):
        (xa, za), (xb, zb) = C[k], C[(k + 1) % len(C)]
        seg = [(xa, za, xb, zb)]
        if abs(za - zb) < 0.01 and abs(xa - xb) > w * 0.6:
            # a borda de cima também é curva
            seg = [(xa + (xb - xa) * q / 5, za, xa + (xb - xa) * (q + 1) / 5, zb) for q in range(5)]
        for (x0, z0, x1, z1) in seg:
            def I(x, z, f):
                return (x * f, (z - cz) * f + cz)
            o0, o1, i0, i1 = I(x0, z0, 1.035), I(x1, z1, 1.035), I(x0, z0, 0.9), I(x1, z1, 0.9)
            y0, y1 = front(x0), front(x1)
            P.append(hexa([(o0[0], y0 + 0.3, o0[1]), (o1[0], y1 + 0.3, o1[1]), (i1[0], y1 + 0.75, i1[1]), (i0[0], y0 + 0.75, i0[1])],
                          [(o0[0], y0 - 1.1, o0[1]), (o1[0], y1 - 1.1, o1[1]), (i1[0], y1 - 0.9, i1[1]), (i0[0], y0 - 0.9, i0[1])], "steel"))
    for x, z in ((w * 0.44, top - 0.6), (-w * 0.44, top - 0.6), (0, top - 0.5), (w * 0.455, top - h * 0.36), (-w * 0.455, top - h * 0.36), (w * 0.33, top - h * 0.74), (-w * 0.33, top - h * 0.74), (0, bot + 1.3)):
        P.append(ball((x, front(x) + 0.75, z), (0.55, 0.45, 0.55), "gold", (6, 4)))
    P.append(beam((-3, 0.1, 0), (3, 0.1, 0), 1.4, 1, "leather"))
    return P


def SWORD(L=24):
    """espada de uma mão: lâmina afilada com sulco, guarda, punho de couro e pomo. Os fios olham para
    cima e para baixo (z), na linha dos nós dos dedos: é assim que ela corta no golpe"""
    w = 1.3
    P = [cyl((-4, 0, 0), (5.4, 0, 0), 0.8, None, "leather", None, 8), ball((-5, 0, 0), (1.15, 1.35, 1.35), "steel", (10, 6)), ball((1.8, 0, 4), 0.75, "iron", (7, 5)), ball((1.8, 0, -4), 0.75, "iron", (7, 5)),
         beam((1.8, 0, -4), (1.8, 0, 4), 1.2, 1.2, "iron")]

    def blade(x0, w0, t0, x1, w1, t1, tile):
        # losango: fio fino em cima e embaixo, nervura no meio
        for s in (1, -1):
            for e in (1, -1):
                P.append(quad((x1, 0, e * w1), (x0, 0, e * w0), (x0, s * t0, 0), (x1, s * t1, 0), tile, False, (0, s, e * 0.35)))
    blade(2, w, 0.5, L - 2, w * 0.74, 0.34, "steel")
    blade(L - 2, w * 0.74, 0.34, L + 1.8, 0.04, 0.04, "steel")
    P.append(box(2, -0.56, -0.26, L * 0.66, 0.56, 0.26, "iron"))
    return P


def swordsman():
    R = Rig("swordsman")
    # elmo com protetor de nariz sobre uma touca de malha que cobre nuca, orelhas e garganta
    helm = [ball((0, 0, 5.95), (4.65, 4.55, 5.2), "steel", (16, 6), lo=0, hi=0.5), cyl((0, 0, 5.9), (0, 0, 1.0), 4.75, 4.7, "iron", None, 16),
            hexa([(4.95, 0.5, 6.9), (4.95, -0.5, 6.9), (4.45, -0.5, 6.9), (4.45, 0.5, 6.9)], [(5.0, 0.62, 3.5), (5.0, -0.62, 3.5), (4.55, -0.62, 3.5), (4.55, 0.62, 3.5)], "iron"),
            ball((-1.15, 0, 4.2), (4.2, 4.45, 5.3), "mail", (16, 8), lo=0.28, hi=0.9), cyl((-0.3, 0, -2.1), (0.1, 0, 3.4), 4.35, 3.5, "mail", None, 16)]
    body(R, {"torso": "mail", "sleeve": "mail", "cuff": "mail", "glove": "leather", "legs": "mail", "shins": "mail", "skirt": "cloth", "skirtTint": True, "skirtL": 10,
             "head": head(False, None, False) + helm, "shoulder": [ball((0, 0, 0.7), (3.1, 3.0, 2.7), "steel", (12, 5), lo=0, hi=0.55), cyl((0, 0, 0.1), (0, 0, 0.7), 3.12, 3.1, "iron", None, 12)],
             "chest": SURCOAT() + [quad((5.28, -3.3, 14.2), (5.28, 3.3, 14.2), (4.72, 3, 2.6), (4.72, -3, 2.6), "tabard", True)] + PEITO()})
    R.part("sword", "foreR", HAND, SWORD(25))
    R.part("shield", "foreL", (0, 2.4, -4), HEATER())
    return R


def CAPE(L=33):
    """capa que abraça os ombros e cai em pregas: curva no alto, aberta e ondulada embaixo"""
    P = []
    nu, nv = 8, 6

    def pt(a, b):
        t, v = a / nu * 2 - 1, b / nv
        w = 6.9 + 3.0 * v
        fold = math.cos(a * PI) * 0.7 * v
        return (3.6 * t * t * (1 - v * 0.55) - 1.0 - 2.6 * v ** 1.2 + fold, t * w, -v * L - (1 - t * t) * 0.8 * v)
    for b in range(nv):
        for a in range(nu):
            P.append(quad(pt(a, b), pt(a + 1, b), pt(a + 1, b + 1), pt(a, b + 1), "cloth", True, (-1, 0.35 * (1 if a % 2 else -1), 0.45)))
    for a in range(nu):
        P.append(quad(pt(a, nv - 0.35), pt(a + 1, nv - 0.35), pt(a + 1, nv), pt(a, nv), "gold", False, (-1, 0, 0.3)))
    for q in P[-nu:]:
        for n in range(0, 12, 3):
            q["q"][n] -= 0.12
    return P


def king():
    """o comandante a pé: coroa, barba, gola de pele, túnica com a cor do reino e capa"""
    R = Rig("king")
    crown = [cyl((0, 0, 6.5), (0, 0, 2.2), 4.5, 4.85, "gold", None, 16, open_=True), cyl((0, 0, 6.35), (0, 0, 0.55), 4.75, 4.8, "gold", None, 16), cyl((0, 0, 8.35), (0, 0, 0.45), 4.98, 5.02, "gold", None, 16)]
    for k in range(8):
        m = k * PI / 4
        p = []
        for ang, z, r in ((-0.2, 8.7, 4.9), (0.2, 8.7, 4.9), (0.05, 11.4, 5.45), (-0.05, 11.4, 5.45)):
            p.append((r * math.cos(m + ang * 1.7), r * math.sin(m + ang * 1.7), z))
        crown.append(quad(p[3], p[2], p[1], p[0], "gold", False, (math.cos(m), math.sin(m), 0.3)))
        crown.append(ball((5.45 * math.cos(m), 5.45 * math.sin(m), 11.6), 0.42, "gold", (6, 4)))
        crown.append(ball((4.85 * math.cos(m), 4.85 * math.sin(m), 7.5), 0.5 if k % 2 else 0.72, "cloth_b" if False else "fruit", (6, 4)))
    body(R, {"torso": "mail", "sleeve": "mail", "cuff": "leather", "glove": "leather", "legs": "trouser", "shins": "leather", "skirt": "cloth", "skirtTint": True, "skirtL": 13,
             "head": head(True) + crown, "shoulder": [ball((0, 0, 0.7), (3.2, 3.1, 2.8), "steel", (12, 5), lo=0, hi=0.55), cyl((0, 0, 0.1), (0, 0, 0.7), 3.24, 3.2, "gold", None, 12)],
             "chest": SURCOAT() + [quad((5.28, -3.3, 14.2), (5.28, 3.3, 14.2), (4.72, 3, 2.6), (4.72, -3, 2.6), "tabard", True), *PEITO(8.2),
                                   # gola de pele em dois rolos, corrente com medalha
                                   ecyl((0, 0, 13.9), (0, 0, 2.4), 6.3, 6.6, (1.2, 1.02), "fur", None, 18), ecyl((0, 0, 16.3), (0, 0, 2.6), 6.6, 3.2, (1.2, 1.02), "fur", None, 18),
                                   ball((6.35, 0, 12.6), (0.35, 1.1, 1.1), "gold", (10, 6))]})
    R.part("cape", "torso", (-4.6, 0, 15), CAPE(32))
    R.part("sword", "foreR", HAND, SWORD(25))
    return R


BOW_H, BOW_D, BOW_Z, BOW_P = 22, 7, 2, 4        # meia altura, barriga, linha da flecha acima do punho, meio punho


def BOW_AT(z, full=False):
    """a curva do arco em repouso: x para uma altura z medida da linha da flecha"""
    t = z / BOW_H
    x = (1 - t * t) * BOW_D - BOW_D
    return (x, 0, z + BOW_Z) if full else (x, z)


def archer():
    R = Rig("archer")
    # capuz: abraça o crânio, deixa o rosto todo livre, tem borda dobrada e a ponta caída atrás
    hood = [ball((-1.5, 0, 4.75), (4.6, 4.7, 5.65), "cloth", (16, 9), lo=0, hi=0.82, tint=True), cyl((-4.6, 0, 8.6), (-4.4, 0, -4.6), 2.5, 0.35, "cloth", None, 9, True),
            cyl((-0.9, 0, -2.2), (-0.3, 0, 3.2), 4.6, 3.6, "cloth", None, 16, True)]
    for q in range(10):
        a, b = (q / 10 * 1.5 - 0.25) * PI, ((q + 1) / 10 * 1.5 - 0.25) * PI
        hood.append(beam((1.35 + 0.5 * max(0, math.sin(a)), 4.15 * math.cos(a), 4.8 + 5.0 * math.sin(a)), (1.35 + 0.5 * max(0, math.sin(b)), 4.15 * math.cos(b), 4.8 + 5.0 * math.sin(b)), 1.0, 0.8, "cloth", tint=True))
    body(R, {"torso": "leather", "sleeve": "wool_g", "cuff": "leather", "glove": "leather", "legs": "trouser", "shins": "leather", "skirt": "wool_g", "skirtL": 8,
             "head": head(False, None, False) + hood,
             "chest": [ecyl((0, 0, 12.2), (0, 0, 4), 7.1, 6.2, (1.5, 0.95), "cloth", None, 18, True), ecyl((0, 0, 16.2), (0, 0, 1.6), 6.2, 4, (1.5, 0.95), "cloth", None, 18, True), ecyl((0, 0, 17.8), (0, 0, 1), 4, 2.6, (1.4, 0.95), "cloth", None, 18, True), beam((4.6, 4, 15.4), (4.4, -4, 3), 1.6, 0.8, "leather"),
                       # aljava nas costas com penas aparecendo
                       cyl((-6, 2, 2), (-1.4, -4, 14), 2, 2.5, "leather", "dark", 9)] +
                      [cyl((-7.3 + (k % 2) * 1.1, -2.2 + k * 0.5, 14), (-0.4, -1.4, 6), 0.35, None, "pole", None, 4) for k in range(5)] +
                      [quad((-8.6 + (k % 2) * 1.1, -3.8 + k * 0.5, 21), (-6.6 + (k % 2) * 1.1, -3.8 + k * 0.5, 21), (-6.5 + (k % 2) * 1.1, -3 + k * 0.5, 17.5), (-8.5 + (k % 2) * 1.1, -3 + k * 0.5, 17.5), "cloth", k % 2 == 0) for k in range(5)]})
    # arco longo no plano XZ, barriga para a frente (+x). O punho fica parado; as lâminas vergam para trás
    # e cada metade da corda vai da ponta da lâmina até a mão, sempre do mesmo comprimento
    n, g = 7, []
    L = [BOW_AT(BOW_H * (0.18 + 0.82 * k / n)) for k in range(n + 1)]
    for k in range(2):
        g.append(beam(BOW_AT(BOW_P * (k - 1), True), BOW_AT(BOW_P * k, True), 1.4, 2.1, "timber"))
    g.append(cyl((0, 0, -2.4), (0, 0, 4.2), 1.32, None, "leather", None, 8))
    R.part("bow", "foreL", HAND, g)
    for s, nm in ((1, "U"), (-1, "D")):
        x0, z0 = L[0]
        limb = [beam((L[k][0] - x0, 0, s * (L[k][1] - z0)), (L[k + 1][0] - x0, 0, s * (L[k + 1][1] - z0)), 1.35 - k * 0.07, 1.95 - k * 0.14, "timber") for k in range(n)]
        tx, tz = L[n][0] - x0, L[n][1] - z0
        limb.append(ball((tx, 0, s * tz), 0.6, "leather", (6, 4)))
        R.part("limb" + nm, "bow", (x0, 0, BOW_Z + s * z0), limb)
        R.part("str" + nm, "limb" + nm, (tx, 0, s * tz), [beam((0, 0, 0), (0, 0, -s * BOW_H), 0.3, 0.3, "rope")])
    R.part("arrow", "foreR", HAND, moved(ARROW(), 11, 0, 0))
    return R


def knight():
    R = Rig("knight")
    R.part("root", None, (0, 0, 0))
    # cavalo
    b = [ball((0, 0, 0), (19, 7.6, 8.6), "hide", (12, 8)), ball((12, 0, 2), (8.4, 6.0, 8.6), "hide", (10, 6)), ball((-12, 0, 1.6), (8, 6, 7.2), "hide", (10, 6)),
         # caparazão na cor do reino, caindo dos dois lados
         ecyl((0, 0, 4.4), (0, 0, -13), 10.6, 12.2, (0.86, 1.98), "cloth_trim", None, 18, True),
         ball((0, 0, 4.4), (21, 9.12, 8.4), "cloth", (18, 5), lo=0, hi=0.5, tint=True),
         # sela
         hexa([(5, 4.4, 13.7), (5, -4.4, 13.7), (-8, -4.4, 13.7), (-8, 4.4, 13.7)], [(6, 7.6, 8), (6, -7.6, 8), (-9, -7.6, 8), (-9, 7.6, 8)], "leather"),
         hexa([(-8.4, 3.4, 18), (-8.4, -3.4, 18), (-10, -3.4, 18), (-10, 3.4, 18)], [(-6.6, 5.4, 11), (-6.6, -5.4, 11), (-9.6, -5.4, 11), (-9.6, 5.4, 11)], "leather"),
         hexa([(6.6, 1.8, 17), (6.6, -1.8, 17), (5.4, -1.8, 17), (5.4, 1.8, 17)], [(6.8, 4, 11), (6.8, -4, 11), (4, -4, 11), (4, 4, 11)], "leather")]
    R.part("hbody", "root", (0, 0, 32), b)
    R.part("hneck", "hbody", (14, 0, 4), [cyl((0, 0, -3), (9, 0, 20), 6, 3.7, "hide", None, 9), beam((-4.4, 0, 4), (6.6, 0, 20), 1.6, 5, "hair"),
                                          cyl((1.4, 0, 2), (3.4, 0, 8), 7, 5.4, "cloth", None, 10, True)])
    R.part("hhead", "hneck", (9, 0, 17), [ball((1, 0, 0), (4.6, 3.6, 4.8), "hide", (9, 6)), cyl((1, 0, 0.4), (13.6, 0, -6), 3.7, 2.4, "hide", None, 9), ball((14.4, 0, -5.6), (2.8, 2.5, 2.7), "boot", (8, 5)),
                                          cyl((-1, 2, 3.6), (-0.6, 0.8, 4.6), 1.3, 0.2, "hide", None, 6), cyl((-1, -2, 3.6), (-0.6, -0.8, 4.6), 1.3, 0.2, "hide", None, 6),
                                          ball((4.4, 3, 1), 0.9, "boot", (6, 4)), ball((4.4, -3, 1), 0.9, "boot", (6, 4)),
                                          hexa([(9, 2, 1.4), (9, -2, 1.4), (-1, -2.6, 5.4), (-1, 2.6, 5.4)], [(9, 2.4, 0), (9, -2.4, 0), (-1, -3, 3.4), (-1, 3, 3.4)], "steel"),
                                          cyl((10, 0, -4.4), (0.6, 0, 0.3), 3.6, None, "leather", None, 9)])
    R.part("htail", "hbody", (-19, 0, 5), [cyl((0, 0, 0), (-5, 0, -7), 1.6, 2.6, "hair", None, 7), cyl((-5, 0, -7), (-2, 0, -13), 2.6, 0.5, "hair", None, 7)])
    for n, x, y in (("FL", 12, 4), ("FR", 12, -4), ("BL", -13, 3.8), ("BR", -13, -3.8)):
        back = n[0] == "B"
        R.part("h" + n, "root", (x, y, 30), [cyl((0, 0, 2), (0, 0, -17), 3.5 if back else 3.3, 2.1, "hide", None, 8)])
        R.part("k" + n, "h" + n, (0, 0, -14.6), [cyl((0, 0, 1), (0, 0, -12.4), 2, 1.6, "hide", None, 8), cyl((0, 0, -11), (0.6, 0, -4.4), 1.9, 2.8, "boot", None, 8)])
    helm = [cyl((0, 0, -0.6), (0, 0, 9.4), 4.7, 4.9, "steel", None, 12), cyl((0, 0, 8.8), (0, 0, 1.6), 4.9, 3.6, "steel", None, 12),
            quad((5.15, -3.5, 9), (5.15, 3.5, 9), (5, 3.5, 0.4), (5, -3.5, 0.4), "visor"),
            cyl((0, 0, 10.2), (0, 0, 3), 0.9, None, "rust", None, 6), ball((-2, 0, 14.6), (5, 1.5, 3), "cloth", (9, 5), tint=True), ball((-6.4, 0, 12.6), (3, 1.3, 2.6), "cloth", (8, 5), tint=True)]
    body(R, {"torso": "steel", "sleeve": "mail", "cuff": "steel", "glove": "iron", "legs": "steel", "skirt": "cloth", "skirtTint": True, "skirtL": 7,
             "hip": (-1, 0, 13.6), "parent": "hbody", "head": helm, "shoulder": [ball((0, 0, 0.8), (3.6, 3.6, 3.2), "steel", (8, 5))],
             "chest": SURCOAT() + [quad((5.28, -3.3, 14.2), (5.28, 3.3, 14.2), (4.72, 3, 2.6), (4.72, -3, 2.6), "tabard", True)] + PEITO()}, True)
    for s, n in ((1, "L"), (-1, "R")):
        up, lo = leg("steel", "steel", "iron")
        R.part("leg" + n, "hbody", (1, s * 7.2, 12), up)
        R.part("shin" + n, "leg" + n, (0, 0, -12.6), lo)
    R.part("sword", "foreR", HAND, SWORD(30))
    R.part("shield", "foreL", (0, 2.2, -4), HEATER(14.4, 20))
    return R


# ------------------------------------------------------------------ máquinas

def crew(R, name, x, y):
    """homem da guarnição: corpo inteiro numa peça, pernas e braços soltos para andar"""
    g = [ecyl((0, 0, 0), (0, 0, 7), 4.5, 4.5, E, "canvas", None, 12), ecyl((0, 0, 7), (0, 0, 8), 4.5, 5.3, E, "canvas", None, 12), ecyl((0, 0, 15), (0, 0, 1.8), 5.3, 4.6, E, "canvas", None, 12), ecyl((0, 0, 16.8), (0, 0, 1.6), 4.6, 2.2, E, "canvas", None, 12),
         ecyl((0, 0, 0.6), (0, 0, -8), 4.6, 6, E, "canvas", None, 12), ecyl((0, 0, -0.4), (0, 0, 1.9), 4.75, 4.7, E, "leather", None, 12),
         ecyl((0, 0, 16.5), (0, 0, 2.2), 5.0, 2.75, (1.27, 0.95), "cloth", None, 12, True), quad((4.35, -3, 17.1), (4.35, 3, 17.1), (5.05, 0.3, 12.2), (5.05, -0.3, 12.2), "cloth", True, (1, 0, 0.35))]
    cap = [ball((0, 0, 6.0), (4.55, 4.45, 4.6), "iron", (14, 5), lo=0, hi=0.5), cyl((0, 0, 5.9), (0, 0, 0.8), 4.65, 4.6, "steel", None, 14)]
    g += [dict(d) for d in moved(head(True, "under") + cap, 0, 0, 18)]
    R.part(name, "root", (x, y, 25), g)
    for s, n in ((1, "a"), (-1, "b")):
        up, lo = arm("canvas", "leather", "leather")
        R.part(name + "r" + n, name, (1, s * 7, 14.6), up)
        R.part(name + "f" + n, name + "r" + n, (0, 0, -8.2), lo)
        u2, l2 = leg("trouser", "trouser")
        R.part(name + "l" + n, name, (0, s * 2.9, 0), u2 + moved(l2, 0, 0, -12.6))


GRIP = (-13, 10)         # travessas do tronco do aríete, uma para cada homem


def ram():
    R = Rig("ram")
    R.part("root", None, (0, 0, 0))
    P = []
    W, L = 19, 42
    for y in (-W, W):
        P.append(beam((-L, y, 13), (L, y, 13), 5, 6))
    for x in (-34, 0, 34):
        P.append(beam((x, -W, 13), (x, W, 13), 5, 5))
    for x in (-36, -12, 12, 36):
        for s in (-1, 1):
            P.append(beam((x, s * W, 14), (x, 0, 73), 4.4, 4.4))
        P.append(beam((x, -5, 62), (x, 5, 62), 3.4, 3.4))
    P.append(beam((-L - 4, 0, 74), (L + 4, 0, 74), 5, 5))
    # cobertura de couro cru na cor do reino, com ripas por cima
    for s in (-1, 1):
        def V(q, x, o=0.0):
            return (x, s * (q * (W + 10)), 76 - q * 58 + o)
        a, b = (L + 5, -L - 5) if s > 0 else (-L - 5, L + 5)
        P.append(hexa([V(0, a, 2), V(0, b, 2), V(0.78, b, 2), V(0.78, a, 2)], [V(0, a), V(0, b), V(0.78, b), V(0.78, a)], "pelt", "pelt", "planks_d", True))
        for x in (-38, -13, 13, 38):
            P.append(beam(V(0.02, x, 3.2), V(0.8, x, 3.2), 3, 1.6, "timber"))
        P.append(beam(V(0.8, -L - 6, 1.6), V(0.8, L + 6, 1.6), 2.6, 3, "timber"))
    R.part("frame", "root", (0, 0, 0), P)
    # tronco suspenso em cordas, com cabeça de carneiro em ferro
    R.part("log", "root", (0, 0, 31), [cyl((-46, 0, 0), (92, 0, 0), 6, 6.4, "bark", "logend", 11)] +
           [cyl((x, 0, 0), (3, 0, 0), 6.9, None, "iron", None, 11) for x in (-25, 22)] +
           [cyl((44, 0, 0), (10, 0, 0), 7.4, 6.4, "iron", None, 10), ball((55, 0, 0), (6.6, 5.4, 6), "iron", (9, 6)),
            cyl((50, 5, 4), (-6, 6, 2), 2.4, 1.4, "rust", None, 7), cyl((44, 11, 6), (2, 3, -7), 1.6, 0.4, "rust", None, 7),
            cyl((50, -5, 4), (-6, -6, 2), 2.4, 1.4, "rust", None, 7), cyl((44, -11, 6), (2, -3, -7), 1.6, 0.4, "rust", None, 7)])
    for x in GRIP:
        R.parts[-1]["g"].append(cyl((x, -13, 1), (0, 26, 0), 1.1, None, "pole", None, 7))
    for n, x in (("ropeF", 23.5), ("ropeB", -23.5)):
        R.part(n, "root", (x, 0, 71), [cyl((0, s, 0), (0, s * 5, -38), 0.8, None, "rope", None, 5) for s in (-1, 1)])
    for n, x, s in (("wFL", 28, 1), ("wFR", 28, -1), ("wBL", -28, 1), ("wBR", -28, -1)):
        R.part(n, "root", (x, s * (W + 5.5), 13), wheel((0, 0, 0), 13, 5))
    crew(R, "m1", -27, 10.5)
    crew(R, "m2", -4, -10.5)
    return R


DRUM, CRANK, MAN = (-47, 24), 5, (-62, 20)      # eixo do sarilho, braço da manivela, onde ficam os homens
NROPE, ROPE = 9, 6.6
LOW, HOOK = 13, (-44, -2.6)                     # braço abaixado (graus) e onde a corda engata nele


def catapult():
    R = Rig("catapult")
    R.part("root", None, (0, 0, 0))
    P = []
    W = 14
    for s in (-1, 1):
        P.append(beam((-52, s * W, 15), (40, s * W, 15), 6, 8))
        P.append(beam((8, s * W, 18), (8, s * W, 56), 6, 6))
        P.append(beam((-16, s * W, 18), (8, s * W, 46), 5, 5))
        P.append(beam((32, s * W, 18), (9, s * W, 50), 5, 5))
        # mancal do sarilho
        P.append(beam((DRUM[0], s * W, 18), (DRUM[0], s * W, 29), 5, 5))
        # suporte do cesto de pedras
        P.append(beam((-50, s * 6.5, 11), (-71, s * 6.5, 11), 2.6, 2.6))
    for x in (-38, -14, 8, 36):
        P.append(beam((x, -W, 15), (x, W, 15), 5, 6))
    # travessa acolchoada onde o braço bate
    P.append(beam((8, -W - 4, 55), (8, W + 4, 55), 7, 7))
    P.append(cyl((4.4, -8, 54), (0, 16, 0), 4.4, None, "canvas", "hay", 9))
    # feixe de corda torcida e catracas
    P.append(cyl((2, -W - 5, 20), (0, W * 2 + 10, 0), 4.6, None, "rope", "iron", 9))
    for s in (-1, 1):
        P.append(cyl((2, s * (W + 3), 20), (0, s * 3, 0), 7, None, "iron", None, 10))
    P += [cyl((30, 0, 19), (0, 0, 34), 1.2, None, "pole", None, 6), quad((30 - 16, 0, 52), (30, 0, 52), (30, 0, 42), (30 - 16, 0, 42), "flag", True, (0, 0.5, 0.7))] + emblema((23.4, 0, 47), 8.4)
    # munição: um cesto de pedras atrás, entre os dois homens
    P += [cyl((-62, 0, 11), (0, 0, 8), 7.4, 9, "wicker", "dark", 14), cyl((-62, 0, 18.2), (0, 0, 1.4), 9.4, 9.4, "rope", "dark", 14)]
    for k, (x, y, z) in enumerate(((-65.5, 2.6, 17.5), (-58.8, -3.4, 17.5), (-59.5, 4, 17), (-65, -4, 17))):
        P.append(ball((x, y, z), 4.3, "rock", (7, 4), 60 + k, 0.14, True))
    R.part("frame", "root", (0, 0, 0), P)
    R.part("arm", "frame", (2, 0, 20), [beam((0, 0, 0), (-50, 0, 0), 5, 5), cyl((-10, 0, -0.1), (3, 0, 0), 4, None, "iron", None, 8), cyl((-34, 0, 0), (3, 0, 0), 3.8, None, "iron", None, 8),
                                        cyl((HOOK[0], 0, -3.6), (0, 0, 2.4), 1.3, None, "iron", None, 7), cyl((-53, 0, 1), (0, 0, 4), 4.4, 7, "planks_d", "leather", 10)])
    R.part("stone", "arm", (-53, 0, 8), [ball((0, 0, 0), 5.8, "rock", (8, 5), 5, 0.14, True)])
    # sarilho: tambor e uma manivela de cada lado giram juntos
    G = [cyl((0, -W - 5, 0), (0, W * 2 + 10, 0), 2.7, None, "timber", "iron", 9), cyl((0, -5, 0), (0, 10, 0), 3.4, None, "rope", "rope", 9)]
    for s in (-1, 1):
        G += [beam((0, s * (W + 4), 0), (CRANK, s * (W + 4), 0), 1.6, 1.6, "iron"), cyl((CRANK, s * (W + 3.4), 0), (0, s * 8, 0), 0.95, None, "pole", "pole", 7)]
    R.part("crank", "frame", (DRUM[0], 0, DRUM[1]), G)
    # corda do tambor até o gancho do braço, em gomos: aparecem só os que cabem na distância
    R.part("rope", "frame", (DRUM[0], 0, DRUM[1] + 2), [])
    for k in range(NROPE):
        R.part("rope%d" % k, "rope", (k * ROPE, 0, 0), [cyl((0, 0, 0), (ROPE + 0.1, 0, 0), 0.75, None, "rope", None, 6)])
    for n, x, s in (("wFL", 27, 1), ("wFR", 27, -1), ("wBL", -27, 1), ("wBR", -27, -1)):
        R.part(n, "frame", (x, s * (W + 8), 13), wheel((0, 0, 0), 13, 5))
    crew(R, "m1", MAN[0], MAN[1])
    crew(R, "m2", MAN[0], -MAN[1])
    # a pedra que sai do cesto nas mãos do segundo homem
    R.part("ammo", "root", (0, 0, 0), [ball((0, 0, 0), 5.8, "rock", (8, 5), 5, 0.14, True)])
    return R


# ------------------------------------------------------------------ navios

def hull(L, W, H, sheer, tile="planks_h"):
    """casco costurado por seções: largura, altura da borda e fundo mudam ao longo do comprimento"""
    S = []
    n = 12
    for k in range(n + 1):
        t = k / n * 2 - 1
        x = t * L
        w = W * (1 - max(0, t) ** 3.2) * (1 - max(0, -t) ** 5 * 0.5)
        top = H + sheer * abs(t) ** 2.4 * (1.25 if t > 0 else 1)
        bot = -6 + max(0, t) ** 4 * 12 + max(0, -t) ** 5 * 7
        S.append((x, max(0.8, w), top, bot))
    P = []
    for k in range(n):
        (x0, w0, t0, b0), (x1, w1, t1, b1) = S[k], S[k + 1]
        for s in (-1, 1):
            m0, m1 = (t0 + b0) / 2 - 1, (t1 + b1) / 2 - 1
            for (ya0, za0, yb0, zb0, ya1, za1, yb1, zb1) in ((w0, t0, w0 * 0.94, m0, w1, t1, w1 * 0.94, m1), (w0 * 0.94, m0, w0 * 0.4, b0, w1 * 0.94, m1, w1 * 0.4, b1)):
                A, B, C, D = (x0, s * ya0, za0), (x1, s * ya1, za1), (x1, s * yb1, zb1), (x0, s * yb0, zb0)
                P.append(quad(*((B, A, D, C) if s > 0 else (A, B, C, D)), tile))
                q = 0.9
                A, B, C, D = [(p[0], p[1] * q, p[2]) for p in (A, B, C, D)]
                P.append(quad(*((A, B, C, D) if s > 0 else (B, A, D, C)), "planks_d"))
            P.append(beam((x0, s * w0, t0), (x1, s * w1, t1), 3, 3.4, "timber"))
            P.append(beam((x0, s * w0 * 1.0, m0 + (t0 - m0) * 0.4), (x1, s * w1, m1 + (t1 - m1) * 0.4), 2, 2.4, "timber"))
        d0, d1 = min(t0 - 8, H - 7), min(t1 - 8, H - 7)
        P.append(quad((x1, w1 * 0.94, d1), (x1, -w1 * 0.94, d1), (x0, -w0 * 0.94, d0), (x0, w0 * 0.94, d0), "planks"))
    return P, S


def sail(w, h, z, depth=7, tile="cloth"):
    """vela quadrada enfunada: três gomos curvos e o brasão no meio"""
    P = []
    n = 4
    for k in range(n):
        a, b = k / n, (k + 1) / n
        xa, xb = math.sin(a * PI) * depth, math.sin(b * PI) * depth
        P.append(quad((xa, -w / 2, z + h * (1 - a)), (xa, w / 2, z + h * (1 - a)), (xb, w / 2, z + h * (1 - b)), (xb, -w / 2, z + h * (1 - b)), tile, True, (0.6, 0.2, 0.4)))
    m = h * 0.42
    P.append(quad((depth + 0.6, -m * 0.6, z + h * 0.5 + m * 0.6), (depth + 0.6, m * 0.6, z + h * 0.5 + m * 0.6), (depth + 0.6, m * 0.6, z + h * 0.5 - m * 0.6), (depth + 0.6, -m * 0.6, z + h * 0.5 - m * 0.6), "em1", True, (0.6, 0.2, 0.4)))
    return P


def castle_box(x0, x1, w, z0, z1):
    """castelo de proa/popa com ameias de madeira"""
    P = [box(x0, -w, z0, x1, w, z1, "planks", "planks_h")]
    for x in (x0, x1):
        for s in (-1, 1):
            P.append(box(x - 1.6, s * w - 1.6, z0 - 4, x + 1.6, s * w + 1.6, z1 + 9, "timber"))
    for s in (-1, 1):
        P.append(beam((x0, s * w, z1 + 8), (x1, s * w, z1 + 8), 2.4, 2.4))
        n = int((x1 - x0) // 8)
        for k in range(n):
            xx = x0 + (k + 0.5) * (x1 - x0) / n
            P.append(box(xx - 2.6, s * w - 0.8, z1, xx + 2.6, s * w + 0.8, z1 + 7, "planks_d"))
    for x in (x0, x1):
        P.append(beam((x, -w, z1 + 8), (x, w, z1 + 8), 2.4, 2.4))
    return P


def ship(war):
    R = Rig("warship" if war else "transport")
    R.part("root", None, (0, 0, 0))
    L, W, H = (84, 19, 17) if war else (70, 22, 20)
    P, S = hull(L, W, H, 15 if war else 11)
    P.append(beam((L - 2, 0, 4), (L + (14 if war else 6), 0, H + (30 if war else 20)), 4, 5))
    P.append(beam((-L + 1, 0, 2), (-L - 3, 0, H + 20), 4, 5))
    mz = 104 if war else 92
    P += [cyl((2, 0, 0), (0, 0, mz), 3, 1.8, "pole", None, 8), cyl((2, 0, mz - 16), (0, 0, 8), 6, 7, "planks_d", "planks_h", 9)]
    for s in (-1, 1):
        for x in (-18, 16):
            P.append(cyl((x, s * W * 0.92, H), (2 - x, -s * W * 0.92, mz - 20 - H), 0.5, None, "rope", None, 4))
    P.append(cyl((L + 4, 0, H + 16), (-L - 4, 0, mz - 34), 0.5, None, "rope", None, 4))
    P += castle_box(-L + 5, -L + (30 if war else 26), W * 0.72, H - 2, H + 16)
    # leme
    P.append(beam((-L - 2, 0, H + 8), (-L - 4, 0, -8), 2, 7, "planks_d"))
    if war:
        P += castle_box(L * 0.52, L * 0.78, W * 0.56, H - 2, H + 14)
        P += [cyl((L + 2, 0, 1), (18, 0, 1), 3.4, 1.2, "iron", None, 8)]
        for s in (-1, 1):
            for k in range(7):
                x = -40 + k * 13
                P += moved(ROUND(), x, s * (W + 0.6), H + 1) if s > 0 else moved(ROUND(), x, s * (W + 0.6), H + 1, 180)
    else:
        from obras import crate, barrel, sack
        P += crate(20, 6, H - 7, 15, 13, 8) + crate(36, -4, H - 7, 13, 12, 22) + barrel(34, 11, H - 7, 5.5, 15) + barrel(-18, -10, H - 7, 5.5, 15) + sack(-22, 8, H - 7, 6, 4) + crate(21, 6, H + 6, 11, 10, 30)
    R.part("hull", "root", (0, 0, 0), P)
    sw, sh = (58, 56) if war else (52, 50)
    z = mz - 26 - sh
    R.part("sail", "hull", (5, 0, 0), sail(sw, sh, z, 9) + [cyl((-1, -sw / 2 - 4, z + sh + 1), (0, sw + 8, 0), 1.8, None, "pole", None, 7), cyl((-0.5, -sw / 2, z - 0.5), (0, sw, 0), 1, None, "pole", None, 6)])
    R.part("pennant", "hull", (2, 0, mz), [cyl((0, 0, -2), (0, 0, 14), 0.9, None, "pole", None, 5), quad((-26, 0, 11), (0, 0, 12), (0, 0, 3), (-26, 0, 4), "flag", True, (0, 0.5, 0.7))] + emblema((-9, 0, 7.5), 6.6))
    if war:
        for s, n in ((1, "L"), (-1, "R")):
            g = []
            for k in range(6):
                x = -34 + k * 13
                g += [cyl((x, 0, 0), (-6, s * 30, -15), 0.9, None, "pole", None, 5), hexa([(x - 5, s * 27, -12), (x - 8, s * 27, -14), (x - 10, s * 37, -19), (x - 6, s * 37, -17)], [(x - 5, s * 27, -13), (x - 8, s * 27, -15), (x - 10, s * 37, -20), (x - 6, s * 37, -18)], "planks_d")]
            R.part("oar" + n, "hull", (0, s * (W - 1), H - 5), g)
    return R


# ====================================================================== animações

def K(t, pose, e=1, hide=None):
    d = {"t": t, "pose": pose, "e": e}
    if hide is not None:
        d["hide"] = hide
    return d


def mg(*ps):
    out = {}
    for p in ps:
        out.update(p)
    return out


def anim(keys, n, dur, loop=True, hit=None, hide=()):
    return {"keys": keys, "n": n, "dur": dur, "loop": loop, "hit": hit, "hide": list(hide)}


# ------------------------------------------------------------------ golpes com ferramenta
# O trabalho é descrito pelo que se vê: onde a mão segura, para onde aponta o cabo e para onde vira o
# fio. Ombro, cotovelo e o giro da ferramenta no punho saem das contas, quadro a quadro, então o fio
# sempre entra de frente no alvo e as duas mãos ficam no cabo.

def rot(rx, ry, rz):
    a, b, c = math.radians(rx), math.radians(ry), math.radians(rz)
    ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
    return np.array([[cc * cb, cc * sb * sa - sc * ca, cc * sb * ca + sc * sa], [sc * cb, sc * sb * sa + cc * ca, sc * sb * ca - cc * sa], [-sb, cb * sa, cb * ca]])


def euler(m, near=None):
    """matriz -> (rx, ry, rz), escolhendo a volta mais perto do quadro anterior"""
    b = math.asin(max(-1, min(1, -m[2, 0])))
    e = [math.degrees(v) for v in (math.atan2(m[2, 1], m[2, 2]), b, math.atan2(m[1, 0], m[0, 0]))]
    if near is None:
        return tuple(e)
    best = None
    for c in (e, [e[0] + 180, 180 - e[1], e[2] + 180]):
        c = [n + (v - n + 180) % 360 - 180 for v, n in zip(c, near)]
        d = sum((v - n) ** 2 for v, n in zip(c, near))
        if best is None or d < best[0]:
            best = (d, c)
    return tuple(best[1])


def unit(v):
    v = np.array(v, float)
    return v / np.linalg.norm(v)


def slerp(a, b, f):
    a, b = unit(a), unit(b)
    w = math.acos(max(-1, min(1, float(a @ b))))
    return a if w < 1e-4 else (a * math.sin((1 - f) * w) + b * math.sin(f * w)) / math.sin(w)


SHOULDER, UPPER, FORE, HIP = 14.8, 8.5, 9.0, (0, 0, 25)


def reach(T, at, side, hand, pole, near, sh=(0, 7.4, SHOULDER), UPPER=UPPER, FORE=FORE):
    """ombro e cotovelo que levam a mão até 'hand'; pole = para onde o cotovelo aponta"""
    S = T @ np.array([sh[0], side * sh[1], sh[2]]) + at
    v = np.array(hand, float) - S
    L = np.linalg.norm(v)
    far = (UPPER + FORE) * 0.995
    miss = max(0, L - far)
    v, L = v / L, max(min(L, far), 4.0)
    q = np.array(pole, float)
    q = unit(q - v * (q @ v))
    ca = (UPPER ** 2 + L ** 2 - FORE ** 2) / (2 * UPPER * L)
    el = v * ca * UPPER + q * math.sqrt(max(0, 1 - ca * ca)) * UPPER
    up, lo = unit(el), unit(v * L - el)
    bend = math.acos(max(-1, min(1, float(up @ lo))))
    z = -up
    x = lo - up * (lo @ up)
    x = unit(x) if np.linalg.norm(x) > 1e-4 else unit(-q)
    U = np.column_stack([x, np.cross(z, x), z])
    F = U @ rot(0, -math.degrees(bend), 0)
    return euler(T.T @ U, near), -math.degrees(bend), F, S + el + lo * FORE, miss


def work(name, tool, keys, n, dur, hit, hide, samples=20, loop=True, HIP=HIP):
    """keys: t, e (curva até esta pose), body (pose do corpo), G (mão direita), d (cabo), b (lado do fio),
    sl (quanto a mão subiu no cabo), l (mão esquerda: número = lugar no cabo, trio = ponto no mundo)"""
    ease = {0: lambda f: f, 1: lambda f: f * f * (3 - 2 * f), 2: lambda f: f * f, 3: lambda f: 1 - (1 - f) ** 2}
    ts = sorted(set([round(k / samples, 4) for k in range(samples + 1)] + [k["t"] for k in keys]))
    out, near, worst = [], {}, 0
    for t in ts:
        i = 0
        while i < len(keys) - 2 and t >= keys[i + 1]["t"]:
            i += 1
        a, b = keys[i], keys[i + 1]
        f = ease[b.get("e", 1)](min(1, max(0, (t - a["t"]) / (b["t"] - a["t"]))))
        pose = {}
        for k in set(a["body"]) | set(b["body"]):
            u, v = [np.array(tuple(q["body"].get(k, ())) + (0,) * (6 - len(q["body"].get(k, ()))), float) for q in (a, b)]
            pose[k] = tuple(u + (v - u) * f)
        mix = lambda k, z=0: np.array(a.get(k, z), float) + (np.array(b.get(k, z), float) - np.array(a.get(k, z), float)) * f
        r, o = pose.get("root", (0,) * 6), pose.get("torso", (0,) * 6)
        Rr = rot(*r[:3])
        T, at = Rr @ rot(*o[:3]), Rr @ (np.array(HIP, float) + o[3:]) + np.array(r[3:])
        G = mix("G")
        near["armR"], fr, F, hand, m1 = reach(T, at, -1, G, mix("pR", (-0.35, -0.8, -0.5)), near.get("armR"))
        pose["armR"], pose["foreR"] = near["armR"], (0, fr, 0)
        m2 = 0
        sl = float(mix("sl"))
        d = slerp(a["d"], b["d"], f) if tool else None
        if tool:
            z = -slerp(a["b"], b["b"], f)
            z = unit(z - d * (z @ d))
            W = np.column_stack([d, np.cross(z, d), z])
            near[tool] = euler(F.T @ W, near.get(tool))
            pose[tool] = near[tool] + tuple(F.T @ (-sl * d))
        if "l" in a:
            def left(q):
                return hand + d * (q["l"] - sl) if isinstance(q["l"], (int, float)) else np.array(q["l"], float)
            H = left(a) * (1 - f) + left(b) * f
            near["armL"], fl, _, _, m2 = reach(T, at, 1, H, mix("pL", (-0.35, 0.8, -0.5)), near.get("armL"))
            pose["armL"], pose["foreL"] = near["armL"], (0, fl, 0)
        worst = max(worst, m1, m2)
        out.append(K(t, pose, 0))
    if worst > 0.6:
        print("%s: falta %.1f de braço em alguma pose" % (name, worst))
    return anim(out, n, dur, loop, hit, hide)


# ------------------------------------------------------------------ tiro com arco

def bow_bend(nock):
    """quanto as lâminas vergam e para onde aponta cada metade da corda, com a corda presa em 'nock'
    (x, z no plano do arco). A corda não estica: é o arco que cede."""
    out = {}
    nx, nz = nock
    x0, z0 = BOW_AT(BOW_H * 0.18)
    for s, nm in ((1, "U"), (-1, "D")):
        P = np.array([x0, BOW_Z + s * z0])
        v = np.array([-BOW_D - x0, s * (BOW_H - z0)])

        def tip(a):
            c, q = math.cos(math.radians(a)), math.sin(math.radians(a))
            return P + np.array([v[0] * c + v[1] * q, -v[0] * q + v[1] * c])
        lo, hi = -8.0, 50.0
        for _ in range(40):
            m = (lo + hi) / 2
            if np.linalg.norm(tip(-s * m) - (nx, nz)) > BOW_H:
                lo = m
            else:
                hi = m
        a = -s * (lo + hi) / 2
        d = np.array([nx, nz]) - tip(a)
        # a corda nasce apontando para -s em z; gira até olhar para a mão
        g = math.degrees(math.atan2(-s * d[0], -s * d[1])) if True else 0
        out["limb" + nm], out["str" + nm] = (0, a, 0), (0, (g - a + 180) % 360 - 180, 0)
    return out


def guard(kind, B, hide):
    """o soldado se encolhe atrás do escudo, aguenta a pancada (o escudo recua e o corpo absorve) e volta"""
    up = mg(B, {"root": (0, 0, 0, 0, 0, -3.4), "torso": (0, 15, -24), "head": (0, 4, 22), "legL": (5, -38, 0), "shinL": (0, 44, 0), "legR": (-6, 24, 0), "shinR": (0, 30, 0)})
    hitp = mg(up, {"root": (0, 0, 0, -2.6, 0, -5), "torso": (0, 3, -30), "head": (0, -6, 28), "legL": (5, -30, 0), "shinL": (0, 46, 0), "legR": (-6, 30, 0), "shinR": (0, 36, 0)})
    push = mg(up, {"root": (0, 0, 0, 1.6, 0, -2.4), "torso": (0, 20, -18), "head": (0, 6, 16)})
    weapon = {"armR": (-14, 18, 0), "foreR": (0, -78, 0), "sword": (0, 8, 0)} if kind == "swordsman" else spear_up(-28, -84)
    # (tempo, corpo, centro do escudo, para onde a face olha)
    K_ = [(0, up, (17, 2.5, 39), (1, 0.06, 0.06)), (0.16, up, (18.5, 2, 40), (1, 0, 0.05)), (0.27, hitp, (11.5, 2.6, 39), (0.97, 0.1, 0.3)), (0.42, hitp, (12.5, 2.6, 38), (0.98, 0.1, 0.22)),
          (0.64, push, (20, 1.5, 39), (1, 0, 0.02)), (1, up, (16, 4, 37), (0.95, 0.3, 0.04))]
    out, near, worst = [], {}, 0
    for q in range(19):
        t = q / 18
        i = 0
        while i < len(K_) - 2 and t >= K_[i + 1][0]:
            i += 1
        a, b = K_[i], K_[i + 1]
        f = (t - a[0]) / (b[0] - a[0])
        f = 1 - (1 - f) ** 3 if i == 1 else f * f * (3 - 2 * f)
        pose = {}
        for k in set(a[1]) | set(b[1]):
            u, v = [np.array(tuple(p[1].get(k, ())) + (0,) * (6 - len(p[1].get(k, ()))), float) for p in (a, b)]
            pose[k] = tuple(u + (v - u) * f)
        pose.update(weapon)
        r, o = pose["root"], pose["torso"]
        Rr = rot(*r[:3])
        T, at = Rr @ rot(*o[:3]), Rr @ (np.array(HIP, float) + o[3:]) + np.array(r[3:])
        c = np.array(a[2], float) * (1 - f) + np.array(b[2], float) * f
        y = slerp(a[3], b[3], f)
        z = unit(np.array([0, 0, 1.0]) - y * y[2])
        W = np.column_stack([np.cross(y, z), y, z])
        # o braço passa por trás do escudo, o punho perto da borda de dentro
        e, bend, FL, hand, m = reach(T, at, 1, c - y * 3.6 + np.array([0, -2.4, -1.0]), (0.1, 0.8, -0.6), near.get("armL"))
        near["armL"] = e
        worst = max(worst, m)
        pose["armL"], pose["foreL"] = e, (0, bend, 0)
        wrist = hand + FL @ np.array([0, 0, FORE])              # cotovelo
        piv = np.array([0, 2.6, -5.0]) if kind == "spearman" else np.array([0, 2.4, -4.0])
        near["shield"] = euler(FL.T @ W, near.get("shield"))
        pose["shield"] = near["shield"] + tuple(FL.T @ (c - y * 2.2 - (wrist + FL @ piv)))
        out.append(K(t, pose, 0))
    if worst > 0.8:
        print("escudo %s: falta %.1f de braço" % (kind, worst))
    return anim(out, 12, 0.62, False, None, hide)


def shoot(keys, n, dur, hit, samples=28):
    """keys: body; B = mão do arco, a = mira, H = mão da corda: ("arco", puxada), ("costas", ponto no tronco)
    ou ("mundo", ponto); d = para onde a flecha aponta, com os mesmos três jeitos; s = corda solta (tremor)"""
    ease = {0: lambda f: f, 1: lambda f: f * f * (3 - 2 * f), 2: lambda f: f * f, 3: lambda f: 1 - (1 - f) ** 2}
    ts = sorted(set([round(k / samples, 4) for k in range(samples + 1)] + [k["t"] for k in keys]))
    out, near, worst = [], {}, 0
    for t in ts:
        i = 0
        while i < len(keys) - 2 and t >= keys[i + 1]["t"]:
            i += 1
        a, b = keys[i], keys[i + 1]
        f = ease[b.get("e", 1)](min(1, max(0, (t - a["t"]) / (b["t"] - a["t"]))))
        pose = {}
        for k in set(a["body"]) | set(b["body"]):
            u, v = [np.array(tuple(q["body"].get(k, ())) + (0,) * (6 - len(q["body"].get(k, ()))), float) for q in (a, b)]
            pose[k] = tuple(u + (v - u) * f)
        r, o = pose.get("root", (0,) * 6), pose.get("torso", (0,) * 6)
        Rr = rot(*r[:3])
        T, at = Rr @ rot(*o[:3]), Rr @ (np.array(HIP, float) + o[3:]) + np.array(r[3:])
        mix = lambda k, z=0: np.array(a.get(k, z), float) + (np.array(b.get(k, z), float) - np.array(a.get(k, z), float)) * f
        near["armL"], fl, FL, B, m1 = reach(T, at, 1, mix("B"), mix("pL", (-0.2, 0.7, -0.7)), near.get("armL"))
        pose["armL"], pose["foreL"] = near["armL"], (0, fl, 0)
        x = slerp(a["a"], b["a"], f)
        z = np.array(mix("up", (0, -0.12, 1)))
        z = unit(z - x * (z @ x))
        W = np.column_stack([x, np.cross(z, x), z])
        near["bow"] = euler(FL.T @ W, near.get("bow"))
        pose["bow"] = near["bow"]

        def place(k):
            w, p = k["H"]
            if w == "arco":
                return B + W @ np.array([-BOW_D - p, 0, BOW_Z])
            return at + T @ np.array(p, float) if w == "costas" else np.array(p, float)

        def point(k):
            w, p = k["d"]
            return x if w == "arco" else (T @ unit(p) if w == "costas" else unit(p))
        H = place(a) * (1 - f) + place(b) * f
        near["armR"], fr, FR, hand, m2 = reach(T, at, -1, H, mix("pR", (-0.6, -0.8, 0.1)), near.get("armR"))
        pose["armR"], pose["foreR"] = near["armR"], (0, fr, 0)
        d = slerp(point(a), point(b), f)
        q = np.array([0, 0, 1.0])
        q = unit(q - d * (q @ d)) if abs(d[2]) < 0.98 else unit(np.array([1.0, 0, 0]) - d * d[0])
        near["arrow"] = euler(FR.T @ np.column_stack([d, np.cross(q, d), q]), near.get("arrow"))
        pose["arrow"] = near["arrow"]
        if a["H"][0] == "arco" and b["H"][0] == "arco":
            n0 = W.T @ (hand - B)
            nock = (min(-BOW_D, n0[0]), n0[2])
        else:
            nock = (-BOW_D - float(mix("s")), BOW_Z)
        pose.update(bow_bend(nock))
        worst = max(worst, m1, m2)
        out.append(K(t, pose, 0, [] if t < hit else ["arrow"]))
    if worst > 0.6:
        print("tiro: falta %.1f de braço" % worst)
    return anim(out, n, dur, False, hit, ["arrow"])


TOOLS = ["axe", "pick", "hammer", "sickle", "basket", "bwood", "bstone", "biron", "bfood", "bwheat"]


def carry_pose(res):
    """como o camponês segura cada carga"""
    if res == "wood":
        # cotovelo alto na frente, a mão passa por cima da tora e puxa para o ombro; o corpo compensa o peso
        return {"armR": (-10, -118, 0), "foreR": (0, -84, 0), "armL": (12, 6, 0), "foreL": (0, -26, 0), "torso": (4, 7, 4), "head": (6, -4, 6)}
    if res == "wheat":
        return {"armR": (0, -138, 14), "foreR": (0, -44, 0), "armL": (0, -26, 0), "foreL": (0, -30, 0), "torso": (0, 5, 0)}
    z = 0 if res == "stone" else 6
    return {"armL": (0, -38 + z, -10), "foreL": (0, -56 - z, 22), "armR": (0, -38 + z, 10), "foreR": (0, -56 - z, -22), "torso": (0, 4, 0)}


def steps(base, amp=30, arms=True, lean=3, bob=1.1):
    """passo completo em 8 poses: contato, apoio, passagem e impulso de cada perna"""
    ks = []
    for k in range(9):
        t = k / 8
        a = math.sin(t * 2 * PI)
        c = math.cos(t * 2 * PI)
        p = dict(base)
        p["legL"] = (0, -a * amp, 0)
        p["legR"] = (0, a * amp, 0)
        # a canela dobra só na perna que vem de trás para a frente
        p["shinL"] = (0, max(0, c) * amp * 1.55 + 6, 0)
        p["shinR"] = (0, max(0, -c) * amp * 1.55 + 6, 0)
        if arms:
            p["armL"] = (4, a * amp * 0.85, 0)
            p["armR"] = (-4, -a * amp * 0.85, 0)
            p["foreL"] = (0, -18 - max(0, -a) * 22, 0)
            p["foreR"] = (0, -18 - max(0, a) * 22, 0)
        tb = base.get("torso", (0, 0, 0))
        p["torso"] = (tb[0], tb[1] + lean, tb[2] + a * 5)
        p["head"] = (0, -lean * 0.6, -a * 4)
        p["root"] = (0, 0, 0, 0, 0, abs(c) * bob - bob * 0.8)
        ks.append(K(t, p, 0))
    return ks


def spear_up(s=-50, e=-64):
    """lança em pé ao lado do corpo"""
    return {"armR": (-6, s, 0), "foreR": (0, e, 0), "spear": (0, -90 - s - e, 0)}


def base_of(kind):
    b = {"armL": (5, -4, 0), "armR": (-5, -4, 0), "foreL": (0, -14, 0), "foreR": (0, -14, 0), "shinL": (0, 4, 0), "shinR": (0, 4, 0), "legL": (3, -2, 0), "legR": (-3, -2, 0)}
    if kind == "spearman":
        b.update(spear_up())
        b.update({"armL": (8, -20, 0), "foreL": (0, -62, 10)})
    elif kind == "swordsman":
        b.update({"armR": (-8, -16, 0), "foreR": (0, -46, 0), "sword": (0, -4, 0), "armL": (8, -22, 0), "foreL": (0, -60, 8)})
    elif kind == "archer":
        b.update({"armL": (7, -18, 0), "foreL": (0, -32, 0), "bow": (0, 44, 0)})
    return b


def bow_hold(fl, ba):
    """arco na vertical em qualquer altura do braço"""
    return {"armL": (0, ba, 0), "foreL": (0, fl, 0), "bow": (0, -ba - fl, 0)}


def anims_humanoid(kind):
    A = {}
    H = [t for t in TOOLS] if kind == "peasant" else (["arrow"] if kind == "archer" else [])
    B = base_of(kind)

    def hide(*show):
        return [h for h in H if h not in show]

    # parado: respira, muda o peso de perna
    up = mg(B, {"torso": (0, 1.2, 0, 0, 0, 0.35), "head": (0, -1, 3)})
    side = mg(B, {"torso": (2.4, 0.4, -2, 0, 0.5, -0.2), "head": (-1.5, 0, -3), "legL": (5, -4, 0), "shinL": (0, 10, 0)})
    A["idle"] = anim([K(0, B), K(0.25, up), K(0.5, side), K(0.75, mg(side, {"torso": (2.4, 1.6, -2, 0, 0.5, 0.1)})), K(1, B)], 14, 4.2, True, None, hide())
    if kind == "spearman":
        wb = mg(B, spear_up(-34, -78))
        A["walk"] = anim(steps(wb, 28, False), 12, 0.95, True, None, hide())
    elif kind == "swordsman":
        A["walk"] = anim(steps(B, 27, False), 12, 1.0, True, None, hide())
    elif kind == "archer":
        ks = steps(B, 30, True)
        for k in ks:
            k["pose"].update({"armL": (7, -16, 0), "foreL": (0, -40, 0), "bow": (0, 50, 0)})
        A["walk"] = anim(ks, 12, 0.9, True, None, hide())
    else:
        A["walk"] = anim(steps(B, 30, True), 12, 0.9, True, None, hide())

    # ataques: preparo, golpe acelerando, impacto em 'hit', recuperação
    st = {"legL": (3, -22, 0), "shinL": (0, 16, 0), "legR": (-3, 16, 0), "shinR": (0, 10, 0)}
    if kind == "spearman":
        g = mg(B, st, {"armL": (6, -46, 0), "foreL": (0, -54, 6), "torso": (0, 6, -22), "head": (0, -2, 18)})
        back = mg(g, {"torso": (0, 0, -40), "head": (0, 2, 36), "legR": (-3, 24, 0), "shinR": (0, 22, 0)})
        thr = mg(g, {"torso": (0, 16, 12, 3, 0, -1), "head": (0, -10, -10), "legL": (3, -36, 0), "shinL": (0, 32, 0), "legR": (-3, 32, 0), "armL": (10, -34, 10)})
        # a estocada corre em linha reta: a mão recua e avança, a ponta não sai do alvo
        P = {"b": (0, 0, -1), "sl": 12, "pR": (-0.7, -0.6, -0.1)}
        rest = dict(P, body=g, G=(6, -10, 33), d=(0.985, 0.08, 0.1))
        A["attack"] = work("estocada", "spear", [dict(rest, t=0), dict(P, t=0.34, body=back, G=(-6, -11, 35), d=(0.99, 0.12, 0.02)), dict(P, t=0.48, e=2, body=thr, G=(18, -6, 36), d=(0.995, 0.06, -0.02)),
                                                 dict(P, t=0.58, body=thr, G=(17.5, -6, 35.5), d=(0.995, 0.06, -0.03)), dict(P, t=0.78, body=g, G=(4, -10, 33), d=(0.985, 0.08, 0.08)), dict(rest, t=1)], 18, 0.95, 0.48, hide(), 16, False)
    elif kind == "swordsman":
        g = mg(B, st, {"armR": (-10, -40, 0), "foreR": (0, -70, 0), "sword": (0, 40, 0), "armL": (4, -52, 0), "foreL": (0, -50, 4), "torso": (0, 5, -14)})
        up_ = mg(g, {"torso": (0, -7, -32), "head": (0, 6, 26), "armL": (4, -60, 6), "legR": (-3, 20, 0)})
        dn = mg(g, {"torso": (0, 19, 16, 2, 0, -1), "head": (0, -12, -12), "legL": (3, -34, 0), "shinL": (0, 32, 0), "legR": (-3, 26, 0), "armL": (14, -30, 0)})
        end = mg(dn, {"torso": (0, 21, 28, 2, 0, -1), "head": (0, -13, -20)})
        # corte na diagonal, do ombro direito para o quadril esquerdo, com o fio na frente o caminho todo
        rest = {"body": g, "G": (13, -9, 31), "d": (0.5, 0.12, 0.85), "b": (0.85, 0, -0.5)}
        A["attack"] = work("corte", "sword", [dict(rest, t=0), {"t": 0.33, "body": up_, "G": (-3, -12, 49), "d": (-0.6, -0.2, 0.77), "b": (0.77, -0.1, 0.6)},
                                              {"t": 0.43, "e": 2, "body": mg(g, {"torso": (0, 6, -8, 1, 0, 0), "head": (0, -4, 6)}), "G": (12, -10, 47), "d": (0.45, -0.3, 0.84), "b": (0.85, 0.3, -0.4)},
                                              {"t": 0.48, "e": 0, "body": dn, "G": (18, -3, 38), "d": (0.95, 0.1, 0.28), "b": (0.2, 0.4, -0.9)},
                                              {"t": 0.6, "e": 3, "body": end, "G": (13, 5, 26), "d": (0.68, 0.64, -0.36), "b": (-0.2, 0.6, -0.78)}, dict(rest, t=1)], 20, 1.0, 0.48, hide(), 20, False)
    elif kind == "archer":
        low = mg(B, {"root": (0, 0, -20), "torso": (0, 2, -14), "head": (0, 4, 30), "legL": (6, -14, 0), "shinL": (0, 10, 0), "legR": (-8, 10, 0), "shinR": (0, 8, 0)})
        mid = mg(low, {"root": (0, 0, -30), "torso": (0, 1, -8), "head": (0, 10, 34)})
        aim = mg(low, {"root": (0, 0, -44), "torso": (-3, -5, -32), "head": (0, 2, 74), "legL": (10, -16, 0), "legR": (-12, 14, 0)})
        soft = mg(aim, {"torso": (-1, -3, -30), "head": (0, 0, 72)})
        up12 = (0.972, 0, 0.235)
        pull = (-0.8, -0.35, 0.5)                                  # cotovelo alto e para trás na puxada
        quiver, down = ("costas", (-6.4, -4.6, 21)), ("costas", (0.1, 0.28, -0.95))
        q0 = {"body": low, "B": (15, 2, 34), "a": (0.93, 0.22, -0.3), "H": quiver, "d": down, "pR": (0.2, -0.9, 0.6)}
        full = {"body": aim, "B": (21, -3, 46), "a": up12, "H": ("arco", 12), "d": ("arco", 0), "pR": pull}
        gone = dict(full, body=soft, d=("mundo", up12), H=("mundo", (-2.5, -6.5, 45.5)))
        A["attack"] = shoot([dict(q0, t=0), dict(q0, t=0.1, H=("costas", (-2.5, -11, 27.5)), d=("costas", (0.3, -0.12, -0.94))),
                             dict(q0, t=0.18, body=mid, B=(16, 0, 36), H=("mundo", (6.5, -11.5, 43.5)), d=("mundo", (0.84, 0.16, -0.5)), pR=(-0.2, -1, 0.1)),
                             dict(full, t=0.26, body=mid, B=(17, -1, 38), a=(0.98, 0, -0.18), H=("arco", 0), pR=(-0.3, -1, -0.1)),
                             dict(full, t=0.31, body=mid, B=(17.5, -1, 39), a=(0.99, 0, -0.1), H=("arco", 0.6), pR=(-0.4, -0.9, 0)),
                             dict(full, t=0.48), dict(full, t=0.575, H=("arco", 12.6)),
                             dict(gone, t=0.59, e=0, s=0), dict(gone, t=0.602, e=0, s=-1.4), dict(gone, t=0.616, e=0, s=1.1), dict(gone, t=0.632, e=0, s=-0.7), dict(gone, t=0.65, e=0, s=0.3), dict(gone, t=0.67, e=0, s=0),
                             dict(gone, t=0.72, B=(21, -3, 45)), dict(q0, t=0.88, H=("costas", (1, -13, 23)), d=down), dict(q0, t=1)], 30, 1.74, 0.575)
    else:
        g = mg(B, st, {"torso": (0, 5, -12), "armL": (6, -30, 0), "foreL": (0, -50, 0)})
        wind = mg(g, {"torso": (0, -6, -26), "head": (0, 4, 18), "armL": (6, -52, 0)})
        blow = mg(g, {"torso": (0, 18, 14), "head": (0, -10, -8), "armL": (10, 10, 0), "legL": (3, -30, 0), "shinL": (0, 26, 0)})
        rest = {"body": g, "G": (12, -9, 33), "d": (0.5, 0.1, 0.86), "b": (0.86, 0, -0.5)}
        A["attack"] = work("attack", "hammer", [dict(rest, t=0), {"t": 0.34, "body": wind, "G": (-1, -9, 50), "d": (-0.62, -0.1, 0.78), "b": (0.78, 0, 0.62)},
                                                {"t": 0.42, "e": 2, "body": mg(g, {"torso": (0, 6, -6), "armL": (8, -20, 0)}), "G": (12, -8, 49), "d": (0.45, 0, 0.89), "b": (0.89, 0, -0.45)},
                                                {"t": 0.48, "e": 0, "body": blow, "G": (18, -4, 35), "d": (0.97, 0.1, 0.1), "b": (0.1, 0, -0.97)},
                                                {"t": 0.62, "e": 3, "body": blow, "G": (17, -3, 30), "d": (0.94, 0.12, -0.3), "b": (-0.3, 0, -0.94)}, dict(rest, t=1)], 16, 1.0, 0.48, hide("hammer"), 16, False)

    if kind == "peasant":
        wide = {"legL": (5, -16, 0), "shinL": (0, 14, 0), "legR": (-5, 14, 0), "shinR": (0, 12, 0)}
        # machado: o tronco da pessoa gira, a lâmina dá a volta pelo lado direito e entra de fio na árvore
        dn = mg(B, wide, {"torso": (0, 17, 16), "head": (0, -8, -12), "legL": (5, -26, 0), "shinL": (0, 24, 0)})
        up_ = mg(B, wide, {"torso": (0, -2, -50), "head": (0, 4, 44), "legL": (5, -10, 0), "shinL": (0, 10, 0), "legR": (-5, 8, 0), "shinR": (0, 14, 0)})
        md = mg(B, wide, {"torso": (0, 8, -16), "head": (0, -2, 16), "legL": (5, -20, 0), "shinL": (0, 18, 0)})
        bite = {"body": dn, "G": (13.6, -0.5, 25.5), "d": (0.94, -0.3, -0.14), "b": (0.28, 0.94, -0.2), "l": -3, "sl": 0}
        back = {"body": up_, "G": (2, -13, 37), "d": (-0.6, -0.5, 0.62), "b": (0.5, -0.8, -0.2), "l": -2.5, "sl": 6}
        A["chop"] = work("chop", "axe", [dict(bite, t=0), dict(bite, t=0.08, G=(13, -2.5, 26), d=(0.92, -0.36, -0.06)),
                                         {"t": 0.28, "body": md, "G": (11, -12, 31), "d": (0.3, -0.85, 0.42), "b": (0.9, 0.35, -0.2), "l": -3, "sl": 3},
                                         dict(back, t=0.47), dict(back, t=0.54, G=(1, -13, 38)),
                                         {"t": 0.65, "e": 2, "body": md, "G": (12, -11, 31), "d": (0.35, -0.9, 0.22), "b": (0.9, 0.35, -0.2), "l": -3, "sl": 2},
                                         dict(bite, t=0.72, e=0), dict(bite, t=1)], 18, 1.35, 0.72, hide("axe"), 24)
        # picareta: sobe por cima da cabeça com a mão direita perto do ferro, desce com as duas no fim do cabo
        low = mg(B, {"torso": (0, 36, 0), "head": (0, -22, 0), "legL": (5, -34, 0), "shinL": (0, 38, 0), "legR": (-5, 4, 0), "shinR": (0, 30, 0), "root": (0, 0, 0, 0, 0, -2.4)})
        top = mg(B, wide, {"torso": (0, -10, 0), "head": (0, 4, 0)})
        mid = mg(B, wide, {"torso": (0, 8, 0), "head": (0, -6, 0), "legL": (5, -22, 0), "shinL": (0, 22, 0)})
        hitp = {"body": low, "G": (17, -1.5, 20.5), "d": (0.97, 0.05, -0.1), "b": (-0.1, 0, -0.99), "l": -3, "sl": 0}
        high = {"body": top, "G": (0, -3, 53), "d": (-0.72, 0.1, 0.68), "b": (0.68, 0, 0.72), "l": -1, "sl": 5}
        A["mine"] = work("mine", "pick", [dict(hitp, t=0), dict(hitp, t=0.1, G=(16, -1.5, 22), d=(0.96, 0.05, 0.1)),
                                          {"t": 0.28, "body": mid, "G": (14, -4, 40), "d": (0.5, 0.05, 0.86), "b": (0.86, 0, -0.5), "l": -3, "sl": 3},
                                          dict(high, t=0.46), dict(high, t=0.55, G=(-0.5, -3, 53.5)),
                                          {"t": 0.65, "e": 2, "body": mid, "G": (13, -3, 47), "d": (0.42, 0.05, 0.9), "b": (0.9, 0, -0.42), "l": -3, "sl": 2},
                                          dict(hitp, t=0.72, e=0), dict(hitp, t=1)], 18, 1.35, 0.72, hide("pick"), 24)
        # martelo: ajoelhado, a esquerda firma a peça e a cabeça do martelo desce reta
        kn = mg(B, {"legL": (4, -84, 0), "shinL": (0, 88, 0), "legR": (-4, 6, 0), "shinR": (0, 84, 0), "root": (0, 0, 0, 0, 0, -11.6), "torso": (0, 26, 2), "head": (0, -4, 0)})
        ku = mg(kn, {"torso": (0, 22, -14), "head": (0, 0, 12)})
        nail = {"body": kn, "G": (14, -4, 15.5), "d": (0.98, 0.2, 0.04), "b": (0.04, 0, -1), "l": (17, 4.5, 13.5)}
        A["build"] = work("build", "hammer", [dict(nail, t=0), dict(nail, t=0.1, G=(13.5, -4, 17), d=(0.94, 0.15, 0.3), b=(0.3, 0, -0.94)),
                                              {"t": 0.45, "body": ku, "G": (7, -12.5, 31), "d": (-0.25, -0.12, 0.96), "b": (0.96, 0, 0.25), "l": (17, 4.5, 13.5)},
                                              {"t": 0.52, "body": ku, "G": (6.5, -12.5, 31.5), "d": (-0.32, -0.12, 0.94), "b": (0.94, 0, 0.32), "l": (17, 4.5, 13.5)},
                                              {"t": 0.64, "e": 2, "body": mg(kn, {"torso": (0, 24, -4)}), "G": (13, -7, 27), "d": (0.62, 0.08, 0.78), "b": (0.78, 0, -0.62), "l": (17, 4.5, 13.5)},
                                              dict(nail, t=0.7, e=0), dict(nail, t=1)], 14, 0.9, 0.7, hide("hammer"), 18)
        # foice no trigo: a esquerda junta as hastes, a lâmina deitada passa da direita para a esquerda bem na frente
        bd = mg(B, {"torso": (0, 56, -8), "head": (0, -34, 4), "legL": (6, -42, 0), "shinL": (0, 50, 0), "legR": (-6, -12, 0), "shinR": (0, 48, 0), "root": (0, 0, 0, 0, 0, -5)})
        bu = mg(bd, {"torso": (0, 42, 6), "head": (0, -26, -4)})
        r0 = {"body": bd, "G": (17, -15, 15), "d": (0.82, -0.42, -0.38), "b": (-0.42, -0.85, 0.2), "l": (22, 3, 15), "pR": (-0.3, -0.7, 0.6), "pL": (-0.3, 0.8, 0.5)}
        r1 = dict(r0, G=(20, -5, 13.5), d=(0.9, -0.05, -0.42), b=(-0.05, -0.98, 0.1))
        r2 = dict(r0, G=(16, 4, 14.5), d=(0.86, 0.4, -0.32), b=(0.4, -0.9, 0.1), l=(20, 6, 15.5), body=mg(bd, {"torso": (0, 54, 8)}))
        r3 = dict(r0, G=(15, -3, 21), d=(0.86, 0.1, 0.1), b=(0, -0.9, 0.4), l=(13, 7, 20), body=bu)
        r4 = dict(r0, G=(15, -15, 20), d=(0.82, -0.4, -0.1), l=(18, 5, 17), body=mg(bu, {"torso": (0, 46, -6)}))
        A["farm"] = work("farm", "sickle", [dict(r0, t=0), dict(r1, t=0.18, e=2), dict(r2, t=0.32, e=0), dict(r3, t=0.6), dict(r4, t=0.84), dict(r0, t=1)], 18, 1.8, 0.18, hide("sickle"), 20)
        # frutas: agachado diante da moita, uma mão de cada vez colhe e larga no cesto
        cr = mg(B, {"torso": (0, 46, 0), "head": (0, -30, 0), "legL": (7, -58, 0), "shinL": (0, 76, 0), "legR": (-7, -26, 0), "shinR": (0, 78, 0), "root": (0, 0, 0, 0, 0, -8)})
        cR, cL = mg(cr, {"torso": (0, 48, 12), "head": (0, -30, -14)}), mg(cr, {"torso": (0, 48, -12), "head": (0, -30, 14)})
        box_ = lambda y: (11.5, y, 12)
        P = {"pR": (-0.2, -0.9, 0.3), "pL": (-0.2, 0.9, 0.3)}
        A["forage"] = work("forage", None, [dict(P, t=0, body=cR, G=(25.5, -5, 17), l=box_(1.5)), dict(P, t=0.08, body=cR, G=(26, -4, 19), l=box_(2)), dict(P, t=0.16, body=cR, G=(21.5, -4, 18), l=(15, 4, 15)),
                                            dict(P, t=0.34, body=cr, G=box_(-1.5), l=(19, 6, 19)), dict(P, t=0.5, body=cL, G=box_(-1.5), l=(25.5, 5, 17)), dict(P, t=0.58, body=cL, G=box_(-2), l=(26, 4, 19)),
                                            dict(P, t=0.66, body=cL, G=(15, -4, 15), l=(21.5, 4, 18)), dict(P, t=0.84, body=cr, G=(19, -6, 19), l=box_(1.5)), dict(P, t=1, body=cR, G=(25.5, -5, 17), l=box_(1.5))],
                           18, 2.4, 0.08, hide("basket"), 20)
        for k in A["forage"]["keys"]:
            k["pose"]["basket"] = (0, 0, 0, 0, 0, 8)
        for res in ("wood", "stone", "iron", "food", "wheat"):
            A["carry_" + res] = anim(steps(mg(B, carry_pose(res)), 24, False, 4), 12, 1.0, True, None, hide("b" + res))

    # gestos de quem está parado
    l = mg(B, {"head": (0, -3, 42), "torso": (0, 0, 10)})
    r = mg(B, {"head": (0, -3, -40), "torso": (0, 0, -9)})
    A["fid1"] = anim([K(0, B), K(0.18, l), K(0.42, l), K(0.6, r), K(0.84, r), K(1, B)], 20, 3.4, False, None, hide())
    if kind == "peasant":
        s = mg(B, {"armL": (20, -168, 0), "armR": (-20, -168, 0), "foreL": (0, -30, 0), "foreR": (0, -30, 0), "torso": (0, -12, 0), "head": (0, -18, 0)})
        A["fid2"] = anim([K(0, B), K(0.3, s), K(0.62, mg(s, {"torso": (0, -14, 5)})), K(1, B)], 18, 2.8, False, None, hide())
        w1 = mg(B, {"armR": (-4, -108, 8), "foreR": (0, -118, 10), "head": (0, 10, 0), "torso": (0, 5, 0)})
        A["fid3"] = anim([K(0, B), K(0.28, w1), K(0.5, mg(w1, {"armR": (-4, -108, 40)})), K(0.7, w1), K(1, B)], 18, 2.4, False, None, hide())
    elif kind == "spearman":
        lift = mg(B, spear_up(-62, -60), {"spear": (0, 32, 0, 0, 0, 0)})
        A["fid2"] = anim([K(0, B), K(0.4, lift), K(0.5, B, 2), K(0.62, lift), K(0.72, B, 2), K(1, B)], 18, 2.2, False, None, hide())
        ln = mg(B, {"torso": (-5, 6, -8, 1, -1, -0.6), "head": (6, 8, 0), "legL": (4, -18, 0), "shinL": (0, 22, 0)})
        A["fid3"] = anim([K(0, B), K(0.3, ln), K(0.7, ln), K(1, B)], 16, 3.4, False, None, hide())
    elif kind == "swordsman":
        i1 = mg(B, {"armR": (4, -58, 26), "foreR": (0, -72, 0), "sword": (0, -6, 0), "head": (0, 10, -16), "torso": (0, 2, -4)})
        A["fid2"] = anim([K(0, B), K(0.3, i1), K(0.5, mg(i1, {"sword": (90, -6, 0)})), K(0.7, i1), K(1, B)], 20, 3.0, False, None, hide())
        sh = mg(B, {"armL": (4, -58, -10), "foreL": (0, -66, 0), "head": (0, 8, 18)})
        A["fid3"] = anim([K(0, B), K(0.25, sh), K(0.4, mg(sh, {"foreL": (0, -76, 0)})), K(0.55, sh), K(1, B)], 18, 2.6, False, None, hide())
    elif kind == "archer":
        p = mg(B, bow_hold(-20, -60), {"armR": (0, -62, 26), "foreR": (0, -54, 16), "head": (0, 8, 4)})
        A["fid2"] = anim([K(0, B), K(0.3, p), K(0.45, mg(p, {"armR": (0, -54, 14), "foreR": (0, -80, 10)})), K(0.52, p, 2), K(0.75, p), K(1, B)], 18, 2.8, False, None, hide())
        q = mg(B, {"armR": (-12, -156, 0), "foreR": (0, -92, 0), "head": (0, 2, -34), "torso": (0, 2, -8)})
        A["fid3"] = anim([K(0, B), K(0.35, q), K(0.65, q), K(1, B)], 16, 2.6, False, None, hide())
    if kind in ("spearman", "swordsman"):
        A["guard"] = guard(kind, B, hide())
    # queda: dobra os joelhos, tomba de costas e fica
    f1 = mg(B, {"legL": (0, -40, 0), "shinL": (0, 84, 0), "legR": (0, -22, 0), "shinR": (0, 80, 0), "root": (0, 0, 0, 0, 0, -10), "torso": (0, 20, 0), "head": (0, 24, 0), "armL": (20, -30, 0), "armR": (-20, -10, 0)})
    f2 = mg(B, {"root": (0, -88, 8, 4, 0, 4.6), "legL": (6, -10, 0), "shinL": (0, 14, 0), "legR": (-8, -24, 0), "shinR": (0, 40, 0), "armL": (62, -6, 0), "foreL": (0, -20, 0), "armR": (-70, -20, 0), "foreR": (0, -30, 0), "head": (0, 6, 34), "torso": (0, -2, 0)})
    A["dead"] = anim([K(0, B), K(0.4, f1), K(0.8, f2, 2), K(0.88, mg(f2, {"root": (0, -86, 8, 4, 0, 5.4)})), K(1, f2)], 14, 0.9, False, None, hide())
    return A


def anims_knight():
    A = {}
    B = {"legL": (20, -58, 0), "shinL": (0, 52, 0), "legR": (-20, -58, 0), "shinR": (0, 52, 0), "armR": (-8, -14, 0), "foreR": (0, -50, 0), "sword": (0, -30, 0), "armL": (8, -30, 0), "foreL": (0, -50, 0)}
    b1 = mg(B, {"hneck": (0, 4, 0), "hhead": (0, 4, 0), "htail": (6, 0, 0), "torso": (0, 1, 0)})
    b2 = mg(B, {"hneck": (0, -2, 5), "htail": (-8, 6, 0), "hBL": (0, -8, 0), "kBL": (0, 18, 0)})
    A["idle"] = anim([K(0, B), K(0.25, b1), K(0.5, B), K(0.75, b2), K(1, B)], 14, 4.6)
    # galope: as patas traseiras empurram, as dianteiras alcançam, corpo balança
    ks = []
    for k in range(9):
        t = k / 8
        p = dict(B)
        for n, ph, amp in (("FL", 0.0, 44), ("FR", 0.12, 44), ("BL", 0.5, 40), ("BR", 0.62, 40)):
            a = math.sin((t + ph) * 2 * PI)
            c = math.cos((t + ph) * 2 * PI)
            p["h" + n] = (0, -a * amp, 0)
            p["k" + n] = (0, max(0, c) * 72 + 4, 0)
        a = math.sin(t * 2 * PI)
        p["hbody"] = (0, -a * 5, 0, 0, 0, math.cos(t * 2 * PI) * 2.2 + 1.4)
        p["hneck"] = (0, 18 + math.sin((t + 0.15) * 2 * PI) * 8, 0)
        p["hhead"] = (0, -6, 0)
        p["htail"] = (math.sin(t * 2 * PI) * 10, 38 + a * 10, 0)
        p["torso"] = (0, 10 + math.sin((t + 0.3) * 2 * PI) * 5, 0)
        p["head"] = (0, -8, 0)
        p["armR"] = (-10, -20 - a * 6, 0)
        ks.append(K(t, p, 0))
    A["walk"] = anim(ks, 14, 0.62)
    g = mg(B, {"torso": (0, 4, -12)})
    up_ = mg(g, {"torso": (-5, -8, -34), "head": (0, 4, 28), "hneck": (0, -10, 0), "hFL": (0, -30, 0), "kFL": (0, 60, 0), "armL": (8, -48, 0)})
    dn = mg(g, {"torso": (-14, 20, 14), "head": (0, -8, -10), "hneck": (0, 12, 8), "armL": (12, -24, 0)})
    en = mg(g, {"torso": (-16, 20, -10), "head": (0, -8, 12), "hneck": (0, 8, 6), "armL": (12, -20, 0)})
    # de cima do cavalo: a espada sobe atrás do ombro e desce pelo lado direito, rente ao pescoço do animal
    rest = {"body": g, "G": (13, -11, 52), "d": (0.6, 0.05, 0.8), "b": (0.8, 0, -0.6)}
    A["attack"] = work("cavaleiro", "sword", [dict(rest, t=0), {"t": 0.34, "body": up_, "G": (-5, -14, 70), "d": (-0.55, -0.25, 0.8), "b": (0.8, -0.1, 0.55)},
                                              {"t": 0.43, "e": 2, "body": mg(g, {"torso": (-10, 8, -10)}), "G": (10, -15, 67), "d": (0.5, -0.2, 0.84), "b": (0.84, 0.1, -0.5)},
                                              {"t": 0.48, "e": 0, "body": dn, "G": (14.5, -13, 51), "d": (0.88, 0.06, -0.47), "b": (-0.47, 0.05, -0.88)},
                                              {"t": 0.62, "e": 3, "body": en, "G": (4, -15.5, 47), "d": (-0.1, -0.25, -0.96), "b": (-0.95, 0, 0.1)},
                                              {"t": 0.8, "body": g, "G": (6, -15, 46), "d": (0.5, -0.35, 0.3), "b": (0.4, 0, -0.9)}, dict(rest, t=1)], 20, 1.1, 0.48, (), 20, False, (-1, 0, 45.6))
    z = mg(B, {"hneck": (0, 74, 0), "hhead": (0, 10, 0), "head": (0, 12, 0), "armL": (8, -44, 0), "foreL": (0, -30, 0)})
    A["fid1"] = anim([K(0, B), K(0.26, z), K(0.4, mg(z, {"hhead": (0, 18, 0)})), K(0.52, z), K(0.64, mg(z, {"hhead": (0, 18, 0)})), K(0.74, z), K(1, B)], 22, 4.4, False)
    t1 = mg(B, {"hneck": (14, -14, 0), "hhead": (0, -8, 0), "htail": (26, 12, 0), "hFL": (0, -52, 0), "kFL": (0, 74, 0)})
    t2 = mg(B, {"hneck": (-14, -10, 0), "hhead": (0, 12, 0), "htail": (-26, 12, 0), "hFL": (0, 12, 0), "kFL": (0, 10, 0)})
    A["fid2"] = anim([K(0, B), K(0.2, t1), K(0.36, t2), K(0.52, t1), K(0.68, t2), K(1, B)], 22, 2.6, False)
    l = mg(B, {"head": (0, 0, 40), "torso": (0, 0, 12)})
    r = mg(B, {"head": (0, 0, -40), "torso": (0, 0, -12)})
    A["fid3"] = anim([K(0, B), K(0.2, l), K(0.42, l), K(0.62, r), K(0.84, r), K(1, B)], 20, 3.4, False)
    f1 = mg(B, {"hFL": (0, -60, 0), "kFL": (0, 110, 0), "hFR": (0, -50, 0), "kFR": (0, 110, 0), "hbody": (0, 24, 0, 4, 0, -10), "hneck": (0, 30, 0), "torso": (0, 30, 0)})
    f2 = mg(B, {"root": (86, 0, 0, 0, 14, 8), "hneck": (0, 44, 0), "hFL": (0, -30, 0), "kFL": (0, 40, 0), "hBL": (0, 26, 0), "kBL": (0, 30, 0), "torso": (0, 20, 30), "armR": (-40, -70, 0), "head": (0, 10, 20)})
    A["dead"] = anim([K(0, B), K(0.45, f1), K(0.9, f2, 2), K(1, f2)], 14, 1.0, False)
    return A


WH = ("wFL", "wFR", "wBL", "wBR")


def stand(p, name, at, r=(0, 0, 0), off=(0, 0, 0), left=None, right=None, near=None, step=0.0, crouch=0.0):
    """põe um homem da guarnição na pose: r = giro do corpo, off = passo para o lado, left/right = onde
    ficam as mãos no mundo (sem isso os braços caem soltos). As pernas continuam de pé sob o corpo"""
    T = rot(*r)
    o = np.array([at[0] + off[0], at[1] + off[1], 25 + off[2] - crouch])
    p[name] = tuple(r) + (off[0], off[1], off[2] - crouch)
    miss = 0
    for s, n, H in ((1, "a", left), (-1, "b", right)):
        if H is None:
            p[name + "r" + n], p[name + "f" + n] = (s * 4, -8 - r[1] * 0.8, 0), (0, -18, 0)
            if near is not None:
                near.pop(name + n, None)
        else:
            e, b, _, _, m = reach(T, o, s, H, T @ np.array([-0.5, s * 0.8, -0.5]), None if near is None else near.get(name + n), (1, 7, 14.6), 8.2, 9.0)
            p[name + "r" + n], p[name + "f" + n] = e, (0, b, 0)
            miss = max(miss, m)
            if near is not None:
                near[name + n] = e
    # as pernas desfazem a inclinação do tronco (giram junto só no prumo)
    q = rot(*r).T @ rot(0, 0, r[2])
    for s, n in ((1, "a"), (-1, "b")):
        bend = math.degrees(math.acos(max(-1, min(1, 1 - crouch / 25))))
        p[name + "l" + n] = euler(q @ rot(0, s * (step + bend), 0))
    return miss


def wheel_turn(p, t):
    # seis raios: 1/6 de volta já fecha o ciclo
    for w in WH:
        p[w] = (0, t * 120, 0)


def swing(a):
    """tronco pendurado: as cordas giram, o tronco anda junto sem inclinar (a > 0 = para trás)"""
    r = math.radians(a)
    return {"ropeF": (0, a, 0), "ropeB": (0, a, 0), "log": (0, 0, 0, -math.sin(r) * 40, 0, (1 - math.cos(r)) * 40)}


def anims_ram():
    A = {}
    POS = {"m1": (-27, 10.5), "m2": (-4, -10.5)}

    def crewed(a, lean, step=0.0, near=None, crouch=6.5):
        """o tronco no balanço 'a' e os dois homens com as mãos na sua travessa"""
        p = swing(a)
        lx, lz = p["log"][3], p["log"][5]
        w = 0
        for k, n in enumerate(("m1", "m2")):
            s = 1 if n == "m1" else -1
            x = GRIP[k] + lx
            L, R_ = (x, s * 12.4, 32 + lz), (x, s * 8.4, 32 + lz)
            if s < 0:
                L, R_ = R_, L
            w = max(w, stand(p, n, POS[n], (0, lean, 0), (lx * 0.55, 0, 0), L, R_, near, step, crouch))
        if w > 1:
            print("aríete: falta %.1f de braço" % w)
        return p
    rest = crewed(3, 25)
    sway = crewed(-2, 27)
    A["idle"] = anim([K(0, rest), K(0.5, sway), K(1, rest)], 10, 3.6)
    ks = []
    for k in range(9):
        t = k / 8
        a = math.sin(t * 2 * PI)
        p = crewed(a * 4, 33, 0, None, 3)
        p["frame"] = (0, 0, 0, 0, 0, abs(a) * 0.5)
        for s, n in ((1, "m1"), (-1, "m2")):
            p[n + "la"], p[n + "lb"] = (0, -33 - s * a * 27, 0), (0, -33 + s * a * 27, 0)
        wheel_turn(p, t)
        ks.append(K(t, p, 0))
    A["walk"] = anim(ks, 12, 1.1)
    # o tronco recua devagar nas cordas e volta com tudo: o dano sai no 'hit'
    ks, near = [], {}
    pts = [(0, 3), (0.42, 31), (0.5, 31.5), (0.62, -28), (0.7, -2), (0.78, 12), (0.89, -4), (1, 3)]
    for k in range(25):
        t = k / 24
        i = 0
        while i < len(pts) - 2 and t >= pts[i + 1][0]:
            i += 1
        (t0, a0), (t1, a1) = pts[i], pts[i + 1]
        f = (t - t0) / (t1 - t0)
        f = f * f if abs(t1 - 0.62) < 1e-6 else (1 - (1 - f) ** 2 if t0 == 0.62 else f * f * (3 - 2 * f))
        a = a0 + (a1 - a0) * f
        p = crewed(a, 25 - a * 0.42, a * 0.3, near)
        # a batida sacode a armação
        q = math.exp(-(t - 0.62) * 22) if t >= 0.62 else 0
        p["frame"] = (0, 1.6 * q * math.cos((t - 0.62) * 60), 0, 2.2 * q, 0, 0)
        ks.append(K(t, p, 0))
    A["attack"] = anim(ks, 24, 2.0, False, 0.62)
    A["dead"] = anim([K(0, rest), K(0.6, mg(rest, {"root": (9, -5, 0, 0, 0, -5), "wFL": (0, 40, 0, 4, 10, -10), "m1": (0, -82, 0, -16, 10, -20), "m2": (0, 84, 0, 4, -20, -20), "log": (0, -10, 0, 0, 0, -20)}), 2), K(1, mg(rest, {"root": (9, -5, 0, 0, 0, -6), "wFL": (80, 0, 0, 4, 14, -11), "m1": (0, -88, 0, -18, 12, -20), "m2": (0, 88, 0, 4, -22, -20), "log": (0, -10, 0, 0, 0, -22)}))], 10, 1.0, False)
    return A


def anims_catapult():
    A = {}
    D, HIT = 4.8, 0.58                      # ciclo inteiro e o instante em que a pedra sai (segundos)
    FREE, STOP = 56, 84                     # braço (graus) quando a pedra escapa e quando bate na travessa
    ease = lambda f: max(0, min(1, f)) ** 2 * (3 - 2 * max(0, min(1, f)))
    ramp = lambda t, a, b: ease((t - a) / (b - a))

    def hook(a):
        r = math.radians(a)
        return np.array([2 + HOOK[0] * math.cos(r) + HOOK[1] * math.sin(r), 0, 20 - HOOK[0] * math.sin(r) + HOOK[1] * math.cos(r)])

    def rope(p, a, grow=1.0):
        """aponta a corda do tambor para o gancho e devolve os gomos que sobram"""
        v = hook(a) - np.array([DRUM[0], 0, DRUM[1] + 2])
        L = np.linalg.norm(v)
        p["rope"] = (0, -math.degrees(math.atan2(v[2], v[0])), 0)
        return ["rope%d" % k for k in range(NROPE) if grow <= 0 or (k + 0.45) * ROPE > L * grow]

    def grip(th, side):
        r = math.radians(th)
        x, z = DRUM[0] + CRANK * math.cos(r), DRUM[1] - CRANK * math.sin(r)
        return [(x, side * y, z) for y in ((24.6, 20.2) if side > 0 else (20.2, 24.6))]

    def bucket(a):
        r = math.radians(a)
        return np.array([2 - 53 * math.cos(r) + 8 * math.sin(r), 0, 20 + 53 * math.sin(r) + 8 * math.cos(r)])
    # parada: carregada, corda presa, os homens apoiados nas manivelas
    worst = [0]

    def calm(lean, yaw):
        p = {"arm": (0, LOW, 0)}
        h = rope(p, LOW)
        for n, s in (("m1", 1), ("m2", -1)):
            l, r = grip(-90, s)
            worst[0] = max(worst[0], stand(p, n, (MAN[0], s * MAN[1]), (0, lean, 0), (2, 0, 0), l, r, None, 6))
        return p, h + ["ammo"]
    p0, h0 = calm(18, 0)
    p1, h1 = calm(22, 0)
    A["idle"] = anim([K(0, p0, 1, h0), K(0.5, p1, 1, h1), K(1, p0, 1, h0)], 10, 4.0, True, None, h0)
    ks = []
    for k in range(9):
        t = k / 8
        p, h = calm(30, 0)
        p["frame"] = (0, 0, 0, 0, 0, abs(math.sin(t * 2 * PI)) * 0.4)
        a = math.sin(t * 2 * PI)
        for n, s in (("m1", 1), ("m2", -1)):
            p[n + "la"], p[n + "lb"] = (0, -30 - s * a * 26, 0), (0, -30 + s * a * 26, 0)
        wheel_turn(p, t)
        ks.append(K(t, p, 0, h))
    A["walk"] = anim(ks, 12, 1.15, True, None, h0)

    # o ciclo: solta, o braço bate na travessa, laçam o braço de novo, baixam na manivela, põem outra pedra
    W0, W1 = 1.5, 3.4                       # começo e fim da manivela
    TURNS = 3

    def arm_at(t):
        if t < 0.4:
            return LOW
        if t < HIT + 0.05:
            f = (t - 0.4) / (HIT + 0.05 - 0.4)
            g = (HIT - 0.4) / (HIT + 0.05 - 0.4)
            # acelera de modo a passar por FREE exatamente em HIT e chegar a STOP logo depois
            q = math.log((FREE - LOW) / (STOP - LOW)) / math.log(g)
            return LOW + (STOP - LOW) * f ** q
        if t < W0:
            u = t - HIT - 0.05
            return 80 + 4 * math.exp(-u * 3) - 9 * math.exp(-u * 4.5) * abs(math.sin(u * 8.5))
        return 80 + (LOW - 80) * ramp(t, W0, W1)

    def man(t, s, near, p):
        """mãos e corpo de cada homem no instante t (s = 1: o da esquerda, chefe da peça)"""
        yaw, lean, off, l, r, step, crouch = 0, 4, (0, 0, 0), None, None, 2, 0
        at = np.array([MAN[0], s * MAN[1], 0.0])
        th = -90 + 360 * TURNS * ramp(t, W0, W1)
        p["crank"] = (0, th, 0)
        mix = lambda a, b, f: tuple(np.array(a, float) * (1 - f) + np.array(b, float) * f)
        # o que cada um faz fora da manivela, por trechos: (tempo, corpo, mão esquerda, mão direita)
        side = lambda x, y, z: (at[0] + x, at[1] + y, z)
        low = [side(5, 8, 27), side(5, -8, 27)]
        if s > 0:
            seg = [(0.0, (0, 2, 0), low[0], low[1]), (0.22, (0, -4, 0), low[0], side(3, -10, 55)), (0.36, (0, -5, 0), low[0], side(3, -10, 55.5)),
                   (0.46, (0, 14, 0), low[0], side(14, -8, 33)), (0.8, (0, 4, 0), low[0], low[1]),
                   (1.02, (0, 0, -30), side(6, 2, 34), side(8, -8, 34)), (1.2, (0, 10, -38), side(12, -6, 47), side(13, -12, 49)), (1.32, (0, 8, -30), side(8, 0, 38), side(9, -8, 38)),
                   (W0, (0, 38, 0), *grip(-90, 1))]
            end = [(W1, (0, 38, 0), *grip(-90, 1)), (W1 + 0.4, (0, 12, 0), side(8, 6, 30), side(8, -6, 30)), (W1 + 0.8, (0, 2, -34), low[0], low[1]), (4.45, (0, 2, -34), low[0], low[1]), (D, (0, 2, 0), low[0], low[1])]
        else:
            ear = [side(2, 6.5, 48), side(2, -6.5, 48)]
            bk = bucket(LOW)
            at_b, at_k = np.array([-62, -0.5, 21.0]), bk
            lift = np.array([-58, -6, 40.0])
            two = lambda c, yw: [tuple(c + rot(0, 0, yw) @ np.array([0, 5.6, 0])), tuple(c + rot(0, 0, yw) @ np.array([0, -5.6, 0]))]
            seg = [(0.0, (0, 2, 0), low[0], low[1]), (0.26, (0, 10, 0), *ear), (0.7, (0, 8, 0), *ear), (1.0, (0, 4, 0), low[0], low[1]), (W0, (0, 38, 0), *grip(-90, -1))]
            end = [(W1, (0, 38, 0), *grip(-90, -1)), (W1 + 0.24, (0, 46, 72), *two(at_b, 72)), (W1 + 0.34, (0, 48, 72), *two(at_b, 72)), (W1 + 0.62, (0, 12, 56), *two(lift, 56)),
                   (W1 + 0.9, (0, 26, 46), *two(at_k, 46)), (W1 + 0.98, (0, 24, 44), *two(at_k, 46)), (W1 + 1.2, (0, 4, 10), low[0], low[1]), (D, (0, 2, 0), low[0], low[1])]
        if W0 <= t <= W1:
            l, r = grip(th, s)
            lean, yaw = 38 - (l[2] - DRUM[1]) * 2.6, 0
        else:
            q = seg if t < W0 else end
            i = 0
            while i < len(q) - 2 and t >= q[i + 1][0]:
                i += 1
            a, b = q[i], q[i + 1]
            f = ease((t - a[0]) / (b[0] - a[0]))
            (_, lean, yaw), l, r = mix(a[1], b[1], f), mix(a[2], b[2], f), mix(a[3], b[3], f)
        crouch = max(0, lean - 26) * 0.14
        if s < 0 and W1 < t:
            # um passo para dentro, perto do cesto
            k = ramp(t, W1, W1 + 0.24) * (1 - ramp(t, W1 + 0.95, W1 + 1.3))
            off = (-2 * k, 6 * k, 0)
        worst[0] = max(worst[0], stand(p, "m1" if s > 0 else "m2", (at[0], at[1]), (0, lean, yaw), off, l, r, near, 4, crouch))
        return (np.array(l) + np.array(r)) / 2

    ts = sorted(set([round(k / 60 * D, 4) for k in range(61)] + [0.4, 0.46, 0.5, 0.54, HIT, HIT + 0.02, HIT + 0.05, HIT + 0.09, HIT + 0.14, HIT + 0.2, W0, W1, W1 + 0.34, W1 + 0.98]))
    ks, near = [], {}
    for t in ts:
        a = arm_at(t)
        p = {"arm": (0, a, 0)}
        u = t - HIT - 0.05
        if u >= 0:
            # o coice: a armação empina e assenta
            q = math.exp(-u * 4.5)
            p["frame"] = (0, 3.4 * q * math.cos(u * 15), 0, -2.6 * q * math.cos(u * 11), 0, 1.4 * q * abs(math.sin(u * 15)))
        hide = []
        if t < 0.4:
            hide += rope(p, a)
        elif t < 1.16:
            hide += rope(p, a, 0)
        else:
            hide += rope(p, a, ramp(t, 1.16, 1.36))
        if HIT <= t < W1 + 0.98:
            hide.append("stone")
        man(t, 1, near, p)
        c = man(t, -1, near, p)
        if W1 + 0.34 <= t < W1 + 0.98:
            p["ammo"] = (0, 0, 0, c[0], c[1], c[2])
        else:
            hide.append("ammo")
        ks.append(K(t / D, p, 0, hide))
    if worst[0] > 1:
        print("catapulta: falta %.1f de braço" % worst[0])
    A["attack"] = anim(ks, 48, D, False, HIT / D, h0)
    low = mg(p0)
    A["dead"] = anim([K(0, low), K(0.6, mg(low, {"root": (0, 8, 0, 0, 0, -6), "arm": (14, 30, 0), "wBL": (80, 0, 0, 0, 12, -11), "m1": (0, -86, 0, -10, 8, -20), "m2": (0, 86, 0, 0, -10, -20)}), 2), K(1, mg(low, {"root": (0, 8, 0, 0, 0, -7), "arm": (14, 22, 0), "wBL": (84, 0, 0, 0, 14, -11), "m1": (0, -88, 0, -12, 8, -20), "m2": (0, 88, 0, 0, -10, -20)}))], 10, 1.0, False, None, h0)
    return A


def anims_ship(war):
    """balanço na água; navegando, a vela enche, a flâmula bate e os remos trabalham"""
    A = {}

    def key(t, roll, pitch, oar=False):
        a, c = math.sin(t * 2 * PI), math.cos(t * 2 * PI)
        p = {"root": (roll * a, pitch * c, 0, 0, 0, a * 0.8), "pennant": (0, 0, 14 * math.sin(t * 4 * PI)), "sail": (0, 0, 2 * a)}
        if war:
            for s, n in ((1, "oarL"), (-1, "oarR")):
                p[n] = (s * (8 * c if oar else -16), 0, s * (20 * a if oar else 0))
        return p
    A["idle"] = anim([K(k / 8, key(k / 8, 2.4, 1), 0) for k in range(9)], 14, 4.4)
    A["walk"] = anim([K(k / 8, key(k / 8, 2.6, 1.8, True), 0) for k in range(9)], 14, 2.0)
    A["attack"] = anim([K(k / 8, key(k / 8, 2.4, 1), 0) for k in range(9)], 14, 4.4, True, 0.1)
    k0 = key(0, 0, 0)
    A["dead"] = anim([K(0, k0), K(0.5, mg(k0, {"root": (26, 8, 0, 0, 0, -10)})), K(1, mg(k0, {"root": (42, 16, 0, 0, 0, -22)}))], 12, 2.4, False)
    return A


def anims_king():
    """o rei: espada baixada ao lado do corpo, ponta para o chão à frente, e a mão esquerda na cintura.
    Andando, a espada vai baixa e o braço esquerdo balança. Ao dar uma ordem, ergue a espada e aponta."""
    B = base_of("king")
    LOW = {"G": KING_G, "d": KING_D, "b": KING_B, "pR": (-0.25, -0.9, -0.2)}
    HIP_L = {"l": (1.2, 6.8, 22), "pL": (-0.35, 1, 0.25)}
    up = mg(B, {"torso": (0, 1.2, 0, 0, 0, 0.35), "head": (0, -1, 3)})
    side = mg(B, {"torso": (1.6, 0.4, -2, 0, 0.4, -0.2), "head": (-1.5, 0, -3), "legL": (5, -4, 0), "shinL": (0, 10, 0)})
    A = {}
    A["idle"] = work("rei parado", "sword", [dict(LOW, **HIP_L, t=0, body=B), dict(LOW, **HIP_L, t=0.25, body=up, G=(KING_G[0], KING_G[1], KING_G[2] + 0.4)),
                                             dict(LOW, **HIP_L, t=0.5, body=side), dict(LOW, **HIP_L, t=0.75, body=up), dict(LOW, **HIP_L, t=1, body=B)], 14, 4.2, None, [], 16)
    wk = steps(B, 26, True, 2, 0.9)
    keys = []
    for k in wk:
        t = k["t"]
        bob = math.sin(t * 4 * PI) * 0.6
        swing = math.sin(t * 2 * PI) * 2.2
        keys.append(dict(LOW, t=t, body=k["pose"], G=(KING_G[0] + swing, KING_G[1], KING_G[2] + bob)))
    A["walk"] = work("rei andando", "sword", keys, 12, 1.0, None, [], 16)
    point = mg(B, {"torso": (0, -2, -10), "head": (0, -4, 10), "legL": (3, -16, 0), "shinL": (0, 10, 0), "legR": (-3, 10, 0)})
    aim = {"G": (15.5, -6.5, 40), "d": (0.9, 0.06, 0.43), "b": (-0.43, 0, 0.9), "pR": (-0.2, -0.95, -0.25)}
    A["attack"] = work("rei aponta", "sword", [dict(LOW, **HIP_L, t=0, body=B), dict(aim, **HIP_L, t=0.22, e=3, body=point),
                                               dict(aim, **HIP_L, t=0.72, body=point, G=(15.8, -6.5, 40.4)), dict(LOW, **HIP_L, t=1, body=B)], 16, 1.0, 0.3, [], 20, False)
    # a capa acompanha: quase parada em pé, viva andando, abre quando o braço sobe
    for n, a in A.items():
        for k in a["keys"]:
            t = k["t"]
            k["pose"]["cape"] = (0, {"idle": 4 + 3 * math.sin(t * 2 * PI), "walk": 18 + 6 * math.sin(t * 4 * PI), "attack": 8 + 10 * math.sin(t * PI)}[n], 0)
    return A


# espada baixada: a mão na altura do quadril, um pouco à frente; a lâmina desce em diagonal para a frente
KING_G = (6, -9.2, 24)
KING_D = (0.62, -0.08, -0.78)
KING_B = (0.78, 0, 0.62)


def make_units():
    R = {"peasant": peasant(), "spearman": spearman(), "swordsman": swordsman(), "archer": archer(), "king": king(), "knight": knight(),
         "ram": ram(), "catapult": catapult(), "transport": ship(False), "warship": ship(True)}
    A = {k: anims_humanoid(k) for k in ("peasant", "spearman", "swordsman", "archer")}
    A["king"] = anims_king()
    A["knight"], A["ram"], A["catapult"] = anims_knight(), anims_ram(), anims_catapult()
    A["transport"], A["warship"] = anims_ship(False), anims_ship(True)
    import unidades2
    R2, A2 = unidades2.make()
    R.update(R2)
    A.update(A2)
    return R, A


def compile_rig(R, A):
    """nomes de peça -> índices, poses -> números; formato que o jogo lê"""
    anims = {}
    for an, d in A.items():
        ks, hid = [], list(d["hide"])
        for k in d["keys"]:
            if "hide" in k:
                hid = k["hide"]
            e = {"t": round(k["t"], 4), "p": {}}
            if k.get("e"):
                e["e"] = k["e"]
            pose = k["pose"]
            if "shield" in R.idx and "shield" not in pose:
                # o escudo compensa o braço: o brasão fica sempre em pé
                pose = dict(pose)
                pose["shield"] = (0, -(pose.get("armL", (0, 0))[1] + pose.get("foreL", (0, 0))[1]), 0)
            for name, v in pose.items():
                if name not in R.idx:
                    raise KeyError("%s/%s: peça %s" % (R.name, an, name))
                v = tuple(v) + (0,) * (6 - len(v))
                if any(abs(x) > 1e-6 for x in v):
                    e["p"][R.idx[name]] = tuple(round(x, 1) for x in v)
            hh = [R.idx[h] for h in hid if h in R.idx]
            if hh:
                e["h"] = hh
            ks.append(e)
        anims[an] = {"k": ks, "n": d["n"], "dur": d["dur"], "loop": d["loop"]}
        if d["hit"] is not None:
            anims[an]["hit"] = d["hit"]
        # passada: quantas casas a unidade anda num ciclo (o pé não escorrega no chão)
        if an == "walk" or an.startswith("carry_"):
            anims[an]["stride"] = dict({"knight": 2.3, "ram": 0.57, "catapult": 0.57, "transport": 2.2, "warship": 2.4}, **__import__("unidades2").STRIDE).get(R.name, 0.82 if an != "walk" else 1.02)
    return {"parts": R.parts, "anims": anims}
