# Passa as notas de versão da Oficina (workshop/changelog.txt) para o CHANGELOG.md que o GitHub mostra
import os, re

AQUI = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(AQUI, "..", "workshop", "changelog.txt"), encoding="utf-8").read()
s = re.sub(r"\[h[1-3]\](.*?)\[/h[1-3]\]", r"## \1\n", s)
s = re.sub(r"\[b\](English|Português)\[/b\]\s*", r"### \1\n\n", s)
s = re.sub(r"\[/?list\]", "", s)
s = re.sub(r"\[b\](.*?)\[/b\]", r"**\1**", s)
s = re.sub(r"\[i\](.*?)\[/i\]", r"*\1*", s)
s = re.sub(r"\[url=(.*?)\](.*?)\[/url\]", r"[\2](\1)", s)
s = re.sub(r"^\[\*\]\s*", "- ", s, flags=re.M)
s = re.sub(r"\n{3,}", "\n\n", s).strip()
with open(os.path.join(AQUI, "..", "CHANGELOG.md"), "w", encoding="utf-8", newline="\n") as f:
    f.write("# Changelog\n\n" + s + "\n")
