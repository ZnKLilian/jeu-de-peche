# Consignes de travail

Rogue-lite de pêche 3D en **Godot 4.8 stable** (GDScript typé, Forward+). Vérifier les API dans la documentation 4.8. À lire avant toute tâche : [README.md](README.md) (« Reprendre le travail », état actuel), [PLAN.md](PLAN.md) (inventaire et ordre des travaux), [PROMPT.md](PROMPT.md) (cahier des charges v4 et décisions prises).

## Façon de travailler

- **Langue** : tout en français (code commenté, textes du jeu, documentation, messages de commit).
- **Tester peu** : Godot local autorisé, mais avec mesure. Un seul contrôle ciblé à la fin d'une tâche (une planche d'images pour un visuel, le test concerné pour du code), puis corriger seulement les défauts visibles ou gênants. Toute la suite de tests : une fois, et seulement si la logique du jeu a changé. Pas de mesures, de comparaisons ni de vérifications en plus sans demande. Dire en une ligne ce qui n'a pas été vérifié.
- **Proposer la suite avec un niveau d'effort** : chaque fois qu'une prochaine tâche est proposée, indiquer l'effort recommandé (low, medium, high, xhigh ou max) avec une courte raison.
- **Avancer par étapes** (voir PLAN.md) : une étape livrée est complète en elle-même ; les systèmes des étapes suivantes n'apparaissent pas encore dans le jeu.
- **Tenir la doc à jour** à chaque étape : README (état actuel, commandes, ce qui n'a pas été essayé), PLAN (étapes cochées), PROMPT (journal des décisions).
- **Poser les questions** de game design avant de trancher quand plusieurs options changent le jeu ; sinon choisir l'option la plus agréable à jouer et la noter dans le journal de PROMPT.md.
- **Soigner le rendu visuel** : pour tout travail visible (décors, modèles, shaders, effets, interface), faire de plus beaux visuels qu'une première version simple, dans la direction artistique de PROMPT.md.

## Répartition des modèles

- **Collecte de données → sous-agents Haiku ou Sonnet** : les lancer d'office, sans attendre que je le demande, pour explorer le code, lire beaucoup de fichiers ou chercher dans la documentation et sur le web. Haiku pour les recherches simples, Sonnet quand il faut trier ou résumer.
- **Réflexion et décisions → Opus** (session principale) : analyse, conception, choix techniques et de game design, vérification de ce que rapportent les sous-agents.
- **Exception** : une recherche rapide (un fichier connu, une ou deux commandes) se fait directement, sans sous-agent.

## Repères techniques

- Autoloads : EventBus (signaux), GameState (partie : or, améliorations, collection, statistiques, méta), EconomyManager (prises, tirage, améliorations), RunState (manches, lancers, quota), MetaManager (perles, talents, déblocages, défis, pêcheurs de départ), SaveManager, AudioManager.
- Données en Resources `.tres` dans `resources/` ; aucune couleur codée en dur (palette et `UITheme`). Interface « le registre du passeur » (voir README) : sobre, filets d'encre, pas de cartes arrondies ; tout nouveau panneau hérite de `Sheet`.
- Sauvegarde versionnée (version 4, la première du rogue-lite) : `GameState.to_dict()` + `RunState.to_save()` via `SaveManager.snapshot()`.
- Modèles, icônes et sons générés par le code : aucun asset externe sauf les polices de l'interface, IM Fell English et Alegreya (OFL). Exception : les modèles lisses de la refonte 3D (`assets/models/`), produits par nos scripts `tools/blockbench/` (voir son README). Les matières de la descente (`assets/textures/descente/`) sont peintes par `tools/descente/matieres.py` (outils : `pinceaux.py`) ; les poissons (`assets/models/poissons/`) sont sculptés et peints par `tools/poissons/`, le pêcheur (`assets/models/pecheur/`) par `tools/pecheur/`, les choses arrachées à la remontée et la main du Guetteur (`assets/models/tresors/`) par `tools/tresors/` ; les lieux sculptés (`assets/models/descente/`) viennent de `tools/descente/<lieu>.py`, lancés avec le Python de Blender 5.2 (installé sur le PC de Lilian).
- Skills de la communauté (`.claude/skills/`, voir `THIRD_PARTY.md`) : bonnes pratiques du moteur et de la conception de jeux ; les règles du projet passent avant.
- Agents spécialisés (`.claude/agents/`) : Godot, GDScript, shaders, game design, équilibrage, direction artistique, son, interface, performance.
- Blockbench 5.2.4 est installé sur le PC de Lilian (`%LOCALAPPDATA%\Programs\Blockbench\Blockbench.exe`) : modèles low-poly `.bbmodel`, export glTF (`.glb`) lisible par Godot. Serveur MCP `blockbench` déclaré dans `.mcp.json`, joignable seulement si Blockbench est ouvert avec son plugin MCP. Refonte 3D (demande du 22/12/2026) : nouveaux modèles lisses et texturés au format Blockbench dans `art/`, écrits par `tools/blockbench/` ; ils n'entrent dans le jeu qu'une fois validés par l'utilisateur. Fait : le pêcheur, le décor naturel (arbres, rochers, souches, plantes, ponton, barques), les bâtiments et objets (village, hameau, cimetière, ouvrages de la Rivière), le Guetteur du ciel, le folklore, les personnages (marchand, lavandières, présence), les animaux, les abords et la flore. Leur style est validé pour tout le reste du jeu. Le petit matériel de pêche, les fleurs et les cordages sont faits par `SmoothMesh` (matières de `shaders/materiel.gdshader`), le sol par `tools/sol/`. La refonte 3D est terminée : plus rien n'est à facettes, sauf de minuscules particules.
- Outils (skill `godot-4-8`, `.claude/skills/godot-4-8/`) : vérifier une API dans la référence exacte de la 4.8 (`scripts/api.py <Classe> [filtre]`), linter `gdlint scripts tests` (réglages : `gdlintrc`), captures Vulkan en qualité Basse (`scripts/capture.sh`). Dans le cloud, l'environnement « jeu-de-peche » installe Godot 4.8 (`godot`), Xvfb, Vulkan logiciel, gdtoolkit et la référence (`/opt/godot/doc`) au démarrage. Sur le PC Windows, `godot` (4.8), `gdlint` et `api.py` marchent aussi (`~/.local/bin`, `~/.local/tools`) ; `capture.sh` est réservé au cloud.
