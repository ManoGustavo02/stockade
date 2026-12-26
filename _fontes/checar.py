# Confere o código do gamemode sem abrir o jogo: sintaxe, nomes globais que ninguém define (um "UI" sem
# "local UI = SK.UI" para o arquivo inteiro), chaves de texto sem tradução, mensagens de rede sem registro e
# arquivos grandes demais para chegar ao jogador.      python checar.py
import glob, lzma, os, re, struct, sys
from lupa.luajit21 import LuaRuntime

GM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stockade", "gamemodes", "stockade", "gamemode")
RAIZ_SOM = os.path.join(GM, "..", "..", "..", "sound")
L = LuaRuntime(unpack_returned_tuples=True)
scan = L.eval(r"""
function(code, name)
    local f, e = loadstring(code, "@" .. name)
    if not f then return e end
    local ju = require("jit.util")
    -- o número das instruções muda de versão para versão: descobre compilando dois exemplos
    local GGET = bit.band(ju.funcbc(loadstring("return xyzzy"), 1), 0xff)
    local GSET = bit.band(ju.funcbc(loadstring("xyzzy = 1"), 2), 0xff)
    local out = {}
    local function walk(fn)
        local n = ju.funcinfo(fn).bytecodes
        for pc = 1, n - 1 do
            local ins = ju.funcbc(fn, pc)
            local op = bit.band(ins, 0xff)
            local nm = op == GGET and "GGET" or (op == GSET and "GSET")
            if nm then
                local k = ju.funck(fn, -bit.rshift(ins, 16) - 1)
                out[#out + 1] = {nm, k, ju.funcinfo(fn, pc).currentline}
            end
        end
        for k = -1, -65536, -1 do
            local c = ju.funck(fn, k)
            if c == nil then break end
            if type(c) == "proto" then walk(c) end
        end
    end
    walk(f)
    return out
end""")
# o que o Garry's Mod e o Lua já trazem
OK = set("""_G assert error ipairs pairs next pcall xpcall print select tonumber tostring type unpack setmetatable getmetatable rawget rawset
math string table os bit coroutine debug collectgarbage require loadstring jit GM GAMEMODE SERVER CLIENT include AddCSLuaFile
Angle AngleRand Color Vector VectorRand Matrix Mesh Material CreateMaterial CreateSound CreateConVar CreateClientConVar GetConVar GetConVar_Internal RunConsoleCommand
CurTime RealTime SysTime FrameTime RealFrameTime FrameNumber UnPredictedCurTime EyePos EyeAngles EyeVector LocalPlayer ScrW ScrH ScreenScale Entity Player IsValid IsEntity
isstring isnumber istable isfunction isbool isvector isangle ispanel isentity Lerp LerpVector LerpAngle LerpColor ColorAlpha HSVToColor ColorToHSV
Msg MsgC MsgN MsgAll ErrorNoHalt ErrorNoHaltWithStack ProtectedCall PrintMessage PrintTable Format CompileString CompileFile Derma_Message
ents player team net file util timer hook concommand cvars surface draw render cam mesh gui input vgui derma language sound resource game engine physenv effects list gamemode
usermessage http sql constraint cleanup undo properties menubar notification achievements killicon markup matproxy scripted_ents weapons spawnmenu steamworks system chat umsg navmesh ai baseclass saverestore undo
g_VoicePanelList g_SpawnMenu g_ContextMenu CAMI sam ULib ulx Praetor DynamicLight DrawColorModify ParticleEmitter EmitSound Sound SuppressHostEvents DamageInfo AddOriginToPVS RecipientFilter
utf8 TextEntryLoseFocus GetRenderTarget GetRenderTargetEx GetHostName DEFINE_BASECLASS BRANCH VERSION ClientsideModel SoundDuration AccessorFunc IncludeCS WorldToLocal LocalToWorld SafeRemoveEntity
SetClipboardText FindMetaTable tobool gameevent color_white color_black vector_origin angle_zero vector_up STNDRD MsgAllN CreateFont DisableClipping halo SafeRemoveEntityDelayed SortedPairs NULL player_manager""".split())
CONST = re.compile(r"^(TEXT_ALIGN|KEY|MOUSE|BOX|MATERIAL|MASK|CONTENTS|MOVETYPE|SOLID|COLLISION_GROUP|RENDER|STENCIL|OBS_MODE|IN|FL|EF|HUD|SNDLVL|CHAN|FCVAR|FORCE|TOP|BOTTOM|LEFT|RIGHT|FILL|NODOCK|ACT|PATTACH|DMG|SF|BLEND|BLENDFUNC|IMAGE|RT|TEXTUREFLAGS|CREATERENDERTARGETFLAGS|SURF|TEAM|USE|TYPE|HITGROUP|LIFE|SIM|ONOFF|FORCE_|TRANSMIT|MAT|FVPHYSICS|RENDERMODE|RENDERGROUP|kRender)(_|\d|$)")
bad = 0
src = {}
for p in sorted(glob.glob(os.path.join(GM, "**", "*.lua"), recursive=True)):
    src[os.path.relpath(p, GM).replace("\\", "/")] = open(p, encoding="utf-8").read()
defined, uses = set(), []
for name, code in src.items():
    r = scan(code, name)
    if isinstance(r, str):
        print("SINTAXE", r); bad += 1; continue
    for k in range(1, len(r) + 1):
        op, g, line = r[k][1], r[k][2], r[k][3]
        if op == "GSET" and g not in ("SK",):
            defined.add(g)
            if g not in OK: print("GLOBAL CRIADO %s:%d %s" % (name, line, g)); bad += 1
        elif op == "GGET":
            uses.append((name, line, g))
seen = set()
for name, line, g in uses:
    if g in OK or g == "SK" or CONST.match(g) or g in defined or (name, g) in seen: continue
    seen.add((name, g)); bad += 1
    print("NOME QUE NÃO EXISTE %s:%d %s" % (name, line, g))
lang = src["sh_lang.lua"]
en = set(re.findall(r"\ben\.(\w+)", lang)); pt = set(re.findall(r"\bpt\.(\w+)", lang))
for k in sorted(en ^ pt): print("SÓ EM UMA LÍNGUA", k); bad += 1
# as outras línguas (sh_lang_xx.lua): as mesmas chaves do inglês e os mesmos marcadores (%s, %d, %%) na mesma ordem
LL = LuaRuntime(encoding="utf-8")
LL.execute("SK = {COLOR_KEYS = {" + re.search(r"SK\.COLOR_KEYS = \{(.*?)\}", src["core/sh_defs.lua"], re.S).group(1) + "}}")
for n in ["sh_lang.lua"] + sorted(k for k in src if re.match(r"sh_lang_\w+\.lua$", k)): LL.execute(src[n])
linguas = {c: dict(t.items()) for c, t in LL.eval("SK.Lang").items()}
# o "%%" pode mudar de lado (em turco se escreve %25); a ordem que importa é a dos valores
marca = lambda s: (lambda m: [x for x in m if x != "%%"] + ["%%"] * m.count("%%"))(re.findall(r"%[sd%](?![0-9])", s))
for c, t in sorted(linguas.items()):
    for k in sorted(linguas["en"].keys() - t.keys()): print("FALTA EM", c, k); bad += 1
    for k in sorted(t.keys() - linguas["en"].keys()): print("SOBRA EM", c, k); bad += 1
    for k, v in t.items():
        if k in linguas["en"] and marca(v) != marca(linguas["en"][k]): print("MARCADOR DIFERENTE EM", c, k, marca(linguas["en"][k]), marca(v)); bad += 1
        if "\u2014" in v or "\u2013" in v: print("TRAVESSÃO EM", c, k); bad += 1
menu = {m for m in re.findall(r'\{"(\w\w)", "', re.search(r"SK\.LANGS = \{(.*?)\n?\}\n", src["sh_lang.lua"], re.S).group(1))}
for c in sorted(menu ^ linguas.keys()): print("LÍNGUA FORA DO MENU OU SEM ARQUIVO", c); bad += 1
# textos montados na hora (nome de tropa, prédio, tecnologia, missão, modo, som): confere pela própria tabela de dados
defs = next(v for k, v in src.items() if k.endswith("sh_defs.lua"))
def nomes(tab):
    corpo = defs[defs.index("SK.%s = {" % tab):]
    corpo = corpo[:corpo.index("\n}")]
    return re.findall(r"^    (\w+) = \{", corpo, re.M)
def lista(tab):
    return re.findall(r'"(\w+)"', re.search(r"SK\.%s = \{(.*?)\}" % tab, defs, re.S).group(1))
feitos = [p + n for n in nomes("Units") for p in ("u_", "d_")] + [p + n for n in nomes("Buildings") for p in ("b_", "d_")] + [p + n for n in nomes("Techs") for p in ("t_", "d_")]
feitos += ["ms_" + k for k in lista("MISSION_KINDS")] + ["set_vic_" + m + s for m in lista("MODES") for s in ("", "_desc")]
for k in feitos:
    if k not in en: print("TEXTO SEM TRADUÇÃO (montado)", k); bad += 1
snd = src["cl_sound.lua"]
for f in set(re.findall(r'"(stockade/\w+\.ogg)"', snd)):
    if not os.path.exists(os.path.join(RAIZ_SOM, f)): print("SOM QUE NÃO EXISTE", f); bad += 1
# som do próprio jogo com marca de repetição nunca para depois de tocado (foi o rosnado sem fim da 1.3)
def pacote(p):
    d = open(p, "rb").read(); o = 28 if struct.unpack_from("<I", d, 4)[0] == 2 else 12
    base = o + struct.unpack_from("<I", d, 8)[0]
    def s():
        nonlocal o
        e = d.index(b"\0", o); r = d[o:e].decode("latin1"); o = e + 1; return r
    while True:
        ext = s()
        if not ext: return
        while True:
            pasta = s()
            if not pasta: break
            while True:
                n = s()
                if not n: break
                _, pre, arc, off, ln, _ = struct.unpack_from("<IHHIIH", d, o); o += 18
                yield pasta + "/" + n + "." + ext, d[o:o + pre], arc, off, ln, base, d
                o += pre
JOGO = os.path.join(GM, *[".."] * 7)
querem = {"sound/" + m for m in re.findall(r'"((?:npc|physics|weapons|ambient|doors|items|player|buttons|common)/[\w/\-]+\.wav)"', "".join(c for n, c in src.items() if "props" not in n and "rigs" not in n))}
vpks = glob.glob(os.path.join(JOGO, "sourceengine", "*_dir.vpk")) + glob.glob(os.path.join(JOGO, "garrysmod", "*_dir.vpk"))
for v in vpks:
    for name, pre, arc, off, ln, base, d in pacote(v):
        if name not in querem: continue
        querem.discard(name)
        if arc == 0x7fff: b = pre + d[base + off:base + off + ln]
        else:
            with open(v.replace("_dir", "_%03d" % arc), "rb") as f: f.seek(off); b = pre + f.read(ln)
        if b"cue " in b or b"smpl" in b: print("SOM QUE NUNCA PARA", name); bad += 1
if vpks:
    for q in sorted(querem): print("SOM DO JOGO QUE NÃO EXISTE", q); bad += 1
for name, code in src.items():
    for k in re.findall(r"""\bT\(\s*["']([A-Za-z0-9_]+)["']\s*[,)]""", code):
        if k not in en: print("TEXTO SEM TRADUÇÃO %s %s" % (name, k)); bad += 1
regs = set(re.findall(r'"(sk_\w+)"', src["sh_net.lua"]))
for name, code in src.items():
    for k in re.findall(r'net\.(?:Start|Receive)\(\s*"(\w+)"', code):
        if k.startswith("sk_") and k not in regs: print("REDE SEM REGISTRO %s %s" % (name, k)); bad += 1
    n = len(lzma.compress(code.encode(), format=lzma.FORMAT_ALONE))
    if n > 62000: print("GRANDE DEMAIS %s %d bytes" % (name, n)); bad += 1
print("%d arquivos, %d problema(s)" % (len(src), bad))
sys.exit(1 if bad else 0)
