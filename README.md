# Jeu de pêche incrémental 3D (Godot 4.8)

Cahier des charges : [PROMPT.md](PROMPT.md) · Plan : [PLAN.md](PLAN.md)

## État actuel : étape 5 (3e partie), automatisation

**Aides automatiques** (Tab, onglet « Flotte et vente » ; données dans `resources/automation/`)

| Aide | Prix | Rythme au niveau 1 | Dans le décor |
|---|---|---|---|
| Pêcheur engagé | 500 | 1 prise / 15 s | un vieux pêcheur sur son radeau |
| Moulinet auto | 3 K | 1 prise / 12 s | ta canne de rechange sur un trépied, au bout du ponton ; elle pêche dès que tu ne pêches pas |
| Nasse | 60 K | 1 prise / 10 s | un panier flottant près de la rive |
| Bateau | 3 M | 1 prise / 3 s | un petit chalutier en tournée |
| Drone | 200 M | 1 prise / s | un drone qui plonge son panier |

- Chaque niveau coûte 40 % de plus et accélère l'aide ; gain doublé aux niveaux 10, 25 et 50 (niveau maximal).
- Les aides n'ont que la moitié du bonus de Chance. Leurs prises comptent pour l'Aquapédia et la pitié, pas pour le combo ni pour les objectifs « attraper ».
- **Vivier** : 40 places au départ, +20 par niveau (300 pièces, +20 % par niveau). Plein, les aides attendent. Il se vend au comptoir. Son contenu et le gain moyen par seconde sont affichés en haut.
- **Vente rapide** (10 K) : touche **R** pour vendre de partout. **Vente automatique** (250 K) : les raretés choisies se vendent dès la prise ; les poissons mutants que tu pêches sont toujours gardés.
- **Absence** : les aides travaillent à moitié, 8 h au plus. Les prises attendent dans le vivier (il peut déborder) et un écran de retour fait le bilan. Rien si l'horloge a reculé.
- Règles dans `economy_manager.gd`, décor dans `fleet_view.gd`, écran de retour dans `welcome_panel.gd`.

**Pas encore essayé dans Godot** : toute cette partie, ainsi que le cycle jour-nuit, le matériel visible, les motifs des poissons et le repli des objectifs. Les prix viennent d'un calcul à part, pas d'une partie jouée.

## Raretés et collection (étape 5, 2e partie)

**Raretés**
- **16 espèces dans l'étang** : 4 communes (gardon, rotengle, ablette, goujon), 3 peu communes (perche, tanche, brème), 3 rares (brochet, carpe commune, sandre), 2 épiques (carpe miroir, silure), 1 légendaire (carpe koï), 1 mythique (brochet roi), 1 ancestrale et 1 céleste (verrouillées jusqu'aux 1er et 3e prestiges).
- **Tirage** : le rang d'abord (Commun 60 %, Peu commun 25 %, Rare 10 %, Épique 4 %, Légendaire 0,9 %, Mythique 0,09 %…), puis l'espèce. Un rang verrouillé reverse sa chance au Commun. Chaque spot a ses affinités : le rocher favorise perche, goujon, sandre et silure ; la roselière, rotengle, tanche, brochet et carpe miroir.
- **Chance** : nouvelle amélioration (+2 % par niveau, sans palier, plafond +300 %), plus +10 % sur un lancer parfait. Elle multiplie les poids de Rare et au-dessus, puis tout est renormalisé.
- **Triple pitié** : Légendaire ou mieux garanti à la 150e prise sans en avoir, Mythique à la 1 500e, Ancestral à la 15 000e (une fois ce rang débloqué). Jauges en bas à droite.
- **Mutations** : Doré 1,5 % (×3), Géant 1 % (×2, plus grand), Albinos 0,3 % (×5), Phosphorescent 0,15 % (×8), Cristal 0,04 % (×20), Cosmique 0,01 % (×50). Chacune a son apparence (satiné, lumineux…). Les mutations de météo (Gelé, Électrique…) sont prêtes et arriveront avec la météo.
- **Présentation** plus longue pour les grandes raretés (1,5 s Rare, 2 s Épique, 3 s Légendaire, 4 s Mythique), halo coloré et carillon propre à chaque palier.

**Aquapédia (touche C)**
- Fiche par espèce : portrait, nombre de prises, record de taille, rang Bronze, Argent, Or ou Diamant, et vraie probabilité (au spot où l'on pêche, sinon moyenne de l'étang).
- Seuils : 1, 10, 50, 250 prises (Commun à Rare) ; 1, 5, 25, 100 (Épique, Légendaire) ; 1, 3, 10, 30 (Mythique, Ancestral).
- Chaque rang donne +0,5 % de valeur à toutes les prises ; une page complète (espèces accessibles), +5 %.
- Espèces inconnues en silhouette « ??? ».

Pas encore là : nouvelles zones, prestige (suite de l'étape 5), coffres repêchés (avec les reliques).

## Rendu de l'étang

- **Lumière** : AgX, puis saturation et contraste rendus après coup (`lighting_rig.gd`). Ciel peint par `shaders/sky.gdshader`, gros nuages qui tournent lentement autour de la vallée.
- **Eau** (`shaders/water.gdshader`) : trois teintes selon la profondeur, facettes, maille de lumière sur les hauts-fonds, vaguelettes en travers du regard, éclats (réduits par « Réduire les flashs »), écume qui vient mourir sur la rive.
- **Herbe** (`grass_field.gd`, `shaders/grass.gdshader`) : des carrés de touffes suivent la caméra, le coût ne dépend pas de la taille de la carte. Chaque touffe prend la hauteur et la teinte du sol, et se couche sous les pas.
- **Sol** (`shaders/ground.gdshader`) : sable de la rive et sentier peints avec un bord net. Le sentier fait le tour de l'étang et relie les trois spots, le comptoir et la cabane ; fleurs en nappes.
- **Végétation** (`pond_zone.gd`) : feuillus (quelques-uns dorés), sapins dentelés, bosquets de bouleaux, saules pleureurs près de l'eau, souches et troncs couchés, galets. Les arbres sont découpés en secteurs : ceux qui sont hors champ ne sont pas dessinés.
- **Lieux marquants** (`pond_decor.gd`) : cabane fumante en face du grand ponton, barque amarrée et barque tirée au sec, clôtures, lanternes, bancs. Chaque spot a son identité : barque et bouée au ponton, feu de camp et cairn au rocher, roselière dense et saules au petit ponton.
- **Vie** (`pond_life.gd`, maillages dans `critter_meshes.gd`) : famille de canards, héron qui change de poste quand on l'approche, grenouilles qui plongent, passereaux qui s'envolent du sentier, vol d'oiseaux au loin, papillons près des fleurs, libellules au bord de l'eau, pollen et feuilles. Décoratif : aucun effet sur la pêche. Coassements et plongeons suivent le volume « Ambiance ».
- **Moment de la journée** (`day_cycle.gd`) : cycle d'environ un quart d'heure, qui commence en fin de matinée. Le soleil se couche derrière la cabane, face au grand ponton ; la nuit, lune, étoiles, lanternes, feu de camp, lucioles et grillons. Réglage dans Options > Affichage (Cycle, Matin, Jour, Soir, Nuit). Aucun effet sur la pêche. Les couleurs de chaque moment sont dans `_build_keys`, l'heure n'est pas sauvegardée.
- **Placer un nouvel élément** : `zone.reserve()` écarte le décor aléatoire, `zone.block()` bloque le passage, `zone.clear_grass()` retire l'herbe. Un test vérifie que tout reste accessible à pied.

## Comptoir, économie et sauvegarde (étape 5, 1re partie)

**Économie**
- **Or** en haut à gauche. Les grands nombres s'écrivent 1,25 K, 3,4 M, puis B, T, aa, ab…
- **Bourriche** : 10 places au départ. Chaque prise y entre avec sa valeur. Quand elle est pleine, le poisson est relâché (la carte le dit) : il faut aller vendre.
- **Valeur d'une prise** : valeur de l'espèce × rareté × taille (×0,8 pour la plus petite, ×1,5 pour la plus grande) × bonus de canne × 1,25 si « Parfait » × combo.
- **Comptoir de l'étang**, près du ponton, avec son marchand : « E : Vendre ». Tout vendre, par rareté ou par espèce. L'étoile garde un poisson : il n'est jamais vendu.
- **Améliorations (Tab)**, accessibles partout, panneau repliable à droite : canne (valeur), bourriche (+2 places), appât (attente plus courte), ligne (zone verte plus large), moulinet (remontée plus rapide), hameçon (fenêtre de ferrage « Parfait » plus large). Achat ×1, ×10, ×100 ou Max. Le coût monte de 15 % par niveau. Aux niveaux 10, 25, 50 et 100, l'effet total double.
- **Matériel visible** (`gear_look.gd`, `creel_basket.gd`) : aux niveaux 10, 25, 50 et 100, chaque amélioration change d'allure. Canne (brins, ligatures, anneaux), moulinet (couleurs, puis double manivelle), fil, hameçon et appât sous le bouchon, trèfle au chapeau pour la Chance, bourriche d'osier posée près du pêcheur, qui grandit et se remplit avec les prises.
- **Motifs des poissons** (`fish_pattern.gd`) : barres de la perche, virgules du brochet, plaques de la koï, grandes écailles de la carpe miroir, marbrures du silure… Chaque forme est décrite une seule fois sur le flanc déplié, puis posée sur le modèle 3D et sur le portrait de l'Aquapédia. Réglages par espèce : `pattern`, `color_pattern` et `barbels` (barbillons) dans son fichier `.tres`.
- **Objectifs** à gauche : un pour tout de suite, un pour bientôt, un pour plus tard, avec une récompense en or. Après quelques secondes, seul le premier reste affiché ; les autres reviennent quand un objectif est rempli ou avec la boutique (Tab). Les premiers servent de tutoriel, puis ils continuent sans fin.

**Sauvegarde**
- Automatique toutes les 30 s, à l'entrée en jeu, au retour au menu et à la fermeture. « Continuer » reprend la partie ; « Nouvelle partie » demande confirmation si une sauvegarde existe.
- Écriture sûre : fichier temporaire relu, puis l'ancienne sauvegarde passe en copie de secours (`.bak`), utilisée si le fichier principal est abîmé.
- Fichier versionné (prêt pour les migrations). Une horloge reculée est détectée et n'apporte rien.
- **Options > Sauvegarde** : exporter (copie un texte dans le presse-papiers) ou importer (le colle).
- **Options > Affichage** : champ de vision de 40 à 80° (balade ; 17° de plus en 1re personne ; la pêche garde son cadrage) et réduction des flashs (aucun clignotement, halos et fondus adoucis).
- Emplacement : `%APPDATA%\Godot\app_userdata\<nom du projet>\sauvegarde.json`.

## Boucle de pêche (étape 4)

- **Trois spots** signalés par un panneau : le bout du ponton, le gros rocher plat et le petit ponton de la roselière. Chacun a ses propres chances d'espèces (le brochet est plus fréquent dans la roselière).
- **S'installer :** approche-toi d'un spot, « E : Pêcher ici » apparaît. Le pêcheur s'assoit, sort sa canne et la caméra passe en vue de pêche 3/4. **E** ou **Échap** pour se relever.
- **Lancer :** maintiens le clic gauche (ou Espace), la jauge fait des allers-retours ; relâche. La zone dorée (90 à 100 %) donne « Lancer parfait » : +10 % de chance sur les espèces plus rares.
- **Attendre :** 2 à 6 s. Petites touches sur le bouchon, l'ombre du poisson approche.
- **Ferrer :** le bouchon frémit (0,25 s, petit « tic »), puis plonge avec un « ! ». Clique dans les 0,8 s ; en moins de 0,35 s c'est « Parfait » (+25 % de valeur).
- **Combat :** maintiens pour tendre la ligne, relâche pour la détendre ; garde le curseur dans la zone verte pour faire avancer le poisson. Tension au maximum 0,5 s : la ligne casse ; à zéro 1,5 s : le poisson se décroche. La canne plie, la ligne rougit près de la casse.
- **Prise :** le poisson jaillit, fait un salto, se présente face à la caméra ; sa carte indique rareté, taille, poids, « Nouvelle espèce » ou « Record ». Un clic passe la présentation.
- **Combo :** +5 % par prise consécutive (jusqu'à ×2), remis à zéro sur un ferrage raté, une casse ou une fuite.
- **Première prise garantie :** attente de 2 s, gardon, combat court qui ne peut pas échouer.
- **Mise en scène des belles prises** (un clic la passe) : Rare, gerbe d'éclats ; Épique, ralenti, zoom et traînée ; Légendaire, colonne de lumière et ciel assombri ; Mythique, la caméra tourne autour du pêcheur et des ondes parcourent l'étang.
- **Ambiance** : vent, oiseaux, clapotis (plus fort près de l'eau) et bruits de pas selon le sol (planches, sable, herbe). Volumes séparés dans Options > Son.
- **Sons** doux générés par le jeu (lancer, plouf, touches, ferrage, moulinet, carillons de prise).

**Animations du pêcheur**
- **Marche et course** : les jambes sont animées par cinématique inverse. Les pieds restent posés au sol pendant l'appui et déroulent du talon à la pointe. Ils suivent aussi le relief.
- **Foulée de course** : cycle distinct de la marche, avec phase de vol, talon qui remonte, genou qui passe devant et pied qui se pose sous le corps. Coudes pliés à angle droit, poings fermés.
- **Demi-tour** : sur place, il pivote en pas, chaque pied restant planté pendant son appui.
- **Aucune traversée** : les bras contournent le buste, la tête, les jambes et la canne rangée. C'est vérifié par les tests, image par image, sur toutes les animations.
- **Mains et visage** : doigts articulés qui se ferment sur la canne, sourcils, moustache, bouche et pommettes mobiles (joie, surprise, effort, dépit…).
- **Réactions de pêche** : il brandit sa prise avant de la glisser dans la bourriche, lève le poing pour un poisson rare ou un record, hausse les épaules quand le poisson s'échappe. On peut relancer sans attendre la fin.
- **Gilet** : les pans s'écartent avec la course, les rebonds et les virages.
- **Le corps suit le mouvement** : le bassin se balance et le buste tourne à contre-sens. Le pêcheur se penche en courant ou en accélérant et s'incline dans les virages. Les bras ont un léger retard, à la manière d'un ressort, et la canne dans le dos rebondit.
- **Naturel** : le buste suit le bassin avec un léger retard, la tête et le buste anticipent les virages, il se penche en montée et se redresse en descente, il cligne des yeux et son chapeau oscille un peu.
- **Essoufflement** : après une course, il respire plus vite et plus fort.
- **Au repos** : il transfère son poids d'une jambe à l'autre, respire et regarde autour de lui.
- **Gestes d'attente** : au bout de quelques secondes sans bouger, il fait un geste au hasard. Il regarde sa montre, se gratte la barbe, ajuste son chapeau, scrute l'horizon la main en visière, s'étire, ou tape du pied les mains sur les hanches.
- **F : inspecter la canne** : la caméra passe de face.
  - Il dégaine la canne, la fait tournoyer, la lance en l'air et la rattrape.
  - D'un coup de poignet, les brins jaillissent un à un en claquant.
  - Il la présente à deux mains, la fait rouler, regarde la caméra avec un hochement de tête, puis la replie et la rengaine.
  - Bouger annule l'inspection en douceur.
- Marche à 2,3 m/s et course à 5 m/s (Maj), puis 8 m/s après environ deux secondes de course : la foulée s'allonge jusqu'à 5 m/s, ensuite ce sont les pas qui s'accélèrent. Réglages `sprint_speed`, `sprint_delay` et `sprint_rise` dans `player_controller.gd`.
- **Course ninja** : après 5 s de course sans s'arrêter, 14 m/s, buste penché et bras tendus en arrière (`ninja_speed`, `ninja_delay`, `ninja_rise`). Effets dans `dash_fx.gd` et `speed_lines.gdshader` : traits de vitesse, onde de choc au départ, traînées derrière les mains, poussière, vent et champ de vision élargi. L'option « réduire les flashs » retire l'onde et adoucit les traits.
- **Voyage rapide** (T, `travel_panel.gd`) : les trois spots, le comptoir et la cabane, depuis n'importe où en balade. Un nouveau lieu s'ajoute dans `PondZone.places`.

### Lancer

1. Ouvrir Godot 4.8, « Importer », choisir `project.godot` dans ce dossier.
2. Appuyer sur F5.

```powershell
& "C:\Users\lilia\Downloads\Godot_v4.8-stable_win64.exe" --path "C:\Users\lilia\Desktop\Jeu de peche"
```

### Commandes

| Touche | Action |
|---|---|
| ZQSD (AZERTY) ou WASD (QWERTY), ou flèches | se déplacer |
| Maj | courir ; en gardant la touche, le pêcheur prend de l'élan (de 5 à 8 m/s), puis passe en course ninja après 5 s (14 m/s) |
| T | voyage rapide : plan de l'étang, puis un clic ou le numéro du lieu |
| Souris | regarder |
| V | vue 1re / 3e personne |
| E | s'installer à un spot / se relever / vendre au comptoir |
| Tab | améliorations (ouvrir / fermer) |
| C | Aquapédia |
| R | vendre de partout (après l'achat de la vente rapide) |
| F | inspecter la canne |
| Clic gauche ou Espace | lancer (maintenir), ferrer, tendre la ligne (maintenir) |
| Échap | pause (en balade) ou se relever (en pêche) |
| H | masquer ou réafficher le rappel des touches (choix retenu) |
| F1 (au menu, débogage) | changer de point de vue |

### Tests de l'économie et de la sauvegarde

```powershell
& "C:\Users\lilia\Downloads\Godot_v4.8-stable_win64.exe" --headless --path "C:\Users\lilia\Desktop\Jeu de peche" res://tests/test_runner.tscn
```

Grands nombres, formules des améliorations, valeur des prises, bourriche et vente, objectifs, sauvegarde (aller-retour, fichier abîmé, export / import, horloge reculée, version inconnue, migration), table des raretés sur 10 millions de tirages, pitié (simulée sur 60 000 prises), mutations, Aquapédia. Environ 20 s. Les tests écrivent dans un dossier à part.

### Banc d'essai du pêcheur

```powershell
& "C:\Users\lilia\Downloads\Godot_v4.8-stable_win64.exe" --path "C:\Users\lilia\Desktop\Jeu de peche" res://tests/fisher_lab.tscn -- --sheet=run,walk --measure
```

`--sheet` enregistre une planche par animation dans `captures/lab_<nom>.png` ; `--measure` affiche la pire traversée bras-corps et le pire à-coup de chacune.

### Tests automatiques par captures

```powershell
& "C:\Users\lilia\Downloads\Godot_v4.8-stable_win64.exe" --path "C:\Users\lilia\Desktop\Jeu de peche" -- --auto=1.0:entrer,3.6:avancer,5.0:stop --shots=0.8:actuel,4.6:actuel
```

Actions possibles pour `--auto` : entrer, avancer, gauche, stop, vue, pause, menu, debout (pêcheur debout sans quitter le menu), pecher1 / pecher2 / pecher3 (s'installer à un spot), bot (le jeu pêche tout seul), lever, courir / marcher, inspecter, geste0 à geste5 (gestes d'attente), brandir / epaules / hourra (réactions), profil / face / cameranormale (caméra de contrôle sur le pêcheur), continuer, vendre / toutvendre / fermer (comptoir), boutique, or (+500), acheter (un niveau de canne), sauver, aquapedia, forcer_<rang> (ex. forcer_legendaire) et mutation_<id> (ex. mutation_dore) pour imposer les prochains tirages, normal pour revenir au hasard, prises_<n> (simule n prises), viderbourriche, attraper (prise immédiate), clic / declic, sanshud, plan_rive / plan_cabane / plan_comptoir / plan_camp / plan_prairie / plan_eau / plan_haut / plan_soleil / suivre_<animal> (canards, heron, grenouille, nenuphar, oiseau, mouettes, papillon, libellule) / heure_<h> (ex. heure_19.5, l'essai commence à 11 h) / cycle (laisse filer le temps) / materiel_<n> (toutes les améliorations au niveau n) / effrayer (tous les animaux s'enfuient) (cadres fixes pour comparer avant et après ; plan_fin pour revenir), mesure / finmesure (temps par image). Avec `--auto` ou `--shots`, la partie est sauvegardée dans `user://debug/` : la vraie sauvegarde n'est jamais touchée. Points de vue pour `--shots` : actuel, principal, pecheur, poissons, visage, canne, debout, dos. Les images vont dans `captures/`.

## Organisation

| Dossier | Contenu |
|---|---|
| `scenes/` | une scène par système (zone, éclairage, pêcheur, bouchon, ligne, menus, joueur) |
| `scripts/ui/` | thème (`ui_theme.gd` : couleurs, polices, boutons à relief, pastilles, touches), icônes dessinées en code (`ui_icon.gd`, aucune image), boutons à icône, HUD, boutique, comptoir, Aquapédia, menus, rappel des commandes |
| `scripts/player/` | déplacement et caméra de balade |
| `scripts/meshes/` | générateurs low-poly (formes biseautées, poissons) |
| `scripts/world/` | étang, eau, éclairage, comptoir et marchand |
| `scripts/fishing/` | pêcheur, bouchon, ligne, poissons, contrôleur de la boucle de pêche |
| `scripts/autoload/` | EventBus (signaux), GameState (état sauvegardé), EconomyManager (or, bourriche, améliorations, objectifs), SaveManager, AudioManager (sons générés) |
| `scripts/core/` | BigNumber (grands nombres), CatchTable (tirage des raretés, pitié, rangs de collection), touches |
| `scripts/data/` | raretés, mutations, améliorations, objectifs |
| `tests/` | tests sans affichage de l'économie et de la sauvegarde |
| `resources/` | palette centrale, données des poissons et des améliorations (.tres) |
| `shaders/` | ciel, eau, sol, herbe, balancement au vent |

## Problèmes connus et pistes d'amélioration

**À vérifier / risques**
- Inspection en 1re personne : la canne peut traverser la caméra pendant le moulinet.
- La canne déployée (~2 m) ne tient pas compte du décor (arbres, poteaux, ponton).
- Possible « pas fantôme » après une téléportation (fondu, chargement).
- Marche à 2,3 m/s peut paraître lente sur une grande carte : à juger en jeu.
- Coût de l'anti-traversée à surveiller si d'autres personnages réutilisent le squelette.
- ~~Gestes d'attente actifs en 1re personne~~ (corrigé).
- Exclure `captures/` de l'export.

**Gameplay / confort**
- Options : touches réassignables, mode daltonien.
- Support manette et vibrations ; repères visuels pour jouer sans le son.
- Musique calme par zone.

**Technique**
- Fluidité du rendu (herbe, eau) mesurée seulement sur une RTX 2080 Ti : à vérifier sur un GPU intégré.
- Découper `fisher.gd` (locomotion, gestes, inspection) ; les pièces du corps sont déjà dans `fisher_body.gd`.
- Transformer les scénarios `--auto` en tests de non-régression.
- Exposer les réglages avec `@export` ; niveaux de détail et options graphiques.
- Remplacer à terme les sons générés par de vrais fichiers audio.
