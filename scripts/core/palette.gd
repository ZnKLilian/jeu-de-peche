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
## Antenne lumineuse du bouchon (bâton chimique vert pâle), et sa lueur quand ça mord.
@export var bobber_glow: Color
@export var bobber_alert: Color

@export_group("Interface")
## Panneaux couleur encre, texte couleur d'os, ombres presque noires.
@export var ui_paper: Color
@export var ui_ink: Color
@export var ui_shade: Color

@export_group("Personnages")
@export var skin: Color
@export var cloth_dark: Color

static var _default: Palette


static func get_default() -> Palette:
	if _default == null:
		_default = load("res://resources/palette.tres") as Palette
	return _default
