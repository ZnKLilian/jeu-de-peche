class_name WatcherBody
extends Node3D
## Le corps du Guetteur : un ours, presque. Modèle `assets/models/guetteur.glb` (tools/blockbench/guetteur.py),
## dressé derrière les montagnes, toujours à la même distance de la caméra : il ne se rapproche jamais quand on
## marche. `SkyWatcher` décide de sa place, de sa hauteur et de ses yeux ; ici on l'anime.

const DISTANCE: float = 520.0        ## du joueur au Guetteur (m), derrière toutes les crêtes
const HEAD: float = 0.056            ## rayon de sa tête, vu du joueur (radians)
const SCENE: PackedScene = preload("res://assets/models/guetteur.glb")
const SHADER: Shader = preload("res://shaders/watcher.gdshader")
const EYE_SHADER: Shader = preload("res://shaders/watcher_eye.gdshader")
const PAW_SPREAD: float = 0.25       ## écart des pattes sur la crête (radians)
## Yeux, dans l'ordre où ils s'ouvrent : os, place, direction, taille (donnés par guetteur.py). Les deux premiers
## sont ceux d'un ours.
const EYES: Array = [
	[&"tete", Vector3(-0.293, 0.117, -0.855), Vector3(-0.359, -0.027, -0.933), 0.155],
	[&"tete", Vector3(0.297, 0.117, -0.863), Vector3(0.108, -0.075, -0.991), 0.155],
	[&"tete", Vector3(-0.075, 0.438, -0.921), Vector3(0.076, 0.370, -0.926), 0.1],
	[&"tete", Vector3(0.184, 0.474, -0.875), Vector3(-0.005, 0.304, -0.953), 0.075],
	[&"tete", Vector3(-0.307, 0.416, -0.903), Vector3(-0.151, 0.292, -0.944), 0.085],
	[&"corps", Vector3(-0.688, -1.712, 0.048), Vector3(-0.265, -0.020, -0.964), 0.17],
	[&"tete", Vector3(0.470, 0.278, -0.879), Vector3(0.138, -0.235, -0.962), 0.07],
	[&"corps", Vector3(0.498, -1.926, -0.039), Vector3(0.214, -0.022, -0.977), 0.21],
	[&"tete", Vector3(-0.467, 0.206, -0.814), Vector3(-0.141, -0.202, -0.969), 0.06],
	[&"tete", Vector3(0.030, 0.563, -0.770), Vector3(0.054, 0.305, -0.951), 0.065],
	[&"corps", Vector3(1.355, -2.138, 0.218), Vector3(-0.019, 0.207, -0.978), 0.19],
	[&"corps", Vector3(-1.381, -2.195, 0.122), Vector3(-0.050, 0.230, -0.972), 0.22],
	[&"tete", Vector3(-0.434, -0.099, -0.845), Vector3(-0.437, -0.046, -0.898), 0.065],
	[&"tete", Vector3(0.440, -0.064, -0.879), Vector3(0.303, 0.085, -0.949), 0.075],
	[&"corps", Vector3(-0.305, -2.205, -0.067), Vector3(-0.015, 0.034, -0.999), 0.18],
	[&"corps", Vector3(1.058, -2.378, 0.048), Vector3(0.073, 0.172, -0.982), 0.15],
	[&"corps", Vector3(-1.116, -2.517, -0.007), Vector3(0.010, 0.108, -0.994), 0.13],
	[&"tete", Vector3(0.274, 0.563, -0.759), Vector3(0.270, 0.311, -0.911), 0.05],
	[&"tete", Vector3(-0.172, 0.577, -0.736), Vector3(-0.006, 0.375, -0.927), 0.055],
	[&"corps", Vector3(0.248, -2.462, -0.071), Vector3(0.071, 0.048, -0.996), 0.12],
	[&"corps", Vector3(-1.721, -2.020, 0.259), Vector3(0.062, 0.244, -0.968), 0.14],
	[&"corps", Vector3(1.745, -1.971, 0.273), Vector3(-0.097, 0.532, -0.841), 0.13],
	[&"corps", Vector3(-0.594, -1.262, -0.067), Vector3(-0.202, -0.045, -0.978), 0.12],
	[&"corps", Vector3(0.634, -1.409, 0.013), Vector3(0.213, -0.026, -0.977), 0.14],
	[&"corps", Vector3(-0.688, -2.148, 0.029), Vector3(-0.081, 0.088, -0.993), 0.1],
	[&"corps", Vector3(0.692, -2.154, 0.056), Vector3(0.098, 0.019, -0.995), 0.11],
]

static var _meshes: Dictionary = {}

var zone: PondZone
var _head: Node3D
var _jaw: Node3D
var _torso: Node3D
var _paws: Array[Node3D] = []
var _materials: Array[ShaderMaterial] = []
var _eye_materials: Array[ShaderMaterial] = []
var _ridge: float = 0.1              ## hauteur de la crête devant lui (radians)
var _paw_ridge: Array[float] = [0.1, 0.1]
var _ridge_wait: float = 0.0
var _fresh: bool = true
var _time: float = 0.0
var _turn: Vector2 = Vector2.ZERO


static func mesh(bone: StringName) -> Mesh:
	if _meshes.is_empty():
		var root: Node = SCENE.instantiate()
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			_meshes[StringName(String(mi.name).trim_prefix("maille_"))] = mi.mesh
		root.free()
	return _meshes[bone]


## Matière du poil pour l'os `bone` : elle connaît ses yeux, dont la lueur rougit les poils voisins.
static func fur(bone: StringName) -> ShaderMaterial:
	var pal: Palette = Palette.get_default()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo_texture", load("res://assets/models/guetteur.png"))
	m.set_shader_parameter(&"glow_color", pal.watcher_beam)
	m.set_shader_parameter(&"haze_color", pal.dread_horizon)
	m.set_shader_parameter(&"moon_color", pal.dread_moon)
	var list: Array[Vector4] = []
	for i in EYES.size():
		if EYES[i][0] == bone:
			var p: Vector3 = EYES[i][1]
			list.append(Vector4(p.x, p.y, p.z, float(i)))
	while list.size() < 13:
		list.append(Vector4(0.0, 0.0, 0.0, -1.0))
	m.set_shader_parameter(&"eyes", list)
	return m


func _ready() -> void:
	top_level = true
	var s: float = DISTANCE * HEAD
	scale = Vector3.ONE * s
	_torso = _part(self, &"corps", &"corps")
	_head = _part(self, &"tete", &"tete")
	_head.scale = Vector3.ONE * 1.18
	_jaw = _part(_head, &"machoire", &"machoire")
	_jaw.position = Vector3(0.0, -0.42, -0.20)
	for sx: float in [-1.0, 1.0]:
		var paw := Node3D.new()
		paw.top_level = true
		add_child(paw)
		var mi: MeshInstance3D = _part(paw, &"patte", &"patte")
		mi.scale = Vector3(sx, 1.0, 1.0)
		(mi.material_override as ShaderMaterial).set_shader_parameter(&"mirror", sx)
		paw.set_meta(&"side", sx)
		_paws.append(paw)
	_add_eyes(_torso, &"corps")
	_add_eyes(_head, &"tete")
	_grow_trees()


func _part(parent: Node3D, bone: StringName, eyes_of: StringName) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(bone)
	var m: ShaderMaterial = fur(eyes_of)
	_materials.append(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_eyes(parent: Node3D, bone: StringName) -> void:
	var own: Array = range(EYES.size()).filter(func(i: int) -> bool: return EYES[i][0] == bone)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 6.4   # le globe a pour rayon 1 dans ce carré ; le reste est sa lueur
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = own.size()
	for k in own.size():
		var e: Array = EYES[own[k]]
		var out: Vector3 = e[2]
		var b: Basis = Basis.looking_at(-out, Vector3.UP).scaled(Vector3.ONE * float(e[3]))
		mm.set_instance_transform(k, Transform3D(b, (e[1] as Vector3) + out * 0.05))
		mm.set_instance_custom_data(k, Color(float(own[k]), fposmod(own[k] * 0.618 + 0.21, 1.0), 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = EYE_SHADER
	m.set_shader_parameter(&"iris", Palette.get_default().watcher_beam)
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	_eye_materials.append(m)


## Des arbres ont poussé dans son poil : ils donnent l'échelle.
func _grow_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for k in 11:
		var hump: bool = k < 5
		var c: Vector3 = Vector3(0.25, -1.30, 2.3) if hump else Vector3(3.1 * (-1.0 if k % 2 else 1.0), -2.55, 1.3)
		var r: Vector3 = Vector3(2.0, 1.6, 1.5) if hump else Vector3(1.55, 1.35, 1.35)
		var a: float = rng.randf_range(-0.75, 0.75)
		var at: Vector3 = c + Vector3(sin(a) * r.x, cos(a) * r.y - 0.12, rng.randf_range(-0.5, 0.1))
		var id: String = "sapin_%d_loin" % (k % 3) if k % 3 else "arbre_mort_%d" % (k % 2)
		DecorModels.place(_torso, id, Transform3D((Basis(Vector3.BACK, -a * 0.5) * Basis(Vector3.UP, rng.randf() * TAU)).scaled(
			Vector3.ONE * rng.randf_range(0.055, 0.085)), at)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Position (monde) d'un des deux grands yeux : les regards en partent.
func eye_world(i: int) -> Vector3:
	return _head.global_transform * (EYES[i][1] as Vector3)


## Place et anime le Guetteur. `w` : l'état calculé par SkyWatcher ; `eye` : position de la caméra du jeu.
func apply(w: Dictionary, eye: Vector3, rig: LightingRig, delta: float) -> void:
	_time += delta
	var dir: Vector2 = (w["dir"] as Vector2).normalized()
	var rise: float = w["rise"]
	var agitation: float = w["agitation"]
	_measure_ridge(dir, eye, delta)
	# Caché : la tête passe tout entière sous la crête ; les pattes lâchent en dernier, et la reprennent en premier.
	var hidden: float = w["hidden"]
	var letting_go: float = smoothstep(0.35, 1.0, hidden)
	visible = hidden < 0.999
	var up: float = _ridge - HEAD * 3.6 * hidden + lerpf(0.006, 0.062, smoothstep(0.0, 1.0, rise)) + 0.004 * sin(_time * 0.31)
	var yaw: float = 0.010 * sin(_time * 0.13)
	global_position = _at(dir, yaw, up, eye, DISTANCE)
	var facing := Basis.looking_at(Vector3(-dir.x, 0.0, -dir.y), Vector3.UP)
	global_basis = facing.scaled(Vector3.ONE * DISTANCE * HEAD)
	# Souffle lent ; la tête suit le regard avec un temps de retard et penche, comme un animal qui écoute.
	var breath: float = sin(_time * 0.55)
	_torso.scale = Vector3(1.0 + 0.012 * breath, 1.0 + 0.020 * breath, 1.0 + 0.015 * breath)
	_turn = _turn.lerp(w["gaze"], 1.0 - exp(-0.9 * delta))
	_head.rotation = Vector3(-0.06 + _turn.y * 0.16 + 0.012 * breath, _turn.x * 0.30, 0.10 * sin(_time * 0.17) + 0.03 * sin(_time * 7.0) * agitation)
	_head.position.y = 0.035 * breath
	_jaw.rotation.x = -(0.02 + 0.05 * maxf(breath, 0.0) + 0.42 * smoothstep(0.35, 1.0, agitation) + 0.05 * agitation * sin(_time * 5.0))
	for i in 2:
		var paw: Node3D = _paws[i]
		var sx: float = paw.get_meta(&"side")
		var grip: float = 0.5 + 0.5 * sin(_time * 0.21 + i * 2.0)
		var spot: Vector3 = _at(dir, sx * -PAW_SPREAD, _paw_ridge[i] - 0.013 + 0.010 * rise + 0.002 * grip - HEAD * 1.5 * letting_go, eye, DISTANCE - 25.0)
		var to: Vector3 = eye - spot
		paw.global_transform = Transform3D(Basis.looking_at(Vector3(to.x, 0.0, to.z).normalized(), Vector3.UP)
			* Basis(Vector3.RIGHT, 0.06 - 0.07 * grip) * Basis.from_scale(Vector3.ONE * DISTANCE * HEAD * 0.86), spot)
	var fill: float = 2.0 + (EYES.size() - 2) * clampf((float(w["eyes"]) - 2.0) / 6.0, 0.0, 1.0)
	var low: float = eye.y + tan(_ridge) * DISTANCE
	for m: ShaderMaterial in _materials:
		m.set_shader_parameter(&"eye_fill", fill)
		m.set_shader_parameter(&"eye_open", w["open"])
		m.set_shader_parameter(&"low", low)
		m.set_shader_parameter(&"haze_color", rig.horizon)
		m.set_shader_parameter(&"dim", 1.0 - rig.dim())
	for m: ShaderMaterial in _eye_materials:
		m.set_shader_parameter(&"eye_fill", fill)
		m.set_shader_parameter(&"eye_open", w["open"])
		m.set_shader_parameter(&"agitation", agitation)
		m.set_shader_parameter(&"gaze", w["gaze"])
		m.set_shader_parameter(&"dim", 1.0 - rig.dim())


## Point vu depuis `eye`, à `yaw` (vers la droite) de `dir` et à la hauteur `height` (radians), à `d` mètres.
static func _at(dir: Vector2, yaw: float, height: float, eye: Vector3, d: float) -> Vector3:
	var h: Vector2 = dir * cos(yaw) + Vector2(-dir.y, dir.x) * sin(yaw)
	return eye + Vector3(h.x, tan(height), h.y) * d


## Hauteur des montagnes devant lui : il se tient toujours juste derrière la crête, où que soit le joueur.
func _measure_ridge(dir: Vector2, eye: Vector3, delta: float) -> void:
	_ridge_wait -= delta
	if zone == null or _ridge_wait > 0.0:
		return
	_ridge_wait = 0.3
	var w: float = 1.0 if _fresh else 0.25
	_fresh = false
	_ridge = lerpf(_ridge, (_crest(dir, -0.09, eye) + _crest(dir, 0.0, eye) + _crest(dir, 0.09, eye)) / 3.0, w)
	for i in 2:
		_paw_ridge[i] = lerpf(_paw_ridge[i], _crest(dir, float(_paws[i].get_meta(&"side")) * -PAW_SPREAD, eye), w)


func _crest(dir: Vector2, yaw: float, eye: Vector3) -> float:
	var best: float = 0.0
	for k in range(5, 30):
		var p: Vector3 = _at(dir, yaw, 0.0, eye, k * 14.0)
		best = maxf(best, atan((zone.ground_height(Vector2(p.x, p.z)) - eye.y) / (k * 14.0)))
	return best
