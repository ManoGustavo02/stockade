# Folhas de prévia.  python ver.py saida.png casas house keep ...   |   python ver.py saida.png unid peasant:idle:0 ...
import sys
import numpy as np
from PIL import Image, ImageDraw
import render, malha, pickle, os
import modelos

EYES = {"f": (1, 0.55, 0.55), "F": (1, 0, 0.12), "l": (0.1, 1, 0.25), "r": (0.1, -1, 0.25), "b": (-1, 0.5, 0.45), "B": (-1, 0, 0.12), "t": (0.6, 0.4, 1.4)}


def ctx():
    return render.setup()

def prop_img(c, name, S=360, extra=None, eye=(0.55, 1.0, 0.8), zoom=1.0, col=(190, 44, 40), fov=34):
    atlas, rigs, props, A, T, D = c
    B = render.builder(atlas, A, T, D, 0.3)
    for d in props[name]: B.prim(d, col)
    if name == "mill":
        B.T = (72, 108, 136)
        for d in props["mill_sails"]: B.prim(d, col)
        B.T = (0, 0, 0)
    P = np.array([p for t in B.tris for p in t[:3]])
    lo, hi = P.min(0), P.max(0)
    ct = (lo + hi) / 2; r = np.linalg.norm(hi - lo) / 2
    R = r / np.tan(np.radians(fov / 2)) / zoom
    e = np.array(eye, float); e /= np.linalg.norm(e)
    g = render.builder(atlas, A, T, D)
    render.ground(g, lo[0]-r, lo[1]-r, hi[0]+r, hi[1]+r, "dirt", -0.6)
    cam = render.Cam(ct + e * R, ct, fov, S, S)
    return render.to_img(render.render(g.tris + B.tris, cam, A)), len(B.tris)

def unit_img(c, u, an, fr, S=220, eye=(1, 0.55, 0.55), zoom=1.0, col=(190, 44, 40), target=None, rad=None):
    atlas, rigs, props, A, T, D = c
    B = render.builder(atlas, A, T, D, 0.2)
    malha.rig_mesh(B, rigs[u], an, fr, col)
    big = {"knight": 52, "ram": 66, "catapult": 72, "transport": 110, "warship": 120, "warship2": 120, "trojan": 92, "cart": 72, "cart2": 72}.get(u, 40)
    big = (rad or big) / zoom
    tz = {"knight": 34, "ram": 30, "catapult": 34, "transport": 42, "warship": 46, "warship2": 46, "trojan": 62, "cart": 30, "cart2": 30}.get(u, 27)
    e = np.array(eye, float); e /= np.linalg.norm(e)
    g = render.builder(atlas, A, T, D)
    render.ground(g, -200, -200, 200, 200, "dirt", -0.3)
    ct = np.array(target or (0, 0, tz), float)
    cam = render.Cam(ct + e * big / np.tan(np.radians(15)), ct, 30, S, S)
    return render.to_img(render.render(g.tris + B.tris, cam, A)), len(B.tris)

if __name__ == "__main__":
    out, kind, items = sys.argv[1], sys.argv[2], sys.argv[3:]
    c = ctx()
    ims = []
    for it in items:
        if kind == "casas":
            im, n = prop_img(c, it)
        else:
            q = it.split(":")
            im, n = unit_img(c, q[0], q[1], int(q[2]), S=int(os.environ.get("S", "260")), eye=EYES[q[3] if len(q) > 3 else "f"], zoom=float(q[4]) if len(q) > 4 else 1.0, target=(0, 0, float(q[5])) if len(q) > 5 else None)
        ImageDraw.Draw(im).text((4, 2), "%s %d" % (it, n), fill=(255, 255, 0))
        ims.append(im)
    w = min(len(ims), int(os.environ.get("COLS", "5")))
    W, H = ims[0].size
    sh = Image.new("RGB", (w * W, ((len(ims) + w - 1) // w) * H))
    for k, im in enumerate(ims): sh.paste(im, ((k % w) * W, (k // w) * H))
    sh.save(out)
