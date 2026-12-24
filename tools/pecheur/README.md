# Atelier du pêcheur

Le personnage du joueur, sculpté et peint par le code (aucun asset externe).

    python tools/pecheur/faire.py [--vers dossier] [--brouillon] [--seulement pièce,pièce]

Écrit dans `assets/models/pecheur/` : `pecheur.glb` (un seul squelette, quatre maillages : corps, tête, poils, verre de la lanterne) et les textures (couleur, `_n` relief, `_m` rugosité, métal, ombres, étoffe ou peau). `--brouillon` : textures quatre fois plus petites, trois minutes. `--seulement` : quelques pièces, pour essayer une forme (toujours avec `--vers`). Demande `numpy`, `opencv-python-headless` et Blender 5.2 (variables `BLENDER` et `BLENDER_PYTHON` s'il est ailleurs).

- `atelier.py` : squelette (`BIND`), formes de base, plis, mailles du tricot, peinture point par point, écriture du modèle. `Solid` : un volume donné par une distance. `Sheet` : une nappe `f(u, v)`, pour ce qui a un fil.
- `matieres.py` : laine, toile cirée, drap, cuir, caoutchouc, laiton, boue, coutures. Couleurs de `resources/palette.tres`.
- `corps.py`, `mains.py`, `tete.py`, `accessoires.py` : les pièces. `poils.py` : barbe, moustache, sourcils, cheveux, plumes et franges en mèches découpées.
- `deplier.py` : passe Blender (allège, déplie, range la texture, ombres de contact).

**Le squelette est celui du jeu** : mêmes articulations que `scripts/fishing/fisher.gd`, à plat, plus des os à mi-chemin (`_mi`) aux hanches, genoux et coudes. Il est sculpté bras un peu écartés ; `scripts/fishing/fisher_model.gd` recopie ensuite la place de chaque articulation. Les cotes `EYE`, `BROW`, `STACHE`, `JAW`, `MOUTH`, `HAT` sont recopiées dans `fisher_body.gd`, et `BEARD`, `HOOK`, `SCARF_1`, `SCARF_2` dans `fisher_life.gd`.

**Règles de forme** : l'épaule tombe, rien ne dépasse au-dessus de l'articulation ; la manche courte est posée par-dessus le gilet fermé, pour que l'aisselle ne s'ouvre jamais ; un vêtement porte ses plis là où le corps se plie.
