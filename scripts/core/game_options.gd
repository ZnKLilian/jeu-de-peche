class_name GameOptions
extends RefCounted
## Options du joueur, enregistrées dans user://options.cfg.

const PATH: String = "user://options.cfg"
## Champ de vision vertical, en degrés, pendant la balade. Le menu et la pêche gardent leur cadrage.
const FOV_DEFAULT: float = 45.0
const FOV_MIN: float = 40.0
const FOV_MAX: float = 80.0
## La 1re personne paraît vite étriquée : elle voit un peu plus large que le réglage.
const FOV_FIRST_PERSON_EXTRA: float = 17.0

static var fullscreen: bool = false
static var first_person: bool = false
static var mouse_sensitivity: float = 1.0
static var invert_y: bool = false
static var fov: float = FOV_DEFAULT
## Confort visuel : pas de clignotement, halos plus doux, pas de fondu clair.
static var reduce_flashes: bool = false
## Moment de la journée : 0 = cycle, puis matin, jour, soir, nuit (voir DayCycle.Mode).
static var day_mode: int = 0
## Bandeau de rappel des touches (touche H en jeu).
## Volumes, de 0 à 1.
static var volume_effects: float = 1.0
static var volume_ambience: float = 0.7
static var show_hints: bool = true
## Mod menu (touche F8 en jeu) : se donner de l'or, des poissons, avancer dans la run.
static var mod_menu: bool = false
## Faux pendant les essais automatiques : ils ne modifient jamais les options du joueur.
static var persist: bool = true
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
		day_mode = clampi(int(cfg.get_value("affichage", "moment", 0)), 0, 4)
		show_hints = cfg.get_value("controles", "aide_touches", true)
		mod_menu = cfg.get_value("triche", "mod_menu", false)
	volume_effects = clampf(cfg.get_value("son", "effets", 1.0), 0.0, 1.0)
	volume_ambience = clampf(cfg.get_value("son", "ambiance", 0.7), 0.0, 1.0)
	apply()


static func save_options() -> void:
	if not persist:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("affichage", "plein_ecran", fullscreen)
	cfg.set_value("controles", "premiere_personne", first_person)
	cfg.set_value("controles", "sensibilite_souris", mouse_sensitivity)
	cfg.set_value("controles", "inverser_y", invert_y)
	cfg.set_value("affichage", "champ_de_vision", fov)
	cfg.set_value("affichage", "reduire_flashs", reduce_flashes)
	cfg.set_value("affichage", "moment", day_mode)
	cfg.set_value("controles", "aide_touches", show_hints)
	cfg.set_value("triche", "mod_menu", mod_menu)
	cfg.set_value("son", "effets", volume_effects)
	cfg.set_value("son", "ambiance", volume_ambience)
	cfg.save(PATH)


static func apply() -> void:
	for bus: Array in [[&"Effets", volume_effects], [&"Ambiance", volume_ambience]]:
		var i: int = AudioServer.get_bus_index(bus[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(bus[1], 0.0001)))
			AudioServer.set_bus_mute(i, float(bus[1]) <= 0.0)
	var wanted: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != wanted:
		DisplayServer.window_set_mode(wanted)
