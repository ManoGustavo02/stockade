# Interface do Stockade em alta resolução: peles (madeira com ferragem, couro costurado, pergaminho,
# latão), ícones gravados em metal e retratos 3D tirados dos modelos do próprio jogo.
#   python ui2.py      -> materials/stockade/ui.png, table.jpg, book.png, scroll.png, cl_uidata.lua
import os, math, json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import tex2 as tx
import brasoes

HERE = os.path.dirname(os.path.abspath(__file__))
GM = os.path.join(HERE, "..", "stockade", "gamemodes", "stockade", "gamemode")
MAT = os.path.join(HERE, "..", "stockade", "materials", "stockade")


def tile(name, w, h, dx=0, dy=0):
    t = np.array(tx.TILES[name]().convert("RGB"), float)
    ry, rx = h // 128 + 2, w // 128 + 2
    return np.tile(t, (ry, rx, 1))[dy:dy + h, dx:dx + w]


def big_noise(w, h, seed, beta=1.6):
    S = 1024
    n = tx.noise(seed, beta, S=S)
    return np.tile(n, (h // S + 2, w // S + 2))[:h, :w]


def rgba(rgb, a):
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), np.clip(a, 0, 255)]).astype(np.uint8), "RGBA")


def dist_edge(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)).astype(float)


def rrect_dist(w, h, r):
    """distância até a borda de um retângulo de cantos redondos (positiva dentro)"""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    qx = np.abs(x - (w - 1) / 2) - (w / 2 - r)
    qy = np.abs(y - (h - 1) / 2) - (h / 2 - r)
    return r - (np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0))


def bevel_light(w, h, d, width):
    """luz de quina: cima e esquerda claras, baixo e direita escuras"""
    gy, gx = np.gradient(np.clip(d / width, 0, 1))
    return 1 + (gy * 0.9 + gx * 0.5) * width * 0.34


def rivets(im, pts, r=5):
    d = ImageDraw.Draw(im)
    for x, y in pts:
        d.ellipse([x - r - 1, y - r, x + r + 1, y + r + 2], fill=(10, 8, 6, 150))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(84, 84, 90, 255))
        d.ellipse([x - r + 1, y - r + 1, x + r - 2, y + r - 2], fill=(136, 138, 146, 255))
        d.ellipse([x - r * 0.5, y - r * 0.6, x, y - r * 0.1], fill=(214, 216, 222, 255))


# ------------------------------------------------------------------ peles (9 fatias)

def frame(S=256, B=44):
    """moldura de carvalho com cantoneiras de ferro; o meio é vazado"""
    t = np.zeros((S, S, 3))
    v, hz = tx.grain(901, (112, 78, 50), True, 0.5, 2), tx.grain(905, (112, 78, 50), False, 0.5, 2)
    v, hz = np.tile(v, (2, 2, 1))[:S, :S], np.tile(hz, (2, 2, 1))[:S, :S]
    y, x = np.mgrid[0:S, 0:S]
    d = dist_edge(S, S)
    side = np.minimum(x, S - 1 - x) < np.minimum(y, S - 1 - y)
    t = np.where(side[..., None], v, hz)
    k = np.clip(0.72 + np.sin(np.clip(d / B, 0, 1) * math.pi) * 0.42, 0.4, 1.3)
    top = (np.minimum(x, S - 1 - x) >= np.minimum(y, S - 1 - y)) & (y < S / 2)
    k *= np.where(top, 1.14, np.where(~side, 0.84, 1))
    for q in (0, 1):
        k = np.where(d == q, 0.25, k)
    k = np.where((d > B * 0.34) & (d < B * 0.40), k * 0.5, k)
    k = np.where((d >= B * 0.40) & (d < B * 0.45), k * 1.25, k)
    k = np.where((d > B - 6) & (d <= B), k * 0.45, k)
    a = np.where(d < B, 255.0, np.clip(1 - (d - B) / 16, 0, 1) ** 1.6 * 130)
    t = np.where((d < B)[..., None], t * k[..., None], 12)
    im = rgba(t, a)
    # cantoneiras
    ir = np.array(tx.t_iron().convert("RGB"), float)
    C = B + 18
    for cx in (0, 1):
        for cy in (0, 1):
            m = Image.new("L", (C * 4, C * 4), 0)
            ImageDraw.Draw(m).polygon([(0, 0), (C * 4 - 8, 0), (C * 4 - 40, 60), (B * 4 - 8, 84), (84, B * 4 - 8), (60, C * 4 - 40), (0, C * 4 - 8)], fill=255)
            m = m.resize((C, C), Image.LANCZOS)
            p = np.array(m, float) / 255
            dd = np.array(m.filter(ImageFilter.GaussianBlur(3)), float) / 255
            gy, gx = np.gradient(dd)
            s = np.clip(1 + (gy + gx) * 4.5, 0.4, 1.7)
            pl = rgba(ir[:C, :C] * 1.18 * s[..., None], p * 255)
            sh = Image.new("RGBA", (C, C), (0, 0, 0, 0))
            sh.putalpha(m.filter(ImageFilter.GaussianBlur(3)).point(lambda v: int(v * 0.6)))
            rivets(pl, [(16, 16), (C - 24, 14), (14, C - 24)], 5)
            if cx:
                pl, sh = pl.transpose(Image.FLIP_LEFT_RIGHT), sh.transpose(Image.FLIP_LEFT_RIGHT)
            if cy:
                pl, sh = pl.transpose(Image.FLIP_TOP_BOTTOM), sh.transpose(Image.FLIP_TOP_BOTTOM)
            pos = (S - C if cx else 0, S - C if cy else 0)
            im.alpha_composite(sh, pos)
            im.alpha_composite(pl, pos)
    return im


def leather(S=256, stitch=True, base=(58, 40, 28), gold=True, r=16):
    """couro escuro costurado, com filete de latão"""
    n, f = big_noise(S, S, 911, 1.3), big_noise(S, S, 912, 0.5)
    ck = np.clip(0.8 + np.abs(big_noise(S, S, 913, 1.1) - 0.5) * 6, 0.8, 1)
    d = rrect_dist(S, S, r)
    k = (0.78 + n * 0.3 + (f - 0.5) * 0.14) * ck * np.clip(bevel_light(S, S, d, 7), 0.5, 1.6)
    k = np.where(d < 2, 0.4, k)
    c = np.array(base, float) * k[..., None]
    if gold:
        for a, b, q in ((9, 10.4, 1.0), (10.4, 11.6, 0.45)):
            m = (d > a) & (d <= b)
            c = np.where(m[..., None], np.array([196, 152, 78]) * q * (0.8 + f * 0.4)[..., None], c)
    im = rgba(c, np.clip(d * 255, 0, 255))
    if stitch:
        dr = ImageDraw.Draw(im)
        o = 18
        for p in range(o + 8, S - o - 8, 12):
            for (a, b) in (((p, o), (p + 7, o)), ((p, S - o), (p + 7, S - o)), ((o, p), (o, p + 7)), ((S - o, p), (S - o, p + 7))):
                dr.line([(a[0], a[1] + 1), (b[0], b[1] + 1)], fill=(16, 10, 6, 200), width=3)
                dr.line([a, b], fill=(178, 142, 92, 255), width=2)
    return im


def tip(S=128):
    """dica: nanquim quase preto, filete fino de ouro e cantinho ornado. Nada passa por cima do texto."""
    d = rrect_dist(S, S, 10)
    n = big_noise(S, S, 921, 1.4)
    c = np.array([24, 18, 14.0]) * (0.9 + n * 0.34)[..., None]
    c = np.where(((d > 3) & (d <= 4.6))[..., None], np.array([204, 162, 84.0]), c)
    c = np.where(((d > 6.6) & (d <= 7.4))[..., None], np.array([104, 78, 42.0]), c)
    c = np.where((d <= 1.2)[..., None], 4, c)
    im = rgba(c, np.clip(d * 255, 0, 246))
    dr = ImageDraw.Draw(im)
    for x in (0, 1):
        for y in (0, 1):
            cx, cy = (9 if not x else S - 10), (9 if not y else S - 10)
            dr.polygon([(cx - 4, cy), (cx, cy - 4), (cx + 4, cy), (cx, cy + 4)], fill=(224, 184, 100, 255))
    return im


def button(state, w=192, h=96):
    """tábua entalhada com cinta de latão"""
    base = {"n": (116, 80, 50), "h": (150, 106, 64), "p": (84, 57, 36), "d": (82, 74, 68)}[state]
    g = np.tile(tx.grain(931, base, False, 0.36, 1), (1, 2, 1))[:h, :w]
    if state == "d":
        g = g * 0.55 + g.mean(2, keepdims=True) * 0.45
    d = rrect_dist(w, h, 12)
    y = np.mgrid[0:h, 0:w][0] / h
    k = np.clip(bevel_light(w, h, d, 9), 0.4, 1.8)
    if state == "p":
        k = 2 - k
        k = np.clip(k, 0.45, 1.4)
    k *= 1.1 - y * 0.24
    c = g * k[..., None]
    br = {"n": (190, 146, 74), "h": (246, 204, 112), "p": (166, 126, 62), "d": (112, 104, 94)}[state]
    m = (d > 7) & (d <= 9)
    c = np.where(m[..., None], np.array(br, float) * (1.14 - y * 0.4)[..., None], c)
    c = np.where(((d > 9) & (d <= 10.4))[..., None], c * 0.45, c)
    c = np.where((d < 1.8)[..., None], 16, c)
    return rgba(c, np.clip(d * 255, 0, 255))


def slot(w=128, h=128):
    """rebaixo escuro: fundo de caixa forrado, sombra em cima e brilho embaixo"""
    d = rrect_dist(w, h, 9)
    n = big_noise(w, h, 941, 1.2)
    y = np.mgrid[0:h, 0:w][0] / h
    c = np.array([40, 29, 21.0]) * (0.86 + n * 0.28)[..., None]
    k = 2 - np.clip(bevel_light(w, h, d, 8), 0.5, 1.5)
    c *= np.clip(k, 0.45, 1.6)[..., None] * (0.9 + y * 0.16)[..., None]
    c = np.where((d <= 1.5)[..., None], np.array([14, 9, 6.0]), c)
    c = np.where(((d > 1.5) & (d <= 2.6))[..., None], np.array([112, 80, 48.0]) * (0.5 + y * 0.7)[..., None], c)
    return rgba(c, np.clip(d * 255, 0, 255))


def deckle(S=256, B=40):
    """borda de pergaminho gasto: queimado para fora, some para dentro (o papel fica embaixo)"""
    rngn = big_noise(S, S, 951, 1.1)
    d = dist_edge(S, S) + (rngn - 0.5) * 9
    a = np.clip(1 - (d - 3) / B, 0, 1) ** 1.8 * 0.72
    c = np.array([92, 58, 26.0]) * (0.8 + big_noise(S, S, 952, 0.8) * 0.4)[..., None]
    line = np.exp(-((d - 3.4) / 1.5) ** 2) * 0.6
    a = np.clip(a + line, 0, 1) * np.clip(dist_edge(S, S) / 1.5, 0, 1)
    return rgba(c, a * 255)


def sheetpaper(S=256, B=40, seed=955):
    """folha solta: borda irregular de verdade, com sombra; para bilhetes e cartões"""
    n = big_noise(S, S, seed, 1.0)
    n2 = big_noise(S, S, seed + 1, 1.6)
    d = dist_edge(S, S) - 7 - (n - 0.5) * 9
    f = big_noise(S, S, seed + 2, 0.5)
    c = np.array([232, 214, 174.0]) * (0.88 + n2 * 0.13 + (f - 0.5) * 0.06)[..., None]
    b = np.clip(1 - d / 22, 0, 1) ** 1.6
    c = c * (1 - b * 0.42)[..., None] + np.array([96, 60, 28.0]) * (b * 0.3)[..., None]
    a = np.clip(d / 1.4, 0, 1)
    sh = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))
    out = rgba(np.zeros((S, S, 3)), np.array(sh, float) * 0.55)
    top = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    top.paste(rgba(c, a * 255), (0, -2))
    out.alpha_composite(top)
    return out


def ribbon(w=256, h=64):
    """fita de tecido branca (o jogo tinge), pontas em rabo de andorinha"""
    c = np.array(tx.clothy(w, h, 961), float)[..., :3]
    y, x = np.mgrid[0:h, 0:w]
    c *= (0.86 + np.sin(y / h * math.pi) * 0.2)[..., None]
    c = np.where((np.minimum(y, h - 1 - y) < 5)[..., None], c * 0.55, c)
    c = np.where(((np.minimum(y, h - 1 - y) >= 7) & (np.minimum(y, h - 1 - y) < 9))[..., None], c * 0.72, c)
    cut = 20 * (1 - np.abs(y - h / 2) / (h / 2))
    a = np.clip(np.minimum(x - cut, w - 1 - x - cut) + 0.5, 0, 1) * np.clip(np.minimum(y, h - 1 - y) + 0.5, 0, 1)
    return rgba(c, a * 255)


def banner(w=192, h=320):
    """estandarte de pano branco (o jogo tinge): dobras, galão nas bordas e pontas embaixo"""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    c = np.array(tx.clothy(w, h, 981), float)[..., :3]
    c = c / c.mean() * 226
    fold = np.sin(x / w * 5.2 * math.pi + np.sin(y / h * 3) * 0.5) * (0.05 + 0.10 * y / h)
    k = 1 + fold
    k *= 0.80 + 0.24 * np.clip(y / 26, 0, 1)
    # recorte de duas pontas
    tail = 46
    bot = h - 3 - tail * (1 - np.abs(x - w / 2) / (w / 2)) * 0.96
    side = np.minimum(x, w - 1 - x)
    d = np.minimum(side - 3, bot - y)
    k = np.where((d > 7) & (d < 11), k * 0.62, k)
    k = np.where((d >= 11) & (d < 12.4), k * 1.16, k)
    k = np.where(d < 2.2, k * 0.5, k)
    return rgba(c * k[..., None], np.clip(d, 0, 1) * 255)


def pole(w=224, h=28):
    """vara do estandarte com ponteiras de latão"""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    t = (y - h / 2 + 0.5) / 7
    g = np.tile(tx.grain(991, (126, 84, 50), False, 0.4, 1), (1, 3, 1))[:h, :w]
    c = g * (0.45 + np.sqrt(np.clip(1 - t ** 2, 0, 1)) * 0.75)[..., None]
    a = (np.abs(t) < 1) & (x > 12) & (x < w - 13)
    out = np.zeros((h, w, 4))
    out[a, :3], out[a, 3] = np.clip(c, 0, 255)[a], 255
    for cx in (12, w - 13):
        d = np.hypot(x - cx, y - h / 2 + 0.5) / 11
        m = d < 1
        l = np.clip(0.4 + np.sqrt(np.clip(1 - d ** 2, 0, 1)) * 0.6 - (y - h / 2) / 11 * 0.4, 0.2, 1.5)
        out[m, :3], out[m, 3] = np.clip(np.array([214, 168, 88.0]) * l[..., None], 0, 255)[m], 255
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def bar(kind, w=128, h=24):
    y, x = np.mgrid[0:h, 0:w]
    t = y / h
    if kind == "back":
        d = rrect_dist(w, h, 5)
        c = np.array([22, 15, 10.0]) * (0.7 + t * 0.7)[..., None]
        c = np.where((d < 1.6)[..., None], np.array([124, 92, 52.0]) * (0.5 + t * 0.6)[..., None], c)
        return rgba(c, np.clip(d * 255, 0, 255))
    base = {"hp": (94, 168, 66), "hpbad": (196, 62, 44), "prog": (224, 172, 72)}[kind]
    k = 0.72 + np.clip(1 - np.abs(t - 0.28) / 0.28, 0, 1) * 0.5 - np.clip(t - 0.7, 0, 1) * 0.8
    k *= 0.94 + big_noise(w, h, 971, 0.6) * 0.12
    return rgba(np.array(base, float) * k[..., None], np.full((h, w), 255.0))


def wax_seal(S=128, k=0):
    """lacre de cera com o castelo carimbado (branco: o jogo tinge)"""
    y, x = np.mgrid[0:S, 0:S] - S / 2 + 0.5
    ang, d = np.arctan2(y, x), np.hypot(x, y)
    edge = S * 0.44 + np.sin(ang * 5 + 1) * 2.4 + np.sin(ang * 9) * 1.4
    m = Image.new("L", (S, S), 0)
    dr = ImageDraw.Draw(m)
    if k:
        q = int(S * 0.5)
        m.paste(brasoes.silhueta(k, q, 0.0), ((S - q) // 2, (S - q) // 2))
    else:
        tx.castle_shape(dr, S / 2, S / 2, S * 0.19, 255, 1)
    dr.ellipse([S * 0.18, S * 0.18, S * 0.82, S * 0.82], outline=200, width=3)
    st = np.array(m.filter(ImageFilter.GaussianBlur(1.3)), float) / 255
    h = np.clip((edge - d) / 8, 0, 1) * 1.6 - st * 0.6 + np.clip((d - S * 0.34) / 6, 0, 1) * 0.5
    gy, gx = np.gradient(h)
    k = np.clip(0.86 - (gy * -1 + gx * -0.6) * 1.6, 0.42, 1.5)
    return rgba(np.array([238, 234, 230.0]) * k[..., None], np.clip((edge - d) * 160, 0, 255))


def ring(S=128):
    y, x = np.mgrid[0:S, 0:S] - S / 2 + 0.5
    d = np.hypot(x, y) / (S / 2)
    a = np.exp(-((d - 0.84) / 0.06) ** 2)
    return rgba(np.full((S, S, 3), 255.0), a * 255)


# ------------------------------------------------------------------ telas inteiras

def paper(S=1024, seed=11):
    """pergaminho: fibras, manchas e nuvens de cor; uma folha grande só"""
    a, b, f = tx.noise(seed, 1.9, S=S), tx.noise(seed + 1, 1.2, S=S), tx.noise(seed + 2, 0.4, S=S)
    fib = tx.noise(seed + 3, 0.7, 1.0, 9.0, S=S)
    c = np.array([233, 216, 178.0]) * (0.86 + a * 0.13 + b * 0.04 + (f - 0.5) * 0.045 + (fib - 0.5) * 0.035)[..., None]
    st = np.clip((tx.noise(seed + 4, 2.3, S=S) - 0.6) * 1.1, 0, 0.3)
    c = c * (1 - st[..., None]) + np.array([206, 172, 120.0]) * st[..., None]
    r = np.random.default_rng(seed)
    for _ in range(260):
        x, y = r.integers(0, S, 2)
        c[y:y + 1 + int(r.integers(0, 2)), x:x + 1 + int(r.integers(0, 3))] *= 0.8
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8))


def table(W=1536, H=1024):
    """a mesa de guerra vista de cima: tampo de carvalho, borda de ferro, mapa aberto e objetos nos cantos"""
    n = 7
    c = np.zeros((H, W, 3))
    ph = H / n
    r = np.random.default_rng(5)
    for k in range(n):
        g = np.concatenate([tx.grain(1001 + k * 3 + q, (104, 70, 43), False, 0.46, 2) * (0.92 + q * 0.12) for q in range(2)], 1)
        j = int(r.integers(40, 216))
        g = np.roll(g, j - 128, 1)
        for cut in (j, (j + 128) % 256):
            g[:, cut:cut + 1] *= 0.35
        im = Image.fromarray(np.clip(g, 0, 255).astype(np.uint8)).resize((W, int(ph) + 2), Image.LANCZOS)
        y0 = int(k * ph)
        h = min(int(ph) + 2, H - y0)
        c[y0:y0 + h] = np.array(im, float)[:h] * (0.9 + r.random() * 0.2)
        c[y0:y0 + 3] *= 0.32
        c[y0 + 3:y0 + 5] *= 1.18
    c *= (0.84 + big_noise(W, H, 1031, 1.8) * 0.3)[..., None]
    d = dist_edge(W, H)
    c *= (0.58 + np.clip(d / 260, 0, 1) * 0.46)[..., None]
    im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).convert("RGBA")
    # cinta de ferro com cravos em volta do tampo
    ir = tile("iron", W, H) * 0.9
    m = (d < 26) & (d > 2)
    k = np.clip(0.8 + np.sin(np.clip(d / 26, 0, 1) * math.pi) * 0.5, 0.4, 1.4)
    fr = rgba(ir * k[..., None], np.where(m, 255, np.where(d <= 2, 255, np.clip(1 - (d - 26) / 14, 0, 1) * 170)))
    a = np.array(fr)
    a[(d <= 2) | (d >= 26), :3] = 8
    im.alpha_composite(Image.fromarray(a, "RGBA"))
    pts = [(x, y) for x in range(60, W - 40, 96) for y in (14, H - 14)] + [(x, y) for y in range(90, H - 60, 96) for x in (14, W - 14)]
    rivets(im, pts, 7)
    return im.convert("RGB")


def book(W=1536, H=1024):
    """livro aberto: capa de couro, bloco de folhas e duas páginas curvando para a lombada"""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cov = leather(256, False, (94, 46, 30), False, 18)
    L = np.array(cov, float)
    n = big_noise(W, H, 1101, 1.3)
    d = rrect_dist(W, H, 26)
    ck = np.clip(0.8 + np.abs(big_noise(W, H, 1102, 1.0) - 0.5) * 6, 0.8, 1)
    c = np.array([98, 48, 31.0]) * ((0.7 + n * 0.4) * ck * np.clip(bevel_light(W, H, d, 14), 0.5, 1.6))[..., None]
    c = np.where(((d > 13) & (d <= 15.4))[..., None], np.array([206, 160, 82.0]), c)
    im.alpha_composite(rgba(c, np.clip(d * 255, 0, 255)))
    # cantoneiras de latão
    dr = ImageDraw.Draw(im)
    for sx in (0, 1):
        for sy in (0, 1):
            q = [(0, 6), (6, 0), (92, 0), (74, 26), (26, 74), (0, 92)]
            P = [((W - 1 - a) if sx else a, (H - 1 - b) if sy else b) for a, b in q]
            dr.polygon(P, fill=(176, 134, 66, 255), outline=(70, 48, 22, 255))
            q = [(10, 12), (12, 10), (66, 10), (56, 20), (20, 56), (10, 66)]
            P = [((W - 1 - a) if sx else a, (H - 1 - b) if sy else b) for a, b in q]
            dr.polygon(P, fill=(214, 172, 96, 255))
    # bloco de folhas: várias bordas escalonadas
    m = 34
    for k in range(9):
        o = m + k * 2.2
        g = 178 + (k % 3) * 22
        dr.rounded_rectangle([o, o + 2, W - o, H - o + 6 - k], 8, fill=(int(g), int(g * 0.9), int(g * 0.72), 255))
    # páginas
    pw, ph = W // 2 - m - 20, H - m * 2 - 18
    P = np.array(paper(1024, 41), float)
    P = np.tile(P, (2, 2, 1))
    for s in (0, 1):
        pg = P[60 + s * 300:60 + s * 300 + ph, 40 + s * 200:40 + s * 200 + pw].copy()
        x = np.arange(pw) / pw
        t = x if s else 1 - x          # 0 na lombada
        curve = 0.5 + 0.5 * np.clip(t / 0.12, 0, 1) ** 0.6
        curve = np.where(t > 0.12, 1.0 + 0.045 * np.exp(-((t - 0.24) / 0.1) ** 2), curve)
        pg *= curve[None, :, None]
        dd = dist_edge(pw, ph)
        pg *= (0.9 + np.clip(dd / 40, 0, 1) * 0.1)[..., None]
        im.paste(Image.fromarray(np.clip(pg, 0, 255).astype(np.uint8)), (W // 2 - pw if not s else W // 2, m + 9))
    dr.line([(W // 2, m + 9), (W // 2, m + 9 + ph)], fill=(60, 40, 22, 255), width=3)
    return im


def scroll(W=1024, H=1024):
    """rolo de pergaminho: cilindros em cima e embaixo com pontas torneadas"""
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    R = 92                      # altura de cada rolo
    pad = 60
    P = np.array(paper(1024, 61), float)[:H - R, :W - pad * 2]
    hh, ww = P.shape[:2]
    y, x = np.mgrid[0:hh, 0:ww]
    P *= (0.72 + np.clip(np.minimum(y, hh - 1 - y) / 70, 0, 1) * 0.28)[..., None]
    n = big_noise(ww, hh, 1201, 1.0)
    e = np.minimum(x, ww - 1 - x) - 5 - (n - 0.5) * 9
    P *= (0.82 + np.clip(e / 26, 0, 1) * 0.18)[..., None]
    im.paste(rgba(P, np.clip(e, 0, 1) * 255), (pad, R // 2))
    wood = np.tile(tx.grain(1211, (122, 80, 47), False, 0.46, 1), (1, 9, 1))
    for top in (1, 0):
        y0 = 0 if top else H - R
        t = np.arange(R) / R
        k = 0.34 + np.sin(t * math.pi) ** 0.8 * 0.92
        roll = np.array(paper(1024, 63), float)[200:200 + R, :W - pad * 2 + 18] * (k * 1.02)[:, None, None]
        # espiral aparecendo na ponta do papel enrolado
        rr = Image.fromarray(np.clip(roll, 0, 255).astype(np.uint8)).convert("RGBA")
        sh = Image.new("RGBA", (W, 40), (0, 0, 0, 0))
        a = np.zeros((40, W))
        a[:, pad:W - pad] = np.linspace(150, 0, 40)[:, None] if top else np.linspace(0, 150, 40)[:, None]
        sh = rgba(np.zeros((40, W, 3)), a)
        im.alpha_composite(sh, (0, R - 4 if top else y0 - 36))
        # vara de madeira com bolas nas pontas
        rod = wood[:34, :W] * (0.4 + np.sin(np.arange(34) / 34 * math.pi) * 0.85)[:, None, None]
        im.paste(Image.fromarray(np.clip(rod, 0, 255).astype(np.uint8)).convert("RGBA").crop((0, 0, W - 40, 34)), (20, y0 + R // 2 - 17))
        im.alpha_composite(rr, (pad - 9, y0))
        for cx in (26, W - 26):
            q = 30
            yy, xx = np.mgrid[-q:q, -q:q]
            rd = np.hypot(xx, yy) / q
            nz = np.sqrt(np.clip(1 - rd ** 2, 0, 1))
            li = np.clip(0.35 + nz * 0.5 - yy / q * 0.45 - xx / q * 0.2, 0.2, 1.6)
            b = np.array([138, 90, 52.0]) * li[..., None]
            b = np.where(((np.abs(xx) < 4))[..., None], np.array([206, 162, 84.0]) * li[..., None], b)
            im.alpha_composite(rgba(b, np.clip((1 - rd) * q, 0, 1) * 255), (cx - q, y0 + R // 2 - q))
    return im


# ------------------------------------------------------------------ ícones gravados em metal

GOLD, STEEL, RED, GREEN, WOOD, PAPER_, DARK, BLUE = ((228, 182, 92), (196, 202, 212), (204, 62, 48), (112, 186, 82),
                                                     (166, 116, 70), (236, 222, 188), (54, 40, 30), (96, 146, 204))


class Pen:
    """prancheta de 24x24 em supersample; no fim ganha contorno, luz e volume de metal batido"""

    def __init__(self):
        self.u = 16
        self.im = Image.new("RGBA", (24 * self.u, 24 * self.u), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def P(self, pts, c=GOLD):
        self.d.polygon([(x * self.u, y * self.u) for x, y in pts], fill=c + (255,))
        return self

    def L(self, pts, w=2, c=GOLD):
        u = self.u
        self.d.line([(x * u, y * u) for x, y in pts], fill=c + (255,), width=int(w * u), joint="curve")
        for x, y in (pts[0], pts[-1]):
            self.d.ellipse([(x - w / 2) * u, (y - w / 2) * u, (x + w / 2) * u, (y + w / 2) * u], fill=c + (255,))
        return self

    def E(self, x, y, r, c=GOLD, w=None, ry=None):
        u = self.u
        b = [(x - r) * u, (y - (ry or r)) * u, (x + r) * u, (y + (ry or r)) * u]
        if w:
            self.d.ellipse(b, outline=c + (255,), width=int(w * u))
        else:
            self.d.ellipse(b, fill=c + (255,))
        return self

    def R(self, x0, y0, x1, y1, c=GOLD, r=0):
        u = self.u
        self.d.rounded_rectangle([x0 * u, y0 * u, x1 * u, y1 * u], r * u, fill=c + (255,))
        return self

    def A(self, x, y, r, a0, a1, w=2, c=GOLD):
        u = self.u
        self.d.arc([(x - r) * u, (y - r) * u, (x + r) * u, (y + r) * u], a0, a1, fill=c + (255,), width=int(w * u))
        return self

    def cut(self):
        """o que vier agora apaga"""
        self._c = self.im
        self.im = Image.new("RGBA", self._c.size, (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        return self

    def uncut(self):
        m = self.im.split()[3]
        a = np.array(self._c)
        a[..., 3] = np.where(np.array(m) > 128, 0, a[..., 3])
        self.im = Image.fromarray(a, "RGBA")
        self.d = ImageDraw.Draw(self.im)
        return self

    def done(self, S=64):
        a = np.array(self.im, float)
        al = self.im.split()[3]
        h = np.array(al.filter(ImageFilter.GaussianBlur(self.u * 0.5)), float) / 255 + np.array(al.filter(ImageFilter.GaussianBlur(self.u * 1.1)), float) / 255
        # relevo também entre as cores de dentro
        lum = np.array(self.im.convert("L").filter(ImageFilter.GaussianBlur(self.u * 0.35)), float) / 255
        gy, gx = np.gradient(h * 1.0 + lum * 0.7)
        k = np.clip(1 + (gy * 1.0 + gx * 0.6) * self.u * 1.1, 0.5, 1.6)
        y = np.mgrid[0:a.shape[0], 0:a.shape[1]][0] / a.shape[0]
        k *= 1.14 - y * 0.32
        n = np.array(Image.fromarray((tx.noise(77, 0.8) * 255).astype(np.uint8)).resize(al.size), float) / 255
        k *= 0.94 + n * 0.12
        top = rgba(a[..., :3] * k[..., None], a[..., 3])
        o = al.filter(ImageFilter.MaxFilter(int(self.u * 1.4) | 1)).filter(ImageFilter.GaussianBlur(self.u * 0.16))
        out = Image.new("RGBA", self.im.size, (22, 14, 8, 0))
        out.putalpha(o.point(lambda v: int(v * 0.94)))
        sh = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        sh.putalpha(o.filter(ImageFilter.GaussianBlur(self.u * 0.6)).point(lambda v: int(v * 0.5)))
        r = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        r.alpha_composite(sh, (0, int(self.u * 0.5)))
        r.alpha_composite(out)
        r.alpha_composite(top)
        return r.resize((S, S), Image.LANCZOS)


def sword(p, x0, y0, x1, y1, c=STEEL):
    dx, dy = x1 - x0, y1 - y0
    l = math.hypot(dx, dy)
    ux, uy = dx / l, dy / l
    nx, ny = -uy, ux
    g = 5.2
    gx, gy = x0 + ux * g, y0 + uy * g
    w = 1.15
    p.P([(gx + nx * w, gy + ny * w), (x1 - ux * 2 + nx * w * 0.8, y1 - uy * 2 + ny * w * 0.8), (x1, y1), (x1 - ux * 2 - nx * w * 0.8, y1 - uy * 2 - ny * w * 0.8), (gx - nx * w, gy - ny * w)], c)
    p.L([(x0 + ux, y0 + uy), (gx, gy)], 1.4, WOOD)
    p.L([(gx + nx * 3, gy + ny * 3), (gx - nx * 3, gy - ny * 3)], 1.5, GOLD)
    p.E(x0 + ux * 0.4, y0 + uy * 0.4, 1.3, GOLD)


def shield(p, x=12, y=12, s=1.0, c=STEEL, f=RED):
    def O(q):
        return [(x + a * q * s, y + b * q * s) for a, b in ((-7, -8), (7, -8), (7, 0), (5, 5), (0, 9), (-5, 5), (-7, 0))]
    p.P(O(1), c)
    p.P(O(0.78), f)
    return p


def keep(p, x=12, y=13, s=1.0, c=GOLD):
    pts = [(-8, 8), (-8, -5), (-9.4, -5), (-9.4, -10), (-6.6, -10), (-6.6, -7.6), (-4, -7.6), (-4, -10), (-1.4, -10), (-1.4, -7.6), (1.4, -7.6), (1.4, -10), (4, -10), (4, -7.6), (6.6, -7.6), (6.6, -10), (9.4, -10), (9.4, -5), (8, -5), (8, 8)]
    p.P([(x + a * s, y + b * s) for a, b in pts], c)
    p.P([(x + a * s, y + b * s) for a, b in ((-2.6, 8), (-2.6, 2), (0, -1), (2.6, 2), (2.6, 8))], DARK)
    return p


def man(p, x, y, s=1.0, c=GOLD):
    p.E(x, y - 5 * s, 2.7 * s, c)
    p.P([(x - 4.4 * s, y + 5 * s), (x - 4 * s, y), (x - 1.8 * s, y - 1.6 * s), (x + 1.8 * s, y - 1.6 * s), (x + 4 * s, y), (x + 4.4 * s, y + 5 * s)], c)
    return p


def arrow_pts(x0, y0, x1, y1, w, hw, hl):
    dx, dy = x1 - x0, y1 - y0
    l = math.hypot(dx, dy)
    ux, uy = dx / l, dy / l
    nx, ny = -uy, ux
    bx, by = x1 - ux * hl, y1 - uy * hl
    return [(x0 + nx * w, y0 + ny * w), (bx + nx * w, by + ny * w), (bx + nx * hw, by + ny * hw), (x1, y1), (bx - nx * hw, by - ny * hw), (bx - nx * w, by - ny * w), (x0 - nx * w, y0 - ny * w)]


def icons():
    I = {}

    def new(name):
        I[name] = Pen()
        return I[name]
    p = new("pop"); man(p, 8, 12, 0.92, (176, 138, 72)); man(p, 16, 12, 0.92, (176, 138, 72)); man(p, 12, 14.4, 1.14)
    p = new("clock"); p.E(12, 12, 10).E(12, 12, 8, PAPER_); p.L([(12, 12), (12, 6.4)], 1.5, DARK).L([(12, 12), (16, 14)], 1.5, DARK).E(12, 12, 1.3, RED)
    for k in range(12):
        a = k * math.pi / 6
        p.E(12 + math.cos(a) * 6.8, 12 + math.sin(a) * 6.8, 0.5, DARK)
    p = new("attack"); sword(p, 4, 20, 20, 3.6); sword(p, 20, 20, 4, 3.6)
    p = new("stop"); p.P([(8, 2), (16, 2), (22, 8), (22, 16), (16, 22), (8, 22), (2, 16), (2, 8)], RED).R(6, 10, 18, 14, PAPER_, 0.6)
    p = new("build"); p.L([(6, 21), (14, 9)], 2.4, WOOD).P([(8.6, 5), (12, 2), (20, 7.4), (18.6, 9.6), (21.4, 11.6), (19.6, 14), (16.6, 12), (15.4, 12.6)], STEEL)
    p = new("military"); sword(p, 5, 21, 19.6, 3); shield(p, 11, 13, 0.82)
    p = new("back"); p.P([(2, 11), (10, 3.6), (10, 8), (15, 8)] + [(15 + 6 * math.sin(a), 14 - 6 * math.cos(a)) for a in (0.4, 0.9, 1.4, 1.9, 2.4)] + [(16, 20), (12, 20), (12, 16.4), (14.6, 16.4), (16.4, 14.6), (14.6, 12.8), (10, 12.8), (10, 18)])
    p = new("delete"); p.L([(5, 5), (19, 19)], 4, RED).L([(19, 5), (5, 19)], 4, RED)
    p = new("rally"); p.L([(7, 21), (7, 3)], 1.6, WOOD).P([(8, 3), (20, 5), (16.4, 8.4), (20, 12), (8, 12.6)], RED).E(7, 21, 4.4, GOLD, 1.2, 1.8)
    p = new("gate_auto"); keep(p, 12, 13, 1.0, STEEL); p.P(arrow_pts(3, 20, 9.4, 20, 0.9, 2.4, 3)).P(arrow_pts(21, 20, 14.6, 20, 0.9, 2.4, 3))
    p = new("gate_open"); keep(p, 12, 13, 1.0, STEEL); p.P([(9.4, 21), (9.4, 14), (12, 11.6), (14.6, 14), (14.6, 21)], (250, 226, 150))
    p = new("gate_lock"); keep(p, 12, 13, 1.0, STEEL); p.A(12, 15, 2.8, 180, 360, 1.3, GOLD).R(8, 15, 16, 21.6, GOLD, 1).E(12, 17.8, 1.1, DARK).L([(12, 18), (12, 19.8)], 0.8, DARK)
    p = new("idle"); man(p, 9, 15.6, 1.1)
    for x, y, s in ((14.6, 9.6, 1), (18.4, 4.6, 0.8)):
        p.L([(x, y), (x + 3.4 * s, y), (x, y + 3.8 * s), (x + 3.4 * s, y + 3.8 * s)], 1.1 * s, PAPER_)
    keep(new("home"))
    p = new("crown"); p.P([(3, 18), (2, 7), (7.4, 11.4), (12, 4), (16.6, 11.4), (22, 7), (21, 18)]).R(3, 18.6, 21, 21.4, GOLD, 0.8)
    for x, y in ((2, 6.6), (12, 3.6), (22, 6.6)):
        p.E(x, y, 1.5, RED)
    p.E(12, 15, 1.5, RED).E(7.2, 15.6, 1.1, BLUE).E(16.8, 15.6, 1.1, BLUE)
    p = new("skull"); p.E(12, 10, 8.4, PAPER_).R(7.4, 14, 16.6, 20.6, PAPER_, 1.4).E(8.6, 10.8, 2.4, DARK).E(15.4, 10.8, 2.4, DARK).P([(12, 12.6), (13.3, 15.4), (10.7, 15.4)], DARK)
    for x in (10, 12, 14):
        p.L([(x, 18), (x, 20.4)], 0.7, DARK)
    p = new("gear")
    for k in range(8):
        a = k * math.pi / 4
        c, s = math.cos(a), math.sin(a)
        p.P([(12 + c * 6 - s * 2.2, 12 + s * 6 + c * 2.2), (12 + c * 10.6 - s * 1.5, 12 + s * 10.6 + c * 1.5), (12 + c * 10.6 + s * 1.5, 12 + s * 10.6 - c * 1.5), (12 + c * 6 + s * 2.2, 12 + s * 6 - c * 2.2)], STEEL)
    p.E(12, 12, 7.6, STEEL).cut().E(12, 12, 3.4).uncut()
    p = new("book"); p.P([(2, 5), (10.6, 4), (12, 5.4), (13.4, 4), (22, 5), (22, 20), (13.4, 19), (12, 20.4), (10.6, 19), (2, 20)], (138, 62, 40)).P([(3.6, 5.6), (10.4, 5), (11.6, 6.2), (11.6, 18.6), (10.4, 17.6), (3.6, 18.2)], PAPER_).P([(20.4, 5.6), (13.6, 5), (12.4, 6.2), (12.4, 18.6), (13.6, 17.6), (20.4, 18.2)], PAPER_)
    for y in (8.4, 11, 13.6):
        p.L([(5.2, y), (10, y - 0.3)], 0.7, (126, 96, 64)).L([(14, y - 0.3), (18.8, y)], 0.7, (126, 96, 64))
    p = new("map"); p.P([(2, 5), (8, 3), (16, 6), (22, 4), (22, 19), (16, 21), (8, 18), (2, 20)], PAPER_).P([(8, 3), (16, 6), (16, 21), (8, 18)], (214, 194, 150)).L([(5, 15), (8, 12), (12, 14), (15, 10)], 0.9, RED).L([(17, 7.4), (20, 10.4)], 1.1, RED).L([(20, 7.4), (17, 10.4)], 1.1, RED)
    p = new("eye"); p.P([(1, 12), (6, 6.6), (12, 4.8), (18, 6.6), (23, 12), (18, 17.4), (12, 19.2), (6, 17.4)]).P([(3.6, 12), (7, 8.4), (12, 6.8), (17, 8.4), (20.4, 12), (17, 15.6), (12, 17.2), (7, 15.6)], PAPER_).E(12, 12, 4.4, BLUE).E(12, 12, 2.1, DARK).E(13.4, 10.6, 1, PAPER_)
    p = new("flag"); p.L([(6, 21.4), (6, 2.6)], 1.7, WOOD).P([(7, 3.4), (21, 4.6), (17, 8.8), (21, 13), (7, 13.8)], RED).E(6, 2.4, 1.4)
    p = new("check"); p.L([(4, 12.6), (9.6, 18.4), (20, 5.6)], 3.8, GREEN)
    p = new("hourglass"); p.R(5, 2, 19, 4.6, WOOD, 0.6).R(5, 19.4, 19, 22, WOOD, 0.6).P([(7, 4.6), (17, 4.6), (16.4, 8), (12.8, 12), (16.4, 16), (17, 19.4), (7, 19.4), (7.6, 16), (11.2, 12), (7.6, 8)], (206, 220, 228)).P([(8.6, 8), (15.4, 8), (12, 11.8)], GOLD).P([(8, 19.2), (16, 19.2), (12, 14.6)], GOLD)
    p = new("repair"); p.L([(5, 20), (15, 10)], 2.4, WOOD).P([(11, 5), (14, 3), (20.6, 9.6), (18.6, 12.6)], STEEL).L([(19.4, 20), (9.6, 9.4)], 2.4, STEEL).E(7.4, 7, 3.8, STEEL).cut().P([(3, 3), (7, 3.4), (8.2, 7), (4, 7.6)]).uncut()
    p = new("lock"); p.A(12, 9.6, 5, 180, 360, 2.4, STEEL).L([(7.2, 9.6), (7.2, 12)], 2.3, STEEL).L([(16.8, 9.6), (16.8, 12)], 2.3, STEEL).R(4, 11, 20, 22, GOLD, 1.6).E(12, 15.2, 2, DARK).P([(11, 16), (13, 16), (13.6, 19.6), (10.4, 19.6)], DARK)
    shield(new("shield"))
    p = new("range"); p.A(5, 12, 10.5, -70, 70, 2.2, WOOD).L([(8.4, 2.4), (8.4, 21.6)], 0.7, PAPER_).L([(3, 12), (18, 12)], 1.1, WOOD).P([(22.6, 12), (17.4, 9.4), (17.4, 14.6)], STEEL)
    p = new("unload"); p.P([(1.6, 14), (15, 14), (13, 20), (4, 20)], WOOD).L([(8, 14), (8, 4)], 1.2, WOOD).P([(8.8, 4.4), (14, 11.6), (8.8, 11.6)], PAPER_).P(arrow_pts(15, 17, 22.6, 17, 1.1, 3.2, 3.6))
    for n, pts in (("f_line", [(3 + k * 4.5, y) for y in (8, 16) for k in range(5)]), ("f_box", [(6 + k * 4, 5.6 + j * 4.4) for j in range(4) for k in range(4)]), ("f_loose", [(4, 5), (12, 4), (20, 6), (7, 12), (16, 11.6), (3.6, 19), (12, 20), (20, 18.4)])):
        p = new(n)
        for x, y in pts:
            p.E(x, y - 0.7, 1.15).R(x - 1.7, y + 0.5, x + 1.7, y + 2.6, GOLD, 0.8)
    p = new("staff"); shield(p, 12, 12, 1.06, GOLD, (60, 92, 138)); p.P([(12 + math.sin(k * math.pi / 5) * (4.6 if k % 2 == 0 else 1.9), 11.4 - math.cos(k * math.pi / 5) * (4.6 if k % 2 == 0 else 1.9)) for k in range(10)], PAPER_)
    p = new("chat"); p.R(2, 4, 22, 16.6, PAPER_, 3).P([(6, 16), (12, 16), (6, 21.6)], PAPER_)
    for x in (7.4, 12, 16.6):
        p.E(x, 10.4, 1.3, DARK)
    p = new("mute"); p.P([(2, 9), (6, 9), (12, 4), (12, 20), (6, 15), (2, 15)], STEEL).L([(15, 8.6), (21.6, 15.4)], 1.9, RED).L([(21.6, 8.6), (15, 15.4)], 1.9, RED)
    p = new("voice"); p.P([(2, 9), (6, 9), (12, 4), (12, 20), (6, 15), (2, 15)], STEEL).A(12, 12, 5, -50, 50, 1.6).A(12, 12, 8.8, -50, 50, 1.6)
    p = new("goto"); p.P(arrow_pts(2, 12, 15, 12, 2, 5.4, 6)).R(17.4, 3, 21, 21, WOOD, 0.8)
    p = new("bring"); p.P(arrow_pts(12, 1.6, 12, 13, 2, 5.4, 6)).E(12, 18.4, 9, GOLD, 1.8, 3.4)
    p = new("kick"); p.R(3, 2, 13, 22, WOOD, 0.8).E(10.6, 12.4, 1).P(arrow_pts(11, 12, 22.6, 12, 1.5, 4.4, 5.2), RED)
    p = new("ban"); p.L([(4, 21), (13, 11)], 2.5, WOOD).P([(8.6, 7.4), (14, 2), (21.6, 9.6), (16.2, 15)], STEEL).R(12, 19.4, 22.6, 22.4, WOOD, 0.8)
    p = new("freeze")
    for k in range(6):
        a = k * math.pi / 3
        c, s = math.cos(a), math.sin(a)
        p.L([(12, 12), (12 + c * 9.6, 12 + s * 9.6)], 1.5, (170, 214, 240))
        for q in (-0.5, 0.5):
            p.L([(12 + c * 6, 12 + s * 6), (12 + c * 6 + math.cos(a + q) * 3.2, 12 + s * 6 + math.sin(a + q) * 3.2)], 1.1, (170, 214, 240))
    p = new("follow"); man(p, 8.6, 14, 1.2); p.E(17, 8, 4.6, STEEL, 1.6).L([(20.2, 11.4), (22.4, 14)], 1.8, STEEL)
    p = new("feather"); p.P([(3, 21), (7, 10), (13, 4), (21, 2), (19.4, 10), (13.6, 15.6), (7, 17)], PAPER_).L([(3, 21.6), (16, 7)], 1, WOOD)
    p = new("sound"); p.L([(7, 18), (7, 5), (18, 3), (18, 16)], 1.8).E(5, 18.4, 2.9, GOLD, None, 2.3).E(16, 16.4, 2.9, GOLD, None, 2.3)
    p = new("search"); p.E(10, 10, 7, GOLD, 2.2).E(10, 10, 5, (170, 206, 224)).L([(15.4, 15.4), (21, 21)], 3, WOOD)
    p = new("mountain"); p.P([(1, 21), (8.4, 5), (12, 12), (15, 7.6), (23, 21)], (142, 134, 124)).P([(8.4, 5), (5.6, 11), (8, 10), (9.4, 12), (11, 10.2)], PAPER_).P([(15, 7.6), (13, 11.4), (15, 10.8), (16.6, 12.4), (17.8, 12)], PAPER_)
    p = new("lower"); p.P([(1, 21), (8.4, 8), (12, 14), (15, 10.6), (23, 21)], (142, 134, 124)).P(arrow_pts(17.6, 1.6, 17.6, 12.6, 1.5, 4.2, 5), RED)
    p = new("boulder"); p.P([(2, 18), (4, 10), (10, 5), (17, 7), (22, 14), (20.6, 20), (5, 21)], (150, 142, 132)).L([(10, 5.6), (12, 12), (9, 20)], 0.9, (98, 92, 84)).L([(12, 12), (19.6, 12)], 0.9, (98, 92, 84))
    p = new("chest"); p.P([(2, 11), (3, 6), (7, 3.6), (17, 3.6), (21, 6), (22, 11)], WOOD).R(2, 11.4, 22, 20.6, WOOD, 0.8)
    p.R(5, 3.8, 7, 20.6, GOLD).R(17, 3.8, 19, 20.6, GOLD).R(10, 9.4, 14, 14.6, GOLD, 0.6).E(12, 11.8, 0.9, DARK)
    p = new("undo"); p.A(13, 13, 7, 200, 420, 2.6).P([(2, 10.6), (10.6, 7), (9.6, 15.4)])
    p = new("redo"); p.A(11, 13, 7, 120, 340, 2.6).P([(22, 10.6), (13.4, 7), (14.4, 15.4)])
    p = new("dice"); p.P([(12, 2), (21, 7), (21, 17), (12, 22), (3, 17), (3, 7)], PAPER_).P([(12, 12), (21, 7), (21, 17), (12, 22)], (204, 184, 142)).P([(12, 2), (21, 7), (12, 12), (3, 7)], (250, 240, 214))
    p.E(12, 7, 1.5, RED, None, 1).E(6, 12, 1.1, DARK, None, 1.5).E(9, 17, 1.1, DARK, None, 1.5).E(16.5, 14.6, 1.2, DARK, None, 1.6)
    p = new("mirror"); p.L([(12, 2), (12, 22)], 1.2, PAPER_).P([(2, 19), (10, 19), (10, 5)], STEEL).P([(22, 19), (14, 19), (14, 5)], GOLD)
    p = new("smooth"); p.L([(2, 9), (6, 6), (10, 9), (14, 6), (18, 9), (22, 6)], 1.8, STEEL).L([(2, 17), (8, 15.4), (16, 15.4), (22, 17)], 2.2)
    p = new("play"); p.P([(6, 3), (21, 12), (6, 21)], GREEN)
    p = new("folder"); p.P([(2, 5), (9, 5), (11, 7.6), (22, 7.6), (22, 20), (2, 20)], GOLD).P([(4, 10.6), (23, 10.6), (20, 20), (2, 20)], (244, 208, 128))
    p = new("left"); p.P([(17, 3), (17, 21), (5, 12)])
    p = new("right"); p.P([(7, 3), (7, 21), (19, 12)])
    p = new("close"); p.L([(6, 6), (18, 18)], 3, PAPER_).L([(18, 6), (6, 18)], 3, PAPER_)
    p = new("pin"); p.P([(12, 22.6), (6, 12), (18, 12)], RED).E(12, 8.6, 6.8, RED).E(12, 8.6, 2.6, PAPER_)
    # 1.3.0: casa que cresce, dia e noite, missões, vilas, bichos e remédio
    p = new("houseup"); p.P([(1.6, 13), (9, 6.4), (16.4, 13)], (178, 84, 50)).R(3.4, 12.6, 14.6, 21.6, (222, 204, 166), 0.4).R(7.4, 15.6, 10.8, 21.6, WOOD, 0.3).L([(3.4, 17), (7, 17)], 0.8, WOOD).L([(11, 17), (14.6, 17)], 0.8, WOOD).P([(19, 2), (23.4, 8), (20.8, 8), (20.8, 16), (17.2, 16), (17.2, 8), (14.6, 8)], GREEN)
    p = new("moon"); p.E(11, 12, 9.4, (226, 230, 244)).cut().E(15.6, 9.6, 7.8).uncut().P([(18, 3.4), (18.9, 5.6), (21.2, 6.4), (18.9, 7.2), (18, 9.4), (17.1, 7.2), (14.8, 6.4), (17.1, 5.6)], GOLD).E(20.4, 13.4, 0.9, GOLD)
    p = new("sun")
    for k in range(8):
        a = k * math.pi / 4
        c, s = math.cos(a), math.sin(a)
        p.P([(12 + c * 11, 12 + s * 11), (12 + c * 6.4 - s * 1.7, 12 + s * 6.4 + c * 1.7), (12 + c * 6.4 + s * 1.7, 12 + s * 6.4 - c * 1.7)], (246, 190, 70))
    p.E(12, 12, 5.6, (252, 214, 104))
    p = new("quest"); p.R(5, 3.4, 18.4, 20.6, PAPER_, 0.8).E(5.4, 5, 2.2, (214, 194, 150)).E(18, 19.4, 2.2, (214, 194, 150))
    for y in (8, 11.2, 14.4):
        p.L([(8, y), (15.6, y)], 0.9, (126, 96, 64))
    p.E(17.4, 15.4, 3.4, RED).E(17.4, 15.4, 1.5, (236, 120, 96))
    p = new("village"); p.P([(1, 14), (6.6, 8.4), (12.2, 14)], (204, 168, 92)).R(2.6, 13.6, 10.6, 20.6, (222, 204, 166), 0.3).R(5.4, 16, 7.8, 20.6, WOOD, 0.2).P([(10, 11.6), (16.4, 4.6), (23, 11.6)], (204, 168, 92)).R(12, 11, 21, 20.6, (222, 204, 166), 0.3).R(15, 14.4, 18, 20.6, WOOD, 0.2).L([(16.4, 5), (16.4, 1.2)], 0.9, WOOD).P([(16.8, 1.2), (21, 2), (16.8, 3.4)], RED)
    p = new("paw"); p.P([(12, 11), (17, 15.4), (16.4, 20), (12, 18.8), (7.6, 20), (7, 15.4)], (186, 142, 96)).E(4.8, 11.4, 2.3, (186, 142, 96), None, 3).E(9.2, 6.8, 2.4, (186, 142, 96), None, 3.2).E(14.8, 6.8, 2.4, (186, 142, 96), None, 3.2).E(19.2, 11.4, 2.3, (186, 142, 96), None, 3)
    p = new("heal"); p.P([(9, 2.6), (15, 2.6), (15, 9), (21.4, 9), (21.4, 15), (15, 15), (15, 21.4), (9, 21.4), (9, 15), (2.6, 15), (2.6, 9), (9, 9)], RED)
    p = new("trophy"); p.A(6, 7.4, 3.6, 90, 270, 1.5).A(18, 7.4, 3.6, -90, 90, 1.5).P([(5.6, 2.6), (18.4, 2.6), (17.4, 10), (14, 13.4), (10, 13.4), (6.6, 10)]).R(10.8, 13, 13.2, 17.6, GOLD, 0.3).P([(7, 21.6), (8.4, 17.4), (15.6, 17.4), (17, 21.6)], WOOD)
    # tecnologias
    p = new("T_gunpowder"); p.P([(6, 6), (18, 6), (20, 13.6), (18, 21.6), (6, 21.6), (4, 13.6)], WOOD).L([(5, 9.6), (19, 9.6)], 1.4, STEEL).L([(5, 17.8), (19, 17.8)], 1.4, STEEL).E(12, 13.7, 2.4, DARK).L([(12, 6), (13, 3.4), (16, 3)], 1, PAPER_).P([(18.6, 0.8), (19.4, 2.6), (21.6, 3.2), (19.4, 4), (18.6, 6), (17.8, 4), (15.8, 3.2), (17.8, 2.6)], (255, 176, 70))
    p = new("T_medicine"); p.P([(10, 2.4), (14, 2.4), (14, 8), (19, 17.6), (17.6, 21.6), (6.4, 21.6), (5, 17.6), (10, 8)], (206, 224, 226)).P([(8, 14), (16, 14), (18, 18), (17, 20.6), (7, 20.6), (6, 18)], (112, 168, 82)).R(9, 1.4, 15, 3.6, WOOD, 0.6).L([(12, 15.4), (12, 19.4)], 1.4, PAPER_).L([(10, 17.4), (14, 17.4)], 1.4, PAPER_)
    p = new("T_wheelbarrow"); p.P([(6, 6), (21, 6), (17.6, 14), (9, 14)], WOOD).L([(2, 5), (9, 14)], 1.5, WOOD).L([(14, 14), (16, 19)], 1.5, WOOD).E(7.4, 17.4, 4, STEEL, 1.6).E(7.4, 17.4, 1)
    p = new("T_masonry")
    for j in range(4):
        for k in range(3):
            o = 3.4 if j % 2 else 0
            x0, x1 = max(2, 2 + k * 7 - o), min(22, 8.4 + k * 7 - o + (3 if j % 2 and k == 2 else 0))
            p.R(x0, 4 + j * 4.2, x1, 7.6 + j * 4.2, (186, 180, 166), 0.4)
    p = new("T_axe"); p.L([(6, 21), (14, 6)], 2.2, WOOD).P([(11, 3), (19, 2), (22, 9), (19.6, 13), (13.6, 10.4)], STEEL)
    p = new("T_saw"); p.P([(2, 8), (18, 8), (18, 13.6)] + [(17 - k, 13.6 if k % 2 == 0 else 11.8) for k in range(15)], STEEL).P([(17, 6), (22, 6), (22, 15), (17, 15)], WOOD).cut().R(18.6, 8, 20.6, 13, GOLD, 0.6).uncut()
    p = new("T_picks"); p.L([(12, 22), (12, 5)], 2.1, WOOD).P([(2, 11), (7, 5.6), (12, 3.8), (17, 5.6), (22, 11), (17, 8.2), (12, 7.4), (7, 8.2)], STEEL)
    p = new("T_shaft"); p.P([(2, 21), (4, 8), (12, 2), (20, 8), (22, 21)], (134, 126, 118)).P([(6.6, 21), (6.6, 11), (12, 7.6), (17.4, 11), (17.4, 21)], DARK).L([(6.6, 21), (6.6, 11)], 1.6, WOOD).L([(17.4, 21), (17.4, 11)], 1.6, WOOD).L([(5.4, 10.6), (18.6, 10.6)], 1.8, WOOD)
    p = new("T_plough"); p.L([(2, 6), (10, 9), (19, 13)], 2, WOOD).P([(13, 10), (20, 13.6), (16, 20.6), (10.6, 14.4)], STEEL).L([(2, 21), (22, 21)], 1.4, (126, 88, 54)).E(5.4, 17, 3, WOOD, 1.4)
    p = new("T_forging"); p.P([(2, 10), (20, 10), (20, 13), (15, 14), (14.6, 17), (17.6, 20), (17.6, 22), (5.6, 22), (5.6, 20), (8.6, 17), (8, 14), (4, 13)], STEEL).P([(8, 7.8), (18, 5.8), (18.4, 7.8), (8.4, 9.6)], (250, 130, 50))
    p = new("T_forging2"); p.P([(2, 13), (20, 13), (20, 15.6), (15, 16.4), (17, 20), (17, 22), (6, 22), (6, 20), (8, 16.4), (4, 15.6)], STEEL); sword(p, 22, 2, 5, 11, (255, 176, 90))
    p = new("T_fletching"); p.L([(4, 20), (19, 5)], 1.1, WOOD).P([(22, 2), (20.6, 7), (17, 3.4)], STEEL).P([(3, 16), (7, 12.6), (8, 16.4), (4.4, 19.6)], RED).P([(8, 21), (11.4, 17), (7.8, 16.4), (4.6, 19.8)], RED)
    p = new("T_mail"); p.P([(7, 3), (17, 3), (22, 7.6), (19, 11.4), (17.6, 10), (17.6, 21), (6.4, 21), (6.4, 10), (5, 11.4), (2, 7.6)], STEEL)
    for j in range(7):
        for k in range(6):
            p.E(7.6 + k * 1.8 + (j % 2) * 0.9, 6 + j * 2.1, 0.75, (104, 110, 122), 0.4)
    p = new("T_plate"); p.P([(6, 3), (10, 4.6), (14, 4.6), (18, 3), (21.6, 8), (18.4, 10.6), (17.6, 17), (12, 21.6), (6.4, 17), (5.6, 10.6), (2.4, 8)], STEEL).L([(12, 6), (12, 20)], 0.9, (126, 132, 144)).L([(7.4, 14), (16.6, 14)], 0.8, GOLD)
    p = new("T_barding"); p.P([(5, 22), (6, 14), (4.6, 9), (8, 5), (8.4, 1.8), (11, 4.4), (15, 6), (20.4, 11.6), (19.6, 15), (16.4, 14.8), (13.6, 13.4), (13.4, 16), (16, 19), (16.4, 22)], WOOD).P([(8.6, 5.4), (15, 6.6), (19, 10.8), (14, 11.6), (9, 9.6)], STEEL).E(12.6, 8.4, 0.9, DARK)
    p = new("T_arrowslits"); p.R(3, 2, 21, 22, (170, 164, 150), 0.6).R(10.6, 4, 13.4, 20, DARK, 0.4).R(7.4, 10.8, 16.6, 13.2, DARK, 0.4)
    p = new("T_shields"); shield(p, 12, 12, 1.08, STEEL, (70, 104, 160)); p.L([(12, 3), (12, 20)], 1.3, PAPER_).L([(5.6, 9), (18.4, 9)], 1.3, PAPER_)
    # campo de trigo em fileiras, com quem trabalha nele: dois, depois três
    def field(p):
        p.P([(1, 21.6), (4, 14.6), (20, 14.6), (23, 21.6)], (150, 108, 62))
        for k in range(5):
            x0 = 2.6 + k * 4.2
            p.L([(x0 + 1.4, 15.2), (x0, 21.2)], 1.5, GOLD)
        return p
    p = field(new("T_rotation")); man(p, 8, 9.4, 0.86, PAPER_); man(p, 16, 9.4, 0.86, PAPER_)
    p = field(new("T_openfield")); man(p, 5, 9.6, 0.72, PAPER_); man(p, 12, 8.6, 0.72, PAPER_); man(p, 19, 9.6, 0.72, PAPER_)
    # muda: tronco fino e copa nova, com um broto ao lado
    LEAF, LEAF2 = (88, 160, 70), (128, 196, 92)
    p = new("T_nursery"); p.P([(2, 21.6), (5, 18.6), (19, 18.6), (22, 21.6)], (150, 108, 62)).L([(10, 19), (10, 11)], 1.8, WOOD)
    p.E(10, 8.6, 5.6, LEAF).E(8.4, 7.2, 2.4, LEAF2).L([(17.6, 19), (17.6, 14.6)], 1.2, (96, 150, 70)).E(16.2, 14, 1.9, LEAF2, None, 1.1).E(19, 13.2, 1.9, LEAF2, None, 1.1)
    # rocha aberta com veio de ferro e ouro, e a picareta
    p = new("T_prospect"); p.P([(2, 21), (3.6, 11), (9, 6), (16, 7.6), (21.6, 13), (22, 21)], (142, 134, 124))
    p.L([(5, 18), (9, 13.6), (13.6, 14.6), (18, 11)], 1.6, (214, 176, 96)).E(9, 13.6, 1.3, GOLD).E(15.6, 13.2, 1.1, (230, 232, 236))
    p.L([(14, 2), (21.6, 9.6)], 1.7, WOOD).P([(15.6, 1.6), (20.4, 2.6), (22.4, 7)], STEEL)
    # 1.4: comércio, presente e as tecnologias novas
    p = new("trade"); p.L([(12, 3), (12, 19)], 1.7, WOOD).R(7, 19, 17, 21.6, WOOD, 0.8).L([(3.6, 6.6), (20.4, 6.6)], 1.6, GOLD).E(12, 3.4, 1.6, GOLD)
    for x, y in ((4.2, 14.6), (19.8, 14.6)):
        p.L([(x, 6.8), (x - 3, y - 1)], 0.6, PAPER_).L([(x, 6.8), (x + 3, y - 1)], 0.6, PAPER_).P([(x - 3.8, y - 1), (x + 3.8, y - 1), (x + 2.4, y + 1.8), (x - 2.4, y + 1.8)], GOLD)
    p = new("gift"); p.R(3.4, 10.6, 20.6, 21.6, WOOD, 0.6).R(2.2, 7, 21.8, 11, WOOD, 0.6).R(10.4, 7, 13.6, 21.6, RED, 0.2).E(8.4, 4.8, 3.2, RED, 1.5, 2.3).E(15.6, 4.8, 3.2, RED, 1.5, 2.3).E(12, 6.2, 1.6, RED)
    # recrutamento: a trompa que chama e quem atende
    p = new("T_levy"); man(p, 6.4, 16, 0.92, (176, 138, 72)); man(p, 17.6, 16, 0.92, (176, 138, 72)); man(p, 12, 17, 1.02); p.P([(3, 2.6), (15, 3.4), (21, 1), (21, 9), (15, 6.8), (3, 5.2)], PAPER_).L([(15, 3.2), (15, 7)], 1, GOLD).L([(4, 2.6), (4, 5.2)], 1, GOLD)
    # arco longo e flecha pronta
    p = new("T_longbow"); p.A(2, 12, 13, -58, 58, 1.9, WOOD).L([(8.9, 1.4), (6, 12), (8.9, 22.6)], 0.7, PAPER_).L([(6, 12), (20, 12)], 1.1, (206, 164, 104)).P([(23, 12), (18.6, 9.8), (18.6, 14.2)], STEEL).P([(5, 9.8), (9, 11.6), (9, 12.4), (5, 14.2)], RED)
    # ferradura com os cravos
    p = new("T_horseshoes"); p.A(12, 11, 8.4, 130, 410, 4.4, STEEL).R(4, 16.4, 9.4, 20.4, STEEL, 0.8).R(14.6, 16.4, 20, 20.4, STEEL, 0.8)
    for a in (150, 195, 240, 300, 345, 390):
        p.E(12 + 6.3 * math.cos(math.radians(a)), 11 + 6.3 * math.sin(math.radians(a)), 0.95, DARK)
    # cabeça de aríete com cintas
    p = new("T_ironram"); p.R(1.6, 8, 15, 16, WOOD, 0.6).R(3.6, 7.2, 6.2, 16.8, STEEL, 0.4).R(9.2, 7.2, 11.8, 16.8, STEEL, 0.4).P([(14, 6.6), (18, 7.4), (22.6, 10), (22.6, 14), (18, 16.6), (14, 17.4)], STEEL).E(17, 12, 1.4, (120, 126, 138)).L([(5, 7), (5, 2)], 1, PAPER_).L([(10.4, 7), (10.4, 2)], 1, PAPER_)
    # aço fino: lâmina clara com o brilho do fio
    p = new("T_steel"); sword(p, 3.4, 20.6, 19.4, 4.6, (226, 234, 246)); p.P([(18.6, 13), (19.6, 16), (22.6, 17), (19.6, 18), (18.6, 21), (17.6, 18), (14.6, 17), (17.6, 16)], PAPER_).P([(7, 2.4), (7.7, 4.4), (9.7, 5.1), (7.7, 5.8), (7, 7.8), (6.3, 5.8), (4.3, 5.1), (6.3, 4.4)], PAPER_)
    # porões: casco cortado com a carga dentro
    p = new("T_holds"); p.L([(12, 9), (12, 1.6)], 1.3, WOOD).P([(12.8, 1.8), (19.4, 5), (12.8, 7.6)], PAPER_).P([(1.4, 9.6), (22.6, 9.6), (19.4, 20), (16, 22), (8, 22), (4.6, 20)], WOOD).P([(4.4, 11.8), (19.6, 11.8), (17.2, 19), (6.8, 19)], DARK).R(7, 14.6, 11, 18.8, GOLD, 0.4).R(12, 14.6, 16, 18.8, GOLD, 0.4).R(9.6, 12.2, 13.4, 14.8, (206, 164, 104), 0.4)
    # canhão saindo da portinhola
    p = new("T_shipguns"); p.R(1.6, 3, 11, 21, WOOD, 0.4)
    for y in (7.4, 12, 16.6):
        p.L([(1.8, y), (10.8, y)], 0.5, (112, 76, 44))
    p.R(4, 7.4, 12, 16.6, DARK, 0.3).P([(5.6, 9), (18, 9.8), (18, 14.2), (5.6, 15)], STEEL).R(17, 8.8, 20, 15.2, STEEL, 0.6).E(22, 12, 1.2, (250, 170, 70)).R(3, 4.6, 12.6, 7.2, RED, 0.3)
    # cunhagem: pilha de moedas e o cunho
    p = new("T_coinage")
    for k in range(4):
        p.E(8, 20 - k * 2.7, 6.4, (180, 134, 52), None, 2.5).E(8, 19.2 - k * 2.7, 6.4, GOLD, None, 2.4)
    p.E(17.2, 16.6, 5.4, (180, 134, 52)).E(17.2, 16.6, 4.2, GOLD).P([(14.6, 18.6), (14.4, 15), (16, 16.4), (17.2, 14), (18.4, 16.4), (20, 15), (19.8, 18.6)], (150, 104, 36)).R(14.8, 2, 19.6, 8.6, STEEL, 0.5).P([(14.8, 8.4), (19.6, 8.4), (18.6, 10.4), (15.8, 10.4)], STEEL)
    # guilda: carroça coberta
    p = new("T_guild"); p.P([(3, 13), (3.6, 6.4), (7, 3.4), (15, 3.4), (18.4, 6.4), (19, 13)], PAPER_).A(11, 12, 7.8, 200, 340, 0.6, (176, 156, 112)).R(1.6, 12.6, 20.6, 16.4, WOOD, 0.5).L([(20, 14.6), (23, 13)], 1.2, WOOD)
    for x in (6, 16):
        p.E(x, 17.6, 4.3, WOOD, 1.5).L([(x - 3, 17.6), (x + 3, 17.6)], 0.8, WOOD).L([(x, 14.6), (x, 20.6)], 0.8, WOOD).E(x, 17.6, 1.2, GOLD)
    # rede com o peixe
    p = new("T_nets"); p.P([(2, 12), (6.4, 8), (13, 7.4), (18, 11), (22.4, 7.4), (21.4, 12), (22.4, 16.6), (18, 13), (13, 16.6), (6.4, 16)], STEEL).E(6, 11.2, 0.9, DARK).L([(9.4, 9.6), (9.4, 14.4)], 0.6, (120, 126, 138))
    for k in range(5):
        p.L([(1.6 + k * 5.2, 2.4), (min(22.4, 1.6 + k * 5.2 + 5.2 * 2), 21.4)], 0.55, PAPER_).L([(22.4 - k * 5.2, 2.4), (max(1.6, 22.4 - k * 5.2 - 10.4), 21.4)], 0.55, PAPER_)
    p.L([(1.6, 2.4), (22.4, 2.4)], 1.4, WOOD)
    for x in (3, 9, 15, 21):
        p.E(x, 21.6, 1.1, (120, 126, 138))
    out = {}
    for k, v in I.items():
        out[("t_" + k[2:]) if k.startswith("T_") else "i_" + k] = v.done()
    return out


# ------------------------------------------------------------------ retratos 3D

def shot(tris, A, eye, ct, r, S, fov=30, lum=1.12):
    import render
    e = np.array(eye, float)
    e /= np.linalg.norm(e)
    cam = render.Cam(np.array(ct, float) + e * r / math.tan(math.radians(fov / 2)), ct, fov, S * 3, S * 3)
    a = render.render(tris, cam, A, (255, 0, 255))
    m = np.abs(a - np.array([255, 0, 255])).sum(2) > 2
    # sangra a cor para fora do recorte antes de reduzir, senão sobra um halo rosa
    rgb = np.where(m[..., None], a, 0)
    im = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), m * 255.0]).astype(np.uint8), "RGBA")
    pm = np.array(im, float)
    pm[..., :3] *= pm[..., 3:4] / 255
    pr = np.stack([np.array(Image.fromarray(pm[..., k].astype(np.float32)).resize((S, S), Image.LANCZOS)) for k in range(4)], -1)
    al = np.clip(pr[..., 3:4], 0, 255)
    col = np.where(al > 1, pr[..., :3] * 255 / np.maximum(al, 1), 0)
    core = Image.fromarray(np.dstack([np.clip(col * lum, 0, 255), al]).astype(np.uint8), "RGBA")
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sh.putalpha(core.split()[3].filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1)).point(lambda v: int(v * 0.85)))
    sh.alpha_composite(core)
    return sh


def portraits(S=128, only=None):
    import render, malha
    atlas, rigs, props, A, T, D = render.setup()
    col = (172, 48, 40)            # cor de reino de verdade: tecido sem cor parecia cabelo claro
    out = {}

    def fit(B, eye, zoom=1.0, look=None):
        """enquadra pelo contorno visto da câmera: enche o quadrinho sem cortar ponta de telhado nem bandeira"""
        P = np.array([p for t in B.tris for p in t[:3]], float)
        e = np.array(eye, float)
        e /= np.linalg.norm(e)
        rt = np.cross((0, 0, 1.0), e)
        rt /= np.linalg.norm(rt)
        up = np.cross(e, rt)
        ct = (P.min(0) + P.max(0)) / 2
        tn = math.tan(math.radians(15))
        r = np.linalg.norm(P.max(0) - P.min(0)) / 2
        for _ in range(12):
            d = r / tn - (P - ct) @ e
            x, y = (P - ct) @ rt / d / tn, (P - ct) @ up / d / tn
            ct = ct + rt * (x.max() + x.min()) / 2 * r + up * (y.max() + y.min()) / 2 * r
            r *= max(x.max() - x.min(), y.max() - y.min()) / 2 / 0.93
        return shot(B.tris, A, eye, ct, r, S)
    for u in rigs:
        if "look" in rigs[u] or (only and "p_" + u not in only):
            continue               # variações de roupa: o retrato é o da tropa
        B = render.builder(atlas, A, T, D, 0.1)
        malha.rig_mesh(B, rigs[u], "idle", 0, col)
        if u in ("peasant", "spearman", "swordsman", "archer", "king", "doctor", "musketeer"):
            # gente: da cintura para cima, o rosto conta mais que a bota
            out["p_" + u] = shot(B.tris, A, (1, 0.5, 0.26), (0, 0, {"spearman": 40, "king": 42, "doctor": 42, "musketeer": 42}.get(u, 39)), {"king": 24, "doctor": 24, "musketeer": 24}.get(u, 21), S)
        elif u in ("wolf", "bear", "deer"):
            out["p_" + u] = fit(B, (1, 0.7, 0.3))
        elif u == "knight":
            out["p_" + u] = shot(B.tris, A, (1, 0.8, 0.22), (4, 0, 50), 34, S)
        else:
            out["p_" + u] = fit(B, (1, 0.9, 0.55), 1.3)
    for n in ("keep", "house", "lumbercamp", "minecamp", "mill", "farm", "barracks", "range", "stable", "workshop", "smithy", "tower", "port", "house_l2", "house_l3", "infirmary", "foundry", "hall", "market", "fishery", "coop"):
        if only and "p_" + n not in only:
            continue
        B = render.builder(atlas, A, T, D, 0.3)
        for d in props[n]:
            B.prim(d, col)
        if n == "mill":
            B.T = (72, 108, 136)
            for d in props["mill_sails"]:
                B.prim(d, col)
            B.T = (0, 0, 0)
        out["p_" + n] = fit(B, (0.6, 1, 0.62), 1.28)
    from obras import moved
    for n, parts in (("palisade", [("palisade_mid", 0, 0), ("palisade_arm", 0, 0), ("palisade_arm", 0, 180), ("palisade_mid", 48, 0), ("palisade_arm", 48, 0), ("palisade_arm", 48, 180)]),
                     ("wall", [("wall_post", 0, 0), ("wall_arm", 0, 0), ("wall_mid", 48, 0), ("wall_arm", 48, 0), ("wall_arm", 48, 180)]),
                     ("pgate", [("pgate", 0, 0), ("pgate_leaf", (24, 24), -20), ("pgate_leaf", (120, 24), 200)]),
                     ("bridge", [("bridge", 0, 0), ("bridge", 48, 0)]), ("road", [("road", 0, 0), ("road", 48, 0)]),
                     ("sgate", [("sgate", 0, 0), ("sgate_leaf", (42, 24), -20), ("sgate_leaf", (102, 24), 200)])):
        if only and "p_" + n not in only:
            continue
        B = render.builder(atlas, A, T, D, 0.3)
        for (q, x, yaw) in parts:
            dx, dy = x if isinstance(x, tuple) else (x, 0)
            for d in moved(props[q], dx, dy, 0, yaw):
                B.prim(d, col)
        out["p_" + n] = fit(B, (0.55, 1, 0.5), 1.3)
    # recursos: objetos de verdade em vez de desenho
    S2 = 64

    def COIN(x, y, z, r, h):
        return [cyl((x, y, z), (0, 0, h), r, None, "gold", "gold", 12)]
    from obras import logpile, rocks, hexa, cyl, ball
    res = {
        "wood": logpile(0, 0, 34, 6, 3),
        "stone": [ball((0, 0, 6), (13, 11, 10), "rock", (9, 6), 8, 0.14, True, "rock_top"), ball((13, 7, 3), (7, 6, 5.6), "rock", (8, 5), 5, 0.16, True, "rock_top"), ball((-5, 13, 3), (6.4, 6, 5), "rock", (8, 5), 9, 0.16, True, "rock_top")],
        "iron": [hexa([(9, 3 + y, 4 + z), (9, -3 + y, 4 + z), (-9, -3 + y, 4 + z), (-9, 3 + y, 4 + z)], [(11, 4.6 + y, z), (11, -4.6 + y, z), (-11, -4.6 + y, z), (-11, 4.6 + y, z)], "steel") for y, z in ((-5, 0), (5, 0), (0, 4.4))],
        "gold": [c for x, y, k in ((-7, -3, 6), (4, -7, 4), (3, 5, 7), (-6, 7, 3), (12, 1, 2)) for j in range(k) for c in COIN(x + (j * 7 % 3 - 1) * 0.35, y + (j * 5 % 3 - 1) * 0.35, j * 1.5, 5.2, 1.4)] +
                [ball((11, 9, 1.6), (3.4, 3, 2.6), "gold", (7, 5), 3, 0.24, True), ball((-13, 2, 1.4), (3, 2.6, 2.4), "gold", (7, 5), 8, 0.24, True)],
        "food": [cyl((0, 0, 0), (0, 0, 9), 8, 10.6, "wicker", "leafbed", 14), cyl((0, 0, 8.4), (0, 0, 1.6), 11, None, "wicker", "leafbed", 14)] +
                [ball((math.cos(k * 1.05) * 6.2 * (k > 0), math.sin(k * 1.05) * 6.2 * (k > 0), 11 + (k == 0) * 3), 3.9, "fruit" if k % 3 else "thatch", (8, 6)) for k in range(7)],
    }
    for n, P in res.items():
        if only and "i_" + n not in only:
            continue
        B = render.builder(atlas, A, T, D, 0)
        for d in P:
            B.prim(d, col)
        out["i_" + n] = fit2(B, A, S2, {"iron": 1.2, "wood": 1.8, "gold": 1.45}.get(n, 1.55))
    return out


def fit2(B, A, S, lum):
    P = np.array([p for t in B.tris for p in t[:3]])
    lo, hi = P.min(0), P.max(0)
    return shot(B.tris, A, (0.7, 1, 0.7), (lo + hi) / 2, np.linalg.norm(hi - lo) / 2 / 1.12, S, lum=lum)


def build():
    W = 2048
    sheet = Image.new("RGBA", (W, 2048), (0, 0, 0, 0))
    reg = {}
    cur = [0, 0, 0]

    def put(name, im, pad=3):
        w, h = im.size
        if cur[0] + w + pad * 2 > W:
            cur[0], cur[1], cur[2] = 0, cur[1] + cur[2], 0
        x, y = cur[0] + pad, cur[1] + pad
        # borda esticada: o filtro não puxa o vizinho
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sheet.paste(im, (x + dx, y + dy))
        sheet.paste(im, (x, y))
        reg[name] = [x, y, w, h]
        cur[0] += w + pad * 2
        cur[2] = max(cur[2], h + pad * 2)
    for n, im in (("frame", frame()), ("leather", leather()), ("deckle", deckle()), ("sheet", sheetpaper())):
        put(n, im)
    for st in "nhpd":
        put("btn_" + st, button(st))
    put("tip", tip())
    put("slot", slot())
    put("seal", wax_seal())
    for k in range(1, 17):
        put("seal%d" % k, wax_seal(112, k))
        put("em%d" % k, brasoes.insignia(k, 96))
    put("ring", ring())
    put("ribbon", ribbon())
    put("pole", pole())
    put("banner", banner())
    for k in ("hp", "hpbad", "prog", "back"):
        put("bar_" + k, bar(k))
    for n, im in portraits().items():
        put(n, im)
    for n, im in icons().items():
        put(n, im)
    used, h = cur[1] + cur[2], 1
    while h < used:
        h *= 2
    assert used <= 2048, used
    sheet = sheet.crop((0, 0, W, h))
    sheet.save(os.path.join(MAT, "ui.png"), optimize=True)
    paper().save(os.path.join(MAT, "paper.jpg"), quality=88)
    table().save(os.path.join(MAT, "table.jpg"), quality=86)
    book().save(os.path.join(MAT, "book.png"), optimize=True)
    scroll().save(os.path.join(MAT, "scroll.png"), optimize=True)
    with open(os.path.join(GM, "cl_uidata.lua"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("-- Gerado por _fontes/ui2.py. Não editar à mão.\nSK = SK or {}\n")
        fh.write("SK.UISize = {%d, %d}\nSK.UIR = {\n" % sheet.size)
        for k, v in reg.items():
            fh.write("    [%s] = {%d, %d, %d, %d},\n" % (json.dumps(k), *v))
        fh.write("}\n")
    print("ui", sheet.size, len(reg))


def patch(names):
    """refaz só alguns retratos ou ícones no lugar em que já estão:   python ui2.py p_king i_gold"""
    import re
    t = open(os.path.join(GM, "cl_uidata.lua"), encoding="utf-8").read()
    reg = {k: tuple(int(q) for q in v.split(",")) for k, v in re.findall(r'\["(\w+)"\] = \{([\d, ]+)\}', t)}
    new = dict(icons())
    new.update(portraits(only=set(names)))
    sheet = Image.open(os.path.join(MAT, "ui.png")).convert("RGBA")
    for n in names:
        x, y, w, h = reg[n]
        assert new[n].size == (w, h), n
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (0, 0)):
            sheet.paste(new[n], (x + dx, y + dy))
    sheet.save(os.path.join(MAT, "ui.png"), optimize=True)
    print("refeitos", names)


if __name__ == "__main__":
    import sys
    patch(sys.argv[1:]) if len(sys.argv) > 1 else build()
