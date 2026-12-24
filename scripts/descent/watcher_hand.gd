class_name WatcherHand
extends Node3D
## La main du Guetteur, dernier degré de chance. Elle ne descend plus du ciel : elle est sous l'eau, depuis le début.
## Cinq doigts trop longs, des griffes, de vieilles lignes prises dans le poil, et un œil dans la paume.
## Modèles : tools/tresors/main_guetteur.py. Repère : doigts vers +Y, paume vers -Z.

## Attaches et inclinaison des doigts (mêmes cotes que main_guetteur.py), pouce en dernier.
const ROOTS: Array[Vector3] = [Vector3(-0.44, 0.47, 0.0), Vector3(-0.155, 0.57, 0.0), Vector3(0.15, 0.56, 0.0), Vector3(0.43, 0.44, 0.0),
	Vector3(-0.68, -0.02, -0.02)]
const FAN: Array[float] = [0.20, 0.05, -0.07, -0.24, 0.85]
const REACH: Array[float] = [0.94, 1.08, 1.04, 0.86, 0.80]
const LENGTHS: Array[float] = [0.56, 0.44, 0.36]
const EYE_AT := Vector3(0.0, -0.02, -0.135)

var curl: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]   ## 0 : tendus, 1 : refermés sur la proie
var spread: float = 1.0
var open: float = 0.0                                  ## paupières de la paume
var stare := Vector3.ZERO                              ## point que l'œil regarde (monde)
var tremble: float = 0.0

var _joints: Array = []
var _lids: Array[Node3D] = []
var _globe: Node3D
var _light: OmniLight3D
var _fill: OmniLight3D
var _time: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _dart: Vector2 = Vector2.ZERO
var _dart_left: float = 0.0


static func warm() -> void:
	for id: String in ["main_paume", "main_phalange_0", "main_phalange_1", "main_phalange_2", "main_paupiere_h", "main_paupiere_b", "main_globe"]:
		for path: String in HaulTreasure._files(StringName(id)):
			ResourceLoader.load_threaded_request(path)
	ResourceLoader.load_threaded_request(HaulTreasure.DIR + "main_poils.glb")


## `size` : largeur de la paume (m).
func setup(size: float) -> void:
	var pal: Palette = Palette.get_default()
	var hair: Dictionary = {}
	var root: Node = (HaulTreasure.fetch(HaulTreasure.DIR + "main_poils.glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		hair[String(mi.name).trim_prefix("maille_")] = mi.mesh
	root.free()
	var fur: ShaderMaterial = (load("res://materials/pecheur/poils.tres") as ShaderMaterial).duplicate()
	fur.set_shader_parameter(&"night_lift", pal.dread_ambient)
	scale = Vector3.ONE * size
	_piece(self, "main_paume", hair, fur)
	for k in ROOTS.size():
		var chain: Array[Node3D] = []
		var at: Node3D = _node(self, ROOTS[k])
		for j in 3:
			var part: Node3D = _node(at, Vector3.ZERO)
			part.scale = Vector3(1.0 if k < 4 else 1.12, REACH[k], 1.0 if k < 4 else 1.12)
			_piece(part, "main_phalange_%d" % j, hair, fur)
			chain.append(at)
			if j < 2:
				at = _node(at, Vector3(0.0, LENGTHS[j] * REACH[k], 0.0))
		_joints.append(chain)
	var socket: Node3D = _node(self, EYE_AT)
	_globe = _node(socket, Vector3.ZERO)
	_piece(_globe, "main_globe", hair, fur, 3.4)
	for id: String in ["main_paupiere_h", "main_paupiere_b"]:
		var lid: Node3D = _node(socket, Vector3.ZERO)
		_piece(lid, id, hair, fur)
		_lids.append(lid)
	_light = OmniLight3D.new()
	_light.light_color = pal.watcher_beam
	_light.omni_range = size * 4.2
	_light.position = EYE_AT + Vector3(0.0, 0.0, -0.75)
	_light.light_energy = 0.0
	_light.light_volumetric_fog_energy = 0.25
	add_child(_light)
	_fill = OmniLight3D.new()
	_fill.light_color = pal.dread_moon
	_fill.omni_range = size * 4.5
	_fill.light_energy = 5.0
	_fill.position = Vector3(1.4, 1.7, -1.6)
	add_child(_fill)
	_pose()


func eye_point() -> Vector3:
	return _globe.global_position


## Bout d'un doigt (monde).
func tip(k: int) -> Vector3:
	return (_joints[k][2] as Node3D).global_transform * Vector3(0.0, LENGTHS[2] * REACH[k] + 0.45, -0.2)


func _piece(parent: Node3D, id: String, hair: Dictionary, fur: Material, glow: float = 2.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = HaulTreasure.mesh_of(StringName(id))
	mi.material_override = HaulTreasure.matter(StringName(id), glow, 0.15)
	parent.add_child(mi)
	if hair.has(id):
		var h := MeshInstance3D.new()
		h.mesh = hair[id]
		h.material_override = fur
		parent.add_child(h)


func _process(delta: float) -> void:
	_time += delta
	_dart_left -= delta
	if _dart_left <= 0.0:
		_dart = Vector2(randf_range(-0.05, 0.05), randf_range(-0.04, 0.04))
		_dart_left = randf_range(0.25, 1.1)
	_pose()


func _pose() -> void:
	for k in _joints.size():
		var c: float = curl[k]
		var alive: float = 0.03 * sin(_time * (0.7 + 0.11 * k) + k * 1.7) + tremble * 0.02 * sin(_time * 47.0 + k)
		# Le doigt se referme par le bout d'abord, comme une patte qui griffe.
		var bend: Array[float] = [lerpf(0.10, 0.95, c) + alive, lerpf(0.16, 1.15, minf(c * 1.25, 1.0)) + alive * 1.5, lerpf(0.10, 0.85, minf(c * 1.5,
			1.0)) + alive * 2.0]
		for j in 3:
			var b := Basis(Vector3.RIGHT, -bend[j])
			if j == 0:
				b = Basis(Vector3.BACK, FAN[k] * spread) * (Basis(Vector3.UP, -0.7 * c) if k == 4 else Basis.IDENTITY) * b
			(_joints[k][j] as Node3D).basis = b
	var lid: float = open * 1.02
	_lids[0].rotation.x = lid * 0.95 + 0.02 * sin(_time * 3.0)
	_lids[1].rotation.x = -lid * 0.75
	if stare != Vector3.ZERO and is_inside_tree():
		var to: Vector3 = (_globe.get_parent() as Node3D).global_transform.affine_inverse() * stare
		var want := Vector2(atan2(to.y, -to.z), atan2(-to.x, -to.z)).clampf(-0.5, 0.5) + _dart
		_look = _look.lerp(want, 0.16)
	_globe.rotation = Vector3(_look.x, _look.y, 0.0)
	if _light != null:
		_light.light_energy = open * (9.0 + 2.5 * sin(_time * 5.1))


static func _node(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n
