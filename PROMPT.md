# Prompt : jeu de pêche incrémental 3D (Godot) — v2

> **Modifications par rapport à la v1 (PDF)** — résumé en bas de fichier, section « Journal des modifications ».

---

## Rôle et objectif

Tu es un game designer spécialiste des jeux incrémentaux, un directeur artistique low-poly et un développeur Godot expert. Crée un jeu de pêche incrémental en 3D, complet, jouable et soigné, avec **Godot 4.8 (stable)** et GDScript typé, rendu Forward+. Vérifie les API dans la documentation 4.8 et n'utilise aucune fonction dépréciée.

- **Plateforme :** PC, souris et clavier, 1920×1080, redimensionnable, interface en français.
- **Priorités, dans l'ordre :** sensations du lancer et de la prise, propreté visuelle, rythme des récompenses, profondeur à long terme.
- **Ton :** détente, lumineux, satisfaisant.

## Direction artistique : low-poly propre et mat

Le rendu évoque un diorama de figurines peintes : net, doux, lisible, sans brillance.

- **Formes :** facettes nettes (flat shading), silhouettes simples et arrondies, arêtes vives légèrement biseautées. Aucun modèle qui ressemble à un cube ou une sphère bruts.
- **Matériaux :** StandardMaterial3D avec roughness entre 0,85 et 1, metallic à 0, spéculaire entre 0 et 0,2.
- **Textures :** aplats et dégradés doux par vertex colors ou atlas de palette. Grain très léger facultatif. Ni textures photo, ni normal maps bruitées.
- **Densité :** poissons de 200 à 800 triangles, décors de 100 à 500, pêcheur 1 500 au plus. Même échelle de détail partout.
- **Lumière :** un soleil chaud, une ambiance froide, ombres douces, SSAO discret, brouillard léger au loin, tonemapping AgX. Pas de lens flare. Glow faible, réservé aux prises rares.
- **Eau :** mate et stylisée, vagues à facettes, couleur selon la profondeur, écume nette autour des objets, reflets quasi absents.
- **Propreté :** MSAA 4x, aucun z-fighting, aucune intersection visible, beaucoup d'espace vide autour du bouchon.
- **Caméra de pêche :** vue 3/4 stable, FOV 45°, pêcheur en bas à gauche, eau sur environ 60 % de l'écran. En déplacement : voir « Menu principal et exploration ».

| Élément | Couleur |
|---|---|
| Ciel | #A9D6E5 |
| Eau claire / profonde | #5FB3B3 / #2E6F8E |
| Herbe / sable | #8DBF7A / #E8D5A9 |
| Bois / roche | #A9744F / #8C93A0 |
| Accent corail | #F07F6B |
| Panneaux / texte | #FFF6E9 / #2F3A4A |

Chaque zone décline cette palette. Seules les mutations à effet (Doré, Cristal, Phosphorescent, Cosmique, Gelé, Électrique, Volcanique, Fantôme, Prisme) s'écartent du mat, avec une émission douce (Doré : aspect satiné). Aucun asset externe obligatoire : modèles par ArrayMesh ou primitives combinées, effets par shaders et particules, chacun remplaçable facilement.

## Menu principal et exploration

- **Menu principal :** le diorama de l'étang (pêcheur assis au bout du ponton, en train de pêcher) sert de fond vivant au menu. Titre du jeu et boutons : Continuer (si une sauvegarde existe), Nouvelle partie, Options, Quitter.
- **Entrée en jeu :** après Continuer ou Nouvelle partie, le menu s'efface, la caméra glisse jusqu'au pêcheur, il range sa canne et se lève (environ 2 s, passable d'un clic), puis le joueur prend le contrôle.
- **Déplacement :** ZQSD ou WASD (détection automatique du clavier, touches modifiables), souris pour regarder, Maj pour courir, E pour interagir. Vue à la 3e personne par défaut ; V bascule en 1re personne (option mémorisée). Déplacement doux et sans saut, collisions simples, aucune chute hors de la carte.
- **Carte :** chaque zone est une petite carte à explorer : rives, ponton, sentiers, village ou comptoir, quelques recoins (coffres, énigmes plus tard). Rien d'immense : on traverse une zone en moins d'une minute.
- **Spots de pêche :** emplacements signalés (ponton, rochers, rives). E pour s'installer : la caméra passe en vue 3/4 de pêche ; Échap ou E pour se relever. Chaque spot peut avoir ses propres poids d'espèces.

## Village et stands

- **Village central** près de l'étang : base du joueur. On y trouve les stands de vente, l'aquarium, les artisans (cannes, appâts, équipement), le tableau des contrats et les départs vers les autres zones.
- **Comptoir dans chaque zone :** un petit hameau ou un ponton marchand avec un stand de vente et un marchand local, pour ne pas devoir revenir au village à chaque fois.
- **Vente uniquement aux stands** au début : on parle au marchand (E), on choisit quoi vendre (tout, par rareté, par espèce ; les favoris sont protégés).
- **Bourriche :** les prises du joueur vont dans une bourriche de capacité limitée (améliorable). Pleine, elle empêche de garder de nouvelles prises jusqu'à la prochaine vente.
- **Vente rapide :** amélioration achetée plus tard (vers la Rivière), qui permet de vendre depuis l'inventaire partout ; une seconde amélioration débloque la vente automatique par rareté.
- **Prises automatiques et hors ligne :** elles remplissent un vivier séparé (capacité améliorable) qu'on vend à un stand ; une fois la vente rapide achetée, il se vend aussi à distance.
- **Marché vivant :** chaque stand a ses préférences (familles demandées, prix du jour +10 à +50 %), des commandes de pêcheurs locaux et des marchands propres à certaines zones.

## Boucle de jeu

1. **Lancer :** maintenir le clic gauche (ou Espace), relâcher. La jauge oscille ; la zone 90 à 100 % donne +10 % de chance.
2. **Attendre :** 2 à 6 s au début, jamais moins de 0,5 s après améliorations. Ombres et petites touches font monter l'attente.
3. **Ferrer :** juste avant la plongée, le bouchon frémit brièvement (signal visuel et sonore, ~0,25 s). Cliquer en moins de 0,8 s après la plongée. Sous 0,35 s : « Parfait », +25 % de valeur.
4. **Ramener :** maintenir le clic fait monter la tension, relâcher la fait descendre. La prise avance tant que la tension est dans la zone verte. Casse après 0,5 s à 100 %, fuite après 1,5 s à 0 %.
5. **Découvrir, garder dans la bourriche, relancer** ; quand la bourriche est pleine, se lever et aller vendre au stand, améliorer, revenir pêcher.

- Combat de 3 s (Commun) à 12 s (Secret), avec des à-coups propres à chaque espèce.
- **Combo :** +5 % de valeur par prise manuelle consécutive, jusqu'à ×2 (20 prises). Il retombe à zéro sur un ferrage raté, une casse ou une fuite. Les prises automatiques n'affectent pas le combo.
- La première prise ne peut pas échouer (attente fixée à 2 s, combat court). Première prise en moins de 10 s après s'être installé au ponton, première vente en moins de 60 s (comptoir de l'étang à quelques pas du ponton), première amélioration en moins de 90 s.
- Toujours trois objectifs visibles : secondes, minutes, heures.

## Raretés et collection

| Rareté | Chance de base | Couleur | Symbole | Valeur | Déblocage |
|---|---|---|---|---|---|
| Commun | 60 % | gris #9AA0A6 | ● | x1 | départ |
| Peu commun | 25 % | vert #7FB069 | ▲ | x3 | départ |
| Rare | 10 % | bleu #5B8FD9 | ◆ | x10 | départ |
| Épique | 4 % | violet #9B72CF | ★ | x40 | départ |
| Légendaire | 0,9 % | or #E3B23C | ♛ | x200 | départ |
| Mythique | 0,09 % | rouge #D9594C | ✦ | x1 500 | départ |
| Ancestral | 0,009 % | ambre #B9783F | ⬢ | x8 000 | 1er prestige |
| Céleste | 0,0009 % | bleu ciel #8FD0E8 | ☾ | x50 000 | 3e prestige |
| Primordial | 0,00009 % | turquoise #2FA89A | ◎ | x400 000 | 6e prestige |
| Secret | 0,00001 % | arc-en-ciel pastel | ? | x5 000 000 | 10e prestige |

(Les symboles sont indicatifs : les dessiner comme icônes dans le style de l'interface.)

- **Rangs verrouillés :** leur chance revient au Commun tant qu'ils ne sont pas débloqués. Ils apparaissent en « ??? » dans l'Aquapédia.
- **Chance :** elle multiplie les poids de Rare et au-dessus par (1 + bonus), puis le total est renormalisé à 100 %.
- **Triple pitié :** Légendaire ou mieux garanti à la 150e prise sans en obtenir, Mythique ou mieux à la 1 500e, Ancestral ou mieux à la 15 000e. Chaque compteur repart à zéro dès qu'une prise atteint son seuil ; il est conservé au prestige. La jauge Ancestral n'apparaît et ne compte qu'une fois ce rang débloqué. Jauges visibles.
- **Mutations permanentes :** Doré 1,5 % (x3), Géant 1 % (x2), Albinos 0,3 % (x5), Phosphorescent 0,15 % (x8), Cristal 0,04 % (x20), Cosmique 0,01 % (x50).
- **Mutations de circonstance** (1 % quand la condition est active) : Gelé sous la neige (x4), Électrique sous l'orage (x6), Volcanique au volcan (x10), Fantôme par nuit de brume (x15), Prisme après la pluie (x30).
- **Cumul :** une mutation par poisson, deux après le 2e prestige. Avec deux mutations, leurs multiplicateurs s'additionnent (Doré x3 + Cristal x20 = x23).
- **Valeur finale :** valeur de l'espèce × valeur de base de la zone × rareté × mutation × taille (0,8 à 1,5) × bonus (améliorations, perles, talents, reliques, Aquapédia, Parfait) × combo.
- **168 espèces :** 16 par zone (4 communes, 3 peu communes, 3 rares, 2 épiques, 1 légendaire, 1 mythique, 1 ancestrale, 1 céleste), plus 5 Primordiaux et 3 Secrets. S'y ajoutent 3 espèces saisonnières par saison (12), rangées dans une page « Saisons » de l'Aquapédia.
- **Obtention des ultra-rares :** le tirage aléatoire reste possible mais n'est qu'un bonus. Chaque Primordial a une source garantie (boss renforcé, élevage, événement rare ou expédition) ; chaque Secret est caché derrière une énigme dont la résolution garantit la prise. Les Célestes bénéficient d'un bonus de chance lié à l'Aquapédia de leur zone.
- **Coffres repêchés :** 2 % des prises ; appâts, Coquillages ou reliques à bonus permanents. (Les perles restent exclusivement la monnaie de prestige.)
- **Aquapédia :** records de taille, rangs Bronze, Argent, Or et Diamant par espèce, bonus permanent par rang et par page, probabilités réelles consultables. Seuils des rangs selon la rareté :

| Rareté | Bronze | Argent | Or | Diamant |
|---|---|---|---|---|
| Commun à Rare | 1 | 10 | 50 | 250 |
| Épique, Légendaire | 1 | 5 | 25 | 100 |
| Mythique, Ancestral | 1 | 3 | 10 | 30 |
| Céleste, Primordial, Secret | 1 | 3 | 5 | 10 |

| Zone | Coût d'accès | Valeur de base | Ambiance et particularité |
|---|---|---|---|
| Étang | gratuit | x1 | nénuphars, apprentissage |
| Rivière | 1 000 | x8 | courant qui fait dériver le bouchon |
| Mangrove | 10 000 | x22 | racines où la ligne s'accroche |
| Océan | 50 000 | x60 | houle, grosses prises |
| Banquise | 400 000 | x180 | pêche sous la glace |
| Récif | 2,5 M | x500 | bancs de poissons |
| Volcan | 20 M | x1 400 | eau chaude, ligne qui s'use |
| Abysses | 150 M | x4 000 | nuit, pêche à la lanterne |
| Cité engloutie | 1,2 B | x12 000 | ruines, reliques, énigmes |
| Lac cosmique | 10 B | x35 000 | étoiles, faible gravité |

## Diversité et longévité

- **Techniques**, chacune avec son mini-jeu : ligne classique, mouche (rythme), harpon (visée), pêche sous glace (réflexes), lanterne (attirer puis ferrer), filet (tracer un banc).
- **Comportements :** nerveux, lourd, sauteur, rusé, électrique, fuyard. Chacun change la façon de combattre.
- **Appâts et équipement :** 20 appâts et 40 cannes, moulinets et flotteurs à collectionner, qui ciblent familles, raretés ou mutations.
- **Boss :** un poisson géant par zone, combat en 3 phases, relique unique. Il revient en version renforcée après chaque prestige.
- **Contrats et expéditions :** commandes de pêcheurs locaux, sorties de 1 à 8 h avec butin.
- **Élevage :** croiser deux poissons de l'aquarium pour obtenir des mutations et des variantes.
- **Saisons et tournois :** 4 saisons en jeu avec espèces propres, tournoi hebdomadaire local contre des rivaux simulés.
- **Second prestige « Grand reflux » :** après 10 prestiges, débloque des constellations de bonus et des versions « ancrées dans le temps » des zones.

## Progression

Le premier poisson commun de l'étang vaut 5 pièces d'or. Coût d'une amélioration : base × 1,15^niveau. Achat x1, x10, x100 et max.

| Amélioration | Effet par niveau | Coût de base |
|---|---|---|
| Canne | +8 % de valeur | 10 |
| Appât | −2 % d'attente | 25 |
| Ligne | +2 % de tolérance à la tension | 50 |
| Moulinet | +2 % de vitesse de remontée | 75 |
| Hameçon | +1 % de fenêtre de ferrage | 100 |
| Chance | +2 % sur les raretés | 250 |

- Effet de l'amélioration doublé aux niveaux 10, 25, 50 et 100, avec une célébration. Les réductions de durée sont plafonnées.
- **Automatisation :** pêcheur engagé (500), moulinet auto (3 000), nasse (60 000), bateau (3 M), drone (200 M) ; +40 % par niveau, 50 niveaux. Vivier (300, +20 % par niveau, +20 places), vente rapide (10 000), vente automatique (250 000). Chacun est visible dans le décor. En automatique, le bonus de Chance (améliorations, talents, reliques) est divisé par 2 ; les taux de base et la pitié restent identiques.
- **Prestige « Nouvelle marée » :** perles = partie entière de √(or gagné pendant la partie / 1 000 000), disponible à partir de 10 perles. Chaque perle non dépensée donne +2 % de valeur. Aquapédia, reliques, Coquillages et succès sont conservés.
- **Talents :** trois branches (Pêcheur, Flotte, Fortune) de 15 talents chacune.
- **Activités :** 3 quêtes par jour, 250 succès, coffre toutes les 10 minutes, événements (pluie, orage, neige, brume, pleine lune, banc doré, épave) toutes les 5 à 10 minutes.
- **Aquarium :** 12 emplacements, extensibles à 40, revenu passif selon la rareté exposée.
- **Hors ligne :** 50 % du revenu automatique et de l'aquarium, plafonné à 8 h, avec un écran de retour.
- **Rythme cible :** Rivière à 3 min, Océan à 15 min, premier prestige entre 2 et 3 h, Lac cosmique vers 20 h, Aquapédia complète (toutes espèces découvertes) au-delà de 150 h.

## Visuels et animations

- **Vie permanente :** respiration du pêcheur, herbe et arbres au vent, nuages, oiseaux, ombres de poissons, cycle jour-nuit, météo.
- **Lancer :** anticipation, fouet de la canne, ligne courbe physique, arc du bouchon, ondulations à l'impact.
- **Combat :** canne qui plie selon la tension, sillage, éclaboussures à facettes, ligne qui vire au rouge près de la casse.
- **Prise :** le poisson jaillit, fait un salto, se présente face à la caméra, puis sa carte affiche nom, rareté, poids, record et valeur.
- **Interface :** pièces qui volent vers le compteur, chiffres qui défilent, boutons qui s'écrasent et rebondissent.
- **Courbes :** squash and stretch, transitions de 0,15 à 0,35 s avec Tween, aucune apparition brusque.

| Rareté | Durée | Mise en scène |
|---|---|---|
| Commun, Peu commun | 0,8 s | petit saut, carte compacte non bloquante |
| Rare | 1,5 s | halo, gerbe de particules, carillon |
| Épique | 2 s | ralenti, zoom, traînée (GPUParticles3D avec RibbonTrailMesh) |
| Légendaire | 3 s | colonne de lumière, ciel assombri, fanfare |
| Mythique | 4 s | caméra orbitale, onde sur toute l'eau |
| Ancestral | 4,5 s | l'eau se retire, fossiles et tambours |
| Céleste | 5 s | aurore, le poisson descend du ciel |
| Primordial | 6 s | le monde passe en silence puis explose de couleurs mates |
| Secret | 8 s | scène unique par espèce, musique dédiée |

Toute mise en scène se passe d'un clic.

## Interface et audio

- **Style :** panneaux crème mats, coins arrondis, ombre douce, police ronde et lisible, icônes dessinées dans le même style.
- **HUD :** or, revenu par seconde et remplissage de la bourriche en haut, objectifs à gauche, boutique des améliorations repliable à droite, jauges de pitié en bas. Rien ne cache le bouchon. En déplacement, HUD allégé et invite « E » près des stands et spots.
- **Menus :** boutique, inventaire, Aquapédia, aquarium, zones, talents, quêtes, succès, statistiques, options. La boutique des améliorations reste accessible partout ; seule la vente demande un stand (jusqu'à la vente rapide).
- **Confort :** tutoriel de moins d'une minute (s'installer, pêcher, aller vendre), infobulles avec valeur avant et après, verrouillage des favoris, Espace pour lancer, Échap pour fermer ou se relever, voyage rapide vers les spots et le village une fois découverts.
- **Audio :** clics et moulinet doux, eau, un jingle par rareté montant en intensité, ambiance et musique calme par zone. Sons générés ou libres de droits.
- **Options :** volumes séparés, plein écran, secousses, réduction des flashs, qualité graphique. Chaque rareté a aussi un symbole, pas seulement une couleur.

## Exigences techniques

- **Dossiers :** scenes/, scripts/, resources/, shaders/, materials/, audio/, ui/, tests/.
- **Autoloads :** GameState, EconomyManager, SaveManager, AudioManager, EventBus. Communication par signaux, une scène par système.
- **Données :** FishData, ZoneData, RarityData, MutationData et UpgradeData en Resources (.tres).
- **Style centralisé :** une palette, un Theme d'interface et des matériaux partagés, sans couleurs codées en dur.
- **Grands nombres :** classe BigNumber (mantisse et exposant), affichage K, M, B (milliard), T, puis aa, ab (convention des jeux incrémentaux).
- **Sauvegarde :** versionnée dans user://, toutes les 30 s et à la fermeture, écriture sûre avec copie de secours, export et import. Une horloge reculée ne donne aucun gain.
- **Performance :** 60 FPS à 1080p sur un GPU intégré récent, pooling et MultiMesh.
- **Tests headless :** probabilités sur 10 000 000 de tirages (tolérance adaptée aux rangs ultra-rares), pitié, formules, aller-retour de sauvegarde.
- **Débogage (désactivé à l'export) :** ajouter de l'or, forcer une rareté ou une mutation, accélérer le temps.
- Aucun achat en argent réel ni publicité.

## Méthode de travail

1. Présente un plan court : arborescence, scènes, formules, risques.
2. **Étape visuelle :** un diorama de l'étang (eau, lumière, pêcheur, 3 poissons) pour valider le style avant de continuer.
3. **Menu principal et exploration** : diorama en fond de menu, entrée en jeu (la caméra rejoint le pêcheur qui se lève), déplacement 3e/1re personne autour de l'étang.
4. **Boucle de pêche** aux spots de pêche, jusqu'à ce qu'elle soit agréable sans aucune progression.
5. **Village, stands et économie**, avec la bourriche et la sauvegarde, puis **raretés et collection**, **automatisation et zones** (comptoir par zone), **prestige**.
6. **Contenu de longévité**, dans cet ordre : comportements et boss, appâts et équipement, techniques et leurs mini-jeux, aquarium et élevage, contrats et expéditions, quêtes et succès, saisons et tournois, talents, Grand reflux, énigmes et Secrets.
7. **Finitions** : mise en scène des raretés, audio, options, accessibilité, performance.
8. À chaque étape : lance le projet si tu le peux, corrige les erreurs, explique comment tester et attends ma validation.
9. Livre des fichiers complets, sans « TODO » ni code manquant, avec un README et une simulation des 3 premières heures. Chaque étape livrée doit être complète en elle-même ; les systèmes des étapes suivantes n'apparaissent pas encore dans le jeu.

## Critères de réussite

- Le projet s'ouvre dans Godot 4.8 et se lance sans erreur ni avertissement bloquant.
- Une capture d'écran prise à tout moment paraît propre, mate et cohérente.
- Lancer et attraper un poisson reste agréable après 100 répétitions.
- Aucun menu ne demande plus de 2 clics depuis le jeu.
- Se balader dans une zone est agréable : déplacement fluide, aucune chute hors de la carte, aucun blocage dans le décor.
- Fermer puis rouvrir le jeu conserve toute la progression.

Si un détail manque, choisis l'option la plus agréable à jouer, signale-la et continue.

---

## Journal des modifications (v1 → v2)

Décisions validées avec toi :
- **Périmètre :** tout le contenu est conservé ; la méthode de travail couvre maintenant toutes les fonctionnalités (étape 5) et précise que chaque étape est livrée complète.
- **Ultra-rares :** Primordiaux et Secrets ont des sources garanties (boss, élevage, événements, énigmes) ; seuils Aquapédia adaptés à la rareté ; « Aquapédia complète » = toutes espèces découvertes.
- **Godot 4.8** conservé.
- **Notation :** K, M, B, T, aa… (B = milliard).
- **Coffres :** le butin « perles » devient « Coquillages » pour ne pas se confondre avec la monnaie de prestige.
- **Parfait :** frémissement annonciateur + fenêtre portée à 0,35 s.
- **Automatique :** seul le bonus de Chance est divisé par 2.

Précisions ajoutées par défaut (à contester si besoin) :
- Formule de valeur : ajout explicite de la valeur de base de la zone et de la liste des bonus.
- Combo : seulement en manuel, remis à zéro sur échec.
- Pitié : reset au seuil atteint, conservée au prestige, jauge Ancestral visible seulement après déblocage.
- Cumul de mutations : exemple chiffré de l'addition.
- Automatisation « filet » renommée **nasse** (collision avec la technique « filet »).
- « Trail3D » n'existe pas dans Godot → GPUParticles3D + RibbonTrailMesh.
- « Gelé » ajouté aux mutations à effet ; « Doré satiné » unifié en « Doré ».
- Espèces saisonnières : 3 par saison, hors des 168.
- Boss renforcé : revient après chaque prestige.
- Hors ligne : inclut le revenu de l'aquarium.
- Première prise : attente fixée à 2 s pour tenir les 10 s.
- Symbole par rareté ajouté au tableau.

## Journal des modifications (v2 → v3)

Décisions validées avec toi :
- **Menu principal** : le diorama de l'étang sert de fond ; Continuer / Nouvelle partie font entrer dans la peau du pêcheur, qui se lève.
- **Exploration** : déplacement libre dans chaque zone, 3e personne par défaut, 1re personne au choix (touche V).
- **Pêche** : on s'installe à un spot, la caméra repasse en vue 3/4.
- **Village central + comptoir dans chaque zone**, avec stands de vente.
- **Vente uniquement aux stands** au début ; la vente rapide puis la vente automatique sont des améliorations à acheter.

Précisions ajoutées par défaut (à contester si besoin) :
- Bourriche à capacité limitée pour les prises du joueur, vivier séparé pour les prises automatiques et hors ligne.
- Boutique des améliorations accessible partout (seule la vente demande un stand).
- Objectifs de départ ajustés : première vente en moins de 60 s, première amélioration en moins de 90 s (comptoir de l'étang près du ponton).
- Ordre des étapes : le menu et l'exploration passent avant la boucle de pêche.
