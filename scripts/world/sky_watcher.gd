class_name SkyWatcher
extends Node
## Le Guetteur, la silhouette colossale du ciel. Elle se tient face au regard, derrière les montagnes. Quand on se
## tourne ailleurs, elle s'enfonce derrière la crête et remonte lentement là où l'on regarde. Elle se dresse quand les lancers filent
## sans que le quota suive, fixe le bouchon pendant le combat, plisse les yeux quand un poisson s'échappe,
## s'agite en manche boss et se penche, tous les yeux ouverts, sur une manche perdue.
## Ambiance seule : aucun chiffre de la partie ne dépend d'elle. Son corps est dans `WatcherBody`.

const SLOW_TURN: float = 0.03     ## rad/s tant qu'elle est dans le champ : on ne la voit presque pas bouger
const LEAVE: float = 0.62         ## part du demi-champ au-delà de laquelle on lui a tourné le dos : il plonge
const PATIENCE: float = 0.35      ## un simple coup d'œil sur le côté ne le fait pas bouger (s)
const SINK_TIME: float = 2.6      ## durée de la plongée derrière la crête (s)
const CLIMB_TIME: float = 4.2     ## durée de la remontée, plus lente (s)
const STILL: float = 0.5          ## il attend que le regard se pose avant de remonter (s)
const SIDE_OFFSET: float = 0.1    ## se tient un peu à droite du regard (rad)
const MAX_EYES: float = 8.0

var camera: Camera3D
var fishing: FishingController
var bobber: Node3D
## Faux au menu : elle reste tapie, les yeux mi-clos.
var in_game: bool = false
## Menace imposée par les essais automatiques (0 à 1), ou -1.
var forced: float = -1.0
## 1 : il n'est plus derrière les montagnes (dernier degré de la remontée : il est sous l'eau).
var away: float = 0.0

## Direction horizontale (x, z) de la silhouette, vue du centre de la vallée.
var dir: Vector2 = Vector2(0.0, -1.0)
## Présence (0 à 1) : hauteur de la silhouette, nombre d'yeux ouverts, son grave.
var presence: float = 0.15
## 0 : dressé ; 1 : entièrement caché derrière les montagnes. Il ne change de place que caché.
var hidden: float = 0.0
var _sinking: bool = false
var _away: float = 0.0            ## depuis combien de temps on regarde ailleurs (s)
var _still: float = 0.0           ## depuis combien de temps le regard est posé (s)
var _last_view: Vector2 = Vector2.ZERO
var _open: float = 0.5
var _eyes: float = 2.0
var _gaze: Vector2 = Vector2(0.0, -0.4)
var _agitation: float = 0.0
var _stare: float = 0.0        ## secondes de regard grand ouvert (manche perdue, prise rare)
var _narrow: float = 0.0       ## secondes de paupières plissées (poisson échappé)
var _saccade: Vector2 = Vector2.ZERO
var _saccade_wait: float = 1.0
var _casts_total: int = 0
var _last_phase: int = 0
var _got_fish: bool = false
var _rig: LightingRig
## Son corps : un modèle derrière les montagnes.
var body: WatcherBody
var _rng := RandomNumberGenerator.new()


func setup(rig: LightingRig, cam: Camera3D, controller: FishingController, float_node: Node3D) -> void:
	_rig = rig
	camera = cam
	fishing = controller
	bobber = float_node
	_rng.randomize()
	EventBus.round_started.connect(func(_r: int) -> void: _casts_total = RunState.casts_left)
	EventBus.casts_changed.connect(func(left: int) -> void: _casts_total = maxi(_casts_total, left))
	EventBus.round_ended.connect(_on_round_ended)
	EventBus.fish_caught.connect(_on_fish_caught)
	fishing.caught.connect(func(_info: Dictionary) -> void: _got_fish = true)
	_casts_total = RunState.casts_left
	if camera != null:
		dir = _view_dir()
	_push()


## Menace d'une manche (0 à 1) : monte à mesure que les lancers filent sans que le quota suive.
## `gold_ratio` : or gagné rapporté au quota. En manche boss, elle ne descend jamais sous 0,35.
static func pressure(casts_left: int, casts_total: int, gold_ratio: float, boss: bool) -> float:
	if casts_total <= 0:
		return 0.35 if boss else 0.0
	var spent: float = 1.0 - clampf(float(casts_left) / float(casts_total), 0.0, 1.0)
	var lacking: float = 1.0 - clampf(gold_ratio, 0.0, 1.0)
	var p: float = pow(spent, 0.8) * lacking
	if boss:
		p = maxf(p, 0.35)
	return clampf(p, 0.0, 1.0)


func _process(delta: float) -> void:
	if _rig == null or camera == null:
		return
	_stare = maxf(_stare - delta, 0.0)
	_narrow = maxf(_narrow - delta, 0.0)
	var phase: int = fishing.phase
	var fighting: bool = phase == FishingController.Phase.DESCENT

	# Présence voulue selon le moment de la partie.
	var boss: bool = RunState.active and RunState.is_boss_round(RunState.current_round)
	var want: float = 0.15
	var agit: float = 0.0
	if in_game:
		want = 0.22 + 0.03 * sin(Time.get_ticks_msec() * 0.0002)
		if RunState.active and RunState.round_open:
			var ratio: float = GameState.gold.ratio(RunState.quota) if not RunState.quota.is_zero() else 1.0
			# Partie rechargée en pleine manche : au moins les lancers de base de la manche.
			_casts_total = maxi(_casts_total, maxi(RunState.casts_left, RunState.casts_for(RunState.current_round)))
			var p: float = pressure(RunState.casts_left, _casts_total, ratio, boss)
			want = 0.25 + 0.7 * p
			agit = smoothstep(0.55, 0.95, p)
			if boss:
				agit = maxf(agit, 0.45)
		elif RunState.active:
			want = 0.3
	if forced >= 0.0:
		want = forced
		agit = smoothstep(0.6, 1.0, forced)
	if _stare > 0.0:
		want = maxf(want, 0.95)
		agit = 1.0
	presence = move_toward(presence, want, delta * (0.12 if want > presence else 0.05))
	_agitation = move_toward(_agitation, clampf(agit + (0.25 if fighting else 0.0), 0.0, 1.0), delta * 0.5)
	_eyes = move_toward(_eyes, 2.0 + (MAX_EYES - 2.0) * presence + (1.0 if boss else 0.0), delta * 0.6)

	# Paupières : mi-closes au repos, grandes ouvertes pendant la descente, plissées quand la ligne casse.
	var lid: float = lerpf(0.45, 0.7, presence)
	if fighting:
		lid = 1.0
	if _narrow > 0.0:
		lid = 0.22
	if _stare > 0.0:
		lid = 1.0
	if not in_game:
		lid = 0.35
	_open = move_toward(_open, lid, delta * 1.6)

	relocate(_view_dir(), _half_view(), delta)

	# Regard : sur le pêcheur (un peu vers le bas), là où plonge la ligne pendant la descente, avec de petits sauts.
	_saccade_wait -= delta
	if _saccade_wait <= 0.0:
		_saccade_wait = _rng.randf_range(0.7, 2.8) * lerpf(1.0, 0.4, _agitation)
		_saccade = Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.15, 0.15)) * (0.3 if fighting else 1.0)
	var look: Vector2 = Vector2(0.0, -0.45)
	if fighting and bobber != null:
		var to_bob: Vector3 = bobber.global_position - camera.global_position
		look.x = clampf(-dir.angle_to(Vector2(to_bob.x, to_bob.z)) * 2.5, -0.8, 0.8)
		look.y = -0.7
	_gaze = _gaze.lerp(look + _saccade, 1.0 - exp(-6.0 * delta))
	_push(delta)
	# Quand on remonte un boss, le bourdon monte avec la mise en scène (BossStage).
	AudioManager.dread = maxf(presence if in_game else presence * 0.5, PondDecor.dread)


## Quand on se tourne ailleurs, il s'enfonce doucement derrière la crête, change de place une fois caché, attend que
## le regard se pose, puis remonte lentement là où l'on regarde. S'il plonge et qu'on revient vers lui, il se redresse.
func relocate(view: Vector2, half_view: float, delta: float) -> void:
	var target: Vector2 = view.rotated(-SIDE_OFFSET)
	var gone: bool = absf(dir.angle_to(view)) > half_view * LEAVE
	_away = _away + delta if gone else 0.0
	var speed: float = absf(_last_view.angle_to(view)) / maxf(delta, 0.0001) if _last_view != Vector2.ZERO else 0.0
	_last_view = view
	_still = _still + delta if speed < 0.35 else 0.0
	if _away > PATIENCE:
		_sinking = true
	elif not gone:
		_sinking = false
	if hidden >= 1.0:
		dir = target
		_away = 0.0
		_sinking = _still < STILL
	elif not _sinking:
		# Dressé, il glisse vers le regard, presque immobile.
		dir = dir.rotated(clampf(dir.angle_to(target), -SLOW_TURN * delta, SLOW_TURN * delta)).normalized()
	hidden = move_toward(hidden, 1.0 if _sinking else 0.0, delta / (SINK_TIME if _sinking else CLIMB_TIME))


## Enfoncement adouci (0 à 1) : il part et arrive sans à-coup.
func sunk() -> float:
	return smoothstep(0.0, 1.0, hidden)


## Ouverture des paupières (0 à 1) : les faisceaux faiblissent quand elle plisse les yeux.
func eye_open() -> float:
	return _open


## Vrai tant que la ligne est dans les profondeurs : elle fixe l'endroit où elle plonge.
func is_staring_at_bobber() -> bool:
	return fishing != null and fishing.phase == FishingController.Phase.DESCENT


func _push(delta: float = 0.0) -> void:
	if _rig == null or body == null or camera == null:
		return
	var state: Dictionary = {"dir": dir, "rise": presence, "open": _open, "eyes": _eyes, "gaze": _gaze,
		"agitation": _agitation, "glow": presence * _open * (1.0 - maxf(sunk(), away)), "hidden": maxf(sunk(), away)}
	body.apply(state, camera.global_position, _rig, delta)
	_rig.apply_watcher(state, (body.eye_world(0) - camera.global_position).normalized())


## Moitié du champ de vision horizontal de la caméra (rad).
func _half_view() -> float:
	var aspect: float = camera.get_viewport().get_visible_rect().size.aspect()
	return atan(tan(deg_to_rad(camera.fov) * 0.5) * aspect)


## Direction horizontale du regard de la caméra.
func _view_dir() -> Vector2:
	var f: Vector3 = -camera.global_basis.z
	var v := Vector2(f.x, f.z)
	return v.normalized() if v.length() > 0.01 else dir


func _on_round_ended(report: Dictionary) -> void:
	if not bool(report.get("success", false)):
		_stare = 7.0
	else:
		# Quota tenu : elle se retire un peu.
		presence = minf(presence, 0.45)


func _on_fish_caught(_fish: FishData, _value: BigNumber, _perfect: bool) -> void:
	if Rarities.rank(EconomyManager.last_rarity) >= Rarities.rank(&"rare"):
		_stare = maxf(_stare, 2.0)
