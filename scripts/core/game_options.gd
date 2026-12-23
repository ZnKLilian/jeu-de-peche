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
## Luminosité de la scène 3D (exposition), de 0,6 à 1,8 ; l'interface ne change pas.
const BRIGHTNESS_MIN: float = 0.6
const BRIGHTNESS_MAX: float = 1.8
static var brightness: float = 1.0
static var _applied_brightness: float = -1.0
## Confort visuel : pas de clignotement, halos plus doux, pas de fondu clair.
static var reduce_flashes: bool = false
## Bandeau de rappel des touches (touche H en jeu).
## Volumes, de 0 à 1.
static var volume_effects: float = 1.0
static var volume_ambience: float = 0.7
static var show_hints: bool = true
## Mod menu (touche F8 en jeu) : se donner de l'or, des poissons, avancer dans la run.
static var mod_menu: bool = false
## Qualité graphique : 0 = auto (selon la carte graphique), puis basse, moyenne, haute.
static var quality: int = 0
## Compteur d'images par seconde, en bas à gauche.
static var show_fps: bool = false
const QUALITY_NAMES: Array[String] = ["Auto", "Basse", "Moyenne", "Haute"]
const LOW: int = 1
const MEDIUM: int = 2
const HIGH: int = 3
static var _applied_level: int = -1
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
		brightness = clampf(float(cfg.get_value("affichage", "luminosite", 1.0)), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
		show_hints = cfg.get_value("controles", "aide_touches", true)
		mod_menu = cfg.get_value("triche", "mod_menu", false)
		quality = clampi(int(cfg.get_value("affichage", "qualite", 0)), 0, HIGH)
		show_fps = cfg.get_value("affichage", "compteur_images", false)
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
	cfg.set_value("affichage", "luminosite", brightness)
	cfg.set_value("controles", "aide_touches", show_hints)
	cfg.set_value("triche", "mod_menu", mod_menu)
	cfg.set_value("affichage", "qualite", quality)
	cfg.set_value("affichage", "compteur_images", show_fps)
	cfg.set_value("son", "effets", volume_effects)
	cfg.set_value("son", "ambiance", volume_ambience)
	cfg.save(PATH)


static func apply() -> void:
	for bus: Array in [[&"Effets", volume_effects], [&"Ambiance", volume_ambience]]:
		var i: int = AudioServer.get_bus_index(bus[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(bus[1], 0.0001)))
			AudioServer.set_bus_mute(i, float(bus[1]) <= 0.0)
	_apply_quality()
	_apply_brightness()
	var wanted: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != wanted:
		DisplayServer.window_set_mode(wanted)


## Prévient l'éclairage quand la luminosité a changé.
static func _apply_brightness() -> void:
	if is_equal_approx(brightness, _applied_brightness):
		return
	_applied_brightness = brightness
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var bus: Node = tree.root.get_node_or_null(^"EventBus")
	if bus != null:
		bus.emit_signal(&"brightness_changed")


# --- Qualité graphique -------------------------------------------------------------------

## Niveau réellement utilisé (LOW, MEDIUM ou HIGH) : le choix du joueur, ou celui détecté en « Auto ».
static func level() -> int:
	return quality if quality > 0 else detected_level()


## Auto : basse en OpenGL (rendu de compatibilité) ou sans vraie carte graphique, moyenne sur une puce intégrée.
static func detected_level() -> int:
	if is_compatibility():
		return LOW
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return HIGH
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			return MEDIUM
	return LOW


## Vrai avec le rendu OpenGL (--rendering-method gl_compatibility, ou repli automatique sans Vulkan).
static func is_compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Résolution 3D, anticrénelage et ombres douces ; l'éclairage et l'herbe suivent via EventBus.graphics_changed.
static func _apply_quality() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var lvl: int = level()
	var vp: Viewport = tree.root
	# FSR seulement en moyenne (image réduite à 80 %) : à 100 % il n'apporterait qu'un filtre de netteté.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if lvl == MEDIUM and not is_compatibility() \
		else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = {LOW: 0.6, MEDIUM: 0.8, HIGH: 1.0}[lvl]
	vp.msaa_3d = Viewport.MSAA_4X if lvl == HIGH else Viewport.MSAA_DISABLED
	# Détail des modèles : on en change quand l'écart à l'écran dépasse 1,5 pixel (1 en haute) ; halo lissé simplement.
	vp.mesh_lod_threshold = 1.0 if lvl == HIGH else 1.5
	RenderingServer.environment_glow_set_use_bicubic_upscale(lvl == HIGH)
	# SSAO : jamais éteinte (voir LightingRig), mais au plus bas hors qualité haute.
	if lvl == HIGH:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	else:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.5, 1, 30.0, 120.0)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if lvl == HIGH else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	if lvl != _applied_level:
		_applied_level = lvl
		var bus: Node = tree.root.get_node_or_null(^"EventBus")
		if bus != null:
			bus.emit_signal(&"graphics_changed")
