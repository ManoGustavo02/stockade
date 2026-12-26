# Construções e objetos da 1.4.0: mercado, cabana de pesca, galinheiro, peças de ponte, jazida de ouro,
# plantas e pedras de beira de rio. 48 unidades por casa; frente = +y.
import math, random
from obras import (box, hexa, cyl, ball, quad, beam, moved, Face, window, door, arch, sign_wall, sign_hang, banner, flag, gable_roof, shed_roof, hip_roof,
                   timber_house, torch, barrel, crate, log, logpile, sack, rocks, bale, tuft, wheel, rail_fence, PI)


# ------------------------------------------------------------------ mercado

def AWNING(x0, x1, y0, y1, zb, zf, n=8, tinted=True):
    """toldo listrado: panos na cor do reino e crus, com a barra recortada na frente (+y)"""
    P = []
    for k in range(n):
        a, b = x0 + (x1 - x0) * k / n, x0 + (x1 - x0) * (k + 1) / n
        t = k % 2 == 0
        tile = "cloth" if t else "canvas"
        # leve barriga no meio do pano
        ym, zm = (y0 + y1) / 2, (zb + zf) / 2 - 2.2
        for (ya, za, yb, zb_) in ((y0, zb, ym, zm), (ym, zm, y1, zf)):
            P.append(hexa([(b, yb, zb_), (b, ya, za), (a, ya, za), (a, yb, zb_)], [(b, yb, zb_ - 0.9), (b, ya, za - 0.9), (a, ya, za - 0.9), (a, yb, zb_ - 0.9)], tile, tile, None, t and tinted))
        m = (a + b) / 2
        P.append(quad((b, y1 + 0.2, zf), (a, y1 + 0.2, zf), (a + (m - a) * 0.25, y1 + 0.6, zf - 7), (b - (b - m) * 0.25, y1 + 0.6, zf - 7), tile, t and tinted, (0, 1, 0.3)))
        P.append(quad((a, y1, zf), (b, y1, zf), (b - (b - m) * 0.25, y1 + 0.4, zf - 7), (a + (m - a) * 0.25, y1 + 0.4, zf - 7), tile, t and tinted, (0, -1, 0.3)))
    return P


def STALL(x0, x1, y0, y1, goods, n=8):
    """barraca: quatro esteios, toldo, balcão de tábuas com o que se vende"""
    P = []
    for x in (x0 + 2, x1 - 2):
        P += [box(x - 1.8, y0, -4, x + 1.8, y0 + 3.6, 54, "timber"), box(x - 1.8, y1 - 9.6, -4, x + 1.8, y1 - 6, 44, "timber")]
    P += [beam((x0 - 2, y0 + 1.8, 54), (x1 + 2, y0 + 1.8, 54), 3, 3), beam((x0 - 2, y1 - 7.8, 44.6), (x1 + 2, y1 - 7.8, 44.6), 3, 3)]
    P += AWNING(x0 - 4, x1 + 4, y0 - 3, y1 + 2, 58, 43, n)
    # balcão inclinado para quem compra
    P += [hexa([(x1 - 4, y1 - 5, 19), (x1 - 4, y1 - 23, 24), (x0 + 4, y1 - 23, 24), (x0 + 4, y1 - 5, 19)], [(x1 - 4, y1 - 5, 16.6), (x1 - 4, y1 - 23, 21.6), (x0 + 4, y1 - 23, 21.6), (x0 + 4, y1 - 5, 16.6)], "planks", "timber"),
          box(x0 + 5, y1 - 7.4, 0, x1 - 5, y1 - 6, 17, "planks_d")]
    for x in (x0 + 6, x1 - 8):
        P.append(box(x, y1 - 22, -2, x + 2.4, y1 - 19.6, 21, "timber"))
    return P + goods


def B_market():
    P = [box(4, 6, -5, 188, 186, 2.4, "stone_d", "cobble")]
    # casa do mercador ao fundo: térreo aberto em arcos de madeira, escritório em cima
    x0, y0, x1, y1 = 50, 14, 142, 74
    P += [box(x0, y0, 2, x1, y0 + 4, 46, "planks_h"), box(x0 - 2, y0 - 2, 2, x1 + 2, y1 + 2, 5, "stone_d", "stone_top")]
    for x in (x0 + 4, (x0 + x1) / 2, x1 - 4):
        for y in (y0 + 4, y1 - 4):
            P += [box(x - 3.6, y - 3.6, 2, x + 3.6, y + 3.6, 46, "timber"), box(x - 5.4, y - 5.4, 2, x + 5.4, y + 5.4, 11, "stone", "stone_top")]
    for xa, xb in ((x0 + 4, (x0 + x1) / 2), ((x0 + x1) / 2, x1 - 4)):
        for a, b in ((xa, 1), (xb, -1)):
            P.append(beam((a + b * 3, y1 - 4, 31), (a + b * 15, y1 - 4, 44), 3.4, 3.4))
    from obras2 import _upper, _chimney
    P += _upper(x0 - 4, y0 - 4, x1 + 4, y1 + 4, 46, 88, {"+y": [(66, 14, 14, 31, "janela+"), (126, 14, 14, 31, "janela+")], "-y": [(70, 14, 14, 31, "janela"), (120, 14, 14, 31, "janela")], "+x": [(44, 14, 14, 31, "janela")], "-x": [(44, 14, 14, 31, "janela")]})
    P += gable_roof(x0 - 4, y0 - 4, x1 + 4, y1 + 4, 88, 130, "clay", 8, 5, "x", "plaster") + _chimney(118, 24, 92, 146)
    P += sign_wall(Face("+y", y1 + 4), 96, 68, 25, "coin")
    # sob os arcos: a balança com o ouro, cofre e fardos
    P += [box(78, 40, 5, 114, 56, 22, "planks_d", "planks_h"), cyl((96, 48, 22), (0, 0, 13), 0.9, 0.7, "gold", None, 8), beam((87, 48, 34.4), (105, 48, 34.4), 0.9, 1.1, "gold"), cyl((96, 48, 22), (0, 0, 1.4), 3.6, 2.6, "gold", None, 12)]
    for x, h in ((87.6, 27), (104.4, 26)):
        P += [cyl((x, 48, h), (0, 0, 1.2), 2.4, 3.9, "gold", "gold", 12)] + [beam((x + math.cos(t) * 3.4, 48 + math.sin(t) * 3.4, h + 1), (x, 48, 34.2), 0.22, 0.22, "iron") for t in (0.3, 2.4, 4.5)]
    P += [ball((87.6 + math.cos(k * 2.1) * 1.6, 48 + math.sin(k * 2.1) * 1.6, 28.8), 1.0, "gold", (7, 5)) for k in range(4)] + [cyl((104.4, 48, 27), (0, 0, 3.4), 1.8, 1.6, "iron", "iron", 10)]
    P += crate(62, 30, 5, 17, 15, 6) + crate(63, 31, 20, 12, 11, 24) + barrel(132, 32, 5, 7, 18) + barrel(130, 48, 5, 6, 16) + sack(60, 52, 5, 7, 3)
    # barraca da esquerda: frutas e verduras em caixotes
    G = []
    for k, (x, tile, r) in enumerate(((18, "fruit", 2.3), (31, "leafbed", 2.9), (44, "gold", 2.1), (57, "fruit", 2.3))):
        G.append(hexa([(x + 5.6, 133.4, 24.4), (x + 5.6, 119, 28.4), (x - 5.6, 119, 28.4), (x - 5.6, 133.4, 24.4)], [(x + 5, 133, 19.6), (x + 5, 119.4, 23.6), (x - 5, 119.4, 23.6), (x - 5, 133, 19.6)], "dark", "planks"))
        for i in range(2):
            for j in range(3):
                G.append(ball((x - 2.7 + i * 5.4, 122 + j * 4.4, 28.3 - j * 1.25), r, tile, (8, 5), 5 + k * 9 + i * 3 + j, 0.05))
    P += STALL(8, 68, 92, 138, G)
    # barraca da direita: rolos de tecido, potes e peles
    G = []
    for k, (tile, t) in enumerate((("cloth", True), ("canvas", False), ("wool_g", False), ("cloth", True))):
        G.append(cyl((130 + k * 6.4, 119, 27 + (k % 2) * 0.4), (0, 15, -4), 3.0, 3.0, tile, "canvas", 11, t))
    for k in range(2):
        G.append(cyl((133.2 + k * 6.4 + 3, 119, 32), (0, 15, -4), 2.8, 2.8, "wool" if k else "wool_l", "canvas", 11))
    for k, (x, y, r) in enumerate(((160, 121, 3.8), (169, 122, 3.2), (163, 130, 2.9), (173, 130, 3.5))):
        z = 21.6 - (y - 115) * 0.27 + 0.6
        G += [cyl((x, y, z), (0, 0, r * 1.3), r * 0.62, r, "clay", None, 11), cyl((x, y, z + r * 1.3), (0, 0, r * 0.9), r, r * 0.52, "clay", None, 11), cyl((x, y, z + r * 2.2), (0, 0, r * 0.4), r * 0.52, r * 0.7, "clay", "dark", 11)]
    P += STALL(124, 184, 92, 138, G)
    # no pátio: carroça de mão com sacos, barris, caixotes; mastro no canto
    P += [box(20, 158, 11, 50, 174, 13, "planks"), beam((20, 159, 11), (6, 159, 13), 2, 2, "pole"), beam((20, 173, 11), (6, 173, 13), 2, 2, "pole")] + wheel((40, 155.4, 10), 10, 3, (0, 1, 0), 8) + wheel((40, 176.6, 10), 10, 3, (0, 1, 0), 8)
    P += [box(18, 164, 0, 20.4, 168, 12, "timber")] + sack(28, 163, 13, 5.6, 2) + sack(41, 168, 13, 6, 6) + sack(35, 164, 19.5, 5, 8)
    P += barrel(150, 160, 2, 7, 18) + barrel(165, 156, 2, 7, 18, "fruit") + crate(158, 174, 2, 15, 13, 16) + crate(176, 170, 2, 12, 11, -8)
    P += flag(180, 14, 0, 96, 38, 23)
    P += torch(Face("+y", y1), x0 + 4, 30) + torch(Face("+y", y1), x1 - 4, 30)
    return P


# ------------------------------------------------------------------ cabana de pesca

def FISH(L=9.0, tile="steel"):
    """peixe deitado em +X: corpo afinado, cauda, barbatanas e olho"""
    return [ball((0, 0, 0), (L * 0.5, L * 0.13, L * 0.2), tile, (10, 7)), ball((L * 0.05, 0, L * 0.05), (L * 0.42, L * 0.12, L * 0.17), "slate", (9, 6)),
            hexa([(-L * 0.42, 0.12, L * 0.05), (-L * 0.42, -0.12, L * 0.05), (-L * 0.68, -0.08, L * 0.24), (-L * 0.68, 0.08, L * 0.24)], [(-L * 0.42, 0.12, -L * 0.05), (-L * 0.42, -0.12, -L * 0.05), (-L * 0.68, -0.08, -L * 0.24), (-L * 0.68, 0.08, -L * 0.24)], "slate"),
            hexa([(-L * 0.08, 0.1, L * 0.3), (-L * 0.08, -0.1, L * 0.3), (-L * 0.16, -0.1, L * 0.28), (-L * 0.16, 0.1, L * 0.28)], [(L * 0.12, 0.12, L * 0.16), (L * 0.12, -0.12, L * 0.16), (-L * 0.16, -0.12, L * 0.14), (-L * 0.16, 0.12, L * 0.14)], "slate"),
            ball((L * 0.36, L * 0.085, L * 0.06), L * 0.032, "dark", (5, 4)), ball((L * 0.36, -L * 0.085, L * 0.06), L * 0.032, "dark", (5, 4))]


def _hung(P, x, y, z):
    """peixe pendurado pela cauda, de cabeça para baixo"""
    out = []
    for d in P:
        d = dict(d)

        def V(p):
            return [y_ + o for y_, o in zip((p[1], -p[2], -p[0]), (x, y, z))]
        if d["t"] == "ball":
            d["c"], r = V(d["c"]), d["r"]
            d["r"] = [r[1], r[2], r[0]]
        else:
            h = d["h"]
            d["h"] = [c for k in range(8) for c in V(h[k * 3:k * 3 + 3])]
        out.append(d)
    return out


def B_fishery():
    x0, y0, x1, y1 = 16, 14, 92, 74
    P = timber_house(x0, y0, x1, y1, -3, 48, {"+y": [(36, 18, 5, 40, "porta"), (70, 15, 19, 37, "janela+")], "-y": [(54, 15, 19, 37, "janela")], "-x": [(44, 14, 19, 37, "janela")], "+x": [(44, 14, 19, 37, "janela")]}, 9)
    P += gable_roof(x0, y0, x1, y1, 48, 88, "shingle", 8, 5, "x", "planks")
    P += sign_hang(100, 78, 56, 21, "fish", 4) + [box(108.5, 75.5, -4, 113, 80, 64, "timber"), beam((110.5, 78, 59), (84, 78, 59), 3.6, 3.6), beam((110, 78, 46), (99, 78, 57.5), 2.8, 2.8)]
    # varal com peixes abertos secando
    for x in (100, 136):
        P += [beam((x, 14, -3), (x, 22, 42), 2.4, 2.4, "pole"), beam((x, 30, -3), (x, 22, 42), 2.4, 2.4, "pole")]
    P.append(cyl((97, 22, 40), (42, 0, 0), 1.2, None, "pole", None, 7))
    for k in range(6):
        P += _hung(FISH(9.6 + (k % 3), "steel" if k % 2 else "bronze"), 104 + k * 5.7, 22, 31.6 - (k % 2) * 1.4)
        P.append(cyl((104 + k * 5.7, 22, 40), (0, 0, -3.4 - (k % 2) * 1.4), 0.25, None, "rope", None, 4))
    # bote emborcado sobre dois cavaletes
    n, L, W, H = 10, 27, 11.5, 11
    B = []
    for k in range(n):
        q = []
        for t in (k / n * 2 - 1, (k + 1) / n * 2 - 1):
            w = W * (1 - abs(t) ** 2.6) + 0.6
            q.append((t * L, w, H * (1 - 0.35 * abs(t) ** 3)))
        (xa, wa, ha), (xb, wb, hb) = q
        for s in (1, -1):
            e = [(xa, s * wa, 0), (xb, s * wb, 0), (xb, s * wb * 0.66, hb * 0.72), (xa, s * wa * 0.66, ha * 0.72)]
            f = [(xa, s * wa * 0.66, ha * 0.72), (xb, s * wb * 0.66, hb * 0.72), (xb, 0, hb), (xa, 0, ha)]
            for r_, tile in ((e, "planks_h"), (f, "planks_h")):
                a, b, c, d = r_
                B.append(quad(d, c, b, a, tile, False, (0, s, 0.6)) if s < 0 else quad(c, d, a, b, tile, False, (0, s, 0.6)))
            B.append(beam((xa, s * wa, 0.4), (xb, s * wb, 0.4), 1.6, 1.8, "timber"))
        B.append(beam((xa, 0, ha + 0.3), (xb, 0, hb + 0.3), 1.8, 1.8, "timber"))
    P += moved(B, 104, 112, 12, 18)
    for x, y in ((90, 107), (118, 117)):
        P += moved([box(-2, -14, 9, 2, 14, 12, "timber"), beam((0, -11, 10), (0, -14, -3), 2.4, 2.4), beam((0, 11, 10), (0, 14, -3), 2.4, 2.4)], x, y, 0, 18)
    # rede estendida, boias, barris de sal, cestos cheios
    for x in (20, 58):
        P.append(cyl((x, 122, -3), (0, 0, 34), 1.7, 1.4, "pole", None, 7))
    P.append(cyl((17, 122, 29), (44, 0, 0), 1.2, None, "pole", None, 7))
    P += [quad((58, 123, 28.6), (20, 123, 28.6), (19, 131, 5), (59, 131, 5), "wicker", False, (0, 1, 0.5)), quad((20, 122, 28.6), (58, 122, 28.6), (59, 130, 5), (19, 130, 5), "wicker", False, (0, -1, 0.5))]
    for k in range(6):
        P.append(ball((22 + k * 6.8, 131, 5), 1.9, "fruit" if k % 2 else "canvas", (8, 6)))
    for x, y in ((26, 96), (43, 101)):
        P += [cyl((x, y, -1), (0, 0, 9), 6.4, 8.0, "wicker", "dark", 14), cyl((x, y, 7), (0, 0, 1.4), 8.2, 8.2, "rope", "dark", 14)]
        for k in range(6):
            P += moved(FISH(10, "steel" if k % 3 else "bronze"), x + (k % 3 - 1) * 3.4, y + (k // 3) * 3.6 - 2, 8.8 + (k // 3) * 0.9, 90 + k * 23)
    P += barrel(68, 88, -1, 7, 18) + barrel(82, 92, -1, 6.4, 16)
    P += flag(134, 134, -3, 70, 30, 18)
    return P


# ------------------------------------------------------------------ galinheiro

def HEN(tile="canvas"):
    """galinha de pé: corpo, peito, rabo em leque, crista e bico. Frente = +X"""
    P = [ball((0, 0, 5.4), (4.0, 2.7, 2.9), tile, (11, 7)), ball((2.4, 0, 6.6), (2.2, 2.0, 2.6), tile, (9, 6)), cyl((2.9, 0, 7.4), (1.3, 0, 3.0), 1.7, 1.05, tile, None, 9), ball((4.3, 0, 10.8), (1.35, 1.15, 1.25), tile, (9, 6)),
         cyl((5.4, 0, 10.6), (1.5, 0, -0.3), 0.55, 0.08, "gold", None, 6), ball((5.0, 0, 9.4), (0.5, 0.35, 0.8), "fruit", (6, 4))]
    for k in range(3):
        P.append(ball((4.8 - k * 0.8, 0, 12.0 + (0.2 if k == 1 else 0)), (0.5, 0.24, 0.7), "fruit", (6, 4)))
    for k in (-1, 0, 1):
        P.append(hexa([(-6.6, k * 1.5 + 0.3, 10.2 - abs(k)), (-6.6, k * 1.5 - 0.3, 10.2 - abs(k)), (-7.4, k * 1.5 - 0.3, 8.4 - abs(k)), (-7.4, k * 1.5 + 0.3, 8.4 - abs(k))], [(-2.4, k * 0.8 + 0.5, 7.4), (-2.4, k * 0.8 - 0.5, 7.4), (-3.4, k * 0.8 - 0.5, 4.8), (-3.4, k * 0.8 + 0.5, 4.8)], tile))
    for s in (1, -1):
        P += [ball((-0.4, s * 2.35, 5.8), (2.8, 0.75, 1.8), tile, (9, 5)), ball((4.95, s * 0.95, 11.0), 0.22, "coal", (5, 4)), cyl((0.2, s * 1.1, 3.2), (0.1, 0, -3.0), 0.3, None, "gold", None, 5), cyl((-0.5, s * 1.1, 0.25), (2.2, 0, -0.1), 0.25, 0.12, "gold", None, 5)]
    return P


def B_coop():
    x0, y0, x1, y1 = 20, 12, 76, 50
    P = []
    for (x, y) in ((x0 + 3, y0 + 3), (x1 - 3, y0 + 3), (x0 + 3, y1 - 3), (x1 - 3, y1 - 3)):
        P += [box(x - 2.4, y - 2.4, -4, x + 2.4, y + 2.4, 16, "timber"), box(x - 4, y - 4, -4, x + 4, y + 4, 2, "stone_d", "stone_top")]
    P += [box(x0 - 2, y0 - 2, 14, x1 + 2, y1 + 2, 17, "timber", "planks_h"), box(x0, y0, 17, x1, y1, 38, "planks")]
    for (x, y) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        P.append(box(x - 1.6, y - 1.6, 16, x + 1.6, y + 1.6, 38.4, "timber"))
    P += gable_roof(x0, y0, x1, y1, 38, 58, "thatch", 6, 5, "x", "planks", ridge="roll")
    F = Face("+y", y1)
    # portinhola e rampa com travessas
    P += [F.quad(29, 17.5, 41, 31, 0.8, "dark"), F.slab(27, 17, 29, 33, 0, 1.8, "timber"), F.slab(41, 17, 43, 33, 0, 1.8, "timber"), F.slab(26.5, 31, 43.5, 33.4, 0, 2.2, "timber")]
    P.append(hexa([(41, y1 + 1, 17), (29, y1 + 1, 17), (29, y1 + 25, 0.8), (41, y1 + 25, 0.8)][::-1], [(41, y1 + 1, 15.4), (29, y1 + 1, 15.4), (29, y1 + 25, -0.8), (41, y1 + 25, -0.8)][::-1], "planks_h"))
    for k in range(5):
        t = (k + 0.6) / 5
        P.append(box(29.4, y1 + 1 + 24 * t - 0.8, 17 - 16.2 * t - 0.4, 40.6, y1 + 1 + 24 * t + 0.8, 18.4 - 16.2 * t, "pole"))
    # caixas-ninho do lado, com palha e ovos
    P += [box(52, y1, 19, 72, y1 + 9, 21, "planks_h"), box(52, y1 + 7.6, 21, 72, y1 + 9, 26, "planks_h")]
    for k in range(3):
        x = 52 + k * 6.6
        P += [box(x, y1, 21, x + 1, y1 + 8, 29, "planks_d"), ball((x + 4, y1 + 4, 21.4), (2.6, 3.4, 1.8), "hay", (8, 5), 3 + k, 0.1), ball((x + 3.4, y1 + 3.6, 23.4), (0.85, 0.85, 1.1), "canvas", (7, 5)), ball((x + 4.8, y1 + 4.6, 23.3), (0.85, 0.85, 1.05), "wool_l", (7, 5))]
    P += [box(71.4, y1, 21, 72.4, y1 + 8, 29, "planks_d"), hexa([(73.4, y1, 32), (51, y1, 32), (51, y1 + 11, 28), (73.4, y1 + 11, 28)][::-1], [(73.4, y1, 30.8), (51, y1, 30.8), (51, y1 + 11, 26.8), (73.4, y1 + 11, 26.8)][::-1], "thatch")]
    # cercadinho de ripas em volta do terreiro, com a passagem na frente
    for (a, b, n) in (((5, 50), (5, 91), 6), ((91, 50), (91, 91), 6), ((5, 91), (32, 91), 4), ((62, 91), (91, 91), 4), ((5, 50), (20, 50), 2), ((76, 50), (91, 50), 2)):
        for k in range(n + 1):
            x, y = a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n
            P.append(cyl((x, y, -4), (0, 0, 18 + (k * 7 + int(x)) % 3), 1.1, 0.7, "pole", None, 6))
        for z in (5, 11):
            P.append(cyl((a[0], a[1], z), (b[0] - a[0], b[1] - a[1], 0), 0.7, None, "pole", None, 5))
    # cocho com milho, fardo e bebedouro
    P += [box(64, 74, 0, 84, 81, 4.6, "planks_d", "gold"), beam((63, 74, 2.6), (63, 81, 2.6), 1.6, 5)] + bale(83, 60, 0, 13, 9, 8, 90)
    P += [cyl((14, 62, -1), (0, 0, 4.4), 5.4, 5.8, "planks", "water", 12), cyl((14, 62, 2.6), (0, 0, 1), 5.8, 5.8, "iron", "water", 12)]
    P += [cyl((91, 91, 0), (0, 0, 34), 1.1, 0.9, "pole", None, 6), quad((90, 91.2, 33), (78, 91.2, 31.6), (78, 91.2, 24), (90, 91.2, 25), "cloth", True, (0, 1, 0.4)), quad((78, 90.8, 31.6), (90, 90.8, 33), (90, 90.8, 25), (78, 90.8, 24), "cloth", True, (0, -1, 0.4))]
    return P


# ------------------------------------------------------------------ ponte: uma casa por vez, no centro dela; o caminho corre em x

def BRIDGE():
    r = random.Random(41)
    out = {}
    for v in range(2):
        P = []
        for k in range(6):
            x = -24 + k * 8
            t = "timber" if (k * 5 + v * 3) % 7 == 2 else "pole"      # cada tábua é uma peça só, de ponta a ponta
            P.append(box(x + 0.35, -24.4 + r.uniform(-0.5, 0.5), -4.4 + r.uniform(-0.3, 0.2), x + 7.7, 24.4 + r.uniform(-0.5, 0.5), r.uniform(-0.35, 0.15), t, t))
        for y in (-17, 0, 17):
            P.append(box(-24.4, y - 2.6, -10, 24.4, y + 2.6, -4.2, "timber"))
        out["bridge_deck%d" % v] = P
    # guarda-corpo do lado +y: mourão, corrimão e uma vara no meio
    R = [box(-3, 20.4, -9, 3, 25.2, 19, "timber"), box(-3.6, 19.8, 19, 3.6, 25.8, 21, "timber"), box(-24.2, 21, 13.6, 24.2, 24.4, 16.8, "pole"), cyl((-24.2, 22.7, 6.6), (48.4, 0, 0), 1.3, None, "pole", None, 7)]
    for x in (-3.3, 3.1):
        R.append(cyl((x, 22.7, 13), (0.4, 0, 0), 2.7, None, "rope", None, 9))
    out["bridge_rail"] = R
    # estacas: um par com travessa e escora, descendo para dentro da água
    S = [box(-3.4, -22, -15, 3.4, 22, -9.8, "timber")]
    for y in (-15, 15):
        S += [cyl((0, y, -92), (0, 0, 84), 4.6, 4.0, "bark", "logend", 10), cyl((0, y, -17), (0, 0, 2.6), 4.5, None, "rope", None, 10)]
    S += [beam((0, -15, -44), (0, 15, -18), 2.2, 3.2), beam((0, 15, -44), (0, -15, -18), 2.2, 3.2)]
    out["bridge_pile"] = S
    # peça inteira para o retrato e a hora de escolher o lugar
    out["bridge"] = moved(out["bridge_deck0"], 24, 24, 0) + moved(R, 24, 24, 0) + moved(R, 24, 24, 0, 180) + moved(S, 24, 24, 0)
    # um pedaço de estrada de pedra, para o retrato
    q = []
    k = 0
    for j in range(4):
        x = -2 if j % 2 else 0
        while x < 46:
            w = r.uniform(8, 14)
            a, b = max(1, x), min(47, x + w)
            if b - a > 3:
                z = r.uniform(0.7, 1.7)
                q.append(hexa([(b - 1, j * 12 + 11, z), (b - 1, j * 12 + 1.6, z), (a + 0.6, j * 12 + 1.6, z), (a + 0.6, j * 12 + 11, z)], [(b, j * 12 + 11.8, -2), (b, j * 12 + 0.6, -2), (a, j * 12 + 0.6, -2), (a, j * 12 + 11.8, -2)], "stone_top" if k % 3 else "rock", "stone_d"))
            x += w
            k += 1
    out["road"] = [box(-1, -1, -3, 49, 49, 0.1, "dirt")] + q
    return out


# ------------------------------------------------------------------ ouro

def N_gold(seed):
    """veio de ouro: blocos claros de quartzo, pepitas presas nas quinas e cascalho dourado em volta"""
    r = random.Random(seed)
    P = []
    a0 = r.random() * 6.28
    for k in range(3):
        a = a0 + k * 2.1
        s = (16, 13, 10.5)[k] * r.uniform(0.92, 1.08)
        d = 0 if k == 0 else 14
        x, y = math.cos(a) * d, math.sin(a) * d
        P.append(ball((x, y, s * 0.44), (s, s * r.uniform(0.8, 1), s * r.uniform(0.9, 1.2)), "goldore", (8, 5), seed * 3 + k, 0.2, True))
        for q in range(3):
            b, h = r.random() * 6.28, r.uniform(0.5, 1.2)
            f = 0.9 if h < 0.8 else 0.55
            P.append(ball((x + math.cos(b) * s * f, y + math.sin(b) * s * f, s * h), (r.uniform(2.2, 3.6), r.uniform(2, 3), r.uniform(2, 3)), "gold", (6, 4), seed * 11 + k * 3 + q, 0.26, True))
    for k in range(7):
        a, d = r.random() * 6.28, r.uniform(17, 25)
        s = r.uniform(1.4, 4.2)
        P.append(ball((math.cos(a) * d, math.sin(a) * d, s * 0.4), (s, s * 0.9, s * 0.8), "gold" if s < 2.8 else "goldore", (6, 3), seed * 5 + k, 0.22, True))
    return P


def COIN(x, y, z, r=2.2):
    return [cyl((x, y, z), (0, 0, 0.6), r, None, "gold", "gold", 11)]


# ------------------------------------------------------------------ beira do rio

def REED(seed):
    r = random.Random(seed)
    P = []
    for k in range(3):
        a, w, h = r.random() * 3.14, r.uniform(15, 19), r.uniform(30, 40)
        c, s = math.cos(a) * w, math.sin(a) * w
        x, y = r.uniform(-7, 7), r.uniform(-7, 7)
        P.append(quad((x + c, y + s, h), (x - c, y - s, h), (x - c, y - s, -3), (x + c, y + s, -3), "reed", False, (0, 0.3, 0.9)))
    return P


def FORD(seed):
    """pedras chatas que afloram no vau, gastas pela água"""
    r = random.Random(seed)
    P = []
    for k in range(6):
        a, d = k * 1.05 + r.random() * 0.5, r.uniform(4, 21)
        s = r.uniform(3.4, 7)
        P.append(ball((math.cos(a) * d, math.sin(a) * d, -0.6), (s, s * r.uniform(0.7, 0.95), s * 0.42), "rock", (9, 5), seed * 7 + k, 0.1, False, "rock_top"))
    return P


def make():
    P = {"market": B_market(), "fishery": B_fishery(), "coop": B_coop(), "hen0": HEN("canvas"), "hen1": HEN("rust"), "hen2": HEN("fur_wl"),
         "reed0": REED(5), "reed1": REED(9), "ford0": FORD(3), "ford1": FORD(8),
         "lily": [quad((17, 17, 0), (-17, 17, 0), (-17, -17, 0), (17, -17, 0), "lily", False, (0, 0, 1))],
         "fish": FISH(9.0), "float": [ball((0, 0, 0.4), (1.1, 1.1, 1.2), "canvas", (9, 5), hi=0.5), ball((0, 0, 0.4), (1.1, 1.1, 1.2), "fruit", (9, 5), lo=0.5), cyl((0, 0, 1.4), (0, 0, 1.6), 0.2, None, "pole", None, 5)],
         "loot_gold": [ball((0, 0, 0), (3.6, 3.2, 3.0), "gold", (7, 5), 7, 0.24, True)], "loot_gold2": COIN(0, 0, 0, 2.6) + COIN(0.7, 0.3, 0.7, 2.6) + COIN(0.2, -0.4, 1.4, 2.6)}
    P.update(BRIDGE())
    for i in range(3):
        P["gold%d" % i] = N_gold(700 + i)
    return P
