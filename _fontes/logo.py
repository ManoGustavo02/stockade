# Ícone da lista de modos (icon24.png, 32x32 como os do próprio jogo) e logo do menu principal (logo.png).
#   python logo.py
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import ui2
from ui2 import Pen, RED, GOLD, STEEL, DARK, WOOD, PAPER_

HERE = os.path.dirname(os.path.abspath(__file__))
GMD = os.path.join(HERE, "..", "stockade", "gamemodes", "stockade")
FONT = os.path.join(HERE, "..", "stockade", "resource", "fonts", "stockade_title.ttf")


def icon(S=32):
    """castelo de frente que ocupa o quadro inteiro: duas torres, portão e bandeira vermelha"""
    p = Pen()
    st, dk = (206, 200, 186), (150, 144, 134)
    p.L([(12, 9), (12, 0.9)], 1.1, WOOD).P([(12.4, 0.8), (19.6, 2.4), (12.4, 5.2)], RED)
    p.R(6, 10, 18, 23.2, dk)                                            # miolo
    for x in (7.2, 10.6, 14):
        p.R(x, 7.8, x + 2.4, 11, dk)
    for x in (0.8, 16):                                                 # torres
        p.R(x, 9, x + 7.2, 23.2, st)
        for k in range(3):
            p.R(x - 0.3 + k * 2.7, 6, x + 1.7 + k * 2.7, 10, st)
        p.R(x + 2.9, 12.6, x + 4.3, 16.4, DARK)
    p.P([(8.6, 23.2), (8.6, 17), (12, 13.6), (15.4, 17), (15.4, 23.2)], DARK)
    p.P([(9.6, 23.2), (9.6, 17.5), (12, 15), (14.4, 17.5), (14.4, 23.2)], WOOD)
    im = p.done(S * 4)
    bb = im.getbbox()
    im = im.crop(bb)
    k = min(S / im.width, S / im.height)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    a = np.array(im, float)
    a[..., 3] = np.clip(a[..., 3] * 1.25, 0, 255)
    im = Image.fromarray(a.astype(np.uint8), "RGBA").filter(ImageFilter.UnsharpMask(0.8, 70, 0))
    out = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    out.paste(im, ((S - im.width) // 2, S - im.height))
    return out


def logo(H=128):
    """castelo de verdade do jogo ao lado do nome em ouro velho"""
    pl = Image.open(os.path.join(ui2.MAT, "plates.png")).crop((0, 0, 512, 512))
    pl = pl.crop(pl.getbbox())
    k = H / pl.height
    pl = pl.resize((round(pl.width * k), H), Image.LANCZOS)
    f = ImageFont.truetype(FONT, 104)
    tb = f.getbbox("Stockade")
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    W = pl.width + tw + 40
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    tx, ty = pl.width + 14 - tb[0], (H - th) // 2 - tb[1]
    q = 4                                                              # letra em 4x para o contorno sair liso
    F = ImageFont.truetype(FONT, 104 * q)
    big = Image.new("L", (W * q, H * q), 0)
    ImageDraw.Draw(big).text((tx * q, ty * q), "Stockade", font=F, fill=255)
    edge = Image.new("L", big.size, 0)
    ImageDraw.Draw(edge).text((tx * q, ty * q), "Stockade", font=F, fill=255, stroke_width=4 * q, stroke_fill=255)
    m, e = big.resize((W, H), Image.LANCZOS), edge.resize((W, H), Image.LANCZOS)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sh.putalpha(e.filter(ImageFilter.GaussianBlur(4)).point(lambda v: int(v * 0.7)))
    im.alpha_composite(sh, (0, 0))
    dark = Image.new("RGBA", (W, H), (36, 23, 13, 0)); dark.putalpha(e); im.alpha_composite(dark)
    y = (np.mgrid[0:H, 0:W][0] - ty - tb[1]) / th
    hm = np.array(m.filter(ImageFilter.GaussianBlur(1.6)), float) / 255
    gy, gx = np.gradient(hm)
    li = np.clip(1 + (gy * 1.0 + gx * 0.5) * 2.2, 0.6, 1.5)
    c = np.stack([252 - 48 * y, 226 - 84 * y, 150 - 92 * y], -1) * li[..., None]
    gold = Image.fromarray(np.dstack([np.clip(c, 0, 255), np.array(m, float)]).astype(np.uint8), "RGBA")
    im.alpha_composite(gold)
    im.alpha_composite(pl, (2, 0))
    return im


if __name__ == "__main__":
    icon().save(os.path.join(GMD, "icon24.png"))
    logo().save(os.path.join(GMD, "logo.png"))
