# Quatro gravuras grandes para o livro do comandante: plates.png (2048x512).   python chapas.py
import os, math
import numpy as np
from PIL import Image
import render, malha, ui2, brasoes
from obras import moved

atlas, rigs, props, A, T, D = render.setup()
RED, BLUE = brasoes.CORES[0], brasoes.CORES[1]
S = 512


def B():
    return render.builder(atlas, A, T, D, 0.3)


def add(b, n, x=0, y=0, z=0, yaw=0, col=RED):
    for d in moved(props[n], x, y, z, yaw):
        b.prim(d, col)


def unit(b, u, an, fr, x, y, yaw, col=RED):
    g = render.builder(atlas, A, T, D, 0.2)
    malha.rig_mesh(g, rigs[u], an, fr, col)
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    for t in g.tris:
        t = list(t)
        for k in range(3):
            p = t[k]
            t[k] = (p[0] * c - p[1] * s + x, p[0] * s + p[1] * c + y, p[2])
        b.tris.append(tuple(t))


def plate(b, eye, zoom, look=None):
    P = np.array([p for t in b.tris for p in t[:3]])
    lo, hi = P.min(0), P.max(0)
    return ui2.shot(b.tris, A, eye, look if look is not None else (lo + hi) / 2, np.linalg.norm(hi - lo) / 2 / zoom, S)


def main():
    a = B()
    add(a, "keep")
    for k, (x, y) in enumerate(((90, 330), (150, 350), (215, 325))):
        unit(a, ("peasant", "king", "spearman")[k], "idle", 0, x, y, 90)
    add(a, "tree_oak0", -30, 250); add(a, "tree_pine1", 330, 200); add(a, "tree_pine0", 350, 60)
    b = B()
    unit(b, "king", "idle", 0, 0, 0, 0); unit(b, "swordsman", "idle", 3, -34, 40, 8); unit(b, "spearman", "idle", 5, -34, -42, -8); unit(b, "knight", "idle", 0, -84, 6, 0)
    c = B()
    for k, (n, x, y) in enumerate((("boulder0", 0, 0), ("boulder1", 60, 24), ("stone0", 120, 80), ("iron0", 60, 120), ("tree_pine0", -50, 60), ("tree_pine1", -30, 120), ("tree_oak0", 20, 170), ("berries0", 110, 160), ("boulder2", -60, 0), ("chest", 150, 130))):
        add(c, n, x, y, 0, k * 47)
    add(c, "chest_lid", 150, 130, 0, 9 * 47)
    add(c, "tower", 20, 60, 0, 0, BLUE)
    d = B()
    add(d, "wall_post", -96); add(d, "wall_arm", -96); add(d, "wall_mid", -48); add(d, "wall_arm", -48); add(d, "wall_arm", -48, 0, 0, 180)
    add(d, "sgate"); add(d, "sgate_leaf", 42, 24, 0, -50); add(d, "sgate_leaf", 102, 24, 0, 230)
    add(d, "tower", 144, -24)
    unit(d, "king", "walk", 2, 72, 90, 90); unit(d, "archer", "idle", 0, 20, 90, 90)
    out = Image.new("RGBA", (S * 4, S), (0, 0, 0, 0))
    for k, im in enumerate((plate(a, (0.5, 1, 0.5), 1.25), plate(b, (1, 0.35, 0.2), 1.35), plate(c, (0.4, 1, 0.75), 1.3), plate(d, (0.4, 1, 0.42), 1.14))):
        out.paste(im, (k * S, 0))
    out.save(os.path.join(ui2.MAT, "plates.png"), optimize=True)


main()
