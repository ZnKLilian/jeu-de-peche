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
## Nacre des perles (monnaie du village, fruits de l'arbre des talents).
@export var pearl: Color
@export var sun: Color
@export var ambient: Color

@export_group("Moments de la journée")
@export var dusk_sky: Color
@export var dusk_horizon: Color
@export var night_sky: Color
@export var night_horizon: Color
@export var moon: Color

@export_group("Personnages")
@export var skin: Color
@export var cloth_dark: Color

static var _default: Palette


static func get_default() -> Palette:
	if _default == null:
		_default = load("res://resources/palette.tres") as Palette
	return _default
