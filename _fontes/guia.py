# Escreve as páginas do guia do GitHub (docs/en e docs/pt) com os textos e os números do próprio jogo.
#   python guia.py      -> rodar sempre que mudar custo, texto, tropa ou construção
import os, re
from lupa.luajit21 import LuaRuntime
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
GM = os.path.join(AQUI, "..", "stockade", "gamemodes", "stockade", "gamemode")
DOCS = os.path.join(AQUI, "..", "docs")
L = LuaRuntime(unpack_returned_tuples=True)
L.execute("SK = {} function GetConVar() end")
ler = lambda f: open(os.path.join(GM, f), encoding="utf-8").read()
for f in ("sh_lang.lua", "core/sh_defs.lua"):
    L.execute(ler(f))
SK = L.globals().SK
RES = ("wood", "stone", "iron", "food", "gold")
PAG = [("units", "tropas"), ("buildings", "construcoes"), ("technologies", "tecnologias"), ("ways-to-play", "modos"),
       ("controls", "controles"), ("map-maker", "criador-de-mapas"), ("servers", "servidores")]
TIT = {"en": ["Units", "Buildings", "Technologies", "Ways to play", "Controls", "Map maker", "Server owners"],
       "pt": ["Tropas", "Construções", "Tecnologias", "Modos de jogo", "Controles", "Criador de mapas", "Donos de servidor"]}
lang = "en"


def T(k, *a):
    s = SK.Lang[lang][k] or SK.Lang.en[k]
    assert s, k
    for v in a:
        s = s.replace("%s", str(v), 1)
    return s.replace("%%", "%")


def D(en, pt):
    return en if lang == "en" else pt


def ic(n, w=20):
    return '<img src="../img/%s.png" width="%d" align="absmiddle" alt="%s">' % (n, w, T("r_" + n[2:]) if n[2:] in RES else "")


def custo(c):
    return " &nbsp; ".join("%s&nbsp;%d" % (ic("i_" + r), c[r]) for r in RES if c and c[r])


def num(v):
    return ("%g" % v).replace(".", D(".", ","))


def link(pag, alvo, nome):
    k = [p[0] for p in PAG].index(pag)
    return "[%s](%s.md#%s)" % (nome, PAG[k][lang == "pt"], alvo)


def hl(md):
    """link em HTML: dentro de tabela o GitHub não lê markdown"""
    return re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', md)


def assunto(p):
    """'Assunto: frase' vira '**Assunto.** Frase'; uma oração inteira antes dos dois-pontos fica como está"""
    m = re.match(r"^([^\-:.]{3,28}(?: \([^)]*\))?): (.)", p)
    if not m or re.search(r" (has|tem|is|é) ", m[1]):
        return p
    return "**%s.** %s%s" % (m[1], m[2].upper(), p[m.end():])


def texto(k, corta=()):
    """texto do livro do jogo -> markdown: 'Assunto: frase' ganha destaque, linha que termina em ':' vira título"""
    out = []
    for p in T(k).split("\n"):
        if any(p.startswith(c) for c in corta):
            continue
        if re.match(r"^[^-].{2,40}:$", p):
            p = "**" + p[:-1] + "**"
        else:
            p = assunto(p)
        out.append(p)
    s = "\n".join(out)
    return re.sub(r"\*\*\n\n- ", "**\n- ", s)


def ficha(ancora, imgs, nome, linhas, w=190):
    fig = "".join('<img src="../img/%s.webp" alt="%s" height="%d">' % (i, nome, w) for i in imgs)
    return ('<tr>\n<td align="center" width="%d"><a id="%s"></a>%s</td>\n<td>\n<h3>%s</h3>\n%s\n</td>\n</tr>\n'
            % (250, ancora, fig, nome, "\n".join("<p>%s</p>" % l for l in linhas if l)))


def tabela(fs):
    return "<table>\n" + "".join(fs) + "</table>\n"


def tropa(u, w=190):
    d = SK.Units[u]
    alc = num(d.range) if d.range >= 1.5 else T("man_melee")
    n = "<sub>" + T("man_stats", num(d.hp), num(d.atk), num(d.arm[1]), num(d.arm[2]), alc, num(d.speed)) + (" · " + T("man_rate", num(d.cd)) if d.range >= 1.5 and d.atk > 0 else "") + "</sub>"
    if d.beast:
        return ficha(u, ["u_" + u], T("u_" + u), [T("d_" + u), "%s&nbsp;+%d" % (ic("i_food"), d.meat), n], w)
    bom = D("Best against ", "Bom contra ")
    alvo = {"cavalry": D("cavalry", "cavalaria"), "infantry": D("infantry", "infantaria"), "archer": D("archers", "arqueiros"),
            "siege": D("siege engines", "máquinas de cerco"), "ship": D("ships", "navios")}
    b = D(" and ", " e ").join(", ".join(sorted(alvo[k] for k in (d.bonus.keys() if d.bonus else []) if k in alvo)).rsplit(", ", 1))
    de = ("%s %s &nbsp; <kbd>%s</kbd>" % (D("From the", "Vem de:"), hl(link("buildings", d["from"], T("b_" + d["from"]).lower() if lang == "en" else T("b_" + d["from"]))), d.key)) if d["from"] else ""
    return ficha(u, ["u_" + u], T("u_" + u), [T("d_" + u), " &nbsp;·&nbsp; ".join(x for x in (custo(d.cost), de) if x), (bom + b + ".") if b else "", n], w)


def casa(b, imgs=None, w=190, extra=""):
    d = SK.Buildings[b]
    li = [T("d_" + b) + (" " + extra if extra else "")]
    c = custo(d.cost)
    if c:
        li.append(c + " &nbsp;·&nbsp; <kbd>%s</kbd>" % d.key)
    if d.trains:
        li.append(T("man_trains", ", ".join(hl(link("units", u, T("u_" + u))) for u in d.trains.values())))
    if d.techs:
        li.append(D("Studies: ", "Pesquisa: ") + ", ".join(hl(link("technologies", t, T("t_" + t))) for t in d.techs.values()))
    li.append("<sub>" + T("man_bhp", num(d.hp)) + " · " + T("man_size", d.w, d.h) + (" · " + T("man_rate", num(d.shoot.cd)) if d.shoot else "") + "</sub>")
    return ficha(b, imgs or ["b_" + b], T("b_" + b), li, w)


def pagina(k, corpo):
    outra = "pt" if lang == "en" else "en"
    nome = TIT[lang][k]
    casa_ = "../../README.md" if lang == "en" else "../../README.pt-BR.md"
    menu = " · ".join(("**%s**" % t) if i == k else "[%s](%s.md)" % (t, PAG[i][lang == "pt"]) for i, t in enumerate(TIT[lang]))
    s = "[Stockade](%s) · %s\n\n<sub>[%s](../%s/%s.md)</sub>\n\n# %s\n\n%s\n\n---\n\n" % (
        casa_, menu, "Português" if lang == "en" else "English", outra, PAG[k][outra == "pt"], nome, corpo.strip())
    a, d = (k - 1) % len(PAG), (k + 1) % len(PAG)
    s += "%s [%s](%s.md) &nbsp;·&nbsp; %s [%s](%s.md)\n" % (D("Before:", "Antes:"), TIT[lang][a], PAG[a][lang == "pt"], D("Next:", "Depois:"), TIT[lang][d], PAG[d][lang == "pt"])
    os.makedirs(os.path.join(DOCS, lang), exist_ok=True)
    with open(os.path.join(DOCS, lang, PAG[k][lang == "pt"] + ".md"), "w", encoding="utf-8", newline="\n") as f:
        f.write(s)


def foto(n, alt):
    return '<img src="../img/%s" alt="%s" width="100%%">\n' % (n, alt)


TECLAS = [("LMB", "select"), ("@k_drag", "box"), ("Shift + LMB", "add"), ("@k_double", "same"), ("RMB", "order"), ("Shift + RMB", "queue"),
          ("Ctrl + RMB / Z", "amove"), ("X", "stop"), ("B / V", "menus"), ("C / F / G", "forms"), ("U", "unload"), ("R", "rotate"),
          ("Ctrl + 1-9", "group_set"), ("1-9", "group"), (".", "idle"), ("Home", "home"), ("@k_space", "alert"), ("Delete", "delete"),
          ("WASD", "pan"), ("Q / E", "turn"), ("@k_wheel", "zoom"), ("@k_mmb", "dragcam"), ("Esc", "esc"), ("F1", "f1"), ("F2", "f2"),
          ("F3", "f3"), ("F4", "f4"), ("F7", "f7")]


def escreve():
    corpo = T("man_army_body").split("\n\n")
    s = corpo[0] + "\n\n"
    for nome, us in ((D("On foot and on horseback", "A pé e a cavalo"), ("peasant", "spearman", "swordsman", "archer", "knight", "doctor", "king")),
                     (D("Siege", "Cerco"), ("ram", "catapult", "trojan")), (D("Gunpowder", "Pólvora"), ("musketeer", "cannon")),
                     (D("Ships", "Navios"), ("transport", "warship")), (D("Trade", "Comércio"), ("cart",)), (D("Out in the woods", "Na mata"), ("deer", "wolf", "bear"))):
        s += "## %s\n\n%s\n" % (nome, tabela(tropa(u, 200 if u not in ("ram", "catapult", "cannon", "transport", "warship", "wolf", "bear", "deer", "trojan", "cart") else 150) for u in us))
    s += "## %s\n\n" % D("How a battle goes", "Como é uma batalha")
    s += "\n\n".join(map(assunto, corpo[1:]))
    pagina(0, s)

    s = T("man_buildings_body") + "\n\n"
    for nome, bs in ((D("The town", "A cidade"), ("keep", "house", "lumbercamp", "minecamp", "mill", "farm", "coop", "fishery", "market", "infirmary")),
                     (D("The army", "O exército"), ("barracks", "range", "stable", "workshop", "smithy", "foundry", "port")),
                     (D("Walls", "Muralhas"), ("tower", "palisade", "wall", "pgate", "sgate")), (D("Bridges and roads", "Pontes e estradas"), ("bridge", "road")), (D("Free villages", "Vilas livres"), ("hall",))):
        s += "## %s\n\n" % nome
        if bs[0] == "tower":
            s += texto("man_walls_body") + "\n\n"
        fs = []
        for b in bs:
            fs.append(casa(b, None, 170))
            if b == "house":
                a, c = SK.HouseUp[1], SK.HouseUp[2]
                fs.append(ficha("floors", ["b_house_l2", "b_house_l3"], T("b_house_l2") + D(" and ", " e ") + T("b_house_l3"),
                                [T("d_houseup"), D("Second floor", "Segundo andar") + ": " + custo(a.cost) + " &nbsp;·&nbsp; " + D("third floor", "terceiro andar") + ": " + custo(c.cost)], 118))
        s += tabela(fs) + "\n"
        if bs[0] == "bridge":
            s += foto("bridge.jpg", D("A wall carried across a pond on a bridge, archers on top of the one behind", "Uma muralha atravessando o lago em cima da ponte, com arqueiros na de trás")) + "\n"
    s += "## %s\n\n%s\n" % (T("man_trade"), texto("man_trade_body"))
    pagina(1, s)

    s = T("man_techs_body") + "\n\n"
    for b in ("keep", "lumbercamp", "minecamp", "mill", "fishery", "market", "barracks", "range", "stable", "workshop", "smithy", "port", "infirmary"):
        s += "## %s\n\n<table>\n" % T("b_" + b)
        for t in SK.Buildings[b].techs.values():
            d = SK.Techs[t]
            pre = "<br><sub>%s %s</sub>" % (D("Needs", "Precisa de"), T("t_" + d.req)) if d.req else ""
            s += '<tr>\n<td align="center" width="80"><a id="%s"></a><img src="../img/t_%s.png" width="52" alt=""></td>\n<td width="430"><b>%s</b><br>%s%s</td>\n<td>%s</td>\n</tr>\n' % (
                t, t, T("t_" + t), T("d_" + t), pre, custo(d.cost))
        s += "</table>\n\n"
    pagina(2, s)

    ps = T("man_modes_body").split("\n\n")
    s = D("Six ways to play, picked at the war table before the match.", "São seis jeitos de jogar, escolhidos na mesa de guerra antes da partida.") + "\n\n"
    s += foto("table_%s.jpg" % lang, D("The war table", "A mesa de guerra")) + "\n"
    s += re.sub(r"^- ([^:]+): (.)", lambda m: "- **%s.** %s" % (m[1], m[2].upper()), ps[1], flags=re.M) + "\n\n"
    s += "## %s\n\n%s\n\n%s\n\n" % (D("Who plays", "Quem joga"), ps[2], ps[3])
    s += "## %s\n\n%s\n%s\n\n" % (T("man_wilds"), foto("village.jpg", D("Taking a free village at night", "Tomando uma vila livre à noite")), T("man_wilds_body").split("\n\n", 1)[1])
    s += "## %s\n\n%s\n%s\n\n" % (D("On foot", "A pé"), "".join('<img src="../img/walk%d.jpg" alt="%s" width="49%%">\n' % (i, a) for i, a in ((1, D("The keep seen from the ground", "O castelo visto do chão")), (2, D("Standing next to a catapult", "Do lado de uma catapulta")))), re.sub(r"^[^:]+: (.)", lambda m: m[1].upper(), ps[4]))
    s += "## %s\n\n%s\n" % (D("Just watching", "Só assistindo"), re.sub(r"^[^:]+: (.)", lambda m: m[1].upper(), ps[5]))
    pagina(3, s)

    s = T("man_keys_body").split("\n\n")[0] + "\n\n<table>\n"
    for k, t in TECLAS:
        k = T(k[1:]) if k[0] == "@" else k
        k = k.replace("LMB", D("Left click", "Clique esquerdo")).replace("RMB", D("Right click", "Clique direito"))
        tec = k if k.startswith(D("Drag", "Arrast")) or len(k) > 26 else re.sub(r"[^ /+][^/+]*[^ /+]|[^ /+]", lambda m: "<kbd>%s</kbd>" % m[0], k)
        s += '<tr><td width="230">%s</td><td>%s</td></tr>\n' % (tec, T("k_" + t))
    s += "</table>\n\n"
    for p in T("man_keys_body").split("\n\n")[1:]:
        s += ("## %s\n\n" % p[:-1]) if p.endswith(":") else p + "\n\n"
    pagina(4, s)
    p = texto("man_editor_body").split("\n\n", 1)
    pagina(5, p[0] + "\n\n" + foto("maker_%s.jpg" % lang, D("A finished map waiting at the war table", "Um mapa pronto esperando na mesa de guerra")).replace("100%", "560") + "\n" + p[1])
    pagina(6, texto("man_server_body"))


def icones():
    ui = Image.open(os.path.join(AQUI, "..", "stockade", "materials", "stockade", "ui.png")).convert("RGBA")
    for n, x, y, w, h in re.findall(r'\["([it]_\w+)"\] = \{(\d+), (\d+), (\d+), (\d+)\}', ler("cl_uidata.lua")):
        if n[0] == "t" or n[2:] in RES:
            x, y, w, h = map(int, (x, y, w, h))
            ui.crop((x, y, x + w, y + h)).save(os.path.join(DOCS, "img", n + ".png"), optimize=True)


if __name__ == "__main__":
    icones()
    for lang in ("en", "pt"):
        escreve()
    # nenhum link pode apontar para o vazio
    ruim = 0
    for d, _, fs in os.walk(DOCS):
        for f in fs:
            if f.endswith(".md"):
                s = open(os.path.join(d, f), encoding="utf-8").read()
                for a in re.findall(r'(?:src|href)="([^"]+)"|\]\(([^)]+)\)', s):
                    a = a[0] or a[1]
                    arq, _, anc = a.partition("#")
                    p = os.path.join(d, arq)
                    if not a.startswith("http") and (not os.path.exists(p) or anc and 'id="%s"' % anc not in open(p, encoding="utf-8").read()):
                        print("link quebrado:", f, a)
                        ruim += 1
    print("guia ok" if not ruim else "%d links quebrados" % ruim)
