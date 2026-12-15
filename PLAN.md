# Étape 1 — Plan court

Référence : [PROMPT.md](PROMPT.md). Moteur vérifié : `Godot_v4.8-stable_win64.exe` → `4.8.stable.official.6b1d9928d`.

---

## 1. Arborescence

```
Jeu de peche/
├─ project.godot
├─ README.md
├─ scenes/
│  ├─ main.tscn                 racine : monde + HUD + menus
│  ├─ world/                    zone.tscn, water.tscn, sky_weather.tscn, decor/…
│  ├─ fishing/                  fisher.tscn, rod.tscn, line.tscn, bobber.tscn, fish_actor.tscn
│  ├─ fx/                       splash, ripples, catch_reveal_<rareté>.tscn
│  └─ automation/               hired_fisher, trap (nasse), boat, drone
├─ scripts/
│  ├─ autoload/                 game_state.gd, economy_manager.gd, save_manager.gd,
│  │                            audio_manager.gd, event_bus.gd
│  ├─ core/                     big_number.gd, rng_service.gd, rarity_roller.gd,
│  │                            pity_tracker.gd, value_calculator.gd, time_guard.gd
│  ├─ data/                     fish_data.gd, zone_data.gd, rarity_data.gd,
│  │                            mutation_data.gd, upgrade_data.gd, (… plus tard)
│  ├─ fishing/                  fishing_controller.gd (machine à états), tension_model.gd
│  ├─ meshes/                   générateurs low-poly (poissons, rochers, arbres, pêcheur)
│  └─ ui/                       hud.gd, shop.gd, aquapedia.gd, catch_card.gd, …
├─ resources/
│  ├─ fish/<zone>/*.tres  zones/*.tres  rarities/*.tres  mutations/*.tres  upgrades/*.tres
│  └─ palette.tres              toutes les couleurs du jeu
├─ shaders/                     water.gdshader, foam, emissive_mutation, sky
├─ materials/                   matériaux partagés (mat, vertex colors)
├─ audio/                       sons générés (.wav) + musiques libres de droits
├─ ui/                          theme.tres, polices, icônes
└─ tests/                       test_runner.gd + test_*.gd (lancés en headless)
```

## 2. Scènes et responsabilités

| Scène / script | Rôle | Communique par |
|---|---|---|
| `main.tscn` | assemble monde, HUD, menus ; change de zone | EventBus |
| `zone.tscn` | décor, eau, lumière, météo d'une zone (paramétrée par ZoneData) | signaux `weather_changed` |
| `fisher.tscn` + `rod`, `line`, `bobber` | pêcheur animé, canne qui plie, ligne courbe, bouchon | pilotés par le contrôleur |
| `fishing_controller.gd` | machine à états : IDLE → CHARGE → CAST → WAIT → NIBBLE → BITE → FIGHT → REVEAL | `cast_started`, `fish_hooked`, `fish_caught`, `fish_lost` |
| `fish_actor.tscn` | poisson 3D (mesh généré), à-coups du combat, salto de présentation | — |
| `catch_reveal_*` | mises en scène par rareté (0,8 s à 8 s), passables d'un clic | `reveal_finished` |
| `hud.tscn` | or, revenu/s, objectifs, boutique repliable, jauges de pitié | écoute EconomyManager |
| menus (`ui/…`) | boutique, inventaire, Aquapédia, aquarium, zones, talents, quêtes, succès, stats, options | ≤ 2 clics depuis le jeu |

**Autoloads** : `EventBus` (signaux globaux uniquement), `GameState` (état sérialisable), `EconomyManager` (or, achats, revenus), `SaveManager` (sauvegarde), `AudioManager` (bus, jingles).

## 3. Formules

Notations : `lvl` = niveau, `P(l)` = nombre de paliers (10, 25, 50, 100) atteints au niveau l.

**Coût d'amélioration** : `coût(lvl) = base × 1,15^lvl`. Achat « max » : somme géométrique résolue directement (pas de boucle).

**Effet d'amélioration avec paliers** (non rétroactif, voir §5) :
`effet(lvl) = effet_par_niveau × Σ_{l=1..lvl} 2^P(l)`

**Attente** : `attente = aléa(2 ; 6) s × max(0,10 ; 1 − réduction_appât)`, bornée à **0,5 s** minimum.

**Ferrage** : fenêtre = `0,8 s × (1 + bonus_hameçon)` ; Parfait si réaction ≤ `0,35 s × (1 + bonus_hameçon)`.

**Combat** : la tension T ∈ [0 ; 1] monte quand on maintient (vitesse 0,9/s), descend sinon (0,7/s), plus les à-coups du poisson. La progression avance tant que T est dans la zone verte (largeur `0,30 × (1 + bonus_ligne)`), à la vitesse `1 / durée_espèce × (1 + bonus_moulinet)`. Casse : T = 1 pendant 0,5 s ; fuite : T = 0 pendant 1,5 s.

**Tirage de rareté** :
1. poids de base du tableau ; rangs verrouillés → leur poids passe au Commun ;
2. `chance = bonus_améliorations + talents + reliques (+0,10 si lancer 90–100 %)`, divisé par 2 pour les prises automatiques ;
3. poids des rangs Rare et au-dessus × (1 + chance), puis normalisation ;
4. pitié : si un compteur atteint son seuil, le tirage est restreint aux rangs ≥ seuil (avec les mêmes proportions).

**Mutation** : tirage indépendant ; 1 mutation (2 après le 2e prestige) ; multiplicateur = somme des multiplicateurs obtenus (aucune = ×1).

**Valeur d'une prise** :
`valeur = espèce × zone × rareté × mutation × taille(0,8–1,5) × (1 + canne) × (1 + 0,02 × perles) × talents × reliques × Aquapédia × (1,25 si Parfait) × combo`
avec `combo = min(2 ; 1 + 0,05 × prises_consécutives)`.

**Perles de prestige** : `perles = ⌊√(or_gagné_partie / 1 000 000)⌋`, prestige possible si ≥ 10.

**Hors ligne** : `gain = 0,5 × (revenu_auto + revenu_aquarium) × min(durée ; 8 h)`. Si l'horloge système a reculé depuis la dernière sauvegarde : durée = 0.

**Grands nombres** : `BigNumber { mantisse ∈ [1 ; 10[, exposant entier }`. Affichage : < 1 000 brut ; puis K, M, B, T ; puis aa, ab, … az, ba, …

## 4. Points non définis dans le prompt, que je fixe

| Point | Choix proposé |
|---|---|
| Rôle des automatisations | Pêcheur engagé : 1 prise / 15 s. **Moulinet auto** : ton propre pêcheur continue à pêcher seul quand tu ne joues pas (mode idle, chance ÷2, sans combo). Nasse : 1 prise / 10 s. Bateau : 1 prise / 3 s. Drone : 1 prise / s. Chacune s'améliore (vitesse). |
| Paliers ×2 | Non rétroactifs : les niveaux après le palier valent double, pas les précédents (sinon ×16 instantané au niveau 100). |
| Amélioration Chance | Pas de paliers, plafond +300 %, pour ne pas écraser la table de raretés. |
| Valeur des espèces | Dans une zone, toutes les espèces ont une valeur de 4 à 6 ; c'est la rareté qui fait la différence. |
| Comptage pitié | Les prises automatiques comptent aussi (sinon les jauges ne bougent plus en idle). |

## 5. Contrôle d'équilibrage : les chiffres v1 ne tiennent pas

J'ai fait une simulation grossière (joueur actif qui achète au meilleur rendement) des 3 premières heures avec les valeurs du prompt.

| Objectif | Cible | Résultat avec les valeurs v1 |
|---|---|---|
| Rivière | 3 min | ~4 min ✅ |
| Océan | 15 min | ~4 min ❌ |
| 1er prestige (100 M gagnés) | 2–3 h | ~5 min ❌ |
| Lac cosmique | ~20 h | ~5 min ❌ |

**Causes** :
1. Le revenu est multiplié par la zone (jusqu'à ×35 000) alors que les coûts des améliorations ne dépendent que de leur niveau : en zone avancée, elles deviennent quasi gratuites, et chaque niveau acheté multiplie encore le revenu.
2. Les paliers ×2 rétroactifs donnent ×16 d'un coup au niveau 100.
3. La Chance sans plafond fait des Mythiques (×1 500) un tirage courant.
4. Les automatisations (+ leurs niveaux) s'additionnent à tout le reste.

Même en corrigeant les points 2 et 3 et en réduisant les multiplicateurs de zone, la simulation atteint le Lac cosmique en 30 à 60 min. **La structure du prompt est bonne, mais les nombres devront être recalibrés.**

**Méthode proposée** : à l'étape 4a, j'écris la simulation en GDScript (avec les vraies formules du jeu, lancée en headless), et j'ajuste les coûts de zones, les multiplicateurs, la croissance des coûts et la puissance des automatisations jusqu'à tenir la colonne « Cible ». **Fait pour l'étang avec l'automatisation** (calcul en Python, pas la simulation GDScript) : aides à 500, 3 K, 60 K, 3 M et 200 M, +40 % par niveau ; 100 M gagnés vers 2 h 40. Les zones seront recalculées à leur arrivée. Les mécaniques ne changent pas, seulement les chiffres. Les tableaux du PROMPT.md seront mis à jour avec les valeurs retenues.

## 6. Risques

| Risque | Impact | Parade |
|---|---|---|
| Économie déséquilibrée (§5) | Jeu fini en quelques minutes | Simulation headless + recalibrage à l'étape 4a, refait à chaque grande étape |
| Volume de contenu (168 espèces, 10 zones, 10 boss…) | Temps de développement énorme | Poissons générés par code à partir de paramètres (forme, nageoires, motifs), décors par kits réutilisables ; données en .tres |
| Qualité visuelle sans assets externes | Rendu « programmeur » | Étape 2 dédiée ; générateurs de meshes biseautés + palette stricte ; validation par captures |
| 60 FPS sur GPU intégré avec Forward+, MSAA 4x, SSAO, ombres | Saccades | MultiMesh pour herbe et bancs, pooling des effets, réglage « qualité graphique » qui coupe SSAO / ombres |
| Sensations de la boucle | Priorité n°1 du prompt | Étape 3 sans progression, réglages exposés pour itérer vite |
| Probabilités ultra-rares | Tests longs, bugs invisibles | Tirage testé sur 10 M en headless ; commandes de débogage pour forcer les raretés |
| Sauvegarde corrompue | Perte de progression | Écriture dans un fichier temporaire puis renommage, copie de secours, numéro de version + migrations |
| Sons sans assets | Audio pauvre | Sons générés (AudioStreamWAV synthétisés) ; emplacements remplaçables par des fichiers libres de droits |

## 7. Étape suivante : le diorama de l'étang

Ce que tu verras : la scène de l'étang en vue 3/4 (eau stylisée avec écume, nénuphars, rive, arbres, rochers), le pêcheur low-poly avec sa canne et sa respiration, 3 poissons posés ou nageant, lumière et brouillard définitifs. Pas encore de gameplay. Tu valides (ou corriges) le style avant que je construise la boucle de pêche.
