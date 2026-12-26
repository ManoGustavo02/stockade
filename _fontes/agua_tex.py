# Texturas da água e das estradas da 1.4.0: flor d'água, brilho do céu, lama da margem, calçamento e anel na água.
# Todas ladrilham sem emenda; a borda macia vem da malha (cl_water.lua, cl_works.lua).   python agua_tex.py
import os
import numpy as np
from PIL import Image
from efeitos import fbm, periodic, MAT


def warp(img, wx, wy):
    """puxa a imagem por dois ruídos, dando a volta nas bordas"""
    S = img.shape[0]
    y, x = np.mgrid[0:S, 0:S].astype(float)
    fx, fy = (x + wx) % S, (y + wy) % S
    x0, y0 = np.floor(fx).astype(int) % S, np.floor(fy).astype(int) % S
    tx, ty = fx - np.floor(fx), fy - np.floor(fy)
    x1, y1 = (x0 + 1) % S, (y0 + 1) % S
    if img.ndim == 3:
        tx, ty = tx[..., None], ty[..., None]
    return (img[y0, x0] * (1 - tx) + img[y0, x1] * tx) * (1 - ty) + (img[y1, x0] * (1 - tx) + img[y1, x1] * tx) * ty


def water(S=512, seed=11):
    """dorso das ondas miúdas: claro onde espelha o céu, escuro onde se vê o fundo"""
    rng = np.random.default_rng(seed)
    big = fbm(S, rng, 2.1)
    h = fbm(S, rng, 1.9) * 0.6 + periodic(S, rng, 0.022, 0.010) * 0.8 + periodic(S, rng, 0.055, 0.02) * 0.34
    h = warp(h, fbm(S, rng, 2.2) * 9, fbm(S, rng, 2.2) * 9)
    gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    sl = gy * 0.8 + gx * 0.45
    sl = sl / sl.std()
    sky = np.clip(0.5 + sl * 0.27 + big * 0.07, 0, 1)
    sky = sky * sky * (3 - 2 * sky)
    lo, hi = np.array([138, 150, 146.0]), np.array([214, 226, 232.0])
    c = lo + (hi - lo) * sky[..., None]
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), "RGB")


def glint(S=512, seed=12):
    """lampejos: só onde a inclinação da onda aponta para o sol, então saem curtos, deitados e desiguais"""
    rng = np.random.default_rng(seed)
    a = np.zeros((S, S))
    for f, w, k in ((0.03, 0.014, 0.9), (0.055, 0.02, 0.6)):
        h = warp(periodic(S, rng, f, w), fbm(S, rng, 2.1) * 9, fbm(S, rng, 2.1) * 9)
        h = h[(np.arange(S) * 2) % S]        # cristas mais compridas que largas
        gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
        gy, gx = gy / gy.std(), gx / gx.std()
        a += np.exp(-((gy - 1.5) ** 2 / 0.16 + (gx - 0.3) ** 2 / 0.5)) * k
    a *= np.clip(fbm(S, rng, 1.7) * 0.55 + 0.45, 0, 1.2)
    soft = np.clip(fbm(S, rng, 2.0) * 0.5 - 0.1, 0, 1) * 0.12
    a = np.clip(a + soft, 0, 1)
    rgb = np.full((S, S, 3), (232, 242, 248), float)
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")


def mud(S=512, seed=13):
    """lama molhada: escura, com poças que brilham, seixos e fiapos de capim"""
    rng = np.random.default_rng(seed)
    big, mid, fine = fbm(S, rng, 1.9), fbm(S, rng, 1.3), fbm(S, rng, 0.6)
    h = big * 0.5 + mid * 0.45 + fine * 0.10
    gy, gx = np.roll(h, -1, 0) - np.roll(h, 1, 0), np.roll(h, -1, 1) - np.roll(h, 1, 1)
    l = np.clip(1 + gy * 0.6 + gx * 0.35, 0.7, 1.35)
    c = np.array([90, 77, 58.0]) * (0.96 + big[..., None] * 0.08 + mid[..., None] * 0.07)
    wet = np.clip(-h * 0.9 - 0.35, 0, 1)[..., None]
    c = c * (1 - wet * 0.42) + np.array([96, 104, 104.0]) * wet * 0.26
    c *= l[..., None]
    # seixos: discos achatados com luz em cima e sombra embaixo
    y, x = np.mgrid[0:S, 0:S].astype(float)
    for _ in range(230):
        cx, cy, r = rng.random() * S, rng.random() * S, 1.6 + rng.random() ** 2.6 * 7
        k = rng.uniform(0.65, 0.95)
        R = int(r * 2 + 3)
        ix, iy = np.arange(int(cx) - R, int(cx) + R + 1), np.arange(int(cy) - R, int(cy) + R + 1)
        X, Y = np.meshgrid(ix - cx, iy - cy)
        a = rng.random() * 3.14
        u, v = (X * np.cos(a) + Y * np.sin(a)) / r, (-X * np.sin(a) + Y * np.cos(a)) / (r * k)
        d = np.sqrt(u * u + v * v)
        sh = np.clip(1.25 - np.sqrt((u + 0.1) ** 2 + (v - 0.35) ** 2), 0, 1) * 0.4
        cov = np.clip((1 - d) * r * 0.9, 0, 1)
        tone = np.array([1.0, 0.96, 0.88]) * rng.uniform(104, 152)
        lit = np.clip(1.05 - (v * 0.32 + u * 0.12) - d * d * 0.18, 0.5, 1.3)
        J = np.ix_(iy % S, ix % S)
        q = c[J] * (1 - sh)[..., None]
        c[J] = q * (1 - cov[..., None]) + tone * lit[..., None] * cov[..., None]
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), "RGB")


def road(S=512, seed=14):
    """calçamento gasto: pedras miúdas assentadas na terra, com trechos comidos pelo barro"""
    import tex2
    rng = np.random.default_rng(seed)
    st = np.array(tex2.TILES["cobble"]().convert("RGB"), float)
    di = np.array(tex2.TILES["dirt"]().convert("RGB"), float)
    k = S // st.shape[0]
    st, di = np.tile(st, (k, k, 1)), np.tile(di, (k, k, 1))
    st = warp(st, fbm(S, rng, 2.4) * 7, fbm(S, rng, 2.4) * 7)
    big = fbm(S, rng, 1.7)
    w = np.clip((fbm(S, rng, 1.5) * 0.9 + fbm(S, rng, 0.8) * 0.5 - 0.75) * 1.4, 0, 0.92)[..., None]
    c = st * (1 - w) + di * w * 1.02
    c *= (1 + big * 0.075)[..., None]
    c = c * np.array([1.03, 1.0, 0.94])
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), "RGB")


def ring(S=128):
    """anel fino que se abre na água, com um segundo mais fraco por dentro"""
    y, x = np.mgrid[0:S, 0:S]
    d = np.sqrt((x - S / 2 + 0.5) ** 2 + (y - S / 2 + 0.5) ** 2) / (S / 2)
    a = np.exp(-((d - 0.86) / 0.045) ** 2) + np.exp(-((d - 0.62) / 0.05) ** 2) * 0.45
    t = np.arctan2(y - S / 2, x - S / 2)
    a *= 0.82 + 0.18 * np.sin(t * 3 + 1.1)
    return Image.fromarray(np.dstack([np.full((S, S, 3), 250), np.clip(a, 0, 1) * 235]).astype(np.uint8), "RGBA")


if __name__ == "__main__":
    for n, im in (("water", water()), ("mud", mud()), ("road", road())):
        im.save(os.path.join(MAT, n + ".jpg"), quality=90)
    glint().save(os.path.join(MAT, "glint.png"), optimize=True)
    ring().save(os.path.join(MAT, "ring.png"), optimize=True)
    print({n: os.path.getsize(os.path.join(MAT, n)) // 1024 for n in ("water.jpg", "mud.jpg", "road.jpg", "glint.png", "ring.png")})
