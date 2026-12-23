# Peças para o GIF e os banners da Oficina, pintadas com os modelos e as fontes do próprio jogo.
#   escudo(k, S)        -> RGBA do escudo do reino k (1..16), de frente, com luz de verdade
#   figura(u, anim, ...) -> RGBA de uma unidade numa pose
#   ouro(texto, tam)    -> RGBA do texto na fonte do título, em ouro velho com contorno
#   python arte.py      -> guarda tudo em _fontes/previa/arte/ (demora; gif e banners leem dali)
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

AQUI = os.path.dirname(os.path.abspath(__file__))
PASTA = os.path.join(AQUI, "previa", "arte")
FONTE = os.path.join(AQUI, "..", "stockade", "resource", "fonts", "stockade_title.ttf")
CORPO = os.path.join(AQUI, "..", "stockade", "resource", "fonts", "stockade_body_bold.ttf")
_ctx = None


def ctx():
    global _ctx
    if _ctx is None:
        import render
        _ctx = render.setup()
    return _ctx


def recortado(tris, cam, A):
    """pinta duas vezes, sobre preto e sobre branco: a diferença é a transparência"""
    import render
    a, b = render.render(tris, cam, A, (0, 0, 0)), render.render(tris, cam, A, (255, 255, 255))
    al = 1 - np.clip((b - a).mean(2) / 255, 0, 1)
    c = a / np.maximum(al[..., None], 1e-3)
    return Image.fromarray(np.clip(np.dstack([c, al * 255]), 0, 255).astype(np.uint8), "RGBA")


def escudo(k, S=420, redondo=False, ss=2):
    import render, unidades, brasoes
    atlas, rigs, props, A, T, D = ctx()
    B = render.builder(atlas, A, T, D, 0)
    for d in (unidades.ROUND() if redondo else unidades.HEATER()):
        B.prim(d, brasoes.CORES[k - 1])
    z = 0 if redondo else -1.5
    cam = render.Cam((6, 62, z + 9), (0, 0.8, z), 22, S * ss, S * ss)
    im = recortado(B.tris, cam, A).resize((S, S), Image.LANCZOS)
    a = np.array(im, float)
    # brilho que escorre do alto: metal e couro encerado
    y, x = np.mgrid[0:S, 0:S] / S
    g = np.exp(-(((x + y * 0.5 - 0.62) / 0.11) ** 2)) * 0.2
    a[..., :3] = np.clip(a[..., :3] * 1.12 + g[..., None] * 255 * 0.5, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def figura(u, anim, fr, cor, olho, S=700, alvo=(4, 0, 30), raio=34, fov=24, ss=2):
    import render, malha, brasoes
    atlas, rigs, props, A, T, D = ctx()
    B = render.builder(atlas, A, T, D, 0.2)
    malha.rig_mesh(B, rigs[u], anim, fr, brasoes.CORES[cor - 1])
    e = np.array(olho, float)
    e /= np.linalg.norm(e)
    ct = np.array(alvo, float)
    cam = render.Cam(ct + e * raio / np.tan(np.radians(fov / 2)), ct, fov, S * ss, S * ss)
    return recortado(B.tris, cam, A).resize((S, S), Image.LANCZOS)


def ouro(txt, tam, contorno=4, fonte=FONTE, cores=((255, 236, 176), (222, 168, 78)), tinta=(34, 21, 12), sombra=True, espaco=0):
    q = 3
    f = ImageFont.truetype(fonte, tam * q)
    larg = [f.getlength(c) + espaco * q for c in txt]
    bb = f.getbbox(txt)
    W, H = int(sum(larg) if espaco else bb[2] - bb[0]) + contorno * 2 * q + 24 * q, bb[3] - bb[1] + contorno * 2 * q + 24 * q
    m, e = Image.new("L", (W, H), 0), Image.new("L", (W, H), 0)
    x, y = contorno * q + 12 * q - (0 if espaco else bb[0]), contorno * q + 12 * q - bb[1]
    for im, sw in ((m, 0), (e, contorno * q)):
        d = ImageDraw.Draw(im)
        if espaco:
            xx = x
            for c, l in zip(txt, larg):
                d.text((xx, y), c, font=f, fill=255, stroke_width=sw, stroke_fill=255)
                xx += l
        else:
            d.text((x, y), txt, font=f, fill=255, stroke_width=sw, stroke_fill=255)
    w, h = W // q, H // q
    m, e = m.resize((w, h), Image.LANCZOS), e.resize((w, h), Image.LANCZOS)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if sombra:
        s = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        s.putalpha(e.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.75)))
        out.alpha_composite(s, (0, 0))
    t = Image.new("RGBA", (w, h), tinta + (0,))
    t.putalpha(e)
    out.alpha_composite(t)
    yy = (np.mgrid[0:h, 0:w][0] - 12 - contorno) / max(1, h - 24 - contorno * 2)
    hm = np.array(m.filter(ImageFilter.GaussianBlur(max(0.8, tam * 0.016))), float) / 255
    gy, gx = np.gradient(hm)
    li = np.clip(1 + (gy + gx * 0.5) * 2.2, 0.62, 1.4)
    a, b = np.array(cores[0], float), np.array(cores[1], float)
    c = (a + (b - a) * np.clip(yy, 0, 1)[..., None]) * li[..., None]
    out.alpha_composite(Image.fromarray(np.dstack([np.clip(c, 0, 255), np.array(m, float)]).astype(np.uint8), "RGBA"))
    return out


def peca(nome):
    return Image.open(os.path.join(PASTA, nome + ".png")).convert("RGBA")


if __name__ == "__main__":
    os.makedirs(PASTA, exist_ok=True)
    so = sys.argv[1:]
    for k in range(1, 17):
        if not so or "escudos" in so:
            escudo(k).save(os.path.join(PASTA, "escudo%d.png" % k))
    if not so or "figuras" in so:
        figura("swordsman", "attack", 6, 1, (0.9, 0.62, 0.16), alvo=(4, 0, 32), raio=38).save(os.path.join(PASTA, "espadachim.png"))
        figura("swordsman", "guard", 4, 2, (0.95, -0.35, 0.14), alvo=(6, 0, 28), raio=33).save(os.path.join(PASTA, "defesa.png"))
        figura("archer", "attack", 15, 4, (0.45, -0.95, 0.14), alvo=(4, 0, 32), raio=36).save(os.path.join(PASTA, "arqueiro.png"))
        figura("knight", "attack", 7, 1, (0.75, -0.8, 0.16), alvo=(4, 0, 44), raio=56).save(os.path.join(PASTA, "cavaleiro.png"))
        figura("spearman", "guard", 4, 3, (0.9, 0.55, 0.14), alvo=(6, 0, 34), raio=42).save(os.path.join(PASTA, "lanceiro.png"))
    print("arte ok")
