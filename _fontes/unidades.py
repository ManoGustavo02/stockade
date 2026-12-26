# Unidades do Stockade: esqueleto (peças com pivô), armas e animações por poses-chave.
# Frente = +X, esquerda = +Y, unidades do mundo. Cada pose diz só o que muda; o jogo interpola.
#   rotação (rx, ry, rz) em graus. Braço pendurado: ry negativo leva para a frente.
#   Cotovelo dobra com ry negativo no antebraço; joelho dobra com ry positivo na canela.
import math, random
import numpy as np
from malhas import M
import passos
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


HAIR = {"hair": "castanho", "hair_d": "preto", "hair_b": "loiro"}


def head(beard=False, hair="hair", ears=True):
    """crânio oval; o rosto é pintado sobre a própria curva. Nariz e orelhas têm volume; cabelo e barba são
    esculpidos no Blender. hair: "under" é só o cabelo que aparece embaixo do chapéu"""
    R = (3.95, 3.75, 4.85)
    # pescoço que nasce largo dos ombros e queixo que dá forma ao rosto
    P = [ball((0, 0, 4.6), R, "skin", (13, 8)), loft([(-1.9, -0.35, 0, 2.5, 3.1), (-0.6, -0.3, 0, 1.95, 2.15), (1.8, -0.3, 0, 1.95, 1.95)], "skin", 10)]
    P.append(mask("face", [v + 0.05 for v in R], 4, 4, -4))
    # nariz: ponte lisa que abre nas narinas
    P += [ball((3.72, 0, 4.85), (0.95, 0.5, 1.35), "skin", (8, 5)), ball((4.2, 0, 3.98), (0.56, 0.66, 0.5), "skin", (8, 5))]
    if ears:
        for s in (1, -1):
            P.append(ball((-0.2, s * 3.78, 4.55), (0.9, 0.42, 1.3), "skin", (7, 5)))
    if hair == "under":
        P.append(ball((-1.25, 0, 4.3), (3.5, 3.95, 4.5), "hair", (14, 6), lo=0.36, hi=0.76))
    elif hair:
        P.append(M("cabelo_" + HAIR.get(hair, hair)))
    if beard:
        P.append(M("barba_" + (beard if isinstance(beard, str) else "castanha")))
    return P


def loft(r, tile, n=14, tint=False, c=(0, 0, 0), f=0, sd=0, p=2, k=0):
    """anéis [z, x, y, rx, ry, prega]: tronco, membros e saias"""
    d = {"t": "loft", "c": list(c), "r": [list(q) for q in r], "tile": tile, "n": n}
    if tint:
        d["tint"] = True
    if f:
        d["f"], d["sd"] = f, sd
    if p != 2:
        d["p"] = p
    if k:
        d["k"] = k                # quantas vezes a textura é mais fina que o normal
    return d


HANDS = {"skin": "mao", "leather": "luva", "iron": "manopla", "steel": "manopla"}


def arm(sleeve, cuff, glove="skin", side=1):
    """braço com ombro, músculo e cotovelo; a manga do antebraço termina numa barra solta"""
    armor = sleeve in ("mail", "steel")
    f = 0 if armor else 5
    up = [loft([(2.35, 0, -side * 0.5, 0.01, 0.01), (2.0, 0, -side * 0.3, 1.5, 1.5), (0.9, 0, 0, 2.35, 2.35), (-0.9, 0.05, side * 0.05, 2.5, 2.45), (-3.6, 0.1, 0, 2.25, 2.1, 0.05), (-6.4, 0, 0, 1.95, 1.8, 0.12), (-8.7, -0.05, 0, 1.85, 1.75, 0.1)], sleeve, 12, f=f, k=3)]
    # cotovelo fechado; antebraço cheio perto do cotovelo e fino no punho
    lo = [ball((0, 0, 0), (1.86, 1.78, 1.8), cuff, (8, 4))]
    if glove == "skin" and cuff != "skin":
        lo.append(loft([(0, 0, 0, 1.84, 1.76), (-1.9, 0.1, 0, 2.05, 1.95, 0.08), (-4.2, 0.05, 0, 1.85, 1.75, 0.14), (-6.0, 0, 0, 1.75, 1.65, 0.16)], cuff, 12, f=5, sd=2, k=3))
        lo.append(loft([(-5.75, 0, 0, 1.82, 1.72), (-6.75, 0, 0, 1.74, 1.64)], cuff, 12, k=3))
    else:
        lo.append(loft([(0, 0, 0, 1.84, 1.76), (-1.9, 0.1, 0, 2.0, 1.88), (-4.2, 0.05, 0, 1.68, 1.55), (-6.4, 0, 0, 1.3, 1.28)], cuff, 12, k=3))
    lo.append(M(HANDS[glove] + ("_e" if side > 0 else "_d")))
    return up, lo


BOOTS = {"boot": "bo_bota", "shoe": "bo_sapato", "iron": "bo_greva", "steel": "bo_greva"}


def leg(th, sh, boot="boot"):
    """coxa cheia que afina no joelho; panturrilha atrás; o calçado é esculpido"""
    f = 0 if th in ("mail", "steel") else 5
    up = [loft([(1.6, 0, 0, 2.6, 2.5), (-1, 0.1, 0, 3.05, 2.85, 0.05), (-5, 0.15, 0, 2.8, 2.6, 0.08), (-9.5, 0.1, 0, 2.3, 2.2, 0.1), (-13.4, 0, 0, 2.15, 2.05, 0.06)], th, 12, f=f, k=3)]
    lo = ([] if BOOTS[boot] == "bo_greva" else [ball((0, 0, 0), (2.2, 2.08, 2.1), th, (8, 4))]) + [loft([(0, 0, 0, 2.18, 2.06), (-2.6, -0.2, 0, 2.28, 2.1, 0.06), (-5.2, -0.3, 0, 2.05, 1.9)], sh if boot == "shoe" else th, 12, f=f, k=3), M(BOOTS[boot])]
    return up, lo


E = (1.28, 0.84)

# o contorno do tronco: altura, avanço, fundura e largura. Cintura, peito cheio, queda dos ombros até o pescoço
TRONCO_ = [(0, 0, 3.85, 5.75), (3, 0.05, 3.72, 5.5), (7, 0.15, 3.95, 5.9), (11, 0.35, 4.5, 6.6), (13.8, 0.25, 4.5, 6.9), (15.8, 0, 3.9, 6.35), (17.1, -0.2, 2.9, 4.5), (18.4, -0.3, 2.1, 2.7)]


def contorno(z):
    for a, b in zip(TRONCO_, TRONCO_[1:]):
        if z <= b[0]:
            t = max(0, (z - a[0]) / (b[0] - a[0]))
            return [a[k] + (b[k] - a[k]) * t for k in range(1, 4)]
    return list(TRONCO_[-1][1:])


def TRONCO(tile, tint=False, o=0.0, z0=0.0, z1=18.4, n=18, f=0, a=0.17):
    """roupa que segue o tronco com folga o"""
    zs = [z0] + [q[0] for q in TRONCO_ if z0 + 0.4 < q[0] < z1 - 0.4] + [z1]
    r = []
    for z in zs:
        x, rx, ry = contorno(z)
        r.append((z, x, 0, rx + o, ry + o) + ((a * (1.4 - z / 16),) if f else ()))
    return loft(r, tile, n, tint, f=f, p=2.25)


def frente(y, z, o=0.0):
    """x da frente da roupa num ponto do peito"""
    x, rx, ry = contorno(z)
    return x + (rx + o) * max(0, 1 - (abs(y) / (ry + o)) ** 2.25) ** (1 / 2.25)


def body(R, o, seated=False):
    """monta o corpo. o: roupas. Pivô do tronco no quadril."""
    root = "root"
    if not seated:
        R.part("root", None, (0, 0, 0))
    hip = o.get("hip", (0, 0, 25))
    sk = o.get("skirt", o["torso"])
    L = o.get("skirtL", 8)
    armor = o["torso"] in ("mail", "steel")
    # por baixo de uma túnica fechada o tronco não aparece: não vale os triângulos
    g = ([] if o.get("cover") else [TRONCO(o["torso"], o.get("torsoTint", False), f=0 if armor else 6)]) + [M("ac_cinto")]
    # roda da barra: quanto mais comprida, mais funda, para a perna do passo não furar o pano
    hx, hy = o.get("hem", min(9.4, 3.5 + 0.36 * L)), min(9.6, 5.9 + 0.19 * L)
    # saia da túnica: cai do cinto em pregas que se abrem na barra. Não é do tronco: cai em pé quando o corpo se
    # curva, e a frente e as costas abrem cada uma com a perna que vai para o seu lado
    sa = loft([(1.0, 0, 0, 3.95, 5.85), (-L * 0.3, 0.05, 0, 3.95 + (hx - 3.95) * 0.36, 5.85 + (hy - 5.85) * 0.4, 0.12), (-L * 0.7, 0.1, 0, 3.95 + (hx - 3.95) * 0.76, 5.85 + (hy - 5.85) * 0.78, 0.32), (-L, 0.1, 0, hx, hy, 0.48)], sk, 20, o.get("skirtTint", False), f=7, sd=o.get("sd", 0))
    cos = ball((0, 0, 0.2), (3.9, 5.75, 2.3), sk, (12, 5), tint=o.get("skirtTint", False), hi=0.55)   # tapa o vão entre o cinto e a saia
    if seated:
        g += [sa, cos]
    g += o.get("chest", [])
    R.part("torso", o.get("parent", root), hip, g)
    R.part("head", "torso", (0, 0, 18), o["head"])
    for s, n in ((1, "L"), (-1, "R")):
        up, lo = arm(o["sleeve"], o.get("cuff", o["sleeve"]), o.get("glove", "skin"), s)
        R.part("arm" + n, "torso", (0, s * 7.4, 14.8), up + o.get("shoulder", []))
        R.part("fore" + n, "arm" + n, (0, 0, -8.5), lo)
    if not seated:
        for s, n in ((1, "L"), (-1, "R")):
            up, lo = leg(o["legs"], o.get("shins", o["legs"]), o.get("boot", "boot"))
            R.part("leg" + n, "root", (0, s * 2.9, 25), up)
            R.part("shin" + n, "leg" + n, (0, 0, -12.6), lo)
        R.part("skirt", root, hip, [dict(sa, h=1)] + o.get("waist", []))
        R.part("aba", root, hip, [dict(sa, h=-1), cos])


HAND = (0, 0, -9)


def straw_hat():
    return [M("ch_palha")]


def GOLA(tile, tint, rings, n=18, f=6, sd=0):
    """pano que assenta nos ombros: [(altura, folga, prega)], sempre por fora da roupa de baixo"""
    r = []
    for z, o, a in rings:
        x, rx, ry = contorno(z)
        r.append((z, x, 0, rx + o, ry + o, a))
    return loft(r, tile, n, tint, f=f, sd=sd, p=2.2)


def SCARF():
    """lenço no pescoço na cor do reino, em dobras, com a ponta no peito"""
    return [GOLA("cloth", True, [(14.9, 0.45, 0.05), (15.9, 0.75, 0.18), (17.1, 0.95, 0.26), (18.2, 0.8, 0.22), (19.0, 0.25, 0.05)]),
            *ponta([(15.4, 0, 2.9), (13.4, 0, 1.9), (10.9, 0, 0.35)], 0.3)]


def ponta(L, o):
    """tira de pano caída no peito, acompanhando a curva da roupa. L: (altura, centro, meia largura)"""
    P = []
    for (za, ya, wa), (zb, yb, wb) in zip(L, L[1:]):
        for s in (-1, 1):
            a = [(frente(y, z, o), y, z) for y, z in ((ya + min(0, s) * wa, za), (ya + max(0, s) * wa, za), (yb + max(0, s) * wb, zb), (yb + min(0, s) * wb, zb))]
            P.append(quad(*a, "cloth", True, (1, s * 0.25, 0.2)))
    return P


POUCH = [M("ac_bolsa")]


def peasant():
    R = Rig("peasant")
    body(R, {"torso": "wool", "sleeve": "wool_l", "cuff": "wool_l", "legs": "trouser", "shins": "trouser", "boot": "shoe", "skirtL": 8,
             "head": head(False, "hair") + straw_hat(), "chest": SCARF() + POUCH})
    h = HAND
    R.part("axe", "foreR", h, [M("ar_machado")])
    R.part("pick", "foreR", h, [M("ar_picareta")])
    R.part("hammer", "foreR", h, [M("ar_martelo")])
    R.part("sickle", "foreR", h, [M("ar_foice")])
    # cesto no chão, na frente de quem colhe frutas
    R.part("basket", "root", (10.5, 0, 0), [M("ca_cesto_fruta")])
    # lenha no ombro direito, no sentido de quem anda, a mão por cima; feixe de trigo no ombro, espigas para trás
    R.part("bwood", "torso", (1.5, -10.6, 16.4), [M("ca_lenha")])
    R.part("bwheat", "torso", (2.5, -10.2, 21.6), [M("ca_trigo")])
    R.part("bstone", "torso", (8.2, 0, 6), [M("ca_pedra")])
    R.part("biron", "torso", (8, 0, 5), [M("ca_ferro")])
    R.part("bfood", "torso", (8, 0, 5), [M("ca_comida")])
    return R


def SURCOAT():
    """túnica sem mangas na cor do reino, por cima da malha"""
    return [TRONCO("cloth", True, 0.38, 1.3, 17.3, 20, 6, 0.18)]


def PEITO(z=9.2, s=5.2, o=0.62):
    """a insígnia do reino bordada no peito, acompanhando a curva"""
    P, m, n = [], s / 2, 4
    for k in range(n):
        a, b = -m + s * k / n, -m + s * (k + 1) / n
        P.append(quad((frente(a, z + m, o), a, z + m), (frente(b, z + m, o), b, z + m), (frente(b, z - m, o), b, z - m), (frente(a, z - m, o), a, z - m), "em1", True, (1, (a + b) / 14, 0.1), None, (k / n, 0, (k + 1) / n, 1)))
    return P


def spearman():
    R = Rig("spearman")
    body(R, {"torso": "canvas", "sleeve": "canvas", "cuff": "leather", "glove": "leather", "legs": "trouser", "shins": "trouser", "skirt": "cloth", "skirtTint": True,
             "head": head(True, "under") + [M("el_chapeu")],
             "cover": True, "chest": SURCOAT() + [GOLA("canvas", False, [(16.2, 0.55, 0.05), (17.4, 0.7, 0.14), (19.2, 0.4, 0.05)], 14)] + PEITO()})
    R.part("spear", "foreR", HAND, [M("ar_lanca")])
    R.part("shield", "foreL", (0, 2.6, -5), ROUND())
    return R


def ROUND(emblem=True):
    """escudo redondo esculpido, com a insígnia na roda do meio"""
    P, m = [M("es_redondo")], 4.1
    if emblem:
        P.append(quad((m, 2.62, m), (-m, 2.62, m), (-m, 2.62, -m), (m, 2.62, -m), "em1", True, (0.2, 0.9, 0.4)))
    return P


def HEATER(w=14, h=18.6):
    """escudo de cavaleiro esculpido; a insígnia acompanha o bojo"""
    P = [M("es_infante" if h < 19 else "es_cavaleiro")]
    front = lambda x: 1.5 + 2.5 * (1 - (x / (w / 2)) ** 2)
    e, ez, m = w * 0.64, h * 0.07, 4
    for k in range(m):
        xa, xb = e / 2 - k * e / m, e / 2 - (k + 1) * e / m
        P.append(quad((xa, front(xa) + 0.2, ez + e / 2), (xb, front(xb) + 0.2, ez + e / 2), (xb, front(xb) + 0.2, ez - e / 2), (xa, front(xa) + 0.2, ez - e / 2), "em1", True, ((xa + xb) / w * 0.6, 1, 0.4), None, (k / m, 0, (k + 1) / m, 1)))
    return P


def swordsman():
    R = Rig("swordsman")
    body(R, {"torso": "mail", "sleeve": "mail", "cuff": "mail", "glove": "leather", "legs": "mail", "shins": "mail", "boot": "steel", "skirt": "cloth", "skirtTint": True, "skirtL": 10,
             "head": head(False, None, False) + [M("el_nasal")], "shoulder": [M("ac_ombreira")], "cover": True, "chest": SURCOAT() + PEITO()})
    R.part("sword", "foreR", HAND, [M("ar_espada")])
    R.part("shield", "foreL", (0, 2.4, -4), HEATER())
    return R


def king():
    """o comandante a pé: coroa, barba, gola de pele, túnica com a cor do reino e capa"""
    R = Rig("king")
    body(R, {"torso": "mail", "sleeve": "mail", "cuff": "leather", "glove": "leather", "legs": "trouser", "shins": "leather", "skirt": "cloth", "skirtTint": True, "skirtL": 13,
             "head": head("rei") + [M("el_coroa", 0, 0, 0.6)], "shoulder": [M("ac_ombreira_ouro")], "cover": True, "chest": SURCOAT() + PEITO(7.0) + [M("ac_gola")]})
    R.part("cape", "torso", (-4.6, 0, 15), [M("ac_capa")])
    R.part("sword", "foreR", HAND, [M("ar_espada_rei")])
    return R


BOW_H, BOW_D, BOW_Z, BOW_P = 22, 7, 2, 4        # meia altura, barriga, linha da flecha acima do punho, meio punho


def BOW_AT(z, full=False):
    """a curva do arco em repouso: x para uma altura z medida da linha da flecha"""
    t = z / BOW_H
    x = (1 - t * t) * BOW_D - BOW_D
    return (x, 0, z + BOW_Z) if full else (x, z)


def CAPELET(tile="cloth", tint=True):
    """gola do capuz: cobre os ombros em pregas"""
    return [loft([(11.8, 0.1, 0, 5.9, 9.6, 0.4), (13.8, 0.1, 0, 5.4, 9.0, 0.28), (15.8, 0, 0, 4.8, 7.2, 0.16), (17.4, -0.2, 0, 3.6, 4.6, 0.08), (18.6, -0.3, 0, 2.6, 3.0)], tile, 20, tint, f=7)]


def archer():
    R = Rig("archer")
    body(R, {"torso": "leather", "sleeve": "wool_g", "cuff": "leather", "glove": "leather", "legs": "trouser", "shins": "leather", "skirt": "wool_g", "skirtL": 8,
             "head": head(False, "under", False) + [M("ch_capuz")], "chest": CAPELET() + [M("ac_aljava")]})
    # arco longo no plano XZ, barriga para a frente (+x). O punho fica parado; as lâminas vergam para trás
    # e cada metade da corda vai da ponta da lâmina até a mão, sempre do mesmo comprimento
    R.part("bow", "foreL", HAND, [M("ar_arco")])
    x0, z0 = BOW_AT(BOW_H * 0.18)
    x1, z1 = BOW_AT(BOW_H)
    for s, nm, m in ((1, "U", "ar_lamina_c"), (-1, "D", "ar_lamina_b")):
        R.part("limb" + nm, "bow", (x0, 0, BOW_Z + s * z0), [M(m)])
        R.part("str" + nm, "limb" + nm, (x1 - x0, 0, s * (z1 - z0)), [beam((0, 0, 0), (0, 0, -s * BOW_H), 0.3, 0.3, "rope")])
    R.part("arrow", "foreR", HAND, moved(ARROW(), 11, 0, 0))
    return R


def knight():
    R = Rig("knight")
    R.part("root", None, (0, 0, 0))
    # cavalo
    b = [ball((0, 0, 0), (19, 7.6, 8.6), "hide", (12, 8)), ball((12, 0, 2), (8.4, 6.0, 8.6), "hide", (10, 6)), ball((-12, 0, 1.6), (8, 6, 7.2), "hide", (10, 6)),
         # caparazão na cor do reino: cai do lombo em pregas dos dois lados
         loft([(4.6, 0, 0, 20.9, 9.0), (0, 0, 0, 21.9, 9.7, 0.15), (-6, 0, 0, 22.8, 10.3, 0.5), (-13, 0, 0, 23.6, 10.9, 0.95)], "cloth_trim", 30, True, f=11),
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
                                          M("ve_testeira"),
                                          cyl((10, 0, -4.4), (0.6, 0, 0.3), 3.6, None, "leather", None, 9)])
    R.part("htail", "hbody", (-19, 0, 5), [cyl((0, 0, 0), (-5, 0, -7), 1.6, 2.6, "hair", None, 7), cyl((-5, 0, -7), (-2, 0, -13), 2.6, 0.5, "hair", None, 7)])
    for n, x, y in (("FL", 12, 4), ("FR", 12, -4), ("BL", -13, 3.8), ("BR", -13, -3.8)):
        back = n[0] == "B"
        R.part("h" + n, "root", (x, y, 30), [cyl((0, 0, 2), (0, 0, -17), 3.5 if back else 3.3, 2.1, "hide", None, 8)])
        R.part("k" + n, "h" + n, (0, 0, -14.6), [cyl((0, 0, 1), (0, 0, -12.4), 2, 1.6, "hide", None, 8), cyl((0, 0, -11), (0.6, 0, -4.4), 1.9, 2.8, "boot", None, 8)])
    body(R, {"torso": "steel", "sleeve": "mail", "cuff": "steel", "glove": "iron", "legs": "steel", "skirt": "cloth", "skirtTint": True, "skirtL": 7,
             "hip": (-1, 0, 13.6), "parent": "hbody", "head": head(False, None, False) + [M("el_grande")], "shoulder": [M("ac_ombreira")],
             "cover": True, "chest": SURCOAT() + PEITO()}, True)
    for s, n in ((1, "L"), (-1, "R")):
        up, lo = leg("steel", "steel", "iron")
        R.part("leg" + n, "hbody", (1, s * 7.2, 12), up)
        R.part("shin" + n, "leg" + n, (0, 0, -12.6), lo)
    R.part("sword", "foreR", HAND, [M("ar_montante")])
    R.part("shield", "foreL", (0, 2.2, -4), HEATER(14.4, 20))
    return R

# ------------------------------------------------------------------ máquinas

def crew(R, name, x, y):
    """homem da guarnição: corpo inteiro numa peça, pernas e braços soltos para andar"""
    g = [TRONCO("canvas", f=6, n=16), M("ac_cinto"), loft([(1.0, 0, 0, 3.95, 5.85), (-3.5, 0.05, 0, 4.6, 6.8, 0.2), (-8, 0.1, 0, 5.1, 7.6, 0.4)], "canvas", 16, f=7), ecyl((0, 0, -7), (0, 0, 0.1), 5.4, 5.4, E, "dark", None, 10)] + SCARF()
    g += [dict(d) for d in moved(head(True, "under") + [M("el_calota")], 0, 0, 18)]
    # são figurantes do veículo: bastam as peças do segundo nível
    leve = lambda P: [dict(d, l=1) if d["t"] == "mesh" else d for d in P]
    R.part(name, "root", (x, y, 25), leve(g))
    for s, n in ((1, "a"), (-1, "b")):
        up, lo = arm("canvas", "leather", "leather", s)
        R.part(name + "r" + n, name, (1, s * 7, 14.6), leve(up))
        R.part(name + "f" + n, name + "r" + n, (0, 0, -8.2), leve(lo))
        u2, l2 = leg("trouser", "trouser")
        R.part(name + "l" + n, name, (0, s * 2.9, 0), leve(u2 + moved(l2, 0, 0, -12.6)))


GRIP = (-13, 10)         # travessas do tronco do aríete, uma para cada homem


def RODA(r=13):
    return [M("ve_roda", s=round(r / 13, 4))]


def ram():
    R = Rig("ram")
    R.part("root", None, (0, 0, 0))
    W = 19
    # carreta de vigas amarradas, couros crus na cor do reino por cima, tronco com cabeça de carneiro
    R.part("frame", "root", (0, 0, 0), [M("ve_ariete"), M("ve_ariete_couro")])
    R.part("log", "root", (0, 0, 31), [M("ve_tronco")])
    for n, x in (("ropeF", 23.5), ("ropeB", -23.5)):
        R.part(n, "root", (x, 0, 71), [cyl((0, s, 0), (0, s * 5, -38), 0.8, None, "rope", None, 5) for s in (-1, 1)])
    for n, x, s in (("wFL", 28, 1), ("wFR", 28, -1), ("wBL", -28, 1), ("wBR", -28, -1)):
        R.part(n, "root", (x, s * (W + 5.5), 13), RODA())
    crew(R, "m1", -27, 10.5)
    crew(R, "m2", -4, -10.5)
    return R


DRUM, CRANK, MAN = (-47, 24), 5, (-62, 20)      # eixo do sarilho, braço da manivela, onde ficam os homens
NROPE, ROPE = 9, 6.6
LOW, HOOK = 13, (-44, -2.6)                     # braço abaixado (graus) e onde a corda engata nele


def catapult():
    R = Rig("catapult")
    R.part("root", None, (0, 0, 0))
    W = 14
    R.part("frame", "root", (0, 0, 0), [M("ve_catapulta"), cyl((30, 0, 19), (0, 0, 34), 1.2, None, "pole", None, 6), quad((30 - 16, 0, 52), (30, 0, 52), (30, 0, 42), (30 - 16, 0, 42), "flag", True, (0, 0.5, 0.7))] + emblema((23.4, 0, 47), 8.4))
    R.part("arm", "frame", (2, 0, 20), [M("ve_catapulta_braco")])
    R.part("stone", "arm", (-53, 0, 8), [M("pr_pedra", s=0.95)])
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
        R.part(n, "frame", (x, s * (W + 8), 13), RODA())
    crew(R, "m1", MAN[0], MAN[1])
    crew(R, "m2", MAN[0], -MAN[1])
    # a pedra que sai do cesto nas mãos do segundo homem
    R.part("ammo", "root", (0, 0, 0), [M("pr_pedra", s=0.95)])
    return R


# ------------------------------------------------------------------ navios

def ship(war):
    """casco, castelos e carga são esculpidos; mastro, cabos e remos continuam simples"""
    R = Rig("warship" if war else "transport")
    R.part("root", None, (0, 0, 0))
    L, W, H = (84, 19, 17) if war else (70, 22, 20)
    mz = 104 if war else 92
    P = [M("na_casco_g" if war else "na_casco_t"), cyl((2, 0, 6), (0, 0, mz - 6), 3, 1.8, "pole", None, 10), cyl((2, 0, mz - 16), (0, 0, 7), 5.4, 7, "planks_d", "planks_h", 12), cyl((2, 0, mz - 9.4), (0, 0, 1.2), 7.3, 7.3, "timber", None, 12)]
    for s in (-1, 1):
        for x in (-34, -25, -16, -7):
            P.append(cyl((x, s * W * 0.94, H + 1), (2 - x, -s * W * 0.94, mz - 20 - H), 0.42, None, "rope", None, 4))
    P.append(cyl((L + 4, 0, H + 16), (-L - 2, 0, mz - 34), 0.5, None, "rope", None, 4))
    P.append(cyl((-L + 4, 0, H + 15), (L - 2, 0, mz - 33), 0.5, None, "rope", None, 4))
    if war:
        for s in (-1, 1):
            for k in range(7):
                # escudos na borda: longe do olho, bastam os mais leves
                P += [dict(d, l=1) if d["t"] == "mesh" else d for d in moved(ROUND(), -40 + k * 13, s * (W + 1.4), H + 1, 0 if s > 0 else 180)]
    R.part("hull", "root", (0, 0, 0), P)
    sw, sh = (58, 56) if war else (52, 50)
    z = mz - 26 - sh
    k = sh / 56
    m = sh * 0.42 * 0.6
    # o brasão acompanha a barriga da vela
    bow = lambda v: (math.sin((1 - v) * PI * 0.86 + 0.18) * 9.5 + 0.9) * k + 0.25
    V = [M("na_vela", 0, 0, z, k)]
    zc = z + sh * 0.5
    for q in range(4):
        a, b = m - 2 * m * q / 4, m - 2 * m * (q + 1) / 4
        xa, xb = bow(0.5 + a / sh), bow(0.5 + b / sh)
        V.append(quad((xa, -m, zc + a), (xa, m, zc + a), (xb, m, zc + b), (xb, -m, zc + b), "em1", True, (0.6, 0.2, 0.4), None, (0, q / 4, 1, (q + 1) / 4)))
    V += [cyl((-1, -sw / 2 - 4, z + sh + 0.6), (0, sw + 8, 0), 1.8, None, "pole", None, 8)] + [cyl((-1, -sw / 2 + sw * (j + 0.5) / 7, z + sh - 0.8), (0, 0, 2.6), 2.1, None, "rope", None, 7) for j in range(7)]
    # escotas: da barra da vela até a borda do navio
    V += [cyl((1.6 * k, s * (sw / 2 - 1), z + 1), (-24, -s * (sw / 2 - W * 0.8), H - z + 2), 0.36, None, "rope", None, 4) for s in (1, -1)]
    R.part("sail", "hull", (5, 0, 0), V)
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
        sl = float(mix("sl"))
        d = slerp(a["d"], b["d"], f) if tool else None
        # nenhuma das mãos solta a arma: se a de trás ou a da frente não alcança, é a arma que chega mais perto
        for _ in range(5):
            _, _, _, hand, m1 = reach(T, at, -1, G, mix("pR", (-0.35, -0.8, -0.5)), near.get("armR"))
            pull = np.zeros(3)
            if m1 > 0.02:
                pull += unit(T @ np.array([0, -7.4, SHOULDER]) + at - G) * m1
            if tool and isinstance(a.get("l"), (int, float)) and isinstance(b.get("l"), (int, float)):
                H = G + d * (a["l"] * (1 - f) + b["l"] * f - sl)
                m2 = reach(T, at, 1, H, mix("pL", (-0.35, 0.8, -0.5)), near.get("armL"))[4]
                if m2 > 0.02:
                    pull += unit(T @ np.array([0, 7.4, SHOULDER]) + at - H) * m2
            if not pull.any():
                break
            G = G + pull
        near["armR"], fr, F, hand, m1 = reach(T, at, -1, G, mix("pR", (-0.35, -0.8, -0.5)), near.get("armR"))
        pose["armR"], pose["foreR"] = near["armR"], (0, fr, 0)
        m2 = 0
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
    if res in ("wood", "wheat"):
        # a carga vai no ombro direito, a mão segura por cima e o corpo compensa o peso
        e, bend, _, _, _ = reach(np.eye(3), np.zeros(3), -1, (8.4, -10.8, 25.4) if res == "wood" else (8.0, -10.6, 26.6), (0.7, -0.75, -0.2), None)
        return {"armR": e, "foreR": (0, bend, 0), "armL": (12, 6, 0), "foreL": (0, -26, 0), "torso": (5, 7 if res == "wood" else 5, 4), "head": (5, -4, 6)}
    # cesto e pedra: as duas mãos encostam mesmo na carga (contas de braço no espaço do tronco)
    P = {"torso": (0, 4, 0)}
    at = (8.2, 5.7, 5.4) if res == "stone" else (8.0, 6.6, 9.4)
    for side, n in ((1, "L"), (-1, "R")):
        e, bend, _, _, _ = reach(np.eye(3), np.zeros(3), side, (at[0], side * at[1], at[2]), (-0.5, side * 0.6, -0.7), None)
        P["arm" + n], P["fore" + n] = e, (0, bend, 0)
    return P


PASSADA = {"walk": 1.02, "carry": 0.82, "curta": 0.8}      # casas que a pessoa avança num ciclo (a casa tem 48 unidades)


def steps(base, amp=30, arms=True, lean=3, bob=1.1, passada="walk"):
    """caminhada pela trajetória dos pés (passos.py): o pé de apoio recua exatamente o que o corpo avança"""
    return [K(t, p, 0) for t, p in passos.andar(base, PASSADA[passada] * 48, arms, lean, bob, amp=amp, apoio=0.6 if passada == "carry" else 0.55, ergue=3.4 if passada == "walk" else 2.8)]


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
            A["carry_" + res] = anim(steps(mg(B, carry_pose(res)), 24, False, 4, 0.8, "carry"), 12, 1.0, True, None, hide("b" + res))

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
    f2 = mg(B, {"root": (0, -88, 8, 4, 0, 4.6), "legL": (6, -10, 0), "shinL": (0, 14, 0), "legR": (-8, -24, 0), "shinR": (0, 40, 0), "armL": (62, 10, 0), "foreL": (0, -7, 0), "armR": (-70, 9, 0), "foreR": (0, -8, 0), "head": (0, 6, 34), "torso": (0, -2, 0)})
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


def stand(p, name, at, r=(0, 0, 0), off=(0, 0, 0), left=None, right=None, near=None, step=0.0, crouch=0.0, solto=False):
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
            if near is not None and solto:
                # mão livre passando rente ao ombro: faz a volta pela frente do corpo
                S = T @ np.array([1, s * 7, 14.6]) + o
                d = np.array(H, float) - S
                fr, r2 = float(d @ T[:, 0]), float(d @ d)
                if r2 < 81:
                    H = np.array(H, float) + T[:, 0] * (math.sqrt(max(0, 81 - r2 + fr * fr)) - fr)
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


def empurra(p, name, s, a, c, lean):
    """pernas de quem empurra: a = vaivém da passada, c = qual pé está no ar (sai do chão por baixo da roupa)"""
    g = PUXO * a * s
    p[name + "la"] = (0, -lean - g, 0, 0, 0, 2.3 * max(0, s * c))
    p[name + "lb"] = (0, -lean + g, 0, 0, 0, 2.3 * max(0, -s * c))


PUXO = 24.5
agacha = lambda a: 25 * (1 - math.cos(math.radians(PUXO * a))) + 0.1


def amacia(ks, tol=26):
    """cotovelo que vira de repente: a virada se espalha pelos quadros vizinhos"""
    for n in ("m1ra", "m1rb", "m2ra", "m2rb", "m1fa", "m1fb", "m2fa", "m2fb"):
        V = [np.array(tuple(k["pose"].get(n, ()))[:3] + (0,) * (3 - len(tuple(k["pose"].get(n, ()))[:3])), float) for k in ks]
        for _ in range(4):
            for i in range(1, len(V)):
                d = V[i] - V[i - 1]
                if abs(d).max() > tol:
                    if i > 1:
                        V[i - 1] = V[i - 1] + d * 0.25
                    if i < len(V) - 1:
                        V[i] = V[i] - d * 0.25
        for k, v in zip(ks, V):
            k["pose"][n] = tuple(v)
    return ks


def wheel_turn(p, t):
    # oito raios e doze cravos: meia volta fecha o ciclo
    for w in WH:
        p[w] = (0, t * 180, 0)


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
        c = math.cos(t * 2 * PI)
        p = crewed(a * 4, 33, 0, None, agacha(a))
        p["frame"] = (0, 0, 0, 0, 0, abs(a) * 0.5)
        for s, n in ((1, "m1"), (-1, "m2")):
            empurra(p, n, s, a, c, 33)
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

    def calm(lean, yaw, down=6):
        p = {"arm": (0, LOW, 0)}
        h = rope(p, LOW)
        for n, s in (("m1", 1), ("m2", -1)):
            l, r = grip(-90, s)
            worst[0] = max(worst[0], stand(p, n, (MAN[0], s * MAN[1]), (0, lean, 0), (2, 0, 0), l, r, None, 6 if down == 6 else 0, down))
        return p, h + ["ammo"]
    p0, h0 = calm(18, 0)
    p1, h1 = calm(22, 0)
    A["idle"] = anim([K(0, p0, 1, h0), K(0.5, p1, 1, h1), K(1, p0, 1, h0)], 10, 4.0, True, None, h0)
    ks = []
    for k in range(9):
        t = k / 8
        p, h = calm(30, 0, agacha(math.sin(t * 2 * PI)))
        p["frame"] = (0, 0, 0, 0, 0, abs(math.sin(t * 2 * PI)) * 0.4)
        a = math.sin(t * 2 * PI)
        for n, s in (("m1", 1), ("m2", -1)):
            empurra(p, n, s, a, math.cos(t * 2 * PI), 30)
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
        worst[0] = max(worst[0], stand(p, "m1" if s > 0 else "m2", (at[0], at[1]), (0, lean, yaw), off, l, r, near, 4, crouch, not W0 <= t <= W1))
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
    A["attack"] = anim(amacia(ks), 48, D, False, HIT / D, h0)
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
    HIP_L = {"l": (1.8, 7.0, 22.8), "pL": (-0.35, 1, 0.25)}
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
    import unidades3
    unidades3.make(R, A)
    for k, D in A.items():
        if "skirt" in R[k].idx:
            # a queda começa da pose em que a pessoa estava parada
            D["dead"]["keys"][0]["pose"] = dict(D["idle"]["keys"][0]["pose"])
        for n, a in D.items():
            # quem anda sobre duas pernas fica com os pés plantados; depois saem os quadros que não fazem falta
            if k in ("peasant", "spearman", "swordsman", "archer", "king", "doctor", "musketeer") and n not in ("dead", "walk") and not n.startswith("carry_"):
                passos.firmar(a)
            if "skirt" in R[k].idx:
                passos.vestir(a, R[k] if n == "dead" else None)
            a["keys"] = passos.enxugar(a["keys"])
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
            anims[an]["stride"] = dict({"knight": 2.57, "ram": 0.85, "catapult": 0.85, "transport": 2.2, "warship": 2.4}, **__import__("unidades2").STRIDE, **__import__("unidades3").STRIDE).get(R.name, PASSADA["carry" if an != "walk" else "curta" if R.name == "doctor" else "walk"])
    return {"parts": R.parts, "anims": anims}
