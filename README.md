<p align="center">
  <img src="workshop/banner_1_capa.jpg" alt="Stockade" width="100%">
</p>

<p align="center">
  <b>English</b> · <a href="README.pt-BR.md">Português</a>
</p>

Stockade is an old-school castle strategy game that runs inside Garry's Mod. You get a keep, four peasants and whatever map you loaded. The rest is up to you: chop wood, wall yourself in, train an army and go knock on somebody's gate.

<img src="workshop/icone_workshop.gif" alt="A match in motion" width="300" align="right">

It works on nearly any open map. Mountains, rivers, forests and quarries are raised fresh every match, up to 16 realms can sit at the table, and the computer will happily take the empty seats.

There are six ways to win or not win at all. You can fight to the last keep, hunt the enemy king, race for villages, play against the clock, or start a peaceful colony where the only thing that bites is the wolves.

Gold changes hands at the market, carts carry it down the roads, and somebody is usually waiting behind the trees. When you get tired of looking from above, press F2 and walk through your own town.

<br clear="right">

## Have a look around

<p align="center">
  <a href="docs/en/units.md"><img src="docs/img/nav_units_en.jpg" alt="Units" width="49%"></a>
  <a href="docs/en/buildings.md"><img src="docs/img/nav_buildings_en.jpg" alt="Buildings" width="49%"></a>
  <a href="docs/en/ways-to-play.md"><img src="docs/img/nav_modes_en.jpg" alt="Ways to play" width="49%"></a>
  <a href="docs/en/map-maker.md"><img src="docs/img/nav_maker_en.jpg" alt="Map maker" width="49%"></a>
</p>

There is also a page for the [technologies](docs/en/technologies.md), one with [every key](docs/en/controls.md) and one for [server owners](docs/en/servers.md).

## Playing it

The easy way is the Steam Workshop. To run it from here, copy the `stockade` folder (the inner one, with `addon.json` inside) to `garrysmod/addons`, pick Stockade in the gamemode menu, load a big map and press F1.

On a server:

```
+gamemode stockade +map gm_construct
```

If you play long matches with big armies, use the 64-bit version of the game. It is in Steam, under Garry's Mod > Properties > Betas > x86-64.

<p align="center">
  <img src="docs/img/village.jpg" alt="Soldiers fighting for a free village at night" width="100%">
  <br><i>Taking a free village after dark. The guards disagree.</i>
</p>

<p align="center">
  <img src="docs/img/bridge.jpg" alt="A stone wall crossing a pond on a wooden bridge" width="49%">
  <img src="docs/img/battle.jpg" alt="Four armies meeting in the open" width="49%">
  <br><i>Walls can cross water on a bridge. On the right, four kingdoms with the same idea.</i>
</p>

The game follows the language of your Garry's Mod: English, Portuguese, Spanish, French, German, Polish, Russian, Ukrainian, Turkish or Simplified Chinese. If you speak one of them and something reads oddly, the texts are in the `sh_lang` files and a correction is very welcome.

## Found something broken?

Open an [issue](../../issues) and say which map you were on, what you were doing and what showed up in red in the console. That last part helps the most.

## Want to change something?

Pull requests are welcome, small ones especially. The rules of the game are in `stockade/gamemodes/stockade/gamemode/core` and barely lean on Garry's Mod, which is why whole matches can be played by the computer in a terminal, without opening the game:

```
cd _fontes
python t_caos.py 1 9 conquest 4
```

That is nine minutes of war between four realms, and it complains if a builder stops working. Everything drawn on screen comes from scripts in the same folder (`_fontes` is Portuguese for sources). A few things to know before you start are in [CONTRIBUTING.md](CONTRIBUTING.md).

What changed in each version is in [CHANGELOG.md](CHANGELOG.md).

<p align="center">
  <img src="workshop/banner_4_insignias.jpg" alt="The sixteen crests" width="100%">
</p>

## Credits

Made by Mano Gustavo. The sounds are CC0, and [every one of them is listed](_fontes/CREDITOS_SONS.md) with its author. The letters are Alegreya Sans and IM Fell, both under the SIL Open Font License.
