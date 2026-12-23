# Junta tudo: pinta o atlas (tex2), monta construções (obras) e unidades (unidades) e grava
# materials/stockade/atlas.png, sh_rigs.lua, sh_props.lua e sh_props2.lua.
#   python modelos.py
import os, json, lzma
from PIL import Image
import tex2 as tx
import obras, unidades

HERE = os.path.dirname(os.path.abspath(__file__))
GM = os.path.join(HERE, "..", "stockade", "gamemodes", "stockade", "gamemode")
MAT = os.path.join(HERE, "..", "stockade", "materials", "stockade")


class Atlas:
    """prateleiras: cada desenho ganha uma borda repetida, para o filtro não puxar cor do vizinho"""

    def __init__(self, w=2048):
        self.w = w
        self.img = Image.new("RGBA", (w, 2048), (0, 0, 0, 0))
        self.x = self.y = self.rowh = 0
        self.regions = {}

    def put(self, name, im, pad=8, wrap=False):
        w, h = im.size
        W, H = w + pad * 2, h + pad * 2
        if self.x + W > self.w:
            self.x, self.y, self.rowh = 0, self.y + self.rowh, 0
        x0, y0 = self.x + pad, self.y + pad
        if wrap:
            for dx in (-w, 0, w):
                for dy in (-h, 0, h):
                    box = (max(0, -pad - dx), max(0, -pad - dy), min(w, w + pad - dx), min(h, h + pad - dy))
                    if box[0] < box[2] and box[1] < box[3]:
                        self.img.paste(im.crop(box), (x0 + dx + box[0], y0 + dy + box[1]))
        else:
            # estica a última linha/coluna na borda
            self.img.paste(im.crop((0, 0, w, 1)).resize((w, pad)), (x0, y0 - pad))
            self.img.paste(im.crop((0, h - 1, w, h)).resize((w, pad)), (x0, y0 + h))
            self.img.paste(im.crop((0, 0, 1, h)).resize((pad, h)), (x0 - pad, y0))
            self.img.paste(im.crop((w - 1, 0, w, h)).resize((pad, h)), (x0 + w, y0))
            self.img.paste(im, (x0, y0))
        self.regions[name] = (x0, y0, w, h)
        self.x += W
        self.rowh = max(self.rowh, H)

    def finish(self):
        used, h = self.y + self.rowh, 1
        while h < used:
            h *= 2
        self.img = self.img.crop((0, 0, self.w, h))
        return self.img


KW = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "goto", "if", "in", "local", "nil", "not",
      "or", "repeat", "return", "then", "true", "until", "while"}


def num(v):
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return num(v)
    if isinstance(v, str):
        return json.dumps(v)
    if isinstance(v, (list, tuple)):
        return "{" + ",".join(lua(x) for x in v) + "}"
    out = []
    for k, x in v.items():
        if x is None:
            continue
        if isinstance(k, int):
            out.append("[%d]=%s" % (k, lua(x)))
        elif k.isidentifier() and k not in KW:
            out.append("%s=%s" % (k, lua(x)))
        else:
            out.append("[%s]=%s" % (json.dumps(k), lua(x)))
    return "{" + ",".join(out) + "}"


def save(path, text):
    with open(os.path.join(GM, path), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
    raw = text.encode("utf-8")
    # o GMod recusa mandar ao cliente arquivo Lua com mais de 64 KB comprimido
    z = len(lzma.compress(raw, format=lzma.FORMAT_ALONE))
    print("%-16s %4d KB, %2d KB comprimido" % (path, len(raw) // 1024, z // 1024))
    assert z < 62 * 1024, path


def build(write=False):
    atlas = Atlas()
    for name, fn in tx.TILES.items():
        atlas.put(name, fn(), 8, True)
    for name, fn in tx.DECALS.items():
        atlas.put(name, fn(), 4)
    atlas.finish()
    R, A = unidades.make_units()
    rigs = {k: unidades.compile_rig(R[k], A[k]) for k in R}
    props = obras.make_props()
    names = set(tx.TILES) | set(tx.DECALS)

    def check(d, who):
        for k in ("side", "top", "bot", "tile", "cap", "px", "nx", "py", "ny", "pz"):
            if isinstance(d.get(k), str) and d[k] not in names:
                raise KeyError("%s usa textura que não existe: %s" % (who, d[k]))
    for k, P in props.items():
        for d in P:
            check(d, k)
    for k, r in rigs.items():
        for p in r["parts"]:
            for d in p["g"]:
                check(d, k)
    if write:
        atlas.img.save(os.path.join(MAT, "atlas.png"), optimize=True)
        head = "-- Gerado por _fontes/modelos.py. Não editar à mão.\nSK = SK or {}\n"
        s = head + "SK.AtlasSize = {%d, %d}\n" % atlas.img.size
        s += "SK.Tiles = " + lua({k: atlas.regions[k] for k in tx.TILES}) + "\n"
        s += "SK.Decals = " + lua({k: atlas.regions[k] for k in tx.DECALS}) + "\n"
        # dois arquivos: um só passaria do tamanho que o jogo aceita enviar
        import unidades2
        late = [k for k in rigs if k in ("doctor", "musketeer", "cannon", "wolf", "bear", "deer")]
        s += "SK.Rigs = {}\n" + "".join("SK.Rigs[%s] = %s\n" % (json.dumps(k), lua(v)) for k, v in rigs.items() if k not in late)
        save("sh_rigs2.lua", head + "SK.Rigs = SK.Rigs or {}\n" + "".join("SK.Rigs[%s] = %s\n" % (json.dumps(k), lua(rigs[k])) for k in late))
        save("sh_rigs.lua", s)
        ks = list(props)
        half = ks.index("pgate")
        save("sh_props.lua", head + "SK.Props = {}\n" + "".join("SK.Props[%s] = %s\n" % (json.dumps(k), lua(props[k])) for k in ks[:half]))
        save("sh_props2.lua", head + "SK.Props = SK.Props or {}\n" + "".join("SK.Props[%s] = %s\n" % (json.dumps(k), lua(props[k])) for k in ks[half:]))
        print("atlas", atlas.img.size)
    return atlas, rigs, props


if __name__ == "__main__":
    build(True)
