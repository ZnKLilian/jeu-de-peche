class_name DescentSession
extends Node
## La pêche en profondeur, de l'instant où la ligne touche l'eau au retour sur la berge : descendre au risque de tout
## perdre, ou remonter et voir ce que la profondeur a accroché. Commandée par FishingController, qui décide du poisson
## (`draw_catch`) et compte la prise (`caught`) ; ici, seulement le déroulé, les images et les commandes.

## Le poisson est présenté : la prise peut être comptée et sa fiche affichée.
signal caught(info: Dictionary)
## La ligne a cassé à ce palier.
signal broke(level: int)
## Retour sur la berge.
signal ended

enum Step { OFF, DIVE, BUSY, HAUL, DONE }

## La fiche reste au moins ce temps (s) avant le retour, plus longtemps pour un beau rang ; un clic y revient aussitôt.
const CARD_TIME: Array[float] = [1.5, 1.7, 2.0, 2.4, 2.9, 3.3, 3.8, 4.2, 4.7, 5.1, 5.6, 6.0, 6.5, 7.0, 9.0]
const WILD_PAUSE: float = 0.4

var ui: DescentUI
var fisher: Fisher
var watcher: SkyWatcher
var main_camera: Camera3D
var sun: DirectionalLight3D             ## la lune : elle n'éclaire pas le puits (couche de rendu 2)
var hidden: Array[Node3D] = []          ## bouchon et ligne ordinaires, cachés pendant la descente
## Vrai quand un panneau est ouvert : rien n'avance.
var blocked: Callable = Callable()
## (palier, chance) → prise : { fish, mutations, boss, … }, voir FishingController.
var draw_catch: Callable
var debug_bot: bool = false
## Essais automatiques : issue imposée au prochain tirage (-1 : hasard).
var force_outcome: int = -1
## Essais : yeux imposés à la remontée (voir EyeRules.forced).
var force_eyes: String = ""

var _zone: PondZone
var _map: DescentMap
var _set: DescentSet
var _haul: HaulShow
var _step: Step = Step.OFF
var _level: int = 0
var _streak: int = 0
var _frenzy: float = 0.0
var _wild_left: int = 0
var _mods: DescentRules.Mods
var _trail: EyeRules.Trail
var _boost: float = 0.0
var _boss: FishData
var _bitten: bool = false
var _seat: Transform3D
var _side: float = 1.0
var _rng := RandomNumberGenerator.new()
var _done_t: float = 0.0
var _slide: Tween
var _bot_wait: float = 0.0


func _ready() -> void:
	_rng.randomize()


## Construit le dessous de la carte (une fois par carte) : appelé pendant que le pêcheur s'installe.
func prepare(zone: PondZone) -> void:
	_zone = zone
	if _set != null and _set.map.zone == zone.map_id:
		return
	if _set != null:
		_set.queue_free()
	_map = EconomyManager.descent(zone.map_id)
	_set = DescentSet.for_map(_map)
	_set.position = Vector3(0.0, -400.0, 900.0)
	add_child(_set)
	_set.build()
	_rest(_set)


func is_running() -> bool:
	return _step != Step.OFF


## `from` : palier de départ (lancer parfait) ; `boss` : le boss qui attend au fond, ou null ;
## `boost` : chance du matériel, des objets et des talents.
func begin(seat: Transform3D, side: float, from: int, mods: DescentRules.Mods, boost: float, boss: FishData) -> void:
	prepare(_zone)
	_seat = seat
	_side = side
	_mods = mods
	_mods.deep = _map.deep_start()
	_boost = boost
	_boss = boss
	_bitten = false
	_level = from
	_streak = 0
	_frenzy = 0.0
	_trail = EyeRules.Trail.new(_map)
	sun.light_cull_mask &= ~2
	for n: Node3D in hidden:
		n.visible = false
	if _slide != null:
		_slide.kill()
	_set.life.set_lair(_map.boss_lair if boss != null else 0)
	_set.restore(float(from))
	_set.visible = true
	_set.process_mode = Node.PROCESS_MODE_INHERIT
	_set.cam.make_current()
	ui.map = _map
	ui.lair = _map.boss_lair if boss != null else 0
	ui.haul_rank = -1
	ui.hide_count()
	ui.choosing = true
	ui.visible = true
	ui.flash(_map.layers[0].water.darkened(0.5), 1.0, 0.7)
	var first: DescentLayer = _map.layer_at(from)
	if boss != null:
		ui.title("%s attend à %d m" % [boss.display_name, _map.boss_lair * DescentRules.METRES], first.display_name, first.tint, 1.8)
	else:
		ui.title("Lancer parfait : départ à %d m" % (from * DescentRules.METRES) if from > 0 else "La ligne touche l'eau", first.display_name, first.tint)
	_push()
	_step = Step.DIVE


## Fin forcée (manche terminée par le mod menu, retour au menu) : on revient à la berge sans rien.
func abort() -> void:
	if is_running():
		_leave()


func _push() -> void:
	GameState.max_stat("deepest", float(_level))
	ui.level = _level
	ui.best = int(GameState.stat("deepest"))
	ui.streak = _streak
	ui.strain = 0.0 if _step == Step.HAUL else smoothstep(0.18, 0.45, DescentRules.chances(_level, _frenzy > 0.0, _mods)[DescentRules.Outcome.BREAK])
	ui.frenzy = minf(_frenzy / DescentRules.FRENZY_TIME, float(_wild_left) / DescentRules.FRENZY_DIVES) if _frenzy > 0.0 else 0.0
	ui.chances = DescentRules.chances(_level, _frenzy > 0.0, _mods)
	_set.risk = ui.chances[DescentRules.Outcome.BREAK]


func _is_blocked() -> bool:
	return blocked.is_valid() and blocked.call()


# --- Commandes -------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_running() or _is_blocked():
		return
	var click := event as InputEventMouseButton
	var up: bool = event.is_action_pressed(&"interact") or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT)
	if event.is_action_pressed(&"fish_action"):
		press()
	elif up and _step == Step.DIVE:
		haul()
	elif up or event.is_action_pressed(&"pause") or event.is_action_pressed(&"offering") or event.is_action_pressed(&"end_round"):
		pass  # la ligne est à l'eau : ni se lever, ni finir la manche
	else:
		return
	get_viewport().set_input_as_handled()


func press() -> void:
	match _step:
		Step.DIVE:
			if _level >= _map.bottom():
				haul()  # plus rien dessous
			else:
				_dive()
		Step.HAUL:
			if _haul != null:
				_haul.fast = true
		Step.DONE:
			_leave()


func _process(delta: float) -> void:
	if not is_running():
		return
	var held_back: bool = _is_blocked()
	if _frenzy > 0.0 and not held_back:
		_frenzy = maxf(_frenzy - delta, 0.0)
		# Pendant la frénésie, on peut garder le clic enfoncé.
		if _step == Step.DIVE and _frenzy > 0.0 and _level < _map.bottom() and Input.is_action_pressed(&"fish_action"):
			_dive()
		if _frenzy <= 0.0:
			_close_eye()
		_push()
	_set.panic = move_toward(_set.panic, 1.0 if _frenzy > 0.0 else 0.0, delta * 2.5)
	if _step == Step.DONE and not held_back:
		_done_t -= delta
		if _done_t <= 0.0:
			_leave()
	if debug_bot and not held_back:
		_play_alone(delta)


## Joueur automatique (captures) : il descend jusqu'à 28 m, ou jusqu'au boss, puis remonte.
func _play_alone(delta: float) -> void:
	_bot_wait -= delta
	if _step != Step.DIVE or _bot_wait > 0.0:
		return
	_bot_wait = 0.25
	if _level >= (_map.boss_lair if _boss != null else 7) and _frenzy <= 0.0:
		haul()
	else:
		_dive()


# --- La descente -------------------------------------------------------------------------

func _dive() -> void:
	_step = Step.BUSY
	var wild: bool = _frenzy > 0.0
	var out: DescentRules.Outcome = DescentRules.draw(_level, wild, _rng, _mods)
	if force_outcome >= 0:
		out = force_outcome as DescentRules.Outcome
		force_outcome = -1
	var before: int = _map.layer_index(_level)
	var from: int = _level
	var pause: float = WILD_PAUSE if wild else 0.3
	match out:
		DescentRules.Outcome.DOWN, DescentRules.Outcome.DOUBLE:
			var steps: int = 2 if out == DescentRules.Outcome.DOUBLE else 1
			_level = mini(_level + steps, _map.bottom())
			if wild:
				_wild_left -= 1
			else:
				_streak += 1
			_glide(0.34 + 0.12 * (steps - 1))
			_set.bubbles(10 * steps)
			AudioManager.play(&"bloup", -2.0, 0.03, maxf(1.25 - _level * 0.03, 0.6))
			if steps == 2:
				ui.pop("Plongée ×2", DescentUI.outcome_color(1), 1.8)
				ui.flash(DescentUI.outcome_color(1), 0.2, 0.3)
				_set.shake = 0.7
				ui.shock(Vector2(0.5, 0.45), 0.6, DescentUI.outcome_color(1), 0.4)
				AudioManager.play(&"parfait", -2.0)
			elif _map.layer_index(_level) == before:
				ui.pop("+%d m" % DescentRules.METRES, DescentUI.outcome_color(0), 1.25)
			if _level >= _map.bottom():
				ui.title("Tu touches le fond", "Remonte", UITheme.ember(), 2.0)
		DescentRules.Outcome.SNAG:
			ui.pop("Ça accroche", UITheme.ink(0.9))
			_set.swing = 0.9
			AudioManager.play(&"grincement", -2.0)
			pause = 0.42
		DescentRules.Outcome.UP:
			_level = maxi(_level - 1, 0)
			_glide(0.4)
			ui.pop("Ça remonte", DescentUI.outcome_color(3))
			_set.swing = 0.5
			AudioManager.play(&"touche", -2.0)
			pause = 0.42
		DescentRules.Outcome.BREAK:
			_break_line()
			return
	_trail.note(out, from, _level, wild)
	var now: int = _map.layer_index(_level)
	if now > before and _level < _map.bottom():
		var doomed: bool = _map.layers[now].deep and not _mods.hair
		ui.title("Sans crin noir, la ligne ne tiendra pas" if doomed else "Plus profond", _map.layers[now].display_name, _map.layers[now].tint)
		AudioManager.play(&"glas", -6.0, 0.0, maxf(1.15 - now * 0.07, 0.5))
		_set.shake = 0.6
		_set.cross(now)
		ui.shock(Vector2(0.5, 0.42), 0.9, _map.layers[now].tint, 0.55)
	if _boss != null and _level >= _map.boss_lair:
		_push()
		_bite()
		return
	if wild and _wild_left <= 0:
		_frenzy = 0.0
		_close_eye()
	elif _streak >= DescentRules.FRENZY_AT and not wild and _level < _map.bottom():
		_frenzy = DescentRules.FRENZY_TIME
		_wild_left = DescentRules.FRENZY_DIVES
		_streak = 0
		ui.title("L'œil s'ouvre", "Frénésie", UITheme.ember().lightened(0.15), 1.2)
		ui.flash(UITheme.ember(), 0.55, 0.6)
		_set.shake = 1.4
		ui.shock(Vector2(0.5, 0.45), 1.8, UITheme.ember(), 0.8)
		AudioManager.play(&"ruee", 3.0)
	_push()
	await get_tree().create_timer(pause).timeout
	if _step == Step.BUSY:
		_step = Step.DIVE


func _close_eye() -> void:
	_streak = 0
	ui.title("L'œil se referme", "Fin de la frénésie", UITheme.ink(), 0.7)
	AudioManager.play(&"ralenti")


func _glide(time: float) -> void:
	_move_to(float(_level), time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Un seul mouvement à la fois : une remontée interrompue ne doit pas reprendre au lancer suivant.
func _move_to(level: float, time: float) -> PropertyTweener:
	if _slide != null:
		_slide.kill()
	_slide = _set.create_tween()
	return _slide.tween_property(_set, "level", level, time)


## Le boss mord : on ne choisit plus, il faut le remonter.
func _bite() -> void:
	_bitten = true
	ui.choosing = false
	_set.life.boss_bite()
	_set.shake = 1.5
	_set.swing = 1.0
	ui.flash(UITheme.ember(), 0.5, 0.6)
	ui.title(_boss.boss_cue(FishData.BOSS_CUE_BITE, "Il mord"), _boss.display_name, UITheme.ember(), 1.5)
	AudioManager.play(&"glas", 2.0, 0.0, 0.8)
	await get_tree().create_timer(1.6).timeout
	if _step == Step.BUSY:
		_step = Step.DIVE
		haul()


func _break_line() -> void:
	AudioManager.play(&"casse", 3.0)
	_set.snap()
	_set.shake = 1.6
	ui.choosing = false
	ui.flash(UITheme.ember(), 0.55, 0.6)
	ui.shock(Vector2(0.5, 0.45), 1.6, UITheme.ember(), 0.7)
	ui.hush(0.8, 1.6)
	var over: String = "À %d m" % (_level * DescentRules.METRES)
	if _boss != null:
		over = _boss.boss_cue(FishData.BOSS_CUE_LOST, over)
	ui.title(over, "La ligne a cassé", UITheme.ember(), 1.7)
	broke.emit(_level)
	await get_tree().create_timer(1.1).timeout
	if _step == Step.BUSY:
		_done_t = 1.0
		_step = Step.DONE


# --- La remontée ---------------------------------------------------------------------------

func haul() -> void:
	if _step != Step.DIVE:
		return
	_step = Step.HAUL
	_frenzy = 0.0
	ui.choosing = false
	ui.frenzy = 0.0
	ui.strain = 0.0
	var depth: int = _level
	# La lanterne file vers la surface, puis on passe au-dessus de l'eau.
	AudioManager.play(&"ruee", 0.0)
	_move_to(maxf(_level - 7.0, -1.0), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.4).timeout
	var pale: Color = Palette.get_default().deep_glow_pale
	await ui.cover(pale, 0.32)
	if _step != Step.HAUL:
		return
	_slide.kill()
	_rest(_set)
	_haul = HaulShow.new()
	_haul.ui = ui
	_haul.zone = _zone
	_haul.fisher = fisher
	_haul.watcher = watcher
	add_child(_haul)
	_haul.setup(_seat, _side, _rng)
	_haul.cam.make_current()
	ui.flash(pale, 1.0, 0.6)
	var show: HaulShow = _haul
	var eyes: Array[EyeRules.Eye] = EyeRules.forced(force_eyes, _map, _mods) if force_eyes != "" else EyeRules.roll(depth, _trail, _map, _mods, _rng)
	var luck: float = await show.open_eyes(eyes, _boost)
	if not _still(show):
		return
	var info: Dictionary = draw_catch.call(depth, luck, _boss if _bitten else null)
	var fish: FishData = info["fish"]
	var rank: int = Rarities.rank(info["rarity"])
	info["depth"] = depth
	info["gold_eyes"] = EyeRules.gold(eyes)
	info["layer"] = _map.layer_at(depth).display_name
	await show.pull(rank, fish if fish.boss else null)
	if not _still(show):
		return
	await show.reveal(fish, rank, info["mutations"])
	if not _still(show):
		return
	ui.hide_count()
	ui.haul_rank = -1
	caught.emit(info)
	_done_t = CARD_TIME[rank]
	_step = Step.DONE


## Faux si la remontée a été interrompue pendant une attente.
func _still(show: HaulShow) -> bool:
	return _step == Step.HAUL and is_instance_valid(show) and show == _haul


## Retour sur la berge, derrière un bref voile.
func _leave() -> void:
	_step = Step.OFF
	_frenzy = 0.0
	ui.choosing = false
	ui.hide_count()
	ui.haul_rank = -1
	ui.clear_effects()
	ui.flash(UITheme.shade(), 1.0, 0.5)
	_rest(_set)
	if _haul != null:
		_haul.queue_free()
		_haul = null
	main_camera.make_current()
	sun.light_cull_mask |= 2
	for n: Node3D in hidden:
		n.visible = true
	ended.emit()
	await get_tree().create_timer(0.55).timeout
	if _step == Step.OFF:
		ui.visible = false


func _rest(node: Node3D) -> void:
	node.visible = false
	node.process_mode = Node.PROCESS_MODE_DISABLED
