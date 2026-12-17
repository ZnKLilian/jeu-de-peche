---
name: godot-4-8
description: Travail sur le code Godot 4.8 de ce jeu (GDScript, shaders, scènes, ressources .tres) - vérifier une API dans la référence exacte de la 4.8, passer le linter, lancer les tests sans affichage et faire des captures Vulkan en qualité Basse. À utiliser avant d'écrire un appel d'API dont on n'est pas sûr, et pour vérifier une modification.
---

# Godot 4.8 dans ce projet

Les autres skills `godot-*` du dossier viennent de la communauté (voir `.claude/skills/THIRD_PARTY.md`) :
écrites pour Godot 4.7.2, elles donnent les bonnes pratiques du moteur. En cas de désaccord, les règles de ce
projet passent avant : modèles, sons et scènes générés par le code (pas de contenu posé à la main dans des
`.tscn`, pas d'asset importé), API vérifiées dans la référence 4.8 ci-dessous.

Rappels de CLAUDE.md : tout en français ; ne lancer Godot, les tests ou les captures que si on le demande ;
captures toujours en qualité Basse (`qualite_0`).

## Vérifier une API (avant d'écrire un appel dont on n'est pas sûr)

La référence exacte de la 4.8 est générée par le moteur lui-même dans `/opt/godot/doc` (script
d'installation de l'environnement cloud ; sinon l'outil la génère). Elle donne les signatures, les types et
les valeurs par défaut, pas les textes d'explication.

```bash
python3 .claude/skills/godot-4-8/scripts/api.py Camera3D               # toute la classe
python3 .claude/skills/godot-4-8/scripts/api.py OmniLight3D range      # filtre, classes parentes comprises
python3 .claude/skills/godot-4-8/scripts/api.py --find look_at         # quelles classes ont ce membre
```

Si une API n'y est pas, elle n'existe pas en 4.8 : ne pas l'utiliser, chercher l'équivalent.

## Vérifier une modification

```bash
gdlint scripts tests                                        # réglages : gdlintrc (lignes ≤ 160, etc.)
godot --headless --path . --import                          # après tout nouveau `class_name`
godot --headless --path . res://tests/test_runner.tscn      # tests : « N vérifications, 0 échec(s) »
```

- Un nouveau fichier avec `class_name` n'est connu des autres scripts qu'après `--import` (sinon :
  « Could not find type … in the current scope »). Les `.uid` créés se commitent avec leur script.
- `--check-only` ne charge pas les autoloads : ses erreurs sur EventBus, GameState, etc. sont fausses.
- Pour sonder une valeur : script jetable `tests/_probe.gd` (`extends SceneTree`), lancé avec
  `godot --headless --path . -s res://tests/_probe.gd`, puis supprimé avec son `.uid`.
- Les tests se lisent dans `tests/test_runner.gd` (une fonction `_test_…` par système) : ajouter les
  vérifications du système qu'on touche.

## Captures (Vulkan, qualité Basse)

```bash
.claude/skills/godot-4-8/scripts/capture.sh <dossier> "<actions --auto>" "<instants --shots>"
# ex. : capture.sh /tmp/riv "1.0:entrer,4.0:partir,7.0:manche_3,9.0:plan_lavoir" "11.0:actuel"
```

Le script ajoute `qualite_0`, lance le jeu sous Xvfb, copie les images et fait une planche contact
`<dossier>/planche.png` à regarder avec Read. Les actions possibles (`entrer`, `partir`, `manche_<n>`,
`pecher1`, `bot`, `offrande`, `bossphase_<n>`, `plan_…`, `quitter`…) sont listées dans le README,
« Tests automatiques par captures ». Les erreurs ERR_CANT_OPEN et les avertissements audio du journal
sont normaux (pas de carte son).

## Règles du code

- GDScript typé partout ; données dans des Resources `.tres` (`resources/`).
- Aucune couleur écrite en dur : palette (`resources/palette.tres`, `Palette.get_default()`) et `UITheme`.
- Modèles, icônes et sons générés par le code (`LowPolyMesh`, `LowPolyShapes`, `AudioManager`) :
  aucun asset externe sauf la police Nunito.
