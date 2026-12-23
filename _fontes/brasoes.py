# As 16 insígnias dos reinos, uma para cada cor da lista SK.COLORS. Tudo desenhado aqui, por pontos.
#   silhueta(k, S)  -> máscara (L) da insígnia k (1..16) num quadrado de S pixels
#   insignia(k, S)  -> a mesma, pintada (clara sobre cor escura, escura sobre cor clara), com contorno
#   python brasoes.py saida.png   mostra todas
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CORES = [(178, 46, 40), (44, 88, 160), (214, 168, 46), (52, 120, 64), (120, 64, 140), (206, 110, 36), (214, 210, 196), (40, 40, 44),
         (38, 134, 136), (206, 104, 132), (104, 162, 206), (150, 170, 52), (118, 76, 46), (104, 26, 50), (120, 190, 150), (168, 148, 204)]
NOMES = ["castelo", "flor-de-lis", "coroa", "carvalho", "lua e estrela", "sol", "cruz", "águia", "âncora", "rosa", "espadas", "trevo", "cervo", "cálice", "cavalo", "machado"]
# insígnia escura em cima das cores claras
ESCURA = {3, 7, 11, 12, 15, 16}
SS = 4


class Tela:
    """quadrado de -1 a 1, y para baixo; tudo em branco sobre preto"""

    def __init__(self, S):
        self.S = S * SS
        self.im = Image.new("L", (self.S, self.S), 0)
        self.d = ImageDraw.Draw(self.im)

    def p(self, x, y):
        return ((x + 1) * self.S / 2, (y + 1) * self.S / 2)

    def poly(self, pts, c=255):
        self.d.polygon([self.p(*q) for q in pts], fill=c)

    def sym(self, pts, c=255):
        """metade direita, de cima para baixo: a esquerda é o espelho"""
        self.poly(list(pts) + [(-x, y) for x, y in reversed(pts)], c)

    def curva(self, pts, c=255, sym=False, n=14):
        """contorno macio passando pelos pontos (Catmull-Rom); ponto com terceiro valor 1 = quina"""
        if sym:
            pts = list(pts) + [(-q[0],) + tuple(q[1:]) for q in reversed(pts) if abs(q[0]) > 1e-6]
        m, out = len(pts), []
        for i in range(m):
            p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % m], pts[(i + 2) % m]
            t1 = (0, 0) if len(p1) > 2 else ((p2[0] - p0[0]) / 2, (p2[1] - p0[1]) / 2)
            t2 = (0, 0) if len(p2) > 2 else ((p3[0] - p1[0]) / 2, (p3[1] - p1[1]) / 2)
            for k in range(n):
                t = k / n
                a, b, e, f = 2 * t ** 3 - 3 * t ** 2 + 1, t ** 3 - 2 * t ** 2 + t, -2 * t ** 3 + 3 * t ** 2, t ** 3 - t ** 2
                out.append((a * p1[0] + b * t1[0] + e * p2[0] + f * t2[0], a * p1[1] + b * t1[1] + e * p2[1] + f * t2[1]))
        self.poly(out, c)

    def disco(self, x, y, r, c=255, ry=None):
        ry = ry or r
        self.d.ellipse([self.p(x - r, y - ry), self.p(x + r, y + ry)], fill=c)

    def traco(self, a, b, w, c=255, w2=None):
        """faixa de a até b com largura w (e w2 na ponta)"""
        w2 = w if w2 is None else w2
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy) or 1
        nx, ny = -dy / L / 2, dx / L / 2
        self.poly([(a[0] + nx * w, a[1] + ny * w), (b[0] + nx * w2, b[1] + ny * w2), (b[0] - nx * w2, b[1] - ny * w2), (a[0] - nx * w, a[1] - ny * w)], c)

    def girado(self, f, ang, cx=0, cy=0):
        """desenha f numa tela à parte e soma girada"""
        t = Tela(self.S // SS)
        f(t)
        r = t.im.rotate(ang, Image.BICUBIC, center=self.p(cx, cy))
        self.im = Image.fromarray(np.maximum(np.array(self.im), np.array(r)))
        self.d = ImageDraw.Draw(self.im)


def castelo(t):
    t.sym([(0.12, -0.5), (0.12, -0.36), (0.26, -0.36), (0.26, -0.5), (0.4, -0.5), (0.4, -0.18), (0.48, -0.18), (0.48, -0.78), (0.58, -0.78), (0.58, -0.66), (0.68, -0.66), (0.68, -0.78),
           (0.8, -0.78), (0.8, -0.66), (0.9, -0.66), (0.9, -0.36), (0.84, -0.28), (0.84, 0.7), (0.94, 0.78), (0.94, 0.88), (0.24, 0.88), (0.24, 0.42)])
    t.disco(0, 0.42, 0.24, 0)
    t.poly([(-0.24, 0.42), (0.24, 0.42), (0.24, 0.9), (-0.24, 0.9)], 0)
    for s in (-1, 1):
        t.poly([(s * 0.62, -0.1), (s * 0.7, -0.1), (s * 0.7, 0.18), (s * 0.62, 0.18)], 0)
    t.poly([(-0.05, -0.12), (0.05, -0.12), (0.05, 0.06), (-0.05, 0.06)], 0)


def lis(t):
    # pétala do meio
    t.curva([(0, -0.96, 1), (0.16, -0.66), (0.25, -0.36), (0.18, -0.06), (0.1, 0.2), (0.09, 0.34), (0, 0.36, 1)], sym=True)
    # pétalas dos lados, que sobem, dobram e enrolam a ponta
    for s in (-1, 1):
        t.curva([(s * 0.12, 0.3), (s * 0.2, 0.02), (s * 0.36, -0.3), (s * 0.62, -0.44), (s * 0.86, -0.3), (s * 0.92, -0.04), (s * 0.78, 0.14), (s * 0.6, 0.12, 1), (s * 0.68, 0.0), (s * 0.66, -0.14), (s * 0.54, -0.14), (s * 0.4, 0.04), (s * 0.3, 0.32)])
        # pé que abre
        t.curva([(s * 0.1, 0.42), (s * 0.2, 0.54), (s * 0.42, 0.62), (s * 0.5, 0.78, 1), (s * 0.3, 0.78), (s * 0.14, 0.7), (s * 0.04, 0.56)])
    t.curva([(0, 0.44, 1), (0.1, 0.56), (0.1, 0.74), (0, 0.96, 1)], sym=True)
    t.poly([(-0.36, 0.3), (0.36, 0.3), (0.36, 0.43), (-0.36, 0.43)])


def coroa(t):
    t.sym([(0, -0.62), (0.2, 0.0), (0.46, -0.44), (0.58, 0.04), (0.92, -0.36), (0.78, 0.46), (0, 0.46)])
    for x, y, r in ((0, -0.72, 0.12), (0.48, -0.55, 0.1), (-0.48, -0.55, 0.1), (0.94, -0.46, 0.09), (-0.94, -0.46, 0.09)):
        t.disco(x, y, r)
    t.poly([(-0.8, 0.54), (0.8, 0.54), (0.76, 0.78), (-0.76, 0.78)])
    for x in (-0.5, -0.17, 0.17, 0.5):
        t.disco(x, 0.66, 0.065, 0)


def carvalho(t):
    for x, y, r in ((0, -0.56, 0.34), (-0.42, -0.36, 0.32), (0.42, -0.36, 0.32), (-0.58, 0.02, 0.28), (0.58, 0.02, 0.28), (0, -0.12, 0.42), (-0.28, 0.14, 0.26), (0.28, 0.14, 0.26)):
        t.disco(x, y, r)
    t.sym([(0.1, 0.1), (0.12, 0.6), (0.36, 0.86), (0.14, 0.8), (0.06, 0.94), (0, 0.8)])
    # galhos vazados
    for a, b, w in (((0, 0.3), (0, -0.44), 0.07), ((0, 0.1), (-0.36, -0.2), 0.055), ((0, 0.1), (0.36, -0.2), 0.055), ((0, -0.14), (-0.22, -0.5), 0.045), ((0, -0.14), (0.22, -0.5), 0.045)):
        t.traco(a, b, w, 0, 0.02)


def lua(t):
    t.disco(-0.1, 0.02, 0.86)
    t.disco(0.22, -0.06, 0.7, 0)
    estrela(t, 0.36, -0.06, 0.46, 5, 0.42)


def estrela(t, cx, cy, r, n, q, rot=-math.pi / 2, c=255):
    t.poly([(cx + math.cos(rot + k * math.pi / n) * (r if k % 2 == 0 else r * q), cy + math.sin(rot + k * math.pi / n) * (r if k % 2 == 0 else r * q)) for k in range(n * 2)], c)


def sol(t):
    for k in range(16):
        a = k / 16 * 2 * math.pi
        R = 0.96 if k % 2 == 0 else 0.8
        w = 0.13 if k % 2 == 0 else 0.1
        ux, uy = math.cos(a), math.sin(a)
        if k % 2 == 0:
            t.poly([(ux * 0.48 - uy * w, uy * 0.48 + ux * w), (ux * R, uy * R), (ux * 0.48 + uy * w, uy * 0.48 - ux * w)])
        else:
            # raio ondulado
            P = []
            for s in (1, -1):
                for j in (range(9) if s > 0 else range(8, -1, -1)):
                    q = j / 8
                    d = 0.48 + (R - 0.48) * q
                    o = math.sin(q * 2 * math.pi) * 0.06 + s * w * (1 - q) * 0.8
                    P.append((ux * d - uy * o, uy * d + ux * o))
            t.poly(P)
    t.disco(0, 0, 0.45)
    t.disco(0, 0, 0.36, 0)
    t.disco(0, 0, 0.3)


def cruz(t):
    for k in range(4):
        a = k * math.pi / 2
        c, s = math.cos(a), math.sin(a)
        P = []
        for x, y in ((0.1, 0.0), (0.16, -0.28), (0.4, -0.82), (0.2, -0.9), (0, -0.92), (-0.2, -0.9), (-0.4, -0.82), (-0.16, -0.28), (-0.1, 0.0)):
            P.append((x * c - y * s, x * s + y * c))
        t.poly(P)
    t.disco(0, 0, 0.2)
    t.disco(0, 0, 0.1, 0)


def aguia(t):
    # cabeça de perfil, corpo, asas abertas em penas, cauda e garras
    t.curva([(0.02, -0.56), (-0.02, -0.74), (-0.12, -0.9), (-0.28, -0.88), (-0.46, -0.72, 1), (-0.28, -0.72), (-0.2, -0.6), (-0.2, -0.4), (-0.2, 0.2), (0, 0.42), (0.2, 0.2), (0.2, -0.4)])
    t.disco(-0.18, -0.79, 0.035, 0)
    for s in (-1, 1):
        t.curva([(s * 0.14, -0.4), (s * 0.4, -0.72), (s * 0.72, -0.88), (s * 0.98, -0.74, 1), (s * 0.9, -0.3), (s * 0.6, 0.0), (s * 0.2, 0.1)])
        for (x0, y0, x1, y1) in ((0.86, -0.5, 1.0, -0.04), (0.72, -0.3, 0.84, 0.24), (0.54, -0.2, 0.62, 0.4), (0.36, -0.12, 0.4, 0.44)):
            t.traco((s * x0, y0), (s * x1, y1), 0.22, 255, 0.06)
        t.traco((s * 0.1, 0.3), (s * 0.36, 0.62), 0.12)
        for q in (-0.14, 0.02, 0.18):
            t.traco((s * 0.36, 0.6), (s * (0.36 + q), 0.78), 0.06, 255, 0.02)
    t.sym([(0.08, 0.3), (0.16, 0.62), (0.3, 0.92), (0.12, 0.84), (0, 0.98)])


def ancora(t):
    t.disco(0, -0.74, 0.2)
    t.disco(0, -0.74, 0.1, 0)
    t.poly([(-0.075, -0.56), (0.075, -0.56), (0.1, 0.8), (-0.1, 0.8)])
    t.poly([(-0.46, -0.44), (0.46, -0.44), (0.46, -0.3), (-0.46, -0.3)])
    for s in (-1, 1):
        t.disco(s * 0.48, -0.37, 0.1)
        # braço em arco, engrossando para o meio, com a pá na ponta
        P = []
        for k in range(17):
            a = math.pi / 2 - k / 16 * 1.36
            P.append((s * math.cos(a) * 0.82, 0.06 + math.sin(a) * 0.86))
        for k in range(16, -1, -1):
            a = math.pi / 2 - k / 16 * 1.36
            w = 0.2 - 0.07 * k / 16
            P.append((s * math.cos(a) * (0.82 - w), 0.06 + math.sin(a) * (0.86 - w)))
        t.poly(P)
        t.poly([(s * 0.98, 0.34), (s * 0.78, -0.02), (s * 0.5, 0.26)])


def rosa(t):
    for k in range(5):
        a = -math.pi / 2 + k * 2 * math.pi / 5
        t.disco(math.cos(a) * 0.5, math.sin(a) * 0.5, 0.41)
    for k in range(5):
        # sépalas entre as pétalas
        a = -math.pi / 2 + (k + 0.5) * 2 * math.pi / 5
        t.traco((math.cos(a) * 0.4, math.sin(a) * 0.4), (math.cos(a) * 0.98, math.sin(a) * 0.98), 0.22, 255, 0.01)
        t.traco((math.cos(a) * 0.3, math.sin(a) * 0.3), (math.cos(a) * 0.8, math.sin(a) * 0.8), 0.05, 0, 0.03)
    for k in range(5):
        a = -math.pi / 2 + k * 2 * math.pi / 5
        t.disco(math.cos(a) * 0.36, math.sin(a) * 0.36, 0.23, 0)
        t.disco(math.cos(a) * 0.33, math.sin(a) * 0.33, 0.19)
    t.disco(0, 0, 0.23, 0)
    t.disco(0, 0, 0.16)


def espada(t):
    t.sym([(0, -1.0), (0.1, -0.84), (0.1, 0.4), (0, 0.4)])
    t.poly([(-0.012, -0.8), (0.012, -0.8), (0.018, 0.36), (-0.018, 0.36)], 0)
    t.poly([(-0.34, 0.38), (0.34, 0.38), (0.34, 0.5), (-0.34, 0.5)])
    for s in (-1, 1):
        t.disco(s * 0.35, 0.44, 0.085)
    t.poly([(-0.06, 0.48), (0.06, 0.48), (0.07, 0.8), (-0.07, 0.8)])
    t.disco(0, 0.87, 0.12)


def espadas(t):
    t.girado(espada, 42)
    # a de cima passa na frente, com uma folga em volta
    m = Tela(t.S // SS)
    m.girado(espada, -42)
    folga = m.im.filter(ImageFilter.GaussianBlur(t.S * 0.016)).point(lambda v: 255 if v > 10 else 0)
    a = np.array(t.im, float) * (1 - np.array(folga, float) / 255)
    t.im = Image.fromarray(np.maximum(a, np.array(m.im, float)).astype(np.uint8))
    t.d = ImageDraw.Draw(t.im)


def trevo(t):
    for a in (-90, 30, 150):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        for q in (-1, 1):
            t.disco(c * 0.48 - s * q * 0.17, s * 0.48 - 0.1 + c * q * 0.17, 0.27)
        t.poly([(0, -0.1), (c * 0.5 - s * 0.42, s * 0.5 - 0.1 + c * 0.42), (c * 0.5 + s * 0.42, s * 0.5 - 0.1 - c * 0.42)])
        t.traco((c * 0.1, s * 0.1 - 0.1), (c * 0.6, s * 0.6 - 0.1), 0.05, 0, 0.02)
    t.curva([(-0.04, 0.0), (0.02, 0.4), (0.2, 0.82), (0.34, 0.96, 1), (0.12, 0.92), (-0.06, 0.6), (-0.12, 0.2)])


def cervo(t):
    # cabeça de frente e galhada
    t.curva([(0, -0.1), (0.16, -0.06), (0.22, 0.1), (0.17, 0.42), (0.13, 0.72), (0.08, 0.92), (0, 0.96)], sym=True)
    for s in (-1, 1):
        t.curva([(s * 0.16, 0.06, 1), (s * 0.4, -0.06), (s * 0.56, 0.02, 1), (s * 0.42, 0.18), (s * 0.2, 0.2)])
        t.disco(s * 0.1, 0.22, 0.045, 0)
        t.curva([(s * 0.05, -0.04), (s * 0.2, -0.24), (s * 0.48, -0.34), (s * 0.7, -0.5), (s * 0.78, -0.76), (s * 0.74, -0.98, 1), (s * 0.9, -0.76), (s * 0.82, -0.44), (s * 0.58, -0.24), (s * 0.26, -0.1), (s * 0.14, 0.02)])
        for a, b in (((0.3, -0.28), (0.2, -0.62)), ((0.52, -0.36), (0.46, -0.8)), ((0.78, -0.52), (1.0, -0.62))):
            t.traco((s * a[0], a[1]), (s * b[0], b[1]), 0.14, 255, 0.02)
    t.poly([(-0.06, 0.8), (0.06, 0.8), (0.03, 0.88), (-0.03, 0.88)], 0)


def calice(t):
    t.curva([(0, -0.82, 1), (0.6, -0.82, 1), (0.58, -0.4), (0.4, -0.04), (0.14, 0.12), (0.09, 0.2, 1), (0, 0.2, 1)], sym=True)
    t.disco(0, 0.28, 0.15, 255, 0.1)
    t.curva([(0, 0.3, 1), (0.08, 0.34), (0.1, 0.56), (0.24, 0.72), (0.52, 0.8), (0.54, 0.94, 1), (0, 0.94, 1)], sym=True)
    t.poly([(-0.56, -0.68), (0.56, -0.68), (0.555, -0.6), (-0.555, -0.6)], 0)
    for x in (-0.28, 0, 0.28):
        estrela(t, x, -0.32 + (0.06 if x == 0 else 0), 0.13, 4, 0.5, c=0)


def cavalo(t):
    # cabeça e pescoço de perfil, crina recortada
    t.curva([(0.2, -0.96, 1), (0.3, -0.74), (0.46, -0.56), (0.5, -0.36), (0.72, 0.0), (0.82, 0.18), (0.76, 0.34), (0.6, 0.38), (0.48, 0.28), (0.3, 0.18), (0.14, 0.2), (0.12, 0.4), (0.26, 0.66), (0.34, 0.96, 1),
             (-0.66, 0.96, 1), (-0.72, 0.5), (-0.62, 0.0), (-0.42, -0.42), (-0.12, -0.7), (0.06, -0.78)])
    for k in range(6):
        q = k / 5
        a = (-0.02 - q * 0.6, -0.82 + q * 1.3)
        t.poly([(a[0] + 0.12, a[1] - 0.06), (a[0] - 0.24, a[1] - 0.02 + q * 0.06), (a[0] - 0.02, a[1] + 0.2)])
    t.disco(0.3, -0.38, 0.055, 0)
    t.disco(0.7, 0.18, 0.04, 0)
    t.traco((0.5, 0.26), (0.66, 0.24), 0.035, 0)
    t.curva([(-0.1, -0.5), (-0.3, -0.1), (-0.38, 0.4), (-0.36, 0.84), (-0.31, 0.84), (-0.31, 0.4), (-0.22, -0.06), (-0.04, -0.46)], 0)


def machado(t):
    t.poly([(-0.07, -0.92), (0.07, -0.92), (0.07, 0.94), (-0.07, 0.94)])
    t.disco(0, -0.9, 0.11)
    t.disco(0, 0.9, 0.11)
    for s in (-1, 1):
        t.curva([(s * 0.12, -0.5, 1), (s * 0.4, -0.62), (s * 0.66, -0.88, 1), (s * 0.9, -0.5), (s * 0.94, -0.2), (s * 0.9, 0.1), (s * 0.66, 0.48, 1), (s * 0.4, 0.22), (s * 0.12, 0.1, 1)])
        t.curva([(s * 0.68, -0.68), (s * 0.8, -0.4), (s * 0.82, -0.2), (s * 0.8, 0.0), (s * 0.68, 0.28), (s * 0.73, 0.0), (s * 0.75, -0.2), (s * 0.73, -0.4)], 0)
    t.poly([(-0.16, -0.46), (0.16, -0.46), (0.16, 0.06), (-0.16, 0.06)])
    for y in (0.4, 0.54, 0.68):
        t.traco((-0.08, y), (0.08, y - 0.06), 0.04, 0)


DESENHO = [castelo, lis, coroa, carvalho, lua, sol, cruz, aguia, ancora, rosa, espadas, trevo, cervo, calice, cavalo, machado]


def silhueta(k, S=96, margem=0.06):
    t = Tela(S)
    DESENHO[k - 1](t)
    m = int(S * margem)
    return t.im.resize((S - 2 * m, S - 2 * m), Image.LANCZOS) if not m else _quadro(t.im, S, m)


def _quadro(im, S, m):
    out = Image.new("L", (S, S), 0)
    out.paste(im.resize((S - 2 * m, S - 2 * m), Image.LANCZOS), (m, m))
    return out


def insignia(k, S=96):
    """pintada: ouro velho claro ou tinta escura, com uma luz de cima e um fio escuro em volta"""
    a = np.array(silhueta(k, S * 2, 0.08).filter(ImageFilter.GaussianBlur(0.6)), float) / 255
    y = np.linspace(0, 1, S * 2)[:, None]
    if k in ESCURA:
        c0, c1, fio = np.array([66, 50, 38.0]), np.array([34, 26, 22.0]), np.array([236, 226, 200.0])
    else:
        c0, c1, fio = np.array([255, 244, 208.0]), np.array([226, 190, 118.0]), np.array([40, 24, 16.0])
    c = c0 * (1 - y)[..., None] + c1 * y[..., None]
    c = np.broadcast_to(c, (S * 2, S * 2, 3)).copy()
    gy, gx = np.gradient(np.array(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(S * 0.02)), float) / 255)
    c *= np.clip(1 + (gy + gx * 0.5) * S * 0.05, 0.75, 1.2)[..., None]
    borda = np.array(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3 + 2 * int(S * 0.018))), float) / 255
    out = fio * (1 - a[..., None]) + c * a[..., None]
    im = Image.fromarray(np.clip(np.dstack([out, borda * 255]), 0, 255).astype(np.uint8), "RGBA")
    return im.resize((S, S), Image.LANCZOS)


if __name__ == "__main__":
    import sys
    S = 190
    W = Image.new("RGB", (S * 8, S * 2))
    for k in range(16):
        im = Image.new("RGBA", (S, S), CORES[k] + (255,))
        im.alpha_composite(insignia(k + 1, S - 40), (20, 20))
        W.paste(im.convert("RGB"), ((k % 8) * S, (k // 8) * S))
    W.save(sys.argv[1])
