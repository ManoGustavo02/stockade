-- Stockade: words. English and Brazilian Portuguese here, the other languages in sh_lang_xx.lua;
-- the game's language picks one (or stockade_language).
SK = SK or {}
SK.Lang = SK.Lang or {}

local en, pt = {}, {}
SK.Lang.en, SK.Lang.pt = en, pt

---------------------------------------------------------------- resources, units, buildings, techs

en.r_wood, pt.r_wood = "Wood", "Madeira"
en.r_stone, pt.r_stone = "Stone", "Pedra"
en.r_iron, pt.r_iron = "Iron", "Ferro"
en.r_food, pt.r_food = "Food", "Comida"
en.hud_res_tip_wood = "Chopped from trees. Dropped at the keep or a lumber camp."
pt.hud_res_tip_wood = "Cortada das árvores. Entregue no castelo ou numa serraria."
en.hud_res_tip_stone = "Cut from grey rock. Dropped at the keep or a mining camp."
pt.hud_res_tip_stone = "Tirada da rocha cinza. Entregue no castelo ou num acampamento de mina."
en.hud_res_tip_iron = "Dug from rusty rock. Dropped at the keep or a mining camp."
pt.hud_res_tip_iron = "Cavado da rocha avermelhada. Entregue no castelo ou num acampamento de mina."
en.hud_res_tip_food = "Picked from berry bushes, farmed or fished. Dropped at the keep, a mill or a fishing hut."
pt.hud_res_tip_food = "Colhida dos arbustos de frutas, das fazendas ou pescada. Entregue no castelo, num moinho ou numa cabana de pesca."

en.u_peasant, pt.u_peasant = "Peasant", "Camponês"
en.u_spearman, pt.u_spearman = "Spearman", "Lanceiro"
en.u_swordsman, pt.u_swordsman = "Swordsman", "Espadachim"
en.u_archer, pt.u_archer = "Archer", "Arqueiro"
en.u_knight, pt.u_knight = "Knight", "Cavaleiro"
en.u_ram, pt.u_ram = "Battering Ram", "Aríete"
en.u_catapult, pt.u_catapult = "Catapult", "Catapulta"
en.u_transport, pt.u_transport = "Transport Cog", "Navio de Transporte"
en.u_warship, pt.u_warship = "War Galley", "Galé de Guerra"

en.d_peasant = "Gathers wood, stone, iron, food and gold, fishes, builds and repairs. Every holding stands on them."
pt.d_peasant = "Coleta madeira, pedra, ferro, comida e ouro, pesca, constrói e conserta. Todo o reino depende deles."
en.d_spearman = "Cheap infantry with long spears. Holds the line and punishes cavalry."
pt.d_spearman = "Infantaria barata de lança longa. Segura a linha e castiga a cavalaria."
en.d_swordsman = "Armoured footman who wins most fights against other infantry."
pt.d_swordsman = "Soldado de armadura que vence a maioria das lutas contra outra infantaria."
en.d_knight = "Fast, heavy cavalry. Runs down archers and siege engines."
pt.d_knight = "Cavalaria pesada e rápida. Atropela arqueiros e máquinas de cerco."
en.d_ram = "Batters gates, walls and buildings. Ignores soldiers and shrugs off arrows."
pt.d_ram = "Derruba portões, muralhas e prédios. Ignora soldados e quase não sente flechas."
en.d_catapult = "Hurls stones over walls at long range. Cannot hit anything standing too close."
pt.d_catapult = "Arremessa pedras por cima das muralhas de longe. Não acerta quem está perto demais."
en.d_transport = "Carries up to fourteen people across water, more with Deeper Holds. Right-click it with soldiers or peasants to board, then right-click the far shore to land them."
pt.d_transport = "Leva até catorze pessoas pela água, e mais com os Porões Fundos. Clique com o botão direito nele com soldados ou camponeses para embarcar, depois no outro litoral para desembarcar."
en.d_warship = "Archers on a galley. Rules the water and shoots anything near the shore. Strong against other ships. The harbour can arm it with cannons."
pt.d_warship = "Arqueiros numa galé. Domina a água e atira em tudo perto da margem. Forte contra outros navios. O porto pode armar ela com canhões."

en.b_keep, pt.b_keep = "Keep", "Castelo"
en.b_house, pt.b_house = "House", "Casa"
en.b_lumbercamp, pt.b_lumbercamp = "Lumber Camp", "Serraria"
en.b_minecamp, pt.b_minecamp = "Mining Camp", "Acampamento de Mina"
en.b_mill, pt.b_mill = "Mill", "Moinho"
en.b_farm, pt.b_farm = "Farm", "Fazenda"
en.b_barracks, pt.b_barracks = "Barracks", "Quartel"
en.b_range, pt.b_range = "Archery Range", "Campo de Tiro"
en.b_stable, pt.b_stable = "Stable", "Estábulo"
en.b_workshop, pt.b_workshop = "Siege Workshop", "Oficina de Cerco"
en.b_smithy, pt.b_smithy = "Smithy", "Ferraria"
en.b_tower, pt.b_tower = "Tower", "Torre"
en.b_palisade, pt.b_palisade = "Palisade", "Paliçada"
en.b_wall, pt.b_wall = "Stone Wall", "Muralha de Pedra"
en.b_pgate, pt.b_pgate = "Wooden Gate", "Portão de Madeira"
en.b_sgate, pt.b_sgate = "Stone Gate", "Portão de Pedra"
en.b_port, pt.b_port = "Harbour", "Porto"

en.d_keep = "The heart of your holding. Trains peasants, takes every resource and shoots at enemies nearby."
pt.d_keep = "O coração do seu reino. Treina camponeses, recebe todos os recursos e atira nos inimigos por perto."
en.d_house = "Shelter for five more people."
pt.d_house = "Abrigo para mais cinco pessoas."
en.d_lumbercamp = "Wood is dropped here. Build it at the edge of a forest. It plants new trees around it."
pt.d_lumbercamp = "A madeira é entregue aqui. Construa na beira de uma floresta. Ela planta árvores novas em volta."
en.d_minecamp = "Stone, iron and gold are dropped here. Build it next to the rocks. New stone and iron turn up around it."
pt.d_minecamp = "Pedra, ferro e ouro são entregues aqui. Construa ao lado das rochas. Pedra e ferro novos aparecem em volta."
en.d_mill = "Food is dropped here. Farms close to a mill yield 30% more, so put them around it."
pt.d_mill = "A comida é entregue aqui. Fazendas perto de um moinho rendem 30% a mais, então coloque em volta dele."
en.d_farm = "Food that never runs out, worked by one peasant (more with the mill's techs). Slower than berries, but endless, and 30% more next to a mill."
pt.d_farm = "Comida que nunca acaba, trabalhada por um camponês (mais, com os treinos do moinho). Mais lenta que as frutas, mas infinita, e 30% maior perto de um moinho."
en.d_barracks, pt.d_barracks = "Trains spearmen and swordsmen.", "Treina lanceiros e espadachins."
en.d_range, pt.d_range = "Trains archers.", "Treina arqueiros."
en.d_stable, pt.d_stable = "Trains knights.", "Treina cavaleiros."
en.d_workshop, pt.d_workshop = "Builds battering rams, catapults and wooden horses.", "Constrói aríetes, catapultas e cavalos de madeira."
en.d_smithy = "Researches better weapons and armour, and arrow slits for towers."
pt.d_smithy = "Pesquisa armas e armaduras melhores, e seteiras para as torres."
en.d_tower = "Shoots at enemies it can see. Can be raised on top of your own wall. The rules of the match say how many each realm may have."
pt.d_tower = "Atira nos inimigos que consegue ver. Pode ser erguida em cima da sua própria muralha. As regras da partida dizem quantas cada reino pode ter."
en.d_palisade = "Cheap wooden wall. Click the start, then the end of the line."
pt.d_palisade = "Muro de madeira barato. Clique no começo e depois no fim da linha."
en.d_wall = "Stone wall, far tougher than a palisade. Click the start, then the end of the line. Archers and musketeers can stand on top of it: right-click the finished wall with them."
pt.d_wall = "Muralha de pedra, muito mais resistente que a paliçada. Clique no começo e depois no fim da linha. Arqueiros e mosqueteiros podem subir nela: clique com o botão direito na muralha pronta com eles."
en.d_pgate = "Opens by itself for your side and allies. Can be held open or locked. Place it on your own wall."
pt.d_pgate = "Abre sozinho para o seu lado e aliados. Pode ficar aberto ou trancado. Coloque sobre a sua muralha."
en.d_sgate, pt.d_sgate = en.d_pgate, pt.d_pgate
en.d_port = "Builds ships. Must stand on firm ground right at the water's edge."
pt.d_port = "Constrói navios. Precisa ficar em terra firme bem na beira da água."

en.t_wheelbarrow, pt.t_wheelbarrow = "Wheelbarrow", "Carrinho de Mão"
en.t_masonry, pt.t_masonry = "Masonry", "Alvenaria"
en.t_axe, pt.t_axe = "Double-Bit Axe", "Machado de Dois Gumes"
en.t_saw, pt.t_saw = "Bow Saw", "Serra de Arco"
en.t_picks, pt.t_picks = "Iron Picks", "Picaretas de Ferro"
en.t_shaft, pt.t_shaft = "Shaft Mining", "Mineração em Poço"
en.t_plough, pt.t_plough = "Heavy Plough", "Arado Pesado"
en.t_forging, pt.t_forging = "Forging", "Forja"
en.t_forging2, pt.t_forging2 = "Iron Casting", "Fundição de Ferro"
en.t_fletching, pt.t_fletching = "Fletching", "Emplumação"
en.t_mail, pt.t_mail = "Chain Mail", "Cota de Malha"
en.t_plate, pt.t_plate = "Plate Armour", "Armadura de Placas"
en.t_barding, pt.t_barding = "Horse Barding", "Barda de Cavalo"
en.t_arrowslits, pt.t_arrowslits = "Arrow Slits", "Seteiras"
en.t_shields, pt.t_shields = "Shield Drill", "Treino de Escudo"

en.d_wheelbarrow = "Peasants carry 5 more and walk 10% faster."
pt.d_wheelbarrow = "Camponeses carregam 5 a mais e andam 10% mais rápido."
en.d_masonry, pt.d_masonry = "Buildings have 20% more health.", "Os prédios ganham 20% de vida."
en.d_axe, pt.d_axe = "Wood is gathered 20% faster.", "A madeira é coletada 20% mais rápido."
en.d_saw, pt.d_saw = "Wood is gathered another 20% faster.", "A madeira é coletada mais 20% mais rápido."
en.d_picks, pt.d_picks = "Stone, iron and gold are gathered 20% faster.", "Pedra, ferro e ouro são coletados 20% mais rápido."
en.d_shaft, pt.d_shaft = "Stone, iron and gold are gathered another 20% faster.", "Pedra, ferro e ouro são coletados mais 20% mais rápido."
en.d_plough, pt.d_plough = "Food is gathered 25% faster.", "A comida é coletada 25% mais rápido."
en.d_forging, pt.d_forging = "Melee soldiers deal +1 damage.", "Soldados corpo a corpo causam +1 de dano."
en.d_forging2, pt.d_forging2 = "Melee soldiers deal another +2 damage.", "Soldados corpo a corpo causam mais +2 de dano."
en.d_fletching, pt.d_fletching = "Archers deal +1 damage and shoot 1 cell farther.", "Arqueiros causam +1 de dano e atiram 1 casa mais longe."
en.d_mail, pt.d_mail = "Infantry +1 melee and +1 arrow armour.", "Infantaria ganha +1 de armadura contra golpes e +1 contra flechas."
en.d_plate, pt.d_plate = "Infantry +1 melee and +2 arrow armour.", "Infantaria ganha +1 de armadura contra golpes e +2 contra flechas."
en.d_barding, pt.d_barding = "Knights +1 melee and +2 arrow armour.", "Cavaleiros ganham +1 de armadura contra golpes e +2 contra flechas."
en.d_arrowslits, pt.d_arrowslits = "Towers and the keep deal +3 damage.", "Torres e o castelo causam +3 de dano."
en.d_shields = "Spearmen and swordsmen learn to raise their shields: part of the blows and arrows from the front do no damage."
pt.d_shields = "Lanceiros e espadachins aprendem a levantar o escudo: parte dos golpes e flechas que vêm de frente não causa dano."
en.t_rotation, pt.t_rotation = "Crop Rotation", "Rotação de Culturas"
en.t_openfield, pt.t_openfield = "Open Fields", "Campos Abertos"
en.t_nursery, pt.t_nursery = "Tree Nursery", "Viveiro de Mudas"
en.t_prospect, pt.t_prospect = "Prospecting", "Prospecção"
en.d_rotation = "Every farm takes one more farmer."
pt.d_rotation = "Cada fazenda aceita mais um fazendeiro."
en.d_openfield = "Every farm takes one more farmer again (three in all)."
pt.d_openfield = "Cada fazenda aceita mais um fazendeiro de novo (três no total)."
en.d_nursery = "The lumber camp plants saplings sooner and keeps more trees growing around it."
pt.d_nursery = "A serraria planta mudas mais cedo e mantém mais árvores crescendo em volta."
en.d_prospect = "The mining camp opens new seams sooner and keeps more of them around it."
pt.d_prospect = "O acampamento de mina abre veios novos mais cedo e mantém mais deles em volta."
en.farm_mill = "Next to a mill: +%d%% food"
pt.farm_mill = "Perto de um moinho: +%d%% de comida"
en.farm_nomill = "Build it next to a mill for +%d%% food"
pt.farm_nomill = "Construa perto de um moinho para ter +%d%% de comida"
en.farm_hands = "Farmers: %d of %d"
pt.farm_hands = "Fazendeiros: %d de %d"

en.nd_tree, pt.nd_tree = "Trees", "Árvores"
en.nd_stone, pt.nd_stone = "Stone", "Pedra"
en.nd_iron, pt.nd_iron = "Iron Ore", "Minério de Ferro"
en.nd_berries, pt.nd_berries = "Berry Bush", "Arbusto de Frutas"
en.nd_sapling, pt.nd_sapling = "Sapling", "Muda"
en.nd_seam, pt.nd_seam = "New seam", "Novo veio"
en.s_growing, pt.s_growing = "Growing: %s%%", "Crescendo: %s%%"
en.d_nd_tree, pt.d_nd_tree = "Chopped for wood. Forests also block the way and the view.", "Cortadas para madeira. Florestas também bloqueiam o caminho e a visão."
en.d_nd_stone, pt.d_nd_stone = "Mined for stone, needed for walls, towers and the keep.", "Minerada para pedra, usada em muralhas, torres e no castelo."
en.d_nd_iron, pt.d_nd_iron = "Mined for iron, needed for swordsmen, knights and siege.", "Minerado para ferro, usado em espadachins, cavaleiros e cerco."
en.d_nd_berries, pt.d_nd_berries = "Quick food early on. Runs out; farms do not.", "Comida rápida no começo. Acaba; as fazendas não."
en.d_node = "Select peasants and right-click it to gather."
pt.d_node = "Selecione camponeses e clique com o botão direito para coletar."

en.cls_cavalry, pt.cls_cavalry = "vs cavalry", "contra cavalaria"
en.cls_infantry, pt.cls_infantry = "vs infantry", "contra infantaria"
en.cls_archer, pt.cls_archer = "vs archers", "contra arqueiros"
en.cls_siege, pt.cls_siege = "vs siege", "contra cerco"
en.cls_worker, pt.cls_worker = "vs workers", "contra trabalhadores"
en.cls_ship, pt.cls_ship = "vs ships", "contra navios"

local COLS_EN = {"Crimson", "Azure", "Gold", "Green", "Purple", "Orange", "Bone", "Sable",
    "Teal", "Rose", "Sky", "Lime", "Brown", "Wine", "Mint", "Lilac"}
local COLS_PT = {"Carmesim", "Azul", "Dourado", "Verde", "Roxo", "Laranja", "Osso", "Negro",
    "Petróleo", "Rosa", "Celeste", "Lima", "Marrom", "Vinho", "Menta", "Lilás"}
for k, key in ipairs(SK.COLOR_KEYS or {}) do en["col_" .. key], pt["col_" .. key] = COLS_EN[k], COLS_PT[k] end

en.ai_easy, pt.ai_easy = "Easy", "Fácil"
en.ai_normal, pt.ai_normal = "Normal", "Normal"
en.ai_hard, pt.ai_hard = "Hard", "Difícil"
en.ai_brutal, pt.ai_brutal = "Brutal", "Brutal"

---------------------------------------------------------------- notices from the server

en.n_no_perm, pt.n_no_perm = "You are not allowed to do that.", "Você não tem permissão para isso."
en.n_no_field = "No open ground was found on this map. Try another map, or draw your own in the map maker (F3)."
pt.n_no_field = "Nenhum terreno aberto foi encontrado neste mapa. Tente outro mapa ou desenhe o seu no criador (F3)."
-- roll of the realms (Tab) and chat
en.sb_watching, pt.sb_watching = "Watching", "Assistindo"

en.n_cant_cost, pt.n_cant_cost = "Not enough resources.", "Recursos insuficientes."
en.n_cant_place, pt.n_cant_place = "Cannot build there.", "Não dá para construir aí."
en.n_cant_bad, pt.n_cant_bad = "Cannot build that.", "Não dá para construir isso."
en.n_cant_edge, pt.n_cant_edge = "Too close to the edge of the field.", "Perto demais da borda do campo."
en.n_cant_terrain, pt.n_cant_terrain = "The ground there is blocked.", "O terreno aí está bloqueado."
en.n_cant_occupied, pt.n_cant_occupied = "Something is already there.", "Já tem algo aí."
en.n_cant_slope, pt.n_cant_slope = "The ground is too steep.", "O terreno é inclinado demais."
en.n_cant_shore, pt.n_cant_shore = "A harbour must touch the water.", "O porto precisa encostar na água."
en.n_queue_full, pt.n_queue_full = "The queue is full.", "A fila está cheia."
en.n_need_two, pt.n_need_two = "At least two banners must be filled to start.", "Pelo menos duas bandeiras precisam estar ocupadas para começar."
en.n_need_starts, pt.n_need_starts = "A map needs at least two realms.", "Um mapa precisa de pelo menos dois reinos."
en.n_need_name, pt.n_need_name = "Give the map a name.", "Dê um nome ao mapa."
en.n_busy, pt.n_busy = "The server is still reading the ground. Wait a moment.", "O servidor ainda está lendo o terreno. Aguarde um instante."
en.n_bad_scenario, pt.n_bad_scenario = "That map could not be saved.", "Não foi possível salvar esse mapa."
en.n_walk_off, pt.n_walk_off = "Walking the field is turned off on this server.", "Andar pelo campo está desativado neste servidor."
en.n_saved_scenario, pt.n_saved_scenario = "Map \"%s\" saved.", "Mapa \"%s\" salvo."
en.n_saved, pt.n_saved = "Settings saved.", "Configurações salvas."
en.n_resumed, pt.n_resumed = "%s resumed the match.", "%s retomou a partida."
en.n_paused, pt.n_paused = "%s paused the match.", "%s pausou a partida."
en.n_resigned, pt.n_resigned = "%s has resigned.", "%s se rendeu."
en.n_kicked_slot, pt.n_kicked_slot = "The host gave your banner to someone else.", "O anfitrião passou a sua bandeira para outro."
en.n_edit_lobby, pt.n_edit_lobby = "The editor only works between matches.", "O editor só funciona entre partidas."
en.n_detecting, pt.n_detecting = "Looking for open ground on this map...", "Procurando terreno aberto neste mapa..."
en.n_deleted, pt.n_deleted = "Map deleted.", "Mapa apagado."
en.n_ai_took, pt.n_ai_took = "A computer lord takes over for %s.", "Um lorde do computador assume no lugar de %s."

---------------------------------------------------------------- alerts and hints

en.a_base, pt.a_base = "Your buildings are under attack!", "Seus prédios estão sendo atacados!"
en.a_units, pt.a_units = "Your soldiers are under attack!", "Seus soldados estão sendo atacados!"
en.a_built, pt.a_built = "%s finished.", "%s concluído."
en.a_tech, pt.a_tech = "Researched: %s.", "Pesquisado: %s."
en.a_defeat, pt.a_defeat = "%s has fallen.", "%s caiu."
en.h_delete_again, pt.h_delete_again = "Press Delete again to confirm.", "Aperte Delete de novo para confirmar."
en.h_group_set, pt.h_group_set = "Group %s: %s units.", "Grupo %s: %s unidades."

---------------------------------------------------------------- the HUD

en.hud_settings, pt.hud_settings = "Settings", "Configurações"
en.hud_manual, pt.hud_manual = "Manual", "Manual"
en.hud_manual_sub, pt.hud_manual_sub = "How to play", "Como jogar"
en.hud_lobby, pt.hud_lobby = "Match menu", "Menu da partida"
en.hud_walk_btn, pt.hud_walk_btn = "Walk the field on foot", "Andar pelo campo a pé"
en.hud_pop, pt.hud_pop = "Population", "População"
en.hud_pop_tip = "Build houses for room. This match allows at most %s."
pt.hud_pop_tip = "Construa casas para ter espaço. Esta partida permite no máximo %s."
en.hud_peace, pt.hud_peace = "Truce ends in %s", "A trégua acaba em %s"
en.hud_idle, pt.hud_idle = "Idle peasants: %s", "Camponeses parados: %s"
en.hud_keep, pt.hud_keep = "Go to the keep", "Ir ao castelo"
en.hud_alert, pt.hud_alert = "Go to the last alert", "Ir ao último alerta"
en.hud_paused, pt.hud_paused = "Paused", "Pausado"
en.hud_paused_sub, pt.hud_paused_sub = "The host can resume from the match menu (F1).", "O anfitrião pode retomar pelo menu da partida (F1)."
en.hud_defeated, pt.hud_defeated = "Your holding has fallen", "Seu reino caiu"
en.hud_defeated_sub, pt.hud_defeated_sub = "You can keep watching the battle. F1 opens the match menu.", "Você pode continuar assistindo à batalha. F1 abre o menu da partida."

en.c_amove, pt.c_amove = "Attack Move", "Ataque em Movimento"
en.d_amove = "Walk to a point and fight anything met on the way. Also Ctrl + right click."
pt.d_amove = "Anda até um ponto e luta com tudo que encontrar no caminho. Também Ctrl + botão direito."
en.c_stop, pt.c_stop = "Stop", "Parar"
en.d_stop, pt.d_stop = "Drop all orders.", "Cancela todas as ordens."
en.c_unload, pt.c_unload = "Unload", "Desembarcar"
en.d_unload = "Puts everyone aboard ashore at the nearest firm ground, or lets the soldiers out of a wooden horse."
pt.d_unload = "Desce todos que estão a bordo na terra firme mais próxima, ou solta os soldados do cavalo de madeira."
en.c_f_line, pt.c_f_line = "Line formation", "Formação em linha"
en.d_f_line = "A wide front: spears and swords ahead, horsemen on the wings, archers and engines behind. The column keeps the pace of its slowest."
pt.d_f_line = "Frente larga: lanças e espadas na frente, cavalaria nas alas, arqueiros e máquinas atrás. A coluna anda no ritmo do mais lento."
en.c_f_box, pt.c_f_box = "Square formation", "Formação em bloco"
en.d_f_box = "A tight square that holds together in narrow passes and around gates."
pt.d_f_box = "Um quadrado fechado que se mantém unido em passagens estreitas e perto de portões."
en.c_f_loose, pt.c_f_loose = "Loose formation", "Formação aberta"
en.d_f_loose = "Wide gaps between every man. Slower to fight, but catapult stones hit far fewer."
pt.d_f_loose = "Espaço largo entre cada um. Luta pior em bloco, mas as pedras das catapultas acertam bem menos gente."
en.c_eco, pt.c_eco = "Build: Economy", "Construir: Economia"
en.d_eco, pt.d_eco = "Keep, houses, camps, fields, fishing, market, roads, bridges, palisade and gate.", "Castelo, casas, acampamentos, campos, pesca, mercado, estradas, pontes, paliçada e portão."
en.c_mil, pt.c_mil = "Build: Military", "Construir: Militar"
en.d_mil, pt.d_mil = "Barracks, range, stable, workshop, smithy, towers and stone walls.", "Quartel, campo de tiro, estábulo, oficina, ferraria, torres e muralhas de pedra."
en.c_repair, pt.c_repair = "Build and repair", "Construir e consertar"
en.d_repair = "Right-click one of your unfinished or damaged buildings to work on it. Repairs cost nothing."
pt.d_repair = "Clique com o botão direito num prédio seu inacabado ou danificado para trabalhar nele. Consertar não custa nada."
en.c_back, pt.c_back = "Back", "Voltar"
en.c_delete, pt.c_delete = "Dismiss", "Dispensar"
en.d_delete_units, pt.d_delete_units = "Send the selected units away for good.", "Dispensa as unidades selecionadas para sempre."
en.c_demolish, pt.c_demolish = "Demolish", "Demolir"
en.d_demolish, pt.d_demolish = "Tear the building down. Nothing is refunded.", "Derruba o prédio. Nada é devolvido."
en.c_cancel_build, pt.c_cancel_build = "Cancel construction", "Cancelar obra"
en.d_cancel_build, pt.d_cancel_build = "Abandon the construction. Nothing is refunded.", "Abandona a obra. Nada é devolvido."
en.c_rally, pt.c_rally = "Rally Point", "Ponto de Encontro"
en.d_rally = "Where new units go. Right-click with the building selected also sets it; on a resource, peasants start gathering."
pt.d_rally = "Para onde as novas unidades vão. Clicar com o botão direito com o prédio selecionado também define; num recurso, os camponeses já começam a coletar."
en.c_gate_auto, pt.c_gate_auto = "Automatic", "Automático"
en.d_gate_auto, pt.d_gate_auto = "Opens for your side and allies, closes for enemies.", "Abre para o seu lado e aliados, fecha para inimigos."
en.c_gate_open, pt.c_gate_open = "Held open", "Sempre aberto"
en.d_gate_open, pt.d_gate_open = "Stays open for everyone, enemies too.", "Fica aberto para todos, inimigos também."
en.c_gate_locked, pt.c_gate_locked = "Locked", "Trancado"
en.d_gate_locked, pt.d_gate_locked = "Stays shut, even for your own people.", "Fica fechado, até para o seu povo."

en.s_hotkey, pt.s_hotkey = "Key: %s", "Tecla: %s"
en.s_pop_add, pt.s_pop_add = "+%s population", "+%s de população"
en.s_pop_full, pt.s_pop_full = "No room: build more houses.", "Sem espaço: construa mais casas."
en.s_train_stats, pt.s_train_stats = "Health %s · Attack %s · Armour %s/%s · %ss", "Vida %s · Ataque %s · Armadura %s/%s · %ss"
en.s_train_keys, pt.s_train_keys = "Shift: 5 at once · Right click: cancel one", "Shift: 5 de uma vez · Botão direito: cancela um"
en.s_researched, pt.s_researched = "Already researched.", "Já pesquisado."
en.s_researching, pt.s_researching = "Being researched.", "Em pesquisa."
en.s_req, pt.s_req = "Requires %s.", "Requer %s."
en.s_carrying, pt.s_carrying = "carrying", "carregando"
en.s_carrying_d = "Carrying %d %s. Send him to a storehouse, or back to work, and it is delivered."
pt.s_carrying_d = "Carregando %d de %s. Mande para um depósito, ou de volta ao trabalho, que ele entrega."
en.s_aboard, pt.s_aboard = "%d / %d aboard", "%d / %d a bordo"
en.s_bonus, pt.s_bonus = "Bonus:", "Bônus:"
en.s_idle, pt.s_idle = "Waiting for orders", "Esperando ordens"
en.s_moving, pt.s_moving = "On the move", "Em movimento"
en.s_fighting, pt.s_fighting = "Fighting", "Lutando"
en.s_working, pt.s_working = "Working", "Trabalhando"
en.s_building, pt.s_building = "Under construction: %s%%", "Em construção: %s%%"
en.s_accepts, pt.s_accepts = "Takes %s", "Recebe %s"
en.s_shoots, pt.s_shoots = "Shoots %s damage, %s cells", "Atira %s de dano, %s casas"
en.s_gate_mode, pt.s_gate_mode = "Gate: %s", "Portão: %s"
en.s_farm, pt.s_farm = "One farmer at a time", "Um fazendeiro por vez"
en.s_cancel_refund, pt.s_cancel_refund = "Click to cancel and get the cost back.", "Clique para cancelar e receber o custo de volta."
en.s_multi_tip, pt.s_multi_tip = "Click: only this one · Shift: remove · Ctrl: all of this kind", "Clique: só este · Shift: remover · Ctrl: todos deste tipo"
en.s_amount, pt.s_amount = "%s %s left", "Restam %s de %s"

en.p_place, pt.p_place = "Left click: build · R: turn · Shift: keep building · Right click: cancel", "Botão esquerdo: construir · R: girar · Shift: continuar · Botão direito: cancelar"
en.pl_ok, pt.pl_ok = "You can build here", "Pode construir aqui"
en.pl_cost, pt.pl_cost = "Not enough materials", "Faltam materiais"
en.pl_tree, pt.pl_tree = "A tree is in the way", "Tem uma árvore no caminho"
en.pl_rock, pt.pl_rock = "Rocks are in the way", "Tem pedras no caminho"
en.pl_bush, pt.pl_bush = "A bush is in the way", "Tem um arbusto no caminho"
en.pl_building, pt.pl_building = "Another building is in the way", "Tem outra construção no caminho"
en.pl_chest, pt.pl_chest = "A chest is in the way", "Tem um baú no caminho"
en.pl_water, pt.pl_water = "Not on water", "Não dá na água"
en.pl_mountain, pt.pl_mountain = "Not on a mountain", "Não dá na montanha"
en.pl_terrain, pt.pl_terrain = "The ground does not allow it here", "O terreno não permite aqui"
en.pl_ceiling, pt.pl_ceiling = "The ceiling is too low", "O teto é baixo demais"
en.pl_slope, pt.pl_slope = "The ground is too steep", "O terreno é inclinado demais"
en.pl_shore, pt.pl_shore = "It must touch the water", "Precisa encostar na água"
en.pl_edge, pt.pl_edge = "Outside the field", "Fora do campo"
en.p_wall_start, pt.p_wall_start = "Click where the wall starts", "Clique onde a muralha começa"
en.p_wall_end, pt.p_wall_end = "Click where the wall ends · Right click: start over", "Clique onde a muralha termina · Botão direito: recomeçar"
en.p_amove, pt.p_amove = "Left click a point on the field or the map", "Clique num ponto do campo ou do mapa"
en.p_rally, pt.p_rally = "Left click where new units should gather", "Clique onde as novas unidades devem se reunir"

---------------------------------------------------------------- lobby and match menu

en.l_title, pt.l_title = "The War Table", "A Mesa de Guerra"
en.l_rules, pt.l_rules = "Rules", "Regras"
en.l_sc_players, pt.l_sc_players = "%s realms", "%s reinos"
en.l_sc_nodesc, pt.l_sc_nodesc = "No description.", "Sem descrição."
en.l_sc_by, pt.l_sc_by = "By %s · %sx%s cells", "Por %s · %sx%s casas"
en.l_you, pt.l_you = "You", "Você"
en.l_human, pt.l_human = "Player", "Jogador"
en.l_ai, pt.l_ai = "Computer (%s)", "Computador (%s)"
en.l_open, pt.l_open = "Open", "Livre"
en.l_closed, pt.l_closed = "Closed", "Fechada"
en.l_join, pt.l_join = "Join", "Entrar"
en.l_leave, pt.l_leave = "Leave", "Sair"
en.l_kick, pt.l_kick = "Remove", "Remover"
en.l_kind_open, pt.l_kind_open = "Open", "Livre"
en.l_kind_closed, pt.l_kind_closed = "Closed", "Fechada"
en.l_team_none, pt.l_team_none = "No team", "Sem time"
en.l_team_n, pt.l_team_n = "Team %s", "Time %s"
en.l_start, pt.l_start = "Start the match", "Começar a partida"
en.l_fillai, pt.l_fillai = "Fill with computers", "Completar com IA"
en.l_manual, pt.l_manual = "Manual", "Manual"
en.l_not_host, pt.l_not_host = "Only the host can change the rules.", "Só o anfitrião pode mudar as regras."
en.l_hint, pt.l_hint = "Stockade · %s of %s banners taken · F1 opens the war table", "Stockade · %s de %s bandeiras ocupadas · F1 abre a mesa de guerra"

en.set_startRes, pt.set_startRes = "Starting resources", "Recursos iniciais"
en.set_res_low, pt.set_res_low = "Scarce", "Escassos"
en.set_res_standard, pt.set_res_standard = "Standard", "Padrão"
en.set_res_high, pt.set_res_high = "Plenty", "Fartos"
en.set_popCap, pt.set_popCap = "Population limit", "Limite de população"
en.set_victory, pt.set_victory = "Victory", "Vitória"
en.set_vic_conquest, pt.set_vic_conquest = "Conquest", "Conquista"
en.set_vic_keep, pt.set_vic_keep = "Fall of the keep", "Queda do castelo"
en.set_vic_conquest_desc = "Conquest: a side is out when it has no units left and no finished building that can train them."
pt.set_vic_conquest_desc = "Conquista: um lado está fora quando não sobra nenhuma unidade nem prédio pronto que possa treinar."
en.set_vic_keep_desc = "Fall of the keep: a side is out the moment its keep is destroyed."
pt.set_vic_keep_desc = "Queda do castelo: um lado está fora assim que o castelo dele é destruído."
en.set_speed, pt.set_speed = "Game speed", "Velocidade"
en.set_speed_1, pt.set_speed_1 = "Normal", "Normal"
en.set_speed_15, pt.set_speed_15 = "Fast", "Rápida"
en.set_speed_2, pt.set_speed_2 = "Very fast", "Muito rápida"
en.set_peace, pt.set_peace = "Truce", "Trégua"
en.set_voice, pt.set_voice = "Voice", "Voz"
en.set_voice_all, pt.set_voice_all = "Everyone", "Todo mundo"
en.set_voice_allies, pt.set_voice_allies = "Allies only", "Só aliados"
en.set_peace_none, pt.set_peace_none = "None", "Nenhuma"
en.set_minutes, pt.set_minutes = "%s min", "%s min"
en.set_fog, pt.set_fog = "Fog of war", "Névoa de guerra"
en.set_refog, pt.set_refog = "Fog closes again behind the troops", "A névoa volta depois que as tropas saem"
en.set_reveal, pt.set_reveal = "Reveal the whole field", "Revelar o campo todo"
en.set_chests, pt.set_chests = "Chests on the field", "Baús pelo campo"
en.nd_chest, pt.nd_chest = "Old chest", "Baú antigo"
en.p_wall_link, pt.p_wall_link = "Joins a tower: it will be manned", "Liga numa torre: vai ser guarnecida"
en.s_wall_linked, pt.s_wall_linked = "Manned from a tower: takes 25% less damage", "Guarnecido por uma torre: leva 25% menos dano"
en.s_wall_alone, pt.s_wall_alone = "Join it to a tower to man it", "Ligue a uma torre para guarnecer"
en.s_tower_manned, pt.s_tower_manned = "Walls joined: archers on the wall-walk (+1.5 range)", "Muralhas ligadas: arqueiros no adarve (+1,5 de alcance)"
en.s_tower_alone, pt.s_tower_alone = "Run walls into it to man them", "Ligue muralhas nela para guarnecer"
en.p_chest = "Right-click with units on foot to pry it open. The first realm to open it keeps what is inside."
pt.p_chest = "Clique direito com unidades a pé para arrombar. O primeiro reino a abrir fica com o que tem dentro."
en.a_chest, pt.a_chest = "Chest opened: %s", "Baú aberto: %s"

en.m_title, pt.m_title = "Match", "Partida"
en.m_fallen, pt.m_fallen = "Fallen", "Caído"
en.m_time, pt.m_time = "Time: %s", "Tempo: %s"
en.m_back, pt.m_back = "Back to the field", "Voltar ao campo"
en.m_resign, pt.m_resign = "Resign", "Render-se"
en.m_pause, pt.m_pause = "Pause", "Pausar"
en.m_resume, pt.m_resume = "Resume", "Retomar"
en.m_stop, pt.m_stop = "End the match", "Encerrar partida"
en.m_walk, pt.m_walk = "Walk the field", "Andar pelo campo"
en.m_command, pt.m_command = "View from above", "Visão de cima"

---------------------------------------------------------------- results

en.r_victory, pt.r_victory = "Victory", "Vitória"
en.r_defeat, pt.r_defeat = "Defeat", "Derrota"
en.r_draw, pt.r_draw = "Nobody stands", "Ninguém restou"
en.kb_lord, pt.kb_lord = "Lord %s", "Lorde %s"
en.kb_you, pt.kb_you = "Your realm", "Seu reino"
en.kb_ally, pt.kb_ally = "Ally", "Aliado"
en.kb_enemy, pt.kb_enemy = "Enemy", "Inimigo"
en.kb_ai, pt.kb_ai = "Computer, %s", "Computador, %s"
en.kb_team, pt.kb_team = "Team %s", "Time %s"
en.r_won, pt.r_won = "%s won", "%s venceu"
en.r_sub, pt.r_sub = "%s · %s", "%s · %s"
en.r_stopped, pt.r_stopped = "The host ended the match.", "O anfitrião encerrou a partida."
en.r_back, pt.r_back = "Back to the war table", "Voltar à mesa de guerra"
en.r_close, pt.r_close = "Close", "Fechar"
en.r_timeline, pt.r_timeline = "Over time", "Ao longo da partida"
en.r_g_score, pt.r_g_score = "Score", "Pontos"
en.r_g_army, pt.r_g_army = "Army", "Exército"
en.r_g_pop, pt.r_g_pop = "Population", "População"
en.r_short, pt.r_short = "The match was too short to draw.", "A partida foi curta demais para o gráfico."
en.r_fell, pt.r_fell = "fell at %s", "caiu aos %s"
en.r_col_score, pt.r_col_score = "Score", "Pontos"
en.r_col_gathered, pt.r_col_gathered = "Gathered", "Coletado"
en.r_col_trained, pt.r_col_trained = "Trained", "Treinados"
en.r_col_kills, pt.r_col_kills = "Kills", "Abates"
en.r_col_lost, pt.r_col_lost = "Lost", "Perdidos"
en.r_col_built, pt.r_col_built = "Built", "Construídos"
en.r_col_razed, pt.r_col_razed = "Razed", "Destruídos"
en.r_col_techs, pt.r_col_techs = "Techs", "Pesquisas"

---------------------------------------------------------------- settings

en.cfg_title, pt.cfg_title = "Settings", "Configurações"
en.cfg_personal, pt.cfg_personal = "Your preferences", "Suas preferências"
en.cfg_edgescroll, pt.cfg_edgescroll = "Move the camera at the screen edges", "Mover a câmera nas bordas da tela"
en.cfg_invertdrag, pt.cfg_invertdrag = "Invert middle mouse dragging", "Inverter o arraste com o botão do meio"
en.cfg_blood, pt.cfg_blood = "A little blood when somebody is wounded", "Um pouco de sangue quando alguém se fere"
en.cfg_camspeed, pt.cfg_camspeed = "Camera speed", "Velocidade da câmera"
en.cfg_volume, pt.cfg_volume = "Volume", "Volume"
en.cfg_language, pt.cfg_language = "Language", "Idioma"
en.cfg_lang_auto, pt.cfg_lang_auto = "Same as the game", "Igual ao jogo"
en.cfg_personal_note, pt.cfg_personal_note = "These are saved on your computer only.", "Isto fica salvo só no seu computador."
en.cfg_server, pt.cfg_server = "Permissions", "Permissões"
en.cfg_perm_system, pt.cfg_perm_system = "Permissions decided by: %s", "Permissões decididas por: %s"
en.cfg_perm_admin = "Your admin mod has the final word. The ranks below are the defaults it starts with; change them in the admin mod for specific groups."
pt.cfg_perm_admin = "O seu admin mod tem a palavra final. Os cargos abaixo são o padrão inicial; mude para grupos específicos no próprio admin mod."
en.cfg_perm_names, pt.cfg_perm_names = "Permission names: %s", "Nomes das permissões: %s"
en.perm_host, pt.perm_host = "Host matches", "Comandar o lobby"
en.perm_edit, pt.perm_edit = "Make maps", "Criar mapas"
en.perm_settings, pt.perm_settings = "Change server settings", "Mudar as configurações do servidor"
en.rank_user, pt.rank_user = "Everyone", "Todos"
en.rank_admin, pt.rank_admin = "Admins", "Admins"
en.rank_superadmin, pt.rank_superadmin = "Superadmins", "Superadmins"
en.cfg_rules, pt.cfg_rules = "Rules", "Regras"
en.cfg_aiTakeover, pt.cfg_aiTakeover = "A computer takes over for players who leave", "O computador assume no lugar de quem sair"
en.cfg_aiTakeover_desc = "Otherwise the holding of a player who disconnects stands still."
pt.cfg_aiTakeover_desc = "Senão, o reino de quem desconectar fica parado."
en.cfg_walkMode, pt.cfg_walkMode = "Players may walk the field (F2)", "Jogadores podem andar pelo campo (F2)"
en.cfg_walkMode_desc = "Walk among your own army in first person while the match goes on."
pt.cfg_walkMode_desc = "Ande em primeira pessoa no meio do seu exército enquanto a partida segue."
en.cfg_tags, pt.cfg_tags = "Name over each player's head", "Nome acima da cabeça dos jogadores"
en.cfg_tags_auto, pt.cfg_tags_auto = "Automatic", "Automático"
en.cfg_tags_on, pt.cfg_tags_on = "Always on", "Sempre ligado"
en.cfg_tags_off, pt.cfg_tags_off = "Off", "Desligado"
en.cfg_tags_found = "Another addon already shows them here (%s), so on automatic Stockade keeps its own hidden."
pt.cfg_tags_found = "Outro addon já mostra isso aqui (%s), então no automático o Stockade esconde o dele."
en.cfg_tags_none = "No other addon shows them here, so on automatic Stockade uses its own."
pt.cfg_tags_none = "Nenhum outro addon mostra isso aqui, então no automático o Stockade usa o dele."
en.cfg_maxField, pt.cfg_maxField = "Largest field", "Maior campo"
en.cfg_fieldMode, pt.cfg_fieldMode = "Battlefield", "Campo de batalha"
en.cfg_fm_whole, pt.cfg_fm_whole = "The whole map", "O mapa inteiro"
en.cfg_fm_open, pt.cfg_fm_open = "Biggest open area", "Maior área aberta"
en.cfg_maxField_desc = "Bigger fields mean longer marches and more work for the server. The largest ones are for big maps and many realms."
pt.cfg_maxField_desc = "Campos maiores significam marchas mais longas e mais trabalho para o servidor. Os maiores são para mapas grandes e muitos reinos."
en.cfg_autoReturn, pt.cfg_autoReturn = "Results screen time", "Tempo da tela de resultados"
en.cfg_cells, pt.cfg_cells = "%s cells", "%s casas"
en.cfg_seconds, pt.cfg_seconds = "%s s", "%s s"
en.cfg_field, pt.cfg_field = "The land", "Terreno"
en.cfg_field_desc = "The server remembers the open ground it found on this map. Forget it after moving props or changing the map."
pt.cfg_field_desc = "O servidor lembra do terreno aberto que achou neste mapa. Esqueça depois de mexer em objetos ou mudar o mapa."
en.cfg_forget, pt.cfg_forget = "Forget this map's field", "Esquecer o campo deste mapa"
en.cfg_forget_done, pt.cfg_forget_done = "Will be forgotten on save", "Será esquecido ao salvar"
en.cfg_save, pt.cfg_save = "Save", "Salvar"
en.cfg_cancel, pt.cfg_cancel = "Cancel", "Cancelar"

---------------------------------------------------------------- editor

en.e_tools, pt.e_tools = "Tools", "Ferramentas"
en.e_brush, pt.e_brush = "Size", "Tamanho"
en.e_density, pt.e_density = "Amount", "Quantidade"
en.e_dens_low, pt.e_dens_low = "Sparse", "Pouca"
en.e_dens_normal, pt.e_dens_normal = "Normal", "Normal"
en.e_dens_high, pt.e_dens_high = "Rich", "Muita"
en.e_dens_max, pt.e_dens_max = "Wild", "Selvagem"
en.e_sampling, pt.e_sampling = "Reading the ground...", "Lendo o terreno..."
en.e_loading, pt.e_loading = "Loading...", "Carregando..."
en.e_name_hint, pt.e_name_hint = "The Twin Rivers", "Os Dois Rios"
en.e_desc_hint, pt.e_desc_hint = "What makes this field worth fighting over?", "O que faz este campo valer a briga?"
en.e_save_where, pt.e_save_where = "Saved on the server for %s.", "Salvo no servidor para %s."
en.e_builtin, pt.e_builtin = "built-in", "embutido"
en.e_open, pt.e_open = "Open", "Abrir"

---------------------------------------------------------------- keys

en.k_space, pt.k_space = "Space", "Espaço"
en.k_drag, pt.k_drag = "Drag", "Arrastar"
en.k_double, pt.k_double = "Double click", "Clique duplo"
en.k_arrows, pt.k_arrows = "Arrows", "Setas"
en.k_wheel, pt.k_wheel = "Mouse wheel", "Rodinha"
en.k_mmb, pt.k_mmb = "Middle button", "Botão do meio"
en.k_select, pt.k_select = "Select a unit or building", "Seleciona uma unidade ou prédio"
en.k_box, pt.k_box = "Select everything in a box (soldiers first; hold Alt for workers too)", "Seleciona tudo numa caixa (soldados primeiro; segure Alt para incluir trabalhadores)"
en.k_add, pt.k_add = "Add to or remove from the selection", "Adiciona ou remove da seleção"
en.k_same, pt.k_same = "Select all of that kind on screen", "Seleciona todos daquele tipo na tela"
en.k_order, pt.k_order = "Move, attack, gather, build, repair: whatever fits", "Mover, atacar, coletar, construir, consertar: o que fizer sentido"
en.k_queue, pt.k_queue = "Queue the order after the current ones", "Coloca a ordem na fila depois das atuais"
en.k_amove, pt.k_amove = "Attack move", "Ataque em movimento"
en.k_stop, pt.k_stop = "Stop", "Parar"
en.k_menus, pt.k_menus = "Economy / military buildings (with peasants selected)", "Prédios de economia / militares (com camponeses selecionados)"
en.k_forms, pt.k_forms = "Formation: line / square / loose (with soldiers selected)", "Formação: linha / bloco / aberta (com soldados selecionados)"
en.k_unload, pt.k_unload = "Unload a transport at the nearest shore, or let everyone out of a wooden horse", "Desembarcar o transporte na margem mais próxima, ou soltar quem está no cavalo de madeira"
en.k_rotate, pt.k_rotate = "Turn the building being placed", "Gira o prédio sendo colocado"
en.k_group_set, pt.k_group_set = "Save the selection as a group", "Salva a seleção como grupo"
en.k_group, pt.k_group = "Select a group (twice: look at it)", "Seleciona um grupo (duas vezes: olha para ele)"
en.k_idle, pt.k_idle = "Next idle peasant", "Próximo camponês parado"
en.k_home, pt.k_home = "Go to your keep", "Vai até o seu castelo"
en.k_alert, pt.k_alert = "Go to the last alert", "Vai até o último alerta"
en.k_delete, pt.k_delete = "Dismiss units / demolish (press twice)", "Dispensa unidades / demolir (aperte duas vezes)"
en.k_pan, pt.k_pan = "Move the camera", "Move a câmera"
en.k_turn, pt.k_turn = "Turn the camera", "Gira a câmera"
en.k_zoom, pt.k_zoom = "Zoom", "Zoom"
en.k_dragcam, pt.k_dragcam = "Drag the camera", "Arrasta a câmera"
en.k_esc, pt.k_esc = "Cancel what you are doing, then clear the selection", "Cancela o que está fazendo, depois limpa a seleção"
en.k_f1, pt.k_f1 = "War table / match menu", "Mesa de guerra / menu da partida"
en.k_f2, pt.k_f2 = "Walk the field / back to command", "Andar pelo campo / voltar ao comando"
en.k_f4, pt.k_f4 = "Settings", "Configurações"
en.k_f7, pt.k_f7 = "Hide the interface (for screenshots)", "Esconder a interface (para prints)"

---------------------------------------------------------------- manual

en.man_title, pt.man_title = "The Commander's Book", "O Livro do Comandante"
en.man_start, pt.man_start = "First steps", "Primeiros passos"
en.man_economy, pt.man_economy = "Economy", "Economia"
en.man_buildings, pt.man_buildings = "Buildings", "Prédios"
en.man_army, pt.man_army = "Army", "Exército"
en.man_techs, pt.man_techs = "Technologies", "Tecnologias"
en.man_walls, pt.man_walls = "Walls and gates", "Muralhas e portões"
en.man_keys, pt.man_keys = "Controls", "Controles"
en.man_modes, pt.man_modes = "Matches and AI", "Partidas e IA"
en.man_editor, pt.man_editor = "Map maker", "Criador de mapas"
en.man_server, pt.man_server = "For owners", "Para donos"

en.man_start_body = [[Stockade is played on the map you are on. When a match starts the server reads the whole map, its walls, slopes, water and halls at ground level, raises mountains over it and places every realm far from the others. Every unit walks around what is really there, and nobody shoots at what they cannot see.

- You begin with a keep and a few peasants. Select peasants with the left mouse button and right-click trees, stone, iron, gold or berries to gather.
- Press B with peasants selected for economy buildings, V for military ones. Click to place, R turns it; walls take two clicks.
- Place several buildings in a row and the same peasants raise them one after another. What waits its turn is shown as a ghost.
- Build houses before the population fills up (a finished house can grow two more floors), camps near the resources, then barracks.
- Right-click an enemy to attack. Use Z (attack move) to march an army that fights on its way.
- Your holding falls when it has no units and no building left that can train them, or when the keep falls, depending on the rules.]]
pt.man_start_body = [[Stockade é jogado no mapa em que você está. Quando a partida começa, o servidor lê o mapa inteiro, com paredes, ladeiras, água e interiores no nível do chão, ergue montanhas nele e coloca cada reino longe dos outros. Cada unidade contorna o que existe de verdade, e ninguém atira no que não consegue ver.

- Você começa com um castelo e alguns camponeses. Selecione camponeses com o botão esquerdo e clique com o direito em árvores, pedra, ferro, ouro ou frutas para coletar.
- Aperte B com camponeses selecionados para prédios de economia e V para os militares. Clique para colocar, R gira; muralhas levam dois cliques.
- Coloque vários prédios em sequência e os mesmos camponeses erguem um depois do outro. O que está esperando a vez aparece como um fantasma.
- Construa casas antes da população lotar (uma casa pronta pode ganhar mais dois andares), acampamentos perto dos recursos e depois o quartel.
- Clique com o botão direito num inimigo para atacar. Use Z (ataque em movimento) para marchar com um exército que luta pelo caminho.
- O seu reino cai quando não sobra nenhuma unidade nem prédio que possa treinar, ou quando o castelo cai, conforme as regras.]]

en.man_economy_body = [[Peasants carry what they gather to the nearest building that takes it. Short walks mean a richer holding, so put camps right next to the resources.

- Wood comes from trees, stone and iron from rocks, food from berry bushes, farms and the water.
- Gold is rare. A seam or two lie near every realm and the rich ones far away. It pays for the best technologies and for everything at the market.
- Berries are quick but run out. A farm never runs out and is worked by one peasant at a time, or up to three with the mill's technologies.
- A fishing hut on the shore feeds you like a farm, with room for three. A chicken coop beside a field lays eggs by itself, one coop to a field.
- A lumber camp plants saplings around it that grow into trees, and a mining camp opens new seams of stone and iron. Workers with nothing left wait there for the next one.
- Idle peasants are shown beside the minimap; press . to jump to the next one.
- Technologies at the keep, camps and mill make every trip worth more.]]
pt.man_economy_body = [[Os camponeses levam o que coletam ao prédio mais próximo que aceite aquilo. Caminhos curtos significam um reino mais rico, então coloque os acampamentos colados nos recursos.

- Madeira vem das árvores, pedra e ferro das rochas, comida dos arbustos de frutas, das fazendas e da água.
- Ouro é raro. Perto de cada reino tem um veio ou dois, e os maiores ficam longe. Ele paga as melhores tecnologias e tudo o que se compra no mercado.
- As frutas são rápidas, mas acabam. A fazenda nunca acaba e é trabalhada por um camponês por vez, ou até três com as tecnologias do moinho.
- A cabana de pesca na margem alimenta como uma fazenda, com lugar para três. O galinheiro ao lado de um campo dá ovos sozinho, um galinheiro para cada campo.
- A casa de lenhador planta mudas em volta que crescem até virar árvores, e a mina abre novos veios de pedra e ferro. Quem fica sem trabalho espera ali pelo próximo.
- Os camponeses parados aparecem ao lado do minimapa; aperte . para ir ao próximo.
- As tecnologias do castelo, dos acampamentos e do moinho fazem cada viagem render mais.]]

en.man_buildings_body = [[Buildings are raised by peasants: the more peasants on one building, the faster it goes up. A building under construction shows scaffolding and rises from the ground. Damaged buildings smoke and burn; peasants repair them for free.]]
pt.man_buildings_body = [[Os prédios são erguidos pelos camponeses: quanto mais camponeses num prédio, mais rápido ele sobe. Um prédio em obra mostra andaimes e cresce do chão. Prédios danificados soltam fumaça e pegam fogo; os camponeses consertam de graça.]]

en.man_army_body = [[Every soldier has a counter. Spearmen beat knights, knights run down archers and siege, swordsmen beat other infantry, archers wear down slow infantry from behind the line. Rams break gates and walls; catapults hit from far away but are helpless up close.

Armour has two numbers: against blows and against arrows. Arrows fly in an arc: they pass over low ridges, but a high mountain, a wall of the map or a cliff in the way means the archer has to move first. Towers shoot from higher up, so they clear more. Units on high ground see farther.

Formations (C, F, G): an army marches in line, square or loose order and faces where it was sent. Spears and swords take the front, horsemen the wings, archers and engines the back, and the column keeps the pace of its slowest so nobody arrives alone. Loose order suffers far less from catapult stones.

Mountains: nobody walks or builds on them. The passes between them are where wars are decided.

Steep ground: slopes and low ledges can be climbed on foot, slowly. Horses and siege engines go around. No realm starts on ground its people cannot leave.

Fog: the land, the woods and the mountains are always in sight; enemy troops, their buildings and the chests only once your side has been there. Ground you have explored stays open, unless the rules say the fog closes again.

Shields: the Shield Drill at the barracks teaches spearmen and swordsmen to catch blows and arrows from the front. Stones and rams go through.

Chests: old chests lie about the field and more turn up during the match. Once found, they stay on the minimap as gold diamonds. Right-click one with any unit on foot; whoever pries it open first takes the materials inside for their realm.

Water: build a Harbour on firm ground at the shore. A Transport Cog carries fourteen people, or twenty-two with Deeper Holds: select them and right-click the ship to board, then right-click land to put them ashore (or press U). War Galleys guard the water and shoot along the coast, and Ship Cannons turn them against walls too.

The wooden horse: up to ten foot soldiers hide inside. Right-click it with them, then send it to the enemy. Nobody shoots at it on their own, and the guards open any gate that is not barred. Press U behind the walls and out they come. If somebody breaks it open first, only half of them get out.]]
pt.man_army_body = [[Todo soldado tem um contra. Lanceiros vencem cavaleiros, cavaleiros atropelam arqueiros e cerco, espadachins vencem outra infantaria, arqueiros desgastam a infantaria lenta de trás da linha. Aríetes quebram portões e muralhas; catapultas acertam de longe, mas ficam indefesas de perto.

A armadura tem dois números: contra golpes e contra flechas. As flechas voam em arco: passam por cima de morros baixos, mas uma montanha alta, uma parede do mapa ou um paredão no caminho obriga o arqueiro a se mexer primeiro. As torres atiram do alto, então passam por cima de mais coisa. Unidades no alto enxergam mais longe.

Formações (C, F, G): o exército marcha em linha, em bloco ou aberto e fica virado para onde foi mandado. Lanças e espadas vão na frente, a cavalaria nas alas, arqueiros e máquinas atrás, e a coluna anda no ritmo do mais lento para ninguém chegar sozinho. A formação aberta sofre bem menos com as pedras das catapultas.

Montanhas: ninguém anda nem constrói nelas. É nas passagens entre elas que as guerras se decidem.

Terreno íngreme: ladeiras e degraus baixos podem ser escalados a pé, devagar. Cavalos e máquinas de cerco dão a volta. Nenhum reino começa num lugar de onde o seu povo não consiga sair.

Névoa: o terreno, as florestas e as montanhas estão sempre à vista; tropas inimigas, construções delas e baús, só onde o seu lado já passou. O que você explorou continua aberto, a não ser que as regras digam que a névoa volta.

Escudos: o Treino de Escudo, no quartel, ensina lanceiros e espadachins a aparar golpes e flechas que vêm de frente. Pedras e aríetes passam.

Baús: baús antigos ficam espalhados pelo campo e outros aparecem durante a partida. Depois de achados, ficam no minimapa como losangos dourados. Clique com o botão direito num deles com qualquer unidade a pé; quem arrombar primeiro leva os materiais de dentro para o seu reino.

Água: construa um Porto em terra firme na beira da água. O Navio de Transporte leva catorze pessoas, ou vinte e duas com os Porões Fundos: selecione-as e clique com o botão direito no navio para embarcar, depois clique em terra para desembarcar (ou aperte U). As Galés de Guerra protegem a água e atiram ao longo da costa, e os Canhões de Navio fazem elas acertarem muralhas também.

O cavalo de madeira: até dez soldados a pé se escondem dentro. Clique com o botão direito nele com os soldados e mande o cavalo até o inimigo. Ninguém atira nele por conta própria, e os guardas abrem qualquer portão que não esteja trancado. Aperte U atrás das muralhas e eles saem. Se alguém quebrar o cavalo antes, só metade consegue sair.]]

en.man_techs_body = [[Technologies are researched in buildings, one at a time per building, and last for the whole match. Some need an earlier one first.]]
pt.man_techs_body = [[As tecnologias são pesquisadas nos prédios, uma por vez em cada prédio, e valem a partida inteira. Algumas precisam de outra antes.]]

en.man_walls_body = [[Click where a wall starts and where it ends; your peasants build the whole line. Gates and towers can be placed straight on top of your own finished wall.

- Gates open by themselves for you and your allies and stay shut for enemies. Select a gate to hold it open or lock it.
- Towers shoot at anything they can see. Arrow slits at the smithy make them hit harder.
- Archers and musketeers can climb a finished stone wall, one to a piece: select them and right-click the wall. Up there they shoot almost two cells farther and take a little over half of each blow. Any other order brings them down.
- Run a wall or a gate into a finished tower and the tower mans it: every piece up to twelve steps along the line takes a quarter less damage and flies your pennant, and a tower with walls joined shoots 1.5 cells farther. While you drag a wall, the towers it will join light up.
- The computer lords build walls too, more of them the harder they are. Bring rams.]]
pt.man_walls_body = [[Clique onde a muralha começa e onde ela termina; os seus camponeses constroem a linha inteira. Portões e torres podem ser colocados direto em cima da sua muralha pronta.

- Os portões abrem sozinhos para você e seus aliados e ficam fechados para os inimigos. Selecione um portão para deixar aberto ou trancar.
- As torres atiram em tudo que conseguem ver. As seteiras da ferraria fazem elas acertarem mais forte.
- Arqueiros e mosqueteiros sobem na muralha de pedra pronta, um em cada parte: selecione eles e clique com o botão direito na muralha. Lá em cima atiram quase duas casas mais longe e levam pouco mais da metade de cada golpe. Qualquer outra ordem faz eles descerem.
- Ligue uma muralha ou um portão numa torre pronta e a torre guarnece: cada trecho até doze passos ao longo da linha leva um quarto a menos de dano e ganha a sua flâmula, e a torre com muralha ligada atira 1,5 casa mais longe. Enquanto você arrasta a muralha, as torres que ela vai ligar acendem.
- Os lordes do computador também erguem muralhas, e mais quanto mais difíceis. Leve aríetes.]]

en.man_keys_body = [[Everything can be done with the mouse; the keys make it faster. The letter on each button of the command card is its key.

Camera:

- WASD or the screen edges move, the wheel zooms, Q and E turn.
- Hold the right button and move the mouse to look around in any direction, even while moving. A quick right click still gives the order.
- End brings the usual view back.

On foot (F2):

- E calls the soldiers around you.
- The left button sends them where you look, or against what you look at.
- The right button has them follow you, or stay.
- R lets them go. F2 goes back to the table.

Watching:

- F flies freely, G lets the war camera find the fighting, H looks through a commander's eyes.]]
pt.man_keys_body = [[Tudo pode ser feito com o mouse; as teclas deixam mais rápido. A letra em cada botão do cartão de comandos é a tecla dele.

Câmera:

- WASD ou as bordas da tela movem, a rodinha aproxima, Q e E giram.
- Segure o botão direito e mexa o mouse para olhar em qualquer direção, até andando. O clique direito rápido continua dando a ordem.
- End volta para a visão normal.

A pé (F2):

- O E chama os soldados em volta de você.
- O botão esquerdo manda eles para onde você olha, ou contra o que você olha.
- O botão direito faz eles seguirem você, ou ficarem.
- O R dispensa. O F2 volta para a mesa.

Assistindo:

- O F voa livre, o G deixa a câmera da guerra achar a luta e o H vê pelos olhos de um comandante.]]

en.man_modes_body = [[Six ways to play:

- Conquest: destroy everything the others have.
- Fall of the keep: bring down their keep.
- Kill the king: each realm has a king on the field; protect yours and hunt theirs.
- Villages: hold free villages and reach 900 points first.
- Against the clock: the highest score when time runs out.
- Peaceful colony: nobody attacks anybody. Just build, hunt and do missions.

The table is laid for eight realms; whoever hosts may ask for as few as two or as many as sixteen on a big map. Each can be a player, a computer or closed. Allies share their vision and their gates open for each other, and the team chat key speaks only to them.

- Fill the banners however you like, even with nobody but computers, and watch.
- Easy builds slowly, attacks late and leaves long pauses between attacks. Normal plays a fair game. Hard expands, walls itself in and attacks in waves. Brutal gathers faster, builds in stone and mixes siege into every army.
- If a player leaves, a computer lord can take over.
- The feather on your banner changes the name, the colour and the emblem of your realm. They are remembered for the next match.
- The host can ask for rivers and lakes on maps that have none.

On foot (F2): you walk the field as a king. E calls the soldiers around you, the left button sends them where you look or against what you look at, the right button has them follow you, R lets them go.

Watching: without a banner, or after your realm falls, you see everything. Fly freely, let the war camera find the fighting, or look through a commander's eyes.]]
pt.man_modes_body = [[Seis jeitos de jogar:

- Conquista: destrua tudo o que os outros têm.
- Queda do castelo: derrube o castelo deles.
- Morte ao rei: cada reino tem um rei no campo; proteja o seu e cace o deles.
- Vilas: domine vilas livres e chegue a 900 pontos primeiro.
- Contra o relógio: a maior pontuação quando o tempo acabar.
- Colônia em paz: ninguém ataca ninguém. É só construir, caçar e cumprir missões.

A mesa vem pronta para oito reinos; quem comanda o lobby pode pedir de dois até dezesseis num mapa grande. Cada uma pode ser um jogador, um computador ou ficar fechada. Aliados dividem a visão, os portões abrem uns para os outros, e a tecla do chat de time fala só com eles.

- Preencha as bandeiras como quiser, até só com computadores, e assista.
- O Fácil constrói devagar, ataca tarde e deixa pausas longas entre um ataque e outro. O Normal joga limpo. O Difícil se expande, se cerca de muralhas e ataca em ondas. O Brutal coleta mais rápido, constrói em pedra e põe cerco em todo exército.
- Se um jogador sair, um lorde do computador pode assumir.
- A pena na sua bandeira muda o nome, a cor e o brasão do seu reino. Tudo fica guardado para a próxima partida.
- Quem comanda o lobby pode pedir rios e lagos em mapas que não têm água.

A pé (F2): você anda pelo campo como um rei. O E chama os soldados em volta, o botão esquerdo manda eles para onde você olha ou contra o que você olha, o botão direito faz eles seguirem você e o R dispensa.

Assistindo: sem bandeira, ou depois que o seu reino cai, você vê tudo. Voe livre, deixe a câmera da guerra achar a luta ou veja pelos olhos de um comandante.]]

en.man_editor_body = [[The map maker (F3, between matches) turns the map you are on into your own battlefield.

- Raise mountains with the brush: the longer you hold, the higher they climb. Lower and smooth them to open passes.
- Scatter boulders, plant woods, lay out stone, iron, gold and berries, hide chests.
- Place up to sixteen realms. The number of each is its banner at the war table.
- The mirror paints two or four sides at once, for fair maps.
- "Make a whole map" draws everything by itself; change whatever you like afterwards.
- Every map keeps its own rules. "Save and play" takes it straight to the war table.

The notes at the top tell you what is missing: a realm on bad ground, one cut off from the others, too few resources.]]
pt.man_editor_body = [[O criador de mapas (F3, entre partidas) transforma o mapa em que você está no seu próprio campo de batalha.

- Erga montanhas com o pincel: quanto mais tempo você segura, mais alto elas sobem. Rebaixe e suavize para abrir passagens.
- Espalhe pedregulhos, plante florestas, distribua pedra, ferro, ouro e frutas, esconda baús.
- Coloque até dezesseis reinos. O número de cada um é o da bandeira na mesa de guerra.
- O espelho pinta dois ou quatro lados ao mesmo tempo, para mapas justos.
- "Gerar o mapa inteiro" desenha tudo sozinho; depois mude o que quiser.
- Cada mapa guarda as próprias regras. "Salvar e jogar" leva direto para a mesa de guerra.

Os avisos no alto dizem o que falta: um reino em terreno ruim, um isolado dos outros, recursos de menos.]]

en.man_server_body = [[Stockade is a gamemode: start the server with it selected, on any map with some open ground. Maps with large outdoor areas play best.

- Admin addons: Praetor, SAM and ULX are recognised by themselves. Their permissions decide who hosts, makes maps and changes settings, and the staff page (the shield button) runs their commands. Any other CAMI addon decides permissions too. Without one, the game's own groups are used: superadmins have full access, admins host matches and make maps, users play.
- Someone taken away from the table by the staff (bring, goto, jail) stands on the field. Frozen and jailed players give no orders.
- The chat and the Tab list are the game's own, or whatever your addons put there. Names over heads too: if another addon already shows them, Stockade hides its own (the rules page of the settings can change that).
- Settings (F4) choose ranks, who may host, computer takeover, walking and the size of the land.
- Everything is stored in data/stockade/.]]
pt.man_server_body = [[Stockade é um gamemode: inicie o servidor com ele selecionado, em qualquer mapa com algum terreno aberto. Mapas com áreas externas grandes funcionam melhor.

- Addons de administração: Praetor, SAM e ULX são reconhecidos sozinhos. As permissões deles decidem quem comanda o lobby, cria mapas e muda as configurações, e a página da equipe (o botão do escudo) usa os comandos deles. Qualquer outro addon com CAMI também decide as permissões. Sem nenhum, valem os grupos do próprio jogo: superadmin tem acesso total, admin comanda as partidas e cria mapas, user joga.
- Quem a equipe tira da mesa (bring, goto, jail) aparece de pé no campo. Jogador congelado ou preso não dá ordens.
- O chat e a lista do Tab são os do próprio jogo, ou os que os seus addons colocarem. O nome acima da cabeça também: se outro addon já mostra, o Stockade esconde o dele (dá para mudar nas configurações, em Regras).
- As configurações (F4) escolhem os cargos, quem pode comandar o lobby, a troca por computador, o andar a pé e o tamanho do terreno.
- Tudo fica guardado em data/stockade/.]]

en.man_cost, pt.man_cost = "Cost: %s", "Custo: %s"
en.man_from, pt.man_from = "From: %s", "Vem de: %s"
en.man_at, pt.man_at = "At: %s", "Em: %s"
en.man_time, pt.man_time = "%s s", "%s s"
en.man_stats, pt.man_stats = "Health %s · Attack %s · Armour %s/%s · Range %s · Speed %s", "Vida %s · Ataque %s · Armadura %s/%s · Alcance %s · Velocidade %s"
en.man_melee, pt.man_melee = "melee", "corpo a corpo"
en.man_bhp, pt.man_bhp = "Health %s", "Vida %s"
en.man_size, pt.man_size = "%sx%s cells", "%sx%s casas"
en.man_trains, pt.man_trains = "Trains: %s", "Treina: %s"
en.man_node, pt.man_node = "%s %s each", "%s de %s cada"

---------------------------------------------------------------- the map maker, the war table, watching, walking, the staff

en.e_title, pt.e_title = "The Map Maker", "Criador de Mapas"
en.e_unnamed, pt.e_unnamed = "Unnamed map", "Mapa sem nome"
en.e_g_land, pt.e_g_land = "The land", "O terreno"
en.e_g_riches, pt.e_g_riches = "Resources", "Recursos"
en.e_g_realms, pt.e_g_realms = "Realms", "Reinos"
en.e_g_brush, pt.e_g_brush = "Brush", "Pincel"
en.e_tool_mountain, pt.e_tool_mountain = "Raise mountain", "Erguer montanha"
en.e_toold_mountain, pt.e_toold_mountain = "Hold to make it climb, higher in the middle. Nobody crosses a mountain; arrows only fly over low ones.", "Segure para ela subir, mais alta no meio. Ninguém atravessa uma montanha; as flechas só passam por cima das baixas."
en.e_tool_lower, pt.e_tool_lower = "Lower", "Rebaixar"
en.e_toold_lower, pt.e_toold_lower = "Wears a mountain down until a pass opens.", "Desgasta a montanha até abrir uma passagem."
en.e_tool_smooth, pt.e_tool_smooth = "Smooth", "Suavizar"
en.e_toold_smooth, pt.e_toold_smooth = "Rounds off peaks and steps.", "Arredonda picos e degraus."
en.e_tool_boulder, pt.e_tool_boulder = "Boulders", "Pedregulhos"
en.e_toold_boulder, pt.e_toold_boulder = "Loose rocks that get in the way of troops and buildings.", "Pedras soltas que atrapalham tropas e construções."
en.e_tool_block, pt.e_tool_block = "Forbidden ground", "Terreno proibido"
en.e_toold_block, pt.e_toold_block = "Invisible in the match: nobody walks or builds there.", "Invisível na partida: ninguém anda nem constrói ali."
en.e_tool_tree, pt.e_tool_tree = "Woods", "Floresta"
en.e_toold_tree, pt.e_toold_tree = "Trees to chop. A wide brush leaves clearings.", "Árvores para cortar. O pincel grande deixa clareiras."
en.e_tool_stone, pt.e_tool_stone = "Stone", "Pedra"
en.e_toold_stone, pt.e_toold_stone = "Grey rock for walls, towers and keeps.", "Rocha cinza para muralhas, torres e castelos."
en.e_tool_iron, pt.e_tool_iron = "Iron", "Ferro"
en.e_toold_iron, pt.e_toold_iron = "Rusty rock for swords, knights and engines.", "Rocha avermelhada para espadas, cavaleiros e máquinas."
en.e_tool_berries, pt.e_tool_berries = "Berries", "Frutas"
en.e_toold_berries, pt.e_toold_berries = "Quick food for the first minutes.", "Comida rápida para os primeiros minutos."
en.e_tool_chest, pt.e_tool_chest = "Chest", "Baú"
en.e_toold_chest, pt.e_toold_chest = "Materials for whoever opens it first. Leave none and the match hides its own.", "Materiais para quem abrir primeiro. Sem nenhum, a partida espalha os dela."
en.e_tool_start, pt.e_tool_start = "Realm", "Reino"
en.e_toold_start, pt.e_toold_start = "Where a keep will stand. The number is the banner at the war table. Right click removes it.", "Onde o castelo vai ficar. O número é o da bandeira na mesa de guerra. O botão direito tira."
en.e_tool_erase, pt.e_tool_erase = "Eraser", "Borracha"
en.e_toold_erase, pt.e_toold_erase = "Takes away mountains, resources, chests and forbidden ground.", "Tira montanhas, recursos, baús e terreno proibido."
en.e_peak, pt.e_peak = "Height", "Altura"
en.e_peak_1, pt.e_peak_1 = "Hill", "Colina"
en.e_peak_2, pt.e_peak_2 = "Low", "Baixa"
en.e_peak_3, pt.e_peak_3 = "Mountain", "Montanha"
en.e_peak_4, pt.e_peak_4 = "High", "Alta"
en.e_peak_5, pt.e_peak_5 = "Peak", "Pico"
en.e_mirror, pt.e_mirror = "Mirror", "Espelho"
en.e_mirror_0, pt.e_mirror_0 = "Off", "Desligado"
en.e_mirror_1, pt.e_mirror_1 = "Side to side", "Lado a lado"
en.e_mirror_2, pt.e_mirror_2 = "Top to bottom", "Cima e baixo"
en.e_mirror_3, pt.e_mirror_3 = "Four ways", "Quatro lados"
en.e_mirror_4, pt.e_mirror_4 = "Turned around", "Invertido"
en.e_undo, pt.e_undo = "Undo", "Desfazer"
en.e_redo, pt.e_redo = "Redo", "Refazer"
en.e_grow, pt.e_grow = "Let the land decide", "Gerar sozinho"
en.e_players, pt.e_players = "Realms", "Reinos"
en.e_all, pt.e_all = "Make a whole map", "Gerar o mapa inteiro"
en.e_all_ask, pt.e_all_ask = "Realms, mountains and resources are made again from scratch. You can still undo it.", "Reinos, montanhas e recursos são refeitos do zero. Ainda dá para desfazer."
en.e_only_starts, pt.e_only_starts = "Only the realms", "Só os reinos"
en.e_only_starts_d, pt.e_only_starts_d = "Places them as far from each other as the land allows.", "Coloca os reinos o mais longe possível uns dos outros."
en.e_only_mountains, pt.e_only_mountains = "Only the mountains", "Só as montanhas"
en.e_only_mountains_d, pt.e_only_mountains_d = "Raises ranges between the realms and leaves passes to march through.", "Ergue cordilheiras entre os reinos e deixa passagens para as tropas."
en.e_only_resources, pt.e_only_resources = "Only the resources", "Só os recursos"
en.e_only_resources_d, pt.e_only_resources_d = "The same share near every realm, and more to fight over in between.", "A mesma parte perto de cada reino, e mais no meio do caminho para disputar."
en.e_growing, pt.e_growing = "Drawing the land...", "Desenhando o terreno..."
en.e_count, pt.e_count = "On this map", "Neste mapa"
en.e_rules, pt.e_rules = "Rules of this map", "Regras deste mapa"
en.e_rules_d, pt.e_rules_d = "These rules are set at the war table whenever this map is chosen.", "Estas regras entram na mesa de guerra sempre que este mapa é escolhido."
en.e_move, pt.e_move = "Work around the camera", "Trabalhar em volta da câmera"
en.e_move_ask, pt.e_move_ask = "Starts a new, smaller map around the place you are looking at. What is not saved is lost.", "Começa um mapa novo e menor em volta do lugar que você está olhando. O que não foi salvo se perde."
en.e_clear, pt.e_clear = "Clear everything", "Limpar tudo"
en.e_clear_ask, pt.e_clear_ask = "Takes everything off the map. You can still undo it.", "Tira tudo do mapa. Ainda dá para desfazer."
en.e_close, pt.e_close = "Close the map maker", "Fechar o criador"
en.e_close_ask, pt.e_close_ask = "What you have not saved is lost.", "O que você não salvou se perde."
en.e_list, pt.e_list = "My maps", "Meus mapas"
en.e_save, pt.e_save = "Save map", "Salvar mapa"
en.e_play, pt.e_play = "Save and play", "Salvar e jogar"
en.e_not_ready, pt.e_not_ready = "The map is not ready: look at the notes at the top.", "O mapa ainda não está pronto: veja os avisos no alto."
en.e_need_starts, pt.e_need_starts = "Place at least two realms first.", "Coloque pelo menos dois reinos primeiro."
en.e_starts_close, pt.e_starts_close = "Too close to another realm.", "Perto demais de outro reino."
en.e_start_bad, pt.e_start_bad = "A keep needs flat, open ground.", "O castelo precisa de terreno plano e aberto."
en.e_c_starts, pt.e_c_starts = "Place at least two realms.", "Coloque pelo menos dois reinos."
en.e_c_ground, pt.e_c_ground = "Realm %s is not on flat, open ground.", "O reino %s não está em terreno plano e aberto."
en.e_c_cut, pt.e_c_cut = "Realm %s is cut off from the rest of the land.", "O reino %s está isolado do resto do terreno."
en.e_c_close, pt.e_c_close = "The closest realms are only %s cells apart.", "Os reinos mais próximos estão a só %s casas um do outro."
en.e_c_nores, pt.e_c_nores = "No resources yet: the match will grow them by itself.", "Sem recursos: a partida vai gerar sozinha."
en.e_c_few, pt.e_c_few = "Very little for everyone: %s.", "Muito pouco para todos: %s."
en.e_c_ok, pt.e_c_ok = "Ready to play.", "Pronto para jogar."
en.e_keys, pt.e_keys = "Left paints · right erases · Shift + wheel changes the brush · Ctrl+Z undoes · WASD moves", "Esquerdo pinta · direito apaga · Shift + rodinha muda o pincel · Ctrl+Z desfaz · WASD move"
en.e_saved_list, pt.e_saved_list = "Maps made here", "Mapas feitos aqui"
en.e_none_saved, pt.e_none_saved = "No maps yet. Start one below: over the whole land, or around the place where you are standing.", "Nenhum mapa ainda. Comece um abaixo: no terreno inteiro ou em volta de onde você está."
en.e_row_info, pt.e_row_info = "%s realms · %sx%s · by %s", "%s reinos · %sx%s · por %s"
en.e_delete, pt.e_delete = "Delete map", "Apagar mapa"
en.e_delete_ask, pt.e_delete_ask = "\"%s\" is deleted from the server for good.", "\"%s\" é apagado do servidor para sempre."
en.e_new_auto, pt.e_new_auto = "New, whole land", "Novo, terreno inteiro"
en.e_new_here, pt.e_new_here = "New, around me", "Novo, em volta de mim"
en.e_builtin_copy, pt.e_builtin_copy = "This map came with the gamemode: yours will be a copy.", "Este mapa veio com o gamemode: o seu será uma cópia."
en.k_f3, pt.k_f3 = "Map maker", "Criador de mapas"
en.l_field, pt.l_field = "The land", "O terreno"
en.l_sc_random, pt.l_sc_random = "New every match", "Novo a cada partida"
en.l_sc_random_desc, pt.l_sc_random_desc = "Realms, mountains, woods and quarries are laid over the whole map, with the realms far apart. Nothing is ever placed underground or in the water.", "Reinos, montanhas, florestas e pedreiras são espalhados pelo mapa inteiro, com os reinos bem longe uns dos outros. Nada é colocado no subterrâneo nem dentro da água."
en.l_editor, pt.l_editor = "Make your own map", "Criar meu mapa"
en.l_edit_this, pt.l_edit_this = "Change this map", "Editar este mapa"
en.l_watching, pt.l_watching = "Without a banner: %s", "Sem bandeira: %s"
en.set_mountains, pt.set_mountains = "Mountains", "Montanhas"
en.set_mt_0, pt.set_mt_0 = "None", "Nenhuma"
en.set_mt_1, pt.set_mt_1 = "Some", "Algumas"
en.set_mt_2, pt.set_mt_2 = "Many", "Muitas"
en.m_resign_ask, pt.m_resign_ask = "Your realm falls and you watch the rest of the war.", "Seu reino cai e você assiste ao resto da guerra."
en.m_stop_ask, pt.m_stop_ask = "The match ends now, for everyone.", "A partida acaba agora, para todos."
en.st_finding, pt.st_finding = "Finding the land", "Achando o terreno"
en.st_survey, pt.st_survey = "Measuring slopes, walls and water", "Medindo ladeiras, paredes e água"
en.st_building, pt.st_building = "Raising mountains and realms", "Erguendo montanhas e reinos"
en.tip_1, pt.tip_1 = "Walls that run into a tower are manned by it and take less damage.", "A muralha ligada a uma torre é guarnecida por ela e sofre menos dano."
en.tip_2, pt.tip_2 = "Archers shoot over a low ridge, but not over a mountain.", "Os arqueiros atiram por cima de um morro baixo, mas não de uma montanha."
en.tip_3, pt.tip_3 = "Mountain passes are the best places for a gate.", "As passagens entre montanhas são os melhores lugares para um portão."
en.tip_4, pt.tip_4 = "Spearmen stop knights. Knights run down archers. Archers wear down swordsmen.", "Lanceiros param cavaleiros. Cavaleiros atropelam arqueiros. Arqueiros desgastam espadachins."
en.tip_5, pt.tip_5 = "A camp next to the woods is worth more than two extra peasants.", "Um acampamento colado na floresta vale mais do que dois camponeses a mais."
en.tip_6, pt.tip_6 = "Press F2 to walk the field, then E to call the soldiers near you.", "Aperte F2 para andar pelo campo e E para chamar os soldados por perto."
en.tip_7, pt.tip_7 = "Rams break gates. Catapults break everything else, from far away.", "Aríetes quebram portões. Catapultas quebram o resto, de longe."
en.tip_8, pt.tip_8 = "Loose order saves your army from catapult stones.", "A formação aberta salva o exército das pedras das catapultas."
en.sp_realms, pt.sp_realms = "The realms", "Os reinos"
en.sp_row_tip, pt.sp_row_tip = "Click to fly to its keep", "Clique para voar até o castelo"
en.sp_row_tip2, pt.sp_row_tip2 = "Click to fly to its keep, right click to see through its commander's eyes", "Clique para voar até o castelo, botão direito para ver o que o comandante vê"
en.sp_free, pt.sp_free = "Free camera", "Câmera livre"
en.sp_free_d, pt.sp_free_d = "You move it, as in a match.", "Você move, como numa partida."
en.sp_action, pt.sp_action = "War camera", "Câmera da guerra"
en.sp_action_d, pt.sp_action_d = "Flies by itself to wherever the fighting is.", "Voa sozinha para onde está a luta."
en.sp_follow, pt.sp_follow = "Follow a player", "Seguir jogador"
en.sp_follow_d, pt.sp_follow_d = "Looks where that commander is looking. Press again for the next one.", "Olha para onde aquele comandante está olhando. Aperte de novo para o próximo."
en.hud_spectating, pt.hud_spectating = "Watching the war", "Assistindo à guerra"
en.hud_fallen, pt.hud_fallen = "Your realm has fallen. You are watching the war", "Seu reino caiu. Você está assistindo à guerra"
en.hud_goto, pt.hud_goto = "Click to look there", "Clique para olhar lá"
en.hud_staff, pt.hud_staff = "Staff", "Equipe"
en.st_rate, pt.st_rate = "Rate of fire", "Cadência de tiro"
en.st_rate_d, pt.st_rate_d = "One shot every %s. Ready to shoot", "Um tiro a cada %s. Pronto para atirar"
en.st_rate_wait, pt.st_rate_wait = "One shot every %s. The first number is how long until the next one", "Um tiro a cada %s. O primeiro número é quanto falta para o próximo"
en.man_rate, pt.man_rate = "One shot every %s s", "Um tiro a cada %s s"
en.set_towers, pt.set_towers = "Towers per realm", "Torres por reino"
en.set_towers_0, pt.set_towers_0 = "No limit", "Sem limite"
en.s_towers, pt.s_towers = "%s of %s towers", "%s de %s torres"
en.n_cant_towers, pt.n_cant_towers = "Your realm already has all the towers the rules allow (%s).", "O seu reino já tem todas as torres que as regras permitem (%s)."
en.pl_towers, pt.pl_towers = "No more towers allowed", "Não pode ter mais torres"
en.n_cant_ceiling, pt.n_cant_ceiling = "The ceiling is too low there.", "O teto aí é baixo demais."
en.n_cant_unseen, pt.n_cant_unseen = "Nobody of yours has been there yet. Send someone to look first.", "Ninguém do seu lado passou por aí ainda. Mande alguém olhar primeiro."
en.pl_unseen, pt.pl_unseen = "Nobody of yours has been here yet", "Ninguém do seu lado passou por aqui ainda"
en.n_board_full, pt.n_board_full = "No room left on that ship. It carries %s.", "Não cabe mais ninguém nesse navio. Ele leva %s."
en.n_board_shore, pt.n_board_shore = "That ship cannot reach a beach near them.", "Esse navio não consegue chegar numa praia perto deles."
en.n_board_some, pt.n_board_some = "Only %s of %s fit on the ship.", "Só %s de %s cabem no navio."
en.p_board, pt.p_board = "Right click to go aboard", "Clique direito para embarcar"
en.p_board_full, pt.p_board_full = "No room left", "Não cabe mais ninguém"
en.st_attack, pt.st_attack = "Attack", "Ataque"
en.st_attack_d, pt.st_attack_d = "Damage of each blow, before armour", "Dano de cada golpe, antes da armadura"
en.st_range, pt.st_range = "Range", "Alcance"
en.st_range_d, pt.st_range_d = "How many cells away it can shoot", "A quantas casas de distância atira"
en.st_armour, pt.st_armour = "Armour", "Armadura"
en.st_armour_d, pt.st_armour_d = "Against blows / against arrows", "Contra golpes / contra flechas"

---------------------------------------------------------------- 1.3.0: villages, the wild, nights, errands, new ways to win

en.f_free, pt.f_free = "Free folk", "Povo livre"

en.u_doctor, pt.u_doctor = "Plague Doctor", "Médico da Peste"
en.u_musketeer, pt.u_musketeer = "Musketeer", "Mosqueteiro"
en.u_cannon, pt.u_cannon = "Cannon", "Canhão"
en.u_king, pt.u_king = "King", "Rei"
en.u_wolf, pt.u_wolf = "Wolf", "Lobo"
en.u_bear, pt.u_bear = "Bear", "Urso"
en.u_deer, pt.u_deer = "Deer", "Cervo"
en.d_doctor = "Heals wounded soldiers and peasants. Left alone, looks for the hurt nearby and tends to them. Never fights."
pt.d_doctor = "Cura soldados e camponeses feridos. Sem ordens, procura quem está machucado por perto e vai cuidar. Nunca luta."
en.d_musketeer = "One shot goes through any armour, from farther than a bow, but reloading takes long. Keep infantry in front."
pt.d_musketeer = "Um tiro atravessa qualquer armadura, de mais longe que um arco, mas recarregar demora. Deixe infantaria na frente."
en.d_cannon = "Two men and a bronze barrel that brings down towers and walls. Dear, slow and helpless up close."
pt.d_cannon = "Dois homens e um cano de bronze que derruba torres e muralhas. Caro, lento e indefeso de perto."
en.d_king = "In a king's match the realm lives and dies with this one. A fine sword, but no match for a whole company. Soldiers around him hit harder or hold out longer, whichever he commands."
pt.d_king = "Na partida do rei, o reino vive e morre com ele. É bom de espada, mas não dá conta de uma companhia inteira. Os soldados em volta dele batem mais forte ou aguentam mais, conforme o comando que ele der."
en.c_k_war = "Command: attack"
pt.c_k_war = "Comando: combate"
en.d_k_war = "Your soldiers near the king hit %s%% harder. Only one command holds at a time."
pt.d_k_war = "Seus soldados perto do rei batem %s%% mais forte. Só um comando vale por vez."
en.c_k_guard = "Command: hold fast"
pt.c_k_guard = "Comando: defesa"
en.d_k_guard = "Your soldiers near the king take %s%% less damage. Only one command holds at a time."
pt.d_k_guard = "Seus soldados perto do rei levam %s%% menos dano. Só um comando vale por vez."
en.s_k_on = "In force now"
pt.s_k_on = "Valendo agora"
en.s_k_wait = "He can change the command in %s s"
pt.s_k_wait = "Ele pode trocar o comando em %s s"
en.s_k_war = "Calls to attack: +%s%% damage"
pt.s_k_war = "Comando de combate: +%s%% de dano"
en.s_k_guard = "Calls to hold: -%s%% damage taken"
pt.s_k_guard = "Comando de defesa: -%s%% de dano recebido"
en.s_led_war = "Beside the king: +%s%% damage"
pt.s_led_war = "Perto do rei: +%s%% de dano"
en.s_led_guard = "Beside the king: -%s%% damage taken"
pt.s_led_guard = "Perto do rei: -%s%% de dano recebido"
en.d_wolf = "Hunts in packs. By night the smell of food brings wolves out of the woods."
pt.d_wolf = "Caça em bando. De noite, o cheiro de comida tira os lobos da mata."
en.d_bear = "Minds its own business until somebody walks too close. Bring several soldiers. Gives a lot of food."
pt.d_bear = "Fica na dele até alguém chegar perto demais. Leve vários soldados. Rende muita comida."
en.d_deer = "Runs from people and never bites. Easy food for whoever hunts it."
pt.d_deer = "Foge de gente e nunca morde. Comida fácil para quem caçar."

en.b_infirmary, pt.b_infirmary = "Infirmary", "Enfermaria"
en.b_foundry, pt.b_foundry = "Foundry", "Fundição"
en.b_hall, pt.b_hall = "Village", "Vila"
en.b_house_l2, pt.b_house_l2 = "Two-storey House", "Sobrado"
en.b_house_l3, pt.b_house_l3 = "Town House", "Casarão"
en.d_infirmary = "Trains plague doctors. The wounded who rest beside it get better by themselves."
pt.d_infirmary = "Treina médicos da peste. Feridos que descansam ao lado dela melhoram sozinhos."
en.d_foundry = "Casts cannons and arms musketeers. The smithy has to discover gunpowder first."
pt.d_foundry = "Funde canhões e arma mosqueteiros. A ferraria precisa descobrir a pólvora antes."
en.d_hall = "Free people with their own guards. Hold the square with soldiers and the village joins you: a little of everything, forever."
pt.d_hall = "Povo livre com guardas próprios. Segure a praça com soldados e a vila passa para o seu lado: um pouco de tudo, para sempre."

en.t_gunpowder, pt.t_gunpowder = "Gunpowder", "Pólvora"
en.t_medicine, pt.t_medicine = "Medicine", "Medicina"
en.d_gunpowder, pt.d_gunpowder = "Lets you build the foundry: musketeers and cannons.", "Libera a fundição: mosqueteiros e canhões."
en.d_medicine, pt.d_medicine = "Doctors and the infirmary heal 60% faster.", "Médicos e a enfermaria curam 60% mais rápido."

en.c_houseup_1, pt.c_houseup_1 = "Add a second floor", "Erguer o segundo andar"
en.c_houseup_2, pt.c_houseup_2 = "Add a third floor", "Erguer o terceiro andar"
en.d_houseup = "More people in the same plot. Everybody keeps living there while the work goes on."
pt.d_houseup = "Mais gente no mesmo terreno. O pessoal continua morando ali durante a obra."
en.s_houseup_each, pt.s_houseup_each = "Price of each house. Grows every selected house you can pay for.", "Preço de cada casa. Aumenta todas as selecionadas que der para pagar."
en.s_houseup_busy, pt.s_houseup_busy = "Adding a floor", "Erguendo mais um andar"
en.s_houseup_max, pt.s_houseup_max = "It cannot grow any more", "Não dá para crescer mais"
en.s_ward, pt.s_ward = "Heals whoever rests within %s cells", "Cura quem descansa a até %s casas"
en.s_healing, pt.s_healing = "Tending to the wounded", "Cuidando dos feridos"
en.s_wild, pt.s_wild = "Wild animal", "Animal selvagem"
en.s_tame, pt.s_tame = "Harmless", "Inofensivo"
en.s_meat, pt.s_meat = "+%s food for whoever hunts it", "+%s de comida para quem caçar"
en.st_heal, pt.st_heal = "Healing", "Cura"
en.st_heal_d, pt.st_heal_d = "Health given back every second", "Vida devolvida por segundo"

en.vl_free, pt.vl_free = "Free village", "Vila livre"
en.vl_free_sub, pt.vl_free_sub = "Bring soldiers to take it", "Traga soldados para tomar"
en.vl_held, pt.vl_held = "Held by %s", "Sob o domínio de %s"
en.vl_taking, pt.vl_taking = "%s is taking it", "%s está tomando"
en.vl_how = "Bring soldiers, beat the guards and stay in the square until it changes hands."
pt.vl_how = "Leve soldados, vença os guardas e fique na praça até ela mudar de mãos."
en.vl_ours = "It sends you wood, stone, iron, food and a little gold without a pause, houses 5 more people, and peasants can deliver here."
pt.vl_ours = "Manda madeira, pedra, ferro, comida e um pouco de ouro sem parar, abriga mais 5 pessoas, e camponeses podem entregar aqui."
en.vl_click, pt.vl_click = "Right click with soldiers to go and take it", "Botão direito com soldados para ir tomar"

en.a_wolves, pt.a_wolves = "Wolves are after your food!", "Lobos vieram atrás da sua comida!"
en.a_village, pt.a_village = "One of your villages is being taken!", "Estão tomando uma vila sua!"
en.a_vtaken, pt.a_vtaken = "%s took a village.", "%s tomou uma vila."
en.a_vlost, pt.a_vlost = "A village fell to %s.", "Uma vila caiu na mão de %s."
en.a_mission, pt.a_mission = "Mission done: %s  %s", "Missão cumprida: %s  %s"
en.a_shut = "Peasants cannot reach this spot to build. Open a way or cancel it."
pt.a_shut = "Os camponeses não conseguem chegar aí para construir. Abra caminho ou cancele."
en.n_cant_tech, pt.n_cant_tech = "A technology is missing for that.", "Falta uma tecnologia para isso."
en.n_cant_wallcost, pt.n_cant_wallcost = "Only %s of %s wall pieces: not enough resources for the rest.", "Só %s de %s partes da muralha: faltou recurso para o resto."

en.hud_day, pt.hud_day = "Day %s", "Dia %s"
en.hud_day_left, pt.hud_day_left = "Night falls in %s", "Anoitece em %s"
en.hud_night_left, pt.hud_night_left = "The sun rises in %s", "O sol nasce em %s"
en.hud_day_d, pt.hud_day_d = "A good time to build and to march.", "Boa hora para construir e marchar."
en.hud_night_d, pt.hud_night_d = "Everyone sees less far, and wolves come out.", "Todo mundo enxerga menos longe, e os lobos saem."
en.hud_nightfall, pt.hud_nightfall = "Night falls. Watch your food.", "Anoiteceu. De olho na comida."
en.hud_daybreak, pt.hud_daybreak = "The sun is up.", "O sol nasceu."
en.hud_points, pt.hud_points = "%s points", "%s pontos"
en.hud_dom_tip, pt.hud_dom_tip = "Every village held gives a point a second. First to %s wins.", "Cada vila dominada dá um ponto por segundo. Quem chegar a %s primeiro vence."
en.hud_time_tip, pt.hud_time_tip = "When the time runs out, the highest score wins.", "Quando o tempo acabar, vence a maior pontuação."
en.hud_missions, pt.hud_missions = "Missions", "Missões"
en.hud_missions_tip, pt.hud_missions_tip = "Click to open or close. When one is done, another takes its place.", "Clique para abrir ou fechar. Quando uma acaba, outra entra no lugar."
en.hud_mission_pay, pt.hud_mission_pay = "The reward goes straight into your stores.", "A recompensa cai direto no seu estoque."
en.ms_tier1, pt.ms_tier1 = "Easy", "Fácil"
en.ms_tier2, pt.ms_tier2 = "Medium", "Média"
en.ms_tier3, pt.ms_tier3 = "Hard", "Difícil"
en.ms_train, pt.ms_train = "Train %s units", "Treinar %s unidades"
en.ms_build, pt.ms_build = "Finish %s buildings", "Concluir %s construções"
en.ms_house, pt.ms_house = "Build new houses", "Construir casas novas"
en.ms_farm, pt.ms_farm = "Build new farms", "Construir fazendas novas"
en.ms_tower, pt.ms_tower = "Build new towers", "Construir torres novas"
en.ms_wood, pt.ms_wood = "Gather %s wood", "Coletar %s de madeira"
en.ms_stone, pt.ms_stone = "Gather %s stone", "Coletar %s de pedra"
en.ms_iron, pt.ms_iron = "Gather %s iron", "Coletar %s de ferro"
en.ms_food, pt.ms_food = "Gather %s food", "Coletar %s de comida"
en.ms_hunt, pt.ms_hunt = "Hunt animals for food", "Caçar animais para comida"
en.ms_beast, pt.ms_beast = "Kill %s wolves or bears", "Matar %s lobos ou ursos"
en.ms_chest, pt.ms_chest = "Find and open chests", "Achar e abrir baús"
en.ms_tech, pt.ms_tech = "Research %s technologies", "Pesquisar %s tecnologias"
en.ms_village, pt.ms_village = "Capture villages", "Capturar vilas"
en.ms_kill, pt.ms_kill = "Defeat %s enemies", "Derrotar %s inimigos"
en.ms_raze, pt.ms_raze = "Destroy %s enemy buildings", "Destruir %s prédios inimigos"

en.set_vic_king, pt.set_vic_king = "Kill the king", "Morte ao rei"
en.set_vic_dom, pt.set_vic_dom = "Villages", "Vilas"
en.set_vic_time, pt.set_vic_time = "Against the clock", "Contra o relógio"
en.set_vic_colony, pt.set_vic_colony = "Peaceful colony", "Colônia em paz"
en.set_vic_king_desc = "Kill the king: every realm has a king on the field. A side is out when its king dies."
pt.set_vic_king_desc = "Morte ao rei: cada reino tem um rei no campo. O lado cai quando o rei dele morre."
en.set_vic_dom_desc = "Villages: each one you hold gives a point a second. The first side to 900 wins."
pt.set_vic_dom_desc = "Vilas: cada uma que você domina dá um ponto por segundo. O primeiro lado a chegar em 900 vence."
en.set_vic_time_desc = "Against the clock: when the time is up, the side with the highest score wins."
pt.set_vic_time_desc = "Contra o relógio: quando o tempo acaba, vence o lado com a maior pontuação."
en.set_vic_colony_desc = "Peaceful colony: nobody can attack anybody. Build, do missions and mind the wolves. It lasts until the host ends it."
pt.set_vic_colony_desc = "Colônia em paz: ninguém ataca ninguém. Construa, cumpra missões e cuidado com os lobos. Dura até quem hospeda encerrar."
en.set_minutes_key, pt.set_minutes_key = "Match length", "Duração da partida"
en.set_resources, pt.set_resources = "Resources on the field", "Recursos pelo campo"
en.set_rs_0, pt.set_rs_0 = "Few", "Poucos"
en.set_rs_1, pt.set_rs_1 = "Standard", "Padrão"
en.set_rs_2, pt.set_rs_2 = "Plenty", "Muitos"
en.set_wild, pt.set_wild = "Wild animals", "Animais selvagens"
en.set_wild_0, pt.set_wild_0 = "None", "Nenhum"
en.set_wild_1, pt.set_wild_1 = "Some", "Alguns"
en.set_wild_2, pt.set_wild_2 = "Many", "Muitos"
en.set_pace, pt.set_pace = "Computer attacks", "Ataques do computador"
en.set_pace_0, pt.set_pace_0 = "Long pauses", "Pausas longas"
en.set_pace_1, pt.set_pace_1 = "Normal", "Normais"
en.set_pace_2, pt.set_pace_2 = "Relentless", "Sem descanso"
en.set_villages, pt.set_villages = "Free villages to capture", "Vilas livres para capturar"
en.set_night, pt.set_night = "Day and night", "Dia e noite"
en.set_missions, pt.set_missions = "Missions with rewards", "Missões com recompensa"
en.set_autodef, pt.set_autodef = "Idle soldiers defend by themselves", "Soldados parados defendem sozinhos"

en.man_wilds, pt.man_wilds = "Villages and wilds", "Vilas e mata"
en.man_wilds_body = [[The land is not empty.

- Free villages stand between the realms, with a hall, houses and guards. Beat the guards and keep soldiers in the square: the village becomes yours, sends you a little of every resource and houses more people. Anyone can take it back the same way.
- Merchant carts travel from village to village and from market to market with a couple of guards. They pay gold to the realm whose market they reach. Rob one and the gold is yours, if you can get past the guards.
- Deer run, wolves hunt in packs, bears only get angry when you come close. All of them become food.
- When night falls everyone sees less far, and wolves come for realms with full stores. Soldiers, towers and a wall keep them away.
- Three missions are always open, on the left of the screen: easy, medium and hard. The harder, the richer the reward.
- Soldiers without orders go to help whoever is attacked nearby, then walk back to their place.
- Plague doctors look for the wounded by themselves. Beside the infirmary people heal with no doctor at all.]]
pt.man_wilds_body = [[A terra não está vazia.

- Entre os reinos existem vilas livres, com salão, casas e guardas. Vença os guardas e mantenha soldados na praça: a vila vira sua, manda um pouco de cada recurso e abriga mais gente. Qualquer um pode retomar do mesmo jeito.
- Carroças de mercadores vão de vila em vila e de mercado em mercado com alguns guardas. Elas pagam ouro ao reino dono do mercado onde chegam. Roube uma e o ouro é seu, se você passar pelos guardas.
- Cervos fogem, lobos caçam em bando, ursos só ficam bravos se você chegar perto. Todos viram comida.
- Quando anoitece, todo mundo enxerga menos longe, e os lobos vão atrás de quem tem o estoque cheio. Soldados, torres e muralha seguram eles.
- Três missões ficam sempre abertas, na esquerda da tela: fácil, média e difícil. Quanto mais difícil, maior a recompensa.
- Soldados sem ordens vão ajudar quem é atacado por perto e depois voltam para o lugar.
- Médicos da peste procuram os feridos sozinhos. Ao lado da enfermaria as pessoas melhoram até sem médico.]]
en.wk_none, pt.wk_none = "No soldiers close enough to hear you.", "Nenhum soldado perto o bastante para ouvir."
en.wk_called, pt.wk_called = "%s soldiers at your command.", "%s soldados às suas ordens."
en.wk_first, pt.wk_first = "Call the soldiers around you first.", "Chame os soldados em volta de você primeiro."
en.wk_follow_on, pt.wk_follow_on = "They follow you.", "Eles seguem você."
en.wk_follow_off, pt.wk_follow_off = "They hold their ground.", "Eles ficam onde estão."
en.wk_lmb, pt.wk_lmb = "Left click", "Clique esq."
en.wk_rmb, pt.wk_rmb = "Right click", "Clique dir."
en.wk_k_call, pt.wk_k_call = "call soldiers", "chamar soldados"
en.wk_k_point, pt.wk_k_point = "send or attack", "mandar ou atacar"
en.wk_k_follow, pt.wk_k_follow = "follow me", "me seguir"
en.wk_k_stay, pt.wk_k_stay = "stay here", "ficar aqui"
en.wk_k_dismiss, pt.wk_k_dismiss = "dismiss", "dispensar"
en.wk_k_table, pt.wk_k_table = "view from above", "visão de cima"
en.wk_troop, pt.wk_troop = "%s soldiers with you", "%s soldados com você"
en.ad_title, pt.ad_title = "Staff", "Equipe"
en.ad_own, pt.ad_own = "the game's own admins", "administradores do próprio jogo"
en.ad_open, pt.ad_open = "Open %s", "Abrir %s"
en.ad_goto, pt.ad_goto = "Go to", "Ir até"
en.ad_goto_d, pt.ad_goto_d = "You stand next to them on the field.", "Você aparece ao lado da pessoa no campo."
en.ad_bring, pt.ad_bring = "Bring", "Trazer"
en.ad_bring_d, pt.ad_bring_d = "They stand next to you on the field.", "A pessoa aparece ao seu lado no campo."
en.ad_return, pt.ad_return = "Send back", "Devolver"
en.ad_return_d, pt.ad_return_d = "Back to where they were before.", "Volta para onde estava antes."
en.ad_spectate, pt.ad_spectate = "Spectate", "Espectar"
en.ad_spectate_d, pt.ad_spectate_d = "Watch them through your admin addon.", "Acompanhar pelo seu addon de administração."
en.ad_freeze, pt.ad_freeze = "Freeze", "Congelar"
en.ad_freeze_d, pt.ad_freeze_d = "No moving and no orders to their realm.", "Não anda e não dá ordens ao reino."
en.ad_unfreeze, pt.ad_unfreeze = "Unfreeze", "Descongelar"
en.ad_mute, pt.ad_mute = "Mute chat", "Silenciar chat"
en.ad_mute_d, pt.ad_mute_d = "They cannot write in chat.", "A pessoa não escreve no chat."
en.ad_unmute, pt.ad_unmute = "Unmute chat", "Liberar chat"
en.ad_gag, pt.ad_gag = "Mute voice", "Silenciar voz"
en.ad_gag_d, pt.ad_gag_d = "They cannot use voice.", "A pessoa não usa a voz."
en.ad_ungag, pt.ad_ungag = "Unmute voice", "Liberar voz"
en.ad_kick, pt.ad_kick = "Kick", "Expulsar"
en.ad_kick_d, pt.ad_kick_d = "Out of the server; they may come back.", "Sai do servidor; pode voltar."
en.ad_ban, pt.ad_ban = "Ban", "Banir"
en.ad_ban_d, pt.ad_ban_d = "Out of the server for a while.", "Sai do servidor por um tempo."
en.ad_time, pt.ad_time = "For how long", "Por quanto tempo"
en.ad_reason, pt.ad_reason = "Reason", "Motivo"
en.ad_t_30, pt.ad_t_30 = "30 minutes", "30 minutos"
en.ad_t_60, pt.ad_t_60 = "1 hour", "1 hora"
en.ad_t_180, pt.ad_t_180 = "3 hours", "3 horas"
en.ad_t_720, pt.ad_t_720 = "12 hours", "12 horas"
en.ad_t_1440, pt.ad_t_1440 = "1 day", "1 dia"
en.ad_t_4320, pt.ad_t_4320 = "3 days", "3 dias"
en.ad_t_10080, pt.ad_t_10080 = "1 week", "1 semana"
en.ad_t_43200, pt.ad_t_43200 = "1 month", "1 mês"
en.ad_t_0, pt.ad_t_0 = "Forever", "Para sempre"
en.n_held, pt.n_held = "The staff is holding you: no orders for now.", "A equipe está segurando você: sem ordens por enquanto."
en.n_moved, pt.n_moved = "The staff moved you onto the field. F2 or Backspace returns to the view from above.", "A equipe levou você para o campo. F2 ou Backspace volta para a visão de cima."
en.n_onfoot = "On foot you give the orders and your soldiers do the fighting. F2 or Backspace returns to the view from above."
pt.n_onfoot = "A pé você dá as ordens e os seus soldados lutam. F2 ou Backspace volta para a visão de cima."
en.n_frozen, pt.n_frozen = "An admin froze you.", "Um admin congelou você."
en.n_unfrozen, pt.n_unfrozen = "You can move again.", "Você pode se mexer de novo."
en.cfg_tab_you, pt.cfg_tab_you = "Preferences", "Preferências"
en.cfg_tab_perm, pt.cfg_tab_perm = "Permissions", "Permissões"
en.cfg_tab_rules, pt.cfg_tab_rules = "Matches", "Partidas"
en.cfg_tab_land, pt.cfg_tab_land = "The land", "Terreno"
en.cfg_fieldMode_desc, pt.cfg_fieldMode_desc = "The whole map uses every street, field, shore and hall at ground level, up to the largest field size. Tunnels and basements are never used, and water is for ships only.", "O mapa inteiro usa cada rua, campo, margem e interior no nível do chão, até o tamanho máximo do campo. Túneis e porões nunca são usados, e a água é só para navios."
en.d_archer, pt.d_archer = "Shoots from behind the line, over low ridges and friendly heads. High mountains, walls and buildings of the map stop the arrows.", "Atira de trás da linha, por cima de morros baixos e dos companheiros. Montanhas altas, paredes e prédios do mapa param as flechas."

en.l_realms, pt.l_realms = "Realms at the table", "Reinos na mesa"
en.l_team_s, pt.l_team_s = "T%s", "T%s"
en.n_crowded, pt.n_crowded = "This land is small for so many realms: some begin close to each other.", "O terreno é pequeno para tantos reinos: alguns começam perto uns dos outros."
en.cfg_maxRealms, pt.cfg_maxRealms = "Most realms in a match", "Máximo de reinos numa partida"
en.cfg_maxRealms_desc, pt.cfg_maxRealms_desc = "Whoever hosts picks the number at the war table, up to this one. The usual is 8; big maps take more, and every computer lord is more work for the server.", "Quem comanda o lobby escolhe o número na mesa de guerra, até este limite. O padrão é 8; mapas grandes aguentam mais, e cada senhor do computador é mais trabalho para o servidor."
en.e_max_starts, pt.e_max_starts = "Sixteen realms at most.", "No máximo dezesseis reinos."
en.cfg_openHost, pt.cfg_openHost = "Plain players may host when no admin is online", "Jogadores comuns comandam o lobby quando não tem admin online"
en.cfg_openHost_desc, pt.cfg_openHost_desc = "Off: players only take a banner and play.", "Desligado: os jogadores só pegam uma bandeira e jogam."
en.cfg_perm_groups, pt.cfg_perm_groups = "No admin addon found, so the game's own groups decide. Superadmin: everything. Admin: hosts matches, changes the rules and the number of realms, and makes maps. User: takes a banner and plays. Change any of them below.", "Nenhum addon de administração encontrado, então valem os grupos do próprio jogo. Superadmin: acesso total. Admin: comanda o lobby, muda as regras e o número de reinos e cria mapas. User: pega uma bandeira e joga. Mude qualquer um abaixo."

---------------------------------------------------------------- 1.4: gold, trade, bridges, roads, water

en.r_gold, pt.r_gold = "Gold", "Ouro"
en.hud_res_tip_gold = "Dug from golden seams, earned at the market or brought by carts. Dropped at the keep or a mining camp."
pt.hud_res_tip_gold = "Tirado dos veios dourados, ganho no mercado ou trazido pelas carroças. Entregue no castelo ou num acampamento de mina."
en.nd_gold, pt.nd_gold = "Gold Seam", "Veio de Ouro"
en.d_nd_gold, pt.d_nd_gold = "Rare. Pays for the best technologies and for goods at the market.", "Raro. Paga as melhores tecnologias e as mercadorias do mercado."
en.e_tool_gold, pt.e_tool_gold = "Gold", "Ouro"
en.e_toold_gold, pt.e_toold_gold = "Golden seams. A few go a long way: put them where realms will fight over them.", "Veios dourados. Poucos já bastam: coloque onde os reinos vão brigar por eles."
en.ms_gold, pt.ms_gold = "Gather %s gold", "Juntar %s de ouro"
en.ms_raid, pt.ms_raid = "Rob merchant carts", "Roubar carroças de mercadores"

en.u_trojan, pt.u_trojan = "Wooden Horse", "Cavalo de Madeira"
en.d_trojan = "Hides up to ten foot soldiers. Guards open their gates to it and nobody shoots at it on their own. Press U to let everyone out."
pt.d_trojan = "Esconde até dez soldados a pé. Os guardas abrem os portões para ele e ninguém atira nele por conta própria. Aperte U para todos saírem."
en.u_cart, pt.u_cart = "Trade Cart", "Carroça de Comércio"
en.d_cart = "Travels between your market and another one, or a village, and comes home with gold. The longer the road, the more it earns. Right-click a market to choose where it goes."
pt.d_cart = "Viaja entre o seu mercado e outro, ou uma vila, e volta com ouro. Quanto mais longe, mais rende. Clique com o botão direito num mercado para escolher aonde ela vai."

en.b_market, pt.b_market = "Market", "Mercado"
en.d_market = "Buys and sells wood, stone, iron and food for gold, and sends out trade carts. Merchants who stop here leave gold behind."
pt.d_market = "Compra e vende madeira, pedra, ferro e comida por ouro, e manda carroças de comércio. Mercadores que param aqui deixam ouro."
en.b_fishery, pt.b_fishery = "Fishing Hut", "Cabana de Pesca"
en.d_fishery, pt.d_fishery = "Stands on the shore. Three peasants can fish here, and the fish never run out.", "Fica na margem. Três camponeses podem pescar aqui, e o peixe nunca acaba."
en.b_coop, pt.b_coop = "Chicken Coop", "Galinheiro"
en.d_coop, pt.d_coop = "Goes beside a farm and brings in eggs by itself. One coop to a farm.", "Fica ao lado de uma fazenda e dá ovos sozinho. Um galinheiro para cada fazenda."
en.b_bridge, pt.b_bridge = "Bridge", "Ponte"
en.d_bridge = "Three planks wide, from one shore to the other. Click where it starts, then where it ends. Anyone can cross it, and walls can stand on it. Hold Alt to click on the bridge itself."
pt.d_bridge = "Três tábuas de largura, de uma margem à outra. Clique onde começa e depois onde termina. Qualquer um pode atravessar, e dá para erguer muralhas em cima. Segure Alt para clicar na própria ponte."
en.b_road, pt.b_road = "Road", "Estrada"
en.d_road = "Everyone walks 40% faster on it, carts too. Click where it starts, then where it ends. Hold Alt to click on the road itself."
pt.d_road = "Todo mundo anda 40% mais rápido nela, carroças também. Clique onde começa e depois onde termina. Segure Alt para clicar na própria estrada."

en.t_levy, pt.t_levy = "Standing Levy", "Recrutamento"
en.d_levy, pt.d_levy = "Everyone is trained 25% faster, in every building.", "Todos são treinados 25% mais rápido, em qualquer prédio."
en.t_longbow, pt.t_longbow = "Longbows", "Arcos Longos"
en.d_longbow, pt.d_longbow = "Archers deal +1 damage and shoot 1 cell farther.", "Arqueiros causam +1 de dano e atiram 1 casa mais longe."
en.t_horseshoes, pt.t_horseshoes = "Horseshoes", "Ferraduras"
en.d_horseshoes, pt.d_horseshoes = "Knights ride 15% faster.", "Cavaleiros andam 15% mais rápido."
en.t_ironram, pt.t_ironram = "Iron Fittings", "Reforços de Ferro"
en.d_ironram, pt.d_ironram = "Rams, catapults and cannons deal 25% more damage.", "Aríetes, catapultas e canhões causam 25% mais dano."
en.t_steel, pt.t_steel = "Fine Steel", "Aço Fino"
en.d_steel, pt.d_steel = "Melee soldiers deal another +3 damage.", "Soldados corpo a corpo causam mais +3 de dano."
en.t_holds, pt.t_holds = "Deeper Holds", "Porões Fundos"
en.d_holds, pt.d_holds = "Transport Cogs carry 8 more people.", "Navios de Transporte levam mais 8 pessoas."
en.t_shipguns, pt.t_shipguns = "Ship Cannons", "Canhões de Navio"
en.d_shipguns, pt.d_shipguns = "War Galleys fire cannons: slower, farther, and hard on walls and ships.", "As Galés de Guerra atiram com canhões: mais devagar, mais longe e com força contra muralhas e navios."
en.t_coinage, pt.t_coinage = "Coinage", "Cunhagem"
en.d_coinage, pt.d_coinage = "The market keeps half as much of every deal.", "O mercado fica com metade do que cobrava em cada negócio."
en.t_guild, pt.t_guild = "Merchants' Guild", "Guilda dos Mercadores"
en.d_guild, pt.d_guild = "Trade carts bring 40% more gold.", "As carroças de comércio trazem 40% mais ouro."
en.t_nets, pt.t_nets = "Better Nets", "Redes Melhores"
en.d_nets, pt.d_nets = "Fish are caught 30% faster.", "O peixe é pescado 30% mais rápido."

-- the market's table
en.mk_lot, pt.mk_lot = "%s at a time, Shift for %s", "%s por vez, Shift para %s"
en.mk_sell, pt.mk_sell = "Sell", "Vender"
en.mk_buy, pt.mk_buy = "Buy", "Comprar"
en.mk_sell_d, pt.mk_sell_d = "Sell %s %s for %s gold", "Vender %s de %s por %s de ouro"
en.mk_buy_d, pt.mk_buy_d = "Buy %s %s for %s gold", "Comprar %s de %s por %s de ouro"
en.mk_price, pt.mk_price = "Price now: %s%% of the usual. Selling lowers it, buying raises it, and with time it settles.", "Preço agora: %s%% do normal. Vender baixa, comprar sobe, e com o tempo ele volta."
en.mk_keys, pt.mk_keys = "Hold Shift for %s at once", "Segure Shift para %s de uma vez"
-- goods for another realm
en.tb_title, pt.tb_title = "Send goods", "Enviar recursos"
en.tb_tip, pt.tb_tip = "To any realm, friend or enemy", "Para qualquer reino, amigo ou inimigo"
en.tb_to, pt.tb_to = "To whom", "Para quem"
en.tb_what, pt.tb_what = "What and how much", "O quê e quanto"
en.tb_all, pt.tb_all = "All", "Tudo"
en.tb_send, pt.tb_send = "Send %s", "Enviar %s"
en.tb_truce, pt.tb_truce = "Leaves you alone for %s", "Deixa você em paz por %s"
en.tb_nobody, pt.tb_nobody = "There is no other realm left.", "Não sobrou nenhum outro reino."
en.tb_note = "It arrives at once and does not come back. An enemy lord played by the computer leaves you alone for a while when the gift is good, and gold counts the most."
pt.tb_note = "Chega na hora e não volta. Um lorde inimigo do computador deixa você em paz por um tempo quando o presente é bom, e o ouro é o que mais conta."
en.a_sent, pt.a_sent = "Sent to %s: %s", "Enviado para %s: %s"
en.a_gift, pt.a_gift = "%s sent you %s", "%s enviou para você: %s"
en.a_truce, pt.a_truce = "%s will leave you alone for about %s min.", "%s vai deixar você em paz por uns %s min."
en.a_cart, pt.a_cart = "One of your carts is being robbed!", "Estão roubando uma carroça sua!"

en.n_cant_colour, pt.n_cant_colour = "Another realm already wears a colour too close to that one.", "Outro reino já usa uma cor parecida demais com essa."
en.n_cant_bridge, pt.n_cant_bridge = "A bridge has to cross water and start at the shore or at another bridge.", "A ponte precisa cruzar a água e sair da margem ou de outra ponte."
en.n_cant_road, pt.n_cant_road = "There is no room for a road there.", "Não tem espaço para uma estrada aí."
en.n_cant_market, pt.n_cant_market = "You need a finished market for that.", "Precisa de um mercado pronto para isso."
en.n_cant_gold, pt.n_cant_gold = "Not enough gold.", "Falta ouro."
en.n_cant_lot, pt.n_cant_lot = "The market only takes lots of %s.", "O mercado só aceita lotes de %s."
en.n_cant_field, pt.n_cant_field = "A coop needs a finished farm beside it that has none yet.", "O galinheiro precisa de uma fazenda pronta ao lado que ainda não tenha um."
en.pl_field, pt.pl_field = "It needs a farm beside it without a coop", "Precisa de uma fazenda ao lado sem galinheiro"
en.pl_bridge, pt.pl_bridge = "It has to cross water, from the shore", "Precisa cruzar a água, saindo da margem"
en.pl_road, pt.pl_road = "No room for a road here", "Não tem espaço para uma estrada aqui"
en.p_bridge_start, pt.p_bridge_start = "Click where the bridge starts", "Clique onde a ponte começa"
en.p_bridge_end, pt.p_bridge_end = "Click where the bridge ends · Right click: start over", "Clique onde a ponte termina · Botão direito: recomeçar"
en.p_road_start, pt.p_road_start = "Click where the road starts", "Clique onde a estrada começa"
en.p_road_end, pt.p_road_end = "Click where the road ends · Right click: start over", "Clique onde a estrada termina · Botão direito: recomeçar"
en.p_inside, pt.p_inside = "Right click to hide inside", "Clique direito para se esconder dentro"
en.p_man, pt.p_man = "Right click to go up the wall", "Clique direito para subir na muralha"
en.p_trade, pt.p_trade = "Right click to trade here", "Clique direito para negociar aqui"
en.s_inside, pt.s_inside = "%d / %d inside", "%d / %d dentro"
en.s_onwall, pt.s_onwall = "On the wall: shoots farther, hard to hit", "Na muralha: atira mais longe, difícil de acertar"
en.s_cart, pt.s_cart = "On the road", "Na estrada"
en.s_cart_idle, pt.s_cart_idle = "Waiting at a market, or for one to trade with", "Parada num mercado, ou esperando com quem negociar"
en.s_road, pt.s_road = "Everyone walks %d%% faster here", "Todo mundo anda %d%% mais rápido aqui"
en.s_bridge, pt.s_bridge = "Whoever breaks it leaves the water in the way again", "Se quebrarem, a água volta a barrar o caminho"
en.s_coop, pt.s_coop = "%d food every %d s", "%d de comida a cada %d s"
en.s_fish, pt.s_fish = "The fish never run out", "O peixe nunca acaba"
en.fish_hands, pt.fish_hands = "Fishing: %d of %d", "Pescando: %d de %d"

-- arms of the realm
en.ar_button, pt.ar_button = "Arms", "Brasão"
en.ar_title, pt.ar_title = "Arms of the realm", "Brasão do reino"
en.ar_name, pt.ar_name = "Name", "Nome"
en.ar_name_hint, pt.ar_name_hint = "Name of your realm", "Nome do seu reino"
en.ar_noname, pt.ar_noname = "Your realm", "Seu reino"
en.ar_colour, pt.ar_colour = "Colour", "Cor"
en.ar_emblem, pt.ar_emblem = "Emblem", "Emblema"
en.ar_done, pt.ar_done = "Hang the banner", "Pendurar a bandeira"

en.set_water, pt.set_water = "Rivers and lakes", "Rios e lagos"
en.set_water_0, pt.set_water_0 = "None", "Nenhum"
en.set_water_1, pt.set_water_1 = "Some", "Alguns"
en.set_water_2, pt.set_water_2 = "Many", "Muitos"
en.set_caravans, pt.set_caravans = "Merchant carts on the roads", "Carroças de mercadores pelo campo"
en.cls_trade, pt.cls_trade = "vs carts", "contra carroças"
en.k_line, pt.k_line = "Select a piece of road or bridge (right click attacks an enemy's)", "Seleciona um pedaço de estrada ou ponte (o botão direito ataca a do inimigo)"
en.man_stats_p, pt.man_stats_p = "Health %s · Armour %s/%s · Speed %s", "Vida %s · Armadura %s/%s · Velocidade %s"
en.man_cargo, pt.man_cargo = "Carries %s", "Leva %s"
en.man_trade, pt.man_trade = "Gold and trade", "Ouro e comércio"
en.man_trade_body = [[Gold can be dug, traded for, carried home, given or stolen.

- The market buys and sells wood, stone, iron and food in lots of a hundred. It keeps a share of every deal. Selling a lot of one thing lowers its price for everybody, and buying raises it.
- Trade carts go by themselves between your market and the most promising place: an ally's market, a free village or another market of yours. Right-click any market to send a cart there, even an enemy's. The other realm earns something too.
- The longer the way, the more gold a trip brings, so guard the road. Whoever breaks a cart takes what is on it.
- Roads make carts, armies and peasants 40% faster. Bridges take them over rivers. Both are open to everyone, so think about what else may come down that road.
- With the gift button above the minimap you send goods to any realm, friend or enemy. A computer lord who gets enough gold leaves you alone for a while.]]
pt.man_trade_body = [[Ouro pode ser cavado, trocado, trazido para casa, dado ou roubado.

- O mercado compra e vende madeira, pedra, ferro e comida em lotes de cem. Ele fica com uma parte de cada negócio. Vender muito de uma coisa baixa o preço dela para todos, e comprar aumenta.
- As carroças vão sozinhas entre o seu mercado e o lugar que mais promete: o mercado de um aliado, uma vila livre ou outro mercado seu. Clique com o botão direito em qualquer mercado para mandar uma carroça lá, até no de um inimigo. O outro reino também ganha um pouco.
- Quanto mais longo o caminho, mais ouro cada viagem traz, então proteja a estrada. Quem quebrar uma carroça leva o que está nela.
- Estradas deixam carroças, exércitos e camponeses 40% mais rápidos. Pontes levam todos por cima dos rios. As duas ficam abertas para qualquer um, então pense no que mais pode vir por ali.
- Com o botão de presente acima do minimapa você envia recursos para qualquer reino, amigo ou inimigo. Um lorde do computador que recebe ouro suficiente deixa você em paz por um tempo.]]
en.tip_9, pt.tip_9 = "A wooden horse at an open gate is worth more than three rams.", "Um cavalo de madeira num portão aberto vale mais do que três aríetes."
en.tip_10, pt.tip_10 = "Archers on a stone wall reach farther than any archer below.", "Arqueiros em cima da muralha alcançam mais longe que qualquer arqueiro embaixo."
en.tip_11, pt.tip_11 = "Gold can buy a few minutes of peace from a computer lord.", "Ouro pode comprar alguns minutos de paz com um lorde do computador."

---------------------------------------------------------------- lookup

-- Every language is a file of its own (sh_lang_xx.lua) that fills SK.Lang.xx; what one of them lacks is told in English.
SK.LANGS = {{"en", "English"}, {"pt", "Português"}, {"es", "Español"}, {"fr", "Français"}, {"de", "Deutsch"}, {"pl", "Polski"},
    {"tr", "Türkçe"}, {"uk", "Українська"}, {"ru", "Русский"}, {"zh", "简体中文"}}

local cvLang = CLIENT and CreateClientConVar("stockade_language", "auto", true, false, "auto, en, pt, es, fr, de, pl, tr, uk, ru or zh") or nil

-- asked for thousands of times a frame, so the answer is kept for a moment
local langNow, langAt
if CLIENT then
    for _, c in ipairs({"stockade_language", "gmod_language"}) do cvars.AddChangeCallback(c, function() langNow = nil end, "Stockade_Lang") end
end
function SK.LangCode()
    local now = RealTime()
    if langNow and now - langAt < 0.25 and now >= langAt then return langNow end
    langAt = now
    local v = cvLang and cvLang:GetString() or "auto"
    if not SK.Lang[v] then
        -- the language of the game: "pt-BR", "es-ES", "zh-CN"... only the first two letters matter here
        local g = GetConVar("gmod_language")
        v = string.lower(string.sub(g and g:GetString() or "en", 1, 2))
    end
    langNow = SK.Lang[v] and v or "en"
    return langNow
end

local plain = {}
function SK.T(key, ...)
    local lang = SK.Lang[SK.LangCode()] or en
    local s = lang[key] or en[key]
    if not s then return key end
    if select("#", ...) > 0 then
        local args = {...}
        for i = 1, #args do args[i] = tostring(args[i]) end
        local ok, out = pcall(string.format, s, unpack(args))
        return ok and out or s
    end
    local p = plain[s]
    if not p then
        p = string.gsub(s, "%%%%", "%%")
        plain[s] = p
    end
    return p
end

-- a name in the middle of a sentence: small letters, Cyrillic ones too. German keeps its nouns as they are.
function SK.Lower(s)
    if SK.LangCode() == "de" then return s end
    s = string.lower(s)
    s = string.gsub(s, "\208([\144-\175])", function(c)
        local b = string.byte(c)
        return b < 160 and "\208" .. string.char(b + 32) or "\209" .. string.char(b - 32)
    end)
    return (string.gsub(s, "\208([\132\134\135])", function(c) return "\209" .. string.char(string.byte(c) + 16) end))
end
