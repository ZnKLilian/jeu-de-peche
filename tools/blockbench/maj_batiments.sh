#!/bin/sh
# Régénère les bâtiments et objets de bout en bout : fichiers Blockbench, textures et modèles du jeu.
#   PYTHON=<python avec numpy et pillow> BLENDER=<blender> sh tools/blockbench/maj_batiments.sh [hameau|village|folklore|animaux|abords|flore]
set -e
cd "$(dirname "$0")/../.."
PYTHON="${PYTHON:-python}"
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
for w in ${1:-hameau village folklore animaux abords flore}; do
	case $w in folklore|animaux) d=folklore ;; abords|flore) d=abords ;; *) d=batiments ;; esac
	"$PYTHON" -X utf8 tools/blockbench/batiments.py $w $([ $w = animaux ] && echo 1024 || echo 2048) -
	"$BLENDER" -b --factory-startup -P tools/blockbench/apercu.py -- art/$d/$w.bbmodel --decor "" --ombres-sommets oui --jeu assets/models/decor_$w.glb 2>&1 | grep -iE '^error|Traceback|Error:' || true
done
