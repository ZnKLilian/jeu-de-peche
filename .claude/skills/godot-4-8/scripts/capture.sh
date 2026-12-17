#!/bin/bash
# Captures du jeu en Vulkan (Forward+) sous affichage virtuel, toujours en qualité Basse (consigne du joueur).
#   capture.sh <dossier> "<actions --auto>" "<instants --shots>"
#   capture.sh /tmp/x "1.0:entrer,4.0:partir,7.0:manche_4,9.0:pecher1" "12.0:actuel,15.0:actuel"
# qualite_0 est ajouté en tête des actions ; les images vont dans captures/ puis sont copiées dans <dossier>,
# avec une planche contact <dossier>/planche.png. Le journal est dans <dossier>/journal.log.
set -u
OUT="$1"; ACTIONS="$2"; SHOTS="$3"
ROOT="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
GODOT="${GODOT:-godot}"
mkdir -p "$OUT"
cd "$ROOT" && rm -f captures/*.png
timeout "${TIMEOUT:-900}" xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --rendering-driver vulkan --path . -- \
	--auto="0.3:qualite_0,$ACTIONS" --shots="$SHOTS" > "$OUT/journal.log" 2>&1
grep -E "SCRIPT ERROR|Parse Error|SHADER ERROR" "$OUT/journal.log" | head -20
cp captures/*.png "$OUT"/ 2>/dev/null
python3 - "$OUT" <<'PY'
import glob, sys
try:
    from PIL import Image
except ImportError:
    sys.exit(0)
fs = sorted(f for f in glob.glob(sys.argv[1] + "/*.png") if not f.endswith("planche.png"))
if fs:
    ims = [Image.open(f).resize((640, 360)) for f in fs]
    sheet = Image.new("RGB", (1280, 360 * ((len(ims) + 1) // 2)))
    for i, im in enumerate(ims):
        sheet.paste(im, ((i % 2) * 640, (i // 2) * 360))
    sheet.save(sys.argv[1] + "/planche.png")
PY
ls "$OUT"
