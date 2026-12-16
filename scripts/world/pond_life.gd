class_name PondLife
extends Node3D
## Vie de l'étang, version nuit inquiétante : canards noirs au bec d'os, héron, grenouilles, corbeaux qui picorent
## le sentier, nuée de corbeaux qui tourne haut au-dessus de l'étang, chouettes perchées sur les branches mortes
## (leurs yeux luisent et leur tête suit le pêcheur), chauves-souris, feux follets, papillons, libellules, feuilles.
## Purement décoratif. Les petits insectes suivent le joueur de loin, pour rester peu nombreux mais toujours visibles.

const SMALL_RANGE: float = 55.0   ## distance au-delà de laquelle les petites bêtes ne sont plus dessinées

## Position du joueur, donnée par la scène principale.
var walker := Vector3(0.0, 0.0, 1000.0)

var songbirds: Array[Songbird] = []     ## corbeaux posés sur le sentier (comportement des anciens passereaux)
var owls: Array[Node3D] = []
var frogs: Array[Frog] = []
var heron: Heron
var duck_path := Curve3D.new()

var _zone: PondZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _time: float = 0.0
var _flocks: Array[float] = []          # angle du sentier où se tient chaque groupe de passereaux
var _ducks: Array[Node3D] = []
var _duck_at: float = 0.0
var _duck_ripple: float = 0.0
var _gulls: Array[Winged] = []
var _butterflies: Array[Flutterer] = []
var _dragonflies: Array[Flutterer] = []
var night: float = 0.0
var _pollen: CPUParticles3D
var _fireflies: CPUParticles3D
var _leaves: Array[CPUParticles3D] = []
var _leaf_check: float = 0.0
var _owl_heads: Array[Node3D] = []
var _owl_wait: float = 20.0
var _bats: Array[Winged] = []
var _bat_homes: Array[Vector3] = []
var _bat_phase: Array[float] = []
var _bat_wait: float = 6.0


func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 2718
	_build_ducks()
	_build_songbirds()
	_build_frogs()
	heron = Heron.new()
	add_child(heron)
	heron.setup(self)
	_build_gulls()
	_build_owls()
	_build_bats()
	_build_insects()
	_build_particles()


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_time += delta
	_swim(delta)
	for b: Songbird in songbirds:
		b.step(delta)
	for f: Frog in frogs:
		f.step(delta)
	heron.step(delta)
	_soar()
	_watch_owls(delta)
	_flit(delta)
	for f: Flutterer in _butterflies:
		f.step(delta)
	for f: Flutterer in _dragonflies:
		f.step(delta)
	_drift(delta)


## Fait fuir tous les animaux (contrôle des envols et des plongeons).
func debug_scare() -> void:
	heron.take_off()
	for flock in _flocks.size():
		scare_flock(flock)
	for f: Frog in frogs:
		if f.state == Frog.SITTING:
			f._jump()


## Animal que suit la caméra de contrôle (`--auto=…:suivre_heron`).
func debug_target(animal: String) -> Node3D:
	return {"canards": _ducks[1], "heron": heron, "grenouille": frogs[5], "nenuphar": frogs[0], "oiseau": songbirds[1],
		"mouettes": _gulls[0], "papillon": _butterflies[0], "libellule": _dragonflies[0]}.get(animal)


## La nuit, les insectes du jour se cachent, les lucioles sortent et les grenouilles coassent davantage.
func set_night(amount: float) -> void:
	night = amount
	if _pollen.emitting != (night < 0.4):
		_pollen.emitting = night < 0.4
	if _fireflies.emitting != (night > 0.6):
		_fireflies.emitting = night > 0.6


func flat_distance(p: Vector3) -> float:
	return Vector2(p.x - walker.x, p.z - walker.z).length()


func _direction(angle: float) -> Vector2:
	return _zone.dock_direction.normalized().rotated(angle)


static func _small(mi: MeshInstance3D, shadow: bool = false) -> void:
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SMALL_RANGE


## Oriente `node` vers `velocity` (inclinaison réduite de `pitch`).
static func _face(node: Node3D, velocity: Vector3, pitch: float, weight: float) -> void:
	var run: float = Vector2(velocity.x, velocity.z).length()
	if run < 0.001:
		return
	var dir := Vector3(velocity.x, clampf(velocity.y * pitch, -run * 0.6, run * 0.6), velocity.z)
	var target := Basis.looking_at(dir, Vector3.UP)
	node.basis = Basis(node.basis.get_rotation_quaternion().slerp(target.get_rotation_quaternion(), clampf(weight, 0.0, 1.0)))


# --- Ailes ----------------------------------------------------------------------

## Corps et deux ailes articulées.
class Winged extends Node3D:
	var body: MeshInstance3D
	var left: MeshInstance3D
	var right: MeshInstance3D

	func assemble(body_mesh: Mesh, left_mesh: Mesh, right_mesh: Mesh, root: Vector3) -> void:
		body = LowPolyShapes.make_instance(self, body_mesh)
		left = LowPolyShapes.make_instance(self, left_mesh, Transform3D(Basis.IDENTITY, Vector3(-root.x, root.y, root.z)))
		right = LowPolyShapes.make_instance(self, right_mesh, Transform3D(Basis.IDENTITY, root))

	## Angle des ailes : 0 à plat, positif vers le haut.
	func flap(angle: float) -> void:
		right.rotation.z = angle
		left.rotation.z = -angle


# --- Canards --------------------------------------------------------------------

## Une famille fait la boucle de la rive d'en face, loin des pontons et des lignes.
func _build_ducks() -> void:
	const STEPS: int = 15
	var lane: Array[Vector3] = []
	for pass_index in 2:
		for i in STEPS:
			var u: float = float(i) / (STEPS - 1)
			var dir: Vector2 = _direction(lerpf(2.2, 3.85, u if pass_index == 0 else 1.0 - u))
			var shore: Vector2 = _zone.shore_along(dir)
			var depth: float = 12.0 if pass_index == 0 else 16.0  # au large des nénuphars
			for _try in 6:
				if _zone.is_free(shore - dir * depth, 0.7):
					break
				depth += 0.5
			var p: Vector2 = shore - dir * depth
			lane.append(Vector3(p.x, 0.0, p.y))
	var n: int = lane.size()
	for i in n + 1:
		var tangent: Vector3 = (lane[(i + 1) % n] - lane[(i - 1 + n) % n]) / 6.0
		duck_path.add_point(lane[i % n], -tangent, tangent)
	# Trois canards noirs au bec d'os, sans petits.
	var mesh: ArrayMesh = CritterMeshes.duck(_pal, 3)
	for k in 3:
		var duck := Node3D.new()
		add_child(duck)
		duck.scale = Vector3.ONE * (1.5 if k == 0 else 1.35)
		LowPolyShapes.make_instance(duck, mesh)
		_ducks.append(duck)


func _swim(delta: float) -> void:
	var length: float = duck_path.get_baked_length()
	_duck_at = fposmod(_duck_at + delta * (0.42 + 0.16 * sin(_time * 0.23)), length)
	for k in _ducks.size():
		# En file, assez espacés.
		var gap: float = [0.0, 3.1, 6.4][k]
		var at: float = fposmod(_duck_at - gap + 0.12 * sin(_time * 0.9 + k * 1.7), length)
		var p: Vector3 = duck_path.sample_baked(at)
		var ahead: Vector3 = duck_path.sample_baked(fposmod(at + 0.4, length))
		var duck: Node3D = _ducks[k]
		duck.position = Vector3(p.x, _zone.water.height_at(p) - 0.01, p.z)
		var yaw: float = atan2(p.x - ahead.x, p.z - ahead.z)
		# De temps en temps, un adulte plonge la tête sous l'eau.
		var dip: float = pow(maxf(sin(_time * 0.37 + k * 2.6), 0.0), 24.0)
		duck.rotation = Vector3(0.03 * sin(_time * 2.1 + k) - dip * 1.0, yaw, 0.05 * sin(_time * 1.7 + k * 1.3))
	_duck_ripple -= delta
	if _duck_ripple <= 0.0 and is_inside_tree():
		_duck_ripple = 1.5
		for k in 2:
			var at: Vector3 = _ducks[k].position
			Ripple.spawn(self, Vector3(at.x, _zone.water.height_at(at) + 0.03, at.z), 0.75, 1.6, 0.95)


# --- Corbeaux du sentier -------------------------------------------------------------

func _build_songbirds() -> void:
	_flocks = [0.42, -0.62, 2.75]
	var body: ArrayMesh = CritterMeshes.crow(_pal)
	var wings: Array[ArrayMesh] = []
	for side: float in [-1.0, 1.0]:
		wings.append(CritterMeshes.wing(side, 0.36, 0.2, _pal.crow_feather.lightened(0.04), _pal.crow_feather, 0.005))
	for flock in _flocks.size():
		for k in 3:
			var bird := Songbird.new()
			add_child(bird)
			bird.assemble(body, wings[0], wings[1], Vector3(0.08, 0.27, -0.03))
			for mi: MeshInstance3D in [bird.left, bird.right, bird.body]:
				_small(mi, mi == bird.body)
			bird.setup(self, flock, landing_point(_flocks[flock]))
			songbirds.append(bird)


## Un point dégagé du sentier près de `angle`.
func landing_point(angle: float) -> Vector3:
	for _try in 20:
		var p: Vector2 = _zone.walk_point(angle + _rng.randf_range(-0.05, 0.05)) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 0.75)
		if _zone.can_stand(p) and not _zone.is_on_dock(p):
			return _zone.ground_point(p)
	return _zone.ground_point(_zone.walk_point(angle))


## Le groupe s'envole vers un autre endroit du sentier, loin du joueur.
func scare_flock(flock: int) -> void:
	var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
	var angle: float = _flocks[flock]
	for k in 12:
		var tried: float = _flocks[flock] + side * (0.45 + 0.12 * k) * (1.0 if k % 2 == 0 else -1.0)
		var p: Vector2 = _zone.walk_point(tried)
		if flat_distance(Vector3(p.x, 0.0, p.y)) > 13.0:
			angle = tried
			break
	_flocks[flock] = angle
	AudioManager.ambient(&"corbeau", -12.0)
	for b: Songbird in songbirds:
		if b.flock == flock:
			b.take_off(landing_point(angle), _rng.randf_range(0.0, 0.35))


class Songbird extends Winged:
	var flock: int = 0
	var flying: bool = false
	var _life: PondLife
	var _from: Vector3
	var _to: Vector3
	var _wait: float = 0.0
	var _u: float = 0.0
	var _duration: float = 1.0
	var _action: int = 0        # 0 immobile, 1 saut, 2 picore
	var _clock: float = 0.0

	func setup(life: PondLife, flock_index: int, at: Vector3) -> void:
		_life = life
		flock = flock_index
		position = at
		_to = at
		rotation.y = life._rng.randf() * TAU
		_clock = life._rng.randf_range(0.2, 2.0)
		_fold()

	func _fold() -> void:
		flap(-1.2)
		left.scale.x = 0.62
		right.scale.x = 0.62

	func take_off(to: Vector3, delay: float) -> void:
		if flying:
			return
		flying = true
		_from = position
		_to = to
		_wait = delay
		_u = 0.0
		_duration = clampf(_from.distance_to(to) / 7.5, 1.2, 5.0)

	func step(delta: float) -> void:
		if flying:
			_fly(delta)
			return
		if _life.flat_distance(position) < 4.5:
			_life.scare_flock(flock)
			return
		_clock -= delta
		var rng: RandomNumberGenerator = _life._rng
		match _action:
			0:
				if _clock <= 0.0:
					if rng.randf() < 0.5:
						_action = 2
						_clock = 0.7
					else:
						_action = 1
						_clock = 0.18
						_from = position
						var dir := Vector2.from_angle(rng.randf() * TAU) * 0.28
						var p := Vector2(position.x, position.z) + dir
						_to = _life._zone.ground_point(p) if _life._zone.path_distance(p) < 0.9 and _life._zone.can_stand(p) else position
						if _to != position:
							rotation.y = atan2(-dir.x, -dir.y)
			1:
				var u: float = clampf(1.0 - _clock / 0.18, 0.0, 1.0)
				position = _from.lerp(_to, u) + Vector3(0.0, sin(u * PI) * 0.08, 0.0)
				if _clock <= 0.0:
					position = _to
					_action = 0
					_clock = rng.randf_range(0.15, 1.6)
			2:
				rotation.x = -0.85 * absf(sin((0.7 - _clock) / 0.7 * TAU))
				if _clock <= 0.0:
					rotation.x = 0.0
					_action = 0
					_clock = rng.randf_range(0.3, 2.0)

	func _fly(delta: float) -> void:
		_wait -= delta
		if _wait > 0.0:
			return
		if _u == 0.0:
			left.scale.x = 1.0
			right.scale.x = 1.0
			rotation.x = 0.0
		_u = minf(_u + delta / _duration, 1.0)
		var before: Vector3 = position
		var e: float = smoothstep(0.0, 1.0, _u)
		var height: float = 1.6 + _from.distance_to(_to) * 0.1
		position = _from.lerp(_to, e) + Vector3(0.0, sin(_u * PI) * height, 0.0)
		PondLife._face(self, position - before, 0.6, delta * 12.0)
		flap(0.15 + 0.95 * sin(_life._time * 34.0 + get_index()))
		if _u >= 1.0:
			flying = false
			_action = 0
			_clock = 0.4
			rotation = Vector3(0.0, rotation.y, 0.0)
			_fold()


# --- Grenouilles ------------------------------------------------------------------

func _build_frogs() -> void:
	var mesh: ArrayMesh = CritterMeshes.frog(_pal)
	for k in 9:
		var frog := Frog.new()
		add_child(frog)
		_small(LowPolyShapes.make_instance(frog, mesh), true)
		frog.setup(self, k < 3)
		frogs.append(frog)


class Frog extends Node3D:
	enum {SITTING, JUMPING, HIDDEN}
	var state: int = SITTING
	var _life: PondLife
	var _on_pad: bool = false
	var _pad: Node3D
	var _from: Vector3
	var _to: Vector3
	var _clock: float = 0.0
	var _croak: float = 0.0

	func setup(life: PondLife, on_pad: bool) -> void:
		_life = life
		_on_pad = on_pad and not life._zone.pads.is_empty()
		_settle()

	## Choisit une nouvelle place, hors de vue proche du joueur. Faux s'il n'y en a pas.
	func _settle() -> bool:
		var zone: PondZone = _life._zone
		var rng: RandomNumberGenerator = _life._rng
		for _try in 30:
			if _on_pad:
				_pad = zone.pads[rng.randi() % zone.pads.size()]
				position = _pad.position
				rotation.y = rng.randf() * TAU
				var taken: bool = false
				for f: Frog in _life.frogs:
					taken = taken or (f != self and f._pad == _pad)
				if taken:
					continue
			else:
				var dir: Vector2 = _life._direction(rng.randf() * TAU)
				var p: Vector2 = zone.shore_along(dir) + dir * rng.randf_range(0.45, 1.1)
				if not zone.can_stand(p) or zone.is_on_dock(p):
					continue
				position = zone.ground_point(p)
				rotation.y = atan2(dir.x, dir.y) + rng.randf_range(-0.5, 0.5)
			if _life.flat_distance(position) < 9.0:
				continue
			state = SITTING
			visible = true
			scale = Vector3.ONE
			_clock = rng.randf_range(25.0, 70.0)
			_croak = rng.randf_range(2.0, 22.0)
			return true
		return false

	func step(delta: float) -> void:
		_clock -= delta
		match state:
			SITTING:
				if _on_pad:
					position.y = _pad.position.y + 0.03
				_croak -= delta
				var distance: float = _life.flat_distance(position)
				# La gorge se gonfle pendant le coassement.
				var puff: float = maxf(sin(_croak * 22.0), 0.0) * 0.12 if _croak < 0.55 else 0.0
				scale = Vector3(1.0 + puff, 1.0 + 0.02 * sin(_life._time * 3.0 + get_index()), 1.0 + puff)
				if _croak <= 0.0:
					_croak = _life._rng.randf_range(9.0, 30.0) * lerpf(1.0, 0.5, _life.night)
					if distance < 32.0:
						AudioManager.ambient(&"coa", lerpf(-12.0, -30.0, distance / 32.0))
				if distance < 3.2 or _clock <= 0.0:
					_jump()
			JUMPING:
				var u: float = clampf(1.0 - _clock / 0.5, 0.0, 1.0)
				position = _from.lerp(_to, u) + Vector3(0.0, sin(u * PI) * 0.55, 0.0)
				rotation.x = lerpf(0.5, -0.7, u)
				if _clock <= 0.0:
					_dive()
			HIDDEN:
				if _clock <= 0.0 and not _settle():
					_clock = 4.0

	func _jump() -> void:
		var zone: PondZone = _life._zone
		var p := Vector2(position.x, position.z)
		var inward: Vector2 = (zone.pond_center - p).normalized()
		var target: Vector2 = p + inward * (1.1 if _on_pad else maxf(zone.pond_sdf(p), 0.0) + 1.5)
		_from = position
		_to = Vector3(target.x, zone.water.height_at(Vector3(target.x, 0.0, target.y)) - 0.1, target.y)
		rotation = Vector3(0.5, atan2(-inward.x, -inward.y), 0.0)
		scale = Vector3.ONE
		state = JUMPING
		_clock = 0.5

	func _dive() -> void:
		state = HIDDEN
		visible = false
		rotation.x = 0.0
		_pad = null
		_clock = _life._rng.randf_range(16.0, 35.0)
		if not is_inside_tree() or _life.flat_distance(_to) > 40.0:
			return
		var at := Vector3(_to.x, _to.y + 0.12, _to.z)
		Splash.spawn(_life, at, 0.15)
		Ripple.spawn(_life, at, 1.1, 1.3)
		AudioManager.ambient(&"bloup", lerpf(-8.0, -28.0, _life.flat_distance(_to) / 40.0))


# --- Héron -----------------------------------------------------------------------

class Heron extends Winged:
	var flying: bool = false
	var post: int = 0
	var posts: Array[Vector3] = []
	var _life: PondLife
	var _standing: MeshInstance3D
	var _from: Vector3
	var _u: float = 0.0
	var _duration: float = 1.0
	var _stay: float = 60.0

	func setup(life: PondLife) -> void:
		_life = life
		var pal: Palette = life._pal
		var grey: Color = pal.ambient.lerp(pal.rock, 0.5).lightened(0.12)
		assemble(CritterMeshes.heron(pal, true), CritterMeshes.wing(-1.0, 0.95, 0.42, grey, pal.cloth_dark, 0.01),
			CritterMeshes.wing(1.0, 0.95, 0.42, grey, pal.cloth_dark, 0.01), Vector3(0.09, 0.84, 0.0))
		_standing = LowPolyShapes.make_instance(self, CritterMeshes.heron(pal, false))
		# Postes dans les hauts-fonds, là où rien ne gêne.
		for wanted: float in [2.75, 3.75, -0.75, 1.15]:
			var place: Vector2 = life._zone.shore_along(life._direction(wanted)) - life._direction(wanted)
			for k in 24:
				@warning_ignore("integer_division")
				var dir: Vector2 = life._direction(wanted + 0.03 * ((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0))
				var p: Vector2 = life._zone.shore_along(dir) - dir * 1.0
				if life._zone.is_free(p, 0.35):
					place = p
					break
			posts.append(Vector3(place.x, 0.0, place.y))
		position = posts[0]
		_land()

	func _land() -> void:
		flying = false
		_stay = _life._rng.randf_range(50.0, 110.0)
		var inward: Vector2 = _life._zone.pond_center - Vector2(position.x, position.z)
		rotation = Vector3(0.0, atan2(-inward.x, -inward.y) + 0.5, 0.0)
		_show_flight(false)

	func _show_flight(on: bool) -> void:
		for mi: MeshInstance3D in [body, left, right]:
			mi.visible = on
		_standing.visible = not on

	func take_off() -> void:
		var best: int = -1
		for k in posts.size():
			if k != post and _life.flat_distance(posts[k]) > 14.0 and (best < 0 or _life._rng.randf() < 0.5):
				best = k
		if best < 0:
			return
		post = best
		flying = true
		_from = position
		_u = 0.0
		_duration = clampf(_from.distance_to(posts[post]) / 5.5, 3.0, 11.0)
		_show_flight(true)

	func step(delta: float) -> void:
		if not flying:
			_stay -= delta
			# Guet immobile, avec un lent balancement du corps.
			_standing.rotation = Vector3(0.05 * sin(_life._time * 0.5) - 0.04, 0.12 * sin(_life._time * 0.21), 0.0)
			if _life.flat_distance(position) < 7.0 or _stay <= 0.0:
				take_off()
			return
		_u = minf(_u + delta / _duration, 1.0)
		var before: Vector3 = position
		var lift: float = smoothstep(0.0, 0.3, _u) * smoothstep(1.0, 0.68, _u)
		position = _from.lerp(posts[post], smoothstep(0.0, 1.0, _u)) + Vector3(0.0, lift * 5.0, 0.0)
		PondLife._face(self, position - before, 0.35, delta * 4.0)
		flap(0.12 + 0.6 * sin(_life._time * 7.5))
		if _u >= 1.0:
			_land()


# --- Nuée de corbeaux ------------------------------------------------------------------

func _build_gulls() -> void:
	var body: ArrayMesh = CritterMeshes.crow(_pal)
	var wings: Array[ArrayMesh] = []
	for side: float in [-1.0, 1.0]:
		wings.append(CritterMeshes.wing(side, 0.4, 0.22, _pal.crow_feather.lightened(0.04), _pal.crow_feather, 0.008))
	for k in 9:
		var crow := Winged.new()
		add_child(crow)
		crow.assemble(body, wings[0], wings[1], Vector3(0.08, 0.27, -0.03))
		for mi: MeshInstance3D in [crow.body, crow.left, crow.right]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crow.scale = Vector3.ONE * 2.4
		_gulls.append(crow)


## Des corbeaux tournent haut au-dessus de l'étang, chacun sur son cercle, dans un sens ou dans l'autre,
## battant des ailes par à-coups : comme s'ils attendaient quelque chose.
func _soar() -> void:
	for k in _gulls.size():
		var sgn: float = 1.0 if k % 2 == 0 else -1.0
		var radius: float = 34.0 + 6.5 * k
		var a: float = _time * (0.07 + 0.013 * (k % 3)) * sgn + k * 0.9
		var p := _zone.pond_center + Vector2(cos(a), sin(a)) * radius
		var h: float = maxf(16.0, _zone.ground_height(p) + 14.0) + 3.0 * (k % 3) + 1.5 * sin(_time * 0.3 + k)
		_gulls[k].position = Vector3(p.x, h, p.y)
		var v := Vector2(-sin(a), cos(a)) * sgn
		_gulls[k].rotation = Vector3(0.0, atan2(-v.x, -v.y), -0.22 * sgn)
		var effort: float = smoothstep(0.1, 0.6, sin(_time * 0.6 + k * 1.7))
		_gulls[k].flap(0.1 + 0.55 * effort * sin(_time * 9.0 + k * 0.9))


# --- Chouettes et chauves-souris ------------------------------------------------------

## Chouettes sur les perchoirs du hameau (branches mortes, faîtages, croix), loin les unes des autres.
func _build_owls() -> void:
	if _zone.hamlet == null:
		return
	var spots: Array[Vector3] = []
	var pool: Array[Vector3] = _zone.hamlet.perches.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector3 = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	for p: Vector3 in pool:
		if spots.size() >= 5:
			break
		var ok: bool = Vector2(p.x, p.z).distance_to(_zone.pond_center) > 30.0
		for q: Vector3 in spots:
			ok = ok and q.distance_to(p) > 28.0
		if ok:
			spots.append(p)
	var body: ArrayMesh = CritterMeshes.owl_body(_pal)
	var head: ArrayMesh = CritterMeshes.owl_head(_pal)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.vertex_color_use_as_albedo = true
	eye_mat.vertex_color_is_srgb = true
	var eyes: ArrayMesh = CritterMeshes.owl_eyes(_pal).commit(eye_mat)
	for p: Vector3 in spots:
		var owl := Node3D.new()
		add_child(owl)
		owl.position = p
		owl.rotation.y = _rng.randf() * TAU
		owl.scale = Vector3.ONE * 1.3
		_small(LowPolyShapes.make_instance(owl, body))
		var h := Node3D.new()
		h.position = Vector3(0.0, 0.31, 0.0)
		owl.add_child(h)
		_small(LowPolyShapes.make_instance(h, head))
		# Les yeux restent visibles plus loin que le corps : deux points dans le noir.
		var e: MeshInstance3D = LowPolyShapes.make_instance(h, eyes, Transform3D.IDENTITY, false)
		e.visibility_range_end = 95.0
		owls.append(owl)
		_owl_heads.append(h)


## La tête des chouettes suit le pêcheur, par à-coups ; de temps en temps, l'une d'elles hulule.
func _watch_owls(delta: float) -> void:
	for i in owls.size():
		var owl: Node3D = owls[i]
		var h: Node3D = _owl_heads[i]
		var to: Vector3 = walker - owl.position
		var target: float = 0.0
		if Vector2(to.x, to.z).length() < 35.0:
			target = clampf(wrapf(atan2(-to.x, -to.z) - owl.rotation.y, -PI, PI), -2.7, 2.7)
		# Par à-coups : la tête ne bouge que quand l'écart devient grand, puis vite.
		if absf(target - h.rotation.y) > 0.35 or h.has_meta(&"turning"):
			h.set_meta(&"turning", true)
			h.rotation.y = move_toward(h.rotation.y, target, delta * 6.0)
			if absf(target - h.rotation.y) < 0.02:
				h.remove_meta(&"turning")
		h.rotation.z = 0.3 * pow(maxf(sin(_time * 0.21 + i * 2.3), 0.0), 18.0)
	_owl_wait -= delta
	if _owl_wait <= 0.0:
		_owl_wait = _rng.randf_range(25.0, 60.0)
		for owl: Node3D in owls:
			if flat_distance(owl.position) < 45.0:
				AudioManager.ambient(&"hululement", -9.0)
				break


## Chauves-souris : vol brisé autour de points du sentier et au-dessus de l'eau du bord.
func _build_bats() -> void:
	var body: ArrayMesh = CritterMeshes.bat_body(_pal)
	var wl: ArrayMesh = CritterMeshes.bat_wing(_pal, -1.0)
	var wr: ArrayMesh = CritterMeshes.bat_wing(_pal, 1.0)
	for k in 10:
		var bat := Winged.new()
		add_child(bat)
		bat.assemble(body, wl, wr, Vector3(0.025, 0.01, -0.01))
		for mi: MeshInstance3D in [bat.body, bat.left, bat.right]:
			_small(mi)
		bat.scale = Vector3.ONE * 1.7
		var a: float = TAU * k / 10.0 + _rng.randf_range(-0.2, 0.2)
		var p: Vector2 = _zone.walk_point(a) + _direction(a) * _rng.randf_range(-7.0, 3.0)
		_bat_homes.append(Vector3(p.x, maxf(_zone.ground_height(p), 0.0) + 3.2, p.y))
		_bat_phase.append(_rng.randf() * TAU)
		_bats.append(bat)


func _flit(delta: float) -> void:
	for k in _bats.size():
		var t: float = _time * 1.3 + _bat_phase[k]
		var off := Vector3(sin(t * 1.7) * 3.2 + sin(t * 4.3) * 0.8, sin(t * 2.9) * 0.9 + sin(t * 7.1) * 0.3,
			cos(t * 1.3) * 3.0 + cos(t * 5.1) * 0.7)
		var bat: Winged = _bats[k]
		var before: Vector3 = bat.position
		bat.position = _bat_homes[k] + off
		PondLife._face(bat, bat.position - before, 0.5, 0.6)
		bat.flap(0.15 + 0.95 * sin(_time * 38.0 + k * 1.7))
	_bat_wait -= delta
	if _bat_wait <= 0.0:
		_bat_wait = _rng.randf_range(6.0, 16.0)
		for k in _bats.size():
			if flat_distance(_bats[k].position) < 9.0:
				AudioManager.ambient(&"chauve_souris", -16.0)
				break


# --- Papillons et libellules ---------------------------------------------------------

func _build_insects() -> void:
	var tints: Array[Color] = [_pal.accent, _pal.flower_yellow, _pal.flower_violet, _pal.foam]
	var body: ArrayMesh = CritterMeshes.butterfly_body(_pal)
	for k in 16:
		var f := Flutterer.new()
		add_child(f)
		f.assemble(body, CritterMeshes.butterfly_wing(_pal, -1.0, tints[k % 4]), CritterMeshes.butterfly_wing(_pal, 1.0, tints[k % 4]), Vector3(0.006, 0.0, 0.0))
		f.setup(self, _zone.flower_points, false, 1.35)
		_butterflies.append(f)
	var wings: Array[ArrayMesh] = [CritterMeshes.dragonfly_wing(_pal, -1.0), CritterMeshes.dragonfly_wing(_pal, 1.0)]
	var homes: Array[Vector3] = []
	for pad: Node3D in _zone.pads:
		homes.append(pad.position)
	for k in 48:
		var dir: Vector2 = _direction(TAU * k / 48.0)
		var p: Vector2 = _zone.shore_along(dir) - dir * 1.2
		homes.append(Vector3(p.x, 0.0, p.y))
	for k in 9:
		var f := Flutterer.new()
		add_child(f)
		f.assemble(CritterMeshes.dragonfly_body(_pal, [_pal.water_shallow, _pal.accent, _pal.water_deep.lightened(0.2)][k % 3]),
			wings[0], wings[1], Vector3(0.012, 0.014, -0.02))
		f.setup(self, homes, true, 1.3)
		_dragonflies.append(f)


## Papillon (vol zigzagant autour d'une fleur) ou libellule (vol sur place puis trait rapide au ras de l'eau).
## Quand le joueur s'éloigne, l'insecte rétrécit et reparaît à un autre point, plus près.
class Flutterer extends Winged:
	var _life: PondLife
	var _homes: Array[Vector3]
	var _darting: bool = false
	var _home: Vector3
	var _target: Vector3
	var _velocity := Vector3.ZERO
	var _clock: float = 0.0
	var _size: float = 1.0
	var _shown: float = 0.0
	var _phase: float = 0.0

	func setup(life: PondLife, homes: Array[Vector3], darting: bool, size: float) -> void:
		_life = life
		_homes = homes
		_darting = darting
		_size = size
		_phase = life._rng.randf() * TAU
		for mi: MeshInstance3D in [body, left, right]:
			PondLife._small(mi)
		_move_home()

	func _move_home() -> void:
		if _homes.is_empty():
			return
		var rng: RandomNumberGenerator = _life._rng
		var best: float = INF
		for _try in 40:
			var h: Vector3 = _homes[rng.randi() % _homes.size()]
			var distance: float = _life.flat_distance(h)
			var score: float = absf(distance - rng.randf_range(5.0, 20.0))
			if score < best:
				best = score
				_home = h
		_pick_target()
		position = _target
		_velocity = Vector3.ZERO
		_shown = 0.0

	func _pick_target() -> void:
		var rng: RandomNumberGenerator = _life._rng
		var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.3, 1.8)
		var p := Vector2(_home.x, _home.z) + off
		_target = Vector3(p.x, maxf(_life._zone.ground_height(p), 0.0) + (rng.randf_range(0.3, 0.75) if _darting else rng.randf_range(0.45, 1.3)), p.y)
		_clock = rng.randf_range(0.7, 2.2) if _darting else rng.randf_range(0.5, 1.3)

	func step(delta: float) -> void:
		var away: bool = _life.flat_distance(_home) > 36.0
		_shown = move_toward(_shown, 0.0 if away or _life.night > 0.5 else 1.0, delta * 1.5)
		visible = _shown > 0.0
		if away and _shown <= 0.0:
			_move_home()
		if _shown <= 0.0 and _life.night > 0.5:
			return  # caché pour la nuit : rien à calculer
		_clock -= delta
		if _clock <= 0.0:
			_pick_target()
		var t: float = _life._time + _phase
		if _darting:
			_velocity = (_target - position) * 7.0
			position += _velocity * minf(delta, 0.1) + Vector3(0.0, sin(t * 5.0) * 0.06 * delta, 0.0)
			if _velocity.length() > 0.4:
				PondLife._face(self, _velocity, 0.2, delta * 14.0)
			flap(0.08 + 0.32 * sin(t * 75.0))
		else:
			_velocity = _velocity.lerp((_target - position).normalized() * 1.1, minf(delta * 2.6, 1.0))
			position += (_velocity + Vector3(sin(t * 7.0) * 0.25, sin(t * 11.0) * 0.45, cos(t * 6.0) * 0.25)) * delta
			PondLife._face(self, _velocity, 0.3, delta * 6.0)
			flap(0.55 + 0.75 * sin(t * 19.0))
		scale = Vector3.ONE * maxf(_size * _shown, 0.001)


# --- Pollen et feuilles ----------------------------------------------------------------

func _build_particles() -> void:
	var speck := LowPolyMesh.new()
	LowPolyShapes.blob(speck, Vector3.ZERO, Vector3.ONE * 0.014, 0, _pal.sun.lerp(_pal.foam, 0.5), null, 0.0, 0.0)
	var glow := LowPolyShapes.MATTE.duplicate() as StandardMaterial3D
	glow.emission_enabled = true
	glow.emission = _pal.sun
	glow.emission_energy_multiplier = 0.4
	_pollen = _emitter(speck.commit(glow), 70, 9.0, Vector3(15.0, 2.2, 15.0))
	_pollen.gravity = Vector3(0.015, 0.0, 0.008)
	_pollen.initial_velocity_min = 0.06
	_pollen.initial_velocity_max = 0.28
	_pollen.spread = 60.0
	# Feux follets : de petites lueurs froides, pâles, qui flottent au ras de l'herbe.
	var spark := LowPolyMesh.new()
	LowPolyShapes.blob(spark, Vector3.ZERO, Vector3.ONE * 0.03, 0, _pal.folk_mist.lerp(_pal.water_shallow, 0.4).lightened(0.35), null, 0.0, 0.0)
	var light := StandardMaterial3D.new()
	light.vertex_color_use_as_albedo = true
	light.vertex_color_is_srgb = true
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fireflies = _emitter(spark.commit(light), 24, 6.0, Vector3(16.0, 0.6, 16.0))
	_fireflies.emitting = false
	_fireflies.gravity = Vector3.ZERO
	_fireflies.initial_velocity_min = 0.1
	_fireflies.initial_velocity_max = 0.4
	_fireflies.spread = 180.0
	for k in 5:
		var tint: Color = [_pal.grass.lerp(_pal.flower_yellow, 0.35), _pal.flower_yellow.lerp(_pal.accent, 0.25), _pal.grass][k % 3]
		var leaf := LowPolyMesh.new()
		var side := Vector3(0.04, 0.012, 0.0)
		leaf.double_tri(Vector3(0.0, 0.0, -0.08), side, -side * Vector3(1.0, -1.0, 1.0), tint, Vector3.UP, 0.002)
		leaf.double_tri(Vector3(0.0, 0.0, 0.07), side, -side * Vector3(1.0, -1.0, 1.0), tint.darkened(0.08), Vector3.UP, 0.002)
		var fall: CPUParticles3D = _emitter(leaf.commit(LowPolyShapes.MATTE), 7, 6.5, Vector3(2.2, 0.8, 2.2))
		fall.gravity = Vector3(0.06, -0.09, 0.03)
		fall.direction = Vector3(0.5, -1.0, 0.2)
		fall.spread = 25.0
		fall.initial_velocity_min = 0.35
		fall.initial_velocity_max = 0.6
		fall.angular_velocity_min = -160.0
		fall.angular_velocity_max = 160.0
		fall.particle_flag_rotate_y = true
		_leaves.append(fall)


func _emitter(mesh: Mesh, amount: int, lifetime: float, extents: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.15, 1.0))
	curve.add_point(Vector2(0.85, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Le pollen flotte autour du joueur ; les feuilles tombent des arbres les plus proches.
func _drift(delta: float) -> void:
	var around: Vector3 = walker + Vector3(0.0, 2.2, 0.0)
	var jumped: bool = _pollen.position.distance_to(around) > 20.0
	_pollen.position = around
	if jumped:
		_pollen.restart()  # nouvel endroit : l'air est déjà garni
		_pollen.emitting = night < 0.4
	_fireflies.position = walker + Vector3(0.0, 1.0, 0.0)
	_leaf_check -= delta
	if _leaf_check > 0.0:
		return
	_leaf_check = 1.5
	var near: Array[Vector3] = []
	for tree: Vector3 in _zone.leafy_trees:
		if flat_distance(tree) < 40.0:
			near.append(tree)
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return flat_distance(a) < flat_distance(b))
	for k in mini(_leaves.size(), near.size()):
		_leaves[k].position = near[k] + Vector3(0.0, 4.2, 0.0)
