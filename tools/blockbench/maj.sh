#!/bin/sh
# Régénère le pêcheur de bout en bout : fichier Blockbench, ombres de contact, texture et modèle du jeu.
#   PYTHON=<python avec numpy et pillow> BLENDER=<blender> sh tools/blockbench/maj.sh
set -e
cd "$(dirname "$0")/../.."
PYTHON="${PYTHON:-python}"
BLENDER="${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
M=art/pecheur
apercu() { "$BLENDER" -b --factory-startup -P tools/blockbench/apercu.py -- $M/pecheur.bbmodel "$@" 2>&1 | grep -iE '^error|Traceback|Error:' || true; }
"$PYTHON" -X utf8 tools/blockbench/pecheur.py 2048
apercu --ombres $M/ombres.png
"$PYTHON" -X utf8 tools/blockbench/pecheur.py 2048 $M/ombres.png
apercu --jeu assets/models/pecheur.glb
