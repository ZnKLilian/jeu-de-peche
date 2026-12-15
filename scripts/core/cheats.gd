class_name Cheats
extends RefCounted
## Réglages du mod menu (option « Mod menu », touche F8 en jeu). Rien n'est enregistré :
## ils repartent à zéro au lancement du jeu et quand l'option est désactivée.

## Les lancers ne diminuent plus.
static var infinite_casts: bool = false
## Vitesse du jeu (Engine.time_scale).
static var speed: float = 1.0
const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]


## Tout redevient normal : lancers, vitesse, tirages imposés.
static func reset() -> void:
	infinite_casts = false
	set_speed(1.0)
	EconomyManager.forced_rarity = &""
	EconomyManager.forced_mutation = &""


static func set_speed(v: float) -> void:
	speed = v
	Engine.time_scale = v


## Vrai si le mod menu est autorisé (option cochée).
static func enabled() -> bool:
	return GameOptions.mod_menu
