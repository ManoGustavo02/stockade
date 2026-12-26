# Renderizador de prévia (numpy): confere modelos, unidades e animações fora do jogo.
# Uso em outros scripts: ctx = render.setup(); img = render.shot(ctx, prims, eye, alvo)
import math, os
import numpy as np
from PIL import Image
import malha

HERE = os.path.dirname(os.path.abspath(__file__))


class Cam:
    def __init__(self, eye, target, fov=40, W=640, H=480):
        self.eye = np.array(eye, float)
        f = np.array(target, float) - self.eye
        f /= np.linalg.norm(f)
        r = np.cross(f, [0, 0, 1.0])
        r /= np.linalg.norm(r)
        self.f, self.r, self.u = f, r, np.cross(r, f)
        self.W, self.H = W, H
        self.k = (W / 2) / math.tan(math.radians(fov / 2))


def render(tris, cam, atlas, bg=(112, 124, 92)):
    """z-buffer simples, textura com filtro bilinear e cor por vértice"""
    W, H = cam.W, cam.H
    img = np.zeros((H, W, 3), float)
    img[:] = bg
    zb = np.full((H, W), np.inf)
    AH, AW = atlas.shape[:2]
    if not tris:
        return img
    P = np.array([[t[0], t[1], t[2]] for t in tris], float)
    UV = np.array([[t[3], t[4], t[5]] for t in tris], float)
    COL = np.array([[t[6], t[7], t[8]] for t in tris], float) / 255.0
    rel = P - cam.eye
    zc = rel @ cam.f
    sxa = W / 2 + cam.k * (rel @ cam.r) / np.maximum(zc, 1e-3)
    sya = H / 2 - cam.k * (rel @ cam.u) / np.maximum(zc, 1e-3)
    # da frente para trás: o que está escondido sai no teste de profundidade, antes de ler a textura
    for i in np.argsort(zc.min(1), kind="stable"):
        z = zc[i]
        if (z < 1).any():
            continue
        sx, sy = sxa[i], sya[i]
        x0, x1 = int(max(0, math.floor(sx.min()))), int(min(W - 1, math.ceil(sx.max())))
        y0, y1 = int(max(0, math.floor(sy.min()))), int(min(H - 1, math.ceil(sy.max())))
        if x0 > x1 or y0 > y1:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, bx, cx), (ay, by, cy) = sx, sy
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        w0 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
        w1 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
        w2 = 1 - w0 - w1
        m = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        if not m.any():
            continue
        p0, p1, p2 = w0 / z[0], w1 / z[1], w2 / z[2]
        depth = 1 / np.where(m, p0 + p1 + p2, 1)
        sub = zb[y0:y1 + 1, x0:x1 + 1]
        m &= depth < sub
        if not m.any():
            continue
        q0, q1, q2 = p0 * depth, p1 * depth, p2 * depth
        u = (q0 * UV[i, 0, 0] + q1 * UV[i, 1, 0] + q2 * UV[i, 2, 0]) * AW - 0.5
        v = (q0 * UV[i, 0, 1] + q1 * UV[i, 1, 1] + q2 * UV[i, 2, 1]) * AH - 0.5
        ui, vi = np.floor(u).astype(int), np.floor(v).astype(int)
        fu, fv = (u - ui)[..., None], (v - vi)[..., None]
        a0, a1 = np.clip(ui, 0, AW - 1), np.clip(ui + 1, 0, AW - 1)
        b0, b1 = np.clip(vi, 0, AH - 1), np.clip(vi + 1, 0, AH - 1)
        tex = (atlas[b0, a0] * (1 - fu) + atlas[b0, a1] * fu) * (1 - fv) + (atlas[b1, a0] * (1 - fu) + atlas[b1, a1] * fu) * fv
        m &= tex[..., 3] > 127
        if not m.any():
            continue
        c = tex[..., :3] * (q0[..., None] * COL[i, 0] + q1[..., None] * COL[i, 1] + q2[..., None] * COL[i, 2])
        img[y0:y1 + 1, x0:x1 + 1][m] = c[m]
        sub[m] = depth[m]
    return img


def setup():
    """(atlas, rigs, props, imagem, ladrilhos, decalques)"""
    import modelos
    atlas, rigs, props = modelos.build()
    A = np.array(atlas.img.convert("RGBA"), float)
    return atlas, rigs, props, A, set(modelos.tx.TILES), set(modelos.tx.DECALS)


def builder(atlas, A, tiles, decals, ao=0.0):
    return malha.Builder(atlas.regions, (A.shape[1], A.shape[0]), tiles, decals, ao)


def ground(B, x0, y0, x1, y1, tile="dirt", z=0):
    B.face((x1, y1, z), (x1, y0, z), (x0, y0, z), (x0, y1, z), tile, False, (255, 255, 255))


def to_img(a, W=None, H=None):
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    return im.resize((W, H), Image.LANCZOS) if W else im
