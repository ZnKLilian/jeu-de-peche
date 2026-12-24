extends Node3D
## Scène principale : le diorama de l'étang sert de menu principal ; « Nouvelle partie » ou
## « Continuer » font entrer dans la peau du pêcheur, qui se lève pour se balader.
## Entre deux runs, l'étang est le village : arbre des talents, cabane, musée, tableau des défis, atelier ;
## E devant un lieu l'ouvre. La run part du grand ponton (E, « Partir ») et y revient à la fin.
## Pendant une run, près d'un spot de pêche, E pour s'installer (vue de pêche 3/4) ; E ou Échap pour se relever.
##
## Débogage (jamais à l'export) :
##   F1 au menu : change de point de vue.
##   godot --path . -- --shots=2.5:actuel,4:poissons --auto=1.0:entrer,4.0:avancer,6.0:stop,6.5:vue
##   --auto=…,3.5:pecher1,4.0:bot  s'installe au spot 1 (2, 3) et laisse le joueur automatique pêcher.
##   --auto=…,comptoir,boutique,or,acheter  comptoir, boutique et or de test.
##   --auto=…,finmanche,suivante,nouvellerun  fin de manche, manche suivante, nouvelle run.
##   --auto=…,partir,village  départ d'une run au grand ponton ; retour au village après le récapitulatif.
##   --auto=…,talents,cabane,defis,atelier,ponton,perles  panneaux du village ; 50 perles de test.
##   --auto=…,menace_0.9,menace  impose la présence de la silhouette du ciel (0 à 1), puis la rend à la partie.
##   --auto=…,pecher1,plonge_8,dplus,dissue_4,dremonte  descente au palier 8, un cran de plus, issue imposée, remontée.
##   --auto=…,manche_2,pecher1,offrande,bot  manche boss : offrande, descente jusqu'au boss, remontée.
##   --auto=…,manche_3  manche 2-A : on débarque aussitôt à la Rivière (pecher1 à 3 y prennent ses spots).
##   Avec --auto ou --shots, la partie est sauvegardée à part (user://debug/) : la vraie sauvegarde est intacte.

enum State { MENU, ENTERING, EXPLORING, PAUSED, LEAVING, SITTING, FISHING, STANDING, TRAVELLING }

const POND_FISH: Array[FishData] = [
	preload("res://resources/fish/etang/gardon.tres"),
	preload("res://resources/fish/etang/perche.tres"),
	preload("res://resources/fish/etang/brochet.tres"),
]
const MAIN_MENU_SCENE: PackedScene = preload("res://scenes/ui/main_menu.tscn")
const PAUSE_MENU_SCENE: PackedScene = preload("res://scenes/ui/pause_menu.tscn")
const CONTROLS_HINT_SCENE: PackedScene = preload("res://scenes/ui/controls_hint.tscn")
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player_controller.tscn")

## Durée de la mise en scène « le pêcheur range sa canne et se lève ».
const ENTER_DURATION: float = 2.3
const SIT_DURATION: float = 1.35
const STAND_DURATION: float = 1.6
const FISHING_HINT := "Clic / Espace : lancer (maintenir, relâcher)    %s / Échap : se lever    %s : masquer"
const BOSS_HINT := "    %s : offrande (manche boss)"

@onready var zone: PondZone = $PondZone
@onready var fisher: Fisher = $Fisher
@onready var bobber: Bobber = $Bobber
@onready var fishing_line: FishingLine = $FishingLine
@onready var camera: DioramaCamera = $Camera

var state: State = State.MENU
var _menu: MainMenu
var _pause: PauseMenu
var _hint: ControlsHint
var _fade: ColorRect
var _player: PlayerController
var _menu_time: float = 0.0
var _transition: Tween
var _cam_from: Transform3D
var _cam_blend: float = 0.0
var _debug_view: bool = false
var _showcase: Node3D
var _shots: Array = []  # [temps, point de vue]
var _auto: Array = []  # [temps, action]
var _time: float = 0.0
var _hud: FishingHUD
var _fishing: FishingController
var _dive_ui: DescentUI
var _spot: FishingSpot
var _near_spot: FishingSpot
var _fish_time: float = 0.0
var _fish_look: Vector3
var _camera_sides: Dictionary = {}
var _econ: EconomyHUD
var _debug_rng := RandomNumberGenerator.new()
## Points de vue fixes des essais (position, cible, champ) : mêmes cadres avant et après une retouche.
const DEBUG_CAMERAS: Dictionary = {
	"plan_rive": [Vector3(-34.0, 5.5, 20.0), Vector3(-4.0, 0.0, -6.0), 60.0],
	"plan_prairie": [Vector3(-40.0, 3.4, 30.0), Vector3(-75.0, 3.0, 40.0), 62.0],
	"plan_eau": [Vector3(-16.0, 2.2, 12.0), Vector3(4.0, 0.0, -10.0), 55.0],
	"plan_haut": [Vector3(0.0, 38.0, 52.0), Vector3(0.0, 0.0, 0.0), 55.0],
	"plan_cabane": [Vector3(21.5, 3.0, -15.0), Vector3(33.0, 2.6, -23.0), 50.0],
	"plan_comptoir": [Vector3(-21.6, 2.6, 20.6), Vector3(-23.1, 2.1, 25.9), 50.0],
	"plan_camp": [Vector3(-14.5, 3.4, -21.0), Vector3(-22.0, 1.0, -27.5), 50.0],
	"plan_soleil": [Vector3(8.0, 3.0, 24.0), Vector3(-6.0, 6.0, -30.0), 65.0],
}
## Hauteur (m) visée au-dessus de l'eau par la caméra de pêche, pour laisser voir le ciel.
const SKY_LIFT: float = 1.5
var _cycle: NightCycle
var _watcher: SkyWatcher
var _beams: WatcherBeams
var _air: Atmosphere
var _debug_camera: Camera3D
var _debug_follow: Node3D          # animal suivi par la caméra de contrôle
var _debug_reach: float = 1.0
var _debug_look := Vector2.INF      # regard imposé par les essais (lacet, hauteur)
var _frames_from: int = -1
var _frames_at: int = 0
var _frame_log := PackedFloat32Array()    # durée de chaque image (ms) pendant une mesure
var _frame_last: int = 0
var _aquapedia: AquapediaPanel
var _travel: TravelPanel
var _run_panel: RunPanel
var _mod: ModMenuPanel
## Marchand de manche (étal du comptoir, entre deux manches).
var _shop: ShopPanel
## Compteur d'images (option Essais → Compteur d'images).
var _fps_label: Label
var _fps_wait: float = 0.0
## Temps (s) écoulé depuis que la manche n'a plus de lancer et que la ligne est rentrée.
var _spent_for: float = 0.0
var _dash: DashFX
var _near_stand: bool = false
## Panneaux des lieux du village (talents, cabane, défis, atelier, départ).
var _village: VillagePanel
## Lieu du village devant lequel se tient le joueur ({} sinon).
var _near_place: Dictionary = {}
## Après le récapitulatif de fin de run : une fois relevé, le pêcheur rentre au grand ponton.
var _home_after_stand: bool = false
## Cartes : l'étang (le village, manches 1-A et 1-B) et la Rivière (2-A et 2-B), construite à la première descente.
var _pond: PondZone
var _river: RiverZone
## Traversée en cours (null : aucune), et sa légende.
var _voyage_show: VoyageShow
var _voyage_label: Label


func _ready() -> void:
	_pond = zone
	InputSetup.setup()
	GameOptions.load_options()
	fisher.place(zone.fisher_transform)
	fisher.ground_sampler = func(x: float, z: float) -> float: return zone.floor_height(Vector2(x, z))
	bobber.water = zone.water
	bobber.rest_position = zone.bobber_position
	fishing_line.from_node = fisher.rod_tip
	fishing_line.to_node = bobber.line_anchor
	_spawn_fish()
	_build_showcase()
	_setup_camera_presets()
	fisher.footstep.connect(_on_footstep)
	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.fisher = fisher
	_player.zone = zone
	_player.camera = camera
	add_child(_player)
	_dash = DashFX.new()
	_dash.name = "CourseNinja"
	_dash.setup(_player, fisher)
	add_child(_dash)
	_build_ui()
	_setup_fishing()
	_cycle = NightCycle.new()
	_cycle.name = "Nuit"
	add_child(_cycle)
	_watcher = SkyWatcher.new()
	_watcher.name = "Silhouette"
	_watcher.body = WatcherBody.new()
	_watcher.body.name = "Guetteur"
	_watcher.body.zone = zone
	add_child(_watcher.body)
	add_child(_watcher)
	EventBus.upgrade_bought.connect(func(_id: StringName, _level: int, _milestone: bool) -> void: _refresh_gear())
	EventBus.game_loaded.connect(_refresh_gear)
	EventBus.run_started.connect(_refresh_gear)
	_refresh_gear()
	_parse_debug_args()
	_cycle.setup(_cycle_rig(), zone)
	_watcher.setup(_cycle_rig(), camera, _fishing, bobber)
	_fishing.session.watcher = _watcher
	_air = Atmosphere.new()
	_air.name = "Atmosphere"
	add_child(_air)
	_air.setup(_cycle_rig(), _watcher)
	_air.set_zone(zone)
	_beams = WatcherBeams.new()
	_beams.name = "Faisceaux"
	add_child(_beams)
	_beams.setup(_watcher, zone, fisher)
	zone.watch(camera, fisher)
	_menu.show_menu(true)
	print("Pêcheur : %d triangles ; prêt en %d ms" % [fisher.triangle_count, Time.get_ticks_msec()])


## Canne, moulinet, fil, hameçon, appât et chapeau suivent les paliers des améliorations.
func _refresh_gear() -> void:
	var tiers: Dictionary = GearLook.current()
	fisher.set_gear(tiers)
	bobber.set_tackle(int(tiers.get(&"hamecon", 0)), int(tiers.get(&"appat", 0)))
	fishing_line.color = GearLook.line(Palette.get_default(), int(tiers.get(&"ligne", 0)))
	_fishing.refresh_gear()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Interface"
	add_child(layer)
	layer.add_child(_dash.lines)  # tout au fond : l'interface reste lisible
	_dive_ui = DescentUI.new()
	layer.add_child(_dive_ui)  # sous le reste : l'or et la manche restent lisibles pendant la descente
	_menu = MAIN_MENU_SCENE.instantiate() as MainMenu
	_menu.new_game_requested.connect(_start_game.bind(false))
	_menu.continue_requested.connect(_start_game.bind(true))
	layer.add_child(_menu)
	_hud = FishingHUD.new()
	layer.add_child(_hud)
	_econ = EconomyHUD.new()
	_econ.aquapedia_requested.connect(func() -> void:
		if state in [State.EXPLORING, State.FISHING] and not _aquapedia.visible:
			_open_aquapedia())
	_econ.travel_requested.connect(_open_travel)
	layer.add_child(_econ)
	_aquapedia = AquapediaPanel.new()
	_aquapedia.closed.connect(_on_aquapedia_closed)
	layer.add_child(_aquapedia)
	_travel = TravelPanel.new()
	_travel.closed.connect(_on_overlay_closed)
	_travel.chosen.connect(_travel_to)
	layer.add_child(_travel)
	_run_panel = RunPanel.new()
	_run_panel.continue_requested.connect(_after_round_report)
	_run_panel.village_requested.connect(_back_to_village)
	_run_panel.menu_requested.connect(_leave_to_menu)
	layer.add_child(_run_panel)
	_village = VillagePanel.new()
	_village.closed.connect(_on_overlay_closed)
	_village.depart_requested.connect(_depart_run)
	layer.add_child(_village)
	_shop = ShopPanel.new()
	_shop.closed.connect(_on_overlay_closed)
	_shop.next_round_requested.connect(_next_round)
	layer.add_child(_shop)
	_mod = ModMenuPanel.new()
	_mod.closed.connect(_on_overlay_closed)
	_mod.request.connect(_on_mod_request)
	layer.add_child(_mod)
	_hint = CONTROLS_HINT_SCENE.instantiate() as ControlsHint
	layer.add_child(_hint)
	_fps_label = UITheme.on_night(UITheme.make_label("", 18, 0.85))
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_fps_label.position += Vector2(14.0, -34.0)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fps_label)
	_pause = PAUSE_MENU_SCENE.instantiate() as PauseMenu
	_pause.resume_requested.connect(_resume)
	_pause.main_menu_requested.connect(_return_to_menu)
	_pause.abandon_requested.connect(_abandon_run)
	_pause.mod_menu_requested.connect(func() -> void:
		_resume()
		_open_mod())
	layer.add_child(_pause)
	_fade = ColorRect.new()
	_fade.color = Color(Palette.get_default().panel, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	_voyage_label = UITheme.title("", 44)
	_voyage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voyage_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_voyage_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_voyage_label.anchor_top = 0.72
	_voyage_label.add_theme_color_override("font_color", UITheme.ink())
	_voyage_label.modulate.a = 0.0
	_voyage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_voyage_label)


func _process(delta: float) -> void:
	_update_fps(delta)
	fisher.fidgets_enabled = state == State.EXPLORING and not _player.first_person
	zone.stand.watch_target = fisher.global_position if state == State.EXPLORING else Vector3.INF
	match state:
		State.MENU:
			_menu_time += delta
			if not _debug_view:
				camera.global_transform = _menu_camera_transform(_menu_time)
		State.ENTERING:
			_menu_time += delta
			var blend: float = smoothstep(0.0, 1.0, _cam_blend)
			camera.global_transform = _menu_camera_transform(_menu_time).interpolate_with(_player.get_camera_transform(), blend)
		State.EXPLORING:
			_update_prompt()
		State.SITTING:
			_fish_time += delta
			camera.global_transform = _cam_from.interpolate_with(_fishing_camera_transform(_spot, _fish_time, delta),
				smoothstep(0.0, 1.0, _cam_blend))
		State.FISHING:
			_fish_time += delta
			camera.global_transform = _fishing_camera_transform(_spot, _fish_time, delta)
		State.STANDING:
			camera.global_transform = _cam_from.interpolate_with(_player.get_camera_transform(), smoothstep(0.0, 1.0, _cam_blend))
	# Rien ne dépasse derrière un panneau ouvert.
	var covered: bool = state == State.PAUSED or _overlay_open()
	_econ.set_covered(covered)
	_hud.visible = not covered
	_update_fov(delta)
	_cycle.running = not state in [State.MENU, State.PAUSED]
	_watcher.in_game = state != State.MENU
	zone.set_presence(state != State.MENU, state == State.FISHING)
	var at: Vector3 = fisher.global_position
	zone.set_walker(at)
	AudioManager.water_near = 1.0 - clampf(zone.pond_sdf(Vector2(at.x, at.z)) / 22.0, 0.0, 1.0)
	_watch_round(delta)
	_run_debug(delta)
	if _debug_follow != null:
		var seen: Vector3 = _debug_follow.global_position + Vector3(0.0, 0.1 * _debug_reach, 0.0)
		_debug_camera.look_at_from_position(seen + Vector3(0.62, 0.38, 0.69) * _debug_reach, seen)


## Le champ de vision choisi vaut pendant la balade ; menu et pêche gardent le cadrage pour lequel ils sont composés.
func _update_fov(delta: float) -> void:
	var walking: bool = state in [State.ENTERING, State.EXPLORING, State.STANDING, State.PAUSED, State.TRAVELLING]
	var wanted: float = GameOptions.fov if walking else GameOptions.FOV_DEFAULT
	if walking and _player.first_person:
		wanted = minf(wanted + GameOptions.FOV_FIRST_PERSON_EXTRA, 90.0)
	if walking:
		wanted = minf(wanted + 7.0 * _player.sprint + 14.0 * _player.ninja, 100.0)  # le champ s'ouvre avec l'élan
	camera.fov = wanted if state in [State.MENU, State.PAUSED] else lerpf(camera.fov, wanted, 1.0 - exp(-4.0 * delta))


## Bruit de pas selon le sol : planches, sable de la rive ou herbe.
func _on_footstep(run: float, strength: float) -> void:
	var p := Vector2(fisher.global_position.x, fisher.global_position.z)
	var sound: StringName = &"pas_bois" if zone.is_on_dock(p) else &"pas_sable" if zone.pond_sdf(p) < 2.5 or zone.path_distance(p) < 0.9 else &"pas_herbe"
	AudioManager.play(sound, lerpf(-15.0, -9.0, run) + linear_to_db(clampf(strength, 0.3, 1.0)), 0.12)


## Tab ouvre la boutique partout en jeu, avant que l'interface ne l'utilise pour changer de bouton.
func _input(event: InputEvent) -> void:
	if _overlay_open():
		return
	if Cheats.enabled() and state in [State.EXPLORING, State.FISHING] and event.is_action_pressed(&"mod_menu"):
		_open_mod()
		get_viewport().set_input_as_handled()
		return
	if state in [State.EXPLORING, State.FISHING] and event.is_action_pressed(&"collection") and not _aquapedia.visible:
		_open_aquapedia()
		get_viewport().set_input_as_handled()
	elif state == State.EXPLORING and event.is_action_pressed(&"travel"):
		_open_travel()
		get_viewport().set_input_as_handled()
	elif state in [State.EXPLORING, State.FISHING] and event.is_action_pressed(&"end_round") and _can_end_round():
		_end_round()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _overlay_open():
		return
	if state in [State.EXPLORING, State.FISHING] and event.is_action_pressed(&"toggle_hints"):
		_toggle_hints()
		get_viewport().set_input_as_handled()
		return
	match state:
		State.TRAVELLING:
			if _voyage_show != null and (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
				_voyage_show.hurry()
				get_viewport().set_input_as_handled()
		State.ENTERING:
			# Un clic ou une touche passe la mise en scène.
			if (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed() and _transition != null:
				_transition.custom_step(ENTER_DURATION + 1.0)
				get_viewport().set_input_as_handled()
		State.EXPLORING:
			if event.is_action_pressed(&"pause"):
				_pause_game()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed(&"interact") and not _near_place.is_empty():
				fisher.cancel_inspect()
				_visit_place(_near_place)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed(&"interact") and _near_stand:
				fisher.cancel_inspect()
				_visit_stand()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed(&"interact") and _near_spot != null and RunState.active:
				fisher.cancel_inspect()
				_sit(_near_spot)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed(&"inspect"):
				fisher.start_inspect()
				get_viewport().set_input_as_handled()
		State.FISHING:
			if event.is_action_pressed(&"offering"):
				# Manche boss : l'offrande appelle le boss de la zone, qui attend au fond dès le prochain lancer.
				if not _fishing.call_boss() and RunState.is_boss_round(RunState.current_round) and RunState.round_open:
					_fishing.feedback.emit("L'offrande est déjà faite" if RunState.boss_state != &"" else "Rentre d'abord ta ligne",
						&"info", fisher.rod_tip.global_position)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"pause"):
				_stand()
				get_viewport().set_input_as_handled()
		State.PAUSED:
			if event.is_action_pressed(&"pause"):
				_pause.handle_back()
				get_viewport().set_input_as_handled()
		State.MENU:
			if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo \
					and (event as InputEventKey).keycode == KEY_F1:
				_cycle_debug_view()


# --- Menu principal -----------------------------------------------------------

## Vue du menu : de côté, sur le pêcheur et l'étang, avec une lente dérive.
func _menu_camera_transform(t: float) -> Transform3D:
	var xf: Transform3D = zone.fisher_transform
	var fp: Vector3 = xf.origin
	var f: Vector3 = -xf.basis.z
	var right: Vector3 = f.cross(Vector3.UP).normalized()
	var k: float = fisher.figure_scale / 1.4  # cadrage calé sur la silhouette du pêcheur
	var from: Vector3 = fp + (right * (-5.2 + sin(t * 0.11) * 0.5) - f * 1.6 + Vector3(0.0, 2.6 + sin(t * 0.08) * 0.15, 0.0)) * k
	var to: Vector3 = fp + (f * 4.5 + right * 1.6 + Vector3(0.0, 0.9, 0.0)) * k
	return Transform3D(Basis.IDENTITY, from).looking_at(to, Vector3.UP)


## Nouvelle partie (`resume` faux) ou reprise de la sauvegarde.
func _start_game(resume: bool) -> void:
	if state != State.MENU:
		return
	if not resume or not SaveManager.load_game():
		SaveManager.new_game()
	# Pas de run en cours : on arrive au village ; une run sauvegardée en cours reprend là où elle en était.
	EconomyManager.playing = true
	state = State.ENTERING
	_debug_view = false
	_showcase.visible = false
	_menu.hide_menu()
	var land: Vector3 = zone.fisher_transform.basis.z  # le pêcheur regarde l'eau : la terre est derrière lui
	var land_yaw: float = atan2(-land.x, -land.z)
	_player.reset_view(land_yaw, -0.3)
	_player.set_first_person(GameOptions.first_person)
	fisher.set_head_visible(true)
	_cam_blend = 0.0
	bobber.floating = false
	var start_yaw: float = fisher.rotation.y

	_transition = create_tween().set_parallel(true)
	_transition.tween_method(_reel_in, 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_transition.tween_callback(_set_line_visible.bind(false)).set_delay(0.65)
	_transition.tween_property(fisher, "rod_stow", 1.0, 0.5).set_delay(0.55)
	_transition.tween_property(fisher, "pose", 1.0, 0.85).set_delay(0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_method(func(t: float) -> void: fisher.rotation.y = lerp_angle(start_yaw, land_yaw, t),
		0.0, 1.0, 0.7).set_delay(1.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(self, "_cam_blend", 1.0, ENTER_DURATION - 0.2).set_delay(0.2)
	_transition.tween_callback(_begin_exploring).set_delay(ENTER_DURATION)


func _reel_in(t: float) -> void:
	bobber.global_position = zone.bobber_position.lerp(fisher.rod_tip.global_position, t)


func _set_line_visible(on: bool) -> void:
	bobber.visible = on
	fishing_line.visible = on


func _begin_exploring() -> void:
	if state != State.ENTERING:
		return
	state = State.EXPLORING
	_transition = null
	_set_line_visible(false)
	fisher.rod_stow = 1.0
	fisher.pose = 1.0
	_player.set_first_person(_player.first_person)
	_player.active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_hint.show_hint()
	_econ.set_mode("explore")
	SaveManager.enabled = true
	SaveManager.save_game()
	if RunState.current_zone() != zone.map_id:
		_voyage(RunState.current_zone())  # run reprise à la Rivière : on y redescend en barque


# --- Pause et retour au menu ------------------------------------------------

func _pause_game() -> void:
	state = State.PAUSED
	EconomyManager.playing = false  # ni temps de jeu ni durée de la run pendant la pause
	_player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hint.hide_hint()
	_hud.show_prompt("")
	_pause.open()


func _resume() -> void:
	if state != State.PAUSED:
		return
	_pause.close()
	state = State.EXPLORING
	EconomyManager.playing = true
	_player.active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _return_to_menu() -> void:
	if state != State.PAUSED:
		return
	_pause.close()
	_leave_to_menu()


## Retour au menu principal (depuis la pause ou le récapitulatif de fin de run).
func _leave_to_menu() -> void:
	if state == State.FISHING:
		_fishing.stop()
		_hud.clear_fishing()
	Cheats.set_speed(1.0)
	state = State.LEAVING
	SaveManager.save_game()
	SaveManager.enabled = false
	EconomyManager.playing = false
	_econ.set_mode("hidden")
	_fade.color = Color(UITheme.ink() if GameOptions.reduce_flashes else UITheme.paper(), 0.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(_reset_to_menu)
	tw.tween_property(_fade, "color:a", 0.0, 0.5)


func _reset_to_menu() -> void:
	_use_map(&"etang")
	_player.active = false
	fisher.place(zone.fisher_transform)
	fisher.pose = 0.0
	fisher.rod_stow = 0.0
	fisher.set_head_visible(true)
	bobber.rest_position = zone.bobber_position
	bobber.dip = 0.0
	bobber.shake = 0.0
	bobber.floating = true
	_set_line_visible(true)
	_hud.clear_fishing()
	_hud.show_prompt("")
	_menu_time = 0.0
	camera.global_transform = _menu_camera_transform(0.0)
	state = State.MENU
	_menu.show_menu(true)


# --- Spots de pêche -------------------------------------------------------------

func _setup_fishing() -> void:
	_fishing = FishingController.new()
	_fishing.name = "Peche"
	_fishing.fisher = fisher
	_fishing.bobber = bobber
	_fishing.line = fishing_line
	_fishing.zone = zone
	_fishing.input_blocker = func() -> bool: return _econ.wants_mouse() or _overlay_open()
	add_child(_fishing)
	_fishing.side_of = _camera_side
	var dive: DescentSession = _fishing.session
	dive.ui = _dive_ui
	dive.fisher = fisher
	dive.main_camera = camera
	dive.sun = _cycle_rig().sun
	dive.hidden = [bobber, fishing_line]
	_fishing.phase_changed.connect(func(p: int) -> void:
		if p == FishingController.Phase.DESCENT:
			_hint.hide_hint())
	_fishing.power_changed.connect(_hud.set_power)
	_fishing.caught.connect(_hud.show_catch)
	_fishing.combo_changed.connect(_hud.set_combo)
	_fishing.feedback.connect(func(text: String, kind: StringName, world: Vector3) -> void:
		var on_screen: bool = not camera.is_position_behind(world)
		_hud.show_feedback(text, kind, camera.unproject_position(world) if on_screen else Vector2.ZERO, on_screen))


## S'installer au spot : le pêcheur s'y rend, s'assoit et sort sa canne ; la caméra passe en vue de pêche.
func _sit(spot: FishingSpot) -> void:
	zone.water.face_view(spot.facing())
	state = State.SITTING
	_spot = spot
	_near_spot = null
	_player.active = false
	_hint.hide_hint()
	_hud.show_prompt("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	fisher.set_head_visible(true)
	_cam_from = camera.global_transform
	_cam_blend = 0.0
	_fish_time = 0.0
	_fish_look = Vector3.INF
	var f: Vector3 = spot.facing()
	var seat_yaw: float = atan2(-f.x, -f.z)
	var start_pos: Vector3 = fisher.global_position
	var start_yaw: float = fisher.rotation.y
	_fishing.session.prepare.call_deferred(zone)  # construit le dessous de la carte la première fois
	_transition = create_tween().set_parallel(true)
	_transition.tween_method(func(u: float) -> void:
		fisher.global_position = start_pos.lerp(spot.seat.origin, u)
		fisher.rotation.y = lerp_angle(start_yaw, seat_yaw, u),
		0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(fisher, "pose", 0.0, 0.7).set_delay(0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(fisher, "rod_stow", 0.0, 0.5).set_delay(0.8)
	_transition.tween_property(self, "_cam_blend", 1.0, SIT_DURATION - 0.05)
	_transition.tween_callback(_begin_fishing).set_delay(SIT_DURATION)


func _begin_fishing() -> void:
	if state != State.SITTING:
		return
	state = State.FISHING
	_transition = null
	fisher.place(_spot.seat)
	fisher.pose = 0.0
	fisher.rod_stow = 0.0
	_fishing.start(_spot)
	_hud.set_combo(_fishing.combo, _fishing.combo_multiplier())
	_econ.set_mode("fishing")
	GameState.add_stat("sits")
	_hud.show_spot_title(_spot.display_name)
	_show_fishing_hint()


## Se relever : la ligne revient, la canne se range dans le dos, le pêcheur se lève et se retourne.
func _stand() -> void:
	state = State.STANDING
	_fishing.stop()
	_hud.clear_fishing()
	_hint.hide_hint()
	_cam_from = camera.global_transform
	_cam_blend = 0.0
	var spot: FishingSpot = _spot
	var land_yaw: float = spot.land_yaw()
	_player.reset_view(land_yaw, -0.3)
	var reel_from: Vector3 = bobber.global_position
	bobber.floating = false
	var seat_pos: Vector3 = fisher.global_position
	var seat_yaw: float = fisher.rotation.y
	_transition = create_tween().set_parallel(true)
	_transition.tween_method(func(u: float) -> void:
		bobber.global_position = reel_from.lerp(fisher.rod_tip.global_position, u), 0.0, 1.0, 0.35)
	_transition.tween_callback(_set_line_visible.bind(false)).set_delay(0.35)
	_transition.tween_property(fisher, "rod_stow", 1.0, 0.45).set_delay(0.25)
	_transition.tween_property(fisher, "pose", 1.0, 0.7).set_delay(0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_method(func(u: float) -> void:
		var p: Vector3 = seat_pos.lerp(spot.approach, u)
		p.y = lerpf(seat_pos.y, zone.floor_height(Vector2(spot.approach.x, spot.approach.z)), u)
		fisher.global_position = p
		fisher.rotation.y = lerp_angle(seat_yaw, land_yaw, u),
		0.0, 1.0, 0.55).set_delay(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(self, "_cam_blend", 1.0, STAND_DURATION - 0.1).set_delay(0.1)
	_transition.tween_callback(_end_standing).set_delay(STAND_DURATION)


func _show_fishing_hint() -> void:
	var text: String = FISHING_HINT % [InputSetup.key_label(KEY_E), InputSetup.key_label(KEY_H)]
	if RunState.can_call_boss():
		text += BOSS_HINT % InputSetup.key_label(KEY_R)
	_hint.show_custom(text, 14.0)


## Touche H : masque le rappel des touches (le choix est retenu) ou le montre à nouveau.
func _toggle_hints() -> void:
	GameOptions.show_hints = not _hint.visible
	GameOptions.save_options()
	if _hint.visible:
		_hint.hide_hint()
	elif state == State.FISHING:
		_show_fishing_hint()
	else:
		_hint.show_hint()


func _end_standing() -> void:
	if state != State.STANDING:
		return
	state = State.EXPLORING
	_transition = null
	_set_line_visible(false)
	fisher.rod_stow = 1.0
	fisher.pose = 1.0
	_player.set_first_person(_player.first_person)
	_player.active = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_econ.set_mode("explore")
	if _home_after_stand:
		_home_after_stand = false
		_go_home()


## Vue de pêche 3/4 : derrière l'épaule du pêcheur, côté terre, l'eau devant.
func _fishing_camera_transform(spot: FishingSpot, t: float, delta: float) -> Transform3D:
	var fp: Vector3 = spot.seat.origin
	var f: Vector3 = spot.facing()
	var right: Vector3 = f.cross(Vector3.UP).normalized()
	var s: float = _camera_side(spot)
	var from: Vector3 = fp + right * (s * 2.4 + sin(t * 0.1) * 0.12) - f * 4.0 + Vector3(0.0, 2.7 + sin(t * 0.07) * 0.05, 0.0)
	from.y = maxf(from.y, zone.floor_height(Vector2(from.x, from.z)) + 1.6)
	# Le regard vise un peu au-dessus de l'eau : le tiers haut de l'image montre le ciel et ce qui s'y tient.
	var look: Vector3 = fp + f * 7.5 - right * s * 0.3 + Vector3(0.0, SKY_LIFT, 0.0)
	if _fish_look == Vector3.INF:
		_fish_look = look
	_fish_look = _fish_look.lerp(look, 1.0 - exp(-2.0 * delta))
	return Transform3D(Basis.IDENTITY, from).looking_at(_fish_look, Vector3.UP)


## Côté de la caméra (-1 = à gauche du pêcheur) : celui qui reste au-dessus de la terre, de préférence à gauche.
func _camera_side(spot: FishingSpot) -> float:
	if _camera_sides.has(spot):
		return _camera_sides[spot]
	var fp: Vector3 = spot.seat.origin
	var f: Vector3 = spot.facing()
	var right: Vector3 = f.cross(Vector3.UP).normalized()
	var left_p: Vector3 = fp - right * 2.4 - f * 4.0
	var right_p: Vector3 = fp + right * 2.4 - f * 4.0
	var left_sdf: float = zone.pond_sdf(Vector2(left_p.x, left_p.z))
	var right_sdf: float = zone.pond_sdf(Vector2(right_p.x, right_p.z))
	var side: float = -1.0 if left_sdf >= right_sdf - 1.5 else 1.0
	_camera_sides[spot] = side
	return side


# --- Comptoir, boutique et invites ------------------------------------------------

## Invite « E » : un lieu du village, le comptoir s'il est tout proche, sinon le spot de pêche le plus proche.
func _update_prompt() -> void:
	var p: Vector3 = fisher.global_position
	var a: Vector3 = zone.stand.approach
	_near_place = zone.place_near(p)
	_near_stand = _near_place.is_empty() and Vector2(p.x - a.x, p.z - a.z).length() < 1.9
	_near_spot = null if _near_stand or not _near_place.is_empty() else zone.spot_near(p)
	var text: String = ""
	if fisher.is_inspecting() or _overlay_open():
		text = ""
	elif not _near_place.is_empty():
		text = _place_prompt(_near_place)
	elif _near_stand:
		if RunState.shop_open():
			text = "Marchand  ·  %s" % zone.stand.display_name
		elif RunState.active:
			text = "Le marchand ouvre entre deux manches"
		else:
			text = zone.stand.display_name
	elif _near_spot != null:
		if RunState.active:
			text = "Pêcher ici  ·  %s" % _near_spot.display_name
		else:
			text = "On pêche pendant une run  ·  départ au grand ponton"
	_hud.show_prompt(text)


## Invite d'un lieu du village : il s'ouvre entre deux runs ; pendant une run, seul le musée reste ouvert.
func _place_prompt(place: Dictionary) -> String:
	var id: StringName = place["id"]
	var label: String = place["name"]
	if id == &"musee":
		return "%s  ·  Aquapédia" % label
	if RunState.active:
		if id == &"depart":
			return "%s  ·  run en cours, manche %s" % [label, RunState.round_label(maxi(RunState.current_round, 1))]
		return "%s  ·  fermé pendant la run" % label
	if id == &"depart":
		return "%s  ·  partir en run" % label
	return label


## E devant un lieu du village : son panneau s'ouvre (le musée ouvre l'Aquapédia, à toute heure).
func _visit_place(place: Dictionary) -> void:
	var id: StringName = place["id"]
	if id == &"musee":
		_open_aquapedia()
		return
	if RunState.active:
		AudioManager.play(&"clic", -8.0, 0.05, 0.7)
		return
	_hold_player()
	_village.open(id)


## « Partir » au grand ponton : la cloche sonne et la run commence ; on pêche depuis les spots.
func _depart_run() -> void:
	if RunState.active:
		_on_overlay_closed()
		return
	RunState.start_run()
	zone.village.ring_bell()
	AudioManager.play(&"cloche", -4.0, 0.0)
	_econ.set_mode("explore")
	_hud.show_spot_title("Manche %s" % RunState.round_label(RunState.current_round))
	SaveManager.save_game()
	_on_overlay_closed()


## Fin de run, « Retour au village » : le pêcheur se relève s'il pêchait, puis rentre au grand ponton.
func _back_to_village() -> void:
	SaveManager.save_game()
	_econ.set_mode("explore")
	if zone.map_id != &"etang":
		_voyage(&"etang", true)
		return
	if state == State.FISHING:
		_home_after_stand = true
		_stand()
		return
	if state == State.EXPLORING:
		_go_home()


func _go_home() -> void:
	for place: Dictionary in zone.places():
		if place.get("id", &"") == &"depart":
			_travel_to(place)
			return
	_on_overlay_closed()


## Abandon depuis la pause (après confirmation) : la run est perdue, le récapitulatif s'affiche.
func _abandon_run() -> void:
	if state != State.PAUSED or not RunState.active:
		return
	_resume()
	RunState.abandon()
	_hold_player()
	AudioManager.play(&"rate", -2.0, 0.0)
	_run_panel.show_end(RunState.summary(), {})
	SaveManager.save_game()


## Le marchand salue et la boutique des améliorations s'ouvre (en attendant le marchand de manche).
func _visit_stand() -> void:
	zone.stand.greet()
	if RunState.shop_open() and not _overlay_open():
		_hold_player()
		_shop.open()


## Vrai si un panneau couvre le jeu : les touches ne s'adressent qu'à lui.
func _overlay_open() -> bool:
	return _aquapedia.visible or _travel.visible or _run_panel.visible or _mod.visible or _shop.visible or _village.visible


# --- Run : fin de manche, manche suivante, nouvelle run -----------------------------

## La manche se termine d'elle-même une fois le dernier lancer joué et la ligne rentrée (petit délai pour voir la prise).
func _watch_round(delta: float) -> void:
	if RunState.round_spent() and _can_end_round():
		_spent_for += delta
		if _spent_for >= 1.2:
			_end_round()
	else:
		_spent_for = 0.0


## Vrai si la manche peut se terminer maintenant : en balade, ou ligne rentrée, sans panneau ouvert.
func _can_end_round() -> bool:
	if not RunState.active or not RunState.round_open or _overlay_open():
		return false
	return state == State.EXPLORING or (state == State.FISHING and _fishing.is_settled())


func _end_round() -> void:
	_spent_for = 0.0
	var report: Dictionary = RunState.end_round()
	if report.is_empty():
		return
	if state == State.FISHING:
		_fishing.abandon_cast()  # fin forcée en plein lancer : rien ne reste à pêcher derrière le bilan
	_hold_player()
	if bool(report["success"]) and not bool(report["last"]):
		AudioManager.play(&"objectif", -2.0, 0.0)
		_run_panel.show_round(report)
	else:
		AudioManager.play(&"record" if bool(report["success"]) else &"rate", -2.0, 0.0)
		_run_panel.show_end(RunState.summary(), report)
	SaveManager.save_game()


## Bilan refermé : le joueur va à pied jusqu'au marchand (en pêche, il se relève d'abord).
func _after_round_report() -> void:
	SaveManager.save_game()
	if RunState.active and RunState.current_zone() != zone.map_id:
		_voyage(RunState.current_zone())  # fin de la zone : la barque emmène le pêcheur vers la suivante
		return
	if state == State.FISHING:
		_stand()
	else:
		_on_overlay_closed()


## « Lancer la manche » depuis l'étal du marchand.
func _next_round() -> void:
	RunState.open_round()
	SaveManager.save_game()
	_hud.show_spot_title("Manche %s" % RunState.round_label(RunState.current_round))
	_on_overlay_closed()


## Mod menu : une nouvelle run tout de suite, où que l'on soit (la run en cours est remplacée).
func _new_run() -> void:
	RunState.start_run()
	_econ.set_mode("explore")
	SaveManager.save_game()
	_on_overlay_closed()
	if zone.map_id != RunState.current_zone() and state == State.EXPLORING:
		_disembark(RunState.current_zone(), false)


# --- Cartes : l'étang et la Rivière -------------------------------------------------

## Voyage en barque vers la carte `to` : fondu, traversée du passage (VoyageShow), fondu, et le pêcheur débarque
## (au ponton des barques à la Rivière ; au grand ponton à l'étang si `home`, sinon devant le comptoir).
func _voyage(to: StringName, home: bool = false) -> void:
	if _transition != null:
		_transition.kill()
		_transition = null
	state = State.TRAVELLING
	_player.active = false
	_hint.hide_hint()
	_hud.show_prompt("")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_voyage_label.text = "La barque descend vers la Rivière" if to == &"riviere" else "La barque remonte vers l'étang"
	_fade.color = Color(UITheme.paper(), 0.0)  # la nuit sur l'eau : fondu sombre
	AudioManager.play(&"plouf", -12.0, 0.1)
	await _fade_to(1.0, 0.6)
	if _fishing.phase != FishingController.Phase.OFF:
		_fishing.stop()
		_hud.clear_fishing()
	_set_line_visible(false)
	fisher.rod_stow = 1.0
	fisher.pose = 0.0
	_voyage_show = VoyageShow.new()
	_voyage_show.position = Vector3(0.0, -1400.0, 0.0)
	_voyage_show.fisher = fisher
	_voyage_show.back = to != &"riviere"
	add_child(_voyage_show)
	_voyage_show.build()
	_hud.visible = false
	_econ.visible = false
	var label := create_tween()
	label.tween_interval(0.8)
	label.tween_property(_voyage_label, "modulate:a", 0.9, 0.9)
	label.tween_interval(2.6)
	label.tween_property(_voyage_label, "modulate:a", 0.0, 0.9)
	_fade_to(0.0, 1.0)
	await _voyage_show.play()
	label.kill()
	_voyage_label.modulate.a = 0.0
	await _fade_to(1.0, 0.7)
	_voyage_show.queue_free()
	_voyage_show = null
	_hud.visible = true
	_econ.visible = true
	camera.make_current()
	_disembark(to, home)
	_fade_to(0.0, 1.0)


func _fade_to(alpha: float, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, time)
	await tw.finished


## Débarque sur la carte `to` (sans fondu : le voyage le fait, les essais s'en passent).
func _disembark(to: StringName, home: bool) -> void:
	if state == State.FISHING or _fishing.phase != FishingController.Phase.OFF:
		_fishing.stop()
		_hud.clear_fishing()
	_home_after_stand = false
	_set_line_visible(false)
	fisher.rod_stow = 1.0
	fisher.pose = 1.0
	_use_map(to)
	var at: Vector3
	var yaw: float
	if zone is RiverZone:
		at = (zone as RiverZone).arrival["at"]
		yaw = (zone as RiverZone).arrival["yaw"]
	elif home:
		at = zone.fisher_transform.origin
		yaw = fisher.rotation.y
		for p: Dictionary in zone.places():
			if p.get("id", &"") == &"depart":
				at = p["at"]
				yaw = p["yaw"]
	else:
		at = zone.stand.approach
		yaw = atan2(at.x - zone.stand.global_position.x, at.z - zone.stand.global_position.z)
	fisher.global_position = at
	fisher.rotation.y = yaw
	_player.reset_view(yaw, -0.28)
	_player.set_first_person(_player.first_person)
	camera.global_transform = _player.get_camera_transform()
	state = State.EXPLORING
	_player.active = not _overlay_open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _overlay_open() else Input.MOUSE_MODE_CAPTURED
	_econ.set_mode("explore")
	var title: String = zone.arrival_title()
	if title != "":
		_hud.show_spot_title(title)


## Montre la carte `id` et cache l'autre (elle s'arrête : ni lumières, ni sons, ni bêtes).
func _use_map(id: StringName) -> void:
	if zone.map_id == id:
		return
	var next: PondZone = _pond
	if id == &"riviere":
		if _river == null:
			_river = RiverZone.new()
			_river.name = "Riviere"
			add_child(_river)
		next = _river
	for z: PondZone in [zone, next]:
		z.visible = z == next
		z.process_mode = Node.PROCESS_MODE_INHERIT if z == next else Node.PROCESS_MODE_DISABLED
	zone = next
	_player.zone = zone
	_fishing.zone = zone
	bobber.water = zone.water
	_camera_sides.clear()
	_cycle.setup(_cycle_rig(), zone)
	_beams.set_zone(zone)
	_air.set_zone(zone)
	_watcher.body.zone = zone
	zone.watch(camera, fisher)


func _cycle_rig() -> LightingRig:
	return get_tree().get_first_node_in_group(&"eclairage") as LightingRig


## Images par seconde, qualité utilisée et rendu, deux fois par seconde.
func _update_fps(delta: float) -> void:
	_fps_label.visible = GameOptions.show_fps
	if not GameOptions.show_fps:
		return
	_fps_wait -= delta / maxf(Engine.time_scale, 0.01)
	if _fps_wait > 0.0:
		return
	_fps_wait = 0.5
	_fps_label.text = "%d images/s  ·  qualité %s  ·  %s" % [roundi(Engine.get_frames_per_second()),
		GameOptions.QUALITY_NAMES[GameOptions.level()].to_lower(), RenderingServer.get_current_rendering_driver_name()]


# --- Mod menu (option « Mod menu », touche F8) ------------------------------------------

func _open_mod() -> void:
	fisher.cancel_inspect()
	_hold_player()
	_mod.can_catch = state == State.FISHING and _fishing.is_settled()
	_mod.open()


func _on_mod_request(action: StringName, value: Variant) -> void:
	match action:
		&"gear":
			_econ.refresh()
			_refresh_gear()
		&"catch":
			if state == State.FISHING and _fishing.is_settled():
				_fishing.debug_catch()
		&"win_round":
			if RunState.active and RunState.round_open:
				if not GameState.gold.ge(RunState.quota):
					GameState.gold = RunState.quota.copy()
				_end_round()
		&"lose_round":
			if RunState.active and RunState.round_open:
				RunState.casts_left = 0
				GameState.gold = BigNumber.new()
				_end_round()
		&"goto":
			RunState.debug_goto(int(value))
			SaveManager.save_game()
		&"new_run":
			_new_run()


## Voyage rapide : le plan de l'étang, puis un fondu jusqu'au lieu choisi.
func _open_travel() -> void:
	if state != State.EXPLORING or _overlay_open():
		return
	fisher.cancel_inspect()
	_hold_player()
	_travel.open(zone, fisher.global_position, fisher.rotation.y)


func _travel_to(place: Dictionary) -> void:
	if state != State.EXPLORING:
		return
	state = State.TRAVELLING
	_player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_fade.color = Color(UITheme.ink() if GameOptions.reduce_flashes else UITheme.paper(), 0.0)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.2)
	tw.tween_callback(_arrive.bind(place))
	tw.tween_property(_fade, "color:a", 0.0, 0.35)


func _arrive(place: Dictionary) -> void:
	var yaw: float = place["yaw"]
	fisher.global_position = place["at"]
	fisher.rotation.y = yaw
	_player.reset_view(yaw, -0.28)
	camera.global_transform = _player.get_camera_transform()
	state = State.EXPLORING
	_player.active = true


## Un panneau s'ouvre par-dessus le jeu : en balade, le pêcheur s'arrête et la souris se libère.
func _hold_player() -> void:
	_hint.hide_hint()
	if state == State.EXPLORING:
		_player.active = false
		_hud.show_prompt("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_overlay_closed() -> void:
	if state == State.EXPLORING:
		_player.active = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Aquapédia : en balade, le pêcheur s'arrête ; en pêche, la ligne attend (les clics ne lancent pas).
func _open_aquapedia() -> void:
	if _overlay_open():
		return
	_hint.hide_hint()
	if state == State.EXPLORING:
		_player.active = false
		_hud.show_prompt("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if state == State.FISHING and _spot != null:
		_aquapedia.open(_spot.zone)
	else:
		_aquapedia.open(zone.map_id)


func _on_aquapedia_closed() -> void:
	if state == State.EXPLORING:
		_player.active = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Diorama : poissons et vues de débogage ---------------------------------

func _spawn_fish() -> void:
	var bob := Vector3(zone.bobber_position.x, 0.0, zone.bobber_position.z)
	var centers: Array[Vector3] = [bob + Vector3(-5.0, 0.0, -4.0), bob + Vector3(6.0, 0.0, 1.0), bob + Vector3(1.0, 0.0, -8.0)]
	for i in POND_FISH.size():
		var f := FishActor.new()
		f.data = POND_FISH[i]
		f.water = zone.water
		f.swim_center = centers[i]
		f.jump_offset = 2.0 + i * 3.0
		f.start_angle(i * 2.1)
		f.swim_radius = 3.0
		f.jump_height = 1.1
		zone.add_child(f)  # avec l'étang : ils disparaissent quand on descend à la Rivière


## Vitrine de débogage : les 3 poissons alignés au-dessus de l'eau, pour juger les modèles.
func _build_showcase() -> void:
	_showcase = Node3D.new()
	_showcase.visible = false
	add_child(_showcase)
	var base: Vector3 = zone.bobber_position + Vector3(0.0, 1.0, 3.0)
	for i in POND_FISH.size():
		var mi: MeshInstance3D = FishModel.instance(POND_FISH[i], [], 0.4)
		mi.position = base + Vector3((i - 1) * 1.2, 0.0, 0.0)
		mi.rotation.y = -0.35
		_showcase.add_child(mi)


## Vue de pêche 3/4 (future étape 4) et vues de contrôle.
func _setup_camera_presets() -> void:
	var fp: Vector3 = zone.fisher_transform.origin
	var bob: Vector3 = zone.bobber_position
	var target: Vector3 = Vector3(fp.x, 0.0, fp.z).lerp(Vector3(bob.x, 0.0, bob.z), 0.6) + Vector3(2.0, 0.0, -0.8)
	camera.presets["principal"] = [target, 14.0, 33.0, 0.0]
	camera.presets["pecheur"] = [fp + Vector3(0.0, 0.7, 0.0), 4.5, 22.0, 35.0]
	camera.presets["poissons"] = [bob + Vector3(0.0, 1.0, 3.0), 3.5, 10.0, 0.0]
	# Gros plans de contrôle du pêcheur (lacet 0 = caméra côté +Z ; on cale sur la direction de son regard).
	var look: Vector3 = -zone.fisher_transform.basis.z
	var face_yaw: float = rad_to_deg(atan2(look.x, look.z))
	camera.presets["visage"] = [fp + Vector3(0.0, 0.8, 0.0), 1.3, 6.0, face_yaw + 25.0]
	camera.presets["canne"] = [fp + Vector3(0.0, 0.55, 0.0) + look * 0.5, 2.0, 18.0, face_yaw + 95.0]
	camera.presets["debout"] = [fp + Vector3(0.0, 0.95, 0.0), 3.0, 8.0, face_yaw + 35.0]
	camera.presets["dos"] = [fp + Vector3(0.0, 1.0, 0.0), 2.6, 12.0, face_yaw + 150.0]


func _cycle_debug_view() -> void:
	var names: Array[String] = ["menu", "principal", "pecheur", "poissons", "visage", "canne"]
	var current: String = camera.current_preset if _debug_view else "menu"
	var next: String = names[(names.find(current) + 1) % names.size()]
	_set_debug_view(next)


func _set_debug_view(view: String) -> void:
	_debug_view = view != "menu"
	_showcase.visible = view == "poissons"
	if _debug_view:
		camera.use_preset(view)
	else:
		camera.current_preset = "menu"


# --- Débogage automatique (captures, actions simulées) ----------------------

func _parse_debug_args() -> void:
	if not OS.is_debug_build():
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--auto=") or arg.begins_with("--shots="):
			# Les essais automatiques ne touchent jamais la vraie sauvegarde.
			SaveManager.base_dir = "user://debug"
			GameOptions.persist = false
			_cycle.time = 0.0  # même lune d'un essai à l'autre
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://debug"))
		for prefix: String in ["--shots=", "--auto="]:
			if not arg.begins_with(prefix):
				continue
			for item: String in arg.trim_prefix(prefix).split(","):
				var parts: PackedStringArray = item.split(":")
				var entry: Array = [parts[0].to_float(), parts[1] if parts.size() > 1 else "actuel"]
				(_shots if prefix == "--shots=" else _auto).append(entry)


func _run_debug(delta: float) -> void:
	if _debug_look != Vector2.INF:
		_player.yaw = lerp_angle(_player.yaw, _debug_look.x, 0.25)
		_player.pitch = _debug_look.y
	if _shots.is_empty() and _auto.is_empty():
		return
	_time += delta
	if _frames_from >= 0:
		var now: int = Time.get_ticks_usec()
		_frame_log.append((now - _frame_last) / 1000.0)
		if now - _frame_last > 90000 and _frame_log.size() > 1:
			print("Saccade : %.0f ms à %.1f s (%d compilations)" % [(now - _frame_last) / 1000.0, _time,
				int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE))])
		_frame_last = now
	while not _auto.is_empty() and _time >= float(_auto[0][0]):
		var action: String = _auto.pop_front()[1]
		# forcer_<rang> et mutation_<id> : imposent le prochain tirage (débogage).
		if action.begins_with("forcer_"):
			EconomyManager.forced_rarity = StringName(action.trim_prefix("forcer_"))
			continue
		if action.begins_with("menace_"):
			_watcher.forced = clampf(action.trim_prefix("menace_").to_float(), 0.0, 1.0)
			continue
		if action == "menace":
			_watcher.forced = -1.0
			continue
		if action.begins_with("materiel_"):
			for u: UpgradeData in EconomyManager.upgrades:
				GameState.upgrades[u.id] = int(action.trim_prefix("materiel_"))
			_econ.refresh()
			_refresh_gear()
			continue
		# Réglages graphiques un par un, pour isoler un défaut d'affichage :
		# qualite_<0-3>, msaa_<0-3>, echelle_<x>, ssao_<0|1>, ombres_<0|1>.
		if action.begins_with("qualite_"):
			GameOptions.quality = int(action.trim_prefix("qualite_"))
			GameOptions.apply()
			continue
		if action.begins_with("msaa_"):
			get_viewport().msaa_3d = int(action.trim_prefix("msaa_")) as Viewport.MSAA
			continue
		if action.begins_with("echelle_"):
			get_viewport().scaling_3d_scale = action.trim_prefix("echelle_").to_float()
			continue
		if action.begins_with("ssao_"):
			_cycle_rig().world_environment.environment.ssao_enabled = action.ends_with("1")
			continue
		if action.begins_with("ombres_"):
			_cycle_rig().sun.shadow_enabled = action.ends_with("1")
			continue
		if action.begins_with("objet_"):
			RunState.debug_toggle_item(StringName(action.trim_prefix("objet_")))
			continue
		# manche_<n> : saute à la manche n (2 = 1-B, manche boss) ; offrande : appelle le boss.
		if action.begins_with("manche_"):
			RunState.debug_goto(int(action.trim_prefix("manche_")))
			if state == State.EXPLORING and RunState.current_zone() != zone.map_id:
				_disembark(RunState.current_zone(), false)  # 3 et 4 : directement à la Rivière
			continue
		if action == "offrande":
			_fishing.call_boss()
			continue
		if action.begins_with("mutation_"):
			EconomyManager.forced_mutation = StringName(action.trim_prefix("mutation_"))
			continue
		# touche_<lettre> : appuie vraiment sur une touche.
		if action.begins_with("touche_"):
			var tap := InputEventKey.new()
			tap.physical_keycode = OS.find_keycode_from_string(action.trim_prefix("touche_").to_upper())
			tap.pressed = true
			Input.parse_input_event(tap)
			var lift: InputEventKey = tap.duplicate()
			lift.pressed = false
			Input.parse_input_event.call_deferred(lift)
			continue
		# Descente : plonge_<n> (au palier n), dplus, dissue_<0-4> (issue imposée), dremonte.
		if action.begins_with("voyage_"):  # traversée vers une carte : voyage_riviere, voyage_etang
			_voyage(StringName(action.trim_prefix("voyage_")))
			continue
		if action.begins_with("yeux_"):  # yeux imposés : yeux_23s5 (chiffres, j, s, d, a)
			_fishing.session.force_eyes = action.trim_prefix("yeux_")
			continue
		if action.begins_with("plonge_"):
			_fishing.debug_dive(int(action.trim_prefix("plonge_")))
			continue
		if action in ["dplus", "dremonte"] or action.begins_with("dissue_"):
			match action.get_slice("_", 0):
				"dplus": _fishing.session.press()
				"dremonte": _fishing.session.haul()
				"dissue": _fishing.session.force_outcome = int(action.right(1))
			continue
		if action == "rafale":
			_air.debug_gust()
			continue
		# regard_<lacet>_<hauteur> : regard du joueur imposé, en degrés (la souris n'y change rien).
		if action.begins_with("regard_"):
			_debug_look = Vector2(deg_to_rad(action.get_slice("_", 1).to_float()), deg_to_rad(action.get_slice("_", 2).to_float()))
			continue
		# voir_<lieu> : caméra devant un lieu du village (talents, musee, atelier, defis, depart).
		if action.begins_with("voir_"):
			if _debug_camera == null:
				_debug_camera = Camera3D.new()
				_debug_camera.far = camera.far
				add_child(_debug_camera)
			_debug_follow = null
			var spot: Transform3D = zone.village_sites[StringName(action.trim_prefix("voir_"))]
			var back: float = 13.0 if action == "voir_talents" else 7.5
			_debug_camera.look_at_from_position(spot * Vector3(back * 0.35, 2.6, -back), spot * Vector3(0.0, back * 0.25, 0.0))
			_debug_camera.fov = 62.0
			_debug_camera.make_current()
			continue
		# cache_<nœud> : cache ou remontre un nœud du décor (Abords, Folklore, Herbe…) ; cout : affiche ce qui est dessiné.
		if action.begins_with("cache_"):
			var hidden: Node3D = find_child(action.trim_prefix("cache_"), true, false) as Node3D
			if hidden != null:
				hidden.visible = not hidden.visible
			continue
		if action == "cout":
			var port: RID = get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(port, true)   # les temps valent dès le relevé suivant
			print("Coût : %d images/s, scripts %.1f ms, carte graphique %.1f ms, %d appels, %d milliers de triangles" % [
				Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_gpu(port),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
			continue
		# lieu_<id>[_<recul>] : caméra devant un lieu de l'étang (hameau, ferme, cimetiere, pecheurs, verger, moulin, ruines).
		if action.begins_with("lieu_"):
			if _debug_camera == null:
				_debug_camera = Camera3D.new()
				_debug_camera.far = camera.far
				add_child(_debug_camera)
			_debug_follow = null
			var id := StringName(action.get_slice("_", 1))
			var away: float = action.get_slice("_", 2).to_float() if action.count("_") > 1 else 17.0
			var seen: Transform3D = zone.outer_sites[id] if zone.outer_sites.has(id) else zone.hamlet_sites[id]
			var eye: Vector3 = seen * Vector3(away * 0.35, 0.0, -away)
			eye.y = maxf(zone.ground_height(Vector2(eye.x, eye.z)), 0.0) + 1.0 + away * 0.13
			_debug_camera.look_at_from_position(eye, seen * Vector3(0.0, 1.2 + away * 0.03, 2.0))
			_debug_camera.fov = 65.0
			_debug_camera.make_current()
			continue
		if action.begins_with("prises_"):
			# Simule n prises (collection, or) sans animation.
			for i in int(action.trim_prefix("prises_")):
				var f: FishData = EconomyManager.debug_fish(&"etang", _debug_rng)
				EconomyManager.register_catch(f, f.size_min_cm, false, 0, EconomyManager.catch_value(f, f.size_min_cm, false, 1.0))
			continue
		match action:
			"entrer":
				_start_game(false)
			"sanshud":
				_hud.get_parent().visible = false
			"mesure":  # images par seconde, sans synchronisation verticale, jusqu'à « finmesure »
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
				_frames_from = Engine.get_frames_drawn()
				_frames_at = Time.get_ticks_msec()
				_frame_log.clear()
				_frame_last = Time.get_ticks_usec()
			"finmesure":
				var ms: float = float(Time.get_ticks_msec() - _frames_at) / maxf(Engine.get_frames_drawn() - _frames_from, 1.0)
				print("Mesure : %.2f ms par image, %d primitives, %d appels" % [ms,
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
				var worst: PackedFloat32Array = _frame_log.duplicate()
				worst.sort()
				var last: int = worst.size() - 1
				if last > 0:
					print("Régularité : médiane %.1f ms, 95 %% sous %.1f, 99 %% sous %.1f, pire %.1f" % [worst[last / 2],
						worst[int(last * 0.95)], worst[int(last * 0.99)], worst[last]])
				_frames_from = -1
			"plan_rive", "plan_cabane", "plan_comptoir", "plan_camp", "plan_prairie", "plan_eau", "plan_haut", "plan_soleil":
				if _debug_camera == null:
					_debug_camera = Camera3D.new()
					_debug_camera.far = camera.far
					add_child(_debug_camera)
				_debug_follow = null
				var plan: Array = DEBUG_CAMERAS[action]
				_debug_camera.look_at_from_position(plan[0], plan[1])
				_debug_camera.fov = plan[2]
				_debug_camera.make_current()
			"suivre_canards", "suivre_heron", "suivre_grenouille", "suivre_nenuphar", "suivre_oiseau", "suivre_mouettes", "suivre_papillon", "suivre_libellule":
				if _debug_camera == null:
					_debug_camera = Camera3D.new()
					_debug_camera.far = camera.far
					add_child(_debug_camera)
				var animal: String = action.trim_prefix("suivre_")
				_debug_follow = zone.life.debug_target(animal)
				_debug_reach = {"canards": 3.6, "heron": 3.8, "mouettes": 11.0, "oiseau": 2.2}.get(animal, 1.3)
				_debug_camera.fov = 45.0
				_debug_camera.make_current()
			"plan_lune":
				# Depuis la rive opposée au ponton, regard vers la lune par-dessus l'étang.
				if _debug_camera == null:
					_debug_camera = Camera3D.new()
					_debug_camera.far = camera.far
					add_child(_debug_camera)
				_debug_follow = null
				var to_moon: Vector3 = _cycle_rig().sun.global_basis.z
				var flat := Vector3(to_moon.x, 0.0, to_moon.z).normalized()
				var from: Vector3 = Vector3(zone.pond_center.x, 4.0, zone.pond_center.y) - flat * 34.0
				_debug_camera.look_at_from_position(from, from + flat * 40.0 + Vector3(0.0, 9.0, 0.0))
				_debug_camera.fov = 70.0
				_debug_camera.make_current()
			"plan_riviere", "plan_barque", "plan_berge", "plan_lavoir", "plan_moulin", "plan_pont", "plan_exvoto":
				# Rivière : vue d'ensemble depuis l'amont, débarcadère et comptoir, chemin de halage vers l'aval,
				# puis le folklore : lavoir, moulin à la roue inversée, pont rompu et ses ex-voto.
				if not zone is RiverZone:
					continue
				var river := zone as RiverZone
				if _debug_camera == null:
					_debug_camera = Camera3D.new()
					_debug_camera.far = camera.far
					add_child(_debug_camera)
				_debug_follow = null
				var x0: float = RiverZone.SPOT_X[0]
				var n: Vector2 = river.outward(x0)
				var t: Vector2 = river.downstream(x0)
				var dock: Vector2 = river.dock_root()
				match action:
					"plan_riviere":
						_debug_camera.look_at_from_position(Vector3(-75.0, 24.0, river.center_z(-75.0) + 34.0), Vector3(0.0, 0.0, river.center_z(0.0)))
					"plan_barque":
						var eye: Vector2 = dock + n * 9.0 + t * 7.0
						_debug_camera.look_at_from_position(Vector3(eye.x, 3.4, eye.y), Vector3(dock.x - n.x * 3.0, 0.6, dock.y - n.y * 3.0))
					"plan_berge":
						var foot: Vector2 = river.trail_point(-34.0)
						var ahead: Vector2 = river.trail_point(-4.0)
						_debug_camera.look_at_from_position(Vector3(foot.x, river.ground_height(foot) + 1.9, foot.y),
							Vector3(ahead.x, river.ground_height(ahead) + 1.0, ahead.y))
					"plan_lavoir":
						var lt: Transform3D = river.lavoir_xform
						_debug_camera.look_at_from_position(lt * Vector3(6.5, 2.6, 8.0), lt * Vector3(0.0, 0.9, 0.3))
					"plan_moulin":
						var mx: float = RiverZone.MILL_X - 16.0
						var mill: Vector3 = river.mill_xform.origin
						_debug_camera.look_at_from_position(Vector3(mx, 3.0, river.center_z(mx) + 3.0), mill + Vector3(0.0, 2.0, 0.0))
					"plan_pont", "plan_exvoto":
						var sb: Vector2 = river.bridge_ends[0]
						var u: Vector2 = (river.bridge_ends[1] - sb).normalized()
						if action == "plan_pont":
							var from_p: Vector2 = river.trail_point(RiverZone.BRIDGE_X - 16.0)
							var mid: Vector2 = sb.lerp(river.bridge_ends[1], 0.5)
							_debug_camera.look_at_from_position(Vector3(from_p.x, river.ground_height(from_p) + 2.4, from_p.y), Vector3(mid.x, 1.4, mid.y))
						else:
							var eye_v: Vector2 = sb - u * 6.0 + u.orthogonal() * 1.5
							var wall: Vector2 = sb - u * 2.4
							_debug_camera.look_at_from_position(Vector3(eye_v.x, river.ground_height(eye_v) + 1.7, eye_v.y),
								Vector3(wall.x, river.ground_height(wall) + 1.1, wall.y))
				_debug_camera.fov = 62.0
				_debug_camera.make_current()
			"plan_hameau", "plan_ferme", "plan_cimetiere":
				# Vus depuis le chemin qui y mène, à hauteur d'homme un peu relevée.
				if _debug_camera == null:
					_debug_camera = Camera3D.new()
					_debug_camera.far = camera.far
					add_child(_debug_camera)
				_debug_follow = null
				var site: Transform3D = zone.hamlet_sites[StringName(action.trim_prefix("plan_"))]
				_debug_camera.look_at_from_position(site * Vector3(2.0, 3.2, -15.0), site * Vector3(0.0, 1.6, 3.0))
				_debug_camera.fov = 62.0
				_debug_camera.make_current()
			"effrayer":
				zone.life.debug_scare()
			"plan_fin":
				_debug_follow = null
				camera.make_current()
			"continuer":
				_start_game(true)
			"comptoir", "marchand":
				if _run_panel.visible:
					_run_panel.close_panel()  # comme le joueur : le bilan refermé, il va à l'étal
				if state == State.EXPLORING:
					fisher.global_position = zone.stand.approach
					_visit_stand()
			"finmanche":
				_end_round()
			"bilan":  # referme le bilan comme le joueur (bouton Continuer) : en fin de zone, la barque part
				if _run_panel.visible:
					_run_panel.close_panel()
					_after_round_report()
			"suivante":  # referme le bilan ou le marchand, puis lance la manche suivante
				if _run_panel.visible:
					_run_panel.close_panel()
				if _shop.visible:
					_shop.close_panel()
				if RunState.shop_open():
					_next_round()
			"relance":
				RunState.reroll()
			"acheterobjet":
				if not RunState.offers.is_empty():
					RunState.buy_item(RunState.offers[0])
			"nouvellerun":
				if _run_panel.visible:
					_run_panel.close_panel()
					_new_run()
			"partir":
				if state == State.EXPLORING and not RunState.active:
					fisher.global_position = zone.village.place(&"depart")["approach"]
					_depart_run()
			"village":
				if _run_panel.visible:
					_run_panel.close_panel()
					_back_to_village()
			"talents", "cabane", "defis", "atelier", "ponton":
				if _village.visible:
					_village.close_panel()
				elif state == State.EXPLORING:
					var place: Dictionary = zone.village.place(&"depart" if action == "ponton" else StringName(action))
					fisher.global_position = place["approach"]
					_visit_place(place)
			"perles":
				MetaManager.debug_add_pearls(50)
			"or":
				EconomyManager.debug_add_gold(500.0)
			"aquapedia":
				if _aquapedia.visible:
					_aquapedia.close_panel()
				else:
					_open_aquapedia()
			"normal":
				EconomyManager.forced_rarity = &""
				EconomyManager.forced_mutation = &""
			"acheter":
				EconomyManager.buy(&"canne")
			"sauver":
				SaveManager.save_game()
			"avancer":
				Input.action_press(&"move_forward")
			"gauche":
				Input.action_press(&"move_left")
			"stop":
				Input.action_release(&"move_forward")
				Input.action_release(&"move_left")
				Input.action_release(&"run")
			"courir":
				Input.action_press(&"run")
			"marcher":
				Input.action_release(&"run")
			"profil":
				_player.debug_side_view = 1
			"face":
				_player.debug_side_view = 2
			"cameranormale":
				_player.debug_side_view = 0
			"inspecter":
				fisher.start_inspect()
			"geste0", "geste1", "geste2", "geste3", "geste4", "geste5":
				fisher.play_fidget(int(action.right(1)))
			"brandir", "epaules", "hourra":
				fisher.react(StringName(action))
			"vue":
				_player.set_first_person(not _player.first_person)
			"pause":
				_pause_game()
			"champ45", "champ65", "champ80":
				GameOptions.fov = action.right(2).to_float()
			"sansflash":
				GameOptions.reduce_flashes = true
			"clic", "declic":
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = action == "clic"
				click.position = get_viewport().get_visible_rect().size * 0.5
				Input.parse_input_event(click)
			"aide":
				var key := InputEventKey.new()
				key.physical_keycode = KEY_H
				key.pressed = true
				Input.parse_input_event(key)
			"reprendre":
				_resume()
			"options":
				if _menu.visible:
					_menu._open_options()
				elif _pause.visible:
					_pause._open_options()
			"voyager":
				_open_travel()
			"essais":
				_open_mod()
			"abandon":
				_pause_game()
				_abandon_run()
			"echap":
				var esc := InputEventKey.new()
				esc.physical_keycode = KEY_ESCAPE
				esc.keycode = KEY_ESCAPE
				esc.pressed = true
				Input.parse_input_event(esc)
			"menu":
				_return_to_menu()
			"pecher1", "pecher2", "pecher3":
				if state == State.EXPLORING:
					if not RunState.active:  # essais : la run part d'elle-même
						_depart_run()
					var spot: FishingSpot = zone.spots[int(action.right(1)) - 1]
					fisher.global_position = spot.approach
					_sit(spot)
			"attraper":
				_fishing.debug_catch()
			"bot":
				_fishing.debug_bot = true
			"lever":
				if state == State.FISHING:
					_stand()
			"debout":  # pose debout, canne rangée, sans quitter le menu (gros plans)
				fishing_line.visible = false
				bobber.visible = false
				fisher.pose = 1.0
				fisher.rod_stow = 1.0
	if not _shots.is_empty() and _time >= float(_shots[0][0]):
		var shot: Array = _shots.pop_front()
		_take_shot(String(shot[1]), float(shot[0]))


func _take_shot(view: String, at: float) -> void:
	if view != "actuel":
		_set_debug_view(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var dir: String = ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = "%s/%05.1fs_%s.png" % [dir, at, view]
	get_viewport().get_texture().get_image().save_png(path)
	print("Capture : ", path)
	if _shots.is_empty():
		get_tree().quit()
