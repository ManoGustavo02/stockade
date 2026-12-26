[Stockade](../../README.md) · **Units** · [Buildings](buildings.md) · [Technologies](technologies.md) · [Ways to play](ways-to-play.md) · [Controls](controls.md) · [Map maker](map-maker.md) · [Server owners](servers.md)

<sub>[Português](../pt/tropas.md)</sub>

# Units

Every soldier has a counter. Spearmen beat knights, knights run down archers and siege, swordsmen beat other infantry, archers wear down slow infantry from behind the line. Rams break gates and walls; catapults hit from far away but are helpless up close.

## On foot and on horseback

<table>
<tr>
<td align="center" width="250"><a id="peasant"></a><img src="../img/u_peasant.webp" alt="Peasant" height="200"></td>
<td>
<h3>Peasant</h3>
<p>Gathers wood, stone, iron, food and gold, fishes, builds and repairs. Every holding stands on them.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;50 &nbsp;·&nbsp; From the <a href="buildings.md#keep">keep</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Health 40 · Attack 3 · Armour 0/0 · Range melee · Speed 1.7</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="spearman"></a><img src="../img/u_spearman.webp" alt="Spearman" height="200"></td>
<td>
<h3>Spearman</h3>
<p>Cheap infantry with long spears. Holds the line and punishes cavalry.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;25 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;35 &nbsp;·&nbsp; From the <a href="buildings.md#barracks">barracks</a> &nbsp; <kbd>Z</kbd></p>
<p>Best against cavalry.</p>
<p><sub>Health 60 · Attack 5 · Armour 1/1 · Range melee · Speed 1.55</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="swordsman"></a><img src="../img/u_swordsman.webp" alt="Swordsman" height="200"></td>
<td>
<h3>Swordsman</h3>
<p>Armoured footman who wins most fights against other infantry.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;20 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;60 &nbsp;·&nbsp; From the <a href="buildings.md#barracks">barracks</a> &nbsp; <kbd>X</kbd></p>
<p>Best against infantry.</p>
<p><sub>Health 80 · Attack 9 · Armour 2/1 · Range melee · Speed 1.4</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="archer"></a><img src="../img/u_archer.webp" alt="Archer" height="200"></td>
<td>
<h3>Archer</h3>
<p>Shoots from behind the line, over low ridges and friendly heads. High mountains, walls and buildings of the map stop the arrows.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;35 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;25 &nbsp;·&nbsp; From the <a href="buildings.md#range">archery range</a> &nbsp; <kbd>Z</kbd></p>
<p>Best against infantry.</p>
<p><sub>Health 35 · Attack 4 · Armour 0/0 · Range 7.5 · Speed 1.55 · One shot every 1.8 s</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="knight"></a><img src="../img/u_knight.webp" alt="Knight" height="200"></td>
<td>
<h3>Knight</h3>
<p>Fast, heavy cavalry. Runs down archers and siege engines.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;60 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;70 &nbsp;·&nbsp; From the <a href="buildings.md#stable">stable</a> &nbsp; <kbd>Z</kbd></p>
<p>Best against archers and siege engines.</p>
<p><sub>Health 130 · Attack 10 · Armour 2/2 · Range melee · Speed 2.5</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="doctor"></a><img src="../img/u_doctor.webp" alt="Plague Doctor" height="200"></td>
<td>
<h3>Plague Doctor</h3>
<p>Heals wounded soldiers and peasants. Left alone, looks for the hurt nearby and tends to them. Never fights.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;15 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;70 &nbsp;·&nbsp; From the <a href="buildings.md#infirmary">infirmary</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Health 45 · Attack 0 · Armour 0/0 · Range melee · Speed 1.6</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="king"></a><img src="../img/u_king.webp" alt="King" height="200"></td>
<td>
<h3>King</h3>
<p>In a king's match the realm lives and dies with this one. A fine sword, but no match for a whole company. Soldiers around him hit harder or hold out longer, whichever he commands.</p>
<p>Best against infantry.</p>
<p><sub>Health 340 · Attack 22 · Armour 3/3 · Range melee · Speed 1.6</sub></p>
</td>
</tr>
</table>

## Siege

<table>
<tr>
<td align="center" width="250"><a id="ram"></a><img src="../img/u_ram.webp" alt="Battering Ram" height="150"></td>
<td>
<h3>Battering Ram</h3>
<p>Batters gates, walls and buildings. Ignores soldiers and shrugs off arrows.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;160 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;40 &nbsp;·&nbsp; From the <a href="buildings.md#workshop">siege workshop</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Health 320 · Attack 72 · Armour 2/9 · Range melee · Speed 1.15</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="catapult"></a><img src="../img/u_catapult.webp" alt="Catapult" height="150"></td>
<td>
<h3>Catapult</h3>
<p>Hurls stones over walls at long range. Cannot hit anything standing too close.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;180 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;60 &nbsp;·&nbsp; From the <a href="buildings.md#workshop">siege workshop</a> &nbsp; <kbd>X</kbd></p>
<p><sub>Health 100 · Attack 32 · Armour 0/4 · Range 11 · Speed 0.85 · One shot every 5 s</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="trojan"></a><img src="../img/u_trojan.webp" alt="Wooden Horse" height="150"></td>
<td>
<h3>Wooden Horse</h3>
<p>Hides up to ten foot soldiers. Guards open their gates to it and nobody shoots at it on their own. Press U to let everyone out.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;260 &nbsp; <img src="../img/i_gold.png" width="20" align="absmiddle" alt="Gold">&nbsp;40 &nbsp;·&nbsp; From the <a href="buildings.md#workshop">siege workshop</a> &nbsp; <kbd>C</kbd></p>
<p><sub>Health 340 · Attack 0 · Armour 1/7 · Range melee · Speed 1.05</sub></p>
</td>
</tr>
</table>

## Gunpowder

<table>
<tr>
<td align="center" width="250"><a id="musketeer"></a><img src="../img/u_musketeer.webp" alt="Musketeer" height="200"></td>
<td>
<h3>Musketeer</h3>
<p>One shot goes through any armour, from farther than a bow, but reloading takes long. Keep infantry in front.</p>
<p><img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;75 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;60 &nbsp;·&nbsp; From the <a href="buildings.md#foundry">foundry</a> &nbsp; <kbd>Z</kbd></p>
<p>Best against cavalry.</p>
<p><sub>Health 48 · Attack 19 · Armour 0/0 · Range 8.5 · Speed 1.4 · One shot every 4.2 s</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="cannon"></a><img src="../img/u_cannon.webp" alt="Cannon" height="150"></td>
<td>
<h3>Cannon</h3>
<p>Two men and a bronze barrel that brings down towers and walls. Dear, slow and helpless up close.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;200 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;300 &nbsp;·&nbsp; From the <a href="buildings.md#foundry">foundry</a> &nbsp; <kbd>X</kbd></p>
<p><sub>Health 170 · Attack 95 · Armour 0/5 · Range 13 · Speed 0.72 · One shot every 7.5 s</sub></p>
</td>
</tr>
</table>

## Ships

<table>
<tr>
<td align="center" width="250"><a id="transport"></a><img src="../img/u_transport.webp" alt="Transport Cog" height="150"></td>
<td>
<h3>Transport Cog</h3>
<p>Carries up to fourteen people across water, more with Deeper Holds. Right-click it with soldiers or peasants to board, then right-click the far shore to land them.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;120 &nbsp;·&nbsp; From the <a href="buildings.md#port">harbour</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Health 260 · Attack 0 · Armour 0/3 · Range melee · Speed 2.3</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="warship"></a><img src="../img/u_warship.webp" alt="War Galley" height="150"></td>
<td>
<h3>War Galley</h3>
<p>Archers on a galley. Rules the water and shoots anything near the shore. Strong against other ships. The harbour can arm it with cannons.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;180 &nbsp; <img src="../img/i_iron.png" width="20" align="absmiddle" alt="Iron">&nbsp;40 &nbsp;·&nbsp; From the <a href="buildings.md#port">harbour</a> &nbsp; <kbd>X</kbd></p>
<p>Best against ships.</p>
<p><sub>Health 340 · Attack 10 · Armour 1/4 · Range 8 · Speed 2 · One shot every 1.8 s</sub></p>
</td>
</tr>
</table>

## Trade

<table>
<tr>
<td align="center" width="250"><a id="cart"></a><img src="../img/u_cart.webp" alt="Trade Cart" height="150"></td>
<td>
<h3>Trade Cart</h3>
<p>Travels between your market and another one, or a village, and comes home with gold. The longer the road, the more it earns. Right-click a market to choose where it goes.</p>
<p><img src="../img/i_wood.png" width="20" align="absmiddle" alt="Wood">&nbsp;90 &nbsp; <img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;40 &nbsp;·&nbsp; From the <a href="buildings.md#market">market</a> &nbsp; <kbd>Z</kbd></p>
<p><sub>Health 110 · Attack 0 · Armour 0/2 · Range melee · Speed 1.3</sub></p>
</td>
</tr>
</table>

## Out in the woods

<table>
<tr>
<td align="center" width="250"><a id="deer"></a><img src="../img/u_deer.webp" alt="Deer" height="150"></td>
<td>
<h3>Deer</h3>
<p>Runs from people and never bites. Easy food for whoever hunts it.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;+45</p>
<p><sub>Health 24 · Attack 0 · Armour 0/0 · Range melee · Speed 2.5</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="wolf"></a><img src="../img/u_wolf.webp" alt="Wolf" height="150"></td>
<td>
<h3>Wolf</h3>
<p>Hunts in packs. By night the smell of food brings wolves out of the woods.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;+20</p>
<p><sub>Health 42 · Attack 5 · Armour 0/0 · Range melee · Speed 2.3</sub></p>
</td>
</tr>
<tr>
<td align="center" width="250"><a id="bear"></a><img src="../img/u_bear.webp" alt="Bear" height="150"></td>
<td>
<h3>Bear</h3>
<p>Minds its own business until somebody walks too close. Bring several soldiers. Gives a lot of food.</p>
<p><img src="../img/i_food.png" width="20" align="absmiddle" alt="Food">&nbsp;+80</p>
<p><sub>Health 210 · Attack 15 · Armour 1/1 · Range melee · Speed 1.75</sub></p>
</td>
</tr>
</table>

## How a battle goes

Armour has two numbers: against blows and against arrows. Arrows fly in an arc: they pass over low ridges, but a high mountain, a wall of the map or a cliff in the way means the archer has to move first. Towers shoot from higher up, so they clear more. Units on high ground see farther.

**Formations (C, F, G).** An army marches in line, square or loose order and faces where it was sent. Spears and swords take the front, horsemen the wings, archers and engines the back, and the column keeps the pace of its slowest so nobody arrives alone. Loose order suffers far less from catapult stones.

**Mountains.** Nobody walks or builds on them. The passes between them are where wars are decided.

**Steep ground.** Slopes and low ledges can be climbed on foot, slowly. Horses and siege engines go around. No realm starts on ground its people cannot leave.

**Fog.** The land, the woods and the mountains are always in sight; enemy troops, their buildings and the chests only once your side has been there. Ground you have explored stays open, unless the rules say the fog closes again.

**Shields.** The Shield Drill at the barracks teaches spearmen and swordsmen to catch blows and arrows from the front. Stones and rams go through.

**Chests.** Old chests lie about the field and more turn up during the match. Once found, they stay on the minimap as gold diamonds. Right-click one with any unit on foot; whoever pries it open first takes the materials inside for their realm.

**Water.** Build a Harbour on firm ground at the shore. A Transport Cog carries fourteen people, or twenty-two with Deeper Holds: select them and right-click the ship to board, then right-click land to put them ashore (or press U). War Galleys guard the water and shoot along the coast, and Ship Cannons turn them against walls too.

**The wooden horse.** Up to ten foot soldiers hide inside. Right-click it with them, then send it to the enemy. Nobody shoots at it on their own, and the guards open any gate that is not barred. Press U behind the walls and out they come. If somebody breaks it open first, only half of them get out.

---

Before: [Server owners](servers.md) &nbsp;·&nbsp; Next: [Buildings](buildings.md)
