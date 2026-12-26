[Stockade](../../README.pt-BR.md) · **Tropas** · [Construções](construcoes.md) · [Tecnologias](tecnologias.md) · [Modos de jogo](modos.md) · [Controles](controles.md) · [Criador de mapas](criador-de-mapas.md) · [Donos de servidor](servidores.md)

<sub>[English](../en/units.md)</sub>

# Tropas

Todo soldado tem um contra. Lanceiros vencem cavaleiros, cavaleiros atropelam arqueiros e cerco, espadachins vencem outra infantaria, arqueiros desgastam a infantaria lenta de trás da linha. Aríetes quebram portões e muralhas; catapultas acertam de longe, mas ficam indefesas de perto.

## A pé e a cavalo

<table>
<tr>
<td align="center" width="250"><a id="peasant"></a><img src="../img/u_peasant.webp" alt="Camponês" height="200"></td>
<td>
<h3>Camponês</h3>
<p>Coleta madeira, pedra, ferro, comida e ouro, pesca, constrói e conserta. Todo o reino depende deles.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;50 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#keep">Castelo</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Vida 40 · Ataque 3 · Armadura 0/0 · Alcance corpo a corpo · Velocidade 1,7</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="spearman"></a><img src="../img/u_spearman.webp" alt="Lanceiro" height="200"></td>
<td>
<h3>Lanceiro</h3>
<p>Infantaria barata de lança longa. Segura a linha e castiga a cavalaria.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;25 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;35 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#barracks">Quartel</a> &nbsp; <kbd>Z</kbd></p>
<p>Bom contra cavalaria.</p>
<p><sub>Vida 60 · Ataque 5 · Armadura 1/1 · Alcance corpo a corpo · Velocidade 1,55</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="swordsman"></a><img src="../img/u_swordsman.webp" alt="Espadachim" height="200"></td>
<td>
<h3>Espadachim</h3>
<p>Soldado de armadura que vence a maioria das lutas contra outra infantaria.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;20 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;60 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#barracks">Quartel</a> &nbsp; <kbd>X</kbd></p>
<p>Bom contra infantaria.</p>
<p><sub>Vida 80 · Ataque 9 · Armadura 2/1 · Alcance corpo a corpo · Velocidade 1,4</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="archer"></a><img src="../img/u_archer.webp" alt="Arqueiro" height="200"></td>
<td>
<h3>Arqueiro</h3>
<p>Atira de trás da linha, por cima de morros baixos e dos companheiros. Montanhas altas, paredes e prédios do mapa param as flechas.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;35 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;25 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#range">Campo de Tiro</a> &nbsp; <kbd>Z</kbd></p>
<p>Bom contra infantaria.</p>
<p><sub>Vida 35 · Ataque 4 · Armadura 0/0 · Alcance 7,5 · Velocidade 1,55 · Um tiro a cada 1,8 s</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="knight"></a><img src="../img/u_knight.webp" alt="Cavaleiro" height="200"></td>
<td>
<h3>Cavaleiro</h3>
<p>Cavalaria pesada e rápida. Atropela arqueiros e máquinas de cerco.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;60 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;70 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#stable">Estábulo</a> &nbsp; <kbd>Z</kbd></p>
<p>Bom contra arqueiros e máquinas de cerco.</p>
<p><sub>Vida 130 · Ataque 10 · Armadura 2/2 · Alcance corpo a corpo · Velocidade 2,5</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="doctor"></a><img src="../img/u_doctor.webp" alt="Médico da Peste" height="200"></td>
<td>
<h3>Médico da Peste</h3>
<p>Cura soldados e camponeses feridos. Sem ordens, procura quem está machucado por perto e vai cuidar. Nunca luta.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;15 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;70 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#infirmary">Enfermaria</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Vida 45 · Ataque 0 · Armadura 0/0 · Alcance corpo a corpo · Velocidade 1,6</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="king"></a><img src="../img/u_king.webp" alt="Rei" height="200"></td>
<td>
<h3>Rei</h3>
<p>Na partida do rei, o reino vive e morre com ele. É bom de espada, mas não dá conta de uma companhia inteira. Os soldados em volta dele batem mais forte ou aguentam mais, conforme o comando que ele der.</p>
<p>Bom contra infantaria.</p>
<p><sub>Vida 340 · Ataque 22 · Armadura 3/3 · Alcance corpo a corpo · Velocidade 1,6</sub></p>
</td>
</tr>
</table>

## Cerco

<table>
<tr>
<td align="center" width="250"><a id="ram"></a><img src="../img/u_ram.webp" alt="Aríete" height="150"></td>
<td>
<h3>Aríete</h3>
<p>Derruba portões, muralhas e prédios. Ignora soldados e quase não sente flechas.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;160 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;40 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#workshop">Oficina de Cerco</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Vida 320 · Ataque 72 · Armadura 2/9 · Alcance corpo a corpo · Velocidade 1,15</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="catapult"></a><img src="../img/u_catapult.webp" alt="Catapulta" height="150"></td>
<td>
<h3>Catapulta</h3>
<p>Arremessa pedras por cima das muralhas de longe. Não acerta quem está perto demais.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;180 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;60 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#workshop">Oficina de Cerco</a> &nbsp; <kbd>X</kbd></p>
<p><sub>Vida 100 · Ataque 32 · Armadura 0/4 · Alcance 11 · Velocidade 0,85 · Um tiro a cada 5 s</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="trojan"></a><img src="../img/u_trojan.webp" alt="Cavalo de Madeira" height="150"></td>
<td>
<h3>Cavalo de Madeira</h3>
<p>Esconde até dez soldados a pé. Os guardas abrem os portões para ele e ninguém atira nele por conta própria. Aperte U para todos saírem.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;260 &nbsp; <img src="../img/i_gold.png" width="20" align="absmiddle" alt="Ouro">&nbsp;40 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#workshop">Oficina de Cerco</a> &nbsp; <kbd>C</kbd></p>
<p><sub>Vida 340 · Ataque 0 · Armadura 1/7 · Alcance corpo a corpo · Velocidade 1,05</sub></p>
</td>
</tr>
</table>

## Pólvora

<table>
<tr>
<td align="center" width="250"><a id="musketeer"></a><img src="../img/u_musketeer.webp" alt="Mosqueteiro" height="200"></td>
<td>
<h3>Mosqueteiro</h3>
<p>Um tiro atravessa qualquer armadura, de mais longe que um arco, mas recarregar demora. Deixe infantaria na frente.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;75 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;60 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#foundry">Fundição</a> &nbsp; <kbd>Z</kbd></p>
<p>Bom contra cavalaria.</p>
<p><sub>Vida 48 · Ataque 19 · Armadura 0/0 · Alcance 8,5 · Velocidade 1,4 · Um tiro a cada 4,2 s</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="cannon"></a><img src="../img/u_cannon.webp" alt="Canhão" height="150"></td>
<td>
<h3>Canhão</h3>
<p>Dois homens e um cano de bronze que derruba torres e muralhas. Caro, lento e indefeso de perto.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;200 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;300 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#foundry">Fundição</a> &nbsp; <kbd>X</kbd></p>
<p><sub>Vida 170 · Ataque 95 · Armadura 0/5 · Alcance 13 · Velocidade 0,72 · Um tiro a cada 7,5 s</sub></p>
</td>
</tr>
</table>

## Navios

<table>
<tr>
<td align="center" width="250"><a id="transport"></a><img src="../img/u_transport.webp" alt="Navio de Transporte" height="150"></td>
<td>
<h3>Navio de Transporte</h3>
<p>Leva até catorze pessoas pela água, e mais com os Porões Fundos. Clique com o botão direito nele com soldados ou camponeses para embarcar, depois no outro litoral para desembarcar.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;120 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#port">Porto</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Vida 260 · Ataque 0 · Armadura 0/3 · Alcance corpo a corpo · Velocidade 2,3</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="warship"></a><img src="../img/u_warship.webp" alt="Galé de Guerra" height="150"></td>
<td>
<h3>Galé de Guerra</h3>
<p>Arqueiros numa galé. Domina a água e atira em tudo perto da margem. Forte contra outros navios. O porto pode armar ela com canhões.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;180 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Ferro">&nbsp;40 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#port">Porto</a> &nbsp; <kbd>X</kbd></p>
<p>Bom contra navios.</p>
<p><sub>Vida 340 · Ataque 10 · Armadura 1/4 · Alcance 8 · Velocidade 2 · Um tiro a cada 1,8 s</sub></p>
</td>
</tr>
</table>

## Comércio

<table>
<tr>
<td align="center" width="250"><a id="cart"></a><img src="../img/u_cart.webp" alt="Carroça de Comércio" height="150"></td>
<td>
<h3>Carroça de Comércio</h3>
<p>Viaja entre o seu mercado e outro, ou uma vila, e volta com ouro. Quanto mais longe, mais rende. Clique com o botão direito num mercado para escolher aonde ela vai.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Madeira">&nbsp;90 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;40 &nbsp;·&nbsp; Vem de: <a href="construcoes.md#market">Mercado</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Vida 110 · Ataque 0 · Armadura 0/2 · Alcance corpo a corpo · Velocidade 1,3</sub></p>
</td>
</tr>
</table>

## Na mata

<table>
<tr>
<td align="center" width="250"><a id="deer"></a><img src="../img/u_deer.webp" alt="Cervo" height="150"></td>
<td>
<h3>Cervo</h3>
<p>Foge de gente e nunca morde. Comida fácil para quem caçar.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;+45</p>
<p><sub>Vida 24 · Ataque 0 · Armadura 0/0 · Alcance corpo a corpo · Velocidade 2,5</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="wolf"></a><img src="../img/u_wolf.webp" alt="Lobo" height="150"></td>
<td>
<h3>Lobo</h3>
<p>Caça em bando. De noite, o cheiro de comida tira os lobos da mata.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;+20</p>
<p><sub>Vida 42 · Ataque 5 · Armadura 0/0 · Alcance corpo a corpo · Velocidade 2,3</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="bear"></a><img src="../img/u_bear.webp" alt="Urso" height="150"></td>
<td>
<h3>Urso</h3>
<p>Fica na dele até alguém chegar perto demais. Leve vários soldados. Rende muita comida.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Comida">&nbsp;+80</p>
<p><sub>Vida 210 · Ataque 15 · Armadura 1/1 · Alcance corpo a corpo · Velocidade 1,75</sub></p>
</td>
</tr>
</table>

## Como é uma batalha

A armadura tem dois números: contra golpes e contra flechas. As flechas voam em arco: passam por cima de morros baixos, mas uma montanha alta, uma parede do mapa ou um paredão no caminho obriga o arqueiro a se mexer primeiro. As torres atiram do alto, então passam por cima de mais coisa. Unidades no alto enxergam mais longe.

**Formações (C, F, G).** O exército marcha em linha, em bloco ou aberto e fica virado para onde foi mandado. Lanças e espadas vão na frente, a cavalaria nas alas, arqueiros e máquinas atrás, e a coluna anda no ritmo do mais lento para ninguém chegar sozinho. A formação aberta sofre bem menos com as pedras das catapultas.

**Montanhas.** Ninguém anda nem constrói nelas. É nas passagens entre elas que as guerras se decidem.

**Terreno íngreme.** Ladeiras e degraus baixos podem ser escalados a pé, devagar. Cavalos e máquinas de cerco dão a volta. Nenhum reino começa num lugar de onde o seu povo não consiga sair.

**Névoa.** O terreno, as florestas e as montanhas estão sempre à vista; tropas inimigas, construções delas e baús, só onde o seu lado já passou. O que você explorou continua aberto, a não ser que as regras digam que a névoa volta.

**Escudos.** O Treino de Escudo, no quartel, ensina lanceiros e espadachins a aparar golpes e flechas que vêm de frente. Pedras e aríetes passam.

**Baús.** Baús antigos ficam espalhados pelo campo e outros aparecem durante a partida. Depois de achados, ficam no minimapa como losangos dourados. Clique com o botão direito num deles com qualquer unidade a pé; quem arrombar primeiro leva os materiais de dentro para o seu reino.

**Água.** Construa um Porto em terra firme na beira da água. O Navio de Transporte leva catorze pessoas, ou vinte e duas com os Porões Fundos: selecione-as e clique com o botão direito no navio para embarcar, depois clique em terra para desembarcar (ou aperte U). As Galés de Guerra protegem a água e atiram ao longo da costa, e os Canhões de Navio fazem elas acertarem muralhas também.

**O cavalo de madeira.** Até dez soldados a pé se escondem dentro. Clique com o botão direito nele com os soldados e mande o cavalo até o inimigo. Ninguém atira nele por conta própria, e os guardas abrem qualquer portão que não esteja trancado. Aperte U atrás das muralhas e eles saem. Se alguém quebrar o cavalo antes, só metade consegue sair.

---

Antes: [Donos de servidor](servidores.md) &nbsp;·&nbsp; Depois: [Construções](construcoes.md)
