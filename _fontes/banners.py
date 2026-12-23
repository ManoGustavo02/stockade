# Banners da Oficina (1920x1080), com prints e quadros da partida de verdade, sem ampliar mais que 1,15x.
# Inglês grande, português embaixo.    python banners.py [1 2 3 4 5]      (antes: python arte.py)
import os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
import arte

AQUI = os.path.dirname(os.path.abspath(__file__))
WS = os.path.join(AQUI, "..", "workshop")
MAT = os.path.join(AQUI, "..", "stockade", "materials", "stockade")
try:
    from caminhos_locais import PRINTS, VIDEO      # os seus prints e o seu vídeo; ver LEIAME
except ImportError:
    PRINTS, VIDEO = "", ""
W, H = 1920, 1080
CREME = ((250, 242, 222), (226, 208, 170))


def limpa(im, caixa, de, pena=7):
    """cobre um pedaço da interface do jogo com o chão logo ao lado, sem emenda"""
    a = np.array(im, np.float32)
    x0, y0, x1, y1 = caixa
    m = np.zeros(a.shape[:2], np.float32)
    m[y0:y1, x0:x1] = 1
    m = np.minimum(1, np.array(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(pena)), np.float32) / 255 * 2)
    b = np.roll(a, (-de[1], -de[0]), (0, 1))
    m = m[..., None]
    return Image.fromarray(np.clip(a * (1 - m) + b * m, 0, 255).astype(np.uint8))


def impresso(nome, k=1.15, dx=0.5, avisos=False):
    """print inteiro atrás: o corte de cima leva embora a barra do jogo"""
    im = Image.open(os.path.join(PRINTS, nome)).convert("RGB")
    im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    x = int((im.width - W) * dx)
    im = im.crop((x, im.height - H, x + W, im.height))
    im = limpa(im, (0, 0, W, 16), (0, 18))
    im = limpa(im, (0, 700, 262, H), (700 if avisos else 330, 0), 30)                     # minimapa
    im = limpa(im, (1500 + 190, 0, W, 78), (0, 84)) if avisos else im
    im = im.filter(ImageFilter.UnsharpMask(1.6, 55, 2))
    return ImageEnhance.Contrast(im).enhance(1.06)


def quadro(t, caixa=None):
    """quadro do vídeo, do tamanho em que foi gravado"""
    import imageio_ffmpeg
    r = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-loglevel", "error", "-ss", str(t), "-i", VIDEO, "-frames:v", "1",
                        "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    im = Image.frombytes("RGB", (1176, 660), r)
    im = im.crop(caixa) if caixa else im
    return ImageEnhance.Contrast(im.filter(ImageFilter.UnsharpMask(1.3, 50, 2))).enhance(1.05)


def escurece(im, *areas, borda=0.5):
    """áreas (cx, cy, rx, ry, força) mais escuras, para o texto ler bem; e a borda do quadro"""
    a = np.array(im, np.float32)
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    k = 1 - np.clip(((x / W - 0.5) ** 2 + (y / H - 0.5) ** 2) * 2 - 0.16, 0, 1) * borda * 1.6
    for cx, cy, rx, ry, f in areas:
        d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
        k *= 1 - f * np.exp(-d * 1.3)
    a *= np.clip(k, 0, 1)[..., None]
    a = a * np.array([1, 0.985, 0.95])
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGBA")


def cola(im, p, cx, cy, sombra=14, forca=0.8, gira=0):
    if gira:
        p = p.rotate(gira, Image.BICUBIC, expand=True)
    x, y = int(cx - p.width / 2), int(cy - p.height / 2)
    if sombra:
        m = Image.new("L", im.size, 0)
        m.paste(p.getchannel("A"), (x + sombra // 2, y + sombra))
        m = m.filter(ImageFilter.GaussianBlur(sombra)).point(lambda v: int(v * forca))
        s = Image.new("RGBA", im.size, (0, 0, 0, 0))
        s.putalpha(m)
        im.alpha_composite(s)
    t = Image.new("RGBA", im.size, (0, 0, 0, 0))
    t.paste(p, (x, y))
    im.alpha_composite(t)


def texto(im, en, pt, cx, cy, tam=150, tam2=64, larg=1780, vao=0.92):
    """inglês em ouro, grande; português em creme, embaixo. en pode ter mais de uma linha"""
    ls = en.split("\n")
    while max(arte.ouro(l, tam, 8).width for l in ls) > larg:
        tam -= 4
    for i, l in enumerate(ls):
        cola(im, arte.ouro(l, tam, 8), cx, cy + i * tam * vao, 0)
    y = cy + (len(ls) - 1) * tam * vao + tam * 0.5 + tam2 * 0.72
    cola(im, arte.ouro(pt, tam2, 5, cores=CREME), cx, y, 0)
    return y


def moldura(im, esp=20):
    """quadro de carvalho com friso de ouro e cantoneiras de ferro, na textura da mesa do jogo"""
    w, h = im.width + esp * 2, im.height + esp * 2
    t = Image.open(os.path.join(MAT, "table.jpg")).convert("RGB")
    base = ImageEnhance.Brightness(t.crop((60, 60, 60 + min(w, t.width - 60), 60 + min(h, t.height - 60))).resize((w, h), Image.LANCZOS)).enhance(1.15).convert("RGBA")
    d = ImageDraw.Draw(base)
    d.rectangle([0, 0, w - 1, h - 1], outline=(18, 11, 7, 255), width=3)
    d.rectangle([3, 3, w - 4, h - 4], outline=(150, 102, 58, 255), width=1)
    d.rectangle([esp - 5, esp - 5, w - esp + 4, h - esp + 4], outline=(206, 160, 84, 255), width=3)
    d.rectangle([esp - 2, esp - 2, w - esp + 1, h - esp + 1], outline=(20, 12, 8, 255), width=2)
    base.paste(im.convert("RGBA"), (esp, esp))
    return base


def mesa(k=0.74):
    t = Image.open(os.path.join(MAT, "table.jpg")).convert("RGB")
    e = max(W / t.width, H / t.height)
    t = t.resize((int(t.width * e) + 1, int(t.height * e) + 1), Image.LANCZOS).crop((0, 0, W, H))
    return ImageEnhance.Brightness(t).enhance(k)


def esc(k, alt):
    p = arte.peca("escudo%d" % k)
    p = p.crop(p.getbbox())
    return p.resize((int(p.width * alt / p.height), alt), Image.LANCZOS)


def b1():
    im = impresso("20261213172313_1.jpg", 1.15, 0.5)
    im = limpa(limpa(im, (636, 0, 696, 40), (80, 0), 5), (986, 0, 1034, 34), (72, 0), 4)
    im = escurece(im, (960, 760, 900, 250, 0.72), (130, 930, 330, 300, 0.8), (960, 0, 1100, 70, 0.8))
    cola(im, esc(2, 350), 190, 850, gira=7)
    cola(im, esc(1, 420), 310, 838, 18, gira=-5)
    cola(im, esc(4, 350), 1730, 850, gira=-7)
    cola(im, esc(5, 420), 1610, 838, 18, gira=5)
    cola(im, arte.ouro("Stockade", 222, 10), 960, 745, 0)
    cola(im, arte.ouro("Medieval real-time strategy in Garry's Mod", 46, 4, cores=CREME), 960, 880, 0)
    cola(im, arte.ouro("Estratégia medieval em tempo real no Garry's Mod", 37, 4, cores=CREME), 960, 946, 0)
    cola(im, arte.ouro("por Mano Gustavo", 30, 3, cores=CREME), 960, 1030, 0)
    return im


def b2():
    im = escurece(impresso("20261213173334_1.jpg", 1.15, 1.0), (430, 250, 820, 300, 0.66), (960, 900, 1400, 400, 0.5), (960, 0, 1100, 70, 0.8))
    texto(im, "Build your realm", "Erga o seu reino", 560, 170, 150, 68, 1060)
    q = moldura(quadro(1615, (432, 29, 1112, 509)))
    cola(im, q, 420, 772, 22)
    cola(im, moldura(quadro(1668, (430, 85, 1110, 565))), 1500, 772, 22)
    return im


def b3():
    im = escurece(impresso("20261213174347_1.jpg", 1.15, 0.2, True), (1430, 800, 800, 330, 0.7), (130, 930, 330, 300, 0.85), (960, 0, 1100, 70, 0.8))
    texto(im, "Lead your army", "Comande o seu exército", 1330, 800, 150, 68, 1060)
    cola(im, esc(3, 330), 200, 850, 18, gira=-5)
    cola(im, moldura(limpa(quadro(1163.8, (330, 120, 930, 530)), (264, 72, 296, 106), (50, 0), 4)), 1540, 300, 22)
    return im


def b4():
    im = escurece(mesa(0.95), (960, 170, 1100, 260, 0.4), borda=0.62)
    texto(im, "16 realms, 16 crests", "16 reinos, cada um com a sua insígnia", 960, 135, 146, 60)
    for k in range(16):
        cola(im, esc(k + 1, 292), 960 + (k % 8 - 3.5) * 226, 500 + (k // 8) * 350, 14, 0.95)
    return im


def b5():
    im = escurece(mesa(0.9), (960, 150, 1100, 260, 0.4), borda=0.6)
    texto(im, "Walk among your troops", "Desça do trono e ande entre as suas tropas", 960, 135, 146, 60)
    cola(im, moldura(quadro(1530, (225, 36, 1055, 576)), 22), 500, 690, 24)
    cola(im, moldura(quadro(1543, (205, 40, 1035, 580)), 22), 1420, 690, 24)
    return im


def guarda(im, c, limite=1900 * 1000):
    """a Oficina recusa imagem acima de 2 MB: JPG na maior qualidade que couber"""
    for q in range(97, 79, -1):
        im.save(c, quality=q, subsampling=0, optimize=True)
        if os.path.getsize(c) < limite:
            break
    return "qualidade %d, %d KB" % (q, os.path.getsize(c) // 1024)


if __name__ == "__main__":
    nomes = {1: "capa", 2: "reino", 3: "exercito", 4: "insignias", 5: "a_pe"}
    for n in [int(v) for v in sys.argv[1:]] or [1, 2, 3, 4, 5]:
        im = globals()["b%d" % n]().convert("RGB")
        print(n, guarda(im, os.path.join(WS, "banner_%d_%s.jpg" % (n, nomes[n]))), flush=True)
