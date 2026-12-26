<p align="center">
  <img src="workshop/banner_1_capa.jpg" alt="Stockade" width="100%">
</p>

<p align="center">
  <a href="README.md">English</a> · <b>Português</b>
</p>

Stockade é um jogo de estratégia com castelo, daqueles antigos, rodando dentro do Garry's Mod. Você ganha um castelo, quatro camponeses e o mapa que tiver aberto. O resto é com você: cortar lenha, erguer muralha, treinar um exército e ir bater no portão de alguém.

<img src="workshop/icone_workshop.gif" alt="Uma partida em movimento" width="300" align="right">

Funciona em quase todo mapa aberto. As montanhas, os rios, as florestas e as pedreiras nascem de novo a cada partida, cabem até 16 reinos na mesa, e o computador ocupa os lugares vazios sem reclamar.

São seis jeitos de jogar. Dá para lutar até o último castelo, caçar o rei inimigo, disputar vilas, correr contra o relógio ou abrir uma colônia em paz, onde só os lobos mordem.

O ouro troca de mãos no mercado, as carroças levam pela estrada e quase sempre tem alguém esperando atrás das árvores. Cansou de olhar de cima? Aperte F2 e ande pela sua própria cidade.

<br clear="right">

## Dê uma volta

<p align="center">
  <a href="docs/pt/tropas.md"><img src="docs/img/nav_units_pt.jpg" alt="Tropas" width="49%"></a>
  <a href="docs/pt/construcoes.md"><img src="docs/img/nav_buildings_pt.jpg" alt="Construções" width="49%"></a>
  <a href="docs/pt/modos.md"><img src="docs/img/nav_modes_pt.jpg" alt="Modos de jogo" width="49%"></a>
  <a href="docs/pt/criador-de-mapas.md"><img src="docs/img/nav_maker_pt.jpg" alt="Criador de mapas" width="49%"></a>
</p>

Tem também uma página com as [tecnologias](docs/pt/tecnologias.md), uma com [todas as teclas](docs/pt/controles.md) e uma para [donos de servidor](docs/pt/servidores.md).

## Como jogar

O jeito fácil é pela Oficina Steam. Para rodar daqui, copie a pasta `stockade` (a de dentro, que tem o `addon.json`) para `garrysmod/addons`, escolha Stockade no menu de gamemodes, abra um mapa grande e aperte F1.

Em servidor:

```
+gamemode stockade +map gm_construct
```

Se for jogar partidas longas com exércitos grandes, use a versão de 64 bits do jogo. Fica na Steam, em Garry's Mod > Propriedades > Betas > x86-64.

<p align="center">
  <img src="docs/img/village.jpg" alt="Soldados lutando por uma vila livre à noite" width="100%">
  <br><i>Tomando uma vila livre no escuro. Os guardas não gostaram.</i>
</p>

<p align="center">
  <img src="docs/img/bridge.jpg" alt="Muralha de pedra atravessando um lago em cima de uma ponte de madeira" width="49%">
  <img src="docs/img/battle.jpg" alt="Quatro exércitos se encontrando em campo aberto" width="49%">
  <br><i>A muralha pode atravessar a água em cima da ponte. À direita, quatro reinos com a mesma ideia.</i>
</p>

O jogo segue a língua do seu Garry's Mod: português, inglês, espanhol, francês, alemão, polonês, russo, ucraniano, turco ou chinês simplificado. Se você fala alguma delas e algo soou estranho, os textos estão nos arquivos `sh_lang` e a correção é muito bem-vinda.

## Achou algo quebrado?

Abra uma [issue](../../issues) contando em que mapa estava, o que estava fazendo e o que apareceu em vermelho no console. Essa última parte é a que mais ajuda.

## Quer mudar alguma coisa?

Pode mandar pull request, de preferência pequeno. As regras do jogo ficam em `stockade/gamemodes/stockade/gamemode/core` e quase não dependem do Garry's Mod. Por isso o computador consegue jogar partidas inteiras no terminal, sem abrir o jogo:

```
cd _fontes
python t_caos.py 1 9 conquest 4
```

São nove minutos de guerra entre quatro reinos, e ele reclama se algum construtor parar de trabalhar. Tudo o que aparece na tela sai dos scripts dessa mesma pasta, e o [LEIAME.md](LEIAME.md) explica cada um. Antes de começar, dê uma olhada no [CONTRIBUTING.md](CONTRIBUTING.md).

O que mudou em cada versão está no [CHANGELOG.md](CHANGELOG.md).

<p align="center">
  <img src="workshop/banner_4_insignias.jpg" alt="As dezesseis insígnias" width="100%">
</p>

## Créditos

Feito por Mano Gustavo. Os sons são CC0, e [cada um está na lista](_fontes/CREDITOS_SONS.md) com o autor. As letras são Alegreya Sans e IM Fell, as duas com a SIL Open Font License.
