# Prévia rápida das peças prontas, sem jogo: python blender/olha.py saida.png nome:olho[:nivel] ...   (nome+nome junta peças: nome@x,y,z)
import sys, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import render, malha
from PIL import Image, ImageDraw
EY = {"f": (1, 0.55, 0.35), "F": (1, 0, 0.08), "l": (0.1, 1, 0.15), "b": (-1, 0.5, 0.35), "B": (-1, 0, 0.1), "t": (0.6, 0.4, 1.4), "r": (0.1, -1, 0.15)}


def tris_of(name, at=(0, 0, 0), lv=0, col=(190, 44, 40), atlas=None, ox=0):
    z = np.load(os.path.join(HERE, "feito", name + ".npz"))
    out = []
    for k in range(int(z["count"][0])):
        if "img%d" % k not in z:
            continue
        im = z["img%d" % k]
        y = atlas.setdefault("y", 0)
        atlas["im"].append((im, y))
        atlas["y"] += im.shape[0]
        v, n, u, t = [z["%s%d_%d" % (q, k, lv)] for q in "vnut"]
        base = np.array(col if z["tint"][k] else (255, 255, 255), float)
        for a in t:
            cs = [tuple(np.minimum(255, base * malha.light(tuple(n[i])))) for i in a]
            out.append([tuple(v[i] + at) for i in a] + [(u[i][0] * im.shape[1], u[i][1] * im.shape[0] + y) for i in a] + cs)
    return out


def main():
    S = int(os.environ.get("S", "420"))
    ims = []
    for it in sys.argv[2:]:
        q = it.split(":")
        A = {"im": [], "y": 0}
        T = []
        for p in q[0].split("+"):
            nm, _, at = p.partition("@")
            T += tris_of(nm, tuple(float(v) for v in at.split(",")) if at else (0, 0, 0), int(q[2]) if len(q) > 2 else 0, atlas=A)
        W, H = max(i.shape[1] for i, _ in A["im"]), A["y"]
        at = np.zeros((H, W, 4))
        at[..., 3] = 255
        for im, y in A["im"]:
            at[y:y + im.shape[0], :im.shape[1], :3] = im
        T = [tuple(t[:3] + [(u / W, v / H) for u, v in t[3:6]] + t[6:]) for t in T]
        P = np.array([p for t in T for p in t[:3]])
        lo, hi = P.min(0), P.max(0)
        c, r = (lo + hi) / 2, np.linalg.norm(hi - lo) / 2
        e = np.array(EY[q[1] if len(q) > 1 else "f"], float)
        e /= np.linalg.norm(e)
        cam = render.Cam(c + e * r / np.tan(np.radians(15)) * 0.95, c, 30, S, S)
        im = render.to_img(render.render(T, cam, at))
        ImageDraw.Draw(im).text((4, 2), "%s %d" % (it, len(T)), fill=(255, 255, 0))
        ims.append(im)
    w = min(len(ims), int(os.environ.get("COLS", "4")))
    sh = Image.new("RGB", (w * S, ((len(ims) + w - 1) // w) * S))
    for k, im in enumerate(ims):
        sh.paste(im, ((k % w) * S, (k // w) * S))
    sh.save(sys.argv[1])


main()
