class_name FishingController
extends Node
## Boucle de pêche à un spot : PRÊT → JAUGE → LANCER → ATTENTE → FRÉMISSEMENT → TOUCHE → COMBAT → PRISE.
## Commandes : maintenir clic gauche ou Espace pour charger le lancer, relâcher pour lancer ;
## cliquer quand le bouchon plonge pour ferrer ; maintenir pour tendre la ligne pendant le combat.

signal phase_changed(phase: int)
signal power_changed(power: float)
## Texte court à afficher près d'un point du monde (Parfait !, Raté…). `kind` : good, perfect, bad, info.
signal feedback(text: String, kind: StringName, world_pos: Vector3)
signal bite_window(open: bool)
signal fight_changed(tension: float, zone_center: float, zone_width: float, progress: float, danger: float)
signal caught(info: Dictionary)
signal combo_changed(count: int, multiplier: float)
## Annonce d'un coup de force pendant le combat (« Il file ! »), affichée dans le titre de la jauge.
signal fight_cue(text: String)
## Combat du boss : phase en cours (1 à 3), 0 à la fin du combat.
signal boss_phase(phase: int)

enum Phase { OFF, READY, CHARGING, CASTING, WAITING, TREMBLE, BITE, FIGHT, REVEAL, REELING }

const IDLE_AFTER: float = 10.0            ## ligne rentrée depuis ce temps (s) : le joueur ne pêche plus
const CHARGE_PERIOD: float = 1.4          ## aller-retour complet de la jauge de lancer (s)
const LUCKY_BONUS: float = 0.10
const WAIT_MIN: float = 2.0
const WAIT_MAX: float = 6.0
const FIRST_WAIT: float = 2.0
const TREMBLE_TIME: float = 0.25          ## signal avant la plongée
const TREMBLE_GRACE: float = 0.1          ## un clic dans la fin du frémissement compte comme instantané
const HOOK_WINDOW: float = 0.8
const PERFECT_HOOK: float = 0.35
const GREEN_WIDTH: float = 0.30
## Textes des coups de force, selon l'annonce du FightModel.
const CUES := {
	&"rush": "Il file ! Lâche le moulinet", &"dive": "Il plonge ! Donne du fil",
	&"shake": "Coups de tête !", &"sulk": "Il se terre : tends la ligne", &"leap": "Il va sauter !",
	&"phase2": "Elle se débat ! Coups de tête", &"phase3": "Elle plonge vers le fond !",
}
## Boss : la présentation dure environ 5 s avec le saut (cahier des charges).
const BOSS_HOLD: float = 4.3
const BOSS_WAIT: float = 4.0
## Le bouchon dérive à cette part de la vitesse du courant (il traîne un peu la ligne).
const DRIFT_RATE: float = 0.6
const COMBO_STEP: float = 0.05
const COMBO_MAX: float = 2.0
const TROPHY_MAX: float = 0.55             ## longueur maximale du poisson tenu à la main (mètres)
const TROPHY_HOLD: float = 1.0
const DANGLE: float = 0.75                ## longueur du fil sous le scion quand le bouchon pend

var fisher: Fisher
var bobber: Bobber
var line: FishingLine
var zone: PondZone
var species: Array[FishData] = []
## Débogage : joue tout seul (lancer parfait, ferrage, tension), pour les captures automatiques.
var debug_bot: bool = false
## Renvoie vrai quand la souris est occupée par l'interface (boutique) : les clics ne pêchent pas.
var input_blocker: Callable = Callable()

var phase: Phase = Phase.OFF
var combo: int = 0

var _spot: FishingSpot
var _rng := RandomNumberGenerator.new()
var _held: bool = false
var _t: float = 0.0
var _time: float = 0.0
var _power: float = 0.0
var _lucky: bool = false
var _cast_from: Vector3
var _cast_to: Vector3
var _flight: float = 0.6
var _arc: float = 2.0
var _wait: float = 3.0
var _nibbles: Array[float] = []
var _fish: FishData
var _first: bool = true
var _shadow: MeshInstance3D
var _shadow_from: Vector3
var _perfect: bool = false
## Combat en cours : tension, zone verte, progression, façon de se battre de l'espèce.
var _model: FightModel
var _reel_from: Vector3
var _reveal: MeshInstance3D
var _reveal_from: Vector3
var _reveal_info: Dictionary = {}
var _reveal_hold: float = 0.8
var _announced: bool = false
## Poisson tenu à bout de bras après la présentation, puis glissé dans la bourriche.
var _trophy: MeshInstance3D
var _creel: CreelBasket
var _leaving: bool = false
var _trophy_t: float = 0.0
var _trophy_scale: float = 1.0
var _click_timer: float = 0.0
var _meshes: Dictionary = {}
## Mise en scène de la prise en cours (rangs Rare et au-delà, ou mutation).
var _show: CatchShow
var _skip: bool = false
var _leaping: bool = false
## Boss : vrai quand le lancer en jeu est le sien ; offrande qui flotte devant le spot ; mise en scène ; bougies.
var _boss: bool = false
var _offering: Node3D
var _stage: BossStage
var _candles: BossOrnament
var _boss_phase: int = 0


func _ready() -> void:
	_rng.randomize()
	_creel = CreelBasket.new()
	_creel.name = "Bourriche"
	add_child(_creel)
	EventBus.round_started.connect(_on_round_started)
	EventBus.item_triggered.connect(func(_id: StringName, text: String) -> void:
		if phase != Phase.OFF:
			feedback.emit(text, &"info", bobber.global_position + Vector3(0.0, 0.6, 0.0)))


# --- Entrée et sortie d'un spot ----------------------------------------------

func start(spot: FishingSpot) -> void:
	_spot = spot
	_first = RunState.first_catch_pending()  # la première prise de la run ne peut pas échouer
	_held = Input.is_action_pressed(&"fish_action")  # un bouton déjà enfoncé n'enclenche rien
	bobber.floating = false
	bobber.dip = 0.0
	bobber.shake = 0.0
	bobber.visible = true
	line.visible = true
	_creel.place_at(spot.seat)
	_set_phase(Phase.READY)


## Nouvelle manche (ou nouvelle run) : le combo repart de zéro, la première prise de la run est garantie.
func _on_round_started(_round: int) -> void:
	_reset_combo()
	if phase != Phase.OFF:
		_first = RunState.first_catch_pending()


func stop() -> void:
	_clear_offering()
	_end_boss_stage()
	_clear_shadow()
	_clear_reveal()
	_clear_trophy()
	_creel.put_away()
	fisher.reel_speed = 0.0
	bite_window.emit(false)
	fisher.rod_swing = 0.0
	fisher.rod_bend = 0.0
	line.tension = 0.0
	bobber.dip = 0.0
	bobber.shake = 0.0
	_set_phase(Phase.OFF)


## Fin de manche forcée (mod menu, essais) pendant un lancer : le poisson en jeu est perdu,
## la ligne revient sous le scion et la jauge disparaît.
func abandon_cast() -> void:
	if is_settled():
		return
	_end_boss_stage()
	_clear_shadow()
	_clear_reveal()
	fisher.reel_speed = 0.0
	bite_window.emit(false)
	fisher.rod_swing = 0.0
	fisher.rod_bend = 0.0
	line.tension = 0.0
	bobber.dip = 0.0
	bobber.shake = 0.0
	fight_changed.emit(0.0, 0.5, _green_width(), 0.0, 0.0)
	power_changed.emit(-1.0)
	_set_phase(Phase.READY)


## Manche boss : pose l'offrande depuis le spot (ligne rentrée). Le boss mordra au prochain lancer.
func call_boss() -> bool:
	if not phase in [Phase.READY, Phase.CHARGING] or _spot == null or not RunState.call_boss():
		return false
	_spawn_offering()
	var called: FishData = RunState.boss_fish()
	var wake: String = called.boss_wake if called != null and called.boss_wake != "" else "L'offrande dérive…"
	feedback.emit(wake, &"perfect", _offering.global_position + Vector3(0.0, 0.6, 0.0))
	AudioManager.play(&"glas", -4.0, 0.0)
	fisher.express(&"surprise", 0.8)
	return true


## Une amélioration a changé : la bourriche se redessine.
func refresh_gear() -> void:
	_creel.refresh()


## Angle de la caméra autour du pêcheur (radians) et resserrement du champ (degrés) voulus par la mise en scène.
func camera_orbit() -> float:
	return _show.orbit if is_instance_valid(_show) else 0.0


func camera_zoom() -> float:
	return _show.zoom if is_instance_valid(_show) else 0.0


func is_busy() -> bool:
	return phase in [Phase.CASTING, Phase.FIGHT, Phase.REVEAL]


func combo_multiplier() -> float:
	var cap: float = COMBO_MAX + MetaManager.talent(&"combo_max")  # talent Série dorée : jusqu'à ×2,5
	return minf(cap, 1.0 + maxf(COMBO_STEP, RunState.effect(&"combo_step")) * combo)


# --- Boucle -----------------------------------------------------------------

func _process(delta: float) -> void:
	if phase == Phase.OFF:
		return
	_time += delta
	_t += delta
	_update_trophy(delta)
	_process_offering(delta)
	fisher.reel_speed = 1.6 if phase == Phase.REELING else 0.0
	var pressed: bool = Input.is_action_pressed(&"fish_action")
	var blocked: bool = input_blocker.is_valid() and input_blocker.call() and not _held
	if debug_bot:
		pressed = _bot_pressed()
	if blocked:
		pressed = false  # un panneau ouvert (bilan, marchand…) : ni le joueur ni le pêcheur automatique ne pêchent
	var just_pressed: bool = pressed and not _held
	var just_released: bool = not pressed and _held
	_held = pressed

	match phase:
		Phase.READY:
			_dangle()
			fisher.rod_swing = move_toward(fisher.rod_swing, 0.0, delta * 2.0)
			if just_pressed:
				if RunState.can_cast():
					_set_phase(Phase.CHARGING)
				elif RunState.shop_open():
					feedback.emit("Le marchand t'attend à l'étal", &"info", fisher.rod_tip.global_position)
				elif not RunState.active:
					feedback.emit("On ne pêche qu'en run : départ au grand ponton", &"info", fisher.rod_tip.global_position)
				else:
					feedback.emit("Plus de lancers", &"info", fisher.rod_tip.global_position)
		Phase.CHARGING:
			_dangle()
			var x: float = fmod(_t / (CHARGE_PERIOD * 0.5), 2.0)
			_power = x if x <= 1.0 else 2.0 - x
			power_changed.emit(_power)
			fisher.rod_swing = -0.6 * smoothstep(0.0, 0.35, _t)
			if just_released:
				_cast()
		Phase.CASTING:
			_update_cast()
		Phase.WAITING:
			_update_wait(just_pressed)
		Phase.TREMBLE:
			bobber.shake = 0.018
			_update_shadow(1.0)
			if just_pressed:
				if TREMBLE_TIME - _t <= TREMBLE_GRACE:
					_hook(0.0)
				else:
					_miss("Trop tôt !")
				return
			if _t >= TREMBLE_TIME:
				_plunge()
		Phase.BITE:
			bobber.dip = lerpf(bobber.dip, -0.2, 1.0 - exp(-18.0 * delta))
			_update_shadow(1.0)
			if just_pressed:
				_hook(_t)
			elif _t > _hook_window() and not _first and not _boss:
				_miss("Raté… il a filé")
		Phase.FIGHT:
			_update_fight(delta, pressed)
		Phase.REVEAL:
			_update_reveal(delta, just_pressed)
		Phase.REELING:
			_update_reel()


## Vrai si le joueur ne pêche pas : pas installé, ou ligne rentrée depuis un moment (son moulinet auto prend le relais).
func is_idle() -> bool:
	return phase == Phase.OFF or (phase == Phase.READY and _t > IDLE_AFTER)


## Vrai quand aucun lancer n'est en jeu : ligne rentrée (la prise peut encore être brandie).
func is_settled() -> bool:
	return phase in [Phase.OFF, Phase.READY, Phase.CHARGING]


func _set_phase(p: Phase) -> void:
	phase = p
	_t = 0.0
	# L'antenne du bouchon s'affole au frémissement et quand ça mord.
	bobber.alert = 1.0 if p == Phase.BITE else 0.55 if p == Phase.TREMBLE else 0.0
	_leaping = false
	phase_changed.emit(p)


## Bouchon suspendu sous le scion, qui se balance doucement.
func _dangle() -> void:
	bobber.floating = false
	var tip: Vector3 = fisher.rod_tip.global_position
	var sway := Vector3(sin(_time * 1.7) * 0.06, 0.0, cos(_time * 1.3) * 0.04)
	bobber.global_position = bobber.global_position.lerp(tip + Vector3(0.0, -DANGLE, 0.0) + sway, 0.35)
	bobber.rotation = Vector3.ZERO
	line.sag = 0.04
	line.tension = 0.0


# --- Lancer -----------------------------------------------------------------

func _cast() -> void:
	if not RunState.use_cast():
		power_changed.emit(-1.0)
		_set_phase(Phase.READY)
		return
	_lucky = _power >= EconomyManager.perfect_cast_threshold()  # 90 à 100 % (plus tôt avec Poignet souple)
	var f: Vector3 = _spot.facing()
	var side: Vector3 = f.cross(Vector3.UP).normalized()
	var dist: float = lerpf(_spot.cast_min, _spot.cast_max, _power)
	var lateral: float = _rng.randf_range(-1.0, 1.0)
	var origin: Vector3 = _spot.seat.origin
	var target: Vector3 = origin + f * dist + side * lateral
	# Toujours dans l'eau, assez loin de la rive.
	while dist > 2.5 and zone.pond_sdf(Vector2(target.x, target.z)) > -1.2:
		dist -= 0.5
		target = origin + f * dist + side * lateral
	_cast_to = Vector3(target.x, 0.0, target.z)
	_cast_from = bobber.global_position
	_flight = 0.45 + 0.35 * _power
	_arc = 1.2 + dist * 0.16
	line.sag = 0.15
	var tw := create_tween()
	tw.tween_property(fisher, "rod_swing", 0.45, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(fisher, "rod_swing", 0.0, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	AudioManager.play(&"lancer")
	power_changed.emit(-1.0)
	if _lucky:
		feedback.emit("Lancer parfait !  +10 % de chance", &"perfect", fisher.rod_tip.global_position)
	_set_phase(Phase.CASTING)


func _update_cast() -> void:
	var u: float = clampf(_t / _flight, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - u, 1.6)
	var target: Vector3 = Vector3(_cast_to.x, zone.water.height_at(_cast_to), _cast_to.z)
	bobber.global_position = _cast_from.lerp(target, e) + Vector3(0.0, _arc * 4.0 * e * (1.0 - e), 0.0)
	bobber.rotation.x = -u * 1.2
	line.sag = lerpf(0.15, 1.0, u)
	if u >= 1.0:
		Ripple.spawn(get_parent(), target + Vector3(0.0, 0.02, 0.0), 1.0)
		Splash.spawn(get_parent(), target, 0.5)
		AudioManager.play(&"plouf", -2.0)
		bobber.rest_position = _cast_to
		bobber.floating = true
		bobber.dip = -0.08
		_begin_wait()


func _begin_wait() -> void:
	_fish = _choose_fish()
	_boss = _fish.boss
	_wait = FIRST_WAIT if _first else maxf(EconomyManager.MIN_WAIT,
		_rng.randf_range(WAIT_MIN, WAIT_MAX) * EconomyManager.wait_factor())
	if _boss:
		_wait = BOSS_WAIT
	_nibbles.clear()
	if _wait > 2.6:
		for k in _rng.randi_range(1, 3):
			_nibbles.append(_rng.randf_range(0.7, _wait - 1.3))
		_nibbles.sort()
	# Ombre du poisson : arrive d'un côté et rejoint le bouchon.
	var a: float = _rng.randf() * TAU
	_shadow_from = _cast_to + Vector3(cos(a), 0.0, sin(a)) * 3.2
	_shadow = MeshInstance3D.new()
	_shadow.mesh = _fish_mesh(_fish)
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.visible = false
	get_parent().add_child(_shadow)
	if _boss:
		_candles = BossOrnament.attach_for(_shadow, _fish, _fish_scale(_fish, _boss_cm()))
		_sink_offering()
	_set_phase(Phase.WAITING)


func _update_wait(just_pressed: bool) -> void:
	bobber.dip = lerpf(bobber.dip, 0.0, 0.08)
	_drift(get_process_delta_time())
	if not _nibbles.is_empty() and _t >= _nibbles[0]:
		_nibbles.pop_front()
		bobber.dip = -0.06
		Ripple.spawn(get_parent(), bobber.global_position + Vector3(0.0, 0.02, 0.0), 0.45, 0.7)
		AudioManager.play(&"touche", -4.0, 0.12)
	_update_shadow(clampf((_t - (_wait - 1.8)) / 1.8, 0.0, 1.0))
	if just_pressed:
		feedback.emit("Trop tôt…", &"info", bobber.global_position)
		_clear_shadow()
		_reel_back()
		return
	if _t >= _wait:
		AudioManager.play(&"tic")
		_set_phase(Phase.TREMBLE)


## Rivière : le bouchon descend le courant pendant l'attente, sans quitter l'eau ni filer trop loin.
func _drift(delta: float) -> void:
	var flow: Vector2 = zone.current_at(Vector2(_cast_to.x, _cast_to.z))
	if flow == Vector2.ZERO:
		return
	var next: Vector3 = _cast_to + Vector3(flow.x, 0.0, flow.y) * delta * DRIFT_RATE
	var seat: Vector3 = _spot.seat.origin
	if zone.pond_sdf(Vector2(next.x, next.z)) > -1.0 or Vector2(next.x - seat.x, next.z - seat.z).length() > _spot.cast_max + 3.0:
		return
	_shadow_from += next - _cast_to
	_cast_to = next
	bobber.rest_position = _cast_to


## Force du courant au spot (0 à l'étang).
func _current_strength() -> float:
	if _spot == null or zone.current_at(Vector2(_cast_to.x, _cast_to.z)) == Vector2.ZERO:
		return 0.0
	return maxf(RunState.current_strength(), 1.0)


## Ombre du poisson sous l'eau : `approach` de 0 (au loin, invisible) à 1 (sous le bouchon).
func _update_shadow(approach: float) -> void:
	if _shadow == null:
		return
	_shadow.visible = approach > 0.0
	var target: Vector3 = Vector3(_cast_to.x, -0.45, _cast_to.z)
	var from: Vector3 = Vector3(_shadow_from.x, -0.7, _shadow_from.z)
	var e: float = smoothstep(0.0, 1.0, approach)
	var p: Vector3 = from.lerp(target, e)
	var dir: Vector3 = (target - from).normalized()
	var s: float = _fish_scale(_fish, (_fish.size_min_cm + _fish.size_max_cm) * 0.5)
	_shadow.global_transform = Transform3D(
		Basis(Vector3.UP, atan2(-dir.z, dir.x) + sin(_time * 6.0) * 0.12).scaled(Vector3.ONE * s), p)


func _plunge() -> void:
	bobber.shake = 0.0
	bobber.dip = -0.05
	Ripple.spawn(get_parent(), bobber.global_position + Vector3(0.0, 0.02, 0.0), 0.9, 0.9)
	Splash.spawn(get_parent(), bobber.global_position, 0.25)
	AudioManager.play(&"bloup")
	bite_window.emit(true)
	fisher.express(&"surprise", 0.6)
	if _first:
		feedback.emit("Clique pour ferrer !", &"info", bobber.global_position)
	_set_phase(Phase.BITE)


# --- Ferrage et combat ------------------------------------------------------------

func _hook(reaction: float) -> void:
	bite_window.emit(false)
	_perfect = reaction <= PERFECT_HOOK * (1.0 + EconomyManager.hook_bonus())
	if _perfect:
		feedback.emit("Parfait !  +10 % de valeur" if _boss else "Parfait !  +25 % de valeur", &"perfect", bobber.global_position)
		AudioManager.play(&"parfait")
	else:
		feedback.emit("Ferré !", &"good", bobber.global_position)
	AudioManager.play(&"ferrage")
	fisher.rod_swing = -0.35
	fisher.express(&"effort", 0.4)
	create_tween().tween_property(fisher, "rod_swing", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Splash.spawn(get_parent(), bobber.global_position, 0.6)
	if _boss:
		_model = FightModel.for_boss(_green_width(), EconomyManager.reel_bonus(), _rng.randi())
		_stage = BossStage.spawn(get_parent(), zone.water)
		_boss_phase = 1
		boss_phase.emit(1)
		fight_cue.emit(_fish.boss_cue(FishData.BOSS_CUE_START, "Le boss file vers le large !"))
	else:
		_model = FightModel.for_fish(_fish, _first, _green_width(), EconomyManager.reel_bonus(), _rng.randi())
	_model.current = 0.0 if _model.tutorial else _current_strength()
	_set_phase(Phase.FIGHT)


func _update_fight(delta: float, pressed: bool) -> void:
	var m: FightModel = _model
	m.step(delta, pressed)
	var jerk: float = m.jerk
	if m.jolt > 0.0:
		Splash.spawn(get_parent(), bobber.global_position, m.jolt)
		AudioManager.play(&"eclabousse", -6.0, 0.15)
	if m.cue != &"":
		fight_cue.emit(_cue_text(m.cue))
		AudioManager.play(&"tic", -4.0)
	if _boss:
		_update_boss_fight(m)

	# Moulinet : petits clics tant qu'on maintient.
	fisher.express(&"effort", 0.25)
	if pressed:
		fisher.reel_speed = 2.4
		_click_timer -= delta
		if _click_timer <= 0.0:
			_click_timer = 0.07
			AudioManager.play(&"clic", -3.0, 0.1)

	# Le bouchon est entraîné vers le pêcheur au fil de la progression, avec des embardées ;
	# une course l'emmène vers le large.
	var f: Vector3 = _spot.facing()
	var side: Vector3 = f.cross(Vector3.UP).normalized()
	var near: Vector3 = _spot.seat.origin + f * 2.6
	var base: Vector3 = _cast_to.lerp(Vector3(near.x, 0.0, near.z), smoothstep(0.0, 1.0, m.progress))
	base += side * sin(_t * 2.1) * 0.9 * (1.0 - m.progress * 0.6) * (0.4 + jerk)
	base += f * m.run * 1.6
	var drift: Vector2 = zone.current_at(Vector2(_cast_to.x, _cast_to.z))
	if drift != Vector2.ZERO:
		var down := Vector3(drift.x, 0.0, drift.y).normalized()
		base += down * m.current * 1.3 * (1.0 - m.progress * 0.5)  # le courant emporte la ligne
		if _boss and m.boss_phase == 3 and _fish.boss_finale == &"remonte":
			base -= down * m.run * 3.2 + f * m.run * 1.2  # le Passeur remonte le courant au lieu de plonger
	bobber.rest_position = bobber.rest_position.lerp(base, 1.0 - exp(-4.0 * delta))
	bobber.dip = lerpf(bobber.dip, -0.09 - m.tension * 0.07, 1.0 - exp(-8.0 * delta))
	bobber.shake = 0.004 + m.tension * 0.008 + m.warning * 0.02
	if _shadow != null:
		var sp: Vector3 = Vector3(bobber.rest_position.x, -0.35, bobber.rest_position.z)
		if _boss and _fish.boss_finale == &"remonte":
			sp.y = -0.25  # le Passeur reste près de la surface : sa lanterne affleure
		elif _boss:
			sp.y -= 0.1 + (0.45 * m.run if m.boss_phase == 3 else 0.0)  # elle sonde, puis plonge vers le fond
		var heading: float = atan2(-(base - sp).z, (base - sp).x) + PI + sin(_time * 9.0) * 0.35
		var s: float = _fish_scale(_fish, (_fish.size_min_cm + _fish.size_max_cm) * 0.5)
		var tilt := Basis.IDENTITY
		if m.leap >= 0.0:
			# Saut hors de l'eau : le poisson jaillit en arc, se cambre, et retombe en éclaboussant.
			sp.y += sin(m.leap * PI) * (0.6 + _fish.length * 0.6)
			tilt = Basis(Vector3.BACK, lerpf(0.9, -0.9, m.leap))
			if not _leaping:
				_leaping = true
				Splash.spawn(get_parent(), bobber.global_position, 1.0)
				AudioManager.play(&"eclabousse")
		elif _leaping:
			_leaping = false
			Splash.spawn(get_parent(), sp, 0.9)
			Ripple.spawn(get_parent(), Vector3(sp.x, 0.02, sp.z), 1.1)
			AudioManager.play(&"plouf", -2.0)
		_shadow.global_transform = Transform3D(Basis(Vector3.UP, heading) * tilt.scaled(Vector3.ONE * s), sp)
	fisher.rod_bend = 0.25 + m.tension * 0.9
	line.tension = m.tension
	line.sag = 1.0
	fight_changed.emit(m.tension, m.zone_center, m.zone_width, m.progress, m.danger())

	if m.outcome == FightModel.Outcome.LANDED:
		_land()
	elif m.outcome == FightModel.Outcome.BROKE:
		_lose("La ligne a cassé !", &"casse")
	elif m.outcome == FightModel.Outcome.ESCAPED:
		_lose("Il s'est décroché…", &"rate")


func _lose(text: String, sound: StringName) -> void:
	if _boss:
		text = _fish.boss_cue(FishData.BOSS_CUE_LOST, "Le boss retourne au fond…")
		_end_boss()
	feedback.emit(text, &"bad", bobber.global_position)
	RunState.on_catch_failed()  # Gant de cuir : lancer rendu (message via EventBus.item_triggered)
	AudioManager.play(sound)
	fisher.react(&"epaules")
	_reset_combo()
	_clear_shadow()
	_end_fight_visuals()
	_reel_back()


func _miss(text: String) -> void:
	bite_window.emit(false)
	feedback.emit(text, &"bad", bobber.global_position)
	RunState.on_catch_failed()
	AudioManager.play(&"rate")
	fisher.react(&"epaules")
	_reset_combo()
	bobber.shake = 0.0
	if _shadow != null:
		var sh: MeshInstance3D = _shadow
		_shadow = null
		var away: Vector3 = sh.global_position + (sh.global_position - _shadow_from).normalized() * -3.0
		var tw := sh.create_tween()
		tw.tween_property(sh, "global_position", Vector3(away.x, -0.9, away.z), 0.8)
		tw.tween_callback(sh.queue_free)
	_reel_back()


func _end_fight_visuals() -> void:
	fight_changed.emit(0.0, 0.5, _green_width(), 0.0, 0.0)
	create_tween().tween_property(fisher, "rod_bend", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	line.tension = 0.0
	bobber.shake = 0.0


func _reset_combo() -> void:
	if combo > 0:
		combo = 0
		combo_changed.emit(combo, combo_multiplier())


## Ligne ramenée sans poisson : le bouchon revient sous le scion.
func _reel_back() -> void:
	bobber.floating = false
	bobber.dip = 0.0
	_reel_from = bobber.global_position
	_set_phase(Phase.REELING)


func _update_reel() -> void:
	var u: float = clampf(_t / 0.6, 0.0, 1.0)
	var e: float = smoothstep(0.0, 1.0, u)
	var tip: Vector3 = fisher.rod_tip.global_position + Vector3(0.0, -DANGLE, 0.0)
	bobber.global_position = _reel_from.lerp(tip, e) + Vector3(0.0, sin(u * PI) * 0.8, 0.0)
	line.sag = lerpf(1.0, 0.04, e)
	if u >= 1.0:
		_set_phase(Phase.READY)


# --- Prise ------------------------------------------------------------------

func _land() -> void:
	_end_fight_visuals()
	_clear_trophy()
	_clear_shadow()
	combo += 1
	combo_changed.emit(combo, combo_multiplier())
	var u: float = pow(_rng.randf(), EconomyManager.SIZE_BIAS)
	# La toute première prise (tutoriel) n'a jamais de mutation ; le boss non plus.
	var muts: Array[StringName] = []
	if not _first and not _boss:
		muts = EconomyManager.roll_mutations(_rng)
	var cm: float = lerpf(_fish.size_min_cm, _fish.size_max_cm, u)
	if &"geant" in muts:
		cm *= Mutations.GIANT_SIZE
	var kg: float = _fish.weight_factor * pow(cm / 100.0, 3.0)
	var previous: float = GameState.records.get(_fish.id, 0.0)
	var first_of_species: bool = previous <= 0.0
	var record: bool = not first_of_species and cm > previous
	var value: BigNumber = EconomyManager.boss_value(_fish, cm, _perfect) if _boss \
		else EconomyManager.catch_value(_fish, cm, _perfect, combo_multiplier(), muts)
	# Hameçon double : la prise compte deux fois (pas le boss, qui vaut déjà la moitié du quota).
	if not _boss and RunState.roll_double(_rng):
		value = value.times(2.0)
		feedback.emit("Hameçon double : ×2 !", &"info", bobber.global_position + Vector3(0.0, 0.6, 0.0))
	var rank_before: int = EconomyManager.collection_rank(_fish)
	EconomyManager.register_catch(_fish, cm, _perfect, combo, value, muts)
	var rank_after: int = EconomyManager.collection_rank(_fish)
	_reveal_info = {
		"fish": _fish, "length_cm": cm, "weight_kg": kg, "record": record, "first": first_of_species,
		"perfect": _perfect, "lucky": _lucky, "combo": combo, "combo_multiplier": combo_multiplier(),
		"value": value, "mutations": muts,
		"rank_up": rank_after if rank_after > rank_before else 0, "boss": _boss,
	}
	if _boss:
		_reveal_info["stored"] = false  # trop grande pour la bourriche : elle retourne à l'eau, sa valeur reste
	_first = false
	# Le poisson jaillit de l'eau là où se trouve le bouchon.
	_reveal_from = Vector3(bobber.global_position.x, -0.2, bobber.global_position.z)
	_reveal = MeshInstance3D.new()
	_reveal.mesh = _fish_mesh(_fish, muts)
	_reveal.material_override = Mutations.material(muts)
	get_parent().add_child(_reveal)
	_reveal.global_position = _reveal_from
	var rare: bool = Rarities.rank(_fish.rarity) >= Rarities.rank(&"rare")
	_reveal_hold = float(REVEAL_HOLD.get(_fish.rarity, 0.8)) + (0.6 if not muts.is_empty() else 0.0)
	var boss_catch: bool = _boss
	if boss_catch:
		_reveal_hold = BOSS_HOLD
		_end_boss()
		# Ses bougies, soufflées pendant la plongée, se rallument une à une pendant la présentation.
		_candles = BossOrnament.attach_for(_reveal, _fish, _fish_scale(_fish, cm))
		_candles.set_lit(0)
	if rare or not muts.is_empty():
		# Halo doux de la couleur du rang (ou de la mutation) autour du poisson présenté.
		var halo := OmniLight3D.new()
		halo.light_color = Mutations.color(muts[0]) if not muts.is_empty() else Rarities.color(_fish.rarity)
		halo.light_energy = 0.45 + 0.2 * float(Rarities.rank(_fish.rarity) - 2)
		if GameOptions.reduce_flashes:
			halo.light_energy *= 0.35
		halo.omni_range = 1.6
		halo.shadow_enabled = false
		halo.position = Vector3(0.0, 0.0, 0.6)
		_reveal.add_child(halo)
		_end_show()
		_show = CatchShow.spawn(get_parent(), Rarities.rank(_fish.rarity), halo.light_color, _reveal_from)
		if boss_catch:
			# Lueur de ses bougies, sans dorer sa peau grise.
			halo.light_color = Palette.get_default().folk_flame
			halo.light_energy *= 0.6
			halo.omni_range = 3.0
	_skip = false
	Splash.spawn(get_parent(), bobber.global_position, 1.0 if rare else 0.7)
	Ripple.spawn(get_parent(), bobber.global_position + Vector3(0.0, 0.02, 0.0), 1.4)
	AudioManager.play(&"eclabousse")
	bobber.floating = false
	_reel_from = bobber.global_position
	_announced = false
	_leaving = false
	_set_phase(Phase.REVEAL)


func _update_reveal(_delta: float, just_pressed: bool) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var info: Dictionary = _reveal_info
	var scale_f: float = _fish_scale(_fish, info["length_cm"])
	var length_m: float = float(info["length_cm"]) / 100.0
	var present: Vector3 = cam.global_position - cam.global_basis.z * (0.75 + length_m * 1.5) \
		- cam.global_basis.y * 0.04 + cam.global_basis.x * 0.05
	# Quand la caméra tourne, le poisson monte pour laisser voir le visage du pêcheur.
	present += cam.global_basis.y * (0.1 + length_m * 0.32) * smoothstep(0.0, 0.8, absf(camera_orbit()))
	var face := Basis(cam.global_basis.x, cam.global_basis.y, cam.global_basis.z)
	const JUMP: float = 0.75
	const LEAVE: float = 0.35
	const SKIP_AFTER: float = 0.4  # les derniers clics du combat ne passent pas la mise en scène
	if just_pressed and _t > SKIP_AFTER and not _skip:
		_skip = true
		_end_show()
	if is_instance_valid(_show):
		_show.drive(_t, JUMP, JUMP + _reveal_hold, _reveal.global_position, _delta)
	if _candles != null and is_instance_valid(_candles) and info.get("boss", false):
		var relit: int = clampi(int((_t - JUMP) / (_reveal_hold * 0.6) * (BossOrnament.COUNT + 1)), 0, BossOrnament.COUNT)
		if relit > _candles.lit:
			AudioManager.play(&"clic", -10.0, 0.05, 0.6)
		_candles.set_lit(maxi(relit, _candles.lit))
	# Le bouchon revient sous le scion pendant le saut.
	var tip: Vector3 = fisher.rod_tip.global_position + Vector3(0.0, -DANGLE, 0.0)
	var ub: float = smoothstep(0.0, 1.0, clampf(_t / 0.5, 0.0, 1.0))
	bobber.global_position = _reel_from.lerp(tip, ub)
	line.sag = lerpf(1.0, 0.04, ub)

	if _t < JUMP:
		# Saut avec salto, puis présentation face à la caméra.
		var u: float = _t / JUMP
		var e: float = 1.0 - pow(1.0 - u, 2.0)
		var pos: Vector3 = _reveal_from.lerp(present, e) + Vector3(0.0, sin(u * PI) * (0.5 + length_m * 0.5), 0.0)
		var spin := Basis(Vector3.BACK, TAU * smoothstep(0.0, 0.85, u))
		_reveal.global_transform = Transform3D(face * spin, pos).scaled_local(Vector3.ONE * scale_f)
		if u >= 0.9 and not _announced:
			_announced = true
			caught.emit(info)
			var rank: int = Rarities.rank(_fish.rarity)
			fisher.express(&"joie", _reveal_hold + 0.5)
			if rank >= Rarities.rank(&"rare") or info["record"]:
				fisher.react(&"hourra")
			AudioManager.play(&"prise_legendaire" if rank >= Rarities.rank(&"legendaire") else &"prise_epique"
				if rank >= Rarities.rank(&"epique") else &"prise_rare" if rank >= Rarities.rank(&"rare") else &"prise")
			if info["record"]:
				AudioManager.play(&"record", -3.0, 0.0)
		return
	var hold_end: float = JUMP + _reveal_hold
	if _skip and _t < hold_end:
		_t = hold_end  # un clic passe la présentation
	if _t < hold_end:
		var wob := Basis(Vector3.UP, sin(_time * 2.4) * 0.25) * Basis(Vector3.BACK, sin(_time * 3.1) * 0.08)
		_reveal.global_transform = Transform3D(face * wob, present + Vector3(0.0, sin(_time * 2.0) * 0.03, 0.0)) \
			.scaled_local(Vector3.ONE * scale_f)
		return
	_end_show()
	var v: float = clampf((_t - hold_end) / (LEAVE if info.get("stored", true) else 1.1 if info.get("boss", false) else 0.65), 0.0, 1.0)
	if info.get("stored", true):
		# Le poisson file dans la main du pêcheur, qui le brandit pendant qu'on peut déjà relancer.
		if not _leaving:
			_leaving = true
			fisher.react(&"brandir")
		var hand: Transform3D = fisher.trophy_transform()
		var held: float = minf(scale_f, TROPHY_MAX / maxf(_fish.length, 0.01))
		_reveal.global_transform = Transform3D(face.slerp(hand.basis, v), present.lerp(hand.origin, v * v)) \
			.scaled_local(Vector3.ONE * lerpf(scale_f, held, v))
		if v >= 1.0:
			_trophy = _reveal
			_trophy_scale = held
			_trophy_t = 0.0
			_reveal = null
	else:
		# Bourriche pleine : le poisson est relâché et replonge dans l'étang.
		var water_at: Vector3 = Vector3(_reveal_from.x, 0.0, _reveal_from.z).lerp(Vector3(fisher.global_position.x, 0.0, fisher.global_position.z), 0.3)
		var pos3: Vector3 = present.lerp(water_at, v) + Vector3(0.0, sin(v * PI) * 0.6, 0.0)
		var dive := Basis(Vector3.BACK, -PI * 0.5 * v)
		_reveal.global_transform = Transform3D(face * dive, pos3).scaled_local(Vector3.ONE * scale_f)
		if not _leaving:
			_leaving = true
			if info.get("boss", false):
				fisher.react(&"hourra")
				feedback.emit(_fish.boss_cue(FishData.BOSS_CUE_FAREWELL, "Il retourne au fond"),
					&"perfect", water_at + Vector3(0.0, 0.8, 0.0))
			else:
				fisher.react(&"epaules")
		if v >= 1.0:
			Splash.spawn(get_parent(), water_at, 0.5)
			Ripple.spawn(get_parent(), water_at + Vector3(0.0, 0.02, 0.0), 0.9)
			AudioManager.play(&"plouf", -4.0)
	if v >= 1.0:
		_clear_reveal()
		_set_phase(Phase.READY)


func _update_trophy(delta: float) -> void:
	if _trophy == null:
		return
	_trophy_t += delta
	var hand: Transform3D = fisher.trophy_transform()
	var u: float = smoothstep(TROPHY_HOLD, TROPHY_HOLD + 0.3, _trophy_t)
	# Puis il glisse dans la bourriche, posée à côté du pêcheur.
	var bag: Vector3 = _creel.mouth()
	var wiggle := Basis(Vector3.UP, sin(_trophy_t * 26.0) * 0.14 * (1.0 - u))
	_trophy.global_transform = Transform3D(hand.basis * wiggle, hand.origin.lerp(bag, u)) \
		.scaled_local(Vector3.ONE * _trophy_scale * (1.0 - u * 0.9))
	if u >= 1.0:
		_clear_trophy()


func _clear_trophy() -> void:
	if _trophy != null:
		_trophy.queue_free()
		_trophy = null
		_creel.receive()


# --- Outils -------------------------------------------------------------------

func _hook_window() -> float:
	return HOOK_WINDOW * (1.0 + EconomyManager.hook_bonus())


func _green_width() -> float:
	return minf(GREEN_WIDTH * (1.0 + EconomyManager.line_bonus()), 0.8)


## Rang tiré selon la table des raretés (Chance, pitié), puis espèce selon les affinités du spot.
## La toute première prise est un gardon.
func _choose_fish() -> FishData:
	if RunState.boss_called() and RunState.boss_fish() != null:
		return RunState.boss_fish()
	if _first and EconomyManager.species.has(&"gardon"):
		return EconomyManager.species[&"gardon"]
	return EconomyManager.draw_fish(_spot.zone, _spot.weights, _lucky, _rng)


func _fish_mesh(f: FishData, muts: Array = []) -> ArrayMesh:
	var key: String = "%s|%s" % [f.id, ",".join(muts.filter(func(m: Variant) -> bool: return m != &"geant"))]
	if not _meshes.has(key):
		_meshes[key] = FishMeshBuilder.build(Mutations.looks(f, muts), hash(f.id))
	return _meshes[key]


## Durée de présentation selon la rareté (cahier des charges, mise en scène complète à l'étape 7).
const REVEAL_HOLD := {
	&"commun": 0.8, &"peu_commun": 0.8, &"rare": 1.5, &"epique": 2.0, &"legendaire": 3.0,
	&"mythique": 4.0,
}


## Échelle du modèle pour une longueur réelle donnée.
func _fish_scale(f: FishData, cm: float) -> float:
	return (cm / 100.0) / maxf(f.length, 0.01)


func _clear_shadow() -> void:
	if _shadow != null:
		_shadow.queue_free()
		_shadow = null


# --- Boss --------------------------------------------------------------------------

## Texte d'une annonce du combat : les boss ont leurs propres phrases (FishData.boss_cues).
func _cue_text(cue: StringName) -> String:
	if _boss and _fish != null:
		match cue:
			&"phase2":
				return _fish.boss_cue(FishData.BOSS_CUE_PHASE2, CUES[cue])
			&"phase3":
				return _fish.boss_cue(FishData.BOSS_CUE_PHASE3, CUES[cue])
			&"dive":
				if _fish.boss_finale == &"remonte":
					return "Il remonte le courant ! Donne du fil"
	return CUES.get(cue, "")


## Taille moyenne du boss, pour son ombre avant la prise.
func _boss_cm() -> float:
	return (_fish.size_min_cm + _fish.size_max_cm) * 0.5


## Combat du boss : phase (annonce, glas), mise en scène, bougies qui s'éteignent en phase 3.
func _update_boss_fight(m: FightModel) -> void:
	if m.boss_phase != _boss_phase:
		_boss_phase = m.boss_phase
		boss_phase.emit(_boss_phase)
		AudioManager.play(&"glas", -3.0, 0.0, 0.85 if _boss_phase == 3 else 1.0)
		fisher.express(&"effort", 0.8)
	if is_instance_valid(_stage):
		_stage.drive(_boss_phase, bobber.global_position)
	if _candles != null and is_instance_valid(_candles):
		var lit: int = BossStage.candles_lit(_boss_phase, m.progress)
		if lit < _candles.lit:
			AudioManager.play(&"chuchotement", -8.0, 0.1)
		_candles.set_lit(lit)


## Fin du combat du boss (pris ou perdu) : il ne revient pas de la manche, la scène revient au calme.
func _end_boss() -> void:
	_boss = false
	_candles = null
	_boss_phase = 0
	boss_phase.emit(0)
	RunState.boss_over()
	_end_boss_stage()


func _end_boss_stage() -> void:
	if is_instance_valid(_stage):
		_stage.release()
	_stage = null


## Offrande : un petit radeau d'écorce avec une bougie, posé sur l'eau devant le spot.
func _spawn_offering() -> void:
	_clear_offering()
	var pal: Palette = Palette.get_default()
	var b := LowPolyMesh.new()
	LowPolyShapes.beveled_box(b, Transform3D.IDENTITY, Vector3(0.34, 0.05, 0.24), 0.02, pal.folk_wood)
	LowPolyShapes.limb(b, Vector3(0.0, 0.02, 0.0), Vector3(0.0, 0.16, 0.0), 0.025, 0.022, 6, pal.folk_wax)
	LowPolyShapes.beveled_box(b, Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.1, 0.035, 0.05)),
		Vector3(0.06, 0.01, 0.08), 0.004, pal.fisher_brass)
	LowPolyShapes.blob(b, Vector3(-0.09, 0.04, -0.04), Vector3(0.04, 0.025, 0.03), 0, pal.folk_bone)
	_offering = LowPolyShapes.make_instance(get_parent(), b.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
	_offering.name = "Offrande"
	_offering.scale = Vector3.ONE * 1.5
	var flame := OmniLight3D.new()
	flame.light_color = pal.folk_flame
	flame.light_energy = 1.2
	flame.omni_range = 2.6
	flame.light_specular = 0.0
	flame.position = Vector3(0.0, 0.22, 0.0)
	_offering.add_child(flame)
	LightHalo.attach(flame, 0.35, 0.5)
	var f: Vector3 = _spot.facing()
	var at: Vector3 = _spot.seat.origin + f * 3.4
	_offering.global_position = Vector3(at.x, zone.water.height_at(at), at.z)
	_offering.set_meta(&"drift", f)
	Ripple.spawn(get_parent(), _offering.global_position + Vector3(0.0, 0.02, 0.0), 0.8)
	AudioManager.play(&"plouf", -8.0)


## L'offrande dérive vers le large ; quand le boss arrive, elle est aspirée sous l'eau.
func _process_offering(delta: float) -> void:
	if _offering == null:
		return
	var p: Vector3 = _offering.global_position
	if not _offering.has_meta(&"sinking"):
		var f: Vector3 = _offering.get_meta(&"drift")
		var target: Vector3 = _spot.seat.origin + f * 5.5 if _spot != null else p
		p = p.lerp(Vector3(target.x, p.y, target.z), 1.0 - exp(-0.25 * delta))
		p.y = zone.water.height_at(p) + 0.01
		_offering.rotation.y += delta * 0.15
	else:
		p.y -= delta * 0.5
		_offering.rotation.z += delta * 0.8
		if p.y < -0.6:
			_clear_offering()
			return
	_offering.global_position = p


func _sink_offering() -> void:
	if _offering != null:
		_offering.set_meta(&"sinking", true)
		Ripple.spawn(get_parent(), _offering.global_position + Vector3(0.0, 0.02, 0.0), 1.2)
		AudioManager.play(&"bloup", -3.0, 0.0, 0.7)


func _clear_offering() -> void:
	if _offering != null:
		_offering.queue_free()
		_offering = null


func _end_show() -> void:
	if is_instance_valid(_show):
		_show.release()


func _clear_reveal() -> void:
	_end_show()
	if _reveal != null:
		_reveal.queue_free()
		_reveal = null


## Débogage : sort tout de suite un poisson (rang imposé par « forcer_<rang> »), sans jouer le combat.
func debug_catch() -> void:
	_first = false
	_fish = _choose_fish()
	bobber.global_position = _spot.seat.origin + _spot.facing() * 4.5
	bobber.global_position.y = 0.0
	_land()


## Débogage : en plein combat du boss, saute au début de la phase `n` (1 à 3, 4 = presque sortie).
func debug_boss_phase(n: int) -> void:
	if phase == Phase.FIGHT and _model != null and _model.boss:
		# 4 : presque sortie (pour voir la présentation).
		_model.progress = maxf(_model.progress, 0.985 if n >= 4 else (clampi(n, 1, 3) - 1) / 3.0 + 0.01)


## Joueur automatique (débogage uniquement).
func _bot_pressed() -> bool:
	match phase:
		Phase.READY:
			if _t > 0.3 and RunState.can_call_boss():
				call_boss()
			return _t > 0.6 and RunState.can_cast()
		Phase.CHARGING:
			return _power < 0.93 or _t < 0.3
		Phase.BITE:
			return _t > 0.18
		Phase.FIGHT:
			return _model != null and _model.tension < _model.zone_center
	return false
