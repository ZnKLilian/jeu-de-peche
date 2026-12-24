class_name FishingController
extends Node
## Boucle de pêche à un spot : PRÊT → JAUGE → LANCER → DESCENTE → PRÊT. Maintenir clic gauche ou Espace pour charger
## le lancer, relâcher pour lancer ; dès que la ligne touche l'eau, DescentSession prend la main (descendre ou remonter).
## Ici : le lancer, ce que le matériel change aux chances, le choix du poisson, le compte de la prise et de la casse.

signal phase_changed(phase: int)
signal power_changed(power: float)
## Texte court à afficher près d'un point du monde (Lancer parfait !, Plus de lancers…). `kind` : good, perfect, bad, info.
signal feedback(text: String, kind: StringName, world_pos: Vector3)
signal caught(info: Dictionary)
## La ligne a cassé pendant la descente.
signal broke
signal combo_changed(count: int, multiplier: float)

enum Phase { OFF, READY, CHARGING, CASTING, DESCENT, REELING }

const IDLE_AFTER: float = 10.0            ## ligne rentrée depuis ce temps (s) : le joueur ne pêche plus
const CHARGE_PERIOD: float = 1.4          ## aller-retour complet de la jauge de lancer (s)
const COMBO_STEP: float = 0.05
const COMBO_MAX: float = 2.0
const DANGLE: float = 0.75                ## longueur du fil sous le scion quand le bouchon pend

var fisher: Fisher
var bobber: Bobber
var line: FishingLine
var zone: PondZone
var session: DescentSession
## Côté de la caméra de pêche pour un spot (-1 : à gauche du pêcheur) ; la remontée se filme du même côté.
var side_of: Callable
## Débogage : joue tout seul (lancer parfait, descente, remontée), pour les captures automatiques.
var debug_bot: bool = false:
	set(on):
		debug_bot = on
		session.debug_bot = on
## Renvoie vrai quand la souris est occupée par l'interface : les clics ne pêchent pas.
var input_blocker: Callable = Callable()

var phase: Phase = Phase.OFF
var combo: int = 0

var _spot: FishingSpot
var _rng := RandomNumberGenerator.new()
var _held: bool = false
var _t: float = 0.0
var _time: float = 0.0
var _power: float = 0.0
var _perfect: bool = false
var _cast_from: Vector3
var _cast_to: Vector3
var _flight: float = 0.6
var _arc: float = 2.0
var _reel_from: Vector3
var _creel: CreelBasket
var _offering: Node3D
## Mise en scène du boss qu'on remonte : lampes qui faiblissent, faisceaux, eau qui rougit.
var _stage: BossStage
## Adieu du boss, dit une fois revenu sur la berge.
var _farewell: String = ""


func _init() -> void:
	session = DescentSession.new()
	session.name = "Descente"


func _ready() -> void:
	_rng.randomize()
	add_child(session)
	session.blocked = func() -> bool: return input_blocker.is_valid() and input_blocker.call()
	session.draw_catch = _draw_catch
	session.caught.connect(_on_caught)
	session.broke.connect(_on_broke)
	session.ended.connect(_on_descent_ended)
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
	_held = Input.is_action_pressed(&"fish_action")  # un bouton déjà enfoncé n'enclenche rien
	bobber.floating = false
	bobber.dip = 0.0
	bobber.shake = 0.0
	bobber.visible = true
	line.visible = true
	_creel.place_at(spot.seat)
	_set_phase(Phase.READY)


## Nouvelle manche (ou nouvelle run) : la série de prises repart de zéro.
func _on_round_started(_round: int) -> void:
	_reset_combo()


func stop() -> void:
	session.abort()
	_clear_offering()
	_end_stage()
	_creel.put_away()
	_rest_rod()
	_set_phase(Phase.OFF)


## Fin de manche forcée (mod menu, essais) pendant un lancer : la descente s'arrête, la ligne revient sous le scion.
func abandon_cast() -> void:
	if is_settled():
		return
	session.abort()
	_end_stage()
	_rest_rod()
	power_changed.emit(-1.0)
	_set_phase(Phase.READY)


func _rest_rod() -> void:
	fisher.reel_speed = 0.0
	fisher.rod_swing = 0.0
	fisher.rod_bend = 0.0
	line.tension = 0.0
	bobber.dip = 0.0
	bobber.shake = 0.0


## Manche boss : pose l'offrande depuis le spot (ligne rentrée). Le boss attendra au fond dès le prochain lancer.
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


func combo_multiplier() -> float:
	var cap: float = COMBO_MAX + MetaManager.talent(&"combo_max")  # talent Série dorée : jusqu'à ×2,5
	return minf(cap, 1.0 + maxf(COMBO_STEP, RunState.effect(&"combo_step")) * combo)


## Vrai si le joueur ne pêche pas : pas installé, ou ligne rentrée depuis un moment.
func is_idle() -> bool:
	return phase == Phase.OFF or (phase == Phase.READY and _t > IDLE_AFTER)


## Vrai quand aucun lancer n'est en jeu : ligne rentrée.
func is_settled() -> bool:
	return phase in [Phase.OFF, Phase.READY, Phase.CHARGING]


# --- Boucle -----------------------------------------------------------------

func _process(delta: float) -> void:
	if phase == Phase.OFF:
		return
	_time += delta
	_t += delta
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
		Phase.REELING:
			_update_reel()


func _set_phase(p: Phase) -> void:
	phase = p
	_t = 0.0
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
	_perfect = _power >= EconomyManager.perfect_cast_threshold()  # 90 à 100 % (plus tôt avec Poignet souple)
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
	if _perfect:
		AudioManager.play(&"parfait")  # annoncé sous l'eau, avec la profondeur de départ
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
		_dive()


## Ligne ramenée : le bouchon revient sous le scion.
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


# --- Descente -----------------------------------------------------------------

## La ligne touche l'eau : on passe dessous.
func _dive() -> void:
	var boss: FishData = RunState.boss_fish() if RunState.boss_called() else null
	var mods: DescentRules.Mods = EconomyManager.descent_mods()
	if boss != null:
		mods.risk = DescentRules.BOSS_RISK
		_sink_offering()
	if RunState.first_catch_pending():
		mods.safe = DescentRules.SAFE_LEVEL  # le tout premier lancer de la run ne casse pas près de la surface
	_set_phase(Phase.DESCENT)
	session.begin(_spot.seat, side_of.call(_spot) if side_of.is_valid() else 1.0,
		EconomyManager.perfect_depth() if _perfect else 0, mods, EconomyManager.luck(), boss)


## Le poisson que la profondeur a accroché : rang selon la chance, espèce selon la zone. Rien n'est encore compté.
## `boss` : le boss qui a mordu, ou null.
func _draw_catch(level: int, luck: float, boss: FishData) -> Dictionary:
	var fish: FishData = boss
	var muts: Array[StringName] = []
	var rank: int = DescentRules.rank(luck, _rng)
	if boss == null:
		fish = EconomyManager.draw_fish(_spot.zone, level, rank, _spot.weights, _rng)
		muts = EconomyManager.roll_mutations(luck, _rng)
	else:
		_stage = BossStage.spawn(get_parent(), zone.water)
		_stage.drive(3, _spot.seat.origin + _spot.facing() * 7.0)
	var cm: float = lerpf(fish.size_min_cm, fish.size_max_cm, pow(_rng.randf(), EconomyManager.SIZE_BIAS))
	if &"geant" in muts:
		cm *= Mutations.GIANT_SIZE
	return {"fish": fish, "mutations": muts, "length_cm": cm, "weight_kg": fish.weight_factor * pow(cm / 100.0, 3.0),
		"perfect": _perfect, "boss": boss != null, "rarity": fish.rarity if boss != null else EconomyManager.catch_rarity(fish, rank)}


## Le poisson est présenté : la prise compte, sa valeur est versée et sa fiche s'affiche.
func _on_caught(info: Dictionary) -> void:
	var fish: FishData = info["fish"]
	var cm: float = info["length_cm"]
	var muts: Array[StringName] = info["mutations"]
	combo += 1
	combo_changed.emit(combo, combo_multiplier())
	var previous: float = GameState.records.get(fish.id, 0.0)
	var value: BigNumber = EconomyManager.boss_value(fish, cm) if info["boss"] \
		else EconomyManager.catch_value(fish, cm, _perfect, combo_multiplier(), muts, info["rarity"])
	# Hameçon double : la prise compte deux fois (pas le boss, qui vaut déjà la moitié du quota).
	info["doubled"] = not info["boss"] and RunState.roll_double(_rng)
	if info["doubled"]:
		value = value.times(2.0)
	value = value.times(float(info.get("gold_eyes", 1.0)))  # yeux dorés de la remontée
	var rank_before: int = EconomyManager.collection_rank(fish)
	EconomyManager.register_catch(fish, cm, _perfect, combo, value, muts, info["rarity"])
	var rank_after: int = EconomyManager.collection_rank(fish)
	info["value"] = value
	info["first"] = previous <= 0.0
	info["record"] = previous > 0.0 and cm > previous
	info["combo"] = combo
	info["combo_multiplier"] = combo_multiplier()
	info["rank_up"] = rank_after if rank_after > rank_before else 0
	if info["boss"]:
		RunState.boss_over()
		_farewell = fish.boss_cue(FishData.BOSS_CUE_FAREWELL, "Il retourne au fond")
	else:
		_creel.receive()
	fisher.express(&"joie", 2.5)
	if info["record"]:
		AudioManager.play(&"record", -3.0, 0.0)
	caught.emit(info)


func _on_broke(_level: int) -> void:
	if RunState.boss_called():
		RunState.boss_over()  # il ne revient pas de la manche
	RunState.on_catch_failed()  # Gant de cuir : lancer rendu (message via EventBus.item_triggered)
	fisher.react(&"epaules")
	_reset_combo()
	broke.emit()


func _on_descent_ended() -> void:
	_end_stage()
	if phase == Phase.DESCENT:
		_held = true  # le clic qui ferme la fiche ne relance pas aussitôt
		_rest_rod()
		_reel_back()
		if _farewell != "":
			feedback.emit(_farewell, &"perfect", _spot.seat.origin + _spot.facing() * 6.0 + Vector3(0.0, 0.8, 0.0))
			_farewell = ""


func _reset_combo() -> void:
	if combo > 0:
		combo = 0
		combo_changed.emit(combo, combo_multiplier())


func _end_stage() -> void:
	if is_instance_valid(_stage):
		_stage.release()
	_stage = null


# --- Offrande au boss ---------------------------------------------------------------

## Offrande : un petit radeau d'écorce avec une bougie, posé sur l'eau devant le spot.
func _spawn_offering() -> void:
	_clear_offering()
	var pal: Palette = Palette.get_default()
	var b := SmoothMesh.new()
	for k in 5:  # rondins liés
		var z: float = -0.100 + 0.050 * k
		var half: float = 0.165 + 0.012 * sin(k * 2.3)
		b.tube(PackedVector3Array([Vector3(-half, 0.0, z), Vector3(0.0, 0.004, z + 0.003), Vector3(half, 0.0, z)]), PackedFloat32Array([0.023, 0.026,
			0.022]), 12,
			pal.folk_wood.darkened(0.08 * (k % 2)), SmoothMesh.Matter.WOOD)
	for x: float in [-0.110, 0.115]:
		for turn in 2:
			var lash := PackedVector3Array()
			for q in 20:
				var a: float = TAU * q / 20.0
				lash.append(Vector3(x + 0.010 * turn, sin(a) * 0.0330, cos(a) * 0.1290))
			b.tube(lash, PackedFloat32Array([0.0058]), 6, pal.folk_rope, SmoothMesh.Matter.ROPE, true)
	b.lathe(PackedVector2Array([Vector2(0.050, 0.022), Vector2(0.042, 0.034), Vector2(0.027, 0.044), Vector2(0.0235, 0.090), Vector2(0.0225, 0.158),
		Vector2(0.018, 0.163),
		Vector2(0.0, 0.156)]), 18, pal.folk_wax, SmoothMesh.Matter.WAX, Transform3D.IDENTITY, 3)
	for k in 6:  # coulures
		var a2: float = k * 1.07
		var side := Vector3(cos(a2), 0.0, sin(a2)) * 0.0235
		b.tube(PackedVector3Array([side + Vector3(0.0, 0.158, 0.0), side * 1.10 + Vector3(0.0, 0.120, 0.0), side * 1.14 + Vector3(0.0, 0.125 - 0.012 * k,
			0.0)]),
			PackedFloat32Array([0.004, 0.0052, 0.0062]), 7, pal.folk_wax, SmoothMesh.Matter.WAX)
	b.limb(Vector3(0.0, 0.154, 0.0), Vector3(0.002, 0.176, 0.0), 0.0016, 0.0010, 5, pal.text, SmoothMesh.Matter.FLESH)
	for k in 3:  # oboles
		var pose := Transform3D(Basis(Vector3.RIGHT, 0.12 * k) * Basis(Vector3.UP, k), Vector3(0.102 - 0.012 * k, 0.030 + 0.0062 * k, 0.050 - 0.016 * k))
		b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.026, 0.0), Vector2(0.027, 0.0028), Vector2(0.024, 0.0050), Vector2(0.0, 0.0044)]), 18,
			pal.fisher_brass, SmoothMesh.Matter.METAL, pose)
	# Une arête de poisson, tête vers la bougie.
	b.limb(Vector3(-0.140, 0.034, -0.062), Vector3(-0.056, 0.036, -0.030), 0.0026, 0.0036, 7, pal.folk_bone, SmoothMesh.Matter.BONE)
	b.blob(Vector3(-0.047, 0.037, -0.026), Vector3(0.017, 0.010, 0.012), pal.folk_bone, SmoothMesh.Matter.BONE, 9, 0.05, Basis(Vector3.UP, -0.36))
	for k in 6:
		var mid: Vector3 = Vector3(-0.130, 0.034, -0.058).lerp(Vector3(-0.068, 0.036, -0.034), k / 5.0)
		for s: float in [-1.0, 1.0]:
			b.limb(mid, mid + Vector3(-0.010, -0.004, 0.022 * s * (0.6 + 0.4 * sin(PI * (k + 1.0) / 7.0))), 0.0018, 0.0006, 5, pal.folk_bone,
				SmoothMesh.Matter.BONE)
	_offering = LowPolyShapes.make_instance(get_parent(), b.commit(), Transform3D.IDENTITY, false)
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


## L'offrande dérive vers le large ; au lancer suivant, elle est aspirée sous l'eau.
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


# --- Débogage -------------------------------------------------------------------------

## Remonte tout de suite un poisson de 28 m (rang imposé par « forcer_<rang> »), sans jouer la descente.
func debug_catch() -> void:
	debug_dive(7)
	session.haul()


## Commence une descente au palier `level`, sans dépenser de lancer.
func debug_dive(level: int) -> void:
	if not is_settled() or _spot == null:
		return
	power_changed.emit(-1.0)
	_perfect = false
	_set_phase(Phase.DESCENT)
	session.begin(_spot.seat, side_of.call(_spot) if side_of.is_valid() else 1.0, level, EconomyManager.descent_mods(), EconomyManager.luck(),
		RunState.boss_fish() if RunState.boss_called() else null)


func _bot_pressed() -> bool:
	match phase:
		Phase.READY:
			if _t > 0.3 and RunState.can_call_boss():
				call_boss()
			return _t > 0.6 and RunState.can_cast()
		Phase.CHARGING:
			return _power < 0.93 or _t < 0.3
	return false
