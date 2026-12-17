# Consignes de travail

Rogue-lite de pêche 3D en **Godot 4.8 stable** (GDScript typé, Forward+). Vérifier les API dans la documentation 4.8. À lire avant toute tâche : [README.md](README.md) (« Reprendre le travail », état actuel), [PLAN.md](PLAN.md) (inventaire et ordre des travaux), [PROMPT.md](PROMPT.md) (cahier des charges v4 et décisions prises).

## Façon de travailler

- **Langue** : tout en français (code commenté, textes du jeu, documentation, messages de commit).
- **Ne rien lancer sans qu'on le demande** : ni Godot, ni les tests sans affichage, ni les scénarios `--auto`. Après une modification, dire clairement ce qui n'a pas été vérifié et proposer le test.
- **Proposer la suite avec un niveau d'effort** : chaque fois qu'une prochaine tâche est proposée, indiquer l'effort recommandé (low, medium, high, xhigh ou max) avec une courte raison.
- **Avancer par étapes** (voir PLAN.md) : une étape livrée est complète en elle-même ; les systèmes des étapes suivantes n'apparaissent pas encore dans le jeu.
- **Tenir la doc à jour** à chaque étape : README (état actuel, commandes, ce qui n'a pas été essayé), PLAN (étapes cochées), PROMPT (journal des décisions).
- **Poser les questions** de game design avant de trancher quand plusieurs options changent le jeu ; sinon choisir l'option la plus agréable à jouer et la noter dans le journal de PROMPT.md.

## Repères techniques

- Autoloads : EventBus (signaux), GameState (partie : or, améliorations, collection, statistiques, méta), EconomyManager (prises, tirage, améliorations), RunState (manches, lancers, quota), MetaManager (perles, talents, déblocages, défis, pêcheurs de départ), SaveManager, AudioManager.
- Données en Resources `.tres` dans `resources/` ; aucune couleur codée en dur (palette et `UITheme`).
- Sauvegarde versionnée (version 4, la première du rogue-lite) : `GameState.to_dict()` + `RunState.to_save()` via `SaveManager.snapshot()`.
- Modèles, icônes et sons générés par le code : aucun asset externe sauf la police Nunito (OFL).
- Skills Godot de la communauté (`.claude/skills/godot-*`, voir `THIRD_PARTY.md`) : bonnes pratiques du moteur ; les règles du projet passent avant.
- Outils (skill `godot-4-8`, `.claude/skills/godot-4-8/`) : vérifier une API dans la référence exacte de la 4.8 (`scripts/api.py <Classe> [filtre]`), linter `gdlint scripts tests` (réglages : `gdlintrc`), captures Vulkan en qualité Basse (`scripts/capture.sh`). Dans le cloud, l'environnement « jeu-de-peche » installe Godot 4.8 (`godot`), Xvfb, Vulkan logiciel, gdtoolkit et la référence (`/opt/godot/doc`) au démarrage.
