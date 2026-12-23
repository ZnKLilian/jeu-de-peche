class_name Palette
extends Resource
## Palette centrale du jeu : toute couleur affichée provient d'ici (ou d'une ressource de données).

@export_group("Base")
@export var sky_top: Color
@export var sky: Color
@export var sky_horizon: Color
@export var water_shallow: Color
@export var water_deep: Color
@export var grass: Color
## Plaques sombres du sol (mousse, herbe humide) et plaques sèches (herbe jaunie, terre), peintes par
## le shader du sol pour casser les grands triangles du terrain.
@export var ground_moss: Color
@export var ground_dry: Color
@export var sand: Color
@export var wood: Color
@export var rock: Color
@export var accent: Color
@export var panel: Color
@export var text: Color

@export_group("Lumière et effets")
@export var foam: Color
@export var flower_yellow: Color
@export var flower_violet: Color
@export var sun: Color
@export var ambient: Color

@export_group("Moments de la journée")
@export var dusk_sky: Color
@export var dusk_horizon: Color
@export var night_sky: Color
@export var night_horizon: Color
@export var moon: Color

@export_group("Nuit menaçante")
## Haut du ciel, milieu et horizon de la nuit sans fin ; brume au ras de l'horizon.
@export var dread_top: Color
@export var dread_sky: Color
@export var dread_horizon: Color
@export var dread_fog: Color
## Lumière de lune voilée et ambiance de la nuit.
@export var dread_moon: Color
@export var dread_ambient: Color
## Nuages lourds, leur bord éclairé par la lune.
@export var cloud_dark: Color
@export var cloud_rim: Color
## La silhouette du ciel : corps, et lueur de ses yeux.
@export var watcher_body: Color
@export var watcher_eye: Color
## Faisceaux rouges qui partent de ses yeux et balaient la carte.
@export var watcher_beam: Color
## Eau qui rougit pendant le combat d'un boss.
@export var boss_blood: Color
## Antenne lumineuse du bouchon (bâton chimique vert pâle), et sa lueur quand ça mord.
@export var bobber_glow: Color
@export var bobber_alert: Color

@export_group("Folklore de l'étang")
## Effigies, totems, offrandes et présences de la zone 1 (FolkDecor).
## Paille des effigies.
@export var folk_straw: Color
## Toile de sac (têtes et corps des effigies).
@export var folk_sack: Color
## Os et arêtes.
@export var folk_bone: Color
## Cordes et ficelles.
@export var folk_rope: Color
## Bois gris et vermoulu des totems.
@export var folk_wood: Color
## Peinture rouge sombre des yeux et des signes.
@export var folk_paint: Color
## Rubans rouges délavés.
@export var folk_cloth: Color
## Cire des bougies.
@export var folk_wax: Color
## Flamme des bougies.
@export var folk_flame: Color
## Robes des silhouettes qui guettent.
@export var folk_robe: Color
## Masque pâle des silhouettes.
@export var folk_face: Color
## Poissons morts des offrandes.
@export var folk_dead_fish: Color
## Brume au ras de l'eau.
@export var folk_mist: Color
## Brume de toute la scène (Atmosphere).
@export var air_mist: Color

@export_group("Hameau abandonné")
## Hameau, ferme et cimetière loin du sentier (HamletDecor).
## Pierres des murs, des puits et des tombes.
@export var hamlet_stone: Color
## Torchis sale des maisons.
@export var hamlet_plaster: Color
## Colombages et planches noircies.
@export var hamlet_timber: Color
## Chaume pourri des toits.
@export var hamlet_thatch: Color
## Ardoises et bardeaux de la chapelle.
@export var hamlet_slate: Color
## Lueur des rares fenêtres encore éclairées.
@export var hamlet_window: Color
## Terre retournée (tombes, sillons).
@export var hamlet_soil: Color
## Écorce des arbres morts.
@export var dead_bark: Color

@export_group("Lumières de nuit")
## Lumière des lanternes et des lampes : ambre sale, un peu blafard, jamais doré ni cosy.
@export var lamp_light: Color
## Verre des lanternes allumées.
@export var lamp_glass: Color
## Eau de l'étang la nuit : vert-noir trouble au bord, presque noire au fond ; écume grise.
@export var murk_shallow: Color
@export var murk_deep: Color
@export var murk_foam: Color

@export_group("Faune de nuit")
## Corbeaux et corneilles.
@export var crow_feather: Color
## Plumage des chouettes.
@export var owl_feather: Color
## Yeux des chouettes, qui accrochent la lumière.
@export var owl_eye: Color
## Ailes des chauves-souris.
@export var bat_wing: Color

@export_group("Interface")
## « Le registre du passeur » : feuillets couleur de nuit, écriture couleur d'os, ombres presque noires.
@export var ui_paper: Color
@export var ui_ink: Color
@export var ui_shade: Color
## Peinture rouge passée, écrite puis en aplat : le seul accent (action principale, danger, boss).
@export var ui_ember: Color
@export var ui_ember_fill: Color
## Cire de bougie : l'or, ce qui s'achète, ce qui est choisi.
@export var ui_wax: Color
## Lichen : ce qui est réussi ; eau : ce qui avance ou informe ; perle : la monnaie du village.
@export var ui_lichen: Color
@export var ui_water: Color
@export var ui_pearl: Color

@export_group("Sous l'eau")
## Descente : surface vue d'en dessous, rais de lune, poussières en suspension.
@export var deep_surface: Color
@export var deep_ray: Color
@export var deep_speck: Color
## Lueurs qui balisent les zones : froide, d'ossuaire, de braise, de l'autre rive.
@export var deep_glow_cold: Color
@export var deep_glow_bone: Color
@export var deep_glow_ember: Color
@export var deep_glow_pale: Color
## Lanterne au bout de la ligne ; eau pendant la frénésie.
@export var deep_lantern: Color
@export var deep_frenzy: Color

@export_group("Personnages")
@export var skin: Color
@export var cloth_dark: Color

@export_group("Pêcheur")
## Le pêcheur du joueur : vieux pêcheur de nuit, habits usés, couleurs éteintes.
## Peau tannée par le vent.
@export var fisher_skin: Color
## Cheveux et barbe poivre et sel.
@export var fisher_hair: Color
## Veste de toile cirée.
@export var fisher_coat: Color
## Pull de laine.
@export var fisher_sweater: Color
## Pantalon de grosse toile.
@export var fisher_trousers: Color
## Bottes de caoutchouc.
@export var fisher_boots: Color
## Cuir (ceinture, mitaines, coudières, étui).
@export var fisher_leather: Color
## Écharpe de laine rouge passé.
@export var fisher_scarf: Color
## Feutre du chapeau.
@export var fisher_hat: Color
## Laiton terni (boucle, boutons, montre).
@export var fisher_brass: Color

static var _default: Palette


static func get_default() -> Palette:
	if _default == null:
		_default = load("res://resources/palette.tres") as Palette
	return _default
