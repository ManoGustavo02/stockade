# Stockade: baixa os sons escolhidos (todos CC0, achados por buscar.py), corta,
# normaliza e grava OGG Vorbis mono 44.1 kHz em stockade/sound/stockade/.
# Também escreve _fontes/CREDITOS_SONS.md.
# Uso: python baixar.py            (todos)
#      python baixar.py bow1 horse (só esses)
import io, json, os, re, sys, urllib.request
from math import gcd

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

AQUI = os.path.dirname(os.path.abspath(__file__))
BRUTOS = os.path.join(AQUI, "brutos")
RAIZ = os.path.dirname(os.path.dirname(AQUI))
SAIDA = os.path.join(RAIZ, "stockade", "sound", "stockade")
CREDITOS = os.path.join(RAIZ, "_fontes", "CREDITOS_SONS.md")
SR = 44100

# arquivo: (categoria, começo do título no Openverse, início s, duração máx s, pico, fade-out s)
ESCOLHA = {
    "ui_click":   ("click",    "Wooden Click",                 0.0, 0.14, 0.50, 0.04),
    "ui_tick":    ("click",    "Wooden Hover",                 0.0, 0.10, 0.22, 0.03),
    "ui_deny":    ("deny",     "DullThud.wav",                 0.0, 0.40, 0.55, 0.12),
    "ui_page":    ("page",     "Page Turn 02.wav",             0.0, 0.65, 0.50, 0.20),
    "place":      ("place",    "Clatter wood_05.wav",          0.0, 0.55, 0.60, 0.18),
    "horn_alert": ("horn",     "war horn.wav",                 0.0, 2.40, 0.55, 0.70),
    "ready":      ("ready",    "unsheath_sword.wav",           0.0, 0.90, 0.45, 0.25),
    "built":      ("built",    "bell ding 1.wav",              0.0, 1.60, 0.42, 0.80),
    "tech":       ("tech",     "Anvil Hit 1",                  0.0, 1.20, 0.50, 0.60),
    "defeat":     ("defeat",   "Gong",                         0.0, 3.60, 0.55, 1.60),
    "victory":    ("victory",  "french horn fanfare",          0.0, 5.50, 0.55, 1.20),
    "start":      ("start",    "War Drum Loop",                0.0, 3.40, 0.60, 1.00),
    "ack_move":   ("move",     "Knight Left Footstep on Gravel 2", 0.0, 0.45, 0.45, 0.12),
    "ack_attack": ("attack",   "Middle Ages War Cry 2.wav",    0.0, 1.10, 0.45, 0.30),
    "bow1":       ("bow",      "Longbow Release 1.wav",        0.0, 0.45, 0.65, 0.15),
    "bow2":       ("bow",      "Longbow Release 2.wav",        0.0, 0.35, 0.65, 0.12),
    "catapult":   ("catapult", "R01-03-Catapult Launch",       0.0, 1.50, 0.70, 0.40),
    "sword1":     ("sword",    "Sword Clash",                  0.0, 0.50, 0.60, 0.20),
    "sword2":     ("sword",    "Sword Clash.wav",              0.0, 0.55, 0.60, 0.20),
    "sword3":     ("sword",    "44_Espada_Clavandose.wav",     0.0, 0.50, 0.60, 0.20),
    "chop1":      ("chop",     "Chop.ogg",                     0.0, 0.45, 0.70, 0.15),
    "chop2":      ("chop",     "Wood Chop 9.wav",              0.0, 0.55, 0.70, 0.18),
    "pick1":      ("pick",     "Pickaxe",                      0.0, 0.30, 0.65, 0.10),
    "pick2":      ("pick",     "Stone hit",                    0.0, 0.30, 0.65, 0.10),
    "hammer1":    ("hammer",   "hamer.wav",                    0.0, 0.45, 0.65, 0.15),
    "hammer2":    ("hammer",   "hammer 1.aif",                 0.0, 0.40, 0.65, 0.12),
    "fall1":      ("fall",     "Body Fall Over.wav",           0.0, 0.40, 0.65, 0.12),
    "fall2":      ("fall",     "BodyFall.wav",                 0.0, 0.70, 0.65, 0.20),
    "horse":      ("horse",    "Horse",                        0.0, 1.80, 0.50, 0.50),
    "musket1":    ("musket",   "Musket Shot.wav",              0.0, 1.60, 0.62, 0.60),
    "musket2":    ("musket",   "S20-04 Flintlock rifle fire",  0.0, 1.60, 0.62, 0.60),
    "cannon1":    ("cannon",   "Cannon shot",                  0.0, 1.60, 0.72, 0.60),
    "cannon2":    ("cannon",   "Howitzer Artillery Gun Shot Sound Effect 03", 0.0, 1.50, 0.70, 0.60),
    "howl":       ("howl",     "wolf-howling-sound-effect",    0.0, 5.50, 0.42, 1.60),
    "wolf1":      ("howl",     "Barking 2.wav",                0.0, 0.60, 0.50, 0.15),
    "wolf2":      ("howl",     "Barking 5.wav",                0.0, 0.60, 0.50, 0.15),
    "yelp":       ("howl",     "15-WolfCrying.wav",            0.0, 0.90, 0.45, 0.35),
    "chest_open": ("chest",    "Wooden Chest Open.wav",        0.0, 1.70, 0.60, 0.45),
}


def baixar(url, destino):
    if os.path.exists(destino) and os.path.getsize(destino) > 0:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "sound-fetch-script/1.0"})
    with urllib.request.urlopen(req, timeout=90) as r:
        dados = r.read()
    with open(destino, "wb") as f:
        f.write(dados)


def ler(caminho):
    try:
        x, sr = sf.read(caminho, always_2d=True, dtype="float64")
    except Exception:
        import subprocess, imageio_ffmpeg
        tmp = caminho + ".conv.wav"
        subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", "-i", caminho, tmp], check=True)
        x, sr = sf.read(tmp, always_2d=True, dtype="float64")
    x = x.mean(axis=1)
    if sr != SR:
        g = gcd(int(sr), SR)
        x = resample_poly(x, SR // g, int(sr) // g)
    return x


def ataque(x, limiar=0.05):
    a = np.abs(x)
    idx = np.where(a > (a.max() or 1) * limiar)[0]
    return max(0, idx[0] - int(SR * 0.004)) if len(idx) else 0


def achar(res, cat, titulo):
    lista = res.get(cat, [])
    exato = [c for c in lista if c["titulo"] == titulo]
    if exato:
        return exato[0]
    pref = [c for c in lista if c["titulo"].startswith(titulo)]
    return pref[0] if pref else None


def main(so):
    res = json.load(open(os.path.join(AQUI, "resultados.json"), encoding="utf-8"))
    os.makedirs(BRUTOS, exist_ok=True)
    os.makedirs(SAIDA, exist_ok=True)
    linhas = []
    for nome, (cat, titulo, ini, dur, pico, fade) in ESCOLHA.items():
        c = achar(res, cat, titulo)
        if not c:
            print("não achei", nome, titulo)
            continue
        if (c.get("licenca") or "").lower() != "cc0":
            print("licença errada", nome, c.get("licenca"))
            continue
        linhas.append("| %s.ogg | %s | %s | CC0 | %s |" % (
            nome, c["titulo"].replace("|", "/"), c.get("autor") or "?", c.get("pagina") or c["url"]))
        if so and nome not in so:
            continue
        ext = os.path.splitext(c["url"].split("?")[0])[1] or ".mp3"
        bruto = os.path.join(BRUTOS, nome + ext)
        try:
            baixar(c["url"], bruto)
            x = ler(bruto)
        except Exception as e:
            print("falhou", nome, e)
            linhas.pop()
            continue
        x = x[int(ini * SR):]
        x = x[ataque(x):]
        x = x[:int(dur * SR)].copy()
        nf = min(len(x), int(fade * SR))
        if nf > 0:
            x[-nf:] *= np.linspace(1, 0, nf) ** 2
        ni = min(len(x), int(0.003 * SR))
        x[:ni] *= np.linspace(0, 1, ni)
        x = x - x.mean()
        x = x / (np.abs(x).max() or 1) * pico
        sf.write(os.path.join(SAIDA, nome + ".ogg"), x.astype("float32"), SR, format="OGG", subtype="VORBIS")
        rms = float(np.sqrt(np.mean(x ** 2)))
        print("ok %-11s %5.2fs rms %.3f  %s (%s)" % (nome, len(x) / SR, rms, c["titulo"][:40], c.get("autor")))
    with io.open(CREDITOS, "w", encoding="utf-8") as f:
        f.write("# Créditos dos sons / Sound credits\n\n")
        f.write("Todos os sons vêm do Openverse (openverse.org) e são de domínio público (CC0). "
                "Foram cortados, normalizados e convertidos para OGG mono.\n")
        f.write("All sounds come from Openverse (openverse.org) and are public domain (CC0). "
                "They were trimmed, normalized and converted to mono OGG.\n\n")
        f.write("| Arquivo | Título original | Autor | Licença | Link |\n|---|---|---|---|---|\n")
        f.write("\n".join(sorted(linhas)) + "\n")


if __name__ == "__main__":
    main(sys.argv[1:])
