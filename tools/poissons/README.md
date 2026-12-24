# Atelier des poissons

Tous les poissons du jeu et les deux boss, sculptés et peints par le code (aucun asset externe).

    python tools/poissons/faire.py [espèce ...] [--vers dossier] [--brouillon]

Sans nom : toutes les espèces (une quinzaine de minutes). `--vers` écrit ailleurs que dans le jeu, `--brouillon` va quatre fois plus vite. Demande `numpy`, `opencv-python-headless` et l'OpenVDB livré avec Blender 5.2 (même Python 3.13 ; variable `BLENDER_PYTHON` si Blender est ailleurs).

- `sculpture.py` : l'atelier. Un poisson est une distance à sa peau (`Fish.skin`) : profils, ouïes, orbites, gueule creusée, attaches des nageoires. On en tire le maillage, puis chaque point de la texture retrouve sa place sur la peau par un rayon.
- `especes.py` (Étang, et les outils communs : `robe`, `peau_nue`, `scar`, `moss`, `nageoire`, `corps`, `tete`…), `riviere.py`, `boss.py`, `profondeurs_etang.py`, `profondeurs_riviere.py` : une fiche `espece(...)` par poisson.

Une fiche donne les profils (`top`, `bot`, `wid`, en parts de la longueur, de la queue t = 0 au museau t = 1), l'œil, la gueule, les nageoires, puis des fonctions : `paint` (peau), `paint_fin` (nageoires), `sculpt` (relief en plus), `hollow` (creux), `extras` (dents, barbillons, objets).

**Règle de forme** : même imaginaire, un poisson garde les proportions d'un vrai (tête d'un quart à un tiers, corps assez épais pour la porter). Le lieu ou l'objet devient un de ses organes.

**Ajouter une espèce** : sa fiche de jeu dans `resources/fish/<carte>/`, son nom dans une zone de `resources/descent/`, sa fiche ici, puis `faire.py`, les portraits (`tools/portraits`) et les fichiers `.import` copiés d'une autre espèce (textures en compression VRAM haute qualité).

**Boss** : `faire.py vieille_mere passeur` affiche les repères des flammes et du crochet, à recopier dans `scripts/fx/boss_candles.gd` et `boss_lantern.gd`.
