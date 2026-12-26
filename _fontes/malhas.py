# Lê as peças esculpidas no Blender (blender/feito/*.npz), entrega as texturas para o atlas e grava o arquivo que o jogo lê:
# data_static/stockade/meshes.txt. Uma peça entra num modelo como {"t": "mesh", "m": nome, "at": [x, y, z], "s": escala, "yaw": graus}.
import os, glob
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.join(HERE, "blender", "feito")
OUT = os.path.join(HERE, "..", "stockade", "data_static", "stockade", "meshes.txt")
_cache = {}


def M(name, x=0, y=0, z=0, s=1.0, yaw=0, l=0):
    d = {"t": "mesh", "m": name, "c": [x, y, z]}
    if s != 1:
        d["s"] = s
    if yaw:
        d["yaw"] = yaw
    if l:
        d["l"] = l
    return d


def get(name):
    """[{img, tint, lods: [(v, n, uv, tri)]}]"""
    if name not in _cache:
        z = np.load(os.path.join(DIR, name + ".npz"))
        L = []
        for k in range(int(z["count"][0])):
            if "img%d" % k in z:
                L.append({"img": z["img%d" % k], "tint": bool(z["tint"][k]), "lods": [tuple(z["%s%d_%d" % (q, k, l)] for q in "vnut") for l in range(3)]})
        _cache[name] = L
    return _cache[name]


def region(name, k):
    return "m_%s_%d" % (name, k)


def names():
    return sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(DIR, "*.npz")))


def stamp():
    return [(n, os.path.getmtime(os.path.join(DIR, n + ".npz"))) for n in names()]


def textures(used):
    """as maiores primeiro, para encaixar bem nas prateleiras do atlas"""
    L = [(region(n, k), Image.fromarray(o["img"]).convert("RGBA")) for n in used for k, o in enumerate(get(n))]
    return sorted(L, key=lambda e: -e[1].size[1])


def six(v, n):
    """inteiros -> n letras de 6 bits cada"""
    v = np.asarray(v, np.int64)
    return np.stack([(v >> (6 * (n - 1 - i))) & 63 for i in range(n)], -1) + 40


def octa(n):
    n = n / np.maximum(np.abs(n).sum(1, keepdims=True), 1e-9)
    x, y = n[:, 0].copy(), n[:, 1].copy()
    neg = n[:, 2] < 0
    sx, sy = np.where(x >= 0, 1, -1), np.where(y >= 0, 1, -1)
    x[neg], y[neg] = ((1 - np.abs(n[:, 1])) * sx)[neg], ((1 - np.abs(n[:, 0])) * sy)[neg]
    return np.clip(np.round((np.stack([x, y], 1) * 0.5 + 0.5) * 63), 0, 63).astype(int)


def write(used):
    """uma linha por nível de detalhe: nome peça nível tinta vértices triângulos canto tamanho, e os números em letras"""
    out = []
    for n in used:
        for k, o in enumerate(get(n)):
            for l, (v, nn, uv, t) in enumerate(o["lods"]):
                lo, hi = v.min(0), v.max(0)
                sz = np.maximum(hi - lo, 1e-4)
                p = np.round((v - lo) / sz * 4095).astype(int)
                q = np.round(np.clip(uv, 0, 1) * 4095).astype(int)
                body = np.concatenate([six(p, 2).reshape(len(v), 6), octa(nn) + 40, six(q, 2).reshape(len(v), 4)], 1).astype(np.uint8).tobytes()
                body += six(t, 2).astype(np.uint8).tobytes()
                out.append("%s %d %d %d %d %d %s %s" % (n, k, l, 1 if o["tint"] else 0, len(v), len(t), ",".join("%.4f" % a for a in lo), ",".join("%.4f" % a for a in sz)) + "\n" + body.decode("ascii"))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="ascii", newline="\n") as fh:
        fh.write("\n".join(out) + "\n")
    print("meshes.txt      %4d KB, %d peças" % (os.path.getsize(OUT) // 1024, len(used)))
