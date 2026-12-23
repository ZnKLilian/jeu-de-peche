class_name DescentLife
extends Node3D
## Ce qui vit dans le gouffre : poissons des zones, bancs qui s'écartent de la lanterne, ombre immense au loin,
## noyés qui tournent la tête, griffes et racines qui se tendent quand la casse menace, et le boss qui rôde.

const TENTACLE: Shader = preload("res://shaders/descent_tentacle.gdshader")
const SCHOOL: int = 64
const DEEP: int = 4                     ## première zone où des choses sortent des parois

var _set: DescentSet
var _rng: RandomNumberGenerator
var _pal: Palette
var _time: float = 0.0
var _fish: Array[Dictionary] = []
var _boss: Dictionary = {}
var _biting: bool = false
var _schools: Array[Dictionary] = []
var _drowned: Array[Node3D] = []
var _claws: Array[Dictionary] = []      ## { node, wall, side, phase, reach }
var _roots: Array[Dictionary] = []      ## { node, reach, y }
var _shadow: MeshInstance3D
var _shadow_t: float = -1.0
var _shadow_dir: float = 1.0
var _strike: float = 0.0
var _fear: float = 0.0
var _met: Dictionary = {}               ## zones déjà traversées dans cette descente


func build(owner_set: DescentSet, rng: RandomNumberGenerator) -> void:
	_set = owner_set
	_rng = rng
	_pal = Palette.get_default()
	_build_fish()
	_build_schools()
	_build_shadow()


# --- Poissons ----------------------------------------------------------------------------------

## Les poissons de chaque zone, de plus en plus gros avec la profondeur ; le boss rôde tout en bas.
func _build_fish() -> void:
	for lv in _set.map.bottom() + 1:
		var pool: Array[StringName] = _set.map.layer_at(lv).species
		for k in 2 if lv % 3 != 2 else 1:
			var f: FishData = EconomyManager.species[pool[_rng.randi() % pool.size()]]
			_add_fish(f, _rng.randf_range(0.7, 1.15) * (0.9 + 0.12 * lv), -lv * DescentSet.STEP + _rng.randf_range(-1.4, 1.4), _rng.randf_range(-6.5, -1.2))
	var boss: FishData = EconomyManager.boss_of(_set.map.zone)
	if boss != null:
		_add_fish(boss, 8.5, _boss_rest(), -9.5)
		_boss = _fish[-1]


func _add_fish(f: FishData, size: float, y: float, z: float) -> void:
	var mi: MeshInstance3D = FishModel.instance(f)
	add_child(mi)
	mi.scale = Vector3.ONE * size / f.length
	if f.boss:
		BossOrnament.attach_for(mi, f, size / f.length)
	_fish.append({"node": mi, "x": _rng.randf_range(-9.0, 9.0), "y": y, "z": z, "dir": -1.0 if _rng.randf() < 0.5 else 1.0,
		"speed": _rng.randf_range(0.5, 1.1), "phase": _rng.randf() * TAU, "size": size / f.length, "turn": 0.0})


func _boss_rest() -> float:
	return _set._top(5) - 5.0


## Le boss vient attendre au palier `lair` (0 : il retourne au fond).
func set_lair(lair: int) -> void:
	_biting = false
	if not _boss.is_empty():
		_boss["y"] = -lair * DescentSet.STEP - 0.6 if lair > 0 else _boss_rest()
		_boss["z"] = -5.0 if lair > 0 else -9.5


## Il fonce sur la lanterne.
func boss_bite() -> void:
	_biting = true


func _swim(d: Dictionary, delta: float) -> void:
	var mi: MeshInstance3D = d["node"]
	mi.visible = absf(float(d["y"]) - _set.cam.position.y) < 13.0
	if not mi.visible:
		return
	var edge: float = 10.0 - 0.25 * float(d["z"])
	d["x"] = float(d["x"]) + float(d["dir"]) * float(d["speed"]) * (1.0 + 6.0 * _set.panic) * delta
	if absf(float(d["x"])) > edge:
		d["dir"] = -signf(float(d["x"]))
	d["turn"] = move_toward(float(d["turn"]), 0.0 if float(d["dir"]) > 0.0 else PI, delta * 2.6)   # il fait demi-tour, sans se retourner d'un coup
	var y: float = float(d["y"]) + sin(_time * 0.7 + float(d["phase"])) * 0.18
	mi.transform = Transform3D(Basis(Vector3.UP, float(d["turn"])).scaled(Vector3.ONE * float(d["size"])), Vector3(d["x"], y, d["z"]))


## Le boss arrive par le côté, gueule vers la lanterne.
func _lunge(delta: float) -> void:
	var mi: MeshInstance3D = _boss["node"]
	mi.visible = true
	var from: float = -1.0 if float(_boss["x"]) < 0.0 else 1.0
	var goal := Vector3(_set.hook.position.x + from * 3.8, _set.hook.position.y - 0.5, -0.9)
	mi.position = mi.position.lerp(goal, 1.0 - exp(-4.5 * delta))
	mi.basis = Basis(Vector3.UP, 0.0 if from < 0.0 else PI).scaled(Vector3.ONE * float(_boss["size"]))
	_boss["x"] = mi.position.x
	_boss["y"] = mi.position.y


# --- Bancs --------------------------------------------------------------------------------------

## Petit poisson argenté, en quelques facettes : ils sont des dizaines.
func _minnow() -> ArrayMesh:
	var b := LowPolyMesh.new()
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, -0.16), Vector2(0.045, -0.06), Vector2(0.06, 0.05), Vector2(0.035, 0.14), Vector2(0.0, 0.18)]), 6,
		PackedColorArray([Color.WHITE]), Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO), null, 0.0, 0.38)
	b.double_tri(Vector3(-0.13, 0.0, 0.0), Vector3(-0.25, 0.075, 0.0), Vector3(-0.25, -0.075, 0.0), Color.WHITE, Vector3.BACK, 0.004)
	var m := StandardMaterial3D.new()
	m.albedo_color = _pal.folk_dead_fish.lightened(0.35)
	m.metallic = 0.75
	m.roughness = 0.28
	return b.commit(m)


func _build_schools() -> void:
	var mesh: ArrayMesh = _minnow()
	for k: int in [0, 1, 2, 3, 5]:
		for part in 2 if k < 3 else 1:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = SCHOOL
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.custom_aabb = AABB(Vector3(-14.0, -90.0, -16.0), Vector3(28.0, 96.0, 22.0))
			add_child(mi)
			var seeds := PackedVector4Array()
			for i in SCHOOL:
				seeds.append(Vector4(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
			_schools.append({"node": mi, "mm": mm, "seeds": seeds, "y": _set._top(k) - 2.5 - part * 4.4, "z": -2.4 - part * 3.0, "phase": _rng.randf() * TAU,
				"dir": -1.0 if part == 0 else 1.0, "size": _rng.randf_range(0.9, 1.5)})


## Le banc tourne en ruban autour de la ligne ; chacun s'écarte de la lanterne, d'autant plus vite qu'elle est proche.
func _school(s: Dictionary) -> void:
	var node: MultiMeshInstance3D = s["node"]
	node.visible = absf(float(s["y"]) - _set.cam.position.y) < 11.0
	if not node.visible:
		return
	var mm: MultiMesh = s["mm"]
	var seeds: PackedVector4Array = s["seeds"]
	var lamp: Vector3 = _set.hook.position + Vector3(0.0, -0.4, 0.0)
	var pace: float = 0.32 * float(s["dir"]) * (1.0 + 2.5 * _set.panic)
	var center := Vector3(sin(_time * 0.17 + float(s["phase"])) * 1.6, float(s["y"]) + sin(_time * 0.23) * 0.7, float(s["z"]))
	var flee: float = 2.6 + 2.2 * _fear
	for i in SCHOOL:
		var q: Vector4 = seeds[i]
		var a: float = _time * pace * (0.92 + 0.16 * q.w) + float(s["phase"]) + q.x * 1.9
		var r: float = 3.6 + 1.1 * (q.y - 0.5) + 0.7 * sin(_time * 0.4 + q.x * 3.0)
		var p: Vector3 = center + Vector3(cos(a) * r, sin(a * 2.0 + q.z * 1.2) * 0.55 + (q.z - 0.5) * 1.3, sin(a) * r * 0.62)
		var away: Vector3 = p - lamp
		var d: float = away.length()
		if d < flee:
			p += away / maxf(d, 0.05) * (flee - d) * 0.9
		var head := Vector3(-sin(a), 0.12 * cos(a * 2.0), cos(a) * 0.62) * signf(pace)
		if d < flee:
			head = head.lerp(away.normalized(), (flee - d) / flee)
		head = head.normalized()
		var side: Vector3 = head.cross(Vector3.UP).normalized()
		var wag: float = 0.25 * sin(_time * 13.0 + q.x * 40.0)
		head = (head + side * wag).normalized()
		side = head.cross(Vector3.UP).normalized()
		var size: float = float(s["size"]) * (0.7 + 0.6 * q.w)
		mm.set_instance_transform(i, Transform3D(Basis(head * size, side.cross(head) * size, side * size), p))


# --- Ombre immense -------------------------------------------------------------------------------

func _build_shadow() -> void:
	var boss: FishData = EconomyManager.boss_of(_set.map.zone)
	if boss == null:
		return
	_shadow = MeshInstance3D.new()
	_shadow.mesh = FishModel.mesh(boss)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.albedo_color = Color(_pal.ui_shade, 0.62)
	_shadow.material_override = m
	_shadow.visible = false
	_shadow.set_meta(&"scale", 34.0 / boss.length)
	add_child(_shadow)


## Elle passe derrière tout, une seule fois par descente, sans un bruit d'abord.
func _pass_shadow() -> void:
	if _shadow == null or _shadow_t >= 0.0:
		return
	_shadow_t = 0.0
	_shadow_dir = -1.0 if _rng.randf() < 0.5 else 1.0
	AudioManager.play(&"glas", -16.0, 0.0, 0.45)


func _move_shadow(delta: float) -> void:
	if _shadow_t < 0.0 or _shadow_t > 1.0:
		if _shadow != null:
			_shadow.visible = false
		return
	_shadow_t += delta / 13.0
	_shadow.visible = true
	var s: float = _shadow.get_meta(&"scale")
	var x: float = lerpf(-44.0, 44.0, _shadow_t) * _shadow_dir
	_shadow.transform = Transform3D(Basis(Vector3.UP, (0.0 if _shadow_dir > 0.0 else PI) + 0.10 * sin(_time * 0.8)).scaled(Vector3.ONE * s),
		Vector3(x, _set.cam.position.y - 1.5 + 2.0 * sin(_shadow_t * 5.0), -36.0))


# --- Noyés, griffes, racines -------------------------------------------------------------------------

## Silhouette noyée ; elle se tourne vers la ligne quand la lanterne arrive à sa hauteur.
func add_drowned(parent: Node3D, at: Vector3, s: float = 1.1) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = _rng.randf() * TAU
	parent.add_child(n)
	DecorModels.place(n, "presence", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
	var eyes := StandardMaterial3D.new()
	eyes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eyes.albedo_color = _pal.deep_glow_pale
	for q: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.016 * s
		ball.height = 0.032 * s
		ball.radial_segments = 8
		ball.rings = 4
		e.mesh = ball
		e.material_override = eyes
		e.position = Vector3(q * 0.052, 1.90, -0.30) * s
		e.scale = Vector3.ZERO
		n.add_child(e)
	n.set_meta(&"wake", 0.0)
	_drowned.append(n)


func _watch(n: Node3D, delta: float) -> void:
	var to: Vector3 = _set.hook.position - n.position
	var near: bool = absf(to.y + 1.0) < 6.0
	var wake: float = move_toward(float(n.get_meta(&"wake")), 1.0 if near else 0.0, delta * (0.8 if near else 0.4))
	n.set_meta(&"wake", wake)
	if near:
		n.rotation.y = rotate_toward(n.rotation.y, atan2(-to.x, -to.z), delta * 0.9)
	for i in [1, 2]:
		(n.get_child(i) as Node3D).scale = Vector3.ONE * smoothstep(0.5, 1.0, wake) * (1.0 if fposmod(_time * 0.21 + n.position.y, 1.0) > 0.04 else 0.0)


## Griffe du Guetteur : elle glisse hors de la paroi et s'arrête à portée de la ligne.
func add_claw(parent: Node3D, side: float, y: float, s: float, z: float = -1.6) -> void:
	var n := Node3D.new()
	parent.add_child(n)
	var m: ShaderMaterial = WatcherBody.fur(&"patte")
	m.set_shader_parameter(&"haze", 0.10)
	m.set_shader_parameter(&"low", -99999.0)
	m.set_shader_parameter(&"brightness", 2.2)
	var paw: MeshInstance3D = LowPolyShapes.make_instance(n, WatcherBody.mesh(&"patte"), Transform3D(Basis(Vector3.BACK,
		side * 0.5) * Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), false)
	paw.material_override = m
	_claws.append({"node": n, "side": side, "y": y, "z": z, "phase": _rng.randf() * TAU, "reach": 0.0, "wall": _set._half(y, z), "size": s})


## Racine ou tentacule vivante, plantée dans la paroi.
func add_root(parent: Node3D, side: float, y: float, length: float, r: float, k: int, tint: Color = Color.WHITE, z: float = -1.8) -> void:
	var path := PackedVector3Array()
	for i in 27:
		path.append(Vector3(0.0, 0.0, length * i / 26.0))
	var mi := MeshInstance3D.new()
	mi.mesh = DescentShapes.tube(path, r, r * 0.10, 10, 0.25)
	var l: DescentLayer = _set.layer(k)
	var m := ShaderMaterial.new()
	m.shader = TENTACLE
	m.set_shader_parameter(&"skin", load(DescentSet.TEXTURES + String(l.wall) + "_c.png"))
	m.set_shader_parameter(&"relief", load(DescentSet.TEXTURES + String(l.wall) + "_n.png"))
	m.set_shader_parameter(&"glow", l.glow)
	m.set_shader_parameter(&"glow_energy", l.glow_energy)
	m.set_shader_parameter(&"tint", tint)
	mi.material_override = m
	mi.extra_cull_margin = length
	mi.position = Vector3(side * (_set._half(y, z) + 0.8), y, z)
	mi.rotation = Vector3(_rng.randf_range(-0.25, 0.25), -side * PI * 0.5 + _rng.randf_range(-0.3, 0.3), 0.0)   # +Z local vers la ligne
	mi.set_instance_shader_parameter(&"seed", _rng.randf())
	mi.set_instance_shader_parameter(&"reach", 0.0)
	parent.add_child(mi)
	_roots.append({"node": mi, "reach": 0.0, "y": y})


# --- Moments -----------------------------------------------------------------------------------------

func reset(from: int) -> void:
	_biting = false
	_strike = 0.0
	_fear = 0.0
	_shadow_t = -1.0
	_met.clear()
	_met[from] = true
	_met[&"shadow"] = _rng.randi_range(1, 4)     # la zone où l'ombre passera, cette fois


## La ligne entre dans la zone `k`.
func enter(k: int) -> void:
	_fear = 1.0
	if not _met.has(k):
		_met[k] = true
		if k >= int(_met.get(&"shadow", 99)):
			_met[&"shadow"] = 99
			_pass_shadow()


## La ligne casse : ce qui guettait se jette dessus.
func strike() -> void:
	_strike = 1.0
	_fear = 1.0


func live(delta: float) -> void:
	_time += delta
	_fear = move_toward(_fear, 0.0, delta * 0.7)
	_strike = move_toward(_strike, 0.0, delta * 0.35)
	for d: Dictionary in _fish:
		if _biting and is_same(d, _boss):
			_lunge(delta)
		else:
			_swim(d, delta)
	for s: Dictionary in _schools:
		_school(s)
	for n: Node3D in _drowned:
		if n.is_visible_in_tree():
			_watch(n, delta)
	_move_shadow(delta)
	# Plus la casse menace, plus ce qui vit dans les parois se tend vers la ligne.
	var hunger: float = clampf(smoothstep(0.16, 0.42, _set.risk) + _strike * 1.2, 0.0, 1.0) * (1.0 - _set.panic)
	var hook: Vector3 = _set.hook.position
	for c: Dictionary in _claws:
		var near: float = smoothstep(8.0, 3.0, absf(float(c["y"]) - hook.y))
		c["reach"] = lerpf(float(c["reach"]), near * (0.25 + 0.75 * hunger), 1.0 - exp(-(2.0 + 6.0 * _strike) * delta))
		var reach: float = c["reach"]
		var node: Node3D = c["node"]
		var side: float = c["side"]
		var stop: float = 2.1 * float(c["size"]) + 0.5 - 0.9 * _strike
		var x: float = lerpf(float(c["wall"]) + 3.2 * float(c["size"]), stop, reach * (0.94 + 0.06 * sin(_time * 1.7 + float(c["phase"]))))
		node.visible = reach > 0.02
		var at := Vector3(side * x, float(c["y"]) + 0.25 * sin(_time * 0.9 + float(c["phase"])), c["z"])
		var to: Vector3 = Vector3(hook.x, lerpf(at.y, hook.y, 0.45 * reach), -0.4) - at
		node.transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP), at)
	for r: Dictionary in _roots:
		var close: float = smoothstep(8.5, 3.0, absf(float(r["y"]) - hook.y))
		r["reach"] = lerpf(float(r["reach"]), close * (0.35 + 0.65 * hunger), 1.0 - exp(-(1.6 + 6.0 * _strike) * delta))
		(r["node"] as MeshInstance3D).set_instance_shader_parameter(&"reach", r["reach"])
