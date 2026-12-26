# Confere todas as animações de todas as unidades: pé no chão, deslize, emenda do ciclo e saltos.
#   python confere_anim.py [unidade ...]        python confere_anim.py -f saida.png unidade:anim[:olho] ...
import sys, math
import numpy as np
import unidades, unidades3, malha

CELL = 48                                   # tamanho da casa do tabuleiro, nas medidas do modelo
SOLE = [(-1.6, 0, -12.5), (4.2, 0, -12.5)]  # calcanhar e ponta, no espaço da canela


def mundo(rig, pose):
    """matriz e posição de cada peça"""
    out = []
    for i, p in enumerate(rig["parts"]):
        v = pose["p"].get(i + 1, malha.ZERO)
        M, T = np.array(malha.rotm(*v[:3])), np.array(p["piv"], float) + np.array(v[3:])
        if p["par"]:
            PM, PT = out[p["par"] - 1]
            M, T = PM @ M, PT + PM @ T
        out.append((M, T))
    return out


def confere(name, R, rig, N=48):
    bad = []
    feet = [R.idx[k] - 1 for k in ("shinL", "shinR") if k in R.idx]
    par = {i: p["par"] for i, p in enumerate(rig["parts"])}
    for an, a in rig["anims"].items():
        P = [malha.sample(a, min(k / N, 0.99999)) for k in range(N + 1)]
        W = [mundo(rig, p) for p in P]
        msg = []
        if len(feet) == 2 and name != "knight" and an != "dead":
            S = np.array([[[w[f][0] @ np.array(s) + w[f][1] for s in SOLE] for f in feet] for w in W])   # t, pé, ponta, xyz
            low = S[..., 2].min(2)
            if low.min() < -0.7:
                msg.append("afunda %.1f em %.2f" % (-low.min(), low.min(1).argmin() / N))
            air = low.min(1)
            if air.max() > 0.7:
                msg.append("flutua %.1f em %.2f" % (air.max(), air.argmax() / N))
            v = -a["stride"] * CELL / N if "stride" in a else 0.0
            sl = 0
            for f in range(2):
                run = 0
                for k in range(N):
                    c = S[k, f, :, 2].argmin()
                    if S[k, f, c, 2] < 0.6 and S[k + 1, f, c, 2] < 0.6:
                        d = S[k + 1, f, c, :2] - S[k, f, c, :2] - (v, 0)
                        run += math.hypot(*d)
                    else:
                        sl, run = max(sl, run), 0
                sl = max(sl, run)
            if sl > 2.0:
                msg.append("pé desliza %.1f" % sl)
        if a["loop"]:
            A, B = a["k"][0]["p"], a["k"][-1]["p"]
            m = max((abs(((A.get(k, malha.ZERO)[q] - B.get(k, malha.ZERO)[q]) + (180 if q < 3 else 0)) % (360 if q < 3 else 1e9) - (180 if q < 3 else 0)) for k in set(A) | set(B) for q in range(6) if not (q < 3 and "w" == rig["parts"][k - 1].get("n", " ")[0])), default=0)
            if m > 1.5:
                msg.append("emenda com tranco de %.1f" % m)
        # salto: peça que gira demais entre dois instantes vizinhos
        w = 0
        for k in range(N):
            for i in range(len(rig["parts"])):
                A, B = P[k]["p"].get(i + 1, malha.ZERO), P[k + 1]["p"].get(i + 1, malha.ZERO)
                D = np.array(malha.rotm(*A[:3])).T @ np.array(malha.rotm(*B[:3]))
                g = math.degrees(math.acos(max(-1, min(1, (np.trace(D) - 1) / 2))))
                if g > w and i not in hid(P[k], par):
                    w, who, at = g, R.names[i] if hasattr(R, "names") else i + 1, k / N
        if w > 32:
            msg.append("salto de %.0f° em %s (%.2f)" % (w, who, at))
        if msg:
            bad.append("%-10s %-12s %s" % (name, an, "; ".join(msg)))
    return bad


def hid(p, par):
    H = set(h - 1 for h in p.get("h", []))
    for i in sorted(par):
        if par[i] and par[i] - 1 in H:
            H.add(i)
    return H


_media = {}


def rapido(c, unid, an, fr, S, eye, zoom=1.0):
    """desenho ligeiro: triângulos de cor média, do fundo para a frente. Serve para ver o movimento"""
    import render
    from PIL import Image, ImageDraw
    atlas, rigs, props, A, T, D = c
    B = render.builder(atlas, A, T, D, 0.2)
    malha.rig_mesh(B, rigs[unid], an, fr, (190, 44, 40))
    big, tz = {"knight": (54, 36), "ram": (68, 32), "catapult": (74, 34), "transport": (112, 44), "warship": (122, 48), "trojan": (94, 62), "cart": (74, 32), "cannon": (62, 26)}.get(unid, (40, 27))
    e = np.array(eye, float)
    e /= np.linalg.norm(e)
    cam = render.Cam(np.array((0, 0, tz)) + e * big / zoom / math.tan(math.radians(15)), (0, 0, tz), 30, S * 2, S * 2)
    P = np.array([t[:3] for t in B.tris], float)
    UV = np.array([t[3:6] for t in B.tris], float).mean(1)
    COL = np.array([t[6:9] for t in B.tris], float).mean(1)
    if "m" not in _media:
        m = Image.fromarray(A.astype("uint8")).convert("RGBa")
        m = m.resize((m.size[0] // 8, m.size[1] // 8), Image.BOX).convert("RGBA")
        _media["m"] = np.array(m, float)
    m = _media["m"]
    tex = m[np.clip((UV[:, 1] * m.shape[0]).astype(int), 0, m.shape[0] - 1), np.clip((UV[:, 0] * m.shape[1]).astype(int), 0, m.shape[1] - 1)]
    rel = P - cam.eye
    z = rel @ cam.f
    x, y = S + cam.k * (rel @ cam.r) / z, S - cam.k * (rel @ cam.u) / z
    im = Image.new("RGB", (S * 2, S * 2), (120, 132, 100))
    d = ImageDraw.Draw(im)
    # chão: uma linha por passo de 12 unidades, para ver se o pé assenta
    R = big / zoom * 1.3
    for g in np.arange(-R, R + 1, 12):
        for a, b in (((g, -R, 0), (g, R, 0)), ((-R, g, 0), (R, g, 0))):
            q = [np.array(v) - cam.eye for v in (a, b)]
            d.line([(S + cam.k * (v @ cam.r) / (v @ cam.f), S - cam.k * (v @ cam.u) / (v @ cam.f)) for v in q], fill=(104, 114, 86))
    col = (tex[:, :3] / 255 * COL).clip(0, 255).astype(int)
    for i in np.argsort(-z.mean(1)):
        if tex[i, 3] > 90:
            d.polygon([(x[i, 0], y[i, 0]), (x[i, 1], y[i, 1]), (x[i, 2], y[i, 2])], fill=tuple(col[i]))
    return im.resize((S, S), Image.LANCZOS)


def filme(out, itens, n=8, S=190):
    """uma linha por item "unidade:anim[:olho]", n quadros por linha"""
    import ver
    from PIL import Image, ImageDraw
    c = ver.ctx()
    eye = {"r": (0.35, -1, 0.3), "l": (0.35, 1, 0.3), "f": (1, 0.55, 0.45), "b": (-1, 0.5, 0.45)}
    sheet = Image.new("RGB", (S * n, S * len(itens)))
    for j, it in enumerate(itens):
        unid, an, e = (it.split(":") + ["l"])[:3]
        a = c[1][unid]["anims"][an]
        for k in range(n):
            sheet.paste(rapido(c, unid, an, k * (a["n"] - 1) / (n - 1) if not a["loop"] else k * a["n"] / n, S, eye[e]), (k * S, j * S))
        ImageDraw.Draw(sheet).text((3, j * S + 2), it, fill=(255, 255, 0))
    sheet.save(out)


if __name__ == "__main__":
    if sys.argv[1:2] == ["-f"]:
        filme(sys.argv[2], sys.argv[3:])
    else:
        R, A = unidades.make_units()
        for k in sys.argv[1:] or R:
            R[k].names = {i - 1: n for n, i in R[k].idx.items()}
            for m in confere(k, R[k], unidades.compile_rig(R[k], A[k])):
                print(m)
