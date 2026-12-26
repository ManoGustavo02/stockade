# Retratos das tropas e das construções para o guia do GitHub (docs/img), com os modelos do próprio jogo.
#   python guia_img.py                 -> todos (demora uns minutos)
#   python guia_img.py placas          -> as placas do README
#   python guia_img.py u_archer b_mill  -> só estes
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import arte

AQUI = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(AQUI, "..", "docs", "img")
VERMELHO = 1


def retrato(tris, olho, S=420, fov=26, folga=1.04):
    """recorte transparente do modelo, com a sombra dele deitada no chão"""
    import render
    A = arte.ctx()[3]
    P = np.array([p for t in tris for p in t[:3]], float)
    alvo = (P.min(0) + P.max(0)) / 2
    e = np.array(olho, float)
    e /= np.linalg.norm(e)
    ss = 2
    cam = render.Cam(alvo + e * 1000, alvo, fov, S * ss, S * ss)
    # aproxima até o modelo encher o quadro
    r = P - alvo
    raio = max(np.abs(r @ cam.r).max(), np.abs(r @ cam.u).max()) * 1.12
    d = raio * folga / np.tan(np.radians(fov / 2)) + np.abs(r @ cam.f).max() * 0.6
    cam = render.Cam(alvo + e * d, alvo, fov, S * ss, S * ss)
    im = arte.recortado(tris, cam, A)
    som = Image.new("L", im.size, 0)
    dr = ImageDraw.Draw(som)
    def tela(p):
        q = np.array([p[0] + p[2] * 0.15, p[1] - p[2] * 0.12, 0.0]) - cam.eye
        z = q @ cam.f
        return im.width / 2 + cam.k * (q @ cam.r) / z, im.height / 2 - cam.k * (q @ cam.u) / z
    for t in tris:
        dr.polygon([tela(p) for p in t[:3]], fill=255)
    som = som.filter(ImageFilter.GaussianBlur(S * ss / 90)).point(lambda v: int(v * 0.42))
    base = Image.new("RGBA", im.size, (10, 12, 8, 0))
    base.putalpha(som)
    base.alpha_composite(im)
    return base.resize((S, S), Image.LANCZOS)


def tropa(u, anim="idle", fr=0, olho=(1, 0.62, 0.5), S=420, cor=VERMELHO):
    import render, malha, brasoes
    atlas, rigs, props, A, T, D = arte.ctx()
    B = render.builder(atlas, A, T, D, 0.2)
    malha.rig_mesh(B, rigs[u], anim, fr, brasoes.CORES[cor - 1])
    return retrato(B.tris, olho, S)


def casa(pecas, olho=(0.62, 1.0, 0.72), S=460, cor=VERMELHO):
    """pecas: nome, ou (nome, x, y, z, giro)"""
    import render, brasoes, obras
    atlas, rigs, props, A, T, D = arte.ctx()
    B = render.builder(atlas, A, T, D, 0.3)
    for p in pecas:
        n, x, y, z, g = (p, 0, 0, 0, 0) if isinstance(p, str) else p
        for d in obras.moved(props[n], x, y, z, g):
            B.prim(d, brasoes.CORES[cor - 1])
    return retrato(B.tris, olho, S)


TROPAS = {
    "peasant": ("chop", 5), "spearman": ("idle", 3), "swordsman": ("attack", 4), "archer": ("attack", 15), "knight": ("idle", 0),
    "ram": ("idle", 0), "catapult": ("idle", 0), "transport": ("idle", 0), "warship": ("idle", 0), "doctor": ("idle", 0),
    "musketeer": ("idle", 0), "cannon": ("idle", 0), "king": ("idle", 0), "trojan": ("idle", 0), "cart": ("idle", 0), "wolf": ("walk", 2), "bear": ("walk", 2), "deer": ("idle", 0),
}
CASAS = {k: [k] for k in ("keep", "house", "house_l2", "house_l3", "lumbercamp", "minecamp", "barracks", "range", "stable",
                          "workshop", "smithy", "tower", "port", "infirmary", "foundry", "hall", "market", "fishery", "coop")}
CASAS["mill"] = ["mill", ("mill_sails", 72, 108, 136, 0)]
CASAS["wall"] = [("wall_post", -96, 0, 0, 0), ("wall_arm", -96, 0, 0, 0), ("wall_mid", -48, 0, 0, 0), ("wall_arm", -48, 0, 0, 0), ("wall_arm", -48, 0, 0, 180),
                 ("wall_arm", 0, 0, 0, 180), ("wall_post", 0, 0, 0, 0), ("wall_arm", 0, 0, 0, 90), ("wall_arm", 0, 48, 0, -90), ("wall_post", 0, 48, 0, 0)]
CASAS["palisade"] = [("palisade" + n[4:], x, y, z, g) for n, x, y, z, g in CASAS["wall"]]
CASAS["sgate"] = ["sgate", ("sgate_leaf", 42, 24, 0, -40), ("sgate_leaf", 102, 24, 0, 220)]
CASAS["pgate"] = ["pgate", ("pgate_leaf", 24, 24, 0, -40), ("pgate_leaf", 120, 24, 0, 220)]
CASAS["farm"] = ["farm", "farm_crop2"]
for _n in ("bridge", "road"):
    CASAS[_n] = [(_n, x, 0, 0, 0) for x in (0, 48, 96, 144)]


def guarda(im, nome):
    os.makedirs(IMG, exist_ok=True)
    c = im.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox()
    im = im.crop((max(0, c[0] - 6), max(0, c[1] - 6), min(im.width, c[2] + 6), min(im.height, c[3] + 6)))
    im.save(os.path.join(IMG, nome + ".webp"), quality=90, method=6)


def placas():
    """as quatro placas que abrem o guia no README, em inglês e português"""
    import banners
    from PIL import ImageEnhance
    W, H = 760, 330
    pl = Image.open(os.path.join(banners.MAT, "plates.png")).convert("RGBA")
    vila = Image.open(os.path.join(IMG, "village.jpg")).convert("RGB")
    vila = vila.resize((W, vila.height * W // vila.width), Image.LANCZOS)
    chao = ImageEnhance.Brightness(Image.open(os.path.join(banners.MAT, "table.jpg")).convert("RGB").crop((80, 80, 80 + W, 80 + H))).enhance(0.62)
    for nome, k, textos in (("units", 1, ("Units", "Tropas")), ("buildings", 0, ("Buildings", "Construções")),
                            ("modes", None, ("Ways to play", "Modos de jogo")), ("maker", 2, ("Map maker", "Criador de mapas"))):
        for lang, t in zip(("en", "pt"), textos):
            if k is None:
                im = vila.crop((0, (vila.height - H) // 2, W, (vila.height - H) // 2 + H)).convert("RGBA")
                a = np.array(im.convert("RGB"), float)
                x = np.linspace(0, 1, W)[None, :, None]
                im = Image.fromarray((a * np.clip(0.12 + x * 1.35, 0, 1)).astype(np.uint8)).convert("RGBA")
            else:
                im = chao.convert("RGBA")
                f = pl.crop((k * 512, 0, k * 512 + 512, 512))
                f = f.crop(f.getbbox())
                e = min((H - 24) / f.height, 330 / f.width)
                f = f.resize((int(f.width * e), int(f.height * e)), Image.LANCZOS)
                im.alpha_composite(f, (W - 28 - (330 + f.width) // 2, (H - f.height) // 2))
            tam = 66
            g = arte.ouro(t, tam)
            while g.width > 400:
                tam -= 2
                g = arte.ouro(t, tam)
            im.alpha_composite(g, (26, (H - g.height) // 2))
            banners.moldura(im.convert("RGB"), 16).convert("RGB").save(os.path.join(IMG, "nav_%s_%s.jpg" % (nome, lang)), quality=88, optimize=True)


if __name__ == "__main__":
    if sys.argv[1:] == ["placas"]:
        placas()
        sys.exit()
    for n in sys.argv[1:] or ["u_" + u for u in TROPAS] + ["b_" + b for b in CASAS]:
        if n[0] == "u":
            guarda(tropa(n[2:], *TROPAS[n[2:]]), n)
        else:
            guarda(casa(CASAS[n[2:]]), n)
