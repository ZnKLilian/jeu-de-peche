# Rogue-lite de pêche 3D (Godot 4.8)

Cahier des charges : [PROMPT.md](PROMPT.md) · Plan : [PLAN.md](PLAN.md) · Consignes de travail : [CLAUDE.md](CLAUDE.md)

## Reprendre le travail

1. **Où on en est** : étapes 1 à 4 de la refonte faites, ambiance nocturne, zone 1 (l'Étang) avec son boss, la Vieille Mère, et **zone 2 (la Rivière)** : nouvelle carte atteinte en barque, 14 espèces, courant, folklore des lavandières de nuit et son boss, **le Passeur**. Tests sans affichage : 847 vérifications, aucun échec (Godot 4.8, dans le cloud). Captures Vulkan en qualité Basse (sans carte graphique réelle ni son).
2. **Ce qu'il faut faire d'abord** : jouer en vrai (Vulkan, son) une run complète : étang (1-A, 1-B et la Vieille Mère), voyage en barque, Rivière (2-A, 2-B et le Passeur) ; vérifier le courant (dérive du bouchon, combat), les lavandières et les battoirs au son.
3. **Étape en cours** : 5, les zones et les boss : zones 1 et 2 écrites ; la run fait encore 4 manches (deux zones) en attendant les zones 3 à 8 (voir [PLAN.md](PLAN.md), « Ordre des travaux »).
4. **Décisions déjà prises** : dans [PROMPT.md](PROMPT.md), « Journal des modifications v3 → v4 » (validées, et choix par défaut à contester).
5. **Version de Godot : 4.8 stable** (fixée dans `project.godot`). Ne pas ouvrir le projet avec une version plus ancienne : la 4.7 réécrit `config/features` et peut ne pas connaître certaines API.

Plusieurs scripts récents n'ont pas encore leur fichier `.uid` (`run_state.gd`, `run_panel.gd`, `shop_panel.gd`, `item_data.gd`, et ceux de l'étape 4 : `meta_manager.gd`, `conditions.gd`, `talent_data.gd`, `fisher_data.gd`, `challenge_data.gd`, `village_places.gd`, `village_panel.gd`) : Godot les crée à la première ouverture du projet (à commiter ensuite).

## La pêche : la descente (dans le jeu depuis le 23/12/2026)

L'essai de descente à risque est devenu la pêche du jeu. L'attente, le ferrage et le combat de tension n'existent plus. Tout est dans `scripts/descent/` ; `FishingController` garde le lancer et compte les prises.

- **Un lancer** : maintenir puis relâcher (jauge). Dès que la ligne touche l'eau, on passe dessous. Un **lancer parfait** part de 8 m.
- **Descendre** (clic ou Espace) : chaque pression tire une issue (`descent_rules.gd`) : descend de 4 m, plonge ×2, accroche, remonte ou casse. Les cinq chances sont affichées. La casse monte avec la profondeur (10 % vers 20 m, 42 % au plus).
- **Frénésie** : dix descentes dans le même lancer ouvrent l'œil. Aucune casse pendant 6 s **ou six plongées** ; sans cette seconde limite, elle menait presque toujours au fond.
- **Remonter** (E ou clic droit) : les yeux du Guetteur s'ouvrent dans le ciel, un par zone entamée ; chacun porte un multiplicateur et leur produit est la chance (voir plus bas). Puis des forces de plus en plus grandes tirent la ligne selon le rang, et le poisson jaillit. Un rang modeste va vite, un beau rang prend son temps ; un clic accélère. Toucher le fond (192 m) oblige à remonter.
- **Casse** : lancer et série perdus.
- **Zones** (`resources/descent/etang.tres` et `riviere.tres`) : nom, couleurs, espèces et tanière du boss. Le rang tiré est ramené à ce que la zone peut donner. Étang : Roseaux, Vase, Barques noyées, Village noyé, Ossuaire, Racines, Gueule. Rivière : Courant, Lavoir englouti, Roues, Pont rompu, Barques du Passeur, Mur des noyés, Autre Rive. **Profondeurs** (champ `deep`, à partir de 96 m) — Étang : Gésier, Nacre, Sels, Nid, Grenier du Guetteur, Forêt renversée, Œil. Rivière : Jardins noyés, Registre, Péage, Cloches, Miroir, Fils, Source. **Ajouter une zone** : une ligne dans le `.tres`, et son décor dans `descent_set_pond.gd` ou `descent_set_river.gd`.
- **Boss** : l'offrande (R) l'appelle ; il attend à 28 m (la Vieille Mère) ou 36 m (le Passeur), avec 25 % de risque de casse en plus tant qu'il est là. L'atteindre suffit : il mord et on le remonte. Remonter avant ne le fait pas partir ; une casse, si.
- **Premier lancer de la run** : pas de casse avant 16 m, tant que rien n'est pêché.
- **Équilibrage** (simulé, `tests/test_runner.gd`) : en 1-A, sans matériel, s'arrêter à 24 m passe le quota dans 77 % des cas ; viser le fond, 10 %.
- **Profondeurs** : dès la huitième zone, chaque tirage casse la ligne à 80 %. La **Ligne de crin noir** (marchand, 16 or au départ) ramène ce risque à 28 %, divisé par la solidité de la ligne. La frénésie y reste sans casse. Les yeux y sont toujours dorés : +1 à l'or par zone, jusqu'à ×8. Pas encore réglé en jouant : seule la partie haute est simulée.
- **Lieux sculptés** (28 zones, refaites le 24/12/2026) : chaque zone est un vrai lieu vu en coupe ; tout y pousse, repose ou pend de quelque chose, et chacune fait sa propre lumière.
  - *Sculpture* : un script par lieu dans `tools/descente/` (nom du champ `place` : `roseaux.py`, `vase.py`, `source.py`…), avec `atelier.py` (volume, terrasses, racines, clarté calculée d'avance), `kit.py` et `gueule_kit.py` (petits modèles) ; lancés avec le Python de Blender (commande en tête de `roseaux.py`, 40 à 75 s par lieu). Écrit `assets/models/descente/<lieu>.glb` et `.json`, puis réimporter.
  - *Matières* : `tools/descente/matieres.py` (glaise, limon, mousse, écorce, caillou, ivoire, boue, sable, gravier, pavé, moellon, ossements, chair, marbre), avec les outils de `pinceaux.py`.
  - *Dans le jeu* : `descent_place.gd` charge le lieu ; `descent_set.gd` règle lumière, brume et caméra ; shaders `descent_sol`, `descent_plante`, `descent_surface`, `descent_rai`, `descent_lueur` et l'éclairage commun `descent_eau.gdshaderinc`. Réglages d'une zone dans le `.tres` : `place`, `span` (hauteur en paliers), `skin`, `glow`, `beat`, `breathe`, `rays`, `deep`.
  - *Bancs de poissons* : `descent_life.gd` et `descent_banc.gdshader` ; de vrais petits poissons qui ondulent, tournent ensemble et fuient la lanterne. Les poissons s'arrêtent à la berge (`room`).
  - *Présences* : une ombre géante par descente, noyés qui se tournent, griffes et tentacules quand la casse menace.
- **Quinze raretés** (`scripts/data/rarities.gd`, cotes dans `DescentRules.ODDS`) : Commun, Peu commun, Rare, Précieux, Épique, Fabuleux, Légendaire, Ancestral, Mythique, Englouti, Maudit, Spectral, Abyssal, Innommable, et « Du Guetteur » (1 sur 1 000 000 avant la chance). Une espèce a une rareté de naissance, qui monte avec la profondeur ; la chance de la remontée peut la rendre plus rare, jamais moins, et sa valeur suit. L'Aquapédia garde la meilleure rareté obtenue par espèce (`GameState.best_rarity`).
  - Or moyen par prise à l'Étang (simulé, sans matériel, avant → maintenant) : 13 → 18 à 8 m, 38 → 46 à 24 m, 143 → 157 à 48 m, 969 → 1 167 à 84 m. Les profondeurs paient beaucoup plus qu'avant (3 849 → 21 000 à 144 m) : à régler en jouant.
- **Remontée** (`haul_show.gd`, `haul_treasure.gd`, `resources/tresors/`) : après les yeux, la ligne arrache au fond **une chose par rareté**, de plus en plus énorme, une par zone et par carte (28 en tout) : de la nasse des Roseaux à l'œil du fond ; du tronc du Courant au cœur de la Source. Elle crève l'eau, résiste, cède, s'écrase plus loin et y flotte. Les premières défilent, les quatre dernières prennent leur temps ; dès le Légendaire la lumière monte du fond, dès l'Englouti l'eau tombe vers le haut.
  - **L'ombre de poisson** (`haul_shade.gd`, `haul_siphon.gd`, shaders `ombre*`) sort la première, au bout de la ligne : une silhouette générique, qui ne dit rien de la prise. Chaque chose pend sous elle et lui laisse **sa trace** (`trace` et `deed` dans `resources/tresors/`) : écailles, nageoires, côtes, dents, œil de nacre, sel sur le dos, doubles, fils de pantin… Elle grossit à chaque fois ; les marques couvent, puis se rallument toutes avant l'apparition. Sa peau se déchire alors sur le vrai poisson (`ombre_peau.gdshader`, même ondulation que `fish.gdshader`). **Purement visuel** : la prise est tirée avant. Planche : `art/descente/ombre.jpg`.
  - **Dernier degré : la main du Guetteur** (`watcher_hand.gd`). Plus rien ne tire ; il n'est plus derrière les montagnes ; les épaves sont aspirées, le lac devient noir et des yeux s'y ouvrent ; cinq doigts percent l'eau un à un, la paume se dresse, son œil s'ouvre, regarde le pêcheur, puis le joueur, et la main se referme sur l'image. L'ombre s'éteint, flotte au-dessus du gouffre, finit prise contre les doigts. La main se rouvre sur le poisson. Environ 17 s ; un clic accélère.
  - *Modèles* : `tools/tresors/` (voir son README), `shaders/tresor.gdshader` (eau qui ruisselle, lueurs). *Eau et gouffre* : `haul_fx.gd`, `couronne.gdshader`, `gouffre.gdshader`. Quatre sons nouveaux : battement, grondement, déchirure, souffle.
  - *Essais* : `--auto=…,pecher1,yeux_2,forcer_guetteur,plonge_3,dremonte` (ou `forcer_<rareté>`). À la Rivière : `3.0:manche_3`, puis `pecher1` après 20 s (la traversée dure 11 s). Planche : `art/descente/remontee.jpg`.
- **Traversée entre les deux cartes** (`voyage_show.gd`, `voyage_eau`, `voyage_ciel`, lieu `passage.py`) : 11 s en barque avec le Passeur, d'une berge à l'autre par un tunnel de cierges, sous les yeux du Guetteur ; saules côté étang, draps dans la brume côté rivière. Un clic l'abrège.
- **Yeux du Guetteur** (`haul_eyes.gd`, `sky_eye.gdshader`, `gaze_beam`, `sky_ring`) : le premier prend son temps, les derniers tombent en rafale. Plus le nombre est fort, plus l'œil est grand ; un ×4 ou un ×5 frappe l'écran et teinte le ciel.
- **Règles des yeux** (`eye_rules.gd` ; fourchettes dans les `.tres` des zones : `eye_min`, `eye_max`, `eye_special`) : un œil par zone entamée (ceux des profondeurs, toujours dorés, sur un second arc). Il s'ouvre à la valeur de sa zone, puis +1 pour une plongée ×2, +1 pour une zone traversée sans accroc (la dernière des profondeurs : en touchant le fond), −1 si la ligne a accroché ou est remontée, jamais sous ×1. Rien ne compte pendant la frénésie.
  - **Yeux spéciaux** (1 % en haut, 25 % au fond) : jumeau (copie le plus fort déjà ouvert), sang (×10, ferme un autre œil au hasard), doré (or ×2 ; deux dorés, ×3 ; vaut aussi pour un boss), aveugle (×1).
  - **Objets** : Collyre du passeur (plus de malus), Miroir terni (+15 % d'œil jumeau par zone), Aiguille rouillée (+8 % d'œil de sang par zone ; il vaut ×15 et ferme les deux plus faibles).
  - **Totaux simulés**, sans matériel : ×6 à 24 m, ×27 à 48 m, ×490 à 84 m ; plus de ×10 000 environ une fois sur cent au fond. Or moyen par lancer, comparé aux anciennes règles : −11 % à 12 m, −1 à −3 % de 24 à 36 m, +20 % à 84 m. Quotas inchangés.
- **Effets plein écran** (`screen_shock.gdshader`, `DescentUI.shock/haze/hush/slam/strain`) : passent derrière les chiffres ; très réduits avec l'option « réduire les éclairs ».
- **Planches** : `art/descente/zones_etang.jpg`, `zones_riviere.jpg` (de haut en bas, deux par ligne), `traversee.jpg`, `yeux_du_guetteur.jpg`, `yeux_speciaux.jpg`.
- **Essais** : `--auto=…,pecher1,plonge_8` (descente au palier 8), `yeux_23jsda5` (yeux imposés : chiffres, j(umeau), s(ang), d(oré), a(veugle)), `objet_<nom>`, `voyage_riviere`, `voyage_etang`, `dplus`, `dissue_<0-4>` (issue imposée), `dremonte`, `forcer_<rang>`, `touche_<lettre>`, `bot`.
- **Pas essayé** : une run entière jouée à la main, le son, la qualité Haute, l'équilibre des profondeurs, la nouvelle remontée d'un boss et sa fluidité. Fluidité (Moyenne, 1280×720) : Les Roseaux 26 ms par image ; les profondeurs coûtent à peu près autant (mesurées pendant qu'un autre programme occupait la carte graphique : à refaire au calme).

## Changement de cap : rogue-lite (refonte en cours)

Le jeu devient un **rogue-lite** : une run de 8 zones, deux manches par zone (normale puis boss), un quota d'or à tenir avec un nombre de lancers limité, un marchand entre les manches, et une méta-progression (perles, arbre de talents, Aquapédia, pêcheurs de départ, défis) au village autour de la mare. Cahier des charges : [PROMPT.md](PROMPT.md) v4 ; inventaire de ce qui est gardé, transformé ou supprimé : [PLAN.md](PLAN.md).

## Ambiance : nuit sans fin et silhouette dans le ciel

**Il fait toujours nuit, et quelque chose regarde.** L'ambiance est lourde et menaçante. Vérifié par les tests (583, aucun échec) et en captures OpenGL avec Godot 4.8 (sans carte graphique) : menu, village, vue de pêche avec menace faible et forte, combat, manche boss, talents, Aquapédia, pause, bilan de manche et marchand. Pas encore vu : en Vulkan, sur une vraie machine, et le son (pas de carte son ici).

- **Nuit sans fin** (`scripts/world/night_cycle.gd`) : il ne fait jamais jour. Lune pâle et voilée qui glisse très lentement, ambiance froide, brouillard proche (la rive d'en face se devine, les montagnes ne sont plus que des ombres), couleurs ternies. Lanternes, feu de camp, vitres et lucioles restent allumés. Le réglage « Moment de la journée » a disparu des options et du mod menu.
- **Le Guetteur** (`scripts/world/watcher_body.gd`, modèle `assets/models/guetteur.glb` produit par `tools/blockbench/guetteur.py`, placé par `sky_watcher.gd`) : un colosse qui ressemble à un ours sans en être un, dressé derrière les montagnes : bosse, oreilles rondes dont une déchirée, gueule fendue jusqu'aux joues, doigts trop longs posés sur la crête, arbres poussés sur le dos, et 26 yeux rouges sur la tête, le cou et le poitrail. Toujours à 520 m de la caméra, juste derrière la crête qu'il a devant lui. Quand on se tourne ailleurs, il ne se téléporte plus : il s'enfonce derrière la crête (2,6 s), change de place une fois caché, attend que le regard se pose, puis remonte lentement (4,2 s), les pattes d'abord ; son regard s'éteint et se rallume avec lui (`SkyWatcher.relocate`). Il respire, penche la tête, ouvre la gueule quand la menace monte ; ses yeux s'ouvrent un à un et clignent chacun à leur rythme. Il a sa propre brume (`watcher.gdshader`), celle de la carte l'effacerait. Triangles : environ 69 000.
- **L'air** (`scripts/world/atmosphere.gd`, `shaders/atmosphere.gdshader`) : un seul système pour la brume et le vent.
  - *Brume* en une passe sur toute l'image : une nappe qui suit le relief et que le vent déchire en bancs, une vapeur légère qui étage les lointains, la lune qui la blanchit, et les dix lampes les plus proches qui y font une boule de lumière. Au cimetière, au hameau et à la ferme, une couche basse rampe entre les tombes. Le premier plan reste net ; elle se referme quand la menace monte.
  - *Vent commun* : des rafales au hasard (paramètres globaux `rafale` et `derive`, déclarés dans `project.godot`) poussent la brume, courbent les arbres et l'herbe l'un après l'autre, emportent des feuilles et enflent dans le son.
  - *Vie* : poussières en suspension, papillons de nuit autour des lampes, fumée de cabane molle, léger débordement lumineux des lampes et des yeux (Moyenne et Haute), ciel sans trou noir, bords de l'image assombris.
  - Vérifié à l'étang en Moyenne (captures et film `art/ambiance/air.mp4`) et par les tests (912, aucun échec). Vue aussi à la Rivière. Pas vu : qualités Basse et Haute, première personne. Coût : quelques images par seconde. Essai : action `rafale`.
- **L'eau** (`shaders/water.gdshader`, `scripts/world/water_surface.gd`) : surface lisse que le vent ride par plaques (rafales comprises), à la place des facettes.
  - *Reflets de la scène* calculés dans l'image (canards, nénuphars, barque, arbres) : ce qui est hors de l'écran ne se reflète pas. 10 pas en Moyenne, 26 en Haute, aucun en Basse (ciel, lune et lampes restent).
  - *Lampes* : les 16 plus proches devant le joueur (`Atmosphere`) étirent chacune une traînée brisée par les rides, d'une rive à l'autre.
  - *Bord* : le fond se devine et se tord, filets de lumière, écume plus fine ; les ondes (`ripple.gd`) ont des bords fondus.
  - Une touffe de nénuphars est toujours posée à droite de chaque place de pêche (tirage à part dans `pond_zone.gd`).
  - Vérifié à l'étang et à la Rivière en Moyenne (captures, film `art/ambiance/eau.mp4`) et par les tests (912, aucun échec). Pas vu : qualités Basse et Haute, combat de boss (eau rouge).
- **Son regard** (`watcher_beams.gd`, `watcher_beam.gdshader`) : plus de cônes dessinés. La lumière est calculée dans l'épaisseur de la brume : diffuse en l'air, dense au ras de l'eau, avec des volutes. Il fixe un point quelques secondes puis glisse vers un autre ; tache au sol aux bords fondus. Vérifié en captures à l'étang (Moyenne) et par les tests (911, aucun échec) ; environ 25 images par seconde, comme avant. Pas vu : à la Rivière, pendant un combat de boss, en qualité Haute.
- **Elle réagit sans rien changer aux règles** : elle se dresse et ouvre des yeux à mesure que les lancers filent sans que le quota suive (`SkyWatcher.pressure`) ; ouvre grand les yeux et fixe le bouchon pendant une touche et le combat ; plisse les yeux quand un poisson s'échappe ; s'agite en manche boss ; se retire un peu quand le quota est tenu ; se penche, tous les yeux ouverts, sur une manche perdue. Au menu, elle reste tapie, les yeux mi-clos. Aucun chiffre de la partie ne dépend d'elle.
- **Vue de pêche** : la caméra vise 1,5 m au-dessus de l'eau (`SKY_LIFT` dans `main.gd`), pour que le tiers haut de l'image montre le ciel. Pendant l'attente et le combat, elle suit le bouchon de côté seulement, sans baisser le regard : la tête de la silhouette reste entière dans le cadre.
- **Bouchon lumineux** (`bobber.gd`, `shaders/bobber_glow.gdshader`) : son antenne luit d'un vert pâle de bâton chimique, avec un halo qui perce le brouillard et une petite lumière sur l'eau. Elle respire doucement pendant l'attente, s'affole au frémissement et vire au doré, en battant vite, quand ça mord (battement adouci avec « Réduire les flashs »). Couleurs `bobber_glow` et `bobber_alert` de la palette.
- **Luminosité** (Options > Affichage, 60 à 180 %) : multiplie l'exposition de la scène 3D, sans toucher à l'interface. Enregistrée dans `options.cfg` (`luminosite`).
- **Son** : bourdon grave qui enfle avec la présence de la silhouette, souffle immense au loin de temps en temps, grillons qui se taisent quand elle approche.
- **Interface sombre** : depuis le 23/12/2026, « le registre du passeur » (voir « Interface » plus bas).
- **Essais** : `--auto=…,menace_0.9` impose la présence de la silhouette (0 à 1), `menace` la rend à la partie.

À vérifier sur une vraie machine : le rendu Vulkan, le son (bourdon, souffle), et si l'image est assez claire sur un écran ordinaire (sinon, le réglage de luminosité). Non vus en captures : options, récapitulatif de fin de run, cabane, défis, atelier.

## Performances (22/12/2026, PC de Lilian : Ryzen 5 7520U, carte graphique intégrée, qualité Moyenne)

Le jeu est limité par la carte graphique, surtout par le nombre de sommets traités ; les scripts prennent environ 7 ms par image. Optimisé sans changer l'image (comparée avant et après sur cinq vues de l'étang) :

- **Regard du Guetteur** : son bruit 3D est lu dans une image de 32 × 32 × 32 au lieu d'être recalculé 28 fois par pixel (5 à 13 ms → environ 1,3 ms). Même principe pour le bruit du sol.
- **Fleurs et galets** regroupés par carrés de 30 m (`_instance_variants(…, spread)`) : ils étaient dessinés partout, même derrière le joueur.
- **Herbe** : un carré lointain ne dessine que les touffes encore visibles (`GrassField.LEVELS`).
- **Sol** en 100 dalles, avec un maillage nu pour la profondeur et les ombres.
- **Eau** : lampes préparées une fois par image, reflets cherchés plus simplement.
- **Démarrage** : sons gardés dans `user://sons.cache` (refait si `audio_manager.gd` change), relief calculé sur tous les cœurs, rives cherchées à grands pas. Le reste est surtout la lecture des scripts.
- **Mesurer** : `--gpu-profile` détaille les passes ; actions `mesure` / `finmesure` (durée médiane, 95 %, 99 %, pire image, saccades), `cout`, `cache_<nœud>`. Comparer dans un même lancement : la puce ralentit de 30 à 40 % quand elle chauffe.
- **Essayé sans gain, donc laissé** : matières sans reflet, filtrage simple des textures, ombres moins longues.

## Boss de la zone 1 : la Vieille Mère (vérifié en tests et en captures Vulkan, qualité Basse)

**Une silure de 3 à 4 m, peau grise piquée de mousse, bougies et ex-voto plantés dans le dos, yeux laiteux, barbillons immenses.** Les gens de l'étang la nourrissent pour qu'elle les protège de la chose du ciel. Captures : `captures/boss_vieille_mere.png` (offrande, trois phases, présentation, retour au fond).

- **L'appeler** (manche boss 1-B) : pendant la pêche, ligne rentrée, **R** pose une offrande (radeau d'écorce et bougie) qui dérive devant le spot. Elle attend alors à 28 m (voir « La pêche : la descente »). Le tampon « Boss » rappelle la touche, puis « elle vient » et « passé ».
- **Pas obligatoire, mais lourde** : elle vaut **la moitié du quota** de la manche (×0,9 à ×1,1 selon sa taille), sans série, mutation ni Hameçon double.
- **Mise en scène** (`scripts/fx/boss_stage.gd`) : pendant qu'on la remonte, les lampes de la rive faiblissent, les faisceaux se braquent sur l'eau, et l'eau rougit.
- **Essais** : `--auto=…,manche_2,pecher1,offrande,bot`.

## Lot 2 : terrain et décor (vérifié en tests et en captures Vulkan, qualité Basse)

- **Sol lisse et peint** (`shaders/ground.gdshader`, `pond_zone.gd`) : une seule nappe aux normales continues, et quatre matières peintes par `tools/sol/sol.py` (`assets/textures/sol/`) : pré (brins couchés, trèfles, feuilles mortes), terre du sentier (craquelures, cailloux, empreintes), sable de la rive (galets, bois flotté, moules) et roche des pentes. Elles ne donnent que leurs écarts à leur teinte moyenne : les couleurs restent celles de la palette. Deux matières se marient par leur relief, la rive est mouillée au ras de l'eau, les flaques des ornières renvoient la lune, la neige s'accroche aux sommets. Le détail se fond entre 18 et 70 m.
- **Sentier** : bord mangé par l'herbe, **deux ornières** de charrette, **cailloux** épars, **flaques** rares et courtes qui prennent le reflet de la lune. Même shader à l'étang et à la Rivière.
- **Brume de l'étang** : remplacée par la brume de toute la scène (`Atmosphere`), qui laisse net le premier plan.
- **Fourrés** (`PondZone._build_thickets`) : 34 groupes de 4 à 7 buissons serrés (gros au cœur, petits en bordure) posés sur le sol resté nu, dont 12 d'abord sur la rive côté caméra (restée sans arbres pour ne pas masquer l'eau ; ces fourrés-là restent bas). Les deux cartes en ont ; on peut toujours faire le tour de l'étang (test de marche).
- **Vu en captures** (avant/après) : vue d'ensemble, rive sud, camp, rive, pêche à l'étang, vue d'ensemble et berge de la Rivière. **Pas vérifié** : les qualités Moyenne et Haute, une vraie carte graphique (coût du shader du sol, a priori faible : quelques bruits par pixel).
- Vu en passant, non corrigé : dans les vues de debug, un faisceau rouge qui traque le pêcheur peut passer juste devant la caméra et teinter tout l'écran (le pêcheur est ailleurs que la caméra) ; en jeu la caméra suit le pêcheur.

## Lot lisibilité (après l'audit visuel, vérifié en tests et en captures Vulkan, qualité Basse)

Audit de tout ce qui gênait la lecture de l'image, puis premier lot de corrections :

- **Rayons du Guetteur** (`watcher_beams.gd`, `watcher_beam.gdshader`) : un faisceau qui **balaie au hasard** est discret (45 % de sa force, tache 30 % plus étroite, projecteur affaibli d'autant) ; il ne prend sa **pleine force rouge que quand il vise** : le bouchon pendant une touche, le pêcheur traqué quand la menace monte, le boss pendant son combat. La montée en force se voit (une demi-seconde environ). Le rouge redevient un signal (« elle te regarde ») au lieu d'un fond permanent.
- **Reflet des yeux dans l'étang** (`water.gdshader`) : halo resserré, il ne noie plus la moitié de l'eau pendant la pêche.
- **Bâtiments** : nouveau matériau `materials/lowpoly_masonry.tres` (`LowPolyShapes.MASONRY`), avec un peu de clair de lune qui passe vers les faces tournées à l'opposé de la lune. Il sert au hameau, à la ferme, au cimetière (`hamlet_decor.gd`) et au lavoir, au moulin, au pont et aux ex-voto de la Rivière. Avant, les murs à l'ombre ne recevaient que l'ambiance bleu sombre : des boîtes noires. Torchis, pierre et ardoise un peu plus clairs dans la palette.
- **Lanterne du Passeur** : verre ambre, lueur et portée réduites (vue de près, elle virait au blanc).
- **Menu** : voile plus opaque derrière le titre (le rayon rouge ne passe plus à travers), textes plus contrastés, nouveau slogan qui parle de la rivière et de ce qui regarde d'en haut.
- **Carte « Village · entre deux runs »** : elle s'efface quand un panneau est ouvert (talents, défis, Aquapédia…) au lieu de dépasser derrière.
- **Petites étiquettes** (Manche, perles, « finir la manche », touches de la carte du village, combo, jauge de tension) : plus grandes et plus contrastées ; petits titres en capitales plus lisibles partout (`UITheme.eyebrow`).
- **Vu en captures** (avant/après, même scénario) : menu, hameau, ferme, cimetière, pêche et combat à l'étang, pont et lavoir, combat du Passeur. **Pas vérifié** : les qualités Moyenne et Haute (ombres réelles + nouveau matériau), une vraie carte graphique, la lanterne du Passeur vue de près (présentation).
- **Reste de l'audit** (pas encore fait) : pendant les phases 2 et 3 d'un boss l'écran reste très rouge (mise en scène voulue).

## Zone 2 : la Rivière (vérifiée en tests et en captures Vulkan, qualité Basse)

**Une rivière de nuit qui coule, où des lavandières battent le linge des noyés.** La run passe à la Rivière pour les manches 2-A et 2-B (`RunState.zone_of`).

- **Voyage en barque** : après le bilan de la manche 1-B, fondu sombre (« La barque descend vers la Rivière… ») et arrivée sur le ponton des barques, à côté du **Comptoir de la Rivière** (marchand). En rentrant au village (fin de run, menu), la barque remonte vers l'étang. La Rivière est une carte à part (`scripts/world/river_zone.gd`, `RiverZone` hérite de `PondZone`), construite au premier voyage puis gardée.
- **Carte** : vallée de 250 m qui serpente d'ouest en est, chemin de halage sur la rive sud, rive nord inaccessible. Trois spots : **Ponton des barques**, **Pierre du gué**, **Saules noyés**, chacun avec ses espèces de prédilection. Voyage rapide (T) avec le plan de la Rivière.
- **14 espèces** (`resources/fish/riviere/`) : vandoise, chevesne, spirlin, hotu ; barbeau, truite fario, lotte ; ombre, anguille, aspe ; saumon, lamproie ; truite marbrée (Légendaire) ; anguille blême (Mythique). Elles valent 1,8 fois celles de l'étang (`EconomyManager.ZONE_VALUE`).
- **Courant** : l'eau coule (le motif de la surface défile vers l'aval, deux fois plus vite en manche boss). Sous l'eau, il pousse la ligne et les poussières de côté.
- **Folklore des lavandières de nuit** (`scripts/world/river_folk.gd`) : lavoir couvert au bord de l'eau (pierres à laver, garde-genoux, battoirs, panier de linge, lanterne) ; **linceuls blancs** qui ondulent sur des cordes, surtout sur la rive d'en face ; **moulin dont la roue tourne à l'envers**, à contre-courant, en grinçant ; **pont rompu des noyés** (l'arche du milieu est tombée dans le courant) avec, sur sa culée, plaques, croix, couronne et bougies, « À nos noyés » ; **lavandières** agenouillées (deux au lavoir, trois sur la rive d'en face) qui battent le linge : le claquement arrive avec le retard du son ; elles **s'effacent en chuchotant quand on approche** (16 m) ou qu'on les fixe trop longtemps, et reviennent plus tard quand on s'est éloigné ; des battoirs claquent aussi au loin, sans personne en vue. Son « battoir » généré (`AudioManager`).
- **Boss : le Passeur** (`resources/fish/riviere/boss.tres`) : esturgeon de 3,8 à 4,4 m, **cuirasse de plaques osseuses**, **pièces de cuivre incrustées** dans le dos (les oboles des noyés), **lanterne de passeur pendue à une tige de fer plantée dans son museau**, œil ambré (`scripts/fx/boss_lantern.gd`). Même offrande (R) que la Vieille Mère ; il attend à 36 m.
- **Boss génériques** : les phrases de chaque boss sont dans ses données (`FishData.boss_wake`, `boss_cues`) et ce qu'il porte est un `BossOrnament` (bougies de la Vieille Mère, lanterne du Passeur).
- **Essais** : `manche_3` / `manche_4` débarquent directement à la Rivière ; `bilan` referme le bilan de manche comme le joueur (déclenche le voyage) ; vues `plan_riviere`, `plan_barque`, `plan_berge`, `plan_lavoir`, `plan_moulin`, `plan_pont`, `plan_exvoto`. Le Passeur : `--auto=…,manche_4,pecher1,offrande,bot`.
- **Vu en captures Vulkan (qualité Basse)** : bilan, voyage, comptoir et marchand de la Rivière, pêche aux trois spots, vue d'ensemble, ponton et barque, chemin de halage, lavoir et lavandières (bras levé), moulin et sa roue, pont rompu, ex-voto éclairés, combat du Passeur (offrande, phases, « Il remonte le courant »), présentation. **Pas encore vérifié** : le son (battoirs, grincement, chuchotements), le courant et le combat du Passeur joués à la main, la disparition des lavandières à l'écran (vérifiée seulement par les tests), les qualités Moyenne et Haute, une vraie carte graphique. Le pont et le lavoir ont reçu le matériau des bâtiments (voir « Lot lisibilité ») : la pierre se lit enfin de nuit.

## Zone 1, l'Étang : folklore inquiétant (étape 5, écrit, pas encore lancé)

**Les gens d'ici apaisent la chose du ciel.** Le but n'est pas d'assombrir l'image, mais de rendre l'endroit dérangeant. Tout est dans `scripts/world/folk_decor.gd` (posé par `PondZone` avant le décor aléatoire), couleurs du groupe « Folklore de l'étang » de la palette. Ni Godot, ni les tests, ni les captures n'ont été lancés depuis.

- **Décor** :
  - effigies de paille au visage de sac cousu (un œil cousu en croix, l'autre peint en rouge, bouche de points de couture), certaines à cornes d'os ; l'une se tient **debout dans l'eau** sur la rive d'en face, visible depuis le ponton ;
  - totems de bois gris coiffés de grandes cornes d'os, œil peint sur une planche ; poissons séchés, carillons d'osselets et rubans rouges y pendent ;
  - autels d'offrandes : poissons morts à l'œil vitreux, coupe sombre, bougies allumées, cercle de bougies et de cailloux ;
  - cercle de pierres levées en retrait du sentier, yeux peints tournés vers l'intérieur, autel au centre ;
  - séchoirs à poissons avec un filet pourri, des arêtes et des poupées de brindilles ;
  - poupées de brindilles à cornes et squelettes de poissons pendus aux arbres ;
  - empreintes de pieds nus qui quittent le sentier et entrent dans l'eau ; aucune ne revient ;
  - petites barques d'écorce portant une bougie, qui tournent lentement sur l'étang ;
  - brume au ras de l'eau (désormais `Atmosphere`).
- **Présences discrètes** (jamais de sursaut) :
  - une silhouette encapuchonnée, trop grande, masque pâle, longues mains, apparaît là où l'on ne regarde pas (lisière d'en face, hauts-fonds, sous-bois) ; elle se tourne vers le pêcheur quand on ne la regarde pas, et **n'est plus là quand on regarde à nouveau** ;
  - en pêchant, elle peut aussi apparaître très lentement sur l'autre rive, puis s'effacer pendant qu'on la regarde ;
  - si l'on s'approche, elle se dissout en chuchotant ; parfois, une brindille casse derrière soi après son départ ;
  - les têtes des effigies se tournent vers le pêcheur, un peu penchées, quand on ne les regarde pas. Au village, seul le Guetteur, près du sentier, le fait ; en run, toutes.
- **Bruitages** (générés, dans l'espace) : chuchotements derrière soi, fredonnement d'une berceuse sur l'autre rive, corbeaux dans les arbres, glas lointain, carillons d'os près des totems, cordes qui grincent près des effigies, brindille qui casse quand on reste immobile trop longtemps.
- **Plus fort en run** : un « malaise » (`FolkDecor.unease`) règle la fréquence des présences et des bruits : discret au village, plus présent en run, et encore plus en manche boss et quand la silhouette du ciel se dresse. Rien ne change aux règles du jeu.

### Jeux de lumière refaits (vérifiés en captures, qualité Basse)

Retour du joueur : luminosité correcte, mais lumières « presque apaisantes » (sans vouloir du rouge partout) ; hameaux tout noirs. En captures : herbe vert vif, sable clair, bois orangé, eau turquoise et grandes flaques de lumière dorée autour des lanternes donnaient un camping le soir ; les hameaux, aux couleurs très sombres, n'étaient que des pâtés noirs.

- **Couleurs du monde passées en nuit** (palette) : herbe olive grisée, sable et sentiers gris-brun, bois patiné, roche grise ; hameaux éclaircis (pierre, enduit, colombages, chaume, ardoise) pour qu'on les lise au clair de lune.
- **Clair de lune et ambiance** : lune un peu plus forte (0,68), ambiance froide plus présente (0,85, bleu-gris) : les faces à l'ombre ne sont plus noir d'encre, le monde reste froid.
- **Eau trouble** : vert-noir au bord, presque noire au fond, écume grise, reflets de lune discrets (groupe « Eau de nuit » de la palette ; la couleur « jour » de l'eau reste pour le reste du jeu).
- **Lampes** (`PondDecor.lamp_flicker`) : ambre sale et blafard (`lamp_light`), intensité divisée par deux environ, portée 4 à 5,5 m, halo serré (`omni_attenuation` 1,6) : une petite flaque de lumière, et le noir juste après. Elles vacillent ; de temps en temps, chacune à son heure, l'une faiblit et crachote quelques secondes (seulement le vacillement avec « Réduire les flashs »). Verre des lanternes ambré, plus de blanc. Feu de camp et comptoir baissés, cloche du ponton en bronze terni.
- **Tests et captures** : toujours en qualité Basse (consigne du joueur). Les points de vue `plan_hameau`, `plan_ferme` et `plan_cimetiere` (actions `--auto`) montrent les hameaux depuis leur chemin.
- **Corrigé au passage** (premiers tests lancés depuis la refonte du personnage et des hameaux) : le bloc de la chapelle laissait un trou au centre (grille d'obstacles trop lâche), les calvaires ne trouvaient pas tous leur place au bord du chemin, l'allée du tableau des défis arrivait trop près du tableau.

Pas encore vu : en Vulkan et en qualités Moyenne et Haute (ombres, SSAO plus forte), le vacillement en mouvement (captures fixes), et si la lumière reste assez claire sur un écran ordinaire.

### Effets de lumière améliorés (vérifiés en captures Vulkan, qualité Basse)

Demande du joueur : améliorer tous les effets de lumière. Constat en Vulkan (le rendu du jeu) : sous le clair de lune renforcé, les lampes et le feu de camp ne faisaient presque plus de flaque, les sources ne « brillaient » pas, la scène était un peu plate.

- **Halos autour de chaque source** (`LightHalo`, `shaders/light_halo.gdshader`) : lanternes, lampes du village, comptoir, feu de camp, bougies (barques, autels), fenêtres des hameaux, lanterne du pêcheur. Un disque additif tourné vers la caméra, fondu au contact des murs et effacé au loin ; il suit à chaque image l'intensité de sa lampe (vacillement, défaillances, fenêtres soufflées). Presque gratuit en qualité Basse.
- **Lampes plus lisibles** : intensité ×1,5 à 1,6 environ (lanternes, lieux du village, comptoir, bougies, fenêtres), feu de camp plus fort et plus large ; toujours des flaques serrées.
- **Clair de lune plus modelé** : ambiance baissée (0,85 → 0,66) ; les faces tournées vers la lune ressortent, les autres restent dans la nuit.
- **Reflet des yeux de la silhouette sur l'étang** (`water.gdshader`, `WaterSurface.set_eyes`) : une traînée rouge qui tremble sous elle, plus forte quand elle est dressée et qu'elle ouvre les yeux.

Pas encore vu : en mouvement, en qualités Moyenne et Haute, sur une vraie carte graphique.

### Phares rouges de la silhouette (vérifiés en captures Vulkan, qualité Basse)

Demande du joueur : des sortes de phares rouges qui partent du monstre et bougent lentement avec lui.

- **Deux faisceaux** (`WatcherBeams`, `shaders/watcher_beam.gdshader`) partent des deux yeux principaux de la silhouette du ciel : un cône rouge additif, dense au cœur, poussière qui dérive dedans, fondu doux où il touche le sol ou l'eau. Le cône continue sous le sol pour que son bout ne se voie jamais.
- **Un projecteur rouge** (`SpotLight3D` sans ombre) suit chaque faisceau : la tache rougit l'herbe, les maisons, l'eau et le pêcheur quand elle passe dessus.
- **Ils suivent la silhouette** : leur origine reste collée à ses yeux peints (même repère que `sky.gdshader`), ils balaient lentement une zone devant elle (jamais au-dessus du joueur) et glissent vers leur cible sans à-coup. Quand la silhouette se replace d'un coup hors du champ, ils s'éteignent le temps qu'elle arrive, puis se rallument doucement.
- **Ils réagissent avec elle** : plus forts quand elle se dresse, plus faibles quand elle plisse les yeux. Pendant une touche ou un combat, l'un d'eux vient se poser sur le bouchon ; quand la menace devient forte, il cherche le pêcheur.
- **Plus marqués et plus rapides** (deuxième passe, à la demande du joueur) : faisceaux presque deux fois plus denses, avec un fil brûlant au centre, projecteur plus fort, toujours bien visibles même quand la silhouette est basse ; balayage 2,6 fois plus rapide, cible rejointe en une seconde environ (`WatcherBeams.SWEEP_SPEED`, `GLIDE`). En menace forte, le faisceau qui cherche le pêcheur noie la scène de rouge.
- Couleur : `watcher_beam` (palette). Ambiance seule : rien dans les règles du jeu n'en dépend.
- **Captures en Vulkan** : le conteneur cloud a maintenant un Vulkan logiciel (lavapipe), les captures passent par `--rendering-driver vulkan`, comme le jeu (Forward+). En OpenGL (rendu de secours de Godot sur les machines sans Vulkan), les faisceaux s'affichent mais plus faiblement.

Pas encore vu : en mouvement (le balayage n'est vu que sur des images fixes), en qualités Moyenne et Haute, et sur une vraie carte graphique.

### Clair de lune sur toute la carte (vérifié en captures, qualité Basse)

Demande du joueur : une lumière de lune qui englobe toute la carte. Avant, hors des lampes, la carte retombait dans le noir : montagnes invisibles, eau d'encre, fermes et prairies à peine lisibles.

- **Lune plus haute et plus forte** (`NightCycle` : hauteur 47° au lieu de 36°, intensité 0,95 au lieu de 0,68) : elle éclaire la carte de façon plus égale, les toits et les sentiers prennent la lumière, les montagnes se détachent en silhouette.
- **Lumière argentée** (`dread_moon` bleu-argent, `dread_ambient` un peu plus bleue) : froide, jamais dorée ; les lampes restent les seuls îlots chauds.
- **Brume éclairée par la lune** (`dread_fog` bleu-gris plus clair, `fog_sun_scatter` 0,18 dans `LightingRig`) : au loin, tout baigne dans un voile argenté, plus fort en direction de la lune.
- **Chemin de lune sur l'eau** (`water.gdshader`, `WaterSurface.set_moon`) : les facettes tournées vers la lune s'allument en traînée argentée qui tremble avec les vagues (la lune est reflétée comme si elle était plus basse, pour que le reflet tombe dans le champ de vision). Halo de la lune plus large dans le ciel (`NightCycle.HALO` 0,3).
- **Point de vue `plan_lune`** (action `--auto`) : depuis la rive, regard vers la lune par-dessus l'étang.
- La silhouette du ciel teinte toujours l'ambiance et la brume de rouge quand elle se dresse.

Pas encore vu : en Vulkan, en qualités Moyenne et Haute (ombres de la lune), et en mouvement (le chemin de lune ondule avec les vagues).

### Après le premier essai : carte plus fournie, faune sinistre, nouveau comptoir

Retours du joueur : décor apprécié mais carte trop vide, oiseaux trop mignons, comptoir et personnage à refaire, tableau des défis sans collision et au milieu du chemin, épouvantails trop groupés autour de l'étang.

- **Tableau des défis** : déplacé à 5 m derrière le sentier (`PondZone.BOARD_ANGLE`, `BOARD_BACK`), une allée y mène ; tout le panneau bloque le passage, plus seulement ses poteaux.
- **Épouvantails** : trois au bord du sentier (dont le Guetteur), un au hameau, deux dans le champ de la ferme, un au cimetière, dix éparpillés dans les champs et les bois de toute la carte, jamais à moins de 16 m les uns des autres (`FolkDecor.FIELD_EFFIGIES`, `EFFIGY_SPACING`), plus celui qui se tient dans l'eau.
- **Hameau abandonné, ferme et cimetière** (`scripts/world/hamlet_decor.gd`, sites `PondZone.HAMLET_SITES`, terrain aplani, chemin de terre jusqu'au cœur de chacun) :
  - hameau : quatre maisons à colombages au chaume pourri (une effondrée, toit crevé), chapelle de pierre au clocher-porche ouvert, avec sa cloche, une arête de poisson en guise de croix et un œil peint au-dessus de la porte ; puits, linge gris qui sèche encore, charrette renversée, palissade trouée ;
  - ferme : grange de planches noires (un battant arraché, corde qui pend au fenil), maison, meules qui pourrissent, champ de sillons morts clôturé ;
  - cimetière : muret rond écroulé par endroits, portail à arche de fer, croix et stèles penchées, une tombe ouverte avec sa pelle, ossuaire au fond, arbre mort ;
  - quelques fenêtres luisent encore : **elles s'éteignent quand on approche** (moins de 14 m) et se rallument lentement quand on s'en va ;
  - la cloche de la chapelle sonne le glas dans l'espace quand on est à moins de 120 m (sinon, glas lointain comme avant).
- **Sur toute la carte** : 34 arbres morts, calvaires au bord du sentier (niche à figurine sans visage ou croix de pierre ficelée, bougies éteintes), cabanes de pêcheurs en ruine près de la rive, gibets avec leur cage, crânes cornus sur des pieux, tas de bois, charrettes, meules, bouts de clôture, cairns, tombes isolées. Tout bloque le passage là où il y a de la matière.
- **Faune** (`pond_life.gd`, modèles `decor_animaux.glb`) : les passereaux deviennent des **corbeaux** qui picorent le sentier et s'envolent en croassant ; les mouettes deviennent une **nuée de corbeaux** qui tourne haut au-dessus de l'étang ; les canards sont noirs, au bec d'os, sans canetons ; nouvelles **chouettes** sur les branches mortes et les faîtages (yeux qui luisent jusqu'à 95 m, tête qui suit le pêcheur par à-coups, hululement) ; **chauves-souris** au vol brisé le long du sentier et au-dessus du bord de l'eau ; les lucioles deviennent des **feux follets** pâles. Sons générés : `hululement`, `chauve_souris`.
- **Comptoir de l'étang refait** (`market_stand.gd`) : baraque de planches noircies au toit de bardeaux affaissé, filet troué, poissons pendus aux crochets (dont un squelette et une anguille), billot taché et hachoir, bocaux d'anguilles, lanternes qui vacillent, enseigne pendue à des chaînes. Le marchand est un vieux pêcheur voûté, long et maigre, en ciré et chapeau de pluie, visage pâle, lueur au fond des yeux, longs doigts ; il lève lentement la main et incline la tête après une vente.
- **Palette** : groupes « Hameau abandonné » et « Faune de nuit ».
- **Décor naturel lisse et texturé** (refonte 3D, `decor_models.gd`, `lod_field.gd`, `assets/models/decor_*.glb`, produits par `tools/blockbench/decor.py`) : arbres, arbres morts, rochers, galets, souches, buissons, roseaux, nénuphars, dalle de pêche, ponton et barques, à l'étang comme à la Rivière. `LodField` montre la version détaillée près de la caméra (34 m pour les arbres, 24 m pour le reste ; moins en qualité moyenne et basse) et une version allégée au loin. Les emplacements suivent les mêmes règles qu'avant, mais le tirage a changé : arbres et rochers ne sont plus exactement aux mêmes endroits. Vérifié : 849 vérifications sans échec, six points de vue à l'étang. Pas encore vu : la Rivière, et les rochers après leur éclaircissement.
- **Bâtiments et objets lisses et texturés** (refonte 3D, `assets/models/decor_hameau.glb` et `decor_village.glb`, produits par `tools/blockbench/batiments.py`) : étal, cabane, musée, atelier, arbre des talents, tableau, arche et cloche, bancs, feu de camp, clôtures, lanternes, panneaux ; maisons, chapelle, grange, puits, cimetière, calvaires, gibets ; lavoir, moulin, pont et ex-voto de la Rivière. `DecorModels.place` pose un modèle, `DecorBatch` regroupe les pièces répétées (poteaux, lisses, tombes). Les vitres éclairées, lampes, flammes, textes, perles et animations restent dans le code. Vérifié sur le PC en captures (Moyenne à l'étang, Basse à la Rivière) et par les tests : 849 vérifications, aucun échec. Pas essayé : fluidité mesurée, vue à la première personne, cloche en mouvement, lanterne du Passeur en combat. Encore à facettes : effigies, totems, autels, séchoirs, linge, marchand, lavandières.
- **Folklore, personnages et animaux lisses et texturés** (refonte 3D, `decor_folklore.glb` et `decor_animaux.glb`, produits par `tools/blockbench/folklore.py` et `animaux.py`) : effigies, totems, autels, séchoirs, pierres levées, choses pendues, draps et haillons, barques-bougies, présence encapuchonnée, marchand, lavandières ; canards, corbeaux, héron, chouettes, chauves-souris, grenouilles, papillons, libellules. **Il ne reste plus de modèle de décor à facettes sur les deux cartes**, sauf les fleurs des champs, les flammes et le sol.
- **Abords : la carte garnie** (`scripts/world/surroundings_decor.gd`, modèles `decor_abords.glb` et `decor_flore.glb`, produits par `abords.py` et `flore.py`)
  - *Autour de chaque lieu* : cour, potager clos, remise, bûcher, outils, matériel de rive, haies et murets ; lierre, orties et digitales au pied des murs.
  - *Quatre lieux nouveaux à l'étang* (`PondZone.OUTER_SITES`), chacun au bout de son chemin : hameau des pêcheurs, verger, moulin à vent sur sa butte (ses ailes tournent avec le vent, on le voit en pêchant), ruines de l'abbaye.
  - *À la Rivière* : hameau des passeurs, maison isolée, halte du gué, tour en ruine, moulin à vent sur la rive nord.
  - *Prés* découpés par des murets, des haies et des palissades, avec des brèches ; pieux, épaves et bois flotté sur les rives.
  - *Sous-bois* (`near_field.gd`) : fougères, ronces, hautes herbes, arbustes, feuilles mortes ; seules les plantes proches de la caméra sont dessinées. `DecorBatch.flush(…, true)` regroupe le reste par carrés de 30 m et cache les petits objets au loin.
  - Rien n'est posé sur un chemin ; les tests vérifient que ceux des nouveaux lieux sont libres.
  - Vérifié en captures aux deux cartes (Moyenne) et par les tests (920, aucun échec). Film : `art/abords/visite.mp4`. Environ 25 images par seconde en pêchant, 28 à 33 ailleurs, sur le PC de Lilian. Pas vu : Basse et Haute, promenade à pied dans les nouveaux lieux, combat de boss.
  - Essais : `lieu_<id>[_<recul>]` (hameau, ferme, cimetiere, pecheurs, verger, moulin, ruines), `cache_<nœud>` (Abords, Eau, Folklore…), `cout` (images par seconde, temps de la carte graphique, triangles).
- **Poissons et boss sculptés** (`assets/models/poissons/`, produits par `tools/poissons/`, voir son README) : 56 espèces, la Vieille Mère et le Passeur, dans un style réaliste et inquiétant. Têtes, ouïes, orbites et gueules sont creusées dans le volume ; écailles en relief, reflets d'argent, nageoires que la lumière traverse, et une marque de folklore par poisson (hameçons, cicatrices recousues, œil voilé, cire). Chaque espèce a un maillage (`.glb`) et trois textures : peinture (`.webp`), relief (`_n`), matière (`_m` : rugosité, argent, lueur). `shaders/fish.gdshader` fait onduler le corps et relit la peinture aux couleurs des mutations (`tone`, écrit dans la fiche par le générateur). `fish_model.gd` ne garde que les 14 dernières espèces vues ; sous l'eau, un poisson n'est chargé qu'à l'approche de la lanterne, en arrière-plan.
- **28 espèces des profondeurs** (sous 96 m, deux par zone, qu'on ne pêche que là, d'Ancestral à Innommable), nées de leur zone mais avec la silhouette d'un vrai poisson : Glouton et Ravaleur (Le Gésier), Perlière et Mère-Perle (La Nacre), Salin et Géode (Les Sels), Couveuse et Éclos (Le Nid), Ravaudé et Colporteur (Le Grenier du Guetteur), Ramure et Souche (La Forêt renversée), Paupière et Regard (L'Œil) ; Jardinière et Saule (Les Jardins noyés), Feuillet et Grimoire (Le Registre), Obole et Balance (Le Péage), Grelot et Bourdon (Les Cloches), Reflet et Sans-Tain (Le Miroir), Hameçonné et Marionnette (Les Fils), Larme et Aube (La Source). La carpe koï et la truite marbrée y descendent encore. Planches : `art/poissons/`.
- **Pêcheur sculpté et animé** (24/12/2026, `assets/models/pecheur/`, produit par `tools/pecheur/`, voir son README) : même vieil homme, mêmes habits, mais resculpté en volume avec de vrais plis, un tricot en relief, des coutures, une barbe et des cheveux en mèches. Un seul maillage souple sur squelette (`fisher_model.gd`) : genoux, coudes et épaules se plient sans cassure. Environ 86 000 triangles, canne comprise, réduits avec la distance et la qualité (`FisherModel.LOD_BIAS`). Matières : `shaders/pecheur.gdshader` et `pecheur_poils.gdshader`. Planche : `art/pecheur/planche.jpg`.
  - **Animations** (`fisher.gd`, `fisher_life.gd`) : le regard se pose, et les yeux partent avant la tête ; au repos, le poids passe d'une jambe à l'autre ; mains relâchées aux doigts inégaux, poignets qui traînent ; le buste, l'épaule et le bassin accompagnent chaque geste ; il arme le lancer avec tout le buste ; assis, ses jambes pendent et se balancent ; écharpe, barbe et lanterne suivent en retard. Vérifié : 22 animations mesurées au banc d'essai (aucun bras dans le corps, aucun à-coup), une douzaine regardées image par image, vue à la 1re personne, village et pêche en qualité Moyenne ; environ 1 ms de carte graphique. 1228 vérifications, aucun échec. Pas encore vu : qualités Basse et Haute, combat de boss, prise tenue en main.
  - Ce qu'il porte :
  - visage tanné aux arcades creusées, nez fort un peu de travers au bout rougi, oreilles, rides du front et pattes d'oie, cicatrice pâle en travers du sourcil gauche, barbe poivre et sel en mèches inégales, moustache tombante, sourcils broussailleux, yeux plus petits avec un reflet et des poches dessous, mèches grises qui dépassent du chapeau ;
  - chapeau de feutre cabossé au bord qui tombe, ruban de cuir, trous, pièce recousue, trois mouches et un hameçon d'os piqués dans le ruban ;
  - pull de laine à col roulé (côtes du tricot visibles), écharpe rouge sombre nouée au cou aux pans effilochés, petit poisson d'os sculpté au bout d'une cordelette ;
  - veste cirée brun-olive : coutures, bord renforcé, brandebourgs de bois d'un côté et boucles de corde de l'autre, poches à rabat et bouton de laiton, mouche piquée sur la poche de poitrine, pièce cousue devant et dans le dos, capuche roulée sous le col ;
  - manches longues aux plis du coude, coudières de cuir, poignets côtelés, vieille montre de laiton, mitaines de cuir (doigts nus à partir de la deuxième phalange) ;
  - ceinture et boucle de laiton, couteau dans son étui à manche d'os, bourse au dos, et une **petite lanterne accrochée au dos de la ceinture** qui éclaire un peu autour de lui (lumière qui vacille, sans ombres) ;
  - pantalon sombre à coutures, genouillère rapiécée, poche de cuisse à rabat, poches arrière ; hautes bottes de caoutchouc à revers, sangle et boucle, crampons, éclaboussures de boue.
- **Fleurs des champs** (`wild_flowers.gd`, `shaders/fleurs.gdshader`) : marguerites, boutons d'or, campanules et coquelicots aux pétales translucides, qui ploient sous les rafales ; version légère au-delà de 16 m. **Feu de camp** (`shaders/feu.gdshader`) : flammes douces. Perles des talents, amarres, offrande au boss, mât et gaffe du Passeur refaits de la même façon. Plus rien n'est à facettes dans le monde, sauf de minuscules particules (feuilles, phalènes, gouttes).

À vérifier en premier : que tout se construit (tests sans affichage : « folklore : … », « hameau : … », « accessible à pied », « on ne traverse pas … »), que rien ne masque l'eau depuis les spots, que l'effigie dans l'eau et la brume se voient bien depuis le ponton, le niveau des bruitages, la tenue des images (le décor ajouté est en grande partie dans quelques gros maillages) et l'allure du nouveau comptoir. Pour le personnage : qu'il se construit (tests « pêcheur … », dont « bras hors du corps » : les manches longues ont épaissi l'avant-bras et ses rayons témoins `ARM_RADII`), qu'aucune pièce ne traverse le corps en marche, en course, assis et pendant l'inspection de la canne, que la lanterne ne gêne pas la vue à la 1re personne, et le coût en images (environ deux fois plus de triangles qu'avant, nombre estimé, pas mesuré).

## Village et méta-progression (étape 4 de la refonte)

**Entre deux runs, l'étang est le village.** « Nouvelle partie » ou « Continuer » (sans run en cours) font arriver au village ; on n'y pêche pas (« On pêche pendant une run · départ au grand ponton »). Une run en cours dans la sauvegarde reprend là où elle en était. Lieux (E devant chacun ; T pour y voyager) :

| Lieu | Où | Ce qu'on y fait |
|---|---|---|
| **Arbre des talents** | vieux chêne aux trois feuillages (bleu-vert, doré, rosé), perles suspendues, pupitre de pierre | acheter des talents en perles |
| **Cabane du pêcheur** | la cabane en face du ponton | choisir le pêcheur de départ |
| **Musée de l'Aquapédia** | pavillon à colonnes, vitrines-aquariums | ouvre l'Aquapédia ; le seul lieu ouvert pendant une run (C marche partout) |
| **Tableau des défis** | à l'entrée du grand ponton | défis, avancement, récompenses |
| **Atelier** | appentis, établi, râtelier de cannes, meule | catalogue de ce qui se débloque, et comment |
| **Grand ponton** | arche, enseigne et cloche à l'entrée des planches | résumé de la prochaine run, **Partir** (Entrée) : la cloche sonne, la manche 1-A commence |

Pendant une run, les lieux affichent « fermé pendant la run ». À la fin d'une run, le récapitulatif propose **Retour au village** (Entrée) : le pêcheur se relève s'il pêchait, puis un fondu le ramène au grand ponton. **Pause → Abandonner la run** (deux pressions pour confirmer) : la run est perdue et le récapitulatif s'affiche.

- **Perles** (`scripts/autoload/meta_manager.gd`), seule monnaie qui reste : 1 par manche gagnée, 3 de plus par manche boss gagnée, 10 pour une victoire ; Aquapédia : 1 à la découverte d'une espèce, puis 1, 2 et 3 aux rangs Argent, Or et Diamant, 5 par page complète ; défis : leur récompense. Affichées en haut à gauche au village (l'or, en run).
- **Arbre des talents** (`resources/talents/`) : trois branches de huit, chaque talent s'ouvre dès que le précédent de sa branche a un niveau ; l'arbre complet coûte 395 perles (environ 40 runs sur la run provisoire, moins avec les défis et l'Aquapédia). Les rangs 5 à 7 viennent d'une autre version de l'étape 4 (branche `sauvegarde-etape4a`), les « clés de voûte » à 20 perles ferment chaque branche (rang 8). Pas d'achat pendant une run.

| Branche | Talents (effet par niveau · prix) |
|---|---|
| **Pêcheur** | Poignet souple (lancer parfait 4 % plus tôt · 2, 3, 5), Œil vif (plongées ×2 +6 % · 3, 5, 7), Fil tressé (solidité +6 % · 4, 6, 9), Bras solides (« Remonte » −6 % · 5, 8, 11), Patience (« Accroche » −5 % · 5, 8, 11), Coup parfait (valeur +5 % après un lancer parfait · 6, 9, 12), Sang-froid (une fois par run, le premier échec rend son lancer · 14), Endurance (+1 lancer par manche · 20) |
| **Fortune** | Bonne pioche (valeur +5 % · 2, 3, 5), Main heureuse (chance +5 % · 3, 5, 7), Œil pour les écailles (mutations +20 % · 4, 7), Prime des lancers (+1 pièce par lancer non utilisé · 5, 8), Reflets rares (valeur des mutants +15 % · 6, 10), Nacre (+1 perle par boss · 8, 12), Pluie de perles (perles de fin de run +20 % · 12, 16), Série dorée (combo plafonné à ×2,5 · 20) |
| **Marchand** | Marchandage (prix −5 % · 2, 3, 5), Pécule (+10 pièces au départ · 3, 5, 7), Relance offerte (1re relance gratuite par visite · 8), Étal garni (+1 objet proposé · 12), Prix d'ami (lancers en plus −15 % · 6, 9), Bon revendeur (vente : +15 % du prix payé rendu · 6, 9), Bagou (une relance offerte de plus · 14), Grande sacoche (+1 emplacement · 20) |

- **Pêcheurs de départ** (`resources/fishers/`) : **l'Habitué** (équilibré, sans bonus) et **la Patiente** (+2 lancers par manche, quotas +15 % ; débloquée après 2 victoires). Même allure en jeu pour l'instant.
- **Déblocages** (`scripts/core/conditions.gd`) : chaque objet ou pêcheur peut avoir une condition `unlock` dans son `.tres` (« victoires:3 », « espece:brochet », « defi:serie_10 », « mutation:silure:dore »…), vérifiée après chaque prise, chaque fin de manche et chaque fin de run. Au début, 5 objets sur 10 : Trèfle, Ver doré, Bouchon fétiche, Bas de laine, Gant de cuir. Puis Montre à gousset (1 victoire), Hameçon double (3 victoires), Plume de héron (pêcher un brochet), Écaille dorée (pêcher une carpe koï), Plomb lesté (défi « série de 10 »). Annonce en jeu (« Nouvel objet chez le marchand »), puis au récapitulatif.
- **Défis** (`resources/challenges/`, 13, 89 perles en tout) : première prise, 5 espèces, 10 prises d'affilée, 5 Parfaits dans une run, une manche boss, une manche boss sans échec, une victoire, 1 000 pièces dans une run, un mutant, un silure doré, le brochet roi, une victoire avec la Patiente, une victoire sans objet. Réussis une fois pour toutes, payés aussitôt.
- **Récapitulatif de fin de run** : en plus des statistiques, les perles gagnées (manches, boss, victoire, défis et Aquapédia), les défis réussis et ce qui s'est débloqué.
- **Aquapédia** : ne donne plus de bonus de valeur ; ses rangs rapportent des perles.
- **Anciens objectifs** (tutoriel et objectifs sans fin) : retirés, remplacés par les défis.
- **Sauvegarde** : toujours version 4 ; perles, talents, déblocages, défis, pages complètes et pêcheur choisi s'ajoutent (une sauvegarde sans ces champs démarre la méta à zéro). « Nouvelle partie » efface aussi la méta.

**Écrit sans être lancé** : toute l'étape 4 (bâtiments du village, panneaux, perles, talents, déblocages, défis, pêcheurs, HUD, abandon, retour au village) et ses tests. Les bâtiments n'ont jamais été vus : tailles, couleurs et emplacements (angles dans `PondZone.VILLAGE_SITES`) sont à juger en jeu.

## Run et marchand (étapes 2 et 3)

**Une run = quatre manches à l'étang**, en attendant les vraies zones (étape 5). Règles dans `scripts/autoload/run_state.gd`, bilans dans `scripts/ui/run_panel.gd`, marchand dans `scripts/ui/shop_panel.gd`.

| Manche | Lancers | Quota |
|---|---|---|
| 1-A | 6 | 100 |
| 1-B (boss : la Vieille Mère) | 5 | 204 |
| 2-A | 6 | 289 |
| 2-B (boss : le Passeur) | 5 | 590 |

- **Départ au grand ponton** (village) : une run commence. L'or, les améliorations et les objets repartent de zéro (sauf le Pécule) ; l'Aquapédia, les records, les statistiques et toute la méta sont gardés.
- **En haut à gauche** : manche (tampon « Boss »), or en poche face au quota et sa jauge (cire, puis lichen une fois le quota atteint), lancers restants comptés en bâtonnets (rouges aux deux derniers). Entre deux manches : « Avant la manche 1-B » et les lancers de la prochaine.
- **Un lancer** est compté quand la ligne part. Si elle casse, il est perdu. Sans lancer, le clic ne fait rien.
- **Fin de manche** : toute seule un peu après le dernier lancer (ligne rentrée), ou plus tôt avec **Entrée**. Chaque lancer non utilisé rapporte 8 pièces, puis le quota est prélevé sur l'or en poche. Pas assez : la run est perdue.
- **Bilan de manche** (quota atteint) : or en poche, bonus des lancers, intérêts (Bas de laine), quota, reste, prochaine manche. « Aller au marchand » referme le bilan (en pêche, le pêcheur se relève).
- **Marchand** : entre deux manches, à pied jusqu'à l'étal du comptoir (T : voyage rapide), puis **E**. Pendant une manche, l'étal est fermé. On y trouve :
  - **Objets à effet** : 3 tirés au hasard parmi les objets débloqués, 5 emplacements. Prix de base 9 à 14, qui suit ensuite la hausse des quotas (×1,7 par manche). Vente : moitié du prix payé.
  - **Relance** de l'offre : 5, +2 à chaque relance de la visite.
  - **Améliorations** (par niveau) : canne +25 % de valeur, ligne +12 % de solidité contre la casse, hameçon +12 % de plongées ×2, moulinet −15 % de « Remonte », appât −12 % de « Accroche », chance +15 % à la remontée. Prix : base (15 à 30) × 1,5^niveau. Remises à zéro à chaque run.
  - **Lancers en plus** pour la manche suivante : 15, +50 % à chaque achat de la run.
  - **Lancer la manche** (bouton ou Entrée) ; Échap referme sans lancer.
- **Les 14 objets** (`resources/items/`) : Ligne de crin noir (tient dans les profondeurs), Collyre du passeur, Miroir terni et Aiguille rouillée (voir « Règles des yeux »), Trèfle à quatre feuilles (+40 % de chance), Ver doré (Communs et Peu communs ×1,5), Plume de héron (une prise Rare ou mieux rend un lancer), Bouchon fétiche (un lancer parfait part de 16 m), Bas de laine (+10 % de l'or en fin de manche, au plus 20 % du quota), Écaille dorée (mutants ×2), Plomb lesté (combo +10 % par prise), Montre à gousset (+1 lancer par manche), Gant de cuir (le premier échec de la manche rend son lancer), Hameçon double (une prise sur cinq compte deux fois).
- **Récapitulatif de fin de run** (gagnée ou perdue) : raison de la défaite, manches gagnées, prises, or pêché, Parfaits, durée, meilleure prise, graine, perles. « Retour au village » (Entrée) ou « Menu principal ».
- **Combo** remis à zéro à chaque manche ; **premier lancer de la run** protégé près de la surface.
- **Sauvegarde** : le début de la manche en cours, ou l'arrivée chez le marchand (or, améliorations, objets, compteurs). Quitter chez le marchand puis Continuer revient à l'arrivée chez lui, avec la même offre. Une run finie n'est pas gardée.
- **Matériel visible** (`gear_look.gd`, `creel_basket.gd`, `bobber.gd`, `fisher.gd`) : aux niveaux 2, 4, 6 et 8, chaque amélioration change d'allure. Canne (brins laqués, ligatures, anneaux), moulinet (couleurs, puis double manivelle), fil, hameçon et appât sous le bouchon (mie, ver, mouche à plumes, poisson d'acier puis d'or), trèfle au chapeau pour la Chance. Tout est lisse : les formes viennent de `SmoothMesh` (tours, tiges, boules, feuilles) et les matières (laque écaillée, liège, métal, fil, osier, corde, cire…) sont dessinées par `shaders/materiel.gdshader`, sans texture. La bourriche est vraiment tressée.

**Vu dans Godot (4.7.2)**, pendant les captures de la qualité graphique : une run démarre, la barre de manche s'affiche (« Manche 1-A · 0 / 60 · 10 lancers »), on s'installe au ponton, sans erreur de script dans la console.
**Relu sans être lancé** : la fin de manche, les bilans, la reprise de sauvegarde, le mod menu et leurs tests (écrits, jamais lancés).
**Écrit sans être lancé** : tout le marchand (étape 3), ses objets et ses tests.

### Mod menu (triche)

Pour essayer le jeu sans tout rejouer : **Options → Essais → Mod menu**, puis **F8** en jeu (ou « Mod menu » dans la pause). Fichier : `scripts/ui/mod_menu_panel.gd`, réglages dans `scripts/core/cheats.gd`.

- **Or** : +100, +10 k, +1 M, ×10, juste le quota, vider.
- **Améliorations** : chaque niveau −, +, +10 ; tout à 0 ; tout au max (100 pour celles sans plafond).
- **Run** : +1 / +5 lancers, lancers infinis, gagner ou perdre la manche (ouvre le bilan), aller à une manche, nouvelle run.
- **Village et perles** : +10 / +100 perles, vider ; tout débloquer (objets et pêcheurs) ; rendre les talents ; méta à zéro (talents rendus, déblocages et défis effacés).
- **Prochaines prises** : rareté et mutation imposées (ou hasard), prise immédiate (installé, ligne rentrée), 10 prises simulées.
- **Aquapédia** : tout débloquer (rang Diamant, records à la taille maximale) ou tout effacer.
- **Monde** : vitesse du jeu (×0,25 à ×4), « tout redevient normal ».

L'or et le matériel donnés deviennent le départ de la manche : ils restent si on quitte puis reprend. Lancers infinis, vitesse et tirages imposés ne sont pas enregistrés ; ils repartent à zéro quand on décoche l'option, et la vitesse revient à ×1 au menu principal.

### Nettoyage (étape 1)

- **Retirés** : aides automatiques (pêcheur engagé, moulinet auto, nasse, bateau, drone), vivier, vente rapide et automatique, gains d'absence et écran de retour, bourriche limitée et vente au comptoir, triple pitié, rangs Ancestral à Secret, achats ×10 / ×100 / Max.
- **Chaque prise rapporte directement son or.** La carte de prise affiche la somme gagnée.
- **Comptoir** : étal du marchand de manche (E, entre deux manches).
- **Bourriche d'osier** : simple décor près du pêcheur assis, elle se remplit au fil des prises de la séance.
- **Sauvegarde** : version 4. Les sauvegardes de l'incrémental (versions 1 à 3) sont ignorées : « Continuer » n'apparaît pas avec une ancienne sauvegarde. Plus de contrôle d'horloge.
- Le dipneuste et la carpe étoilée sont mis de côté dans `resources/fish_reserve/` (passés en Mythique) pour les zones à débloquer.
- Les objectifs sont restés jusqu'aux défis de méta (étape 4), qui les remplacent.

Pas essayés non plus dans Godot : le matériel visible et les motifs des poissons.

### Interface : « le registre du passeur » (23/12/2026)

- **Idée** : plus de cartes arrondies ni de boutons en relief. Du texte couleur d'os posé sur la nuit, des filets d'encre un peu usés, un seul accent (la peinture rouge), la cire de bougie pour l'or et ce qui est choisi, le lichen pour ce qui est réussi.
- **Polices** (OFL, dans `assets/fonts/`) : IM Fell English pour les titres, Alegreya pour le reste. Un titre qui contient un chiffre passe en Alegreya (`UITheme.title_weight`) : le 1 d'IM Fell ressemble à un I. Aucun texte sous 18 px en 1920 × 1080. Nunito n'est plus utilisée.
- **En jeu** : aucun cadre, seulement un lavis sombre aux bords fondus sous le texte. Tout s'efface quand un panneau ou la pause est ouvert.
- **Panneaux** : tous héritent de `Sheet` (voile, page, en-tête, touches en pied). Un élément est choisi à l'ouverture, les flèches parcourent la page, le choix reste en place après un achat ; quatre marques d'angle à la cire montrent l'élément choisi.
- **Aquapédia** : vrais portraits tirés des modèles 3D ; une espèce inconnue n'est qu'une ombre. Si un poisson change : `python tools/poissons/faire.py <espèce>`, puis `godot --path . res://tools/portraits/portraits.tscn` (il faut un écran), puis réimporter.
- **Couleurs** : `ui_*` dans la palette. Raretés, mutations et rangs passent par `UITheme.muted` pour rester dans le ton.
- **Actions de capture ajoutées** : `voyager`, `essais`, `abandon`, `echap`, et `options` depuis la pause.
- **Pas essayé** : une vraie manette, un écran plus large que 21:9.

## Raretés et collection (étape 5, 2e partie)

**Raretés**
- **14 espèces dans l'étang** : 4 communes (gardon, rotengle, ablette, goujon), 3 peu communes (perche, tanche, brème), 3 rares (brochet, carpe commune, sandre), 2 épiques (carpe miroir, silure), 1 légendaire (carpe koï), 1 mythique (brochet roi).
- **Tirage** : le rang d'abord (Commun 60 %, Peu commun 25 %, Rare 10 %, Épique 4 %, Légendaire 0,9 %, Mythique 0,1 %), puis l'espèce. Chaque spot a ses affinités : le rocher favorise perche, goujon, sandre et silure ; la roselière, rotengle, tanche, brochet et carpe miroir.
- **Chance** : nouvelle amélioration (+2 % par niveau, sans palier, plafond +300 %), plus +10 % sur un lancer parfait. Elle multiplie les poids de Rare et au-dessus, puis tout est renormalisé.
- **Mutations** : Doré 1,5 % (×3), Géant 1 % (×2, plus grand), Albinos 0,3 % (×5), Phosphorescent 0,15 % (×8), Cristal 0,04 % (×20), Cosmique 0,01 % (×50). Chacune a son apparence (satiné, lumineux…). Les mutations de météo (Gelé, Électrique…) sont prêtes et arriveront avec la météo.
- **Présentation** plus longue pour les grandes raretés, carillon propre à chaque palier (voir la remontée).

**Aquapédia (touche C)**
- Fiche par espèce : portrait, nombre de prises, record de taille, rang Bronze, Argent, Or ou Diamant, et zones sous l'eau où elle vit (même si elle est encore inconnue).
- Seuils : 1, 10, 40, 150 prises (Commun à Précieux) ; 1, 4, 15, 50 (Épique à Légendaire) ; 1, 3, 10, 30 (Ancestral) ; 1, 2, 5, 15 (Mythique à Maudit) ; 1, 2, 4, 10 (Spectral, Abyssal) ; 1, 2, 3, 6 (Innommable).
- Chaque rang rapporte des perles (1 à la découverte, puis 1, 2, 3) ; une page complète, 5 perles.
- Espèces inconnues en silhouette « ??? ».

Pas encore là : zones de la run, boss, coffres repêchés.

## Rendu de l'étang

- **Lumière** : AgX, puis saturation et contraste rendus après coup (`lighting_rig.gd`). Ciel peint par `shaders/sky.gdshader`, gros nuages qui tournent lentement autour de la vallée.
- **Eau** (`shaders/water.gdshader`) : trois teintes selon la profondeur, facettes, maille de lumière sur les hauts-fonds, vaguelettes en travers du regard, éclats (réduits par « Réduire les flashs »), écume qui vient mourir sur la rive.
- **Herbe** (`grass_field.gd`, `shaders/grass.gdshader`) : des carrés de touffes suivent la caméra, le coût ne dépend pas de la taille de la carte. Chaque touffe prend la hauteur et la teinte du sol, et se couche sous les pas.
- **Sentier** : il fait le tour de l'étang et relie les trois spots, le comptoir et la cabane ; fleurs en nappes.
- **Végétation** (`pond_zone.gd`) : feuillus (quelques-uns dorés), sapins dentelés, bosquets de bouleaux, saules pleureurs près de l'eau, souches et troncs couchés, galets. Les arbres sont découpés en secteurs : ceux qui sont hors champ ne sont pas dessinés.
- **Lieux marquants** (`pond_decor.gd`) : cabane fumante en face du grand ponton, barque amarrée et barque tirée au sec, clôtures, lanternes, bancs. Chaque spot a son identité : barque et bouée au ponton, feu de camp et cairn au rocher, roselière dense et saules au petit ponton.
- **Vie** (`pond_life.gd`, modèles `decor_animaux.glb`) : famille de canards, héron qui change de poste quand on l'approche, grenouilles qui plongent, passereaux qui s'envolent du sentier, vol d'oiseaux au loin, papillons près des fleurs, libellules au bord de l'eau, pollen et feuilles. Décoratif : aucun effet sur la pêche. Coassements et plongeons suivent le volume « Ambiance ».
- **Nuit sans fin** (`night_cycle.gd`) : remplace l'ancien cycle jour-nuit (voir « Ambiance » plus haut). Lune voilée, rares étoiles, lanternes, feu de camp, lucioles et grillons. Aucun effet sur la pêche. Couleurs dans la palette (groupe « Nuit menaçante »).
- **Placer un nouvel élément** : `zone.reserve()` écarte le décor aléatoire, `zone.block()` bloque le passage, `zone.clear_grass()` retire l'herbe. Un test vérifie que tout reste accessible à pied.

## Économie et sauvegarde

**Économie**
- **Or** en haut à gauche. Les grands nombres s'écrivent 1,25 K, 3,4 M, puis B, T, aa, ab…
- **Valeur d'une prise** : valeur de l'espèce × rareté × taille (×0,8 pour la plus petite, ×1,5 pour la plus grande) × bonus de canne × série. Raretés : ×1, 3, 8, 25, 80 et 300.
- **Comptoir de l'étang**, près du ponton, avec son marchand : « E : Améliorations ».
- **Améliorations**, chez le marchand entre deux manches (voir « Run et marchand »). Un niveau à la fois, prix × 1,5 par niveau, sans paliers.
- **Matériel visible** (`gear_look.gd`, `creel_basket.gd`) : aux niveaux 10, 25, 50 et 100, chaque amélioration change d'allure. Canne (brins, ligatures, anneaux), moulinet (couleurs, puis double manivelle), fil, hameçon et appât sous le bouchon, trèfle au chapeau pour la Chance.
- **Robes des poissons** : barres de la perche, taches du brochet, plaques de la koï, écailles-miroirs de la carpe miroir, marbrures du silure… peintes par `tools/poissons/` (fonctions `paint` de chaque espèce) ; la fiche `.tres` ne donne plus que la taille et les couleurs des mutations.

**Sauvegarde**
- Automatique toutes les 30 s, à l'entrée en jeu, au retour au menu et à la fermeture. « Continuer » reprend la partie ; « Nouvelle partie » demande confirmation si une sauvegarde existe.
- Écriture sûre : fichier temporaire relu, puis l'ancienne sauvegarde passe en copie de secours (`.bak`), utilisée si le fichier principal est abîmé.
- Fichier versionné (prêt pour les migrations, à partir de la version 4).
- **Options > Sauvegarde** : exporter (copie un texte dans le presse-papiers) ou importer (le colle).
- **Options > Affichage** : champ de vision de 40 à 80° (balade ; 17° de plus en 1re personne ; la pêche garde son cadrage) et réduction des flashs (aucun clignotement, halos et fondus adoucis).
- Emplacement : `%APPDATA%\Godot\app_userdata\<nom du projet>\sauvegarde.json`.

## Boucle de pêche (étape 4)

- **Trois spots** signalés par un panneau : le bout du ponton, le gros rocher plat et le petit ponton de la roselière. Chacun a ses propres chances d'espèces (le brochet est plus fréquent dans la roselière).
- **S'installer :** approche-toi d'un spot, « E : Pêcher ici » apparaît. Le pêcheur s'assoit, sort sa canne et la caméra passe en vue de pêche 3/4. **E** ou **Échap** pour se relever.
- **Lancer, descendre, remonter** : voir « La pêche : la descente » en haut de ce fichier.
- **Série** : +5 % de valeur par prise consécutive (jusqu'à ×2), remise à zéro par une casse.
- **Ambiance** : vent, clapotis, grillons, bourdon grave et souffle de la silhouette du ciel (plus fort près de l'eau) et bruits de pas selon le sol (planches, sable, herbe). Volumes séparés dans Options > Son.
- **Sons** doux générés par le jeu (lancer, plouf, bulles, grincement de la ligne, casse, carillons de prise).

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
- **Voyage rapide** (T, `travel_panel.gd`) : au village, ses six lieux ; en run, les trois spots et l'étal du comptoir. Un nouveau lieu s'ajoute dans `PondZone.places` (ceux du village dans `VillagePlaces.places`).

### Lancer

1. Ouvrir Godot 4.8, « Importer », choisir `project.godot` dans ce dossier.
2. Appuyer sur F5.

En ligne de commande, depuis le dossier du projet (remplacer le chemin par celui de ton exécutable Godot) :

```powershell
$godot = "$HOME\.local\tools\godot-4.8\Godot_v4.8-stable_win64.exe"
```

```powershell
& $godot --path .
```

### Sur un petit ordinateur

Pour essayer le jeu sur une machine faible (puce graphique intégrée, vieux portable) :

1. **Copier** le dossier du projet (ou le cloner depuis GitHub) et l'exécutable Godot 4.8 sur cette machine. Godot n'a pas besoin d'être installé.
2. **Lancer le jeu sans ouvrir l'éditeur**, plus léger. La première fois, Godot importe le projet (une à deux minutes) :

```powershell
& $godot --path .
```

3. **Si la carte graphique ne gère pas Vulkan** : le jeu passe tout seul en OpenGL (`fallback_to_opengl3` dans `project.godot`). Pour forcer OpenGL, le rendu le plus léger :

```powershell
& $godot --path . --rendering-method gl_compatibility
```

4. **Options → Affichage → Qualité graphique** :

| | Basse | Moyenne | Haute |
|---|---|---|---|
| Résolution 3D | 60 % | 80 % (FSR) | 100 % |
| Anticrénelage (MSAA) | non | non | 4× |
| Ombres du soleil | non | comme en haute, bords moins doux | deux plans, 140 m |
| Occlusion ambiante (SSAO) | au plus bas | au plus bas | moyenne |
| Herbe | 30 %, 3 carrés autour | 60 %, 5 carrés | tout, 6 carrés |

   **Auto** (par défaut) choisit Basse en OpenGL ou sans vraie carte graphique, Moyenne sur une puce intégrée, Haute sur une carte dédiée. Le choix s'applique tout de suite, sans relancer.

5. **Options → Essais → Compteur d'images** : en bas à gauche, images par seconde, qualité utilisée et pilote de rendu (vulkan, d3d12 ou opengl3). À noter pour comparer d'une machine à l'autre.

Vérifié en captures (Godot 4.7.2, scénario `--auto`) : Basse, Moyenne et Haute s'affichent sans défaut au bout du ponton. Éteindre la SSAO en cours de partie noircissait les objets au matériau standard (pêcheur, barque, comptoir) : elle reste donc toujours allumée, au plus bas hors Haute. Rendu OpenGL vérifié en captures (Godot 4.8, sans carte graphique) : l'eau s'affichait gris clair uni, car la profondeur y va de 0 à 1 au lieu de -1 à 1 ; le shader la convertit maintenant, et l'eau a ses trois teintes, ses reflets et son écume. Pas encore essayé : une vraie machine faible.

### Commandes

| Touche | Action |
|---|---|
| ZQSD (AZERTY) ou WASD (QWERTY), ou flèches | se déplacer |
| Maj | courir ; en gardant la touche, le pêcheur prend de l'élan (de 5 à 8 m/s), puis passe en course ninja après 5 s (14 m/s) |
| T | voyage rapide : plan de l'étang, puis un clic ou le numéro du lieu |
| Souris | regarder |
| V | vue 1re / 3e personne |
| E | au village : entrer dans un lieu (talents, cabane, musée, défis, atelier, grand ponton) ; en run : s'installer à un spot / se relever / marchand à l'étal du comptoir (entre deux manches) |
| Entrée | finir la manche tout de suite ; dans un bilan, continuer ; au grand ponton, partir |
| F8 | mod menu (si l'option Essais → Mod menu est cochée) |
| C | Aquapédia |
| F | inspecter la canne |
| Clic gauche ou Espace | lancer (maintenir, relâcher), descendre d'un palier, passer la mise en scène |
| E ou clic droit | pendant la descente : remonter |
| R | en manche boss, en pêche, ligne rentrée : poser l'offrande qui appelle le boss (une fois par manche) |
| Échap | pause (en balade ; abandon de la run depuis la pause) ou se relever (en pêche) |
| H | masquer ou réafficher le rappel des touches (choix retenu) |
| F1 (au menu, débogage) | changer de point de vue |

### Tests sans affichage

```powershell
& $godot --headless --path . res://tests/test_runner.tscn
```

Grands nombres, formules des améliorations, valeur des prises, prises et achats, run (quotas, lancers, bonus, victoire, défaite, reprise au début de la manche), mod menu (lancers, saut de manche), marchand (offre, achat, vente, relance, lancers en plus, reprise chez le marchand), effets des dix objets, méta (talents et leur coût total, conditions, déblocages, défis, pêcheurs de départ, perles de fin de run, sauvegarde de la méta), HUD et panneaux du village, lieux du village accessibles à pied, sauvegarde (aller-retour, fichier abîmé, export / import, version inconnue, anciennes sauvegardes ignorées), table des raretés sur 10 millions de tirages, mutations, Aquapédia. Environ 20 s. Les tests écrivent dans un dossier à part.

### Outils pour Claude (cloud) : linter, référence 4.8, captures

- **Environnement cloud « jeu-de-peche »** (personnel, lié au dépôt) : au démarrage d'une session, son script d'installation pose Godot 4.8 (`godot`, dans `/opt/godot`), Xvfb et Vulkan logiciel (captures), gdtoolkit et Pillow, génère la référence des classes de la 4.8 (`godot --doctool`, dans `/opt/godot/doc`) et importe le projet. Accès réseau : registres de paquets et téléchargements GitHub. Le script a été essayé à la main sur une machine ; pas encore au démarrage d'une session neuve.
- **Sur le PC Windows** (hors du dépôt) : Godot 4.8 et sa référence des classes dans `~\.local\tools\godot-4.8`, commandes `godot` et `gdlint` dans `~\.local\bin`. `api.py` et `gdlint` y marchent ; `capture.sh` reste réservé au cloud (Xvfb).
- **Linter** : `gdlint scripts tests` (gdtoolkit 4.8), réglé dans `gdlintrc` sur les conventions du projet (lignes de 160 caractères au plus, `L`, `H`, `W` pour les dimensions, alias en capitales des autoloads dans les tests ; ordre des déclarations et nombre de méthodes non vérifiés). Aucun problème aujourd'hui.
- **Skills Godot de la communauté** (`.claude/skills/godot-*`) : 12 skills de [godot-claude-code-skills](https://github.com/MindsMaster/godot-claude-code-skills) (MIT, Godot 4.7.2) sur GDScript, 3D, shaders, audio, animation, performance, interface, données, architecture, tests sans affichage et entrées ; détail et choix dans `.claude/skills/THIRD_PARTY.md`. Les règles du projet passent avant leurs conseils.
- **Skill `godot-4-8`** (`.claude/skills/godot-4-8/`) : marche à suivre pour vérifier une API, tester et capturer. `scripts/api.py Camera3D frustum` affiche les signatures et valeurs par défaut exactes de la 4.8 (classes parentes comprises), `--find look_at` cherche un membre dans toutes les classes ; `scripts/capture.sh <dossier> "<actions>" "<instants>"` fait des captures Vulkan en qualité Basse et une planche contact.

### Banc d'essai du pêcheur

```powershell
& $godot --path . res://tests/fisher_lab.tscn -- --sheet=run,walk --measure
```

`--sheet` enregistre une planche par animation dans `captures/lab_<nom>.png` ; `--measure` affiche la pire traversée bras-corps et le pire à-coup de chacune.

### Tests automatiques par captures

```powershell
& $godot --path . -- --auto=0.3:qualite_0,1.0:entrer,3.6:avancer,5.0:stop --shots=0.8:actuel,4.6:actuel
```

Actions possibles pour `--auto` : regard_<lacet>_<hauteur> (regard du joueur imposé, en degrés), voir_talents / voir_musee / voir_atelier / voir_defis / voir_depart (caméra devant un lieu du village), entrer, partir (départ d'une run au grand ponton), village (referme le récapitulatif et rentre au village), talents / cabane / defis / atelier / ponton (ouvre ou referme le panneau du lieu), perles (+50), avancer, gauche, stop, vue, pause, menu, debout (pêcheur debout sans quitter le menu), pecher1 / pecher2 / pecher3 (s'installer à un spot ; une run part d'elle-même si besoin), bot (le jeu pêche tout seul), lever, courir / marcher, inspecter, geste0 à geste5 (gestes d'attente), brandir / epaules / hourra (réactions), profil / face / cameranormale (caméra de contrôle sur le pêcheur), continuer, comptoir ou marchand (va à l'étal et ouvre le marchand entre deux manches), finmanche / suivante (referme le bilan ou le marchand et lance la manche suivante) / nouvellerun (run), relance / acheterobjet (premier objet de l'offre) / objet_<id> (donne ou retire un objet, ex. objet_trefle), or (+500), acheter (un niveau de canne), sauver, aquapedia, forcer_<rang> (ex. forcer_legendaire) et mutation_<id> (ex. mutation_dore) pour imposer les prochains tirages, normal pour revenir au hasard, prises_<n> (simule n prises), attraper (prise immédiate), clic / declic, sanshud, plan_rive / plan_cabane / plan_comptoir / plan_camp / plan_prairie / plan_eau / plan_haut / plan_soleil / plan_hameau / plan_ferme / plan_cimetiere / plan_lune / suivre_<animal> (canards, heron, grenouille, nenuphar, oiseau, mouettes, papillon, libellule) / menace_<x> (présence de la silhouette du ciel imposée, de 0 à 1) / menace (la rend à la partie) / manche_<n> (saute à la manche n ; 2 = 1-B, manche boss ; 3 et 4 = 2-A et 2-B, à la Rivière) / bilan (referme le bilan de manche comme le joueur) / plan_riviere / plan_barque / plan_berge / plan_lavoir / plan_moulin / plan_pont / plan_exvoto (vues de la Rivière) / offrande (appelle le boss) / bossphase_<n> (en plein combat du boss, saute à la phase n ; 4 = presque sortie) / qualite_<0-3>, msaa_<0-3>, echelle_<x>, ssao_<0|1>, ombres_<0|1> (réglages graphiques un par un, pour isoler un défaut d'affichage) / materiel_<n> (toutes les améliorations au niveau n) / effrayer (tous les animaux s'enfuient) (cadres fixes pour comparer avant et après ; plan_fin pour revenir), mesure / finmesure (temps par image). Avec `--auto` ou `--shots`, la partie est sauvegardée dans `user://debug/` : la vraie sauvegarde n'est jamais touchée. Points de vue pour `--shots` : actuel, principal, pecheur, poissons, visage, canne, debout, dos. Les images vont dans `captures/`.

## Organisation

| Dossier | Contenu |
|---|---|
| `scenes/` | une scène par système (zone, éclairage, pêcheur, bouchon, ligne, menus, joueur) |
| `scripts/ui/` | thème (`ui_theme.gd` : couleurs, polices, boutons, touches, tampons), boîtes tracées à la main (`worn_box.gd`), feuillet commun des panneaux et choix au clavier (`sheet.gd`), jauge à l'encre (`ink_bar.gd`), icônes gravées en code (`ui_icon.gd`), portraits d'espèces (`fish_icon.gd`), HUD, marchand, Aquapédia, menus, rappel des touches |
| `scripts/player/` | déplacement et caméra de balade |
| `scripts/meshes/` | constructeurs de formes par le code (`SmoothMesh` : lisse ; `LowPolyMesh` : petites particules) et modèles des poissons |
| `scripts/world/` | étang, eau, éclairage, comptoir et marchand, lieux du village (`village_places.gd`) |
| `scripts/fishing/` | pêcheur, bouchon, ligne, poissons, contrôleur de la boucle de pêche |
| `scripts/descent/` | la descente : règles, déroulé, décors sous l'eau, affichage, remontée |
| `scripts/autoload/` | EventBus (signaux), GameState (état sauvegardé), EconomyManager (or, prises, améliorations), RunState (manches, lancers, quota), MetaManager (perles, talents, déblocages, défis, pêcheurs), SaveManager, AudioManager (sons générés) |
| `scripts/core/` | BigNumber (grands nombres), CatchTable (rangs de collection), Conditions (déblocages et défis), touches |
| `scripts/data/` | raretés, mutations, améliorations, objets, talents, pêcheurs, défis, zones sous l'eau |
| `tests/` | tests sans affichage de l'économie et de la sauvegarde |
| `resources/` | palette centrale, données des poissons, améliorations, objets, talents, pêcheurs et défis (.tres) |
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
- Fluidité du rendu (herbe, eau) mesurée seulement sur une RTX 2080 Ti : à vérifier sur un GPU intégré et en qualité Basse (OpenGL vu seulement en captures, sans carte graphique) (voir « Sur un petit ordinateur »).
- Découper `fisher.gd` (locomotion, gestes, inspection) ; les pièces du corps sont déjà dans `fisher_body.gd`.
- Transformer les scénarios `--auto` en tests de non-régression.
- Exposer les réglages avec `@export` ; niveaux de détail et options graphiques.
- Remplacer à terme les sons générés par de vrais fichiers audio.
