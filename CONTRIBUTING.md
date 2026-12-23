# Contributing / Como contribuir

## English

1. Fork the repository and work on a branch of your own.
2. Keep one subject per pull request and say what was wrong and how you tested it.
3. Every text on screen exists in English **and** Brazilian Portuguese (`sh_lang.lua`). If you only speak one, write that one and say so in the pull request.
4. No Lua file may pass 64 KB compressed: the game does not send bigger ones to players. `checar.py` measures it.
5. `sh_props*.lua` and `sh_rigs*.lua` are generated. Change `_fontes/obras*.py` or `_fontes/unidades*.py` and run `_fontes/modelos.py`.
6. New sounds must be CC0 and go in `_fontes/CREDITOS_SONS.md`.
7. The guide pages in `docs/en` and `docs/pt` are written by `_fontes/guia.py` from the game's own texts and numbers. Run it after changing a cost, a text or a unit.

The checks run outside the game, with Python 3 and `pip install lupa numpy scipy pillow`:

```
cd _fontes
python checar.py
python lados.py
python t_regras.py
python t_caos.py 1 9 conquest 4
```

A merged change reaches the Workshop with the next version, not right away.

## Português

1. Faça um fork e trabalhe em um branch seu.
2. Um assunto por pull request, contando o que estava errado e como você testou.
3. Todo texto da tela existe em inglês **e** português (`sh_lang.lua`). Se você só fala uma das línguas, escreva nela e avise no pull request.
4. Nenhum arquivo Lua pode passar de 64 KB comprimido: o jogo não envia aos jogadores. O `checar.py` mede.
5. `sh_props*.lua` e `sh_rigs*.lua` são gerados. Mude `_fontes/obras*.py` ou `_fontes/unidades*.py` e rode `_fontes/modelos.py`.
6. Som novo só CC0, e com a origem em `_fontes/CREDITOS_SONS.md`.
7. As páginas do guia em `docs/en` e `docs/pt` são escritas pelo `_fontes/guia.py` com os textos e os números do jogo. Rode depois de mudar custo, texto ou tropa.

Uma mudança aceita chega à Oficina na versão seguinte, não na hora.
