"""Confere se cada lado (jogador / servidor) só chama funções de SK que existem nele.
Os testes fora do jogo carregam tudo junto e não enxergam esse erro. Uso: python lados.py"""
import os, re, sys
GM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "stockade", "gamemodes", "stockade", "gamemode")
rd = lambda f: open(os.path.join(GM, f), encoding="utf-8").read()
sh = rd("shared.lua")
L = {k: re.findall(r'"([^"]+\.lua)"', re.search(k + r' = \{(.*?)\},\n', sh, re.S).group(1)) for k in ("shared", "server", "client")}
src = {f: re.sub(r'--[^\n]*', '', rd(f)) for k in L for f in L[k]}


def defs(fs):
    d = set(re.findall(r'SK\.(\w+)\s*=[^=]', sh))
    for f in fs:
        for m in re.finditer(r'((?:SK\.\w+\s*,\s*)*SK\.\w+)\s*=[^=]', src[f]):
            d |= set(re.findall(r'SK\.(\w+)', m.group(1)))
        d |= set(re.findall(r'function SK[.:](\w+)', src[f]))
    return d


D = {k: defs(L[k]) for k in L}
# o que um arquivo compartilhado pergunta antes de usar (if SERVER / CLIENT)
KNOWN = {"Config", "M", "FactionOf", "C", "Allied"}
bad = 0
for side, other in (("client", "server"), ("server", "client")):
    have = D["shared"] | D[side]
    for f in L["shared"] + L[side]:
        for n, l in enumerate(src[f].split("\n"), 1):
            for m in set(re.findall(r'SK\.(\w+)', l)):
                if m not in have and not (f in L["shared"] and m in KNOWN):
                    bad += 1
                    print("FALTA no", side, f, n, "SK." + m)
for k in L:
    for f in L[k]:
        if not os.path.exists(os.path.join(GM, f)):
            bad += 1
            print("ARQUIVO não existe", f)
print("lados:", bad, "problema(s)")
sys.exit(1 if bad else 0)
