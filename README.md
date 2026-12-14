# Jeu de pêche incrémental 3D (Godot 4.8)

Cahier des charges : [PROMPT.md](PROMPT.md) · Plan : [PLAN.md](PLAN.md)

## État actuel : étape 4, boucle de pêche

- **Trois spots** signalés par un panneau : le bout du ponton, le gros rocher plat et le petit ponton de la roselière. Chacun a ses propres chances d'espèces (le brochet est plus fréquent dans la roselière).
- **S'installer :** approche-toi d'un spot, « E : Pêcher ici » apparaît. Le pêcheur s'assoit, sort sa canne et la caméra passe en vue de pêche 3/4. **E** ou **Échap** pour se relever.
- **Lancer :** maintiens le clic gauche (ou Espace), la jauge fait des allers-retours ; relâche. La zone dorée (90 à 100 %) donne « Lancer parfait » : +10 % de chance sur les espèces plus rares.
- **Attendre :** 2 à 6 s. Petites touches sur le bouchon, l'ombre du poisson approche.
- **Ferrer :** le bouchon frémit (0,25 s, petit « tic »), puis plonge avec un « ! ». Clique dans les 0,8 s ; en moins de 0,35 s c'est « Parfait » (+25 % de valeur, utilisé à l'étape économie).
- **Combat :** maintiens pour tendre la ligne, relâche pour la détendre ; garde le curseur dans la zone verte pour faire avancer le poisson. Tension au maximum 0,5 s : la ligne casse ; à zéro 1,5 s : le poisson se décroche. La canne plie, la ligne rougit près de la casse.
- **Prise :** le poisson jaillit, fait un salto, se présente face à la caméra ; sa carte indique rareté, taille, poids, « Nouvelle espèce » ou « Record ». Un clic passe la présentation.
- **Combo :** +5 % par prise consécutive (jusqu'à ×2), remis à zéro sur un ferrage raté, une casse ou une fuite.
- **Première prise garantie :** attente de 2 s, gardon, combat court qui ne peut pas échouer.
- **Sons** doux générés par le jeu (lancer, plouf, touches, ferrage, moulinet, carillons de prise).

**Animations du pêcheur**
- **Marche et course** : les jambes sont animées par cinématique inverse. Les pieds restent posés au sol pendant l'appui et déroulent du talon à la pointe. Ils suivent aussi le relief.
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
- Marche à 2,3 m/s et course à 6,2 m/s (Maj), pour que la cadence des pas reste naturelle.

Pas encore là (étape 5) : vente, bourriche, or, sauvegarde. Les records ne durent que le temps de la partie.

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
| Maj | courir |
| Souris | regarder |
| V | vue 1re / 3e personne |
| E | s'installer à un spot / se relever |
| F | inspecter la canne |
| Clic gauche ou Espace | lancer (maintenir), ferrer, tendre la ligne (maintenir) |
| Échap | pause (en balade) ou se relever (en pêche) |
| F1 (au menu, débogage) | changer de point de vue |

### Tests automatiques par captures

```powershell
& "C:\Users\lilia\Downloads\Godot_v4.8-stable_win64.exe" --path "C:\Users\lilia\Desktop\Jeu de peche" -- --auto=1.0:entrer,3.6:avancer,5.0:stop --shots=0.8:actuel,4.6:actuel
```

Actions possibles pour `--auto` : entrer, avancer, gauche, stop, vue, pause, menu, debout (pêcheur debout sans quitter le menu), pecher1 / pecher2 / pecher3 (s'installer à un spot), bot (le jeu pêche tout seul), lever, courir / marcher, inspecter, geste0 à geste5 (gestes d'attente), profil / face / cameranormale (caméra de contrôle sur le pêcheur). Points de vue pour `--shots` : actuel, principal, pecheur, poissons, visage, canne, debout, dos. Les images vont dans `captures/`.

## Organisation

| Dossier | Contenu |
|---|---|
| `scenes/` | une scène par système (zone, éclairage, pêcheur, bouchon, ligne, menus, joueur) |
| `scripts/ui/` | thème, menu principal, pause, options, rappel des commandes |
| `scripts/player/` | déplacement et caméra de balade |
| `scripts/meshes/` | générateurs low-poly (formes biseautées, poissons) |
| `scripts/world/` | étang, eau, éclairage |
| `scripts/fishing/` | pêcheur, bouchon, ligne, poissons, contrôleur de la boucle de pêche |
| `scripts/autoload/` | AudioManager (sons générés) |
| `resources/` | palette centrale et données des poissons (.tres) |
| `shaders/` | eau stylisée, balancement au vent |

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
- Infobulle pour la touche F la première fois ; bandeau d'aide masquable.
- Options : sensibilité souris, inversion Y, champ de vision, touches réassignables, mode daltonien.
- Support manette et vibrations ; repères visuels pour jouer sans le son.
- Ambiance sonore (oiseaux, vent, clapotis) et sons de pas synchronisés aux appuis.

**Animation**
- Doigts qui se ferment sur la canne, expressions.
- Réactions de pêche (brandir la prise, hausser les épaules).
- Mouvement secondaire du gilet ; vrai pas de demi-tour.

**Technique**
- Découper `fisher.gd` (rig, locomotion, gestes, inspection).
- Transformer les scénarios `--auto` en tests de non-régression.
- Exposer les réglages avec `@export` ; niveaux de détail et options graphiques.
- Remplacer à terme les sons générés par de vrais fichiers audio.
