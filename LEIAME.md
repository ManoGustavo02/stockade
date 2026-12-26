# Stockade - Medieval RTS

- `stockade/` é o addon que vai para o GMad / GM Publish (`addon.json` já está dentro). É um gamemode: `gamemodes/stockade/`.
- `workshop/` tem a descrição, as duas discussões e o ícone animado (`icone_workshop.gif` + `.png`/`.jpg`) e os 5 banners (`banner_1..5`).
- `workshop/changelog.txt` tem as notas de cada versão no formato da Steam (EN + PT); `python _fontes/notas.py` passa para o `CHANGELOG.md` que o GitHub mostra.
- `_fontes/` guarda os scripts:
  - `tex2.py` pinta as texturas, `obras.py` tem as construções e a natureza, `unidades.py` as tropas, o rei e as animações; `modelos.py` junta tudo no atlas e em `sh_props*.lua` / `sh_rigs.lua`;
  - `efeitos.py` pinta névoa, espuma, rocha, relva e sombras; `ui2.py` gera a folha da interface, a mesa, o livro e o rolo; `chapas.py` as gravuras do manual; `logo.py` o ícone e o logo do menu de gamemodes;
  - `ver.py` mostra modelos e animações; `cena.py` roda o desenho do cliente fora do jogo em cima de uma partida da IA e pinta um PNG;
  - `mock/` abre as telas de verdade fora do jogo (`python gmock.py t_lobby.lua pasta`) e avisa texto cortado ou sobreposto; `t_codigo.lua` testa o modo a pé, as câmeras e o criador de mapas; `t_ganhos.lua` testa o "+10" das entregas e o que a névoa esconde;
  - `lados.py` confere se jogador e servidor só chamam funções que existem no próprio lado (rodar sempre antes de entregar: os outros testes carregam tudo junto e não veem esse erro);
  - `t_cargos.py` confere quem pode o quê com cada addon de administração e a mesa de 2 a 16 reinos;
  - `t_tiro.py` confere flechas e pedras (de onde saem, onde param, quem recua) e pinta uma cena de combate;
  - `t_campo.py` confere a leitura do mapa (casas, pontes, porões, lagos); `sim.py` roda partidas só de IA (`mt=0..2` escolhe as montanhas);
  - `brasoes.py` desenha as 16 insígnias, uma por cor; `t_regras.py` confere mudas, minério, obras, fila, escudo e terreno explorado; `t_caminho.py` confere caminhos longos, corpo dentro de muro, obra atravessável e vão entre montanha e borda; `t_fazenda.py` confere fazendeiros por fazenda, bônus do moinho e treinos dos acampamentos; `t_barco.py` confere embarque, travessia e desembarque, névoa das obras e limite de torres; `mock/t_clique.lua` confere o clique direito no navio e `mock/t_relatos.lua` a recarga no painel;
  - `arte.py` pinta escudos, figuras e letras de ouro com os modelos do jogo (rodar antes dos dois de baixo);
  - `gif.py` monta o ícone animado com cenas do vídeo da partida (`gifw.py` é o gravador, que deixa abaixo de 1 MB); `banners.py` monta os banners com prints e quadros do vídeo;
  - `guia.py` escreve as páginas do guia do GitHub (`docs/en` e `docs/pt`) com os textos e os números do próprio jogo: rodar quando mudar custo, texto, tropa ou construção. `guia_img.py` desenha os retratos e as placas de `docs/img` (também uns poucos por vez: `python guia_img.py u_archer b_mill`);
  - `openverse/buscar.py` e `openverse/baixar.py` acham e preparam os sons (todos CC0); `CREDITOS_SONS.md` lista a origem de cada um; `licencas/` tem as licenças OFL das fontes;
  - `checar.py` confere a sintaxe de todos os arquivos, textos que faltam em uma das línguas, sons que não existem e o tamanho de cada arquivo (rodar sempre antes de entregar);
  - `t_caos.py [semente] [minutos] [modo] [reinos]` roda uma partida inteira só de computadores e conta obra parada, golpe no vazio e erro; modos: conquest, keep, king, dom, time, colony;
  - `unidades2.py` e `obras2.py` têm o que entrou na 1.3.0 (médico, mosqueteiro, canhão, bichos, andares das casas, enfermaria, fundição, vila);
  - `unidades3.py` e `obras3.py` têm o que entrou na 1.4.0 (rei com espada, camponeses variados, cavalo de madeira, carroça, mercado, pesca, galinheiro, ponte, ouro); `agua_tex.py` pinta água, lama e estrada; `passos.py` ajusta os passos ao chão;
  - `blender/` esculpe cabelo, acessórios, armas, veículos e projéteis no Blender em linha de comando; o resultado fica em `blender/feito/` e `malhas.py` passa para `stockade/data_static/stockade/meshes.txt` e para o atlas;
  - `t_140.py` confere ponte, estrada, muralha com arqueiros, cavalo de madeira, comércio, rios e tudo mais da 1.4.0; `t_cliente.py` roda o desenho inteiro do cliente em cima de uma batalha; `confere_anim.py` procura pé que escorrega, junta que abre e arma que solta da mão; `cena_140.py` e `previa_fx.py` pintam prévias;
  - `caminhos_locais.py` (não vai para o GitHub) guarda onde estão os prints e o vídeo usados por `gif.py` e `banners.py`: `PRINTS = r"..."` e `VIDEO = r"..."`;
  - `_antigo/` é a versão de antes da reforma visual (cópia de segurança).

Como jogar: escolher Stockade no menu de gamemodes ou iniciar o servidor com `+gamemode stockade`.
Teclas: F1 lobby, F2 comando/andar, F3 criador de mapas, F4 configurações.

Permissões (Praetor, SAM ou ULX, depois CAMI, depois grupos): `Stockade - Host matches` (admin), `Stockade - Edit scenarios` (admin), `Stockade - Server settings` (superadmin).

Convars do cliente: `stockade_language` (auto / en / pt / es / fr / de / pl / ru / uk / tr / zh), `stockade_edgescroll`, `stockade_camspeed`, `stockade_invertdrag`, `stockade_unitdetail`, `stockade_missions`, `stockade_night`, `stockade_blood`.

Dados: `data/stockade/settings.json` (configurações do servidor), `data/stockade/fields/<mapa>.json` (campo lembrado do mapa) e `data/stockade/scenarios/<mapa>/*.json` (mapas feitos no criador).

Código no GitHub: https://github.com/ManoGustavo02/stockade. Mudar lá não muda a Oficina: depois de aceitar uma mudança é preciso publicar a versão nova como sempre.
