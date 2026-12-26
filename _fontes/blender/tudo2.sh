#!/bin/sh
# veículos, navios e cavalo de Troia (peças grandes), em três filas. Da pasta _fontes: sh blender/tudo2.sh
sh blender/roda.sh ve_testeira ve_ariete ve_ariete_couro ve_tronco ve_carga ve_carroca ve_coleira > blender/feito/fila4.txt &
sh blender/roda.sh ve_roda ve_catapulta ve_catapulta_braco ve_cano ve_reparo na_vela na_canhoneira > blender/feito/fila5.txt &
sh blender/roda.sh tr_corpo tr_pescoco tr_manta na_casco_g na_casco_t > blender/feito/fila6.txt &
wait
