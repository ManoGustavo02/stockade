#!/bin/sh
# refaz todas as peças em três filas ao mesmo tempo (uns 8 minutos). Da pasta _fontes: sh blender/tudo.sh
sh blender/roda.sh "cabelo*" "barba*" "ch_*" "pr_*" "bo_*" > blender/feito/fila1.txt &
sh blender/roda.sh "el_*" "es_*" "mao_*" "luva*" "manopla*" > blender/feito/fila2.txt &
sh blender/roda.sh "ar_*" "ac_*" "ca_*" > blender/feito/fila3.txt &
wait
