# Plan de la refonte : de l'incrémental au rogue-lite

Référence : [PROMPT.md](PROMPT.md) (v4). Moteur : Godot 4.8 stable.

Le code actuel (étapes 1 à 5 de l'incrémental) reste la base : pêcheur, boucle de pêche, rendu de l'étang, raretés, mutations, Aquapédia, interface et sauvegarde sont repris. Ce document liste ce qui est gardé, transformé ou supprimé, fichier par fichier, puis l'ordre des travaux.

---

## 1. Inventaire : garder, transformer, supprimer

### Gardé tel quel (ou presque)

| Élément | Fichiers |
|---|---|
| Pêcheur, animations, inspection de la canne | `scripts/fishing/fisher.gd`, `fisher_body.gd`, `scenes/fishing/fisher.tscn` |
| Bouchon, ligne, poissons 3D, motifs | `bobber.gd`, `fishing_line.gd`, `fish_actor.gd`, `scripts/meshes/*` |
| Déplacement, caméra, course | `scripts/player/player_controller.gd`, `scripts/camera/diorama_camera.gd`, `scripts/fx/dash_fx.gd` |
| Rendu : eau, ciel, herbe, sol, lumière, jour-nuit, faune | `shaders/*`, `scripts/world/water_surface.gd`, `grass_field.gd`, `lighting_rig.gd`, `day_cycle.gd`, `pond_life.gd` |
| Mise en scène des prises, effets | `scripts/fx/catch_show.gd`, `splash.gd`, `ripple.gd` |
| Thème, icônes, menus principal / pause / options | `scripts/ui/ui_theme.gd`, `ui_icon.gd`, `icon_button.gd`, `main_menu.gd`, `pause_menu.gd`, `options_panel.gd`, `controls_hint.gd` |
| Grands nombres, palette, touches, options | `scripts/core/big_number.gd`, `palette.gd`, `input_setup.gd`, `game_options.gd` |
| Audio généré | `scripts/autoload/audio_manager.gd` (ajouter : musique de manche boss, montée près du quota) |
| Matériel visible | `scripts/fishing/gear_look.gd` (suit les niveaux de la run au lieu des niveaux permanents) |

### Transformé

| Élément | Aujourd'hui | Demain | Fichiers |
|---|---|---|---|
| Économie | or permanent, améliorations permanentes, bourriche, vente | or de run, quota prélevé en fin de manche, améliorations remises à zéro | `economy_manager.gd` → scindé en `run_state.gd` (autoload) + `shop.gd` |
| État de jeu | une seule partie qui grandit | méta (perles, talents, déblocages, Aquapédia, défis) + run en cours | `game_state.gd`, nouveau `run_state.gd` |
| Sauvegarde | une partie, gains hors ligne, horloge reculée | deux blocs : méta et run (début de manche) ; plus de contrôle d'horloge | `save_manager.gd` (nouvelle version de fichier, l'ancienne sauvegarde n'est pas migrée) |
| Contrôleur de pêche | lancers illimités, prise → bourriche | décompte des lancers, prise → or + quota, échec = lancer perdu, première prise de run garantie | `fishing_controller.gd` |
| Tirage des prises | 10 rangs, triple pitié, rangs verrouillés par prestige | 6 rangs, sans pitié ; modificateurs des objets, talents et règles de boss | `scripts/core/catch_table.gd`, `scripts/data/rarities.gd` |
| Mutations | permanentes + météo prévue | permanentes + de circonstance par zone ; cumul via objets | `scripts/data/mutations.gd` |
| Améliorations | coût ×1,15, achats ×10/×100/max, paliers ×2 | achetées au marchand, coût croissant dans la run, pas de grands paliers | `upgrade_data.gd`, `resources/upgrades/*.tres` (retirer `bourriche.tres`) |
| Comptoir de l'étang | vente des prises | étal du marchand entre deux manches | `scripts/world/market_stand.gd`, `scripts/ui/sell_panel.gd` → `shop_panel.gd` |
| HUD | or, revenu/s, bourriche, vivier, objectifs, jauges de pitié | zone et manche, quota, or, lancers restants, objets | `scripts/ui/economy_hud.gd` → `run_hud.gd`, `fishing_hud.gd` |
| Aquapédia | bonus de valeur par rang | conservée entre runs ; rangs → déblocages et perles ; seuils abaissés ; pages par zone | `scripts/ui/aquapedia_panel.gd`, `catch_table.gd` |
| Objectifs | tutoriel puis objectifs sans fin | défis de méta au tableau du village ; tutoriel intégré à la 1re manche | `scripts/data/objectives.gd` supprimé → `resources/challenges/` ✅ |
| Étang | zone unique avec comptoir et cabane | village (talents, cabane, musée, défis, atelier, départ) autour de la mare ; zone 1 de la run | `scripts/world/pond_zone.gd`, `pond_decor.gd` |
| Voyage rapide | spots, comptoir, cabane | lieux du village ; en run, spots de la zone | `scripts/ui/travel_panel.gd` |
| Mise en scène | jusqu'à Mythique, prévue jusqu'à Secret | jusqu'à Mythique + scène de boss | `catch_show.gd` |
| Espèces de l'étang | 16 dont dipneuste (Ancestral) et carpe étoilée (Céleste) | 14 + un boss ; les deux espèces retirées sont gardées pour les zones à débloquer | `resources/fish/etang/*.tres` |

### Supprimé

| Élément | Fichiers |
|---|---|
| Aides automatiques (pêcheur engagé, moulinet auto, nasse, bateau, drone) et leur décor | `scripts/world/fleet_view.gd`, `resources/automation/*.tres`, code `helper_*`, `_run_automation`, `auto_income` dans `economy_manager.gd` |
| Vivier, vente rapide, vente automatique | `resources/automation/vivier.tres`, `vente_rapide.tres`, `vente_auto.tres`, touche R |
| Gains hors ligne, écran de retour | `scripts/ui/welcome_panel.gd`, `collect_offline` |
| Bourriche (limite, panier près du pêcheur) | `scripts/fishing/creel_basket.gd`, `resources/upgrades/bourriche.tres` |
| Triple pitié et ses jauges | `catch_table.gd`, `fishing_hud.gd` / `economy_hud.gd` |
| Rangs Ancestral, Céleste, Primordial, Secret | `rarities.gd`, `catch_show.gd` |
| Revenu par seconde, achats ×10 / ×100 / max | `economy_hud.gd`, `economy_manager.gd` |
| Tests liés à ces systèmes | `tests/test_runner.gd` (automatisation, hors ligne, pitié, bourriche) ; commandes `--auto` : vendre, toutvendre, viderbourriche, prises_<n> à revoir |

### Nouveau

| Élément | Fichiers prévus |
|---|---|
| État de la run (graine, zone, manche, lancers, or, quota, objets) | `scripts/autoload/run_state.gd` ✅ (sans zones ni objets) |
| Déroulé des manches, règles de boss | `scripts/run/round_controller.gd`, `scripts/run/boss_rules.gd` |
| Marchand de manche | règles dans `scripts/autoload/run_state.gd`, panneau `scripts/ui/shop_panel.gd` ✅ |
| Objets à effet | `scripts/data/item_data.gd`, `resources/items/*.tres` ✅ (effets lus par `RunState.effect()`) |
| Méta (perles, talents, déblocages, défis, pêcheurs) | `scripts/autoload/meta_manager.gd`, conditions dans `scripts/core/conditions.gd` ✅ |
| Talents | `scripts/data/talent_data.gd`, `resources/talents/*.tres` ✅ |
| Pêcheurs de départ | `scripts/data/fisher_data.gd`, `resources/fishers/*.tres` ✅ |
| Défis et déblocages | `scripts/data/challenge_data.gd`, `resources/challenges/*.tres`, champ `unlock` des objets et des pêcheurs ✅ |
| Lieux du village et leurs panneaux | `scripts/world/village_places.gd` (bâtiments), `scripts/ui/village_panel.gd` (un panneau, une page par lieu : talents, cabane, défis, atelier, départ) ✅ |
| Zones de run | `scripts/data/zone_data.gd`, `resources/zones/*.tres`, une scène par zone |
| Boss | ✅ zones 1 et 2 : `boss.tres` de chaque carte, tanière dans `resources/descent/`, offrande dans `fishing_controller.gd`, mise en scène dans `scripts/fx/boss_stage.gd` |
| Écrans de fin de manche et de run | `scripts/ui/run_panel.gd` ✅ |
| Simulation d'équilibrage | `tests/run_sim.gd` (runs complètes en headless) |

## 2. Formules (premières valeurs, à recaler par simulation)

**Quota** : `quota(m) = 60 × 1,6^(m−1)` pour la manche m (1 à 16), avec un facteur ×1,3 en manche boss. Le pêcheur de départ et les talents peuvent le modifier.

**Fin de manche** : `or ← or + 3 × lancers_restants`, puis si `or < quota` → défaite, sinon `or ← or − quota`.

**Valeur d'une prise** :
`valeur = espèce × rareté × mutation × taille(0,8–1,5) × (1 + canne) × objets × talents × (1,25 si Parfait) × combo`, avec `combo = min(2 ; 1 + 0,05 × prises_consécutives)`. La valeur de base des espèces monte avec la zone pour suivre les quotas.

**Améliorations au marchand** : `prix(n) = base × 1,5^n`, n = nombre déjà acheté dans la run.

**Relance** : 5 or, +2 à chaque relance de la même visite. **Lancer en plus** : 8 or, +50 % par achat dans la run.

**Tirage de rareté** : poids de base ; `chance = améliorations + objets + talents (+0,10 si lancer 90–100 %)` ; rangs Rare et au-dessus × (1 + chance), puis normalisation. Pas de pitié.

**Perles** : `1 par manche gagnée + 3 par boss vaincu + 10 si victoire`.

## 3. Ordre des travaux

1. ✅ **Nettoyage** : suppressions de la section « Supprimé » ; le jeu se lance toujours, on pêche sans fin à l'étang.
2. ✅ **Run minimale** : `run_state`, manches, lancers, quota, défaite / victoire sur 2 manches à l'étang, récapitulatif. (Tests sans affichage et captures OpenGL : bilan de manche, quota atteint, manche boss.)
3. ✅ **Marchand** : améliorations remises à zéro, lancers, relance, 10 premiers objets. (Run provisoire de 4 manches, étal atteint à pied. Tests et captures OpenGL de l'étal.)
4. ✅ **Village et méta** : lieux autour de la mare, perles, arbre de talents (3 branches × 8), Aquapédia conservée, 2 pêcheurs de départ, défis, déblocages par conditions. (Tests et captures OpenGL : village, arbre des talents, Aquapédia. Pas encore vus en capture : cabane, défis, atelier, récapitulatif de fin de run.)
- ✅ **Combats par espèce, bouchon lumineux, luminosité** (hors étapes, à la demande) : neuf façons de se battre, bouchon à antenne lumineuse, réglage de luminosité, caméra de combat qui garde la silhouette dans le cadre. (Écrit, jamais lancé : ni tests ni captures ; sur la branche `main-ysjg6h`, pas encore dans `main`.)
- ✅ **Ambiance nocturne** (hors étapes, à la demande) : nuit sans fin, silhouette colossale dans le ciel qui réagit à la manche, sons graves, interface sombre. (Tests et captures OpenGL ; pas encore vu en Vulkan ni sur une vraie machine.)
- ✅ **Interface refaite** (hors étapes, à la demande, 23/12/2026) : « le registre du passeur », tous les écrans, choix au clavier partout, portraits réels dans l'Aquapédia.
- ✅ **La descente, pêche du jeu** (23/12/2026) : remplace attente, ferrage et combat ; sept zones sous chaque carte.
- ✅ **Visuels de la descente et des multiplicateurs** (23/12/2026) : parois peintes et sculptées, lumière propre à chaque zone, présences, yeux du Guetteur, effets plein écran.
- ✅ **Règles des yeux du Guetteur** (23/12/2026) : valeur selon la zone et la descente, quatre yeux spéciaux, trois objets.
- ✅ **Zones de la descente refaites en lieux sculptés** (24/12/2026) : les 14 zones des deux cartes, et des bancs de poissons réalistes.
- ✅ **Traversée entre l'Étang et la Rivière** (24/12/2026) : une vraie séquence en barque, dans les deux sens.
- ✅ **Profondeurs** (24/12/2026) : sept zones de plus par carte (28 en tout, fond à 192 m), Ligne de crin noir, yeux dorés.
- ✅ **Poissons resculptés et espèces des profondeurs** (24/12/2026) : les 28 espèces connues et les deux boss refaits, 28 nouvelles espèces (deux par zone profonde), nouvel atelier `tools/poissons/`.
- ✅ **Refonte 3D terminée** (24/12/2026) : sol lisse et peint, fleurs des champs, bouchon, hameçons, appâts, canne, moulinet, bourriche, offrande, cordages, perles, feu de camp.
- ✅ **Pêcheur resculpté et animations reprises** (24/12/2026) : maillage souple, vrais plis, barbe en mèches ; regard, repos, gestes et vêtements plus naturels. Nouvel atelier `tools/pecheur/`.
- ✅ **Remontée refaite** (24/12/2026) : quinze raretés, 28 choses arrachées au fond (une par zone et par carte), et la main du Guetteur au dernier degré. Nouvel atelier `tools/tresors/`.
- ✅ **Ombre de poisson** (24/12/2026) : elle sort la première, chaque chose arrachée la transforme, et sa peau se déchire sur la vraie prise.
- ⏳ **Équilibrer les profondeurs** en jouant : prix du crin noir, risque, or des yeux dorés, valeur des nouvelles espèces.
- ⏳ **À concevoir ensemble ensuite** : plus de zones, profondeurs réservées à certains objets.
5. **Zones et boss**, une par une. ⏳ En cours : **zone 1, l'Étang** : ambiance « folklore inquiétant » écrite (`folk_decor.gd` : effigies, totems, autels, cercle de pierres, séchoirs, poupées pendues, barques à bougie, brume, silhouette qui guette, têtes qui se tournent, bruitages). Après le premier essai du joueur : carte garnie (hameau abandonné et chapelle, ferme, cimetière, arbres morts, calvaires, gibets… `hamlet_decor.gd`), épouvantails éparpillés sur toute la carte, faune de nuit (corbeaux, chouettes, chauves-souris, canards noirs, feux follets), comptoir refait, tableau des défis replacé et solide. Écrit, jamais lancé. Personnage refait en vieux pêcheur de nuit (habillage détaillé, lanterne au dos). Jeux de lumière refaits (couleurs du monde en nuit, hameaux lisibles, eau trouble, lampes faibles et vacillantes), vérifiés en captures qualité Basse ; tests au vert (651). Clair de lune sur toute la carte (lune plus haute et argentée, brume éclairée, chemin de lune sur l'eau), vérifié en captures qualité Basse. Phares rouges de la silhouette (deux faisceaux qui partent de ses yeux, balaient lentement la carte, se posent sur le bouchon pendant une touche), vérifiés en captures Vulkan qualité Basse. Effets de lumière améliorés (halos autour de chaque source, lampes plus lisibles, clair de lune plus modelé, reflet des yeux de la silhouette sur l'étang), vérifiés en captures Vulkan qualité Basse. Boss de la zone 1, **la Vieille Mère** (offrande, combat en 3 phases avec mise en scène, présentation, carte d'Aquapédia), vérifié par les tests (673) et en captures Vulkan qualité Basse. En attente du retour du joueur sur le personnage, la lumière et le boss. Zone 1 validée par le joueur (« passe à la zone 2 si tout va bien »). ✅ **Zone 2, la Rivière** : nouvelle carte atteinte en barque après 1-B, 14 espèces, courant (dérive du bouchon, ligne tendue au combat, ×2 en manche boss), folklore des lavandières de nuit (lavoir, linceuls, moulin à la roue inversée, pont rompu des noyés et ex-voto, lavandières qui s'effacent, battoirs), boss **le Passeur** (esturgeon cuirassé, lanterne au museau, pièces de cuivre ; phase 3 il remonte le courant). Vérifié par les tests (842) et en captures Vulkan qualité Basse ; son et jeu à la main pas encore vérifiés. ✅ **Audit visuel, lot lisibilité** : rayons du Guetteur discrets quand ils balaient (plein rouge quand ils visent), bâtiments lisibles de nuit (matériau `MASONRY`), lanterne du Passeur ambre, menu et petites étiquettes plus contrastés, carte du village masquée sous les panneaux ; vérifié par les tests (845) et en captures Vulkan qualité Basse. ✅ **Lot 2, terrain et décor** : sol peint par plaques, touffes et grain, sentier à ornières, cailloux et flaques, brume qui s'efface près de la caméra, fourrés sur le sol nu ; vérifié par les tests (847) et en captures Vulkan qualité Basse. ✅ **Refonte 3D des deux cartes** terminée (folklore, personnages, animaux) et **carte garnie** : abords de chaque lieu, quatre lieux nouveaux à l'étang, hameau des passeurs à la Rivière, prés clos, sous-bois ; vérifié par les tests (920) et en captures en qualité Moyenne. Reste de l'audit : panneaux talents et Aquapédia (lot 3). Suivant : zone 3, la Mangrove (la run passera à 6 manches).
6. **Contenu et finitions**, puis équilibrage par `run_sim.gd`.

## 4. Risques

| Risque | Parade |
|---|---|
| Quotas mal réglés (run trop facile ou injouable) | Simulation de runs en headless dès l'étape 2, ajustée à chaque zone |
| Objets qui cassent le jeu en se combinant | Effets décrits par données, ordre d'application fixe (additifs puis multiplicateurs), tests par paires |
| 8 zones à produire (décor, espèces, boss) | Réutiliser les générateurs de l'étang (`pond_zone.gd`) par kits de décor ; espèces générées par paramètres |
| Run trop longue pour un rogue-lite | Mesurer la durée réelle d'une manche, ajuster le nombre de lancers |
| Ancienne sauvegarde incompatible | Nouvelle version de fichier ; l'ancienne est ignorée (le jeu n'est pas publié) |
