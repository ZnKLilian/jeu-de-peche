# Atelier des choses arrachées

Ce que la ligne arrache au fond pendant la remontée, et la main du Guetteur. Sculpté et peint par le code (aucun asset externe).

    python tools/tresors/faire.py [nom ...] [--vers dossier] [--brouillon]

Sans nom : les 35 pièces, cinq à la fois. Demande `numpy`, `opencv-python-headless` et Blender 5.2 (variables `BLENDER` et `BLENDER_PYTHON` s'il est ailleurs). Écrit dans `assets/models/tresors/` : un `.glb` et trois textures par pièce (couleur, `_n` relief, `_m` rugosité, métal, ombres, lueur).

- `assemblage.py` : un objet est une liste de morceaux (`Part`), chacun avec sa forme (une distance) et sa matière (bois, pierre, os, bronze, fer, corde, algue, écorce, terre, chair, coquille, nacre, cristal, toile, papier, cuir, verre, œil, lueur).
- `choses_etang.py`, `choses_riviere.py` : quatorze objets par carte, un par zone. Ils tiennent dans un cube d'environ 1,6 ; la prise de la ligne est à 0,84 au-dessus du milieu.
- `main_guetteur.py` : la main, en pièces articulées. Son poil se fait à part : `python -c "import main_guetteur as m; m.poils('dossier')"` depuis ce dossier.

Le reste vient de l'atelier du pêcheur (`tools/pecheur/`) : maillage, dépliage, ombres, plis, bruit.

**Ajouter un objet** : une fonction qui renvoie un `Objet`, dans `OBJETS`, puis une entrée dans `resources/tresors/<carte>.tres` (nom, phrase, hauteur, son, lueur, ce qui s'en échappe), et un fichier `.import` par texture copié d'un autre objet.

Le dépliage superpose parfois une face cachée et une face visible au même endroit de la texture : `faire.py` peint la plus exposée en dernier (`creux`). Seul le registre a été refait avec cette règle ; les autres pièces n'avaient pas de défaut visible.
