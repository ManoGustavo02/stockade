# Gravador de GIF com compressão tolerante (a mesma ideia do "lossy" do gifsicle): ao montar cada sequência do
# LZW aceita uma cor muito parecida quando isso faz a sequência crescer. O olho não vê, e o arquivo cai à metade.
#   gravar(caminho, quadros, tempos, cortes, ajuste)      ajuste[i] = (cores, limiar, perda) do quadro i
import struct
import numpy as np
from PIL import Image
from scipy import ndimage
from lupa.luajit21 import LuaRuntime

_L = LuaRuntime(encoding=None)
_lzw = _L.eval('''
function(data, n, viz, nviz, bits)
    -- viz: para cada cor, as cores parecidas em ordem (a própria primeiro); nviz: quantas são
    local ffi = require("ffi")
    local px, vz, nv = ffi.cast("const uint8_t*", data), ffi.cast("const uint8_t*", viz), ffi.cast("const uint8_t*", nviz)
    local CLR = bit.lshift(1, bits)
    local EOI = CLR + 1
    local filho = ffi.new("uint16_t[?]", 4096 * CLR)
    local tam = ffi.sizeof(filho)
    local out, on = ffi.new("uint8_t[?]", n * 2 + 1024), 0
    local acc, ab, size, top = 0, 0, bits + 1, EOI + 1
    local function emit(code)
        acc = acc + code * 2 ^ ab
        ab = ab + size
        while ab >= 8 do
            local b = acc % 256
            out[on] = b on = on + 1
            acc = (acc - b) / 256
            ab = ab - 8
        end
    end
    emit(CLR)
    local cur = px[0]
    for i = 1, n - 1 do
        local c = px[i]
        local base, best = cur * CLR, 0
        for j = 0, nv[c] - 1 do
            best = filho[base + vz[c * 256 + j]]
            if best ~= 0 then break end
        end
        if best ~= 0 then cur = best
        else
            emit(cur)
            if top < 4096 then
                filho[base + c] = top
                if top == bit.lshift(1, size) and size < 12 then size = size + 1 end
                top = top + 1
            else
                emit(CLR)
                ffi.fill(filho, tam)
                top, size = EOI + 1, bits + 1
            end
            cur = c
        end
    end
    emit(cur) emit(EOI)
    if ab > 0 then out[on] = acc % 256 on = on + 1 end
    return ffi.string(out, on)
end
'''.encode("ascii", "ignore"))


def _vizinhas(pc, n, perda, tr):
    """para cada cor da paleta, quais podem entrar no lugar dela"""
    p = pc.astype(np.float32)
    v, k = np.zeros((256, 256), np.uint8), np.ones(256, np.uint8)
    for c in range(256):
        v[c, 0] = c
        if c < n and c != tr and perda > 0:
            d = p[:n] - p[c]
            e = np.sqrt((d * d * (0.6, 1.2, 0.4)).sum(1))
            o = [int(j) for j in np.argsort(e) if e[j] <= perda and j != c and j != tr][:40]
            v[c, 1:1 + len(o)] = o
            k[c] = 1 + len(o)
    return v.tobytes(), k.tobytes()


def _blocos(d):
    o = bytearray()
    for i in range(0, len(d), 255):
        p = d[i:i + 255]
        o.append(len(p))
        o += p
    o.append(0)
    return bytes(o)


def gravar(caminho, quadros, tempos, cortes, ajuste, ver=False):
    """quadros: PIL RGB do mesmo tamanho. cortes[i]: o quadro i começa uma cena (paleta nova, vai inteiro)"""
    W, H = quadros[0].size
    n = len(quadros)
    out = bytearray(b"GIF89a" + struct.pack("<HHBBB", W, H, 0x70, 0, 0) + b"\x21\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00")
    ini = [i for i in range(n) if i == 0 or cortes[i]] + [n]
    mostrado = None
    peso = []
    for a, b in zip(ini, ini[1:]):
        cores, limiar, perda = ajuste[a]
        bits = 7 if cores <= 127 else 8
        if cores <= 63:
            bits = 6
        NC = min(cores, 2 ** bits - 1)
        TR = 2 ** bits - 1
        idx = sorted(set(list(range(a, b))[::max(1, (b - a) // 6)] + [b - 1, b - 1 - (b - a > 2)]) | set(range(a, b) if cores > 127 else ()))
        m = 200
        t = Image.new("RGB", (m, m * len(idx)))
        for j, i in enumerate(idx):
            t.paste(quadros[i].resize((m, m), Image.BOX), (0, j * m))
        p = t.quantize(colors=NC, method=Image.MEDIANCUT, kmeans=2, dither=Image.NONE)
        pal = (p.getpalette() or [])[:NC * 3]
        pal = bytes(pal + [0] * (3 * 2 ** bits - len(pal)))
        pc = np.frombuffer(pal, np.uint8).reshape(-1, 3).astype(np.int16)
        viz, nviz = _vizinhas(pc, NC, perda, TR)
        for i in range(a, b):
            q = np.minimum(np.array(quadros[i].quantize(palette=p, dither=Image.NONE)), NC - 1).astype(np.uint8)
            rgb = pc[q]
            x0, y0, x1, y1 = 0, 0, W, H
            if mostrado is None or i == a:
                fr = q
                # o que já está igual na tela não precisa ir de novo
                if mostrado is not None:
                    igual = np.abs(rgb - mostrado).max(2) <= 3
                    fr = np.where(igual, TR, q).astype(np.uint8)
                    rgb = np.where(igual[..., None], mostrado, rgb)
                mostrado = rgb
            else:
                limiar = ajuste[i][1]
                d = np.abs(rgb - mostrado).max(2)
                mk = ndimage.binary_opening(d > limiar, iterations=1) | (d > limiar * 2.6)
                mk = ndimage.binary_dilation(mk, iterations=1)
                if not mk.any():
                    mk[0, 0] = True
                ys, xs = np.where(mk)
                x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
                fr = np.where(mk, q, TR).astype(np.uint8)
                mostrado = np.where(mk[..., None], rgb, mostrado)
            cut = fr[y0:y1, x0:x1].tobytes()
            dados = bytes(_lzw(cut, len(cut), viz, nviz, bits))
            pal_fica = pal[:TR * 3] + b"\xff\x00\xff"
            bl = b"\x21\xf9\x04" + struct.pack("<BHB", 0x05, int(round(tempos[i] / 10)), TR) + b"\x00"
            bl += b"\x2c" + struct.pack("<HHHHB", int(x0), int(y0), int(x1 - x0), int(y1 - y0), 0x80 | (bits - 1)) + pal_fica
            bl += bytes([bits]) + _blocos(dados)
            peso.append(len(bl))
            out += bl
    out += b"\x3b"
    open(caminho, "wb").write(out)
    if ver:
        print(" ".join("%d:%dK%s" % (i, p // 1024, "*" if cortes[i] else "") for i, p in enumerate(peso)))
    return len(out)
