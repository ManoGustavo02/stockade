# Stockade: procura sons CC0 no Openverse e guarda os candidatos em resultados.json.
# Uso: python buscar.py            (todas as categorias)
#      python buscar.py horn bow   (só essas)
import json, os, sys, time, urllib.parse, urllib.request

AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.join(AQUI, "resultados.json")

BUSCAS = {
    "click":   ["wood click", "button click", "wooden click"],
    "tick":    ["soft tick", "tick", "wood tap"],
    "deny":    ["wood thud", "dull thud", "knock wood"],
    "page":    ["page turn", "parchment", "paper flip"],
    "place":   ["wood plank drop", "wood drop", "plank"],
    "horn":    ["war horn", "horn blow", "hunting horn"],
    "ready":   ["sword unsheathe", "sword draw", "blade draw"],
    "built":   ["bell ding", "church bell", "hand bell"],
    "tech":    ["anvil", "anvil hit", "blacksmith hammer"],
    "defeat":  ["gong", "low drum hit", "timpani"],
    "victory": ["fanfare", "trumpet fanfare", "brass fanfare"],
    "start":   ["war drum", "battle drum", "drum roll"],
    "move":    ["chainmail", "armor rattle", "footsteps gravel"],
    "attack":  ["battle cry", "war cry", "shout charge"],
    "bow":     ["bow arrow", "arrow shot", "bow release"],
    "catapult": ["catapult", "trebuchet", "wood creak"],
    "sword":   ["sword clash", "sword hit", "metal clang"],
    "chop":    ["axe chop", "wood chop", "chopping wood"],
    "pick":    ["pickaxe", "stone hit", "rock hammer"],
    "hammer":  ["hammer nail", "hammering", "hammer wood"],
    "fall":    ["body fall", "body thud", "fall thud"],
    "horse":   ["horse neigh", "horse whinny", "horse snort"],
    "chest":   ["chest open", "wooden chest", "creaky lid", "trunk open"],
    "musket":  ["musket shot", "flintlock", "black powder rifle", "musket"],
    "cannon":  ["cannon shot", "cannon fire", "civil war cannon", "cannon"],
    "howl":    ["wolf howl", "wolves howling", "coyote howl"],
    "wolf":    ["wolf growl", "dog growl", "dog snarl"],
    "yelp":    ["dog yelp", "dog whimper", "dog whine"],
    "bear":    ["bear growl", "bear roar", "bear"],
    "coins":   ["coins", "coin pouch", "coins drop"],
}


def buscar(q, n=20):
    url = "https://api.openverse.org/v1/audio/?" + urllib.parse.urlencode(
        {"q": q, "license": "cc0", "page_size": n})
    req = urllib.request.Request(url, headers={"User-Agent": "sound-search-script/1.0"})
    with urllib.request.urlopen(req, timeout=40) as r:
        return json.load(r).get("results", [])


def main(nomes):
    dados = json.load(open(SAIDA, encoding="utf-8")) if os.path.exists(SAIDA) else {}
    for nome in nomes:
        vistos, lista = set(), []
        for q in BUSCAS[nome]:
            try:
                res = buscar(q)
            except Exception as e:
                print("falhou", nome, q, e)
                continue
            for r in res:
                if r["id"] in vistos:
                    continue
                vistos.add(r["id"])
                lista.append({
                    "id": r["id"], "titulo": r["title"], "dur": r.get("duration"),
                    "url": r["url"], "autor": r.get("creator"), "licenca": r.get("license"),
                    "pagina": r.get("foreign_landing_url"), "fonte": r.get("source"),
                    "tags": [t["name"] for t in (r.get("tags") or [])][:6],
                })
            time.sleep(0.7)
        dados[nome] = lista
        json.dump(dados, open(SAIDA, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
        print("==", nome, len(lista))
        for i, c in enumerate(lista[:40]):
            d = c["dur"] and "%.1fs" % (c["dur"] / 1000) or "?"
            print("  %2d %-46s %7s %s" % (i, c["titulo"][:46], d, ",".join(c["tags"])[:50]))


if __name__ == "__main__":
    main(sys.argv[1:] or list(BUSCAS))
