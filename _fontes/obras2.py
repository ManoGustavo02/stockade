# Construções da 1.3.0: casa de dois e de três andares, enfermaria, fundição e o salão da vila livre.
import math
from obras import (box, hexa, cyl, ball, quad, beam, moved, Face, window, door, arch, sign_wall, sign_hang, banner, flag, gable_roof, shed_roof, hip_roof,
                   timber_house, torch, barrel, crate, log, logpile, sack, rocks, bale, tuft, wheel, PI)


def _upper(x0, y0, x1, y1, z0, z1, faces):
    """andar de cima em balanço: enxaimel sobre barrotes, sem base de pedra"""
    P = timber_house(x0, y0, x1, y1, z0, z1, faces, 5)
    P[0] = box(x0 - 2, y0 - 2, z0, x1 + 2, y1 + 2, z0 + 5, "timber", "planks_h")
    n = 7
    for k in range(n):
        x = x0 + 4 + k * (x1 - x0 - 8) / (n - 1)
        for y in (y0, y1):
            s = 1 if y == y1 else -1
            P.append(box(x - 2, min(y - s * 8, y + s * 3), z0 - 4, x + 2, max(y - s * 8, y + s * 3), z0, "timber"))
    return P


def _chimney(x, y, z0, z1, two=False):
    w = 20 if two else 16
    P = [box(x, y, z0, x + w, y + 16, z1, "stone_d", "stone_top"), box(x - 2, y - 2, z1 - 6, x + w + 2, y + 18, z1 - 1, "stone", "stone_top")]
    for c in ((x + 6, x + w - 6) if two else (x + w / 2,)):
        P.append(cyl((c, y + 8, z1 - 0.5), (0, 0, 6), 4.2, 3.6, "stone_d", "dark", 10))
    return P


def B_house_l2(kind=0):
    x0, y0, x1, y1 = 28, 36, 116, 104
    P = timber_house(x0, y0, x1, y1, -2, 54, {"+y": [(50, 20, 10, 46, "porta"), (90, 16, 24, 42, "janela+")], "-y": [(72, 16, 24, 42, "janela")], "+x": [(72, 14, 24, 42, "janela")], "-x": [(70, 14, 24, 42, "janela")]})
    a0, b0, a1, b1 = x0 - 6, y0 - 6, x1 + 6, y1 + 6
    P += _upper(a0, b0, a1, b1, 54, 98, {"+y": [(46, 14, 14, 32, "janela"), (98, 14, 14, 32, "janela+")], "-y": [(52, 14, 14, 32, "janela"), (96, 14, 14, 32, "janela")], "+x": [(70, 14, 14, 32, "janela")], "-x": [(70, 14, 14, 32, "janela")]})
    P += gable_roof(a0, b0, a1, b1, 98, 142, "shingle" if kind == 0 else "slate", 8, 5, "x", "plaster" if kind == 0 else "planks")
    P += _chimney(86, 42, 90, 158)
    # ferragem com lampião ao lado da porta, lenha e barril
    F = Face("+y", y1)
    P += torch(F, 68, 34)
    P += logpile(132, 62, 24, 4, 3, 90) + barrel(20, 116, -1, 7, 18)
    P += [box(72, 112, 9, 104, 120, 11.5, "planks_h")] + [box(x, 113, -2, x + 3, 119, 9, "timber") for x in (75, 98)]
    return P


def B_house_l3(kind=0):
    x0, y0, x1, y1 = 28, 38, 116, 104
    P = [box(x0 - 4, y0 - 4, -4, x1 + 4, y1 + 4, 7, "stone_d", "stone_top"), box(x0, y0, 7, x1, y1, 54, "stone", "stone_top")]
    F, B, E, W = Face("+y", y1), Face("-y", y0), Face("+x", x1), Face("-x", x0)
    P += arch(F, 50, 3, 26, 40, "planks_d", "stone_d", 3)
    P += window(F, 92, 30, 16, 20, True, "timber", False, True) + window(B, 50, 30, 14, 18) + window(B, 94, 30, 14, 18) + window(E, 71, 30, 14, 18) + window(W, 71, 30, 14, 18)
    a0, b0, a1, b1 = x0 - 6, y0 - 6, x1 + 6, y1 + 6
    P += _upper(a0, b0, a1, b1, 54, 96, {"+y": [(46, 15, 13, 31, "janela+"), (98, 15, 13, 31, "janela+")], "-y": [(52, 14, 13, 31, "janela"), (96, 14, 13, 31, "janela")], "+x": [(71, 14, 13, 31, "janela")], "-x": [(71, 14, 13, 31, "janela")]})
    c0, d0, c1, d1 = a0 - 5, b0 - 5, a1 + 5, b1 + 5
    P += _upper(c0, d0, c1, d1, 96, 132, {"+y": [(34, 13, 11, 27, "janela"), (72, 13, 11, 27, "janela"), (110, 13, 11, 27, "janela")], "-y": [(44, 13, 11, 27, "janela"), (100, 13, 11, 27, "janela")], "+x": [(71, 13, 11, 27, "janela")], "-x": [(71, 13, 11, 27, "janela")]})
    P += gable_roof(c0, d0, c1, d1, 132, 178, "clay" if kind == 0 else "slate", 7, 5, "x", "plaster")
    P += _chimney(84, 42, 120, 196, True) + _chimney(30, 44, 122, 182)
    # estandarte do reino na fachada e degraus de pedra
    P += banner(Face("+y", b1), 72, 92, 15, 32, 3)
    P.append(box(34, y1 + 2, -2, 66, y1 + 13, 2.6, "stone_d", "stone_top"))
    P += torch(F, 72, 34) + torch(F, 29.5, 34)
    P += barrel(122, 118, -1, 6.5, 17) + crate(106, 118, -1, 13, 12, 14)
    return P


def B_infirmary():
    """casa de pedra com horta de ervas, mesa sob o toldo branco e a placa do almofariz"""
    x0, y0, x1, y1 = 20, 22, 104, 84
    P = [box(x0 - 3, y0 - 3, -4, x1 + 3, y1 + 3, 7, "stone_d", "stone_top"), box(x0, y0, 7, x1, y1, 60, "stone", "stone_top")]
    for (px, py) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        P.append(box(px - 4, py - 4, 0, px + 4, py + 4, 62, "stone_d", "stone_top"))
    P += gable_roof(x0, y0, x1, y1, 60, 104, "slate", 8, 5, "x", "stone")
    F = Face("+y", y1)
    P += arch(F, 40, 3, 24, 40, "planks_d", "stone_d", 3)
    P += window(F, 80, 32, 16, 22, True, "timber", False, True) + window(Face("-y", y0), 42, 32, 14, 20) + window(Face("-y", y0), 82, 32, 14, 20) + window(Face("-x", x0), 53, 32, 14, 20)
    for s, at in (("+x", x1), ("-x", x0)):
        P += window(Face(s, at), 53, 76, 11, 14, False, "stone_d")
    P += _chimney(84, 28, 60, 118)
    P += sign_hang(16, 100, 66, 22, "mortar", 4) + [box(1.5, 98, -4, 6.5, 103, 72, "timber"), beam((4, 100.5, 69), (30, 100.5, 69), 4, 4), beam((6, 100.5, 57), (17, 100.5, 68), 3, 3)]
    P += banner(F, 60, 56, 13, 28, 3)
    # toldo de lona ao lado, com dois leitos
    P.append(hexa([(141, 30, 47), (105, 30, 58), (105, 92, 58), (141, 92, 47)], [(141, 30, 45.6), (105, 30, 56.6), (105, 92, 56.6), (141, 92, 45.6)], "canvas", "canvas"))
    for y in (32, 90):
        P.append(cyl((138, y, -3), (0, 0, 50), 2, None, "pole", None, 7))
    for y in (44, 74):
        P += [box(108, y - 8, 8, 136, y + 8, 10.5, "planks_h"), box(108.5, y - 7.4, 10.5, 135, y + 7.4, 13.5, "canvas"), ball((112.6, y, 14.4), (3.4, 5.6, 2), "canvas", (9, 5)), box(118, y - 7.8, 10.8, 135.4, y + 7.8, 14.3, "cloth", None, True)]
        for x in (110, 132):
            for e in (-7, 5):
                P.append(box(x, y + e, -2, x + 2.4, y + e + 2.4, 8, "timber"))
    # canteiros de ervas e um varal com maços secando
    for k, x in enumerate((60, 86, 112)):
        P += [box(x - 11, 104, -3, x + 11, 124, 4, "planks_d", "soil")]
        for i in range(3):
            for j in range(2):
                P.append(ball((x - 7 + i * 7, 109.5 + j * 9, 6), (2.9, 2.9, 3.6), "leafbed" if (k + i) % 2 else "pinebed", (7, 5), k * 7 + i, 0.18))
    for x in (30, 50):
        P.append(cyl((x, 128, -3), (0, 0, 34), 1.5, None, "pole", None, 6))
    P.append(cyl((30, 128, 30), (20, 0, 0), 0.6, None, "rope", None, 5))
    for k in range(4):
        P += [cyl((33 + k * 4.6, 128, 30), (0, 0, -3), 0.5, None, "rope", None, 5), cyl((33 + k * 4.6, 128, 27), (0, 0, -8), 0.9, 2.3, "leafbed" if k % 2 else "straw", None, 7)]
    P += barrel(128, 112, -1, 7, 17, "water")
    return P


def B_foundry():
    """forno alto de pedra com a boca acesa, telheiro da carpintaria e canos de canhão no cavalete"""
    P = [box(12, 14, -4, 182, 128, 4, "stone_d", "cobble")]
    # forno: tronco de pirâmide com coroa
    P += [hexa([(80, 92, 96), (80, 32, 96), (28, 32, 96), (28, 92, 96)], [(94, 106, 0), (94, 18, 0), (14, 18, 0), (14, 106, 0)], "stone_top", "stone"),
          box(26, 30, 94, 82, 94, 101, "stone_d", "stone_top"), hexa([(68, 78, 146), (68, 46, 146), (40, 46, 146), (40, 78, 146)], [(74, 86, 100), (74, 38, 100), (34, 38, 100), (34, 86, 100)], "stone_top", "stone_d"),
          box(37, 43, 144, 71, 81, 150, "stone", "stone_top"), box(45, 52, 149, 63, 72, 151, "coal", "glow")]
    for z in (28, 62):
        k = z / 96
        a, b, c, d = 14 + 14 * k - 1, 18 + 14 * k - 1, 94 - 14 * k + 1, 106 - 14 * k + 1
        P.append(box(a, b, z, c, d, z + 3.4, "iron"))
    F = Face("+y", 103.4)
    P += [F.slab(36, 2, 72, 40, -14, 3, "stone_d", "stone_top"), F.quad(43, 5, 65, 32, 3.5, "glow"), F.slab(39, 3, 43, 34, 0, 6, "iron"), F.slab(65, 3, 69, 34, 0, 6, "iron"), F.slab(39, 33, 69, 38, 0, 6.5, "iron")]
    # calha por onde corre o bronze até o molde
    P += [hexa([(59, 128, 5), (49, 128, 5), (49, 104, 9), (59, 104, 9)], [(59, 128, 2), (49, 128, 2), (49, 104, 2), (59, 104, 2)], "glow", "stone_d"), box(44, 126, -2, 64, 150, 5, "timber", "soil"), box(50, 128, 4.6, 58, 148, 5.6, "bronze", "glow")]
    # telheiro à direita, sobre esteios
    for (x, y) in ((104, 24), (176, 24), (104, 112), (176, 112)):
        P += [box(x - 4, y - 4, 0, x + 4, y + 4, 78 if y < 50 else 62, "timber"), box(x - 6, y - 6, -2, x + 6, y + 6, 8, "stone_d", "stone_top")]
    P += [beam((98, 24, 76), (182, 24, 76), 6, 7), beam((98, 112, 60), (182, 112, 60), 6, 7), box(100, 20, 4, 180, 24, 60, "planks")]
    P += shed_roof(102, 22, 178, 114, 82, 66, "clay", 9, 5, 5)
    P += sign_hang(140, 113, 57, 26, "cannon", 5) + banner(Face("+y", 116), 112, 58, 13, 26, 1)
    # canos prontos no cavalete e um meio polido em cima da bancada
    for k in range(3):
        y = 50 + k * 17
        P += [cyl((112, y, 25), (44, 0, 0), 5.6, 4.0, "bronze", "bronze", 12), cyl((154, y, 25), (3.4, 0, 0), 5.2, None, "bronze", "dark", 12), ball((110, y, 25), 4.8, "bronze", (10, 6)), cyl((122, y, 25), (1.6, 0, 0), 6.2, None, "gold", None, 12)]
    for x in (118, 148):
        P += [box(x - 2.5, 40, 16, x + 2.5, 94, 20, "timber"), box(x - 2.5, 42, 2, x + 2.5, 46, 17, "timber"), box(x - 2.5, 88, 2, x + 2.5, 92, 17, "timber")]
    # pólvora, balas empilhadas, roda encostada, talha com corrente
    P += barrel(120, 148, -1, 7.5, 18) + barrel(137, 151, -1, 7.5, 18) + barrel(128, 164, -1, 7.5, 18)
    for (n, z) in ((3, 0), (2, 1), (1, 2)):
        for i in range(n):
            for j in range(n):
                P.append(ball((160 + (i - (n - 1) / 2) * 7, 156 + (j - (n - 1) / 2) * 7, 2.4 + z * 5), 3.6, "iron", (9, 6)))
    P += wheel((92, 148, 13), 15, 4, (0.25, 1, 0.1), 8)
    P += [box(20, 140, -4, 26, 146, 74, "timber"), beam((23, 143, 72), (52, 143, 72), 5, 5), beam((23, 143, 54), (40, 143, 71), 4, 4), cyl((49, 143, 70), (0, 0, -34), 0.7, None, "iron", None, 6), cyl((49, 143, 36), (0, 0, -5), 1.5, 1.0, "iron", None, 8)]
    P += rocks(20, 166, 11, 6, 71, "coal", "coal", 5, 8)
    return P


def B_hall():
    """salão da vila: casarão de enxaimel com varanda, torre do sino e o mastro onde sobe a bandeira de quem manda"""
    x0, y0, x1, y1 = 24, 34, 168, 118
    P = timber_house(x0, y0, x1, y1, -3, 62, {"+y": [(50, 18, 22, 44, "janela+"), (142, 18, 22, 44, "janela+")], "-y": [(52, 16, 24, 44, "janela"), (96, 16, 24, 44, "janela"), (140, 16, 24, 44, "janela")],
                                              "+x": [(76, 16, 24, 44, "janela")], "-x": [(76, 16, 24, 44, "janela")]}, 14)
    P += gable_roof(x0, y0, x1, y1, 62, 122, "thatch", 11, 8, "x", "planks", ridge="roll")
    F = Face("+y", y1)
    # pórtico: dois esteios entalhados, água própria e porta em arco
    P += arch(F, 96, 8, 32, 44, "planks_d", "timber", 4)
    P += [box(70, y1 + 1, -3, 122, 150, 7, "stone_d", "cobble"), box(76, 150, -3, 116, 158, 3, "stone_d", "stone_top")]
    for x in (74, 118):
        P += [box(x - 3.6, 142, 7, x + 3.6, 149, 60, "timber"), beam((x, 145, 46), (x + (10 if x < 96 else -10), 145, 59), 3.4, 3.4)]
    P += [beam((68, 145, 61), (124, 145, 61), 6, 6)]
    P += gable_roof(70, y1 - 14, 122, 146, 62, 86, "thatch", 5, 6, "y", "planks")
    P += torch(F, 72, 38) + torch(F, 120, 38)
    # torre do sino
    P += [box(84, 64, 116, 108, 88, 134, "timber", "planks_h")]
    for (x, y) in ((85.5, 65.5), (106.5, 65.5), (85.5, 86.5), (106.5, 86.5)):
        P.append(box(x - 2, y - 2, 134, x + 2, y + 2, 158, "timber"))
    P += hip_roof(83, 63, 109, 89, 158, 184, "shingle", 6, 4)
    P += [beam((84, 76, 155), (108, 76, 155), 3, 3), cyl((96, 76, 153), (0, 0, -3.5), 2.2, 3.6, "bronze", None, 12), cyl((96, 76, 149.5), (0, 0, -7), 3.6, 6.2, "bronze", "dark", 12), cyl((96, 76, 142.8), (0, 0, -1.6), 6.2, 6.8, "bronze", None, 12), ball((96, 76, 141), 1.5, "iron", (7, 5))]
    # mastro na frente, com a bandeira de quem governa
    P += flag(148, 156, -3, 108, 44, 27) + [box(142, 150, -4, 154, 162, 5, "stone_d", "stone_top")]
    # poço, banco e sacas da feira
    P += [cyl((36, 156, -4), (0, 0, 16), 13, None, "stone", "water", 14), cyl((36, 156, 10.5), (0, 0, 3), 14.2, 14.2, "stone_d", "water", 14), box(22, 154, 10, 25, 158, 42, "timber"), box(47, 154, 10, 50, 158, 42, "timber"),
          cyl((23, 156, 33), (26, 0, 0), 2, None, "pole", None, 8), cyl((36, 156, 33), (0, 0, -14), 0.5, None, "rope", None, 5), cyl((36, 156, 19), (0, 0, -5), 2.6, 3.2, "planks", "water", 9)]
    P += gable_roof(20, 146, 52, 166, 42, 54, "shingle", 4, 3, "x", None)
    P += sack(172, 134, -1, 7, 4) + sack(178, 122, -1, 6, 8) + crate(178, 104, -1, 14, 12, 8)
    return P


def make():
    return {"house_l2": B_house_l2(0), "house2_l2": B_house_l2(1), "house_l3": B_house_l3(0), "house2_l3": B_house_l3(1), "infirmary": B_infirmary(), "foundry": B_foundry(), "hall": B_hall(),
            "ball": [dict(t="mesh", m="pr_bala", c=[0, 0, 0], s=1.6)], "bullet": [ball((0, 0, 0), 1.1, "steel", (6, 4))]}
