#!/bin/sh
# Régénère le décor de bout en bout : fichiers Blockbench, ombres, textures et modèles du jeu.
#   PYTHON=<python avec numpy et pillow> BLENDER=<blender> sh tools/blockbench/maj_decor.sh [nature|rive]
set -e
cd "$(dirname "$0")/../.."
PYTHON="${PYTHON:-python}"
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
D=art/decor
apercu() { "$BLENDER" -b --factory-startup -P tools/blockbench/apercu.py -- "$@" --decor "" 2>&1 | grep -iE '^error|Traceback|Error:' || true; }
for w in ${1:-nature rive}; do
	"$PYTHON" -X utf8 tools/blockbench/decor.py $w 2048
	apercu $D/$w.bbmodel --ombres $D/ombres_$w.png
	"$PYTHON" -X utf8 tools/blockbench/decor.py $w 2048 $D/ombres_$w.png > /dev/null
	apercu $D/$w.bbmodel --jeu assets/models/decor_$w.glb
done
