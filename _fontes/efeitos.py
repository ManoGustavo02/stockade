# Texturas dos efeitos do Stockade: véu da névoa de guerra (mist.png, ladrilha sem emenda)
# e espuma da esteira dos navios (foam.png).   python efeitos.py
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
MAT = os.path.join(HERE, "..", "stockade", "materials", "stockade")


def periodic(S, rng, lo, width):
    """ruído filtrado na frequência: fecha nas bordas, então ladrilha sem emenda"""
    fy = np.fft.fftfreq(S)[:, None]
    fx = np.fft.fftfreq(S)[None, :]
    f = np.sqrt(fx * fx + fy * fy)
    n = rng.standard_normal((S, S))
    o = np.real(np.fft.ifft2(np.fft.fft2(n) * np.exp(-((f - lo) ** 2) / (2 * width * width))))
    return (o - o.mean()) / (o.std() + 1e-9)


def mist(S=512, seed=3):
    """véu de bruma: nuvens largas puxadas em fiapos (ruído torcido por outro ruído), sem emenda.
    Nunca chega a vazio nem a cheio: dois véus destes, cada um andando para um lado, se misturam sem mancha dura"""
    rng = np.random.default_rng(seed)
    base, wx, wy = fbm(S, rng, 2.0), fbm(S, rng, 2.3), fbm(S, rng, 2.3)
    y, x = np.mgrid[0:S, 0:S].astype(float)
    fx, fy = (x + wx * S * 0.045) % S, (y + wy * S * 0.03) % S
    x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - x0, fy - y0
    x1, y1 = (x0 + 1) % S, (y0 + 1) % S
    x0, y0 = x0 % S, y0 % S
    v = (base[y0, x0] * (1 - tx) + base[y0, x1] * tx) * (1 - ty) + (base[y1, x0] * (1 - tx) + base[y1, x1] * tx) * ty
    v = np.clip((v + 1.9) / 3.8, 0, 1)
    a = 0.1 + 0.9 * v * v * (3 - 2 * v)
    l = 0.93 + 0.07 * v
    return Image.fromarray(np.dstack([l * 246, l * 250, l * 255, a * 255]).astype(np.uint8), "RGBA")


def foam(S=64, seed=7):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:S, 0:S]
    c = (S - 1) / 2
    d = np.sqrt((x - c) ** 2 + (y - c) ** 2) / c
    ang = np.arctan2(y - c, x - c)
    edge = 0.84 + 0.05 * np.sin(ang * 3 + 1.3) + 0.03 * np.sin(ang * 7)
    base = np.clip(1 - d / edge, 0, 1)
    grain = rng.random((S, S))
    a = np.clip(base * 1.3, 0, 1) ** 0.8 * (0.6 + 0.4 * grain)
    # bolhas: anel mais claro perto da borda
    ring = np.exp(-((d - edge * 0.72) ** 2) / 0.01) * 0.35
    a = np.clip(a + ring * (d < edge), 0, 1)
    rgb = np.full((S, S, 3), 255, np.uint8)
    return Image.fromarray(np.dstack([rgb, (a * 255).astype(np.uint8)]), "RGBA")


def ragged(S, seed, rim=0.16, power=0.5):
    """máscara de remendo no chão: cheia no meio, borda comida por ruído (sem quadrado aparente)"""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:S, 0:S] / (S - 1)
    d = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) / rim
    # cantos arredondados
    cx, cy = np.maximum(0, 1 - np.minimum(x, 1 - x) / 0.2), np.maximum(0, 1 - np.minimum(y, 1 - y) / 0.2)
    d = d - np.sqrt(cx * cx + cy * cy) * 0.75 + 0.45
    n = periodic(S, rng, 0.0, 0.02) * power + periodic(S, rng, 0.05, 0.03) * 0.22 + periodic(S, rng, 0.2, 0.1) * 0.1
    edge = np.clip(np.minimum(x, 1 - x) * S / 5, 0, 1) * np.clip(np.minimum(y, 1 - y) * S / 5, 0, 1)
    a = np.clip((d + n * 0.8) * 1.15, 0, 1)
    return a * a * (3 - 2 * a) * edge


def patch(tile, S, seed, reps, alpha=0.94, **k):
    import tex2
    t = np.array(tex2.TILES[tile]().convert("RGB"))
    t = np.tile(t, (reps, reps, 1))
    im = np.array(Image.fromarray(t).resize((S, S), Image.LANCZOS), float)
    rng = np.random.default_rng(seed + 5)
    im *= (1 + periodic(S, rng, 0.0, 0.012) * 0.09)[..., None]
    a = ragged(S, seed, **k) * alpha
    return Image.fromarray(np.dstack([np.clip(im, 0, 255), a * 255]).astype(np.uint8), "RGBA")


def shadow(S=128):
    y, x = np.mgrid[0:S, 0:S]
    d = np.sqrt((x - S / 2 + 0.5) ** 2 + (y - S / 2 + 0.5) ** 2) / (S / 2)
    a = np.clip(1 - d, 0, 1) ** 1.35
    return Image.fromarray(np.dstack([np.zeros((S, S, 3)), a * 255]).astype(np.uint8), "RGBA")


def fbm(S, rng, beta):
    f = np.sqrt(np.fft.fftfreq(S)[:, None] ** 2 + np.fft.fftfreq(S)[None, :] ** 2)
    f[0, 0] = 1
    o = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((S, S))) / np.maximum(f, 1.5 / S) ** beta))
    return (o - o.mean()) / o.std()


def trail(W=128, H=16):
    """rastro da flecha: some para trás e nas bordas"""
    y, x = np.mgrid[0:H, 0:W]
    a = (x / (W - 1)) ** 1.6 * np.clip(1 - np.abs(y - H / 2 + 0.5) / (H / 2), 0, 1) ** 1.5
    return Image.fromarray(np.dstack([np.full((H, W, 3), 255), a * 255]).astype(np.uint8), "RGBA")


def rockface(S=512, seed=31):
    """paredão: camadas inclinadas, fendas e lascas; ladrilha sem emenda"""
    rng = np.random.default_rng(seed)
    def fb(beta, k=0):
        f = np.sqrt(np.fft.fftfreq(S)[:, None] ** 2 + np.fft.fftfreq(S)[None, :] ** 2)
        f[0, 0] = 1
        o = np.real(np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed + k).standard_normal((S, S))) / np.maximum(f, 2.5 / S) ** beta))
        return (o - o.mean()) / o.std()
    y, x = np.mgrid[0:S, 0:S] / S
    big, mid, fine = fb(1.7, 1), fb(1.2, 2), fb(0.5, 3)
    # estratos: ondas presas a um número inteiro de voltas, então fecham na borda
    st = np.sin((y * 9 + x * 2) * 2 * np.pi + big * 1.5) * 0.5 + np.sin((y * 21 - x * 3) * 2 * np.pi + mid * 1.1) * 0.3
    crack = np.exp(-(np.abs(fb(1.5, 4)) / 0.05)) + np.exp(-(np.abs(fb(1.35, 5)) / 0.035)) * 0.7
    h = big * 0.6 + st * 0.55 + mid * 0.4 + fine * 0.04 - crack * 1.5
    gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    l = np.clip(0.94 + gy * 0.9 + gx * 0.5, 0.45, 1.35)
    c = np.array([150, 142, 132.0])[None, None] * (1 + big[..., None] * np.array([0.05, 0.04, 0.03]) + mid[..., None] * 0.04)
    li = np.clip(fb(1.1, 6) - 1.1, 0, 1)[..., None] * 0.5      # líquen
    c = c * (1 - li) + np.array([128, 134, 96.0]) * li
    c = c * l[..., None] * (1 - np.clip(crack, 0, 1) * 0.42)[..., None]
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), "RGB")


def turf(S=512, seed=41):
    """relva rala que sobe no pé da montanha"""
    import tex2
    t = np.array(tex2.TILES["rock_top"]().convert("RGB"), float)
    t = np.tile(t, (4, 4, 1))[:S, :S]
    rng = np.random.default_rng(seed)
    n = periodic(S, rng, 0.0, 0.012)
    f = periodic(S, rng, 0.16, 0.08)
    c = np.array([92, 104, 56.0])[None, None] * (1 + n[..., None] * np.array([0.12, 0.07, 0.07]) + f[..., None] * 0.12)
    return Image.fromarray(np.clip(c * 0.75 + t * 0.25, 0, 255).astype(np.uint8), "RGB")


if __name__ == "__main__":
    rockface().save(os.path.join(MAT, "rock.jpg"), quality=90)
    turf().save(os.path.join(MAT, "turf.jpg"), quality=88)
    for name, im in (("mist", mist()), ("foam", foam()), ("shadow", shadow()), ("trail", trail()),
                     ("earth", patch("dirt", 512, 21, 3)), ("field", patch("soil", 512, 25, 3, 0.98, rim=0.07, power=0.3)),
                     ("cobbled", patch("cobble", 512, 27, 4, 0.97, rim=0.1, power=0.4))):
        im.save(os.path.join(MAT, name + ".png"), optimize=True)
    print("ok")
