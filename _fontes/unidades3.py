# As novidades da 1.4.0: rei que luta, camponeses diferentes, cavalo de Troia, carroça do mercador, pesca de vara,
# a carga de ouro e o navio de guerra com canhões. Mesmas regras de unidades.py: frente = +X, esquerda = +Y.
import math
import numpy as np
from malhas import M
from obras import box, hexa, cyl, ball, quad, beam, wheel, moved, barrel, crate, sack
from unidades import (Rig, ecyl, E, head, body, HAND, K, mg, anim, steps, base_of, work, crew, stand, rot, PI, KING_G, KING_D, KING_B, WH, leg, arm, straw_hat, SCARF, POUCH, CAPELET as CAPELET_, loft, GOLA, contorno, RODA, ponta, empurra, agacha)


# ------------------------------------------------------------------ o rei

def king_fight(A):
    """'attack' vira golpe de verdade; o gesto de apontar passa a se chamar 'order'"""
    A["order"] = A["attack"]
    B = base_of("king")
    LOW = {"G": KING_G, "d": KING_D, "b": KING_B, "pR": (-0.25, -0.9, -0.2)}
    st = {"legL": (3, -24, 0), "shinL": (0, 18, 0), "legR": (-3, 18, 0), "shinR": (0, 12, 0)}
    # dois cortes por ciclo não cabem no tempo do golpe: um só, largo, com o corpo todo atrás da lâmina
    g = mg(B, st, {"torso": (0, 4, -14), "head": (0, 0, 12)})
    up = mg(g, {"torso": (0, -8, -40), "head": (0, 6, 34), "legR": (-3, 24, 0), "shinR": (0, 16, 0), "root": (0, 0, 0, -1.4, 0, 0)})
    mid = mg(g, {"torso": (0, 6, -8, 1, 0, 0), "head": (0, -4, 6), "root": (0, 0, 0, 1, 0, 0)})
    dn = mg(g, {"torso": (0, 20, 20, 2, 0, -1), "head": (0, -12, -16), "legL": (3, -38, 0), "shinL": (0, 34, 0), "legR": (-3, 30, 0), "shinR": (0, 8, 0), "root": (0, 0, 0, 3, 0, -1.2)})
    end = mg(dn, {"torso": (0, 22, 32, 2, 0, -1), "head": (0, -13, -26)})
    rest = {"body": g, "G": (13, -9, 31), "d": (0.5, 0.12, 0.85), "b": (0.85, 0, -0.5), "l": (2, 8.5, 25), "pL": (-0.5, 1, 0.1)}
    A["attack"] = work("rei golpeia", "sword", [
        dict(rest, t=0),
        {"t": 0.32, "body": up, "G": (-3, -13, 50), "d": (-0.62, -0.25, 0.75), "b": (0.75, -0.1, 0.62), "l": (13, 6, 36), "pL": (-0.2, 1, -0.3)},
        {"t": 0.42, "e": 2, "body": mid, "G": (12, -11, 48), "d": (0.45, -0.3, 0.84), "b": (0.85, 0.3, -0.4), "l": (9, 10, 33), "pL": (-0.3, 1, -0.2)},
        {"t": 0.48, "e": 0, "body": dn, "G": (19, -3, 38), "d": (0.95, 0.1, 0.28), "b": (0.2, 0.4, -0.9), "l": (-3, 14, 30), "pL": (-0.6, 1, 0)},
        {"t": 0.62, "e": 3, "body": end, "G": (13.5, 6, 25), "d": (0.66, 0.66, -0.36), "b": (-0.2, 0.6, -0.78), "l": (-6, 14, 29), "pL": (-0.6, 1, 0)},
        dict(rest, t=1)], 22, 1.0, 0.48, [], 22, False)
    for k in A["attack"]["keys"]:
        t = k["t"]
        k["pose"]["cape"] = (0, 8 + 22 * math.sin(min(1, max(0, (t - 0.25) / 0.6)) * PI), 6 * math.sin(t * 2 * PI))
    # olha em volta e confere o fio da espada: o rei também não é estátua
    HIP_L = {"l": (1.8, 7.0, 22.8), "pL": (-0.35, 1, 0.25)}
    l = mg(B, {"head": (0, -3, 40), "torso": (0, 0, 9)})
    r = mg(B, {"head": (0, -3, -38), "torso": (0, 0, -8)})
    A["fid1"] = work("rei olha", "sword", [dict(LOW, **HIP_L, t=0, body=B), dict(LOW, **HIP_L, t=0.2, body=l), dict(LOW, **HIP_L, t=0.42, body=l), dict(LOW, **HIP_L, t=0.62, body=r),
                                           dict(LOW, **HIP_L, t=0.84, body=r), dict(LOW, **HIP_L, t=1, body=B)], 20, 3.6, None, [], 16, False)
    chk = {"G": (11.5, -5, 34), "d": (0.35, 0.55, 0.76), "b": (0.76, 0.2, -0.5), "pR": (-0.25, -0.9, -0.2)}
    cb = mg(B, {"head": (0, 6, 10), "torso": (0, 1, -4)})
    A["fid2"] = work("rei confere", "sword", [dict(LOW, **HIP_L, t=0, body=B), dict(chk, **HIP_L, t=0.3, body=cb), dict(chk, **HIP_L, t=0.55, body=cb, d=(0.3, 0.7, 0.65)), dict(chk, **HIP_L, t=0.7, body=cb),
                                              dict(LOW, **HIP_L, t=1, body=B)], 20, 3.2, None, [], 16, False)
    for n in ("fid1", "fid2"):
        for k in A[n]["keys"]:
            k["pose"]["cape"] = (0, 4 + 3 * math.sin(k["t"] * 2 * PI), 0)
    f1 = mg(B, {"legL": (0, -40, 0), "shinL": (0, 84, 0), "legR": (0, -22, 0), "shinR": (0, 80, 0), "root": (0, 0, 0, 0, 0, -10), "torso": (0, 24, 0), "head": (0, 24, 0), "armL": (20, -30, 0), "armR": (-20, -10, 0), "cape": (0, -6, 0)})
    f2 = mg(B, {"root": (0, -88, 8, 4, 0, 4.6), "legL": (6, -10, 0), "shinL": (0, 14, 0), "legR": (-8, -24, 0), "shinR": (0, 40, 0), "armL": (62, 10, 0), "foreL": (0, -7, 0), "armR": (-70, 9, 0), "foreR": (0, -8, 0), "sword": (80, 0, 0), "head": (0, 6, 34), "torso": (0, -2, 0), "cape": (0, 2, 0)})
    A["dead"] = anim([K(0, B), K(0.4, f1), K(0.8, f2, 2), K(0.88, mg(f2, {"root": (0, -86, 8, 4, 0, 5.4)})), K(1, f2)], 14, 0.9, False)
    return A


# ------------------------------------------------------------------ camponeses

def _ring(z, r, a, o=0.0):
    """ponto na roupa: ângulo em graus a partir da frente, no oval do corpo"""
    a = math.radians(a)
    return ((r + o) * E[1] * math.cos(a) + o * 0.2, (r + o) * E[0] * math.sin(a), z)


def APRON(tile, zt=11.5, w=52, o=0.42):
    """peito do avental, colado na roupa; termina embaixo do cinto"""
    Zs = [zt] + [z for z in (13.8, 11, 7, 3) if z < zt - 0.6] + [1.2]

    def at(z, g):
        """ponto na roupa: ângulo em graus a partir da frente"""
        x, rx, ry = contorno(z)
        a, p = math.radians(g), 2 / 2.25
        c, s = math.cos(a), math.sin(a)
        q = o if z > 2 else 0.1                       # some por baixo do cinto
        return (x + (rx + q) * math.copysign(abs(c) ** p, c), (ry + q) * math.copysign(abs(s) ** p, s), z)
    P, n = [], 6
    for i in range(len(Zs) - 1):
        # o peito é mais estreito que a saia
        wa, wb = [w * (0.62 if z > 2 else 0.85) for z in (Zs[i], Zs[i + 1])]
        for k in range(n):
            a0, a1, b0, b1 = -wa + 2 * wa * k / n, -wa + 2 * wa * (k + 1) / n, -wb + 2 * wb * k / n, -wb + 2 * wb * (k + 1) / n
            m = math.radians((a0 + a1) / 2)
            P.append(quad(at(Zs[i], a0), at(Zs[i], a1), at(Zs[i + 1], b1), at(Zs[i + 1], b0), tile, False, (math.cos(m), math.sin(m), 0.1 + 0.25 * (k % 2))))
    return P


def SAIOTE(tile, L, zs, w=46):
    """parte de baixo do avental, por cima da saia (zs = perfil dela: altura, fundo, largura) e presa a ela"""
    G, n = [], 7
    zs = [(0.5, zs[0][1] - 0.55, zs[0][2] - 0.55)] + zs[1:]
    pt = lambda z, rx, ry, a: (0.05 + (rx + 0.8) * math.cos(math.radians(a)), (ry + 0.8) * math.sin(math.radians(a)), z)
    for (z0, x0, y0), (z1, x1, y1) in zip(zs, zs[1:]):
        for q in range(n):
            wa, wb = -w + 2 * w * q / n, -w + 2 * w * (q + 1) / n
            m = math.radians((wa + wb) / 2)
            G.append(quad(pt(z0, x0, y0, wa), pt(z0, x0, y0, wb), pt(z1, x1, y1, wb), pt(z1, x1, y1, wa), tile, False, (math.cos(m), math.sin(m), 0.1 + 0.25 * (q % 2))))
    return G


def SHAWL():
    """xale na cor do reino: cobre os ombros e cruza no peito"""
    P = [loft([(11.6, 0.1, 0, 5.8, 9.2, 0.35), (13.6, 0.1, 0, 5.3, 8.8, 0.25), (15.6, 0, 0, 4.7, 7.2, 0.18), (17.2, -0.2, 0, 3.6, 4.7, 0.12), (18.4, -0.3, 0, 2.5, 2.9)], "cloth", 20, True, f=6)]
    for s in (1, -1):
        P += ponta([(13.0, s * 1.8, 2.2), (9.4, s * 0.3, 1.6), (5.6, s * -0.8, 1.15)], 0.4 + 0.18 * (s > 0))
    return P


def BUN():
    """cabelo repartido e preso em coque, com fita na cor do reino"""
    return head(False, None) + [M("cabelo_coque")]


def KERCHIEF():
    """lenço amarrado na cabeça; o cabelo aparece embaixo dele"""
    return head(False, None) + [ball((-0.9, 0, 4.2), (3.65, 4.0, 4.4), "hair", (14, 6), lo=0.4, hi=0.8), M("ch_lenco")]


def GREY():
    """careca no alto, coroa de cabelo grisalho e barba comprida"""
    return head("branca", None) + [M("cabelo_calvo")] + [cyl((4.02, s * 0.75, 6.42), (-0.5, s * 1.35, 0.05), 0.32, 0.14, "fur_wl", None, 6) for s in (1, -1)]


def CAP():
    return head(False, "under") + [M("ch_gorro", 0, 0, 0.7)]


def HOOD():
    return head(True, "under", False) + [M("ch_capuz_la")]


CAPELET = CAPELET_("wool_g", False)
SASH = [loft([(-0.7, 0, 0, 4.25, 6.2), (0.6, 0, 0, 4.35, 6.35, 0.1), (2.0, 0, 0, 4.15, 6.1)], "cloth", 18, True, f=6), hexa([(4.5, 3.6, 0.6), (4.5, 1.6, 0.6), (4.0, 1.6, 0.6), (4.0, 3.6, 0.6)], [(6.0, 4.4, -8.4), (6.0, 2.2, -8.4), (5.5, 2.2, -8.4), (5.5, 4.4, -8.4)], "cloth", None, None, True)]

LOOKS = {
    # moça de lenço branco, vestido verde e avental
    "peasant2": {"torso": "wool_g", "sleeve": "canvas", "cuff": "canvas", "legs": "canvas", "shins": "canvas", "boot": "shoe", "skirt": "wool_g", "gown": 16, "apron": "canvas", "head": KERCHIEF(), "chest": SCARF() + APRON("canvas", 11.5)},
    # velho de barba branca, avental de couro
    "peasant3": {"torso": "wool_l", "sleeve": "wool_l", "cuff": "skin", "legs": "trouser", "shins": "trouser", "skirtL": 7, "sd": 3, "head": GREY(), "chest": SCARF() + APRON("leather", 14.5), "waist": SAIOTE("leather", 9, [(1.2, 3.95, 5.85), (-2.1, 4.75, 6.4), (-4.9, 5.6, 6.95), (-8.6, 6.3, 7.4)])},
    # rapaz de gorro e colete
    "peasant4": {"torso": "leather", "sleeve": "canvas", "cuff": "canvas", "legs": "wool_g", "shins": "wool_g", "boot": "shoe", "skirt": "canvas", "skirtL": 6, "sd": 1, "head": CAP(),
                 "chest": [GOLA("canvas", False, [(15.2, 0.4, 0.05), (17.0, 0.7, 0.14), (19.0, 0.45, 0.05)], 16)] + SASH},
    # mulher de coque, xale na cor do reino e saia comprida
    "peasant5": {"torso": "wool", "sleeve": "wool", "cuff": "wool", "legs": "canvas", "shins": "canvas", "boot": "shoe", "skirt": "trouser", "gown": 17, "apron": "canvas", "head": BUN(), "chest": SHAWL()},
    # lenhador de capuz
    "peasant6": {"torso": "trouser", "sleeve": "wool_g", "cuff": "leather", "glove": "leather", "legs": "leather", "shins": "leather", "skirtL": 8, "sd": 2, "head": HOOD(), "chest": CAPELET + SASH + POUCH},
}


def ROD():
    return [M("ar_vara")]


def peasant_more(R, A):
    """cesto de ouro e vara de pesca no camponês de sempre, com as animações delas"""
    old = [n for n in ("axe", "pick", "hammer", "sickle", "basket", "bwood", "bstone", "biron", "bfood", "bwheat")]
    R.part("bgold", "torso", (8, 0, 5), [M("ca_ouro")])
    R.part("rod", "foreR", HAND, ROD())
    # a linha, a boia e o peixe fisgado são desenhados pelo jogo, da ponta da vara até a água (cl_world.lua)
    new = ["bgold", "rod"]
    for a in A.values():
        a["hide"] = list(a["hide"]) + new
    from unidades import carry_pose
    B = base_of("peasant")
    A["carry_gold"] = anim(steps(mg(B, carry_pose("iron")), 24, False, 4, 0.8, "carry"), 12, 1.0, True, None, [n for n in old + new if n != "bgold"])
    # pesca: espera com a vara estendida, o peixe belisca, ele puxa para trás e lança de novo
    st = {"legL": (5, -14, 0), "shinL": (0, 10, 0), "legR": (-5, 12, 0), "shinR": (0, 10, 0)}
    w0 = mg(B, st, {"torso": (0, 6, -6), "head": (0, 8, 6)})
    w1 = mg(w0, {"torso": (0, 7.4, -5), "head": (0, 9, 10)})
    bite = mg(w0, {"torso": (0, 11, -4), "head": (0, 12, 4), "legL": (5, -20, 0), "shinL": (0, 20, 0)})
    pull = mg(w0, {"torso": (0, -10, -16), "head": (0, 6, 12), "legR": (-5, 20, 0), "shinR": (0, 26, 0)})
    cast = mg(w0, {"torso": (0, 14, 4), "head": (0, 0, 0)})
    P = {"pR": (-0.4, -0.85, -0.2), "pL": (-0.4, 0.85, -0.3), "b": (0, 0, 1)}
    hold = dict(P, body=w0, G=(12, -5.5, 30), d=(0.9, 0.1, 0.42), l=-4.5)
    seq = [dict(hold, t=0), dict(hold, t=0.16, body=w1, G=(12, -5.5, 30.6)), dict(hold, t=0.32), dict(hold, t=0.44, body=w1, G=(12, -5.5, 30.5)),
           dict(hold, t=0.5, body=bite, G=(14, -5, 27.5), d=(0.98, 0.08, 0.16)), dict(hold, t=0.54, body=w0, G=(12.6, -5.4, 29.4), d=(0.93, 0.1, 0.34)), dict(hold, t=0.58, body=bite, G=(14.4, -5, 27), d=(0.985, 0.08, 0.12)),
           dict(hold, t=0.68, e=3, body=pull, G=(7.5, -6.5, 37), d=(0.42, 0.08, 0.9)), dict(hold, t=0.76, body=pull, G=(7.2, -6.5, 37.6), d=(0.36, 0.08, 0.93)),
           dict(hold, t=0.86, e=2, body=cast, G=(16, -5, 33), d=(0.97, 0.08, 0.22)), dict(hold, t=1)]
    A["fish"] = work("pesca", "rod", seq, 26, 5.2, 0.58, [n for n in old + new if n != "rod"], 40)
    return R, A


def look_parts(base, o):
    """só as peças que mudam em relação ao camponês de sempre: {índice: primitivas}"""
    R = Rig("x")
    L = o.get("gown")
    if L:
        o = dict(o, skirtL=2.5)
    body(R, o)
    if L:
        # saia comprida: cai do quadril e fica em pé quando o tronco se curva (presa à raiz, não ao tronco)
        G = loft([(1.2, 0, 0, 4.0, 5.95), (-L * 0.3, 0.05, 0, 5.4, 6.9, 0.15), (-L * 0.65, -0.2, 0, 7.9, 8.2, 0.38), (-L, -0.5, 0, 10.4, 9.3, 0.6)], o["skirt"], 24, f=8, sd=1)
        zs = [(1.4, 3.95, 5.9), (-L * 0.3, 5.4, 6.9), (-L * 0.65, 7.75, 8.2), (1.6 - L, 9.6, 9.1)]
        R.parts[R.idx["skirt"] - 1]["g"] = [dict(G, h=1)] + SAIOTE(o["apron"], L, zs, 44)
        R.parts[R.idx["aba"] - 1]["g"] = [dict(G, h=-1), ball((0, 0, 0.2), (3.9, 5.75, 2.3), o["skirt"], (12, 5), hi=0.55)]
    out = {}
    for i, p in enumerate(base.parts):
        if p["n"] in R.idx:
            g = R.parts[R.idx[p["n"]] - 1]["g"]
            if g != p["g"]:
                out[i + 1] = g
    return out


# ------------------------------------------------------------------ cavalo de Troia

HW, HL = 17, 40


def trojan():
    R = Rig("trojan")
    R.part("root", None, (0, 0, 0))
    P = [M("tr_corpo"), M("tr_manta")]
    z0 = 72
    for s in (1, -1):
        # a insígnia em três faixas, para acompanhar a curva do lombo
        e, C0, r = 8.0, 2, 22.0
        for q in range(3):
            va, vb = q / 3, (q + 1) / 3
            aa, ab = [math.radians(54 + 44 * v) for v in (va, vb)]
            at = lambda u, a: (C0 + u, s * math.sin(a) * r, z0 + math.cos(a) * r * 1.04)
            P.append(quad(at(s * e, aa), at(-s * e, aa), at(-s * e, ab), at(s * e, ab), "em1", True, (0, s, 0.3), None, (0, va, 1, vb)))
    R.part("frame", "root", (0, 0, 0), P)
    # pescoço e cabeça numa peça só, que balança um pouco no caminho
    R.part("neck", "frame", (22, 0, 76), [M("tr_pescoco")])
    for n_, x, s in (("wFL", 26, 1), ("wFR", 26, -1), ("wBL", -28, 1), ("wBR", -28, -1)):
        R.part(n_, "root", (x, s * (HW + 5.5), 12), RODA(12))
    crew(R, "m1", -62, 9)
    crew(R, "m2", -62, -9)
    return R


def anims_trojan():
    A = {}
    POS = {"m1": (-62, 9), "m2": (-62, -9)}

    def crewed(lean, off=0.0, crouch=1.5, step=6):
        p, w = {}, 0
        for n in ("m1", "m2"):
            y = POS[n][1]
            w = max(w, stand(p, n, POS[n], (0, lean, 0), (off, 0, 0), (-HL - 10, y + 5.5, 34), (-HL - 10, y - 5.5, 34), None, step, crouch))
        if w > 1:
            print("cavalo de Troia: falta %.1f de braço" % w)
        return p
    r0 = crewed(7)
    r1 = mg(crewed(10, 0.4, 2), {"neck": (0, 0.6, 0)})
    A["idle"] = anim([K(0, r0), K(0.5, r1), K(1, r0)], 10, 3.8)
    ks = []
    for k in range(17):
        t = k / 16
        a = math.sin(t * 2 * PI)
        p = crewed(27, -1 + 0.8 * math.cos(t * 4 * PI), agacha(a), 0)
        # range e balança: o corpo joga de lado, o pescoço atrasa
        p["frame"] = (1.1 * math.sin(t * 2 * PI), 0.5 * math.sin(t * 4 * PI), 0, 0, 0, 0.5 * abs(a))
        p["neck"] = (-1.2 * math.sin(t * 2 * PI - 0.8), 1.8 * math.sin(t * 4 * PI - 0.9), 0)
        for s, n in ((1, "m1"), (-1, "m2")):
            empurra(p, n, s, a, math.cos(t * 2 * PI), 27)
        for w in WH:
            p[w] = (0, t * 180, 0)
        ks.append(K(t, p, 0))
    A["walk"] = anim(ks, 16, 1.25)
    A["attack"] = A["idle"]
    # desaba: as rodas de um lado se soltam, o pescoço cai e o corpo tomba
    d1 = mg(r0, {"frame": (12, -3, 0, 0, 2, -4), "neck": (8, 16, 0), "wFL": (40, 0, 0, 3, 8, -6), "m1": (0, -60, 0, -14, 6, -14), "m2": (0, -50, 0, -12, -8, -14)})
    d2 = mg(r0, {"frame": (30, -4, 4, 0, 6, -13), "neck": (16, 52, 14), "wFL": (84, 0, 0, 6, 16, -10), "wBL": (78, 0, 0, -6, 14, -10), "wFR": (0, 60, 0), "m1": (0, -88, 0, -18, 10, -20), "m2": (0, -86, 20, -16, -14, -20)})
    A["dead"] = anim([K(0, r0), K(0.4, d1, 2), K(0.8, d2, 2), K(0.88, mg(d2, {"frame": (28, -4, 4, 0, 6, -11.5)})), K(1, d2)], 14, 1.3, False)
    return A


# ------------------------------------------------------------------ carroça do mercador

def horse_parts(R, root, x):
    """cavalo de tração sem arreio de guerra: coleira, manta curta e franja nos cascos"""
    b = [ball((0, 0, 0), (18.5, 7.8, 8.4), "hide", (13, 9)), ball((11.5, 0, 1.6), (8.4, 6.6, 8.6), "hide", (11, 7)), ball((-12, 0, 1.4), (8.2, 6.9, 7.6), "hide", (11, 7)),
         M("ve_coleira"), cyl((1.4, 0, -0.2), (2.2, 0, 0), 9.0, 9.0, "leather", None, 14)]
    for s in (1, -1):
        b.append(beam((14, s * 8.0, -1.2), (-24, s * 9.0, -7.4), 1.0, 1.7, "leather"))
    # pequena manta na cor do reino sobre o lombo
    for k in range(7):
        a0, a1 = [math.radians(-72 + 144 * q / 7) for q in (k, k + 1)]
        p = lambda a, xx: (xx, math.sin(a) * 8.5, math.cos(a) * 9.2 - 0.1)
        b.append(quad(p(a1, -12), p(a1, 0), p(a0, 0), p(a0, -12), "cloth_trim" if k in (0, 6) else "cloth", True, (0, math.sin((a0 + a1) / 2), math.cos((a0 + a1) / 2) + 0.2)))
    R.part("hbody", root, (x, 0, 31), b)
    R.part("hneck", "hbody", (14, 0, 4), [cyl((0, 0, -3), (9, 0, 20), 6.2, 3.8, "hide", None, 10), beam((-4.6, 0, 3), (6.6, 0, 20.5), 1.8, 5, "hair"), beam((-6.6, 1.8, 6), (3.4, 1.8, 19), 1.4, 5.4, "hair")])
    R.part("hhead", "hneck", (9, 0, 17), [ball((1, 0, 0), (4.7, 3.7, 4.9), "hide", (10, 7)), cyl((1, 0, 0.4), (13.6, 0, -6), 3.8, 2.5, "hide", None, 10), ball((14.4, 0, -5.6), (2.9, 2.6, 2.8), "boot", (9, 6)),
                                          cyl((-1, 2, 3.6), (-0.6, 0.8, 4.6), 1.3, 0.2, "hide", None, 6), cyl((-1, -2, 3.6), (-0.6, -0.8, 4.6), 1.3, 0.2, "hide", None, 6),
                                          ball((4.4, 3.1, 1), 0.95, "coal", (7, 5)), ball((4.4, -3.1, 1), 0.95, "coal", (7, 5)), ball((4.75, 3.35, 1.4), 0.3, "steel", (5, 4)), ball((4.75, -3.35, 1.4), 0.3, "steel", (5, 4)),
                                          ball((0.6, 0, 4.6), (2.6, 1.8, 1.8), "hair", (8, 5)), cyl((10, 0, -4.4), (0.6, 0, 0.3), 3.5, None, "leather", None, 10), cyl((2.4, 0, -0.4), (0.8, 0, 0.5), 4.95, None, "leather", None, 12)])
    R.part("htail", "hbody", (-19, 0, 5), [cyl((0, 0, 0), (-5, 0, -7), 1.6, 2.6, "hair", None, 8), cyl((-5, 0, -7), (-2, 0, -13), 2.6, 0.5, "hair", None, 8)])
    for n, xx, y in (("FL", 12, 4), ("FR", 12, -4), ("BL", -13, 3.9), ("BR", -13, -3.9)):
        back = n[0] == "B"
        R.part("h" + n, root, (x + xx, y, 29), [ball((0, 0, 1), (4.6 if back else 3.9, 3.0, 5.6), "hide", (9, 6)), cyl((0, 0, 2), (0, 0, -16.4), 3.4 if back else 3.2, 2.1, "hide", None, 9)])
        R.part("k" + n, "h" + n, (0, 0, -14.2), [ball((0, 0, 0), 2.25, "hide", (8, 5)), cyl((0, 0, 1), (0, 0, -11.6), 2, 1.6, "hide", None, 9), cyl((0, 0, -8.4), (0.2, 0, -3.4), 1.8, 2.9, "hair", None, 9), cyl((0.2, 0, -11), (0.6, 0, -3.8), 2.1, 2.8, "coal", None, 9)])


CX = -34          # eixo da carroça


def cart():
    R = Rig("cart")
    R.part("root", None, (0, 0, 0))
    horse_parts(R, "root", 30)
    P = [M("ve_carroca")]
    # insígnia do reino numa tábua de cada lado
    for s in (1, -1):
        a = 5.2
        x = CX - 10
        T = [(x + s * a, s * 15.9, 31.8), (x - s * a, s * 15.9, 31.8), (x - s * a, s * 14.4, 21.4), (x + s * a, s * 14.4, 21.4)]
        P += [quad(*T, "cloth", True, (0, s, 0.2)), quad(*[(p[0], p[1] + s * 0.25, p[2]) for p in T], "em1", True, (0, s, 0.25))]
    R.part("wagon", "root", (0, 0, 0), P)
    # a carga: aparece só quando a carroça volta cheia
    C = [M("ve_carga")]
    R.part("cargo", "wagon", (0, 0, 0), C)
    for n, s in (("wL", 1), ("wR", -1)):
        R.part(n, "root", (CX, s * 18.6, 14), RODA(14))
    # condutor sentado: corpo de gente com chapéu, rédeas nas mãos
    body(R, {"torso": "wool_l", "sleeve": "canvas", "cuff": "leather", "legs": "trouser", "skirt": "wool_l", "skirtL": 6, "hip": (CX + 18, 0, 35), "parent": "wagon",
             "head": head(True, "hair") + straw_hat(), "chest": SCARF() + POUCH}, True)
    for s, n in ((1, "L"), (-1, "R")):
        up, lo = leg("trouser", "canvas")
        R.part("leg" + n, "wagon", (CX + 19, s * 3.4, 35), up)
        R.part("shin" + n, "leg" + n, (0, 0, -12.6), lo)
    return R


def anims_cart():
    A = {}
    sit = {"legL": (6, -78, 0), "shinL": (0, 66, 0), "legR": (-6, -78, 0), "shinR": (0, 66, 0), "torso": (0, 8, 0), "head": (0, -4, 0),
           "armL": (0, -34, -12), "foreL": (0, -52, 0), "armR": (0, -34, 12), "foreR": (0, -52, 0)}
    B = mg(sit)
    b1 = mg(B, {"hneck": (0, 4, 0), "hhead": (0, 4, 0), "htail": (6, 0, 0), "torso": (0, 9, 3)})
    b2 = mg(B, {"hneck": (0, -2, 5), "htail": (-8, 6, 0), "hBL": (0, -8, 0), "kBL": (0, 18, 0), "head": (0, -4, 16)})
    A["idle"] = anim([K(0, B), K(0.25, b1), K(0.5, B), K(0.75, b2), K(1, B)], 14, 4.6)
    ks = []
    # passo de quatro tempos; a carroça sacode, o condutor acompanha
    for k in range(17):
        t = k / 16
        p = dict(B)
        for n, ph in (("BL", 0.0), ("FL", 0.25), ("BR", 0.5), ("FR", 0.75)):
            a, c = math.sin((t + ph) * 2 * PI), math.cos((t + ph) * 2 * PI)
            p["h" + n] = (0, -a * 22.6, 0)
            p["k" + n] = (0, max(0, c) * 44 + 3, 0)
        a = math.sin(t * 4 * PI)
        p["hbody"] = (0, a * 1.2, 0, 0, 0, a * 0.5)
        p["hneck"] = (0, 12 + a * 5, 0)
        p["hhead"] = (0, 2 - a * 2, 0)
        p["htail"] = (math.sin(t * 2 * PI) * 9, 8 + a * 3, 0)
        p["wagon"] = (math.sin(t * 2 * PI) * 0.8, math.cos(t * 4 * PI) * 0.6, 0, 0, 0, abs(math.sin(t * 6 * PI)) * 0.35)
        p["torso"] = (math.sin(t * 2 * PI - 0.6) * 2, 9 + a * 2, 0)
        p["armL"], p["armR"] = (0, -34 + a * 3, -12), (0, -34 + a * 3, 12)
        p["wL"] = p["wR"] = (0, t * 270, 0)
        ks.append(K(t, p, 0))
    A["walk"] = anim(ks, 16, 1.0)
    A["attack"] = A["idle"]
    z = mg(B, {"hneck": (0, 74, 0), "hhead": (0, 10, 0), "head": (0, 4, 0)})
    A["fid1"] = anim([K(0, B), K(0.26, z), K(0.4, mg(z, {"hhead": (0, 18, 0)})), K(0.52, z), K(0.74, z), K(1, B)], 22, 4.4, False)
    l, r = mg(B, {"head": (0, -4, 44), "torso": (0, 6, 14)}), mg(B, {"head": (0, -4, -44), "torso": (0, 6, -14)})
    A["fid2"] = anim([K(0, B), K(0.2, l), K(0.42, l), K(0.62, r), K(0.84, r), K(1, B)], 20, 3.4, False)
    d = mg(B, {"hbody": (0, 0, 0, 0, 0, 0), "wagon": (16, 0, 0, 0, 0, -6), "wL": (78, 0, 0, 0, 14, -12), "hneck": (0, 40, 0), "torso": (0, 40, 0), "head": (0, 20, 0),
               "hFL": (0, -70, 0, 0, 0, -13), "kFL": (0, 110, 0), "hFR": (0, -60, 0, 0, 0, -13), "kFR": (0, 110, 0), "hBL": (0, -40, 0, 0, 0, -12), "kBL": (0, 90, 0), "hBR": (0, -46, 0, 0, 0, -12), "kBR": (0, 90, 0)})
    d["hbody"] = (0, 3, 0, 0, 0, -15)
    d2 = mg(d, {"hbody": (14, 3, 0, 0, 3, -18), "hneck": (20, 66, 0), "hhead": (0, 14, 0), "torso": (20, 60, 0), "armL": (0, 10, 0), "armR": (0, 10, 0), "wagon": (22, 0, 0, 0, 0, -8)})
    A["dead"] = anim([K(0, B), K(0.45, d, 2), K(0.9, d2, 2), K(1, d2)], 14, 1.1, False)
    return A


# ------------------------------------------------------------------ canhões do navio

def ship_guns(R):
    """três canhoneiras de cada bordo, abaixo dos escudos"""
    G = [M("na_canhoneira", x, s * 18.8, 8.5, yaw=0 if s > 0 else 180) for s in (1, -1) for x in (-32, -6, 20)]
    R.part("guns", "hull", (0, 0, 0), G)



def make(R, A):
    """mexe nas unidades de sempre e devolve as novas e as variações"""
    king_fight(A["king"])
    peasant_more(R["peasant"], A["peasant"])
    ship_guns(R["warship"])
    for a in A["warship"].values():
        a["hide"] = list(a["hide"]) + ["guns"]
    R["trojan"], A["trojan"] = trojan(), anims_trojan()
    R["cart"], A["cart"] = cart(), anims_cart()
    seen = set()
    for a in A["cart"].values():
        if id(a) not in seen:
            seen.add(id(a))
            a["hide"] = list(a["hide"]) + ["cargo"]


STRIDE = {"trojan": 0.785, "cart": 1.374}


def looks(R):
    """variações: {nome: (de quem, peças trocadas, peças mostradas, peças escondidas)}"""
    out = {n: ("peasant", look_parts(R["peasant"], o), [], []) for n, o in LOOKS.items()}
    w, c = R["warship"].idx, R["cart"].idx
    out["warship2"] = ("warship", {}, [w["guns"]], [w["oarL"], w["oarR"]])
    out["cart2"] = ("cart", {}, [c["cargo"]], [])
    return out
