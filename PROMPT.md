# Prompt : rogue-lite de pêche 3D (Godot) — v4

> **v4 : le jeu n'est plus un incrémental mais un rogue-lite.** Ce qui change par rapport à la v3 est résumé en bas de fichier (« Journal des modifications v3 → v4 »).

---

## Rôle et objectif

Tu es un game designer spécialiste des rogue-lites, un directeur artistique low-poly et un développeur Godot expert. Crée un rogue-lite de pêche en 3D, complet, jouable et soigné, avec **Godot 4.8 (stable)** et GDScript typé, rendu Forward+. Vérifie les API dans la documentation 4.8 et n'utilise aucune fonction dépréciée.

- **Plateforme :** PC, souris et clavier, 1920×1080, redimensionnable, interface en français.
- **Priorités, dans l'ordre :** sensations du lancer et de la prise, tension des quotas et choix de build, propreté visuelle, envie de relancer une run.
- **Ton :** lumineux et satisfaisant, avec une montée de tension au fil des manches.

## Principe du jeu

- Une **run** est une suite de **manches**, à travers **8 zones**. Chaque manche donne un **nombre de lancers** et un **quota d'or** à atteindre. Quota raté : la run est perdue.
- Chaque zone compte **une manche normale puis une manche boss**, soit 16 manches. Une run complète dure **30 à 45 minutes** (2 à 3 min par manche).
- Entre deux manches, un **marchand** vend des améliorations, des objets à effet et des lancers. Tout ce qui est acheté pendant la run est perdu à la fin.
- En fin de run, gagnée ou perdue, le joueur reçoit des **perles**. Il les dépense au **village**, autour de la mare de départ, dans un **arbre de talents** et en déblocages.

## Direction artistique : low-poly propre et mat (remplacée le 22/12/2026 par des modèles lisses et peints, voir le journal)

Le rendu évoque un diorama de figurines peintes : net, doux, lisible, sans brillance.

- **Formes :** facettes nettes (flat shading), silhouettes simples et arrondies, arêtes vives légèrement biseautées. Aucun modèle qui ressemble à un cube ou une sphère bruts.
- **Matériaux :** StandardMaterial3D avec roughness entre 0,85 et 1, metallic à 0, spéculaire entre 0 et 0,2.
- **Textures :** aplats et dégradés doux par vertex colors ou atlas de palette. Grain très léger facultatif. Ni textures photo, ni normal maps bruitées.
- **Densité :** poissons de 200 à 800 triangles, décors de 100 à 500, pêcheur 1 500 au plus. Même échelle de détail partout.
- **Lumière :** nuit sans fin, lourde et menaçante : lune pâle et voilée, ambiance froide, brouillard proche, couleurs ternies, tonemapping AgX. Les lanternes sont les seules lumières chaudes. Pas de lens flare. Glow faible, réservé aux prises rares.
- **La menace :** une silhouette colossale se dresse derrière les montagnes et observe le pêcheur ; ses yeux rougeoyants s'ouvrent à mesure que la manche tourne mal. Elle réagit à la partie sans en changer les règles.
- **Eau :** mate et stylisée, vagues à facettes, couleur selon la profondeur, écume nette autour des objets, reflets quasi absents.
- **Propreté :** MSAA 4x, aucun z-fighting, aucune intersection visible, beaucoup d'espace vide autour du bouchon.
- **Caméra de pêche :** vue 3/4 stable, FOV 45°, pêcheur en bas à gauche, eau sur environ 60 % de l'écran.

| Élément | Couleur |
|---|---|
| Ciel | #A9D6E5 |
| Eau claire / profonde | #5FB3B3 / #2E6F8E |
| Herbe / sable | #8DBF7A / #E8D5A9 |
| Bois / roche | #A9744F / #8C93A0 |
| Accent corail | #F07F6B |
| Panneaux / texte | #FFF6E9 / #2F3A4A |

Chaque zone décline cette palette. Seules les mutations à effet (Doré, Cristal, Phosphorescent, Cosmique, Gelé, Électrique, Volcanique, Fantôme, Prisme) s'écartent du mat, avec une émission douce (Doré : aspect satiné). Aucun asset externe obligatoire : modèles par ArrayMesh ou primitives combinées, effets par shaders et particules, chacun remplaçable facilement.

## Menu principal, village et exploration

- **Menu principal :** le diorama de la mare (pêcheur assis au bout du ponton) sert de fond vivant. Boutons : Continuer (si une sauvegarde existe), Nouvelle partie, Options, Quitter.
- **Entrée en jeu :** le menu s'efface, la caméra glisse jusqu'au pêcheur, il range sa canne et se lève (environ 2 s, passable d'un clic), puis le joueur prend le contrôle **au village**.
- **Village (base entre deux runs)** : la mare de départ, entourée d'un petit village qu'on parcourt à pied :
  - **l'arbre des talents**, où l'on dépense les perles ;
  - **la cabane du pêcheur** : choix du pêcheur de départ ;
  - **le musée** : Aquapédia et records ;
  - **le tableau des défis** ;
  - **l'atelier** : déblocages de contenu (objets, cannes, zones) ajoutés aux tirages des runs suivantes ;
  - **le grand ponton** : départ d'une run.
- **Déplacement :** ZQSD ou WASD (détection automatique du clavier, touches modifiables), souris pour regarder, Maj pour courir, E pour interagir. 3e personne par défaut, V pour la 1re personne. Pas de saut, collisions simples, aucune chute hors de la carte.
- **Pendant la run :** chaque zone est une petite carte avec 2 ou 3 spots de pêche et l'étal du marchand. Le joueur arrive à pied, choisit son spot (E pour s'installer), et la caméra passe en vue de pêche. Chaque spot a ses propres poids d'espèces.

## Une run

1. **Préparation (village) :** choisir le pêcheur de départ, puis partir du grand ponton. Les talents s'appliquent.
2. **Manche :** le joueur a **N lancers** (6 par défaut, 5 en manche boss). Chaque prise ajoute sa valeur à l'or en poche. Une casse consomme le lancer sans rien rapporter.
3. **Fin de manche :** quand les lancers sont épuisés (ou plus tôt, au choix du joueur), le **quota est prélevé sur l'or en poche**. S'il n'y a pas assez d'or, la run est perdue. Chaque lancer non utilisé rapporte un petit bonus d'or.
4. **Marchand :** l'or restant se dépense chez le marchand. Garder de l'or aide à tenir le prochain quota : c'est le dilemme central.
5. **Zone suivante** après chaque manche boss. La 8e manche boss gagnée termine la run en victoire.

- **Quotas :** ils montent à chaque manche (environ ×1,7) ; les montants s'écrivent en K, M, B quand ils explosent.
- **Manche boss :** une règle spéciale propre à la zone (« les Communs ne valent rien », « courant qui fait dériver le bouchon », « une casse coûte deux lancers »…) et un poisson géant à attraper. Le boss compte fortement dans le quota ; une fois l'offrande posée, il attend au fond, à une profondeur affichée.
- **Combo :** +5 % de valeur par prise consécutive dans la manche, jusqu'à ×2. Il retombe à zéro sur un échec et en début de manche.
- **Première manche :** tant que rien n'est pêché, la ligne ne casse pas avant 16 m.
- **Sauvegarde de run :** la run est sauvegardée à chaque début de manche ; quitter puis Continuer reprend au début de la manche en cours. Abandonner une run compte comme une défaite.

## Marchand de manche

L'étal apparaît entre deux manches, à l'emplacement du comptoir de la zone.

- **Améliorations :** canne (+valeur), ligne (moins de casse), hameçon (plus de plongées ×2), moulinet (moins de « Remonte »), appât (moins de « Accroche »), chance (yeux de la remontée). Elles repartent du niveau 0 à chaque run ; leur coût augmente à chaque achat dans la run.
- **Objets à effet :** 3 objets tirés au hasard (porte-bonheur, appâts spéciaux, flotteurs…), avec des effets qui se combinent : « ×2 sur les poissons de la roselière », « chaque prise Rare ou mieux rend un lancer », « les mutations Dorées valent ×6 »… Nombre d'emplacements d'objets limité (5 au départ).
- **Lancers en plus** pour la manche suivante (prix croissant).
- **Relance :** payer pour tirer 3 nouveaux objets (prix qui monte à chaque relance dans la même visite).
- La vente d'un objet en rend la moitié du prix.

## Boucle de pêche

1. **Lancer :** maintenir le clic gauche (ou Espace), relâcher. La jauge oscille ; la zone 90 à 100 % fait partir de plus profond.
2. **Descendre :** la ligne et sa lanterne traversent les zones sous l'eau. Chaque pression tire une issue : descend, plonge ×2, accroche, remonte ou casse. Le risque de casse monte avec la profondeur ; les chances sont affichées.
3. **Remonter**, quand on veut : la profondeur donne la chance (yeux du Guetteur), la chance donne le rang, la zone donne l'espèce. Mise en scène de plus en plus ample selon le rang.
4. **Découvrir** la prise (sa valeur s'ajoute à l'or), puis relancer. Si la ligne casse : rien, et la série retombe.

- Frénésie après dix descentes dans le même lancer : plus aucune casse, un court moment.
- Pas de combat de tension, pour aucun poisson.

## Raretés et collection

| Rareté | Chance de base | Couleur | Symbole | Valeur |
|---|---|---|---|---|
| Commun | 60 % | gris #9AA0A6 | ● | x1 |
| Peu commun | 25 % | vert #7FB069 | ▲ | x3 |
| Rare | 10 % | bleu #5B8FD9 | ◆ | x10 |
| Épique | 4 % | violet #9B72CF | ★ | x40 |
| Légendaire | 0,9 % | or #E3B23C | ♛ | x200 |
| Mythique | 0,1 % | rouge #D9594C | ✦ | x1 500 |

- **Pas de pitié** : sur une run courte, la chance passe par les objets et les talents.
- **Chance :** elle multiplie les poids de Rare et au-dessus par (1 + bonus), puis le total est renormalisé à 100 %.
- **Mutations permanentes :** Doré 1,5 % (x3), Géant 1 % (x2), Albinos 0,3 % (x5), Phosphorescent 0,15 % (x8), Cristal 0,04 % (x20), Cosmique 0,01 % (x50).
- **Mutations de circonstance** (1 % quand la condition est active, propres à chaque zone) : Gelé sur la banquise (x4), Électrique sous l'orage (x6), Volcanique au volcan (x10), Fantôme dans les abysses (x15), Prisme après la pluie (x30).
- Une mutation par poisson (deux avec certains objets ou talents ; leurs multiplicateurs s'additionnent).
- **Valeur d'une prise :** valeur de l'espèce × rareté × mutation × taille (0,8 à 1,5) × (1 + canne) × objets × talents × (1,25 si Parfait) × combo.
- **Espèces :** 14 par zone (4 communes, 3 peu communes, 3 rares, 2 épiques, 1 légendaire, 1 mythique) et un boss par zone.
- **Coffres repêchés :** prise spéciale rare pendant une run ; contient de l'or, un objet ou un lancer.
- **Aquapédia (musée du village) :** conservée d'une run à l'autre. Records de taille, rangs Bronze, Argent, Or et Diamant par espèce, probabilités réelles. Les rangs et les pages complètes **débloquent du contenu** (objets, appâts) et donnent quelques perles.

| Rareté | Bronze | Argent | Or | Diamant |
|---|---|---|---|---|
| Commun à Rare | 1 | 10 | 40 | 150 |
| Épique, Légendaire | 1 | 4 | 15 | 50 |
| Mythique, boss | 1 | 2 | 5 | 15 |

## Zones de la run

| # | Zone | Particularité | Règle de la manche boss (exemples) |
|---|---|---|---|
| 1 | Étang (la mare du village) | apprentissage | aucune, boss facile |
| 2 | Rivière | courant qui fait dériver le bouchon | courant deux fois plus fort |
| 3 | Mangrove | racines où la ligne s'accroche | une casse coûte deux lancers |
| 4 | Océan | houle, grosses prises | les Communs ne valent rien |
| 5 | Banquise | pêche sous la glace | attente doublée |
| 6 | Récif | bancs de poissons | seuls les Rares et mieux comptent |
| 7 | Volcan | eau chaude, ligne qui s'use | zone verte réduite |
| 8 | Abysses | nuit, pêche à la lanterne | le bouchon est presque invisible |

- **Zones à débloquer :** Cité engloutie et Lac cosmique, qui peuvent remplacer une zone de la seconde moitié de la run une fois débloquées.

## Méta-progression

- **Perles :** gagnées en fin de run selon les manches réussies, les boss vaincus et la victoire ; seule monnaie permanente.
- **Arbre de talents** (au village) : trois branches, **Pêcheur** (lancer, ferrage, combat), **Fortune** (valeur, chance, mutations), **Marchand** (prix, emplacements d'objets, relances, lancers de départ). Bonus permanents **légers** : ils aident sans rendre la run triviale.
- **Pêcheurs de départ :** plusieurs personnages à débloquer, chacun avec une canne, un objet de départ et un trait (ex. : « +2 lancers par manche, quotas +15 % »).
- **Déblocages de contenu** (atelier) : nouveaux objets, appâts et zones ajoutés aux tirages des runs suivantes. On débloque de la variété plus que de la puissance.
- **Défis** (tableau du village) : « attraper un silure Doré », « finir une run avec la canne en bambou », « gagner la manche boss de la rivière sans casse »… Chaque défi débloque du contenu. Pas de minuteur, pas de quêtes quotidiennes.
- **Succès** : une liste courte, sans récompense de puissance.

## Visuels et animations

- **Vie permanente :** respiration du pêcheur, herbe et arbres au vent, nuages, lucioles, ombres de poissons, la silhouette du ciel qui observe, météo.
- **Lancer :** anticipation, fouet de la canne, ligne courbe physique, arc du bouchon, ondulations à l'impact.
- **Combat :** canne qui plie selon la tension, sillage, éclaboussures à facettes, ligne qui vire au rouge près de la casse.
- **Prise :** le poisson jaillit, fait un salto, se présente face à la caméra, puis sa carte affiche nom, rareté, poids, record et valeur, qui vole vers le compteur du quota.
- **Quota :** jauge qui se remplit, chiffres qui défilent, célébration quand le quota est atteint, mise en scène nette en cas de défaite (récapitulatif de la run).
- **Courbes :** squash and stretch, transitions de 0,15 à 0,35 s avec Tween, aucune apparition brusque.

| Rareté | Durée | Mise en scène |
|---|---|---|
| Commun, Peu commun | 0,8 s | petit saut, carte compacte non bloquante |
| Rare | 1,5 s | halo, gerbe de particules, carillon |
| Épique | 2 s | ralenti, zoom, traînée (GPUParticles3D avec RibbonTrailMesh) |
| Légendaire | 3 s | colonne de lumière, ciel assombri, fanfare |
| Mythique | 4 s | caméra orbitale, onde sur toute l'eau |
| Boss | 5 s | scène propre à chaque boss |

Toute mise en scène se passe d'un clic.

## Interface et audio

- **Style :** « le registre du passeur » : texte couleur d'os posé sur la nuit, filets d'encre usés, presque pas de boîtes, un seul accent rouge peinture, cire de bougie pour l'or et ce qui est choisi ; titres en caractères d'imprimerie ancienne, icônes comme des gravures sur bois. Sobre avant tout.
- **HUD de run :** en haut, zone et manche (ex. 3-B), quota et or de la manche, lancers restants. À droite, les objets possédés. Rien ne cache le bouchon. Au village : HUD allégé (perles) et invite « E » près des lieux.
- **Menus :** marchand, Aquapédia, talents, pêcheurs, défis, succès, statistiques, options ; aucun ne demande plus de 2 clics.
- **Confort :** tutoriel de moins d'une minute pendant la première manche, infobulles avec valeur avant et après, Espace pour lancer, Échap pour fermer ou se relever, récapitulatif de fin de run.
- **Audio :** clics et moulinet doux, eau, un jingle par rareté, montée musicale quand le quota approche ou en manche boss, ambiance par zone. Sons générés ou libres de droits.
- **Options :** volumes séparés, plein écran, secousses, réduction des flashs, qualité graphique, champ de vision. Chaque rareté a aussi un symbole, pas seulement une couleur.
- **Mod menu (triche) :** activable dans les options (Essais → Mod menu), touche F8 en jeu ou bouton dans la pause : or, améliorations, lancers, manches, prises imposées, Aquapédia, vitesse du jeu. Sert à essayer le jeu sans tout rejouer.

## Exigences techniques

- **Dossiers :** scenes/, scripts/, resources/, shaders/, materials/, audio/, ui/, tests/.
- **Autoloads :** GameState (méta), RunState (run en cours), SaveManager, AudioManager, EventBus. Communication par signaux, une scène par système.
- **Données :** FishData, ZoneData, RarityData, MutationData, UpgradeData, ItemData, TalentData, FisherData, ChallengeData en Resources (.tres).
- **Hasard :** chaque run a une graine affichée ; la même graine redonne les mêmes zones, boutiques et objets.
- **Style centralisé :** une palette, un Theme d'interface et des matériaux partagés, sans couleurs codées en dur.
- **Grands nombres :** classe BigNumber, affichage K, M, B, T, puis aa, ab.
- **Sauvegarde :** versionnée dans user://, méta et run séparées, écriture sûre avec copie de secours, export et import.
- **Performance :** 60 FPS à 1080p sur un GPU intégré récent, pooling et MultiMesh.
- **Tests headless :** probabilités, formules, quotas, boutique, effets des objets, aller-retour de sauvegarde, simulation de runs complètes pour l'équilibrage.
- **Débogage (désactivé à l'export) :** ajouter de l'or ou des perles, forcer une rareté, une mutation ou un objet, sauter une manche.
- Aucun achat en argent réel ni publicité.

## Méthode de travail

1. Présente un plan court : ce qui est gardé, transformé, supprimé ; arborescence ; formules ; risques.
2. **Nettoyage :** retirer l'automatisation, le hors ligne, la bourriche, la vente au comptoir, la pitié, les rangs au-delà de Mythique et les objectifs à minuteur. Le jeu reste lançable.
3. **Boucle de run minimale** à l'étang : manches, lancers, quota, défaite, victoire, récapitulatif.
4. **Marchand de manche** : améliorations remises à zéro, lancers en plus, relance, premiers objets à effet.
5. **Village et méta** : perles, arbre de talents, Aquapédia conservée, pêcheurs de départ, défis.
6. **Zones et boss** : les 8 zones, une à une, avec leur boss et leur règle.
7. **Contenu** : objets, mutations de circonstance, zones à débloquer.
8. **Finitions** : mise en scène, audio, options, accessibilité, performance, équilibrage par simulation.
9. À chaque étape : teste peu (un contrôle ciblé à la fin, voir CLAUDE.md), corrige les erreurs, dis ce qui n'a pas été vérifié, explique comment tester et attends ma validation. Fichiers complets, sans « TODO » ; chaque étape livrée est complète en elle-même.

## Critères de réussite

- Le projet s'ouvre dans Godot 4.8 et se lance sans erreur ni avertissement bloquant.
- Une capture d'écran prise à tout moment paraît propre, mate et cohérente.
- Lancer et attraper un poisson reste agréable après 100 répétitions.
- Chaque fin de manche pose un vrai choix au marchand ; deux runs ne se ressemblent pas.
- Une défaite donne envie de relancer : on sait pourquoi on a perdu, et on a débloqué quelque chose.
- Fermer puis rouvrir le jeu conserve la méta-progression et la run en cours.

Si un détail manque, choisis l'option la plus agréable à jouer, signale-la et continue.

---

## Journal des modifications (v3 → v4) : passage au rogue-lite

Décisions validées avec toi :
- **Run en manches** à quota, une zone différente à chaque étape ; **défaite** si le quota n'est pas atteint.
- **8 zones**, une manche normale + une manche boss par zone, **30 à 45 min** par run.
- **Marchand de manche** : améliorations actuelles (remises à zéro), objets à effet, lancers en plus, relance.
- **Méta-progression** : arbre de talents, Aquapédia, déblocages de contenu, bonus permanents légers, pêcheurs de départ.
- **Village** autour de la mare de départ : on y dépense ses perles, on y lance les runs.
- **Prestige** remplacé par la fin de run (elle rapporte les perles) ; grands nombres conservés pour les quotas.
- **Objectifs, quêtes, coffres** : deviennent des défis de méta ; coffres = prises spéciales pendant la run.
- **Supprimés :** automatisation (pêcheur engagé, moulinet auto, nasse, bateau, drone), vivier, hors ligne et écran de retour, bourriche, vente au comptoir, vente rapide et automatique.
- **Raretés :** 6 rangs (Commun → Mythique), mutations conservées, pitié supprimée.

Précisions ajoutées par défaut (à contester si besoin) :
- **Quota prélevé sur l'or en poche** en fin de manche (une seule monnaie : économiser ou dépenser).
- 10 lancers par manche, 8 en manche boss ; bonus d'or par lancer non utilisé ; quotas ×1,6 par manche.
- Zones de run explorables à pied (2–3 spots + étal du marchand), comme la mare aujourd'hui.
- La première zone de la run est la mare du village.
- Branche de talents « Flotte » remplacée par « Marchand ».
- Rangs Ancestral, Céleste, Primordial, Secret supprimés ; le dipneuste et la carpe étoilée de l'étang sont mis de côté pour les zones à débloquer.
- Seuils de l'Aquapédia abaissés (moins de prises par run qu'en incrémental).
- Graine de run affichée, sauvegarde en début de manche, abandon = défaite.
- Quitter la run en cours depuis la pause ramène au village (après confirmation).

Ajouts après la run minimale :
- **Mod menu** demandé : désactivé par défaut, activé dans les options. Choix par défaut : l'or et le matériel donnés deviennent le départ de la manche (gardés si on quitte) ; lancers infinis, vitesse et tirages imposés ne sont pas enregistrés et repartent à zéro quand on décoche l'option ; les parties trichées ne sont pas marquées.
- **Petits ordinateurs** : option Qualité graphique (Auto, Basse, Moyenne, Haute ; Auto selon la carte graphique), compteur d'images dans Options → Essais, repli automatique en OpenGL sans Vulkan. Choix par défaut : la qualité basse retire ombres, SSAO et MSAA, rend la 3D à 60 % et éclaircit l'herbe ; le style low-poly mat reste lisible sans ombres.
- **Objets noirs et tachetés hors qualité haute** : la cause était l'extinction de la SSAO en cours de partie (constaté en captures, un réglage à la fois). La SSAO reste toujours allumée, au plus bas en basse et moyenne. La moyenne garde aussi les ombres en deux plans (pas d'ombre orthogonale), avec un filtre moins doux.
- **Marchand (étape 3)**, choix validés : run provisoire de **4 manches** à l'étang (le marchand passe 3 fois) ; on va **à pied** jusqu'à l'étal entre deux manches (E), et la manche suivante se lance depuis l'étal ; les améliorations ne s'achètent **plus qu'au marchand** (plus de Tab).
- **Marchand**, choix par défaut : 10 premiers objets (Trèfle, Ver doré, Plume de héron, Bouchon fétiche, Bas de laine, Écaille dorée, Plomb lesté, Montre à gousset, Gant de cuir, Hameçon double) ; prix des objets ×1,6 par manche comme les quotas ; un objet acheté sort de l'offre, pas de doublons ; offre tirée de la graine (la même après une reprise) ; la sauvegarde chez le marchand revient à l'arrivée (achats annulés si on quitte avant de lancer la manche). Améliorations rééquilibrées pour une run : prix base × 1,5^niveau, effets plus forts par niveau, plus de paliers ×2 ; matériel visible tous les 2 niveaux.

Village et méta (étape 4), choix validés :
- **Lieux du village fermés pendant la run** : on les visite entre deux runs ; l'Aquapédia (touche C, et le musée) reste ouverte partout.
- **Arbre de talents en trois branches en ligne** (Pêcheur, Fortune, Marchand), cinq talents chacune, 1 à 3 niveaux, à prendre dans l'ordre ; **arbre complet en environ 25 runs** (222 perles).
- **Déblocages progressifs** : objets (et pêcheurs) se débloquent au fil des victoires, des défis et des poissons pêchés. Système générique : une condition texte dans chaque `.tres` (`unlock`), lue par `Conditions`, pour pouvoir en ajouter beaucoup plus tard sans code.

Village et méta, choix par défaut (à contester si besoin) :
- On ne pêche plus hors run : au village, les spots invitent à partir du grand ponton.
- Village sur la carte de l'étang (zone 1 de la run) : arbre des talents, musée et atelier en retrait du sentier, tableau des défis à l'entrée du ponton, arche et cloche du départ sur les planches ; la cabane existante devient la cabane du pêcheur.
- Un seul panneau de village à plusieurs pages ; le musée ouvre l'Aquapédia ; l'atelier est un catalogue des déblocages (conditions et avancement), sans dépense.
- Perles : 1 par manche gagnée, +3 par boss, +10 pour la victoire ; Aquapédia : 1 à la découverte, puis 1, 2, 3 aux rangs Argent, Or, Diamant, 5 par page complète. Le bonus de valeur de l'Aquapédia est retiré (remplacé par les perles).
- Les anciens objectifs (tutoriel et sans fin) sont retirés ; 13 défis les remplacent, payés aussitôt, une seule fois.
- **Arbre porté à huit talents par branche** (choix fait dans une autre session pour l'arbre des talents, puis gardé à la fusion avec cette version-ci) : trois talents de plus par branche aux rangs 5 à 7 (Patience, Coup parfait, Sang-froid ; Reflets rares, Nacre, Pluie de perles ; Prix d'ami, Bon revendeur, Bagou), les clés de voûte à 20 perles passent au rang 8. Arbre complet : 395 perles. Sang-froid agit après le Gant de cuir ; Pluie de perles s'applique aux perles de fin de run seulement (pas aux défis ni à l'Aquapédia).
- 5 objets disponibles au départ ; Montre (1 victoire), Hameçon double (3 victoires), Plume de héron (un brochet), Écaille dorée (une carpe koï), Plomb lesté (défi « 10 prises d'affilée »).
- Pêcheurs : l'Habitué (sans bonus) et la Patiente (+2 lancers, quotas +15 %, après 2 victoires) ; même modèle 3D pour l'instant.
- Fin de run : « Retour au village » (fondu jusqu'au grand ponton) ; abandon depuis la pause en deux pressions (confirmation), la run compte comme perdue.
- Sauvegarde : reste en version 4, les champs de la méta s'ajoutent (absents = méta à zéro) ; « Nouvelle partie » efface aussi la méta.
- **Eau en OpenGL** : en mode Compatibilité, la profondeur lue par le shader de l'eau va de 0 à 1 ; elle est ramenée à -1..1 (`CURRENT_RENDERER == RENDERER_COMPATIBILITY`), sinon l'épaisseur d'eau tombait à zéro et toute la surface passait en écume grise. Même rendu qu'en Vulkan, sans chemin de repli à part.
- **Ambiance nocturne et menace dans le ciel** (demande : « tout le temps de nuit, une menace dans le ciel qui nous observe pendant qu'on pêche ; ambiance lourde et menaçante »). Choix posés au joueur : **silhouette colossale** derrière les nuages et les montagnes (plutôt qu'un œil géant, une lune qui regarde ou des yeux dans les nuages) ; elle **réagit sans règle** (aucun chiffre de la partie ne dépend d'elle) ; le changement touche **le monde, le son et l'interface** ; le réglage « Moment de la journée » est **supprimé**. Choix par défaut, à contester : silhouette voûtée et cornue, mains agrippées aux crêtes, jusqu'à huit yeux rouges à pupille fendue ; elle ne se déplace vraiment que hors du champ ; sa présence suit `SkyWatcher.pressure` (lancers dépensés × quota manquant, jamais sous 0,35 en manche boss) ; regard fixe sur le bouchon pendant le combat, yeux plissés sur une fuite, tous les yeux ouverts sur une manche perdue. Vue de pêche relevée de 1,5 m pour montrer le ciel. Son : bourdon grave, souffle lointain, grillons qui se taisent. Interface : panneaux encre, texte os, couleurs vives éclaircies (`UITheme.deep`). Les couleurs du jour restent dans la palette (objets du monde, ligne, bouchon).
- **Correctifs vus en captures** : le pêcheur automatique (`bot`) respecte maintenant les panneaux ouverts et ne lance plus sans lancer disponible ; une fin de manche forcée (mod menu, essais `finmanche`) en plein lancer abandonne la prise en cours (`FishingController.abandon_cast`) et masque les jauges ; les messages flottants restent sous les annonces du haut (défis, déblocages).
- **Nuit vérifiée en captures** : la silhouette n'apparaissait pas (elle se croyait vue jusqu'à 51° du regard alors que l'écran n'en couvre que ~36° de chaque côté, et elle se confondait avec le ciel). Corrigé : hors du champ réel, elle se replace d'un coup face au regard ; halo de brume autour d'elle ; tête plus basse (5° à 10° au-dessus de l'horizon) pour rester sous le HUD ; cumulus 3D retirés. Le voile derrière les panneaux assombrit (il éclaircissait avec l'encre claire). Son « ruee » baissé : il saturait parfois (test aléatoire).
- **Combats par espèce, bouchon lumineux, luminosité** (demande : « remonte la caméra, un bouchon qui luit, une option de luminosité, des shaders, et à chaque espèce son propre comportement en combat » ; le joueur vérifie lui-même). Choix par défaut, à contester :
  - neuf façons de se battre (`FishData.FightStyle`) plus un poids (`fight_weight`), réparties pour que les espèces d'une même rareté ne se battent pas pareil ; les règles de base (zone verte, casse, décrochage) ne changent pas ;
  - les coups de force sont **toujours annoncés** (titre doré de la jauge, bouchon qui tremble avant) : la difficulté vient de la bonne réaction, pas de la surprise ;
  - pendant un rush, la zone **monte** (laisser tirer est récompensé) ; pendant une plongée, elle **descend** (donner du fil) ; le poisson qui se terre ralentit la progression et demande une ligne plus tendue ;
  - le sauteur sort vraiment de l'eau : on voit l'espèce avant la présentation, c'est voulu (moment fort, et on apprend à reconnaître les poissons) ;
  - les compteurs de casse et de décrochage redescendent (deux fois plus vite qu'ils ne montent) au lieu de repartir de zéro : un à-coup ne sauve plus un joueur qui ne mouline pas ;
  - bouchon : antenne vert pâle (bâton chimique), doré quand ça mord ; le halo n'est pas atténué par le brouillard ;
  - luminosité : de 60 à 180 %, sur l'exposition de la scène 3D seulement ;
  - caméra : en attente et en combat, elle suit le bouchon de côté sans baisser le regard (la tête de la silhouette sortait du cadre).
- **Zone 1, l'Étang : ambiance « folklore inquiétant »** (demande : « une ambiance sombre, pas noire, qui fait un peu peur, dérangeante, fournie en éléments, avec des petits bruitages » ; zone 1 d'abord, les autres après validation). Choix validés : folklore inquiétant (les habitants apaisent la chose du ciel) ; présences discrètes qui réagissent, jamais de sursaut ; même décor au village et en run, présences et bruits plus forts en run ; pas de lancement de Godot pendant le travail (le joueur vérifie). Choix par défaut, à contester :
  - motif de l'**œil peint en rouge à pupille fendue**, repris de la silhouette du ciel, sur les effigies, les totems, les autels et les pierres ;
  - une seule silhouette qui guette à la fois ; elle n'apparaît que hors du champ (ou très lentement, au loin, pendant la pêche) et disparaît dès qu'on a détourné les yeux après l'avoir vue ;
  - éléments hauts jamais sur la rive côté caméra de pêche ; aucun élément ne coupe le sentier (vérifié par le test « accessible à pied ») ;
  - bougies et barques à bougie en orange chaud, pour ne pas les confondre avec l'antenne verte du bouchon ;
  - le boss de l'étang n'est pas encore fait : l'ambiance d'abord, comme demandé.
- **Zone 1 après le premier essai** (demande : « la map est pas du tout assez fournie », « plus de bâtiments », « pas les bons oiseaux », comptoir et personnage à refaire, tableau des défis sans collision au milieu du chemin, épouvantails trop groupés). Choix par défaut, à contester :
  - les bâtiments ajoutés sont **abandonnés** (hameau, ferme, cimetière) : on y entre pas, ils racontent ce qui est arrivé aux gens d'ici ; ils sont loin du sentier, reliés par des chemins de terre, hors de la rive côté caméra ;
  - quelques fenêtres encore éclairées **s'éteignent quand on approche** : seule « présence » ajoutée, toujours sans sursaut ;
  - épouvantails : au moins 16 m entre deux, sauf les deux du champ de la ferme (environ 7 m) ;
  - la vie reste (le joueur l'aime), mais en bêtes de nuit : corbeaux, chouettes, chauves-souris, canards noirs, feux follets ; le héron et les grenouilles restent ;
  - le comptoir garde sa place, son nom, son point de vente et les réactions du marchand (salut, vente), avec une allure de vieille baraque de pêcheur et un marchand inquiétant mais pas hostile ;
  - le personnage n'est pas refait tant que le joueur n'a pas dit ce qui ne va pas.
- **Personnage refait** (demande : « que ça ne soit pas juste un rond sur lequel on a mis d'autres ronds », « le plus de petits détails possible, sans que ça fasse tache avec l'ambiance »). Choix par défaut, à contester :
  - on garde le squelette, les proportions, les animations et les volumes de collision : seul l'habillage change (les animations validées ne bougent pas) ;
  - un **vieux pêcheur de nuit** usé plutôt qu'un pêcheur du dimanche : couleurs éteintes (laine bleu-gris, ciré brun-olive, feutre brun), un seul rouge sombre (l'écharpe), détails d'usure (pièces, coutures, boue, trous du chapeau, cicatrice) ;
  - quelques touches du folklore de l'étang sur lui : poisson d'os en talisman, hameçon d'os au chapeau, mouches en plumes de chouette et de corbeau ;
  - **lanterne au dos de la ceinture** : la seule lumière qu'il emporte, faible, sans ombres, pour qu'on le voie dans le noir sans éclairer la scène ;
  - **mitaines** : on garde des doigts nus (ils s'animent sur la canne) ;
  - le style reste en facettes, comme tout le jeu, mais avec beaucoup plus de pièces (environ deux fois plus de triangles).
- **Jeux de lumière refaits** (demande : « la luminosité est correcte, mais les jeux de lumière donnent une impression presque apaisante ; pas de lumières rouges partout ; les hameaux sont tout noirs » ; tests et captures désormais lancés depuis le cloud, **toujours en qualité Basse**). Choix par défaut, à contester :
  - le monde entier passe en **couleurs de nuit** (herbe, sable, bois, roche de la palette) : il fait toujours nuit, les couleurs du jour n'avaient plus de raison d'être ;
  - **froid partout, chaud par îlots** : clair de lune et ambiance bleu-gris un peu plus forts (on lit les formes, rien n'est noir d'encre), lampes ambre sale, faibles et serrées : la lumière rassure de moins en moins à mesure qu'on s'en éloigne ;
  - **eau trouble** presque noire, reflets de lune discrets ; le bouchon vert ressort d'autant mieux ;
  - les lampes **faiblissent et crachotent** de temps en temps, chacune à son heure, sans jamais s'éteindre d'un coup (pas de sursaut, comme décidé pour la zone 1) ;
  - pas de rouge ajouté : le rouge reste aux yeux de la silhouette et aux yeux peints.
- **Clair de lune sur toute la carte** (demande : « une lumière de lune qui englobe toute la carte, fais au mieux et présente-moi un avant/après »). Choix par défaut, à contester :
  - la lune monte (47°) et éclaire plus fort (0,95), en **bleu-argent** : on voit toute la carte, mais la lumière reste froide ; la menace vient du ciel et des ombres, pas de l'obscurité totale ;
  - **brume éclairée** vers la lune (`fog_sun_scatter`) : le lointain baigne dans un voile argenté au lieu de tomber dans le noir ;
  - **chemin de lune sur l'eau**, stylisé (lune reflétée « plus basse » pour qu'il soit visible depuis le ponton et les spots) ; pas de vrai reflet du ciel, trop cher en qualité Basse ;
  - les lampes gardent leur ambre sale : seuls îlots chauds dans la lumière froide.
- **Phares rouges de la silhouette** (demande : « des genres de phares de couleur rouge qui partent du monstre et qui bougent en même temps que le géant, lentement »). Choix par défaut, à contester :
  - **deux faisceaux**, un par œil principal, avec un vrai projecteur rouge au bout : la tache rouge balaie le sol, les maisons et l'eau ;
  - ils **balaient devant la silhouette**, jamais au-dessus du joueur (un faisceau vu de face remplirait l'écran de rouge), lentement (cible rejointe en quelques secondes) ;
  - **liés à son humeur** : plus forts quand elle se dresse, plus faibles quand elle plisse les yeux ; **sur le bouchon pendant une touche**, **sur le pêcheur quand la menace est forte** : elle cherche, puis elle trouve ;
  - quand elle se replace hors champ, ils s'éteignent et se rallument doucement, pour ne jamais sauter à l'écran ;
  - pure ambiance : aucun effet sur la pêche.
  - deuxième passe (« plus marqués et plus rapides ») : densité presque doublée, fil brûlant au centre, projecteur plus fort, balayage 2,6 fois plus rapide ; en menace forte, la scène vire au rouge quand le faisceau trouve le pêcheur : voulu, c'est le moment où l'on perd la manche.
- **Effets de lumière améliorés** (demande : « améliore tous les effets de lumière »). Choix par défaut, à contester :
  - **halos** autour de toutes les sources, synchronisés avec leur vacillement : les lampes brillent dans l'air humide au lieu d'être de simples points ; pas de bloom (post-traitement plus cher, et la qualité Basse doit rester belle) ;
  - **lampes un peu plus fortes** pour tenir face au clair de lune renforcé, mais toujours serrées : on garde « froid partout, chaud par îlots » ;
  - **moins de lumière d'ambiance** : la lune modèle les formes, la nuit reste lourde ;
  - **les yeux de la silhouette se reflètent dans l'étang** : elle est aussi sous le pêcheur, dans l'eau qu'il fixe.
- **Boss de la zone 1 : la Vieille Mère** (demande : « on passe à la prochaine grande étape »). Validé par le joueur : apparition **au lancer de son choix** (offrande), **pas obligatoire mais pèse lourd**, la **Vieille Mère silure** (3 à 4 m, peau grise piquée de mousse, bougies et ex-voto plantés dans le dos, yeux laiteux, très longs barbillons ; ses bougies s'éteignent une à une en phase 3), combat en **phases + mise en scène**. Choix par défaut, à contester :
  - **offrande** : touche R pendant la pêche, ligne rentrée, en manche boss ; un petit radeau d'écorce portant une bougie dérive devant le spot, et la Vieille Mère mord au **lancer suivant** ; elle l'aspire en arrivant ; une seule offrande par manche ; depuis n'importe quel spot de l'étang (pas seulement le bout du ponton, pour ne pas forcer un déplacement) ;
  - le lancer de l'offrande est un lancer normal (il compte) ; « Trop tôt » ou ferrage manqué **ne la font pas partir** (elle revient au lancer suivant) et elle ne fuit pas à la touche ; seul le **combat perdu** (casse ou décrochage) la renvoie au fond pour la manche ;
  - **valeur** : la moitié du quota de la manche (`EconomyManager.BOSS_SHARE`), ×0,9 à ×1,1 selon sa taille, +10 % au ferrage Parfait ; ni combo, ni mutation, ni Hameçon double, pour que « la moitié du quota » reste lisible ; elle ne suffit jamais seule ;
  - **combat** : mêmes commandes, 30 s dans la zone verte (le double du plus long poisson) et zone verte 10 % plus étroite ; phase 1 longues courses, phase 2 coups de tête, phase 3 plongée finale ; chaque tiers de la jauge ouvre la phase suivante et **une phase gagnée reste gagnée** (la jauge ne retombe pas sous le tiers atteint) ; ses courses tirent moins vite que la ligne ne se détend : lâcher le moulinet suffit toujours ;
  - **mise en scène**, montée par paliers : phase 1 les lampes de l'étang, du village et de l'étal faiblissent ; phase 2 les deux faisceaux de la silhouette se braquent sur elle, plus serrés (cônes plus discrets, sinon l'écran entier vire au rouge, contre la consigne « pas de rouge partout ») ; phase 3 l'eau rougit par plaques sombres, ses bougies s'éteignent une à une, glas à chaque phase ; tout revient au calme en deux secondes après le combat ;
  - **présentation** (≈ 5 s) : rang Mythique (caméra qui tourne, colonne, ondes), ses bougies se rallument une à une, puis elle **retourne au fond** (trop grande pour la bourriche) : « Le village te doit une fière chandelle » ; sa valeur reste acquise ;
  - **Aquapédia** : sa carte ferme la page de l'étang, seuils Mythique (1, 2, 5, 15), hors du compte des découvertes et hors du tirage ;
  - la run provisoire se jouant entièrement à l'étang, la manche 2-B appelle aussi la Vieille Mère, en attendant le boss de la zone 2.
- **Zone 2 : la Rivière** (demande : « testes et passe à la zone 2 si tout va bien »). Validé par le joueur : **nouvelle carte** atteinte en barque après 1-B, courant **dérive + combat**, ambiance **lavandières de nuit**, boss **le Passeur esturgeon**. Choix par défaut, à contester :
  - **run** : deux manches par zone ; la run fait 4 manches (étang puis Rivière) tant que les zones 3 à 8 n'existent pas ; zone de la manche `zone_of(r)` ;
  - **voyage** : fondu sombre avec texte, la barque dépose au ponton des barques à côté du comptoir ; retour automatique à l'étang en rentrant au village ; la Rivière est construite au premier voyage puis gardée en mémoire ;
  - **valeur** : les poissons de la Rivière valent ×1,8 ceux de l'étang, pour suivre la hausse du quota (×1,6 par manche) ;
  - **courant** : le bouchon dérive à 60 % du courant pendant l'attente, sans sortir de l'eau ni trop s'éloigner du spot ; au combat, il tend la ligne (`CURRENT_PULL` 0,08) et remonte la zone verte d'au plus 0,07 (jamais au-dessus de 0,7) ; réglé pour qu'un joueur attentif sorte toutes les espèces, même ×2 (tests) ; pas de courant au tutoriel ;
  - **lavandières** : présences discrètes comme à l'étang, jamais de sursaut : elles s'effacent en 0,6 s quand on approche à 16 m (chuchotement), lentement si on les fixe 22 à 40 s, et reviennent 45 à 100 s plus tard, seulement si l'on est à plus de 35 m et qu'on ne les regarde pas ;
  - **pont des noyés rompu** (arche du milieu tombée) : on ne traverse pas vers la rive nord, qui reste le domaine des lavandières et du moulin ; les ex-voto sont sur la culée côté chemin ;
  - **le Passeur** : même offrande et même combat en trois phases que la Vieille Mère (mêmes durée et difficulté), la différence vient du courant ×2 et de la phase 3 où il remonte vers l'amont au lieu de plonger ; sa lanterne vacille puis s'éteint au fil de la phase 3 (comme les bougies), et se rallume à la présentation ; il redescend vers l'aval après la prise (« les noyés ont eu leur obole ») ;
  - les phrases propres à chaque boss sont rangées dans ses données (`boss_wake`, `boss_cues`, `boss_finale`) pour les zones suivantes.
- **Audit visuel, lot lisibilité** (demande : « fais un check up de tout ce qui est améliorable, surtout côté visuel », puis « commence par le lot lisibilité »). Choix par défaut, à contester :
  - **rayons du Guetteur** : discrets quand ils balaient (45 % de leur force, tache plus étroite), pleine force seulement quand ils visent (bouchon à la touche, pêcheur traqué, boss) ; ainsi le rouge garde son sens et ne couvre plus tout l'écran pendant la pêche (consigne « pas de rouge partout ») ; la mise en scène des boss (faisceaux braqués, eau qui rougit en phase 3) n'est pas touchée ;
  - **reflet des yeux** sur l'étang resserré (une traînée, plus une nappe) ;
  - **bâtiments** : plutôt que de relever toute la lumière de la nuit (lune, ambiance), un matériau propre aux bâtiments laisse passer un peu de clair de lune vers les murs à l'ombre (`backlight` 0,38) ; la nuit reste aussi lourde, seuls les murs cessent d'être des boîtes noires ; torchis, pierre et ardoise un peu plus clairs ;
  - **lanterne du Passeur** ambre et plus faible ;
  - **interface** : voile du menu plus opaque derrière le titre, nouveau slogan « L'étang, la rivière, des runs à quota… et ce qui regarde d'en haut. », étiquettes de 12-13 px passées à 14 px et plus contrastées, carte du village masquée quand un panneau est ouvert ;
  - l'invite « Tableau des défis » vue sur toutes les captures de plans n'est pas un bug : le pêcheur reste près du tableau pendant que la caméra de debug se déplace.
- **Lot 2, terrain et décor** (demande : « enchaîne avec le lot terrain et décor »). Choix par défaut, à contester :
  - **sol** : la variété vient du shader (plaques, touffes, grain, calés sur la position), plus des triangles : la teinte par facette n'est gardée qu'à moitié sur l'herbe ; roches, sommets et sable ne changent pas ;
  - **sentier** : ornières et cailloux partout, flaques rares (deux bruits doivent coïncider) et sombres, qui brillent seulement sous la lune ; une première version en mettait trop, en longues traînées bleues ;
  - **brume** : gardée (ambiance), mais effacée près de la caméra et un peu assombrie, car elle n'est pas éclairée et luisait comme un voile blanc au premier plan de la pêche ;
  - **fourrés** plutôt que des arbres sur la rive côté caméra : elle reste sans arbres pour ne jamais masquer l'eau, mais n'est plus un aplat ; ailleurs, des fourrés seulement là où aucun décor n'est à 7 m ;
  - le test de marche autour de l'étang garantit que les fourrés ne coupent pas le passage.
- **Refonte de toute la 3D** (demande : « professionnel, agréable au regard, beaucoup moins low poly », avec Blockbench). On commence par le pêcheur : mêmes os, proportions et accessoires, mais surfaces lisses et texture peinte. Validé puis intégré : mêmes animations, doigts et visage mobiles (paupières, sourcils, moustache, mâchoire). Choix par défaut, à contester : visage vieux et sévère ; canne lissée aux métaux patinés ; légère lumière propre au pêcheur pour qu'il ne devienne pas une silhouette noire à contre-jour. La direction artistique « low-poly à facettes » reste valable pour le reste, jusqu'à la refonte de chaque élément.
- **Style de la refonte 3D validé** sur le pêcheur : formes lisses, matières peintes, usure, comme une figurine soignée. Tout le reste du jeu (décor, bâtiments, poissons, personnages, objets) doit suivre ce style.
- **Décor naturel refait dans ce style** et intégré à l'étang et à la Rivière. Choix par défaut : feuilles peintes et feuilles en relief sur les contours, versions allégées au loin pour garder la fluidité, tirage des emplacements renouvelé avec les mêmes règles.
- **Bâtiments et objets refaits dans ce style** et intégrés à l'étang, au hameau, à la ferme, au cimetière et à la Rivière. Choix par défaut : matières éclaircies pour rester lisibles la nuit ; inscriptions de l'étal et du mur du souvenir en peinture sombre ; tirage des petits éléments du hameau renouvelé avec les mêmes règles.
- **Poissons et boss refaits dans ce style** et intégrés. Choix par défaut : grands yeux sur les petites espèces ; corps qui ondule en nageant ; mutations faites en relisant la peinture en trois tons (les écailles et les motifs restent visibles) ; lumière propre un peu plus forte quand le poisson est présenté.
- **Gameplay : direction demandée le 22/12/2026** (la refonte 3D est en pause). Cœur de la pêche inspiré de **ForgeTax** : descendre par paliers, chaque fois avec une chance de descendre, plonger de deux, remonter ou casser la ligne, et une frénésie après un certain nombre de descentes. Remontée avec de grands effets de chance (vidéo fournie), **sans aucun aspect Roblox : tout dans l'esthétique du jeu**. Premier essai jouable dans `scripts/proto/`, à valider. Choix par défaut, à contester : sept couches sous l'étang, cierges pour la chance, forces du folklore qui viennent tirer la ligne.
- **Le Guetteur refait en 3D** (demande : « assimilé à un ours, mais pas un ours, avec plein d'yeux rouges » ; faisceaux jugés pas naturels). Modèle de poils sombres derrière les montagnes, 26 yeux ; regard rendu comme une lumière dans la brume. Choix par défaut, à contester : la tête seule dépasse quand la menace est faible, la gueule ne s'ouvre qu'en montée de menace ; dans l'essai de descente, c'est sa vraie patte qui tire la ligne au rang mythique.
- **Le Guetteur ne se téléporte plus** (demande) : quand on tourne la caméra, il descend doucement derrière les montagnes, puis remonte là où l'on regarde. Si l'on revient vers lui pendant qu'il plonge, il se redresse sur place.
- **Ambiance : premier lot, l'air** (demande : « pas encore assez immergé », brume et effets jugés insuffisants). Brume en volume qui suit le relief, éclairée par la lune et les lampes ; un vent commun à la brume, aux arbres, à l'herbe, aux feuilles et au son. Choix par défaut, à contester : premier plan toujours net pour ne pas gêner la pêche, brume permanente au cimetière et au hameau, brume plus dense quand la menace monte. Suites proposées : eau et reflets, sons placés dans l'espace, météo, présence du corps (pas, souffle, caméra).
- **Ambiance : deuxième lot, l'eau** (accepté : « Oui, l'eau »). Surface lisse et ridée au lieu des facettes, reflets de la scène, traînées des lanternes d'une rive à l'autre. Choix par défaut, à contester : traînées volontairement plus longues que dans la réalité, reflet rouge du Guetteur plus étroit qu'avant, nénuphars toujours visibles à droite de chaque place de pêche.
- **Carte : fin de la refonte 3D et carte garnie** (demande : « terminer tous les éléments 3D qui n'étaient pas terminés au niveau de la map », puis « beaucoup plus garnie et beaucoup plus réaliste au niveau de la composition des alentours et des bâtiments », sans ajouter d'animaux). Folklore, personnages et animaux refaits dans le style validé ; abords de chaque lieu ; quatre lieux nouveaux à l'étang, trois habitations et une tour à la Rivière ; prés clos, sous-bois. Choix par défaut, à contester : les nouveaux lieux sont décoratifs (rien à y faire pour l'instant), le moulin à vent est le repère du fond de l'étang, les murets et haies arrêtent le passage mais laissent toujours des brèches. Eau et brume allégées pour garder la fluidité.
- **Optimisation « sans nuire au graphique »** (demande du 22/12/2026) : seulement des économies invisibles, vérifiées par comparaison d'images. Écarté pour cette raison : baisser la résolution interne, couper l'occlusion ambiante, réduire l'herbe ou les ombres. Résolution qui s'adapte à la fluidité : proposée en option, refusée (« Non, garder ainsi »).
- **Interface refaite entièrement** (demande du 23/12/2026 : « matcher l'ambiance du jeu en restant plutôt sobre »). Direction « le registre du passeur ». Deux polices libres ajoutées avec l'accord de Lilian (IM Fell English, Alegreya). Choix par défaut, à contester : aucun cadre autour des informations en jeu ; lancers comptés en bâtonnets ; l'or et le quota sur une seule ligne ; talents fermés sans bouton, juste un cadenas ; portraits réels et ombres dans l'Aquapédia ; animations sans rebond. L'ancien tiroir d'améliorations, impossible à ouvrir depuis le marchand de manche, est supprimé.
- **La descente devient la pêche du jeu** (23/12/2026 : « ça m'a beaucoup plu, et même au niveau des visuels », « dans le jeu de base »). **Décidé par Lilian** : lancer puis descente aussitôt ; combat de tension supprimé partout ; casse = lancer et série perdus ; espèces par zone et chance de rang par les cierges ; boss tapi au fond ; 6 lancers (5 en boss) ; remontée selon le rang ; améliorations converties ; les cinq chances affichées ; frénésie remise à zéro à chaque lancer ; zones propres à la Rivière tout de suite. **Choix par défaut, à contester** : frénésie limitée à six plongées ; écarts de valeur entre rangs resserrés (×300 au plus au lieu de ×1500) et cotes des hauts rangs relevées (80, 900, 9000) ; quotas de 100 à 590 ; mutations plus probables avec la profondeur ; Montre et Patiente à +1 lancer ; lancer parfait à 8 m ; tanières à 28 et 36 m.
- **Visuels de la descente et des multiplicateurs** (23/12/2026). **Décidé par Lilian** : de plus en plus noir, mais chaque zone génère sa propre lumière ; gouffre en profondeur vu de côté ; priorité aux parois, aux poissons et aux présences ; vrais passages entre les zones, sans ralentir ; multiplicateurs montrés seulement en haut, portés par les yeux du Guetteur, avec un rythme qui s'emballe ; sur un ×4 ou un ×5, le ciel réagit et le nombre frappe l'écran. Rebords et arrière-plans validés ; blocs posés entre la paroi et le milieu refusés (« pas du tout naturel ») : les saillies sont désormais sculptées dans la roche. Choix par défaut, à contester : yeux ouverts jusqu'à l'apparition du poisson, ×4 bleu froid et ×5 or pâle, image qui perd sa couleur juste avant l'apparition et à la casse, canne cachée pendant la présentation.
- **Règles des multiplicateurs** (23/12/2026, dans le jeu). **Décidé par Lilian** : valeur d'un œil = fourchette de la zone + actes (+1 plongée ×2, +1 zone traversée sans accroc, −1 si accroché ou remonté, jamais sous ×1) ; yeux spéciaux jumeau, sang (×10 mais ferme un autre œil), doré (or ×2, deux dorés = ×3), aveugle (×1), plus fréquents en profondeur ; le joueur regarde seulement ; le nombre grimpe sous ses yeux avec un petit mot ; bon fond vers ×500, plus de ×10 000 très rarement ; amélioration Chance et Trèfle gardés en pourcentage ; choix des objets laissé à Claude. Choix par défaut, à contester : rien ne compte pendant la frénésie ; sept yeux au plus (huit avant, au-delà de 84 m) ; objets Collyre, Miroir et Aiguille disponibles dès le début ; Obole écartée (or doublé sans risque) ; l'Aiguille attire l'œil de sang et ferme les deux yeux les plus faibles, car fermés au hasard l'objet affaiblissait le joueur ; œil doré valable sur un boss.
- **Zones de la descente à refaire** (24/12/2026 : « j'aime bien l'ambiance générale et toutes les différentes zones », mais « j'ai pas du tout aimé la 3D » : la rendre « beaucoup plus belle et garnie et cohérente », sans ponts ni maisons « dans tous les sens »). **Décidé par Lilian** : une première zone, Les Roseaux, à juger avant les autres ; bordures remplacées par un vrai lieu coupé en deux, en terrasses ; 3D peinte et sculptée ; presque réaliste en haut, de plus en plus étrange vers la Gueule. Règle retenue pour toutes les zones : tout pousse, repose ou pend de quelque chose. Choix par défaut, à contester : saule les pieds dans l'eau à gauche, ponton et barque amarrée à droite, un trou au milieu qui mène à la Vase.
- **Toutes les zones, la traversée et les profondeurs** (24/12/2026 : « c'était parfait, tu peux faire tout le reste de la même manière », « carte blanche » ; puis des transitions entre les mondes et « au moins le double » de zones). **Décidé par Lilian** : même façon de faire que Les Roseaux pour les 13 autres zones ; bancs de poissons plus réalistes partout ; transitions animées entre les deux mondes ; au moins deux fois plus de zones, plus bas, dans chacun. Compris ainsi : 14 zones par carte au lieu de 7. **Choix par défaut, à contester** : l'Étang descend dans la bête (Gésier, Nacre, Sels, Nid), puis chez le Guetteur (Grenier, Forêt renversée, Œil) ; la Rivière suit le travail du Passeur (Jardins, Registre, Péage, Cloches), puis ce qu'il cache (Miroir, Fils) et finit à la Source, seule zone paisible. Sous 96 m, casse à 80 % sans la Ligne de crin noir, 28 % avec ; les yeux y sont dorés, car la chance touche déjà son plafond ; les espèces sont les plus rares de la carte, sans nouvelle espèce. Traversée de 11 s, qu'un clic abrège.
- **Poissons à refaire et poissons des profondeurs** (24/12/2026 : « refais en beaucoup mieux les modèles 3d de tous les poissons plus ceux propres aux profondeurs »). **Décidé par Lilian** : quelques-uns d'abord (gardon, perche, brochet, la Perlière, le Bourdon), à juger avant les autres ; style « réaliste et inquiétant » ; deux nouvelles espèces par zone profonde (28), une plus courante et une très rare ; des créatures nées de leur zone. Nouvel atelier : `tools/poissons/`. Essai jugé « très, très bien », sauf le Bourdon : « il manque un peu de cohérence », « un tout petit corps, mais avec une immense tête ». **Règle retenue** : même totalement imaginaire, une créature garde les proportions crédibles d'un vrai animal ; l'objet ou le lieu devient un de ses organes. Le reste laissé à Claude (« je te laisse faire »). Choix par défaut, à contester : les 28 noms et concepts (voir README) ; l'espèce courante est épique, la très rare mythique ; silure, carpe miroir, brochet roi, lamproie, saumon et anguille blême ne vivent plus sous 96 m, la carpe koï et la truite marbrée y restent pour le rang légendaire.
- **Fin de la refonte 3D** (24/12/2026 : « tu vas terminer le monde en 3D […] je veux que tu finisses tout le monde en 3D et tous les poissons »). Le sol, les fleurs, le petit matériel et les derniers objets à facettes sont refaits. Choix par défaut, à contester : le sol garde les couleurs de la palette et sa forme (rien ne change de place), seules les matières et la lumière changent ; le matériel de pêche paraît usé (laque écaillée, métal piqué) ; quatre fleurs réelles (marguerite, bouton d'or, campanule, coquelicot).
- **Pêcheur refait** (24/12/2026 : « fais-le en beaucoup mieux, mais en gardant le même esprit, les mêmes habits », puis « ses épaules […] sont un peu pointues » et « applique-toi vraiment au niveau des animations pour que ça soit au plus naturel »). Choix par défaut, à contester : tête un peu plus petite, pour des proportions d'homme ; épaules tombantes de vieux pêcheur ; animations toujours calculées, enrichies plutôt que remplacées ; il reste lent et posé au repos, sans geste nouveau.
- **Remontée refaite** (24/12/2026 : « refaire les effets de chance », en doubler ou tripler le nombre, les accorder aux profondeurs, garder la main en dernier mais « beaucoup plus impressionnante et terrifiante »). **Décidé par Lilian** : des choses arrachées au fond plutôt que des forces qui aident ; 15 degrés, 14 plus la main ; de nouvelles raretés, avec les espèces redistribuées ; la main se voit quand on atteint ce degré, jamais autrement. **Choix par défaut, à contester** : anciennes raretés laissées à leur cote, nouvelles intercalées et ajoutées au-dessus ; une prise peut dépasser la rareté de son espèce ; carpe koï et truite marbrée ne descendent plus sous 112 m ; la main sort de l'eau au lieu de descendre du ciel. À venir (annoncé par Lilian) : une chance qui s'accumule beaucoup plus. À la Rivière, plus étroite, choses et main sont plus proches et la main un quart plus petite.
- **Ombre de poisson à la remontée** (24/12/2026 : « en premier, le poisson remonte… juste une ombre de poisson, générique », puis les choses tirées de l'eau « interagissent avec ce poisson et le modifient »). **Décidé par Lilian** : c'est seulement visuel, la prise est calculée avant. **Choix par défaut, à contester** : chaque chose a sa trace à elle ; les traces restent mais s'assombrissent pour que l'ombre reste une ombre ; le vrai poisson n'en garde rien ; le poisson montré est un peu plus grand du Commun au Mythique ; une remontée dure environ 1,3 s de plus, et 0,1 à 0,2 s de plus par chose.
- **Suites demandées, pas encore commencées** (à concevoir avec Lilian, questions d'abord) : ajouter encore des multiplicateurs ; beaucoup plus de poissons, dont ceux des profondeurs.
