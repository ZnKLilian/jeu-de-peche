class_name GameOptions
extends RefCounted
## Options du joueur, enregistrées dans user://options.cfg.

const PATH: String = "user://options.cfg"
## Champ de vision vertical, en degrés, pendant la balade. Le menu et la pêche gardent leur cadrage.
const FOV_DEFAULT: float = 45.0
const FOV_MIN: float = 40.0
const FOV_MAX: float = 80.0

static var fullscreen: bool = false
static var first_person: bool = false
static var mouse_sensitivity: float = 1.0
static var invert_y: bool = false
static var fov: float = FOV_DEFAULT
## Confort visuel : pas de clignotement, halos plus doux, pas de fondu clair.
static var reduce_flashes: bool = false
## Bandeau de rappel des touches (touche H en jeu).
static var show_hints: bool = true
static var _loaded: bool = false


static func load_options() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		fullscreen = cfg.get_value("affichage", "plein_ecran", false)
		first_person = cfg.get_value("controles", "premiere_personne", false)
		mouse_sensitivity = cfg.get_value("controles", "sensibilite_souris", 1.0)
		invert_y = cfg.get_value("controles", "inverser_y", false)
		fov = clampf(cfg.get_value("affichage", "champ_de_vision", FOV_DEFAULT), FOV_MIN, FOV_MAX)
		reduce_flashes = cfg.get_value("affichage", "reduire_flashs", false)
		show_hints = cfg.get_value("controles", "aide_touches", true)
	apply()


static func save_options() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("affichage", "plein_ecran", fullscreen)
	cfg.set_value("controles", "premiere_personne", first_person)
	cfg.set_value("controles", "sensibilite_souris", mouse_sensitivity)
	cfg.set_value("controles", "inverser_y", invert_y)
	cfg.set_value("affichage", "champ_de_vision", fov)
	cfg.set_value("affichage", "reduire_flashs", reduce_flashes)
	cfg.set_value("controles", "aide_touches", show_hints)
	cfg.save(PATH)


static func apply() -> void:
	var wanted: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != wanted:
		DisplayServer.window_set_mode(wanted)
