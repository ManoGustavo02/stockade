# Texturas do Stockade, versão detalhada: 128 px por 64 unidades (2 px por unidade).
# Tudo é feito por conta (ruído periódico + desenho), com semente fixa: ladrilha sem emenda
# e sai igual a cada execução.
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

T = 128


# ------------------------------------------------------------------ ferramentas

def rng(s):
    return np.random.default_rng(s)


def noise(seed, beta=1.6, ax=1.0, ay=1.0, S=T):
    """ruído 1/f periódico, 0..1. ax/ay > 1 encurta o grão naquele eixo."""
    fy = np.fft.fftfreq(S)[:, None] * ay
    fx = np.fft.fftfreq(S)[None, :] * ax
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1
    amp = 1 / np.power(np.maximum(f, 1 / S), beta)
    amp[0, 0] = 0
    n = rng(seed).standard_normal((S, S))
    o = np.real(np.fft.ifft2(np.fft.fft2(n) * amp))
    a, b = np.percentile(o, 2), np.percentile(o, 98)
    return np.clip((o - a) / (b - a), 0, 1)


def col(c, k):
    """cor base vezes mapa de brilho -> imagem float"""
    return np.array(c, float)[None, None, :] * np.asarray(k)[..., None]


def lerp(a, b, t):
    t = np.asarray(t)[..., None]
    return a * (1 - t) + b * t


def out(rgb, a=None):
    rgb = np.clip(rgb, 0, 255).astype(np.uint8)
    if a is None:
        a = np.full(rgb.shape[:2], 255, np.uint8)
    else:
        a = np.clip(a, 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def relief(h, s=1.0):
    """luz de relevo: quem sobe para cima/esquerda clareia, quem desce escurece (periódico)"""
    dx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    dy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    return 1 + (dx * 0.5 + dy) * s


YY, XX = np.mgrid[0:T, 0:T]


# ------------------------------------------------------------------ pedra

def masonry(seed, base, mortar, rows, wmin, wmax, bevel=2.2, moss=0.0, var=0.16):
    """alvenaria em fiadas: cada pedra com tom próprio, quinas gastas e argamassa funda"""
    r = rng(seed)
    tone = np.ones((T, T))
    hue = np.zeros((T, T))
    edge = np.zeros((T, T))
    warp = (noise(seed + 5, 1.2) - 0.5) * 3.0
    ys = [round(T * k / rows) for k in range(rows + 1)]
    for q in range(rows):
        y, rh = ys[q], ys[q + 1] - ys[q]
        xs = []
        x = 0
        while x < T:
            w = int(r.integers(wmin, wmax + 1))
            if T - (x + w) < wmin:
                w = T - x
            xs.append((x, w))
            x += w
        off = int(r.integers(0, T))
        for (x, w) in xs:
            t = 1 + (r.random() - 0.5) * 2 * var
            hu = r.random() - 0.5
            yy = YY - y
            xx = (XX - x - off) % T
            m = (yy >= 0) & (yy < rh) & (xx >= 0) & (xx < w)
            d = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, rh - 1 - yy)) + warp
            e = np.clip(d / bevel, 0, 1)
            edge[m] = e[m]
            tone[m] = t
            hue[m] = hu
    surf = noise(seed + 1, 1.1)
    fine = noise(seed + 2, 0.5)
    H = edge * 1.6 + surf * 0.5 + fine * 0.25
    L = np.clip(relief(H, 0.22), 0.55, 1.4)
    c = col(base, tone * (0.86 + surf * 0.2 + (fine - 0.5) * 0.12))
    c += hue[..., None] * np.array([14, 4, -12])
    mo = col(mortar, 0.8 + fine * 0.3)
    c = lerp(mo, c, np.clip(edge * 1.5 - 0.15, 0, 1))
    c *= L[..., None]
    if moss:
        n = noise(seed + 9, 1.5)
        mk = np.clip((n - (1 - moss)) * 5, 0, 1) * np.clip(1.4 - edge * 0.7, 0, 1)
        c = lerp(c, col((92, 108, 58), 0.7 + fine * 0.5), mk * 0.75)
    return out(c)


def t_stone():
    return masonry(11, (156, 149, 136), (104, 98, 88), 6, 22, 42, moss=0.12)


def t_stone_d():
    return masonry(31, (116, 110, 101), (72, 68, 62), 5, 24, 48, 3.0, moss=0.3)


def t_stone_top():
    return masonry(25, (142, 136, 123), (96, 90, 81), 4, 28, 46, 1.6, moss=0.16, var=0.1)


def voronoi(seed, n):
    r = rng(seed)
    P = r.random((n, 2)) * T
    d1 = np.full((T, T), 1e9)
    d2 = np.full((T, T), 1e9)
    idx = np.zeros((T, T), int)
    for i, (px, py) in enumerate(P):
        dx = np.abs(XX - px)
        dx = np.minimum(dx, T - dx)
        dy = np.abs(YY - py)
        dy = np.minimum(dy, T - dy)
        d = np.sqrt(dx * dx + dy * dy)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        idx = np.where(near, i, idx)
        d1 = np.where(near, d, d1)
    return d1, d2, idx, r


def cells(seed, n, base, gap, w=3.0, var=0.16):
    d1, d2, idx, r = voronoi(seed, n)
    e = np.clip((d2 - d1) / w - 0.25, 0, 1)
    tone = 1 + (r.random(n) - 0.5) * 2 * var
    hue = r.random(n) - 0.5
    fine = noise(seed + 2, 0.7)
    surf = noise(seed + 3, 1.3)
    dome = np.clip(1 - d1 / (T / math.sqrt(n)), 0, 1)
    L = np.clip(relief(e * 1.5 + dome * 1.2 + surf * 0.4 + fine * 0.2, 0.26), 0.55, 1.4)
    c = col(base, tone[idx] * (0.84 + surf * 0.22 + fine * 0.08))
    c += hue[idx][..., None] * np.array([12, 2, -10])
    g = col(gap, 0.75 + fine * 0.4)
    c = lerp(g, c, np.clip(e * 1.4, 0, 1)) * L[..., None]
    return c, e, fine


def t_rough():
    return out(cells(2, 17, (124, 120, 111), (58, 54, 50))[0])


def t_cobble():
    c, e, f = cells(24, 46, (150, 143, 130), (84, 74, 60), 2.6, 0.18)
    n = noise(88, 1.5)
    c = lerp(c, col((104, 92, 66), 0.8 + f * 0.3), np.clip((n - 0.7) * 4, 0, 0.8))
    return out(c)


def t_rock(seed=14, base=(140, 135, 126), moss=0.0):
    a = noise(seed, 1.7)
    b = noise(seed + 1, 0.9, 1.0, 2.2)
    f = noise(seed + 2, 0.4)
    crack = np.abs(noise(seed + 3, 1.5) - 0.5)
    ck = np.clip(0.55 + crack * 20, 0.55, 1)
    L = np.clip(relief(a * 5 + b * 1.6 + f * 0.5, 0.16), 0.6, 1.35)
    c = col(base, (0.8 + a * 0.24 + b * 0.12 + (f - 0.5) * 0.12) * ck)
    c = c * L[..., None]
    c = lerp(c, col((166, 163, 138), 0.9 + f * 0.2), np.clip((noise(seed + 6, 1.1) - 0.8) * 5, 0, 0.6))
    if moss:
        m = np.clip((noise(seed + 8, 1.6) - (1 - moss)) * 5, 0, 1)
        c = lerp(c, col((86, 106, 52), 0.65 + f * 0.6), m * 0.85)
    return out(c)


def t_rock_top():
    return t_rock(36, (156, 151, 140), 0.4)


def t_ore(seed=15):
    """rocha escura com veios de minério de ferro: ocre, ferrugem e brilho"""
    im = np.array(t_rock(seed, (104, 97, 94)), float)[..., :3]
    v = np.abs(noise(seed + 21, 1.5) - 0.5)
    v2 = np.abs(noise(seed + 22, 1.3) - 0.5)
    f = noise(seed + 2, 0.4)
    vein = np.clip(1 - v * 15, 0, 1) + np.clip(1 - v2 * 22, 0, 1) * 0.7
    rust = col((176, 92, 42), 0.7 + f * 0.6)
    c = lerp(im, rust, np.clip(vein, 0, 1) * 0.92)
    c = lerp(c, col((226, 150, 84), np.ones((T, T))), np.clip(vein - 0.78, 0, 0.6) * 1.6 * (f > 0.6))
    return out(c)


def t_goldore(seed=19):
    """rocha clara de quartzo com veios de ouro que brilham"""
    im = np.array(t_rock(seed, (138, 130, 118)), float)[..., :3]
    v = np.abs(noise(seed + 31, 1.4) - 0.5)
    v2 = np.abs(noise(seed + 32, 1.1) - 0.5)
    f = noise(seed + 3, 0.4)
    vein = np.clip(1 - v * 13, 0, 1) + np.clip(1 - v2 * 20, 0, 1) * 0.7
    c = lerp(im, col((198, 146, 48), 0.72 + f * 0.6), np.clip(vein * 1.2, 0, 1) * 0.95)
    c = lerp(c, col((250, 214, 118), np.ones((T, T))), np.clip(vein - 0.72, 0, 0.6) * 1.7 * (f > 0.52))
    return out(c)


def t_rust():
    """minério puro: crosta de ferrugem com grão metálico"""
    a, b, f = noise(61, 1.4), noise(62, 1.0), noise(63, 0.3)
    c = lerp(col((88, 64, 55), 0.8 + f * 0.4), col((196, 106, 50), 0.75 + f * 0.5), np.clip(a * 1.8 - 0.4, 0, 1))
    c = lerp(c, col((200, 194, 190), np.ones((T, T))), np.clip((b - 0.8) * 6, 0, 0.8) * (f > 0.4))
    return out(c * np.clip(relief(a * 3 + f, 0.22), 0.6, 1.4)[..., None])


# ------------------------------------------------------------------ madeira

def grain(seed, base, vertical=True, contrast=0.3, knots=2):
    """veio de madeira: anéis esticados ao longo da peça, nós e poros"""
    g = noise(seed, 1.15, 1.0, 9.0)
    g2 = noise(seed + 1, 0.7, 1.0, 16.0)
    b = noise(seed + 2, 1.7)
    ring = 0.5 + 0.5 * np.sin((g * 9 + b * 5) * math.pi)
    k = 1 - contrast / 2 + (g * 0.5 + g2 * 0.3 + ring * 0.2) * contrast + (b - 0.5) * 0.12
    c = col(base, k)
    r = rng(seed + 3)
    for _ in range(knots):
        x, y = r.integers(6, T - 6), r.integers(10, T - 10)
        d = np.sqrt(((XX - x + T / 2) % T - T / 2) ** 2 + (((YY - y + T / 2) % T - T / 2) * 0.55) ** 2)
        c *= (1 - 0.5 * np.exp(-(d / 2.6) ** 2) - 0.14 * np.exp(-((d - 5.5) / 1.4) ** 2))[..., None]
    c *= np.clip(relief(g2 * 1.2, 0.18), 0.78, 1.22)[..., None]
    if not vertical:
        c = np.transpose(c, (1, 0, 2))
    return c


def t_timber():
    return out(grain(4, (104, 74, 48), True, 0.42, 2))


def planks(seed, base, n, vertical=True, nails=True, gap=0.28, var=0.15):
    r = rng(seed)
    c = np.zeros((T, T, 3))
    w = T / n
    for i in range(n):
        g = grain(seed + 7 * i + 1, base, True, 0.36, int(r.integers(0, 3)))
        x0, x1 = int(round(i * w)), int(round((i + 1) * w))
        t = 1 + (r.random() - 0.5) * 2 * var
        c[:, x0:x1] = g[:, x0:x1] * t + (r.random() - 0.5) * np.array([10, 3, -6])
        joint = int(r.integers(12, T - 12))
        c[joint:joint + 2, x0:x1] *= 0.42
        c[joint + 2:joint + 4, x0:x1] *= 1.1
        c[:, x0:x0 + 1] *= 1.16
        c[:, x1 - 3:x1 - 2] *= 0.72
        c[:, x1 - 2:x1] *= gap
        if nails:
            for yy in (joint - 6, (joint + 8) % T):
                for xx in (x0 + 4, x1 - 7):
                    if 1 < yy < T - 5:
                        c[yy - 1:yy + 1, xx:xx + 2] = (44, 40, 38)
                        c[yy + 1:yy + 4, xx:xx + 2] *= 0.8
    if not vertical:
        c = np.transpose(c, (1, 0, 2))
    return out(c)


def t_planks():
    return planks(5, (160, 117, 76), 6)


def t_planks_h():
    return planks(28, (154, 113, 73), 6, False)


def t_planks_d():
    return planks(29, (112, 80, 53), 6)


def t_pole():
    """tronco descascado, para estacas e postes redondos"""
    return out(grain(9, (148, 111, 74), True, 0.4, 3))


def t_bark():
    a = noise(11, 1.2, 1.0, 5.0)
    b = noise(12, 0.8, 1.0, 3.0)
    crack = np.abs(noise(13, 1.3, 1.0, 4.5) - 0.5)
    k = np.clip(0.5 + crack * 7, 0.5, 1)
    c = col((120, 95, 69), (0.66 + a * 0.42 + (b - 0.5) * 0.2) * k)
    m = np.clip((noise(19, 1.6) - 0.74) * 4, 0, 0.7)
    c = lerp(c, col((98, 108, 62), 0.7 + b * 0.5), m)
    return out(c * np.clip(relief(a * 2.5 + k, 0.28), 0.6, 1.4)[..., None])


def t_birch():
    a, f = noise(51, 1.5), noise(52, 0.5)
    c = col((222, 216, 202), 0.84 + a * 0.16 + (f - 0.5) * 0.08)
    r = rng(53)
    for _ in range(34):
        x, y, w = int(r.integers(0, T)), int(r.integers(0, T)), int(r.integers(5, 26))
        h = int(r.integers(1, 4))
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                c[yy % T, xx % T] = (62, 54, 48)
    return out(c)


def t_logend(S=64):
    y, x = np.mgrid[0:S, 0:S]
    c = (S - 1) / 2
    n = noise(71, 1.4, S=S)
    d = np.sqrt((x - c) ** 2 + (y - c) ** 2) / (S / 2) + (n - 0.5) * 0.12
    ring = 0.5 + 0.5 * np.sin(d * 34)
    k = 0.84 + ring * 0.18
    im = col((206, 164, 112), k)
    ang = np.arctan2(y - c, x - c)
    for a in (0.4, 2.5, 4.4):
        da = np.abs((ang - a + math.pi) % (2 * math.pi) - math.pi)
        im *= (1 - 0.45 * np.exp(-(da / 0.045) ** 2) * (d < 0.75))[..., None]
    im = np.where((d > 0.86)[..., None], col((84, 62, 44), 0.8 + n * 0.5), im)
    return out(im)


# ------------------------------------------------------------------ telhados

def thatch(seed, base):
    """palha: fios descendo, em camadas com a ponta aparada e sombra embaixo de cada uma"""
    g = noise(seed, 0.8, 1.0, 12.0)
    g2 = noise(seed + 1, 0.4, 1.0, 7.0)
    b = noise(seed + 2, 1.6)
    edge = (noise(seed + 3, 0.6, 1.0, 40.0)[0] * 7).astype(int)
    layer = 32
    yy = (YY + edge[None, :]) % layer
    ph = yy / layer
    k = 0.6 + ph * 0.48
    k = np.where(yy < 4, 0.42 + yy * 0.05, k)
    c = col(base, k * (0.66 + g * 0.44 + g2 * 0.24) + (b - 0.5) * 0.14)
    dark = np.clip((noise(seed + 6, 1.5) - 0.7) * 3, 0, 0.5)
    c = lerp(c, col((120, 104, 70), 0.7 + g * 0.5), dark)
    return out(c)


def t_thatch():
    return thatch(6, (208, 172, 103))


def shingles(seed, base, w, h, var=0.2, round_=False, hue=10, moss=0.0):
    r = rng(seed)
    c = np.zeros((T, T, 3))
    g = noise(seed + 1, 0.9, 1.0, 6.0)
    f = noise(seed + 2, 0.4)
    nr, nc = T // h, T // w
    for row in range(nr):
        off = (w // 2) if row % 2 else 0
        for k in range(nc):
            t = 1 + (r.random() - 0.5) * 2 * var
            hu = (r.random() - 0.5) * hue
            drop = int(r.integers(0, 3))
            xx = (XX - k * w - off) % T
            yy = (YY - row * h) % T
            m = (xx < w) & (yy < h)
            q = yy / h
            b = 0.62 + q * 0.46
            b = np.where(xx < 1, b * 0.4, np.where(xx < 2, b * 1.12, np.where(xx > w - 2, b * 0.6, b)))
            lim = h - 2 - drop
            if round_:
                cx = (xx - w / 2) / (w / 2)
                lim = h - 1 - (cx * cx) * 4
            b = np.where(yy > lim, 0.3, np.where(yy > lim - 2, b * 1.16, b))
            b = np.where(yy < 3, b * 0.72, b)
            v = col(base, b * t * (0.8 + g * 0.28 + (f - 0.5) * 0.14)) + np.array([hu, hu * 0.3, -hu])
            c[m] = v[m]
    if moss:
        n = np.clip((noise(seed + 9, 1.6) - (1 - moss)) * 4, 0, 1)
        c = lerp(c, col((96, 108, 58), 0.6 + f * 0.6), n * 0.6)
    return out(c)


def t_shingle():
    return shingles(7, (136, 108, 84), 16, 16, moss=0.24)


def t_slate():
    return shingles(23, (100, 107, 122), 16, 16, 0.14, True, 8, moss=0.08)


def t_clay():
    """telha capa-canal: fileiras de meia-cana"""
    f, g = noise(81, 0.5), noise(82, 1.4)
    r = rng(83)
    w, h = 16, 32
    ph = (XX % w) / w
    bump = np.sin(ph * math.pi)
    k = 0.5 + bump * 0.62
    yy = YY % h
    k = np.where(yy > h - 3, k * 0.42, np.where(yy > h - 6, k * 1.14, k * (0.82 + yy / h * 0.2)))
    tone = 1 + (r.random((T // h, T // w)) - 0.5) * 0.34
    hu = (r.random((T // h, T // w)) - 0.5) * 22
    tt = tone[(YY // h) % (T // h), XX // w]
    hh = hu[(YY // h) % (T // h), XX // w]
    c = col((184, 98, 67), k * tt * (0.86 + g * 0.16 + (f - 0.5) * 0.16)) + hh[..., None] * np.array([0.6, 0.5, 0.2])
    m = np.clip((noise(84, 1.5) - 0.78) * 4, 0, 0.5)
    return out(lerp(c, col((110, 104, 74), 0.8 + f * 0.3), m))


# ------------------------------------------------------------------ chão, palha, pano, metal

def t_plaster():
    a, b, f = noise(41, 1.8), noise(42, 1.0), noise(43, 0.4)
    c = col((226, 210, 178), 0.86 + a * 0.12 + (f - 0.5) * 0.06)
    st = np.clip((noise(44, 1.4, 1.0, 3.5) - 0.66) * 2.4, 0, 0.5)
    c = lerp(c, col((170, 148, 112), 0.95 * np.ones((T, T))), st * 0.7)
    ck = np.abs(noise(45, 1.5) - 0.5)
    c *= np.where(ck < 0.006, 0.74, 1)[..., None]
    return out(c * np.clip(relief(b * 0.9 + f * 0.5, 0.12), 0.86, 1.12)[..., None])


def t_dirt():
    """terra batida: tons quentes, pedrisco miúdo e marcas de passagem"""
    a, b, f = noise(17, 1.7), noise(18, 1.0), noise(20, 0.3)
    c = col((136, 108, 77), 0.76 + a * 0.28 + (f - 0.5) * 0.16)
    c = lerp(c, col((154, 134, 104), 0.9 + f * 0.2), np.clip((b - 0.62) * 2.4, 0, 0.6))
    r = rng(21)
    for _ in range(70):
        x, y, s = r.integers(0, T), r.integers(0, T), r.random() * 1.4 + 0.7
        dx, dy = (XX - x + T / 2) % T - T / 2, (YY - y + T / 2) % T - T / 2
        d = np.sqrt(dx ** 2 + dy ** 2)
        g = 116 + r.random() * 46
        m = np.clip(s + 0.6 - d, 0, 1)
        sh = np.clip(s + 0.8 - np.sqrt((dx - 1) ** 2 + (dy - 1.4) ** 2), 0, 1)
        c *= (1 - sh * (1 - m) * 0.35)[..., None]
        c = lerp(c, np.array([g, g * 0.94, g * 0.84]) * np.ones((T, T, 1)), m * 0.85)
    return out(c * np.clip(relief(a * 2 + b + f * 0.5, 0.15), 0.74, 1.24)[..., None])


def t_soil():
    """terra arada: leiras na horizontal, torrões e palha solta"""
    a, f = noise(91, 1.3), noise(92, 0.5)
    ph = (YY + (a - 0.5) * 5) % 32 / 32
    ridge = 0.5 + 0.5 * np.sin(ph * 2 * math.pi)
    L = 0.6 + ridge * 0.5
    c = col((118, 85, 58), L * (0.78 + a * 0.22 + (f - 0.5) * 0.34))
    return out(c * np.clip(relief(f * 1.4 + a, 0.22), 0.66, 1.34)[..., None])


def t_hay():
    g = noise(96, 0.5, 6.0, 1.0)
    base = col((212, 178, 106), 0.55 + noise(97, 0.5, 3.0, 1.0) * 0.4 + noise(98, 0.5, 1.0, 5.0) * 0.28)
    return out(base * (0.8 + g * 0.3)[..., None])


def t_iron():
    a, f = noise(101, 1.5), noise(102, 0.4)
    c = col((90, 92, 99), 0.76 + a * 0.3 + (f - 0.5) * 0.18)
    c = lerp(c, col((124, 84, 60), 0.8 + f * 0.3), np.clip((noise(103, 1.4) - 0.78) * 3, 0, 0.5))
    return out(c * np.clip(relief(f + a, 0.16), 0.74, 1.3)[..., None])


def t_steel():
    g = noise(105, 0.8, 1.0, 10.0)
    a = noise(106, 1.6)
    return out(col((190, 194, 202), 0.78 + g * 0.16 + a * 0.16))


def weave(base, seed, k=0.1, p=4):
    """pano. p = 4 é lã ou linho visto a esta distância: fio fino que não chega a desenhar xadrez, manchas de uso e dobras"""
    f, a = noise(seed, 0.4), noise(seed + 1, 1.8)
    if p == 4:
        fio = np.random.RandomState(seed).rand(*XX.shape)
        fio = (fio + np.roll(fio, 1, 0) + np.roll(fio, 1, 1) * 0.5) / 2.5
        return col(base, 0.8 + (fio - 0.5) * k * 1.5 + (f - 0.5) * 0.07 + noise(seed + 2, 1.7, 1.0, 4.0) * 0.17 + (a - 0.5) * 0.12)
    w = ((XX // (p // 2) + YY // (p // 2)) % 2) * k + (XX % p == 0) * -k * 0.5 + (YY % p == 0) * -k * 0.5
    fold = noise(seed + 2, 1.7, 1.0, 4.0)
    return col(base, 0.82 + w + (f - 0.5) * 0.08 + fold * 0.16 + (a - 0.5) * 0.05)


def t_cloth():
    return out(weave((238, 234, 226), 111, 0.06))


def t_cloth_trim():
    c = weave((238, 234, 226), 115, 0.06)
    for y0 in (6, T - 14):
        c[y0:y0 + 8] *= 0.6
        c[y0 + 3:y0 + 5] *= 1.5
    return out(c)


def t_canvas():
    return out(weave((216, 200, 166), 121, 0.08))


def t_wool():
    return out(weave((140, 109, 76), 125, 0.1))


def t_wool_g():
    return out(weave((100, 111, 73), 129, 0.1))


def t_wool_l():
    return out(weave((168, 152, 122), 133, 0.1))


def t_trouser():
    return out(weave((108, 98, 86), 137, 0.08))


def t_leather():
    a, f = noise(141, 1.5), noise(142, 0.5)
    ck = np.clip(0.75 + np.abs(noise(143, 1.1) - 0.5) * 8, 0.75, 1)
    return out(col((124, 82, 51), (0.74 + a * 0.3 + (f - 0.5) * 0.14) * ck))


def t_boot():
    a, f = noise(145, 1.5), noise(146, 0.5)
    return out(col((72, 53, 40), 0.74 + a * 0.34 + (f - 0.5) * 0.16))


def t_skin():
    a = noise(151, 1.8)
    return out(col((222, 172, 136), 0.94 + a * 0.08))


def t_gold():
    n, f = noise(611, 1.2), noise(612, 0.4)
    return out(col((206, 158, 70), 0.78 + n * 0.3 + f * 0.16))


def t_hair():
    g = noise(155, 0.8, 1.0, 10.0)
    return out(col((96, 67, 44), 0.62 + g * 0.6))


def t_mail():
    """malha de ferro: argolas miúdas em fileiras desencontradas, tom de aço e sem mancha forte"""
    p = 8
    row = YY // 4
    x = (XX + (row % 2) * 4) % p - 3.5
    y = YY % 4 - 1.5
    k = 0.52 + 0.62 * np.exp(-((np.sqrt(x ** 2 + (y * 1.5) ** 2) - 2.4) / 0.9) ** 2) - 0.14 * (y > 1)
    a = noise(161, 0.9, 1.0, 1.0)
    return out(col((158, 162, 170), k * (0.9 + a * 0.2)))


def t_dark():
    """interior sem luz: quase preto, levemente quente"""
    return out(col((30, 25, 21), 0.75 + noise(177, 1.2) * 0.4))


def t_fur():
    """pele clara da gola do rei, com as pintas escuras do arminho"""
    g, f = noise(171, 0.7, 1.0, 5.0), noise(172, 0.4)
    c = col((226, 216, 198), 0.76 + g * 0.26 + f * 0.1)
    for k in range(16):
        x, y = (k * 37 + 11) % 128, (k * 59 + 23) % 128
        m = np.exp(-(((((XX - x + 64) % 128) - 64) / 1.6) ** 2 + ((((YY - y + 64) % 128) - 64) / 4.5) ** 2))[..., None]
        c = c * (1 - m * 0.85) + 34 * m * 0.85
    return out(c)


def t_straw():
    c = weave((218, 182, 108), 165, 0.16, 8)
    return out(c * (0.84 + noise(166, 0.5, 6.0, 1.0) * 0.26)[..., None])


def t_wicker():
    p = 16
    a = (XX // p + YY // p) % 2
    k = np.where(a == 0, 0.6 + np.sin((YY % p) / p * math.pi) * 0.5, 0.6 + np.sin((XX % p) / p * math.pi) * 0.5)
    return out(col((172, 128, 76), k * (0.82 + noise(171, 0.6) * 0.3)))


def t_hide():
    g = noise(175, 0.7, 1.0, 5.0)
    a = noise(176, 1.7)
    return out(col((138, 97, 64), 0.72 + g * 0.2 + a * 0.22))


def pelo(cor, seed, claro=0.0):
    """pelo de bicho: fios curtos deitados num sentido, com manchas largas de tom"""
    r = np.random.RandomState(seed)
    base = 0.66 + noise(seed + 1, 1.5) * 0.3 + noise(seed + 2, 0.5) * 0.12
    im = Image.fromarray(np.clip(col(cor, base), 0, 255).astype(np.uint8)).convert("RGB")
    d = ImageDraw.Draw(im)
    for _ in range(3200):
        x, y, l = r.randint(-8, 136), r.randint(-8, 136), r.randint(2, 7)
        k = 0.72 + r.rand() * (0.44 + claro)
        c = tuple(int(min(255, v * k)) for v in cor)
        for ox in (-128, 0, 128):
            for oy in (-128, 0, 128):
                d.line([(x + ox, y + oy), (x + ox + r.randint(-1, 2), y + oy + l)], fill=c)
    return out(np.array(im, float))


def t_bronze():
    """bronze de canhão: quente e escovado, com o esverdeado do tempo nas baixas"""
    g, f, v = noise(371, 1.6), noise(372, 0.4, 1.0, 4.0), noise(373, 1.1)
    c = col((150, 112, 58), 0.72 + g * 0.3 + (f - 0.5) * 0.16)
    m = np.clip((v - 0.62) * 5, 0, 0.55)[..., None]
    return out(c * (1 - m) + col((92, 124, 96), 0.8 + f * 0.2) * m)


def t_fur_w(): return pelo((112, 108, 104), 310, 0.2)
def t_fur_wl(): return pelo((182, 174, 160), 320)
def t_fur_b(): return pelo((92, 62, 40), 330, 0.25)
def t_fur_bl(): return pelo((158, 122, 84), 340)
def t_fur_d(): return pelo((158, 108, 66), 350, 0.1)
def t_fur_dl(): return pelo((216, 196, 164), 360)


def t_pelt():
    """couro cru da cobertura do aríete, claro para receber a cor do reino"""
    g = noise(178, 0.7, 1.0, 4.0)
    a = noise(179, 1.7)
    ck = np.clip(0.7 + np.abs(noise(180, 1.3) - 0.5) * 12, 0.7, 1)
    return out(col((226, 214, 198), (0.66 + g * 0.18 + a * 0.26) * ck))


def t_coal():
    return out(cells(185, 60, (58, 56, 58), (20, 18, 18), 2.4, 0.3)[0])


def t_rope():
    ph = (XX + YY) % 16 / 16
    return out(col((180, 152, 104), 0.6 + np.sin(ph * math.pi) * 0.5 + (noise(188, 0.5) - 0.5) * 0.16))


def t_leafbed():
    """miolo escuro da copa: tapa os vãos entre os cachos de folha"""
    a, f = noise(191, 1.0), noise(192, 0.4)
    return out(col((52, 74, 34), 0.6 + a * 0.5 + (f - 0.5) * 0.5))


def t_pinebed():
    a, f = noise(195, 1.0, 1.0, 3.0), noise(196, 0.4)
    return out(col((34, 56, 38), 0.6 + a * 0.5 + (f - 0.5) * 0.5))


def t_water():
    a, b = noise(211, 1.4, 2.0, 1.0), noise(212, 1.0)
    c = lerp(col((40, 66, 78), 0.8 + b * 0.3), col((128, 164, 176), np.ones((T, T))), np.clip((a - 0.66) * 2.6, 0, 0.7))
    return out(c)


def t_fruit():
    """frutas no cesto"""
    return out(col((188, 42, 40), 0.82 + noise(199, 1.2) * 0.3 + noise(200, 0.4) * 0.08))


TILES = {k[2:]: v for k, v in list(globals().items()) if k.startswith("t_") and k != "t_logend"}


# ------------------------------------------------------------------ recortes com transparência

def canvas(w, h, ss=4):
    im = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im), ss


def down(im, w, h, bleed=(70, 90, 44)):
    """reduz e recorta: alfa duro (o jogo usa teste de alfa) e cor sangrada por baixo do vazio"""
    im = im.resize((w, h), Image.LANCZOS)
    a = np.array(im, float)
    al = a[..., 3:4] / 255
    acc, wacc = a[..., :3] * al, al.copy()
    for _ in range(14):
        s = sum(np.roll(np.roll(acc, dy, 0), dx, 1) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        ws = sum(np.roll(np.roll(wacc, dy, 0), dx, 1) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        m = wacc < 0.02
        acc = np.where(m, s * 0.25, acc)
        wacc = np.where(m, ws * 0.25, wacc)
    rgb = np.where(wacc > 0.0001, acc / np.maximum(wacc, 0.0001), np.array(bleed, float))
    return out(rgb, np.where(al[..., 0] > 0.42, 255, 0))


def ic(c):
    return tuple(int(max(0, min(255, v))) for v in c) + (255,)


def leaf(d, x, y, L, w, ang, c, ss):
    ca, sa = math.cos(ang), math.sin(ang)

    def P(u, v):
        return ((x + ca * u - sa * v) * ss, (y + sa * u + ca * v) * ss)
    n = 6
    up = [P(L * i / n, w * math.sin(math.pi * (i / n) ** 0.8)) for i in range(n + 1)]
    dn = [P(L * i / n, -w * math.sin(math.pi * (i / n) ** 0.8)) for i in range(n, -1, -1)]
    d.polygon(up + dn, fill=ic(c))
    d.polygon(up + [P(0, 0)], fill=ic(c * 1.14))
    d.line([P(0, 0), P(L, 0)], fill=ic(c * 0.74), width=max(1, ss // 2))


def leafcard(seed, cols, S=128, n=150, L=(13, 22), w=0.3, berries=None):
    """cacho de folhas visto de frente: denso no meio, solto na borda"""
    r = rng(seed)
    im, d, ss = canvas(S, S)
    c = S / 2
    for k in range(7):
        a = r.random() * 6.28
        d.line([(c * ss, c * ss), ((c + math.cos(a) * S * 0.38) * ss, (c + math.sin(a) * S * 0.38) * ss)],
               fill=(84, 64, 42, 255), width=3 * ss // 2)
    for k in range(n):
        q = k / n
        a = r.random() * 6.28
        rad = (1 - q) ** 0.6 * S * 0.38
        x, y = c + math.cos(a) * rad * (0.5 + r.random() * 0.5), c + math.sin(a) * rad * (0.5 + r.random() * 0.5)
        ln = L[0] + r.random() * (L[1] - L[0])
        base = np.array(cols[int(r.integers(0, len(cols)))], float)
        k2 = 0.62 + q * 0.5 + (r.random() - 0.5) * 0.16 - (y - c) / S * 0.3
        leaf(d, x, y, ln, ln * w, a + (r.random() - 0.5) * 1.5, base * k2, ss)
    if berries:
        for _ in range(berries[1]):
            a, rad = r.random() * 6.28, math.sqrt(r.random()) * S * 0.4
            x, y = c + math.cos(a) * rad, c + math.sin(a) * rad
            for j in range(3):
                bx, by = x + (r.random() - 0.5) * 9, y + (r.random() - 0.5) * 9
                q = 3.6
                cc = np.array(berries[0][int(r.integers(0, len(berries[0])))], float)
                d.ellipse([(bx - q) * ss, (by - q) * ss, (bx + q) * ss, (by + q) * ss], fill=ic(cc * 0.6))
                d.ellipse([(bx - q + .8) * ss, (by - q + .4) * ss, (bx + q - .8) * ss, (by + q - 1.4) * ss], fill=ic(cc))
                d.ellipse([(bx - 1.6) * ss, (by - 2.2) * ss, (bx - .2) * ss, (by - .8) * ss], fill=(255, 220, 214, 255))
    return down(im, S, S)


def d_leaf_oak():
    return leafcard(201, [(96, 130, 54), (114, 144, 60), (78, 112, 48), (136, 156, 68)])


def d_leaf_oak2():
    return leafcard(202, [(122, 146, 60), (142, 158, 64), (102, 130, 52), (162, 166, 74)])


def d_leaf_birch():
    return leafcard(203, [(144, 164, 74), (164, 178, 84), (122, 148, 64)], n=130, L=(9, 15), w=0.36)


def d_leaf_bush():
    return leafcard(204, [(86, 122, 56), (102, 136, 62), (70, 102, 48)], n=150, L=(9, 15), w=0.36,
                    berries=([(206, 36, 46), (184, 28, 60), (222, 60, 54)], 15))


def d_leaf_pine(S=128):
    """galho de pinheiro visto de cima: haste com agulhas dos dois lados, ponta à direita"""
    r = rng(205)
    im, d, ss = canvas(S, S)
    cy = S / 2

    def twig(x0, y0, ang, L, main):
        x1, y1 = x0 + math.cos(ang) * L, y0 + math.sin(ang) * L
        d.line([(x0 * ss, y0 * ss), (x1 * ss, y1 * ss)], fill=(82, 62, 42, 255), width=ss * (2 if main else 1))
        n = int(L * 1.5)
        for k in range(n):
            q = k / n
            x, y = x0 + (x1 - x0) * q, y0 + (y1 - y0) * q
            for s in (-1, 1):
                a = ang + s * (0.9 + r.random() * 0.4)
                ln = (11 + r.random() * 4) * (1 - q * 0.35)
                g = 0.7 + r.random() * 0.5 + q * 0.14
                d.line([(x * ss, y * ss), ((x + math.cos(a) * ln) * ss, (y + math.sin(a) * ln) * ss)],
                       fill=ic(np.array([68, 104, 64]) * g), width=ss * 2)
    for k in range(7):
        q = 0.1 + k * 0.125
        L = (1 - q) * 56 + 10
        for s in (-1, 1):
            twig(S * q, cy, s * 0.85, L * 0.9, 0)
    twig(2, cy, 0, S - 12, 1)
    return down(im, S, S, (40, 64, 42))


def d_wheat(W=128, H=64):
    """touceira de trigo maduro, de lado"""
    r = rng(207)
    im, d, ss = canvas(W, H)
    for k in range(74):
        x = r.random() * W
        h = H * (0.66 + r.random() * 0.3)
        sway = (r.random() - 0.5) * 12
        g = 0.76 + r.random() * 0.36
        c0, c1 = ic(np.array([176, 150, 74]) * g), ic(np.array([232, 194, 100]) * g * 1.06)
        pts = [(x + sway * (t / 8) ** 2, H - h * t / 8) for t in range(9)]
        d.line([(px * ss, py * ss) for px, py in pts], fill=c0, width=int(ss * 1.3))
        ex, ey = pts[-1]
        for j in range(6):
            yy = ey + j * 2.4
            d.ellipse([(ex - 2.3) * ss, (yy - 1.6) * ss, (ex + 2.3) * ss, (yy + 2.2) * ss], fill=c1)
        d.line([(ex * ss, ey * ss), ((ex + sway * 0.2) * ss, (ey - 5) * ss)], fill=c1, width=ss)
    return down(im, W, H, (190, 158, 82))


def d_grass(W=64, H=32):
    r = rng(209)
    im, d, ss = canvas(W, H)
    for k in range(60):
        x = r.random() * W
        h = H * (0.4 + r.random() * 0.55)
        s = (r.random() - 0.5) * 14
        g = 0.7 + r.random() * 0.5
        d.polygon([((x - 1.2) * ss, H * ss), ((x + 1.2) * ss, H * ss), ((x + s) * ss, (H - h) * ss)],
                  fill=ic(np.array([108, 130, 60]) * g))
    return down(im, W, H, (84, 100, 48))


# ------------------------------------------------------------------ portas, janelas, brasões, placas

def d_door(W=64, H=104):
    """porta de tábuas com três ferragens e argola"""
    c = planks(301, (126, 88, 56), 8).convert("RGB").crop((0, 0, 80, 128)).resize((W * 4, H * 4), Image.LANCZOS)
    im = c.convert("RGBA")
    d = ImageDraw.Draw(im)
    ss = 4
    iron, hi = (50, 50, 54, 255), (116, 118, 124, 255)
    for yy in (0.16, 0.5, 0.84):
        y = H * yy
        d.rectangle([0, (y - 4) * ss, W * 0.9 * ss, (y + 4) * ss], fill=iron)
        d.line([0, (y - 4) * ss, W * 0.9 * ss, (y - 4) * ss], fill=hi, width=ss)
        for k in range(5):
            x = W * (0.1 + k * 0.18)
            d.ellipse([(x - 2) * ss, (y - 2) * ss, (x + 2) * ss, (y + 2) * ss], fill=hi)
    x, y = W * 0.84, H * 0.6
    d.ellipse([(x - 6) * ss, (y - 6) * ss, (x + 6) * ss, (y + 6) * ss], outline=(156, 156, 162, 255), width=2 * ss)
    return im.resize((W, H), Image.LANCZOS)


def d_window(W=48, H=56, lit=False):
    """vidraça de chumbo em losangos, com reflexo do céu ou luz de vela"""
    im, d, ss = canvas(W, H)
    for yy in range(H * ss):
        t = yy / (H * ss)
        c = (int(250 - 40 * t), int(186 - 60 * t), int(92 - 40 * t)) if lit else (int(74 - 34 * t), int(92 - 42 * t), int(112 - 50 * t))
        d.line([(0, yy), (W * ss, yy)], fill=c + (255,))
    if not lit:
        d.polygon([(4 * ss, 4 * ss), (20 * ss, 4 * ss), (6 * ss, 34 * ss), (4 * ss, 34 * ss)], fill=(128, 152, 174, 255))
    lead = (36, 34, 36, 255)
    for k in range(-H, W + H, 12):
        d.line([(k * ss, 0), ((k + H) * ss, H * ss)], fill=lead, width=ss + 2)
        d.line([((k + H) * ss, 0), (k * ss, H * ss)], fill=lead, width=ss + 2)
    return im.resize((W, H), Image.LANCZOS)


def d_window_lit():
    return d_window(lit=True)


def d_slit(W=20, H=72):
    im, d, ss = canvas(W, H)
    d.rectangle([0, 0, W * ss, H * ss], fill=(112, 107, 98, 255))
    d.rectangle([3 * ss, 3 * ss, (W - 3) * ss, (H - 3) * ss], fill=(58, 55, 52, 255))
    d.rectangle([7 * ss, 5 * ss, (W - 7) * ss, (H - 5) * ss], fill=(14, 13, 15, 255))
    return im.resize((W, H), Image.LANCZOS)


def castle_shape(d, cx, cy, s, c, ss):
    def P(x, y):
        return ((cx + x * s) * ss, (cy + y * s) * ss)
    d.polygon([P(-1, 1), P(-1, -0.35), P(-1.2, -0.35), P(-1.2, -1), P(-0.8, -1), P(-0.8, -0.7), P(-0.4, -0.7), P(-0.4, -1),
               P(0.4, -1), P(0.4, -0.7), P(0.8, -0.7), P(0.8, -1), P(1.2, -1), P(1.2, -0.35), P(1, -0.35), P(1, 1),
               P(0.36, 1), P(0.36, 0.4), P(0, 0.06), P(-0.36, 0.4), P(-0.36, 1)], fill=c)


def clothy(W, H, seed):
    b = Image.fromarray(np.clip(weave((240, 236, 228), seed, 0.05), 0, 255).astype(np.uint8))
    return b.resize((W, H), Image.LANCZOS)


def hard(im, W, H):
    a = np.array(im.resize((W, H), Image.LANCZOS))
    a[..., 3] = np.where(a[..., 3] > 120, 255, 0)
    return a


def d_banner(W=64, H=128):
    """estandarte: fica branco, o jogo tinge com a cor do reino e põe a insígnia por cima"""
    ss = 4
    im = clothy(W, H, 311).convert("RGBA").resize((W * ss, H * ss), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    dark = (104, 102, 98, 255)
    d.rectangle([4 * ss, 8 * ss, 6 * ss, H * ss], fill=dark)
    d.rectangle([(W - 6) * ss, 8 * ss, (W - 4) * ss, H * ss], fill=dark)
    for q in (H * 0.76, H * 0.8):
        d.rectangle([9 * ss, q * ss, (W - 9) * ss, (q + 1.6) * ss], fill=dark)
    m = Image.new("L", im.size, 255)
    ImageDraw.Draw(m).polygon([(0, H * ss), (W / 2 * ss, (H - 22) * ss), (W * ss, H * ss)], fill=0)
    im.putalpha(m)
    return Image.fromarray(hard(im, W, H), "RGBA")


def d_flag(W=96, H=56):
    ss = 4
    im = clothy(W, H, 321).convert("RGBA").resize((W * ss, H * ss), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    for y in (2.5, H - 4.5):
        d.rectangle([0, y * ss, W * ss, (y + 2) * ss], fill=(112, 110, 106, 255))
    m = Image.new("L", im.size, 255)
    ImageDraw.Draw(m).polygon([(W * ss, 0), ((W - 24) * ss, H / 2 * ss), (W * ss, H * ss)], fill=0)
    im.putalpha(m)
    return Image.fromarray(hard(im, W, H), "RGBA")


def d_shield(W=96, H=116):
    """face do escudo: couro pintado na cor do reino, friso claro, cravos de latão e marcas de uso"""
    im, d, ss = canvas(W, H)

    def outline(g):
        w = W / 2 - g
        pts = [(W / 2 - w, g), (W / 2 + w, g)]
        for s in (1, -1):
            for k in (range(17) if s > 0 else range(16, -1, -1)):
                t = k / 16
                pts.append((W / 2 + s * w * max(0, math.cos(t * math.pi / 2)) ** 0.78,
                            H * 0.4 + (H * 0.6 - g) * math.sin(t * math.pi / 2)))
        return [(x * ss, y * ss) for x, y in pts]
    d.polygon(outline(0.5), fill=(126, 124, 122, 255))
    d.polygon(outline(3), fill=(236, 232, 224, 255))
    d.polygon(outline(9), fill=(120, 117, 112, 255))
    d.polygon(outline(10.6), fill=(232, 228, 220, 255))
    a = np.array(down(im, W, H, (200, 198, 192)), float)
    y, x = np.mgrid[0:H, 0:W].astype(float)
    n = noise(333, 1.4, S=128)[:H, :W]
    f = noise(334, 0.5, 1.0, 5.0, S=128)[:H, :W]
    # bojo: mais claro no alto à esquerda, escurece para as bordas
    k = 0.8 + 0.3 * np.exp(-(((x - W * 0.4) / (W * 0.5)) ** 2 + ((y - H * 0.3) / (H * 0.45)) ** 2)) + (n - 0.5) * 0.12 + (f - 0.5) * 0.08
    r = np.random.default_rng(91)
    for _ in range(16):
        # riscos de golpe
        cx, cy, an, L = r.uniform(14, W - 14), r.uniform(12, H * 0.72), r.uniform(-0.9, 0.9), r.uniform(5, 15)
        dd = np.abs((x - cx) * -math.sin(an) + (y - cy) * math.cos(an))
        al = np.abs((x - cx) * math.cos(an) + (y - cy) * math.sin(an))
        k = np.where((dd < 0.8) & (al < L), k * 0.76, k)
        k = np.where((dd >= 0.8) & (dd < 1.7) & (al < L) & (y > cy), k * 1.1, k)
    a[..., :3] *= k[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def d_tabard(W=48, H=64):
    ss = 4
    im = clothy(W, H, 331).convert("RGBA").resize((W * ss, H * ss), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    for x in (2, W - 4):
        d.rectangle([x * ss, 0, (x + 2) * ss, H * ss], fill=(140, 137, 132, 255))
    return im.resize((W, H), Image.LANCZOS)


def d_target(S=96):
    im, d, ss = canvas(S, S)
    c = S / 2
    for q, cc in ((1, (206, 176, 118)), (0.93, (232, 224, 206)), (0.76, (178, 48, 42)), (0.58, (232, 224, 206)),
                  (0.4, (178, 48, 42)), (0.2, (238, 196, 84))):
        R = c * q
        d.ellipse([(c - R) * ss, (c - R) * ss, (c + R) * ss, (c + R) * ss], fill=cc + (255,))
    a = np.array(down(im, S, S, (206, 176, 118)), float)
    n = noise(341, 0.6, 6.0, 1.0, S=128)[:S, :S]
    a[..., :3] *= (0.8 + n * 0.26)[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def face(beard, W=96, H=96, brow=(70, 48, 32)):
    """rosto visto de frente, 8 x 8 unidades; a pele das bordas é a mesma do resto da cabeça"""
    ss = 4
    u = W * ss / 40
    sk = np.array(t_skin().convert("RGB").resize((W * ss, H * ss), Image.BICUBIC), float)
    Y, X = np.mgrid[0:H * ss, 0:W * ss] / u

    def blob(cx, cy, rx, ry, k, c=None):
        nonlocal sk
        m = np.exp(-(((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2))[..., None]
        sk = sk * (1 - m * k) + np.array(c or (120, 74, 54), float) * m * k
    for x in (12, 28):
        blob(x, 16, 5.2, 3.6, 0.34)                       # órbita
        blob(x - (x - 20) * -0.16, 25.5, 4.4, 3.4, 0.2, (206, 116, 92))   # maçã do rosto corada
    blob(20, 33.5, 6, 1.8, 0.2)                           # sombra embaixo do lábio
    blob(20, 25.4, 3.4, 1.3, 0.3)                         # embaixo do nariz
    im = Image.fromarray(np.clip(sk, 0, 255).astype(np.uint8)).convert("RGBA")
    d = ImageDraw.Draw(im)

    def el(x0, y0, x1, y1, c):
        d.ellipse([x0 * u, y0 * u, x1 * u, y1 * u], fill=c + (255,))

    def pg(pts, c):
        d.polygon([(x * u, y * u) for x, y in pts], fill=c + (255,))
    for s_ in (-1, 1):
        x = 20 + s_ * 8
        # olho amendoado: branco, íris, pupila, brilho, pálpebra de cima mais escura
        pg([(x - 3.5, 16.4), (x - 1.8, 14.6), (x + 1.8, 14.6), (x + 3.5, 16.4), (x + 1.7, 17.9), (x - 1.7, 17.9)], (236, 228, 216))
        el(x - 1.6, 14.5, x + 1.6, 17.9, (92, 64, 40))
        el(x - 0.8, 15.4, x + 0.8, 17, (24, 17, 12))
        el(x - 1, 15, x - 0.2, 15.8, (250, 248, 244))
        d.line([(q[0] * u, q[1] * u) for q in ((x - 3.9, 16.5), (x - 1.9, 14.4), (x + 1.9, 14.4), (x + 3.9, 16.5))], fill=(74, 46, 34, 255), width=int(u * 0.8), joint="curve")
        # sobrancelha que afina para fora
        pg([(x - s_ * 4, 12.6), (x - s_ * 3.6, 10.9), (x + s_ * 1.2, 10.4), (x + s_ * 4.6, 12.2), (x + s_ * 1, 12)], brow)
    # boca: dois lábios e a linha entre eles
    pg([(14.6, 30), (17.6, 28.7), (20, 29.4), (22.4, 28.7), (25.4, 30), (22.6, 32), (17.4, 32)], (172, 98, 82))
    d.line([(14.6 * u, 30 * u), (20 * u, 30.3 * u), (25.4 * u, 30 * u)], fill=(104, 54, 44, 255), width=int(u * 0.55), joint="curve")
    return im.resize((W, H), Image.LANCZOS)


def beard(W=96, H=96):
    """barba e bigode: pelo recortado, com a boca aberta e contorno irregular em cima"""
    ss = 2
    h = np.array(t_hair().convert("RGB").resize((W * ss, H * ss), Image.BICUBIC), float) * 0.86
    m = Image.new("L", (W * ss, H * ss), 0)
    d = ImageDraw.Draw(m)
    u = W * ss / 40
    P = lambda l: [(x * u, y * u) for x, y in l]
    top = [(0, 14), (2.4, 18), (5, 22), (9, 25.4), (13.4, 26.4), (16, 25.8), (20, 26.6), (24, 25.8), (26.6, 26.4), (31, 25.4), (35, 22), (37.6, 18), (40, 14)]
    d.polygon(P(top + [(40, 40), (0, 40)]), fill=255)
    d.polygon(P([(15.2, 29.6), (20, 28.8), (24.8, 29.6), (22.4, 32), (17.6, 32)]), fill=0)
    a = np.array(m)
    y, x = np.mgrid[0:H * ss, 0:W * ss] / u
    h *= (0.84 + 0.22 * np.clip((y - 24) / 12, 0, 1))[..., None]
    return Image.fromarray(np.dstack([np.clip(h, 0, 255), a]).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)


def d_beard():
    return beard()


def d_face():
    return face(False)


def d_face_b():
    return face(True)


def d_visor(W=48, H=48):
    """frente do elmo fechado: fenda dos olhos, cruz de latão e furos de respiro"""
    im = t_steel().crop((0, 0, 64, 64)).resize((W * 4, H * 4), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    u = W * 4 / 40
    brass = (196, 158, 82, 255)
    d.rectangle([17.6 * u, 0, 22.4 * u, 40 * u], fill=brass)
    d.rectangle([0, 11 * u, 40 * u, 19 * u], fill=brass)
    d.rectangle([4 * u, 13.2 * u, 17.4 * u, 16.6 * u], fill=(14, 13, 15, 255))
    d.rectangle([22.6 * u, 13.2 * u, 36 * u, 16.6 * u], fill=(14, 13, 15, 255))
    for x in (6, 10, 14, 26, 30, 34):
        for y in (24, 29, 34):
            d.ellipse([(x - 1) * u, (y - 1) * u, (x + 1) * u, (y + 1) * u], fill=(26, 25, 27, 255))
    return im.resize((W, H), Image.LANCZOS)


def d_horse_eye(W=24, H=16):
    im = t_hide().crop((0, 0, W, H)).resize((W * 4, H * 4), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    d.ellipse([7 * 4, 4 * 4, 17 * 4, 12 * 4], fill=(26, 18, 14, 255))
    d.ellipse([9 * 4, 5 * 4, 12 * 4, 8 * 4], fill=(220, 214, 204, 255))
    return im.resize((W, H), Image.LANCZOS)


def d_glow(S=64):
    """boca da forja: brasa no fundo, chama clara no meio"""
    y, x = np.mgrid[0:S, 0:S]
    d = np.sqrt(((x - S / 2) / (S * 0.5)) ** 2 + ((y - S * 0.66) / (S * 0.62)) ** 2)
    n = noise(361, 1.2, S=64)
    k = np.clip(1.25 - d + (n - 0.5) * 0.5, 0, 1)
    one = np.ones((S, S, 1))
    c = lerp(np.array([40, 14, 8.0]) * one, np.array([255, 120, 30.0]) * one, np.clip(k * 1.5, 0, 1))
    c = lerp(c, np.array([255, 232, 150.0]) * one, np.clip(k * 2 - 1, 0, 1))
    return out(c)


def sign(kind, S=96):
    """placa entalhada: tábua escura com o símbolo claro em relevo, legível de longe"""
    ss = 4
    im = planks(371, (104, 72, 44), 4, False, False, 0.6, 0.08).resize((S * ss, S * ss), Image.LANCZOS)
    icn = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(icn)
    u = S / 24 * ss
    W, M, K, G = (214, 170, 110, 255), (218, 222, 228, 255), (52, 38, 28, 255), (236, 194, 94, 255)

    def L(pts, c, w):
        d.line([(x * u, y * u) for x, y in pts], fill=c, width=int(w * u), joint="curve")

    def P(pts, c):
        d.polygon([(x * u, y * u) for x, y in pts], fill=c)

    def E(x0, y0, x1, y1, c, w=None):
        if w:
            d.ellipse([x0 * u, y0 * u, x1 * u, y1 * u], outline=c, width=int(w * u))
        else:
            d.ellipse([x0 * u, y0 * u, x1 * u, y1 * u], fill=c)
    if kind == "axe":
        # cabo inclinado, olho preso nele e lâmina que abre em meia-lua
        def Q(t, n):
            return (5.6 + 0.416 * t + 0.91 * n, 21.4 - 0.91 * t + 0.416 * n)
        L([Q(0, 0), Q(20.4, 0)], W, 1.8)
        P([Q(12.6, -2), Q(17.2, -2), Q(17.2, 1.4)] + [Q(19.4 - 9.6 * k / 10, 7.6 + 1.9 * math.sin(k / 10 * math.pi)) for k in range(11)] + [Q(12.6, 1.4)], M)
    elif kind == "pick":
        L([(12, 21), (12, 5)], W, 1.9)
        P([(3, 10), (8, 5), (12, 3.6), (16, 5), (21, 10), (16, 7.6), (12, 7), (8, 7.6)], M)
    elif kind == "wheat":
        L([(12, 21), (12, 6)], G, 1.2)
        for k in range(5):
            y = 6 + k * 2.5
            for s in (-1, 1):
                P([(12, y + 2.4), (12 + s * 4.6, y - 1.2), (12 + s * 1.2, y - 1)], G)
        P([(12, 2), (13.6, 5.4), (12, 7), (10.4, 5.4)], G)
    elif kind == "anvil":
        P([(3, 7), (20, 7), (20, 10.4), (15, 11.4), (14.4, 15), (17.4, 18), (17.4, 20), (6.6, 20), (6.6, 18), (9.6, 15),
           (9, 11.4), (5.4, 10.4)], M)
    elif kind == "horse":
        P([(6, 21), (7, 14), (6, 10), (9, 5), (9.4, 2.4), (11.6, 4.6), (15, 6), (19.6, 11), (19, 14), (16, 14), (13.6, 12.6),
           (13.4, 15), (16, 18), (16.6, 21)], W)
        E(12, 7, 13.4, 8.4, K)
    elif kind == "bow":
        d.arc([2 * u, 2 * u, 18 * u, 22 * u], -80, 80, fill=W, width=int(1.8 * u))
        L([(11, 2.4), (11, 21.6)], (236, 230, 214, 255), 0.6)
        L([(4, 12), (20, 12)], M, 1)
        P([(22.4, 12), (18.4, 9.8), (18.4, 14.2)], M)
    elif kind == "swords":
        for s in (-1, 1):
            L([(12 - s * 7, 20), (12 + s * 6.4, 4.6)], M, 1.7)
            L([(12 - s * 7.6, 15), (12 - s * 2.6, 18.6)], G, 1.4)
    elif kind == "gear":
        E(3, 9, 13, 19, W, 1.6)
        E(11, 9, 21, 19, W, 1.6)
        L([(2, 8), (20, 8)], M, 2.4)
        P([(19, 5.4), (23, 8), (19, 10.6)], M)
    elif kind == "mortar":
        # almofariz com o pilão e um ramo de erva
        P([(5, 11), (19, 11), (17, 19), (7, 19)], M)
        P([(4, 9.4), (20, 9.4), (20, 11.6), (4, 11.6)], G)
        P([(8.6, 19), (15.4, 19), (16.6, 21.4), (7.4, 21.4)], M)
        L([(12, 10), (18.6, 2.6)], W, 2.4)
        L([(9.6, 9.6), (7.4, 3.6)], (120, 168, 84, 255), 1.0)
        for x, y in ((6.0, 4.6), (9.4, 4.4), (6.8, 7.0), (10.4, 6.6)):
            E(x - 1.5, y - 1.0, x + 1.5, y + 1.0, (120, 168, 84, 255))
    elif kind == "cannon":
        P([(3, 12.6), (18.4, 5.4), (20.6, 9.8), (6.4, 17.2)], G)
        E(2.2, 11.6, 7.4, 17.4, G)
        E(6.4, 12.4, 15.6, 21.6, W, 1.6)
        E(9.9, 15.9, 12.1, 18.1, M)
        E(19.6, 2.2, 22.4, 5.0, M)
    elif kind == "coin":
        # três moedas, a da frente com o castelo cunhado
        for x, y in ((9.2, 7.2), (15.4, 8.6), (11.4, 14.4)):
            E(x - 6.2, y - 6.2, x + 6.2, y + 6.2, (120, 84, 30, 255))
            E(x - 5.6, y - 5.6, x + 5.6, y + 5.6, G)
            E(x - 4.3, y - 4.3, x + 4.3, y + 4.3, (196, 148, 58, 255), 0.7)
        P([(8.6, 17.4), (8.6, 11.6), (10, 11.6), (10, 13), (10.8, 13), (10.8, 11.6), (12, 11.6), (12, 13), (12.8, 13), (12.8, 11.6), (14.2, 11.6), (14.2, 17.4)], (120, 84, 30, 255))
    elif kind == "fish":
        n = 14
        up = [(3 + 13.4 * k / n, 12 - 4.6 * math.sin(math.pi * (k / n) ** 0.8)) for k in range(n + 1)]
        P(up + [(x, 24 - y) for x, y in reversed(up)], M)
        P([(15.2, 12), (21.6, 6.6), (20.2, 12), (21.6, 17.4)], M)
        P([(8.4, 7.8), (13, 5.2), (13.4, 8.6)], (170, 178, 190, 255))
        E(5.4, 9.8, 7.4, 11.8, K)
        L([(9.4, 8.6), (8.6, 12), (9.4, 15.4)], (120, 128, 140, 255), 0.8)
    elif kind == "anchor":
        L([(12, 5), (12, 20)], M, 1.8)
        E(10, 2, 14, 6, M, 1.2)
        L([(8, 8.4), (16, 8.4)], M, 1.6)
        d.arc([4 * u, 8 * u, 20 * u, 21 * u], 10, 170, fill=M, width=int(1.8 * u))
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    sh.paste((18, 10, 6, 210), (int(0.5 * u), int(0.7 * u)), icn.split()[3])
    im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(ss)))
    im.alpha_composite(icn)
    d = ImageDraw.Draw(im)
    for g, c in ((0, (52, 36, 24, 255)), (2, (136, 99, 62, 255)), (3, (60, 42, 28, 255))):
        d.rectangle([g * ss, g * ss, (S - 1 - g) * ss, (S - 1 - g) * ss], outline=c, width=ss * 2)
    return im.resize((S, S), Image.LANCZOS)


def d_shield_back(W=64, H=72):
    """costas do escudo: tábuas no mesmo recorte da face"""
    a = np.array(d_shield(W, H))
    b = np.array(t_planks_d().convert("RGB").resize((W, H), Image.LANCZOS))
    a[..., :3] = b
    return Image.fromarray(a, "RGBA")


def d_reed():
    """touceira de taboa: folhas em lâmina e as espigas marrons"""
    r = rng(921)
    S = 96
    im, d, ss = canvas(S, S)
    for k in range(34):
        x = S * (0.16 + 0.68 * r.random())
        h = S * (0.5 + 0.42 * r.random())
        dx = (x - S / 2) * 0.35 + (r.random() - 0.5) * 16
        w = 1.3 + r.random() * 1.3
        g = 0.62 + r.random() * 0.5
        c = np.array([(98, 124, 58), (122, 142, 66), (84, 108, 54)][int(r.integers(0, 3))], float) * g
        p0, p1, p2 = (x, S), (x + dx * 0.35, S - h * 0.6), (x + dx, S - h)
        d.polygon([((p0[0] - w) * ss, p0[1] * ss), ((p1[0] - w * 0.8) * ss, p1[1] * ss), (p2[0] * ss, p2[1] * ss), ((p1[0] + w * 0.8) * ss, p1[1] * ss), ((p0[0] + w) * ss, p0[1] * ss)], fill=ic(c))
    for k in range(7):
        x = S * (0.24 + 0.52 * r.random())
        h = S * (0.7 + 0.24 * r.random())
        dx = (x - S / 2) * 0.16
        d.line([(x * ss, S * ss), ((x + dx) * ss, (S - h) * ss)], fill=ic(np.array((128, 132, 72), float)), width=int(1.3 * ss))
        y = S - h
        d.rounded_rectangle([(x + dx - 2.2) * ss, (y + 2) * ss, (x + dx + 2.2) * ss, (y + 15) * ss], radius=2 * ss, fill=ic(np.array((104, 66, 38), float)))
        d.line([((x + dx) * ss, y * ss), ((x + dx) * ss, (y - 5) * ss)], fill=ic(np.array((150, 128, 84), float)), width=int(1.1 * ss))
    return down(im, S, S, (98, 120, 58))


def d_lily():
    """folhas de vitória-régia vistas de cima, uma com flor"""
    S = 96
    im, d, ss = canvas(S, S)
    r = rng(922)
    for x, y, q, a in ((34, 36, 25, 20), (68, 58, 21, 150), (36, 74, 16, 260), (72, 24, 13, 80)):
        c = np.array((84, 122, 62), float) * (0.9 + r.random() * 0.24)
        d.pieslice([(x - q) * ss, (y - q) * ss, (x + q) * ss, (y + q) * ss], a + 14, a + 346, fill=ic(c))
        d.arc([(x - q) * ss, (y - q) * ss, (x + q) * ss, (y + q) * ss], a + 14, a + 346, fill=ic(c * 1.25), width=int(1.6 * ss))
        for k in range(9):
            t = math.radians(a + 30 + k * 37)
            d.line([(x * ss, y * ss), ((x + math.cos(t) * q * 0.9) * ss, (y + math.sin(t) * q * 0.9) * ss)], fill=ic(c * 0.82), width=int(0.8 * ss))
    for ring, q, c in ((8, 9, (238, 214, 220)), (6, 6, (250, 236, 238))):
        for k in range(ring):
            t = k / ring * 2 * math.pi
            leaf(d, 33, 35, q, 2.4, t, np.array(c, float), ss)
    d.ellipse([(33 - 2) * ss, (35 - 2) * ss, (33 + 2) * ss, (35 + 2) * ss], fill=(236, 190, 84, 255))
    return down(im, S, S, (84, 122, 62))


DECALS = {k[2:]: v for k, v in list(globals().items()) if k.startswith("d_")}
del DECALS["face_b"]
DECALS["logend"] = t_logend
for _k in ("axe", "pick", "wheat", "anvil", "horse", "bow", "swords", "gear", "anchor", "mortar", "cannon", "coin", "fish"):
    DECALS["sign_" + _k] = (lambda k: (lambda: sign(k)))(_k)
# as insígnias dos 16 reinos: o jogo troca "em1" pela da cor de quem usa
for _k in range(1, 17):
    DECALS["em%d" % _k] = (lambda k: (lambda: __import__("brasoes").insignia(k, 64)))(_k)


if __name__ == "__main__":
    import sys
    names = list(TILES) + list(DECALS)
    W = 12
    sh = Image.new("RGBA", (W * 136, ((len(names) + W - 1) // W) * 146), (60, 70, 60, 255))
    dd = ImageDraw.Draw(sh)
    for k, n in enumerate(names):
        im = (TILES.get(n) or DECALS[n])()
        x, y = (k % W) * 136 + 4, (k // W) * 146 + 14
        sh.paste(im, (x, y), im)
        dd.text((x, y - 12), n, fill=(255, 255, 0, 255))
    sh.save(sys.argv[1])
