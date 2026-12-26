#!/bin/sh
# sh blender/roda.sh nome1 "ar_*" ...   (da pasta _fontes)
B="${BLENDER:-/d/SteamLibrary/steamapps/common/Blender/blender.exe}"
"$B" -b --factory-startup --python blender/esculpir.py -- "$@" 2>&1 | grep -v "^$\|^Blender\|^Info\|^Read" | cut -c1-600
