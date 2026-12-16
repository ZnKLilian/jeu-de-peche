# Rogue-lite de pêche 3D (Godot 4.8)

Cahier des charges : [PROMPT.md](PROMPT.md) · Plan : [PLAN.md](PLAN.md) · Consignes de travail : [CLAUDE.md](CLAUDE.md)

## Reprendre le travail

1. **Où on en est** : étapes 1 (nettoyage), 2 (run minimale), 3 (marchand de manche) et 4a (village : perles et arbre des talents) de la refonte faites, voir « État actuel » ci-dessous. Les étapes 3 et 4a n'ont pas encore été essayées dans Godot.
2. **Ce qu'il faut faire d'abord** : ouvrir le projet dans l'éditeur Godot (il enregistre les nouvelles classes `TalentData`, `TalentPanel`, `TalentTree` ; sans cela les tests sans affichage ne les connaissent pas), lancer les tests sans affichage, puis jouer à la main : village, arbre, départ du ponton, quatre manches, le marchand, une défaite, retour au village, achat d'un talent, reprise avec Continuer.
3. **Étape suivante** : 4b, le reste du village (pêcheurs de départ, défis, musée de l'Aquapédia qui débloque du contenu ; voir [PLAN.md](PLAN.md), « Ordre des travaux »).
4. **Décisions déjà prises** : dans [PROMPT.md](PROMPT.md), « Journal des modifications v3 → v4 » (validées, et choix par défaut à contester).
5. **Version de Godot : 4.8 stable** (fixée dans `project.godot`). Ne pas ouvrir le projet avec une version plus ancienne : la 4.7 réécrit `config/features` et peut ne pas connaître certaines API.

Plusieurs scripts récents n'ont pas encore leur fichier `.uid` (`run_state.gd`, `run_panel.gd`, `shop_panel.gd`, `item_data.gd`, `talent_data.gd`, `talent_panel.gd`, `talent_tree.gd`…) : Godot les crée à la première ouverture du projet (à commiter ensuite).

## Changement de cap : rogue-lite (refonte en cours)

Le jeu devient un **rogue-lite** : une run de 8 zones, deux manches par zone (normale puis boss), un quota d'or à tenir avec un nombre de lancers limité, un marchand entre les manches, et une méta-progression (perles, arbre de talents, Aquapédia, pêcheurs de départ, défis) au village autour de la mare. Cahier des charges : [PROMPT.md](PROMPT.md) v4 ; inventaire de ce qui est gardé, transformé ou supprimé : [PLAN.md](PLAN.md).

## État actuel : village, perles et arbre des talents (étape 4a de la refonte)

**Le village** est l'étang hors run. Fichiers : `scripts/world/talent_tree.gd` (l'arbre en 3D), `scripts/ui/talent_panel.gd` (son panneau), `scripts/data/talent_data.gd` et `resources/talents/` (les 24 talents), règles dans `scripts/autoload/economy_manager.gd` (« Talents du village ») et `run_state.gd` (perles de fin de run).

- **Nouvelle partie**, ou **Continuer** sans run en cours : on arrive **au village** (titre « Village »). En haut à gauche, les **perles** remplacent l'or.
- **Partir en run** : au **bout du ponton**, **E** (« Partir en run · manche 1-A ») ; le pêcheur s'installe et la manche 1-A commence. Au village, les autres spots ne pêchent pas (l'invite renvoie au ponton) et l'étal est fermé.
- **Arbre des talents** : un vieux chêne en face du comptoir, de l'autre côté de l'entrée du ponton (T : voyage rapide, « Arbre des talents »), puis **E**. Une perle pend sous ses feuilles pour chaque talent acheté. Pendant une run, il ne s'ouvre pas.
- **Perles** de fin de run, gagnée ou perdue : 1 par manche normale réussie, 3 par manche boss réussie, +10 pour une victoire, au moins 1. Une victoire en 4 manches rapporte 18 perles. Elles s'affichent dans le récapitulatif, dont le bouton principal devient **« Retour au village »** (Entrée).
- **Arbre** : 3 branches de 8 talents, chacun de 1 à 3 niveaux ; un talent s'ouvre quand le précédent de sa branche a au moins un niveau. Prix : de 2 perles (premiers talents) à 18 (Grande sacoche) ; 370 perles pour tout l'arbre.
  - **Pêcheur** : Patience (−5 % d'attente /niv., 3), Réflexes (+8 % de fenêtre de ferrage, 3), Fil tressé (+8 % de zone verte, 3), Poignet solide (+8 % de remontée, 3), Lancer d'expert (+5 % de chance sur un lancer parfait, 2), Coup parfait (Parfait +0,05, 3), Série (combo +1 % par prise, 2), Sang-froid (une fois par run, le premier échec rend son lancer).
  - **Fortune** : Œil du connaisseur (+4 % de valeur, 3), Bonne étoile (+5 % de chance, 3), Économe (+1 or par lancer non utilisé, 3), Écailles brillantes (+20 % de chances de mutation, 3), Reflets rares (+15 % de valeur des mutants, 2), Collectionneur (+50 % au bonus de l'Aquapédia, 2), Nacre (+1 perle par boss, 2), Pluie de perles (+20 % de perles, 2).
  - **Marchand** : Bourse de départ (+10 or au départ, 3), Marchandage (−6 % sur les objets, 3), Matériel d'occasion (−6 % sur les améliorations, 3), Bagou (1 relance gratuite par visite, 2), Prix d'ami (−15 % sur les lancers en plus, 2), Vitrine garnie (+1 objet proposé), Départ matinal (+1 lancer par manche), Grande sacoche (+1 emplacement d'objet).
- **Sauvegarde** : perles et talents dans le fichier (même version 4 ; une sauvegarde sans eux part de zéro perle). Le menu principal affiche « Au village · N perles » quand aucune run n'est en cours.
- **Mod menu** : section « Perles et talents » (+10, +100, vider ; talents au max ou à zéro, sans remboursement).

**Écrit sans être lancé** : toute l'étape 4a (village, arbre, perles, talents, panneau, tests). Rien n'a été vu dans Godot : la place de l'arbre (il peut gêner un buisson ou le sentier), la hauteur du panneau des talents en 1080p, le mod menu plus haut d'une section, l'équilibrage des prix.

## Marchand de manche (étape 3 de la refonte)

**Une run = quatre manches à l'étang**, en attendant les vraies zones (étape 5). Règles dans `scripts/autoload/run_state.gd`, bilans dans `scripts/ui/run_panel.gd`, marchand dans `scripts/ui/shop_panel.gd`.

| Manche | Lancers | Quota |
|---|---|---|
| 1-A | 10 | 60 |
| 1-B (boss, sans boss ni règle spéciale pour l'instant) | 8 | 125 |
| 2-A | 10 | 154 |
| 2-B (boss) | 8 | 319 |

- **Une run** part du bout du ponton (voir le village). L'or, les améliorations et les objets repartent de zéro (sauf l'or de départ du talent Bourse) ; l'Aquapédia, les records, les statistiques, les perles et les talents sont gardés.
- **En haut à gauche** : or en poche, manche (pastille BOSS), quota (or / quota, jauge qui passe au vert une fois atteint), lancers restants. Entre deux manches : « Avant la manche 1-B », lancers de la prochaine manche et rappel « E : marchand à l'étal ».
- **Un lancer** est compté quand la ligne part. Casse, fuite ou ferrage raté : le lancer est perdu. Sans lancer, le clic ne fait rien.
- **Fin de manche** : toute seule un peu après le dernier lancer (ligne rentrée), ou plus tôt avec **Entrée**. Chaque lancer non utilisé rapporte 3 pièces, puis le quota est prélevé sur l'or en poche. Pas assez : la run est perdue.
- **Bilan de manche** (quota atteint) : or en poche, bonus des lancers, intérêts (Bas de laine), quota, reste, prochaine manche. « Aller au marchand » referme le bilan (en pêche, le pêcheur se relève).
- **Marchand** : entre deux manches, à pied jusqu'à l'étal du comptoir (T : voyage rapide), puis **E**. Pendant une manche, l'étal est fermé. On y trouve :
  - **Objets à effet** : 3 tirés au hasard parmi 10, 5 emplacements. Prix de base 9 à 14, qui suit ensuite la hausse des quotas (×1,6 par manche). Vente : moitié du prix payé.
  - **Relance** de l'offre : 5, +2 à chaque relance de la visite.
  - **Améliorations** : canne +25 % de valeur, appât −12 % d'attente, ligne +12 % de tolérance, moulinet +15 % de remontée, hameçon +12 % de fenêtre, chance +15 %. Prix : base (15 à 30) × 1,5^niveau. Remises à zéro à chaque run. Plus de tiroir Tab.
  - **Lancers en plus** pour la manche suivante : 8, +50 % à chaque achat de la run.
  - **Lancer la manche** (bouton ou Entrée) ; Échap referme sans lancer.
- **Les 10 objets** (`resources/items/`) : Trèfle à quatre feuilles (+40 % de chance), Ver doré (Communs et Peu communs ×1,5), Plume de héron (une prise Rare ou mieux rend un lancer), Bouchon fétiche (Parfait ×2), Bas de laine (+10 % de l'or en fin de manche, au plus 20 % du quota), Écaille dorée (mutants ×2), Plomb lesté (combo +10 % par prise), Montre à gousset (+2 lancers par manche), Gant de cuir (le premier échec de la manche rend son lancer), Hameçon double (une prise sur cinq compte deux fois).
- **Récapitulatif de fin de run** (gagnée ou perdue) : raison de la défaite, perles gagnées, manches gagnées, prises, or pêché, Parfaits, durée, meilleure prise, graine. « Retour au village » (Entrée) ou « Menu principal ».
- **Combo** remis à zéro à chaque manche ; **première prise de la run** garantie.
- **Sauvegarde** : le début de la manche en cours, ou l'arrivée chez le marchand (or, améliorations, objets, compteurs). Quitter chez le marchand puis Continuer revient à l'arrivée chez lui, avec la même offre. Une run finie n'est pas gardée.
- **Matériel visible** : nouvelle allure tous les deux niveaux d'amélioration (2, 4, 6, 8).

**Vu dans Godot (4.7.2)**, pendant les captures de la qualité graphique : une run démarre, la barre de manche s'affiche (« Manche 1-A · 0 / 60 · 10 lancers »), on s'installe au ponton, sans erreur de script dans la console.
**Relu sans être lancé** : la fin de manche, les bilans, la reprise de sauvegarde, le mod menu et leurs tests (écrits, jamais lancés).
**Écrit sans être lancé** : tout le marchand (étape 3), ses objets et ses tests.

### Mod menu (triche)

Pour essayer le jeu sans tout rejouer : **Options → Essais → Mod menu**, puis **F8** en jeu (ou « Mod menu » dans la pause). Fichier : `scripts/ui/mod_menu_panel.gd`, réglages dans `scripts/core/cheats.gd`.

- **Or** : +100, +10 k, +1 M, ×10, juste le quota, vider.
- **Améliorations** : chaque niveau −, +, +10 ; tout à 0 ; tout au max (100 pour celles sans plafond).
- **Run** : +1 / +5 lancers, lancers infinis, gagner ou perdre la manche (ouvre le bilan), aller à une manche, nouvelle run.
- **Prochaines prises** : rareté et mutation imposées (ou hasard), prise immédiate (installé, ligne rentrée), 10 prises simulées.
- **Aquapédia** : tout débloquer (rang Diamant, records à la taille maximale) ou tout effacer.
- **Monde** : moment de la journée, vitesse du jeu (×0,25 à ×4), « tout redevient normal ».

L'or et le matériel donnés deviennent le départ de la manche : ils restent si on quitte puis reprend. Lancers infinis, vitesse et tirages imposés ne sont pas enregistrés ; ils repartent à zéro quand on décoche l'option, et la vitesse revient à ×1 au menu principal.

### Nettoyage (étape 1)

- **Retirés** : aides automatiques (pêcheur engagé, moulinet auto, nasse, bateau, drone), vivier, vente rapide et automatique, gains d'absence et écran de retour, bourriche limitée et vente au comptoir, triple pitié, rangs Ancestral à Secret, achats ×10 / ×100 / Max.
- **Chaque prise rapporte directement son or.** La carte de prise affiche la somme gagnée.
- **Comptoir** : étal du marchand de manche (E, entre deux manches).
- **Bourriche d'osier** : simple décor près du pêcheur assis, elle se remplit au fil des prises de la séance.
- **Sauvegarde** : version 4. Les sauvegardes de l'incrémental (versions 1 à 3) sont ignorées : « Continuer » n'apparaît pas avec une ancienne sauvegarde. Plus de contrôle d'horloge.
- Le dipneuste et la carpe étoilée sont mis de côté dans `resources/fish_reserve/` (passés en Mythique) pour les zones à débloquer.
- Les objectifs restent (sans ceux de vente, de bourriche et d'aides) jusqu'aux défis de méta.

Pas essayés non plus dans Godot : le cycle jour-nuit, le matériel visible, les motifs des poissons et le repli des objectifs.

## Raretés et collection (étape 5, 2e partie)

**Raretés**
- **14 espèces dans l'étang** : 4 communes (gardon, rotengle, ablette, goujon), 3 peu communes (perche, tanche, brème), 3 rares (brochet, carpe commune, sandre), 2 épiques (carpe miroir, silure), 1 légendaire (carpe koï), 1 mythique (brochet roi).
- **Tirage** : le rang d'abord (Commun 60 %, Peu commun 25 %, Rare 10 %, Épique 4 %, Légendaire 0,9 %, Mythique 0,1 %), puis l'espèce. Chaque spot a ses affinités : le rocher favorise perche, goujon, sandre et silure ; la roselière, rotengle, tanche, brochet et carpe miroir.
- **Chance** : nouvelle amélioration (+2 % par niveau, sans palier, plafond +300 %), plus +10 % sur un lancer parfait. Elle multiplie les poids de Rare et au-dessus, puis tout est renormalisé.
- **Mutations** : Doré 1,5 % (×3), Géant 1 % (×2, plus grand), Albinos 0,3 % (×5), Phosphorescent 0,15 % (×8), Cristal 0,04 % (×20), Cosmique 0,01 % (×50). Chacune a son apparence (satiné, lumineux…). Les mutations de météo (Gelé, Électrique…) sont prêtes et arriveront avec la météo.
- **Présentation** plus longue pour les grandes raretés (1,5 s Rare, 2 s Épique, 3 s Légendaire, 4 s Mythique), halo coloré et carillon propre à chaque palier.

**Aquapédia (touche C)**
- Fiche par espèce : portrait, nombre de prises, record de taille, rang Bronze, Argent, Or ou Diamant, et vraie probabilité (au spot où l'on pêche, sinon moyenne de l'étang).
- Seuils : 1, 10, 40, 150 prises (Commun à Rare) ; 1, 4, 15, 50 (Épique, Légendaire) ; 1, 2, 5, 15 (Mythique).
- Chaque rang donne +0,5 % de valeur à toutes les prises ; une page complète, +5 %. (Deviendra des déblocages et des perles.)
- Espèces inconnues en silhouette « ??? ».

Pas encore là : zones de la run, boss, coffres repêchés.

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

## Économie et sauvegarde

**Économie**
- **Or** en haut à gauche. Les grands nombres s'écrivent 1,25 K, 3,4 M, puis B, T, aa, ab…
- **Valeur d'une prise** : valeur de l'espèce × rareté × taille (×0,8 pour la plus petite, ×1,5 pour la plus grande) × bonus de canne × 1,25 si « Parfait » × combo.
- **Comptoir de l'étang**, près du ponton, avec son marchand : « E : Améliorations ».
- **Améliorations**, chez le marchand entre deux manches : canne (valeur), appât (attente plus courte), ligne (zone verte plus large), moulinet (remontée plus rapide), hameçon (fenêtre de ferrage « Parfait » plus large), chance (raretés). Un niveau à la fois, prix × 1,5 par niveau, sans paliers. L'ancien tiroir à droite (`economy_hud.gd`) n'est plus ouvert.
- **Matériel visible** (`gear_look.gd`, `creel_basket.gd`) : aux niveaux 10, 25, 50 et 100, chaque amélioration change d'allure. Canne (brins, ligatures, anneaux), moulinet (couleurs, puis double manivelle), fil, hameçon et appât sous le bouchon, trèfle au chapeau pour la Chance.
- **Motifs des poissons** (`fish_pattern.gd`) : barres de la perche, virgules du brochet, plaques de la koï, grandes écailles de la carpe miroir, marbrures du silure… Chaque forme est décrite une seule fois sur le flanc déplié, puis posée sur le modèle 3D et sur le portrait de l'Aquapédia. Réglages par espèce : `pattern`, `color_pattern` et `barbels` (barbillons) dans son fichier `.tres`.
- **Objectifs** à gauche : un pour tout de suite, un pour bientôt, un pour plus tard, avec une récompense en or. Après quelques secondes, seul le premier reste affiché ; les autres reviennent quand un objectif est rempli. Les premiers servent de tutoriel, puis ils continuent sans fin.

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

En ligne de commande, depuis le dossier du projet (remplacer le chemin par celui de ton exécutable Godot) :

```powershell
$godot = "C:\chemin\vers\Godot_v4.8-stable_win64.exe"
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

Vérifié en captures (Godot 4.7.2, scénario `--auto`) : Basse, Moyenne et Haute s'affichent sans défaut au bout du ponton. Éteindre la SSAO en cours de partie noircissait les objets au matériau standard (pêcheur, barque, comptoir) : elle reste donc toujours allumée, au plus bas hors Haute. Pas encore essayé : le rendu OpenGL (l'eau lit la profondeur de l'image) et une vraie machine faible.

### Commandes

| Touche | Action |
|---|---|
| ZQSD (AZERTY) ou WASD (QWERTY), ou flèches | se déplacer |
| Maj | courir ; en gardant la touche, le pêcheur prend de l'élan (de 5 à 8 m/s), puis passe en course ninja après 5 s (14 m/s) |
| T | voyage rapide : plan de l'étang, puis un clic ou le numéro du lieu |
| Souris | regarder |
| V | vue 1re / 3e personne |
| E | s'installer à un spot / se relever / marchand à l'étal du comptoir (entre deux manches) |
| Entrée | finir la manche tout de suite ; dans un bilan, continuer |
| F8 | mod menu (si l'option Essais → Mod menu est cochée) |
| C | Aquapédia |
| F | inspecter la canne |
| Clic gauche ou Espace | lancer (maintenir), ferrer, tendre la ligne (maintenir) |
| Échap | pause (en balade) ou se relever (en pêche) |
| H | masquer ou réafficher le rappel des touches (choix retenu) |
| F1 (au menu, débogage) | changer de point de vue |

### Tests sans affichage

```powershell
& $godot --headless --path . res://tests/test_runner.tscn
```

Grands nombres, formules des améliorations, valeur des prises, prises et achats, run (quotas, lancers, bonus, victoire, défaite, reprise au début de la manche), mod menu (lancers, saut de manche), marchand (offre, achat, vente, relance, lancers en plus, reprise chez le marchand), effets des dix objets, perles et talents (arbre, déblocage en chaîne, effets sur la run, perles de fin de run), objectifs, sauvegarde (aller-retour, fichier abîmé, export / import, version inconnue, anciennes sauvegardes ignorées), table des raretés sur 10 millions de tirages, mutations, Aquapédia. Environ 20 s. Les tests écrivent dans un dossier à part.

### Banc d'essai du pêcheur

```powershell
& $godot --path . res://tests/fisher_lab.tscn -- --sheet=run,walk --measure
```

`--sheet` enregistre une planche par animation dans `captures/lab_<nom>.png` ; `--measure` affiche la pire traversée bras-corps et le pire à-coup de chacune.

### Tests automatiques par captures

```powershell
& $godot --path . -- --auto=1.0:entrer,3.6:avancer,5.0:stop --shots=0.8:actuel,4.6:actuel
```

Actions possibles pour `--auto` : entrer, avancer, gauche, stop, vue, pause, menu, debout (pêcheur debout sans quitter le menu), pecher1 / pecher2 / pecher3 (s'installer à un spot), bot (le jeu pêche tout seul), lever, courir / marcher, inspecter, geste0 à geste5 (gestes d'attente), brandir / epaules / hourra (réactions), profil / face / cameranormale (caméra de contrôle sur le pêcheur), continuer, comptoir ou marchand (va à l'étal et ouvre le marchand entre deux manches), finmanche / suivante (referme le bilan ou le marchand et lance la manche suivante) / village (referme le récapitulatif et revient au village), partir (part en run depuis le village, sans marcher jusqu'au ponton ; à mettre après « entrer » pour les anciens scénarios), arbre (va à l'arbre et ouvre ses talents, ou le referme), perles (+50), relance / acheterobjet (premier objet de l'offre) / objet_<id> (donne ou retire un objet, ex. objet_trefle), or (+500), acheter (un niveau de canne), sauver, aquapedia, forcer_<rang> (ex. forcer_legendaire) et mutation_<id> (ex. mutation_dore) pour imposer les prochains tirages, normal pour revenir au hasard, prises_<n> (simule n prises), attraper (prise immédiate), clic / declic, sanshud, plan_rive / plan_cabane / plan_comptoir / plan_camp / plan_prairie / plan_eau / plan_haut / plan_soleil / suivre_<animal> (canards, heron, grenouille, nenuphar, oiseau, mouettes, papillon, libellule) / heure_<h> (ex. heure_19.5, l'essai commence à 11 h) / cycle (laisse filer le temps) / qualite_<0-3>, msaa_<0-3>, echelle_<x>, ssao_<0|1>, ombres_<0|1> (réglages graphiques un par un, pour isoler un défaut d'affichage) / materiel_<n> (toutes les améliorations au niveau n) / effrayer (tous les animaux s'enfuient) (cadres fixes pour comparer avant et après ; plan_fin pour revenir), mesure / finmesure (temps par image). Avec `--auto` ou `--shots`, la partie est sauvegardée dans `user://debug/` : la vraie sauvegarde n'est jamais touchée. Points de vue pour `--shots` : actuel, principal, pecheur, poissons, visage, canne, debout, dos. Les images vont dans `captures/`.

## Organisation

| Dossier | Contenu |
|---|---|
| `scenes/` | une scène par système (zone, éclairage, pêcheur, bouchon, ligne, menus, joueur) |
| `scripts/ui/` | thème (`ui_theme.gd` : couleurs, polices, boutons à relief, pastilles, touches), icônes dessinées en code (`ui_icon.gd`, aucune image), boutons à icône, HUD, boutique, Aquapédia, menus, rappel des commandes |
| `scripts/player/` | déplacement et caméra de balade |
| `scripts/meshes/` | générateurs low-poly (formes biseautées, poissons) |
| `scripts/world/` | étang, eau, éclairage, comptoir et marchand |
| `scripts/fishing/` | pêcheur, bouchon, ligne, poissons, contrôleur de la boucle de pêche |
| `scripts/autoload/` | EventBus (signaux), GameState (état sauvegardé), EconomyManager (or, prises, améliorations, objectifs), RunState (manches, lancers, quota), SaveManager, AudioManager (sons générés) |
| `scripts/core/` | BigNumber (grands nombres), CatchTable (tirage des raretés, rangs de collection), touches |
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
- Fluidité du rendu (herbe, eau) mesurée seulement sur une RTX 2080 Ti : à vérifier sur un GPU intégré, en qualité Basse et en OpenGL (voir « Sur un petit ordinateur »).
- Découper `fisher.gd` (locomotion, gestes, inspection) ; les pièces du corps sont déjà dans `fisher_body.gd`.
- Transformer les scénarios `--auto` en tests de non-régression.
- Exposer les réglages avec `@export` ; niveaux de détail et options graphiques.
- Remplacer à terme les sons générés par de vrais fichiers audio.
