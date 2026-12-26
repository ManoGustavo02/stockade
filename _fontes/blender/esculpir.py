# Roda dentro do Blender:  blender -b --factory-startup --python blender/esculpir.py -- [nomes...]
# Para cada peça de pecas.py: malha densa a partir do campo (OpenVDB), redução em três níveis, abertura da textura e
# pintura de cada ponto direto do campo (cor, relevo, sombra de contato, brilho). Guarda em blender/feito/<nome>.npz
import bpy, sys, os, time, math, hashlib, inspect
import numpy as np
import openvdb as vdb
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import campo as C
import pecas
import armas
import acess
import veiculos
import navios

OUT = os.path.join(HERE, "feito")
os.makedirs(OUT, exist_ok=True)
SUN = np.array([-0.45, 0.55, 0.72]) / np.linalg.norm([-0.45, 0.55, 0.72])


def chunked(f, P, n=400000):
    P = np.asarray(P, np.float32)
    if len(P) <= n:
        return np.asarray(f(P), np.float32)
    return np.concatenate([np.asarray(f(P[i:i + n]), np.float32) for i in range(0, len(P), n)])


def grad(f, P, e):
    # tetraedro: quatro amostras em vez de seis
    K = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], np.float32)
    g = sum(k * chunked(f, P + k * e)[:, None] for k in K)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def dense(f, lo, hi, h):
    """malha densa da superfície zero. Primeiro uma passada grossa; só as células perto da casca são calculadas finas"""
    lo, hi = np.array(lo, float) - 3 * h, np.array(hi, float) + 3 * h
    n = np.ceil((hi - lo) / h).astype(int) + 1
    q = 4
    m = (n + q - 1) // q + 1
    ax = [lo[i] + np.arange(m[i]) * h * q for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    d = chunked(f, G).reshape(m)
    A = np.full(n, 3 * h, np.float32)
    up = np.repeat(np.repeat(np.repeat(d, q, 0), q, 1), q, 2)
    o = q // 2
    up = up[:n[0], :n[1], :n[2]]
    A[:] = np.clip(up, -3 * h, 3 * h)
    near = np.zeros(m, bool)
    near |= np.abs(d) < h * q * 1.9
    nb = near.copy()
    for a in range(3):
        nb |= np.roll(near, 1, a)
    near = np.repeat(np.repeat(np.repeat(nb, q, 0), q, 1), q, 2)[:n[0], :n[1], :n[2]]
    I = np.argwhere(near)
    A[near] = np.clip(chunked(f, lo + I * h), -3 * h, 3 * h)
    g = vdb.FloatGrid(3 * h)
    g.copyFromArray(A)
    pts, quads = g.convertToQuads(isovalue=0.0)
    return np.asarray(pts, float) * h + lo, np.asarray(quads)


def to_obj(name, v, faces):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in v], [], [tuple(int(i) for i in q) for q in faces])
    me.update()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


PESO = 0.72        # corte geral de triângulos: o detalhe mora na textura


def ntris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def apply(o, kind, **kw):
    bpy.context.view_layer.objects.active = o
    for q in bpy.context.selected_objects:
        q.select_set(False)
    o.select_set(True)
    m = o.modifiers.new("m", kind)
    for k, x in kw.items():
        setattr(m, k, x)
    bpy.ops.object.modifier_apply(modifier=m.name)


def unwrap(o, ang=70, margin=0.012):
    bpy.context.view_layer.objects.active = o
    for q in bpy.context.selected_objects:
        q.select_set(False)
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(ang), island_margin=margin, area_weight=0.6, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")


def read(o):
    """vértices únicos por (ponto, uv) e triângulos"""
    me = o.data
    me.calc_loop_triangles()
    nl = len(me.loops)
    vi = np.empty(nl, np.int32)
    me.loops.foreach_get("vertex_index", vi)
    uv = np.empty(nl * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    co = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    T = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("loops", T)
    key = np.concatenate([vi[:, None].astype(np.int64), np.round(uv * 4096).astype(np.int64)], 1)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    return co[vi[first]], uv[first], inv[T].reshape(-1, 3)


def raster(v, n, uv, tri, W, H):
    """ponto e normal de cada texel coberto por um triângulo (com folga de um texel)"""
    pos, nor, hit = np.zeros((H, W, 3), np.float32), np.zeros((H, W, 3), np.float32), np.zeros((H, W), bool)
    for t in tri:
        p = uv[t] * (W, H)
        x0, y0 = np.maximum(np.floor(p.min(0) - 1).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(p.max(0) + 1).astype(int), (W - 1, H - 1))
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = p
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        a = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
        b = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
        c = 1 - a - b
        ins = (a >= 0) & (b >= 0) & (c >= 0)
        # a borda também pinta, mas nunca por cima do miolo de outro triângulo
        L = np.sqrt(abs(den))
        near = (a > -1.2 / max(L, 1)) & (b > -1.2 / max(L, 1)) & (c > -1.2 / max(L, 1))
        s = (slice(y0, y1 + 1), slice(x0, x1 + 1))
        m = ins | (near & ~hit[s])
        if not m.any():
            continue
        w = np.stack([a, b, c], -1)[m]
        pos[s][m] = w @ v[t]
        nor[s][m] = w @ n[t]
        hit[s] |= ins
        nor_mask[s] |= m
    return pos, nor


def paint(o, F, objs, v, n, uv, tri, W, H, ao=1.0):
    """pinta a textura a partir do campo"""
    global nor_mask
    nor_mask = np.zeros((H, W), bool)
    pos, nor = raster(v, n, uv, tri, W, H)
    M = nor_mask
    P, N = pos[M], nor[M]
    N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    # do lado de fora, andar para dentro até encostar na superfície verdadeira
    t = np.full(len(P), 0.9, np.float32)
    for _ in range(9):
        t -= np.clip(chunked(F, P + N * t[:, None]), -0.6, 0.6)
        t = np.clip(t, -1.2, 1.2)
    P = (P + N * t[:, None]).astype(np.float32)
    layers = o["mats"]
    D = np.stack([chunked(f, P) for f, _ in layers], 1)
    who = D.argmin(1)
    S = grad(F, P, 0.09)
    col, det, met, glo, rou = np.zeros((len(P), 3), np.float32), S.copy(), np.zeros(len(P)), np.zeros(len(P)), np.full(len(P), 0.4)
    for i, (f, m) in enumerate(layers):
        q = who == i
        if not q.any():
            continue
        col[q] = m.cor(P[q], S[q])
        met[q], glo[q], rou[q] = m.metal, m.gloss, m.rough
        if m.relevo:
            det[q] = grad(lambda X: f(X) - m.relevo(X), P[q], 0.055)
    # sombra de contato: quanto o resto da peça tapa o céu deste ponto
    allf = lambda X: np.min([chunked(g["f"], X) for g in objs], 0)
    occ = np.zeros(len(P), np.float32)
    for d, w in ((0.35, 0.42), (0.9, 0.36), (2.0, 0.3), (4.0, 0.22)):
        occ += np.clip((d - chunked(allf, P + S * d)) / d, 0, 1) * w
    aok = np.clip(1.04 - occ * ao * 0.9, 0.28, 1)
    # dobras: a luz da superfície detalhada dividida pela da malha simples, que o jogo já ilumina
    up = C.V(0, 0, 1)
    Lg = N * 0.75 + up * 0.55 + C.V(*SUN) * 0.3
    Lg /= np.linalg.norm(Lg, axis=1, keepdims=True)
    k = (0.42 + 0.58 * np.clip((det * Lg).sum(1), 0, 1)) / (0.42 + 0.58 * np.clip((N * Lg).sum(1), 0, 1))
    k = np.clip(k, 0.45, 1.35)
    out = col * (k * aok)[:, None]
    # metal: reflexo pintado de um céu claro, um horizonte escuro e o chão
    if (met > 0).any():
        z = det[:, 2] + (C.noise(P, 0.5, 77) - 0.5) * 0.25
        side = det @ C.V(*SUN)
        sky = 0.66 + 0.5 * C.sstep(0.05, 0.75, z) + 0.5 * C.sstep(0.72, 0.98, side) - 0.3 * np.exp(-((z + 0.06) / 0.16) ** 2) + 0.12 * C.sstep(-0.2, -0.8, z)
        out = C.mix(out, col * (sky * aok * np.clip(k, 0.7, 1.2))[:, None], met * 0.85)
    H_ = C.V(*SUN) + C.V(0, 0, 0.6)
    H_ = H_ / np.linalg.norm(H_)
    out += (glo * np.clip(det @ H_, 0, 1) ** (6 / np.maximum(rou, 0.1)) * aok)[:, None] * 0.7
    img = np.zeros((H, W, 3), np.float32)
    img[M] = np.clip(out, 0, 1)
    # a cor escorre para fora das ilhas: o filtro e os mipmaps não puxam preto
    m = M.copy()
    for _ in range(12):
        if m.all():
            break
        acc, cnt = np.zeros_like(img), np.zeros((H, W), np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            mm = np.roll(np.roll(m, dy, 0), dx, 1)
            ii = np.roll(np.roll(img, dy, 0), dx, 1)
            acc += ii * mm[..., None]
            cnt += mm
        new = ~m & (cnt > 0)
        img[new] = acc[new] / cnt[new][:, None]
        m |= new
    if not m.all():
        img[~m] = img[M].mean(0)
    # sRGB já é o espaço das cores: só arredonda
    return (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), M.mean()


def sculpt(name):
    t0 = time.time()
    objs = [dict(o) for o in pecas.PECAS[name]()]
    out, info = {}, []
    for k, o in enumerate(objs):
        fs = [f for f, _ in o["mats"]]
        o["f"] = (lambda fs: lambda P: np.min([f(P) for f in fs], 0))(fs) if len(fs) > 1 else fs[0]
    for k, o in enumerate(objs):
        for q in list(bpy.data.objects):
            bpy.data.objects.remove(q, do_unlink=True)
        F = o["f"]
        lo, hi = o["box"]
        h = o.get("h", 0.16)
        v, q = dense(F, lo, hi, h)
        # o que ficou escondido dentro das outras peças do conjunto sai
        others = [p["f"] for j, p in enumerate(objs) if j != k and not p.get("thin")]
        keep = np.ones(len(v), bool)
        for g in others:
            keep &= chunked(g, v) > -o.get("hide", 0.35)
        if o.get("cut"):
            keep &= chunked(o["cut"], v) > 0
        q = q[keep[q].all(1)]
        used = np.unique(q)
        ix = np.full(len(v), -1)
        ix[used] = np.arange(len(used))
        v, q = v[used], ix[q]
        if len(q) == 0:
            print("  vazio:", name, k)
            continue
        # sentido das faces: para fora
        c = v[q].mean(1)
        fn = np.cross(v[q[:, 1]] - v[q[:, 0]], v[q[:, 2]] - v[q[:, 0]])
        if (fn * grad(F, c, 0.1)).sum(1).mean() < 0:
            q = q[:, ::-1]
        ob = to_obj(name, v, q)
        area = sum(p.area for p in ob.data.polygons)
        T = o["tris"] * PESO
        apply(ob, "DECIMATE", ratio=min(1, T / ntris(ob)), use_collapse_triangulate=True)
        unwrap(ob, o.get("ang", 70))
        lods = []
        for lv, r in enumerate((1.0, o.get("mid", 0.38), o.get("far", 0.14))):
            c2 = ob.copy()
            c2.data = ob.data.copy()
            bpy.context.collection.objects.link(c2)
            if lv:
                apply(c2, "DECIMATE", ratio=max(r, min(1, 14 / ntris(ob))), use_collapse_triangulate=True)
            vv, uu, tt = read(c2)
            nn = grad(F, vv, o.get("soft", 0.28))
            lods.append((vv, nn, uu, tt))
        vv, nn, uu, tt = lods[0]
        a = uu[tt]
        e1, e2 = a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]
        fill = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum() / 2
        side = math.sqrt(area / max(fill, 0.2)) * o.get("den", 6.0)
        W = H = int(min(o.get("max", 320), max(24, round(side / 8) * 8)))
        img, cov = paint(o, F, objs, vv, nn, uu, tt, W, H, o.get("ao", 1.0))
        out["img%d" % k] = img
        for lv, (vv, nn, uu, tt) in enumerate(lods):
            out["v%d_%d" % (k, lv)], out["n%d_%d" % (k, lv)], out["u%d_%d" % (k, lv)], out["t%d_%d" % (k, lv)] = vv, nn, uu, tt
        info.append("%d/%d/%d tri %dpx %.0f%%" % (len(lods[0][3]), len(lods[1][3]), len(lods[2][3]), W, cov * 100))
    out["tint"] = np.array([1 if o.get("tint") else 0 for o in objs])
    out["count"] = np.array([len(objs)])
    np.savez_compressed(os.path.join(OUT, name + ".npz"), **out)
    print("%-14s %5.1fs  %s" % (name, time.time() - t0, " | ".join(info)), flush=True)


if __name__ == "__main__":
    av = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = [n for n in pecas.PECAS if not av or any(n == a or (a.endswith("*") and n.startswith(a[:-1])) for a in av)]
    todo = os.environ.get('SO')          # SO=falta: pula o que já está pronto
    for n in names:
        if todo and os.path.exists(os.path.join(OUT, n + '.npz')):
            continue
        try:
            sculpt(n)
        except Exception as e:
            import traceback
            print(traceback.format_exc()[-900:])
            print("ERRO", n, e, flush=True)
