# Modèles lisses pour Blockbench

- `bbkit.py` : écrit des modèles lisses et texturés au format `.bbmodel` (tubes, volumes sculptés, pans de tissu, texture unique peinte par le code).
- Le pêcheur ne vient plus d'ici : voir `tools/pecheur/`.
- `decor.py nature|rive` : le décor de l'étang (arbres, rochers, souches, plantes ; ponton, barques), dans `art/decor/`. Tout régénérer, modèles du jeu compris : `maj_decor.sh`.
- `batiments.py hameau|village` (avec `village.py` et `charpente.py`, matières et pièces de construction) : bâtiments et objets, dans `art/batiments/`. `maj_batiments.sh [nom]` refait tout, jusqu'aux fichiers du jeu.
- `folklore.py`, `animaux.py` (dans `art/folklore/`), `abords.py`, `flore.py` (dans `art/abords/`) : folklore et personnages, bêtes, abords des lieux, plantes. Lancés par `batiments.py <nom>` ; `maj_batiments.sh <nom>` va jusqu'au jeu. Une nouvelle famille demande aussi ses matières (`materials/decor_<nom>.tres`), une ligne dans `DecorModels`, et les réglages d'import de `decor_village.png` (compression et mipmaps) : sans eux, l'image scintille et rame.
- Les poissons et les boss ne viennent plus d'ici : voir `tools/poissons/`.
- `guetteur.py [taille] [--jeu]` : le Guetteur (corps, tête, mâchoire, patte). Affiche la place de ses yeux, à recopier dans `scripts/world/watcher_body.gd`. Export : `apercu.py -- art/guetteur/guetteur.bbmodel --jeu assets/models/guetteur.glb`.
- `apercu.py` : relit un `.bbmodel` dans Blender pour calculer les ombres de contact, faire des rendus et exporter le modèle du jeu.

Une retouche faite à la main dans Blockbench est perdue à la régénération : la reporter dans le script du modèle.
