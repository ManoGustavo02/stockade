# Stockade: ícone animado da Oficina (512x512, menos de 1 MB).
# Abertura: o escudo do jogo cai no meio da mesa de guerra, troca de reino (as insígnias de verdade) e o
# nome aparece em ouro. Depois, cenas da partida gravada, ligadas por um estandarte que varre a tela.
# O nome fica sempre na faixa y 140-420, a que o cartão do menu de addons mostra.
#   python gif.py "video.mkv"        (antes: python arte.py, que pinta os escudos)
import os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from scipy import ndimage
import arte, brasoes, gifw

AQUI = os.path.dirname(os.path.abspath(__file__))
WS = os.path.join(AQUI, "..", "workshop")
MAT = os.path.join(AQUI, "..", "stockade", "materials", "stockade")
try:
    from caminhos_locais import PRINTS, VIDEO      # os seus prints e o seu vídeo; ver LEIAME
except ImportError:
    PRINTS, VIDEO = "", ""
if len(sys.argv) > 1: VIDEO = sys.argv[1]
VW, VH, S = 1176, 660, 512
LIMITE = 1000 * 1000


def ffmpeg():
    import imageio_ffmpeg
    return imageio_ffmpeg.get_ffmpeg_exe()


def trecho(t0, n, fps, caixa):
    """n quadros a partir de t0 (segundos), recortados em (x, y, lado) e levados a 512"""
    x, y, l = caixa
    raw = subprocess.run([ffmpeg(), "-loglevel", "error", "-ss", "%.3f" % t0, "-i", VIDEO, "-t", "%.3f" % (n / fps + 0.5),
                          "-vf", "fps=%g,crop=%d:%d:%d:%d" % (fps, l, l, x, y), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
    k = min(n, len(raw) // (l * l * 3))
    out = [np.frombuffer(raw[i * l * l * 3:(i + 1) * l * l * 3], np.uint8).reshape(l, l, 3).astype(np.float32) for i in range(k)]
    return out


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ fundo e peças fixas
def mesa():
    im = Image.open(os.path.join(MAT, "table.jpg")).convert("RGB")
    w, h = im.size
    im = im.crop((w // 2 - h // 2 + 20, 20, w // 2 + h // 2 - 20, h - 20)).resize((S, S), Image.LANCZOS)
    a = np.array(im.filter(ImageFilter.GaussianBlur(1.2)), np.float32)
    y, x = np.mgrid[0:S, 0:S] / S - 0.5
    v = np.clip(1.06 - (x * x + y * y) * 2.5, 0.12, 1)
    return a * 0.46 * v[..., None]


def cola(a, im, cx, cy, k=1.0, gira=0.0, op=1.0):
    """cola um RGBA centrado em (cx, cy), em escala k"""
    if k != 1.0:
        im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
    if gira:
        im = im.rotate(gira, Image.BICUBIC, expand=True)
    x0, y0 = int(round(cx - im.width / 2)), int(round(cy - im.height / 2))
    b = np.array(im, np.float32)
    X0, Y0, X1, Y1 = max(0, x0), max(0, y0), min(S, x0 + im.width), min(S, y0 + im.height)
    if X0 >= X1 or Y0 >= Y1:
        return a
    p = b[Y0 - y0:Y1 - y0, X0 - x0:X1 - x0]
    al = p[..., 3:4] / 255 * op
    a = a.copy()
    a[Y0:Y1, X0:X1] = a[Y0:Y1, X0:X1] * (1 - al) + p[..., :3] * al
    return a


def sombra_de(im, r=12, op=0.75):
    s = Image.new("RGBA", (im.width + r * 4, im.height + r * 4), (0, 0, 0, 0))
    m = Image.new("L", s.size, 0)
    m.paste(im.getchannel("A"), (r * 2, r * 2))
    s.putalpha(m.filter(ImageFilter.GaussianBlur(r)).point(lambda v: int(v * op)))
    return s


NOME = arte.ouro("Stockade", 104, 5)
SUB = arte.ouro("MEDIEVAL REAL-TIME STRATEGY", 19, 3, espaco=2.2, cores=((250, 240, 214), (222, 204, 164)))
ESC = {k: arte.peca("escudo%d" % k) for k in (1, 2, 4, 5, 8, 14, 3)}
BB = ESC[1].getbbox()
ESC = {k: v.crop(BB) for k, v in ESC.items()}


def legenda(a, txt):
    """o que a cena mostra, em ouro, sobre uma faixa escurecida; entra junto com a cena e fica parado"""
    f = np.mgrid[0:S, 0:S][0]
    esc = np.clip(1 - np.abs(f - 372) / 74, 0, 1) ** 1.2 * 0.6
    return cola(a * (1 - esc[..., None]), arte.ouro(txt, 46, 4), S / 2, 372)


# ------------------------------------------------------------------ montagem
Q, MSS, CORTE = [], [], []


def põe(a, ms, corte=False):
    Q.append(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)))
    MSS.append(ms)
    CORTE.append(corte)


def abertura():
    f = mesa()
    H = 252 / ESC[1].height
    cy = 188
    sh = sombra_de(ESC[1])
    # o escudo cai e bate na mesa
    for i, (k, g, oy, op) in enumerate(((1.75, 16, -70, 0.55), (1.34, 7, -26, 0.9), (1.0, 0, 0, 1), (0.95, -2, 3, 1), (1.0, 0, 0, 1))):
        a = cola(f, sh, S / 2 + 8, cy + 16 - oy * 0.2, H * k * 1.0, g, 0.9 if k < 1.2 else 0.4)
        a = cola(a, ESC[1], S / 2, cy + oy, H * k, g, op)
        põe(a, 60 if i < 4 else 120, i == 0)
    base = cola(f, sh, S / 2 + 8, cy + 16, H, 0, 0.9)
    parado = cola(base, ESC[1], S / 2, cy, H)
    # as letras se acendem da esquerda para a direita, com um brilho na frente
    N = np.array(NOME, np.float32)
    w = NOME.width
    for i in range(7):
        x = (i + 1) / 7 * (w + 60) - 30
        al = np.clip((x - np.arange(w)) / 12, 0, 1)[None, :]
        luz = np.exp(-((np.arange(w) - x + 22) / 20.0) ** 2)[None, :, None] * np.array([110, 96, 60])
        n = N.copy()
        n[..., :3] = np.clip(n[..., :3] + luz * (N[..., 3:4] > 120), 0, 255)
        n[..., 3] *= al
        põe(cola(parado, Image.fromarray(n.astype(np.uint8), "RGBA"), S / 2, 352), 55)
    cheio = cola(parado, NOME, S / 2, 352)
    põe(cola(cheio, SUB, S / 2, 407, 1, 0, 0.5), 60)
    com = cola(cheio, SUB, S / 2, 407)
    põe(com, 420)
    # os reinos: o escudo vira e volta com outra insígnia
    for k in (2, 4, 5, 8, 14):
        ant = ESC[1] if k == 2 else ESC[{4: 2, 5: 4, 8: 5, 14: 8}[k]]
        for esc, larg in ((ant, 0.42), (ESC[k], 0.5)):
            im = esc.resize((max(1, int(esc.width * larg)), esc.height), Image.LANCZOS)
            a = cola(base, im, S / 2, cy, H)
            a = cola(cola(a, NOME, S / 2, 352), SUB, S / 2, 407)
            põe(a, 45)
        a = cola(base, ESC[k], S / 2, cy, H)
        põe(cola(cola(a, NOME, S / 2, 352), SUB, S / 2, 407), 300 if k != 14 else 420)


def pano(k):
    """estandarte da cor do reino k: pano com friso e a insígnia no meio"""
    import tex2
    c = np.array(tex2.clothy(S, S, 77).convert("RGB"), np.float32)
    c = (c / c.mean() * 0.35 + 0.65) * 226 / 255 * np.array(brasoes.CORES[k - 1], np.float32)
    x = np.arange(S)
    c *= (1 + np.sin(x / S * 22) * 0.07)[None, :, None]
    im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).convert("RGBA")
    d = ImageDraw.Draw(im)
    for x0 in (14, S - 20):
        d.rectangle([x0, 0, x0 + 5, S], fill=(236, 196, 112, 255))
    im.alpha_composite(brasoes.insignia(k, 250), (S // 2 - 125, S // 2 - 135))
    return np.array(im.convert("RGB"), np.float32)


def varre(de, para, k):
    """o estandarte entra pela direita, cobre tudo e sai pela esquerda"""
    p = pano(k)
    for q in (0.45, 1.0):
        x = int(S * (1 - q))
        a = de.copy()
        a[:, x:] = p[:, :S - x]
        a[:, max(0, x - 10):x] *= 0.45
        põe(a, 50 if q < 1 else 190, q == 1.0)
    for q in (0.5,):
        x = int(S * (1 - q))
        a = para.copy()
        a[:, :x] = p[:, S - x:]
        a[:, x:x + 10] *= 0.5
        põe(a, 50, True)


# (início, quadros, fps, recorte (x, y, lado), legenda, estandarte da entrada)
CENAS = [
    (965.2, 11, 8, (322, 40, 500), "Build your realm", 1, (404, 438)),
    (1163.5, 10, 8, (420, 128, 500), "Lead your army", 2, (181, 38)),
    (1434.6, 8, 7, (190, 120, 500), "Win the war", 4, (475, 318)),
]


def trata(a):
    """um pouco mais de contraste e menos amarelo estourado; tira o chiado do vídeo"""
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    if im.width != S:
        im = im.resize((S, S), Image.LANCZOS)
    im = im.filter(ImageFilter.UnsharpMask(1.4, 60, 2))
    im = ImageEnhance.Contrast(im).enhance(1.07)
    b = np.array(im, np.float32) * 0.93
    y, x = np.mgrid[0:S, 0:S] / S - 0.5
    return b * np.clip(1.12 - (x * x + y * y) * 0.95, 0.5, 1)[..., None]


def firma(qs, seta):
    """fundo parado fica parado: só o que se mexe de verdade muda de um quadro para o outro"""
    med = sem_seta(np.median(np.stack(qs), 0), seta)
    livre = np.ones((S, S), np.float32)                # por onde a seta do mouse passeou, vale sempre o fundo
    livre[max(0, seta[1] - 30):seta[1] + 95, max(0, seta[0] - 45):seta[0] + 70] = 0
    out = []
    for q in qs:
        d = ndimage.gaussian_filter(np.abs(q - med).max(2), 1.6)
        m = ndimage.gaussian_filter((d > 17).astype(np.float32), 2.0)
        m = np.clip(m * 2.2 * livre, 0, 1)[..., None]
        out.append(med * (1 - m) + q * m)
    return out


def sem_seta(a, p):
    """a seta do mouse da gravação some: entra ali um pedaço do capim vizinho"""
    x, y = p
    x0, y0, w, h = max(0, x - 12), max(0, y - 12), 34, 40
    x1, y1 = min(S, x0 + w), min(S, y0 + h)
    dx = -52 if x0 > 60 else 52
    m = np.zeros((h, w), np.float32)
    m[4:-4, 4:-4] = 1
    m = ndimage.gaussian_filter(m, 2.0)[:y1 - y0, :x1 - x0, None]
    a[y0:y1, x0:x1] = a[y0:y1, x0:x1] * (1 - m) + a[y0:y1, x0 + dx:x1 + dx] * m
    return a


def montar():
    abertura()
    ult = np.array(Q[-1], np.float32)
    for t0, n, fps, cx, txt, k, seta in CENAS:
        qs = firma([trata(a) for a in trecho(t0, n, fps, cx)], seta)
        qs = [legenda(q, txt) for q in qs]
        varre(ult, qs[0], k)
        for i, q in enumerate(qs):
            põe(q, int(1000 / fps) if i < n - 1 else 320)
        ult = np.array(Q[-1], np.float32)
    # fecha com o estandarte do primeiro reino, que cai sobre a mesa vazia e recomeça
    varre(ult, mesa(), 8)


if __name__ == "__main__":
    montar()
    print("%d quadros, %.1f s" % (len(Q), sum(MSS) / 1000))
    ini = next(i for i in range(1, len(Q)) if CORTE[i])           # a abertura é lisa: merece mais cor
    for lim, perda in ((28, 34), (30, 37), (32, 40)):
        g = [(200, 6, 8) if i < ini else (63, lim, perda) for i in range(len(Q))]
        for i in range(2, len(Q)):
            if CORTE[i - 1] or (i + 1 < len(Q) and CORTE[i + 1]):
                g[i] = (g[i][0], 10, perda)                      # logo depois do pano: não sobra fiapo dele no capim, nem do capim nele
        t = gifw.gravar(os.path.join(WS, "icone_workshop.gif"), Q, MSS, CORTE, g, ver=True)
        print("limiar %d, perda %d: %.0f KB" % (lim, perda, t / 1024), flush=True)
        if t < LIMITE:
            break
    vitrine = next(i for i, m in enumerate(MSS) if m == 420)
    Q[vitrine].save(os.path.join(WS, "icone_workshop.png"))
    Q[vitrine].save(os.path.join(WS, "icone_workshop.jpg"), quality=94)
    cols = 12
    fl = Image.new("RGB", (170 * cols, 170 * ((len(Q) + cols - 1) // cols)))
    for i, q in enumerate(Q):
        fl.paste(q.resize((170, 170), Image.LANCZOS), ((i % cols) * 170, (i // cols) * 170))
    fl.save(os.path.join(AQUI, "previa", "gif.png"))
