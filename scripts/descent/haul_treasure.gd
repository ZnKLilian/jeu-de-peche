class_name HaulTreasure
extends Node3D
## Une chose arrachée au fond : elle crève la surface par à-coups, résiste au bout de la ligne, cède, s'écrase plus loin
## et reste à flotter. La scène (HaulShow) lui donne `lift` et `strain` ; le reste vit tout seul.

const DIR: String = "res://assets/models/tresors/"
const SHADER: Shader = preload("res://shaders/tresor.gdshader")
## Hauteur des modèles, et place de la prise au-dessus de leur milieu.
const TALL: float = 1.6
const TOP: float = 0.84

enum Mood { WAITING, HAULED, THROWN, ADRIFT, GONE }

var data: HaulTreasureData
var lift: float = 0.0                ## 0 : encore au fond, 1 : hors de l'eau
var strain: float = 0.0              ## 0 à 1 : tout près de céder
var mood: Mood = Mood.WAITING

var _body: Node3D
var _mesh: MeshInstance3D
var _hook: Node3D
var _light: OmniLight3D
var _base: Vector3
var _toward: Vector3                 ## vers le pêcheur
var _time: float = 0.0
var _seed: float = 0.0
var _broke: bool = false
var _lean: Vector3 = Vector3.ZERO
var _float_y: float = 0.0


## Lance le chargement en arrière-plan des modèles d'une échelle.
static func warm(ladder: HaulLadder) -> void:
	for s: HaulTreasureData in ladder.steps:
		for path: String in _files(s.model):
			ResourceLoader.load_threaded_request(path)


static func _files(model: StringName) -> PackedStringArray:
	var base: String = DIR + String(model)
	return [base + ".glb", base + ".webp", base + "_n.webp", base + "_m.webp"]


static func fetch(path: String) -> Resource:
	return ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE \
		else load(path)


## Matière d'un modèle de ce dossier.
static func matter(model: StringName, power: float, beat: float) -> ShaderMaterial:
	var f: PackedStringArray = _files(model)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"albedo_texture", fetch(f[1]))
	m.set_shader_parameter(&"normal_texture", fetch(f[2]))
	m.set_shader_parameter(&"matter_texture", fetch(f[3]))
	m.set_shader_parameter(&"glow_power", power)
	m.set_shader_parameter(&"glow_beat", beat)
	return m


static func mesh_of(model: StringName) -> Mesh:
	var root: Node = (fetch(_files(model)[0]) as PackedScene).instantiate()
	var mesh: Mesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	root.free()
	return mesh


## `at` : là où elle sort ; `toward` : direction du pêcheur, à plat.
func setup(d: HaulTreasureData, at: Vector3, toward: Vector3) -> void:
	data = d
	_base = at
	_toward = toward
	_seed = at.x * 1.7 + d.size
	_body = Node3D.new()
	add_child(_body)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = mesh_of(d.model)
	_mesh.material_override = matter(d.model, 1.6 + 0.10 * d.power, d.beat)
	_mesh.scale = Vector3.ONE * d.size / TALL
	_mesh.layers = 1 | HaulShow.LIT
	_body.add_child(_mesh)
	_hook = Node3D.new()
	_hook.position = Vector3(0.0, TOP * d.size / TALL, 0.0)
	_body.add_child(_hook)
	if d.power > 0.0:
		_light = OmniLight3D.new()
		_light.light_color = d.glow
		_light.omni_range = d.size * 2.4 + 3.0
		_light.light_specular = 0.2
		_light.position = Vector3(0.0, 0.0, -d.size * 0.42)
		_body.add_child(_light)
	basis = Basis.looking_at(toward, Vector3.UP)
	global_position = at - Vector3(0.0, d.size * 1.3, 0.0)
	visible = false


func hook_point() -> Vector3:
	return _hook.global_position


func middle() -> Vector3:
	return _body.global_position


func haul() -> void:
	visible = true
	mood = Mood.HAULED


## Elle cède : arrachée de la ligne, elle part s'écraser en `to`.
func give_way(to: Vector3) -> void:
	mood = Mood.THROWN
	var from: Vector3 = global_position
	var high: float = data.size * 0.45 + 1.2
	var time: float = 0.75 + 0.045 * data.size
	var spin := Vector3(randf_range(0.6, 1.3), randf_range(-0.7, 0.7), randf_range(-1.4, 1.4)) * (1.25 - data.size * 0.03)
	var turn: Vector3 = _body.rotation
	_float_y = -data.size * 0.20
	var down := Vector3(to.x, _float_y, to.z)
	var tw: Tween = create_tween()
	tw.tween_method(func(u: float) -> void:
		global_position = from.lerp(down, u) + Vector3(0.0, 4.0 * high * u * (1.0 - u), 0.0)
		_body.rotation = turn + spin * u
		if u > 0.86 and not _broke:
			_broke = true
			_crash(), 0.0, 1.0, time)
	tw.tween_callback(func() -> void:
		mood = Mood.ADRIFT
		_lean = _body.rotation)


func _crash() -> void:
	var at := Vector3(global_position.x, 0.02, global_position.z)
	HaulFx.crown(get_parent(), at, data.size * 0.42, data.size * 0.55, 1.2 + data.size * 0.03)
	Ripple.spawn(get_parent(), at, data.size * 1.8, 1.8, 0.94)
	AudioManager.play(&"eclabousse", minf(-8.0 + data.size * 0.6, 1.0), 0.06, clampf(1.25 - data.size * 0.04, 0.55, 1.25))


## Elle redescend d'où elle vient.
func sink(time: float = 1.1) -> void:
	if mood == Mood.GONE:
		return
	mood = Mood.GONE
	create_tween().tween_property(self, "global_position:y", global_position.y - data.size * 1.6, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Aspirée vers `to` : même les épaves reculent devant ce qui vient.
func swallow(to: Vector3, time: float) -> void:
	mood = Mood.GONE
	var from: Vector3 = global_position
	create_tween().tween_method(func(u: float) -> void:
		var p: Vector3 = from.lerp(to, u * u)
		global_position = Vector3(p.x, from.y - data.size * 1.7 * u * u * u, p.z)
		_body.rotation.y = _lean.y + 3.0 * u * u, 0.0, 1.0, time)


func _process(delta: float) -> void:
	_time += delta
	match mood:
		Mood.HAULED:
			var s: float = data.size
			# Elle colle, puis lâche d'un coup : jamais une montée régulière.
			var stick: float = lift + 0.035 * sin(lift * TAU * 3.0) * (1.0 - lift)
			global_position = _base + Vector3(0.0, lerpf(-s * 1.25, s * 0.43, stick), 0.0)
			var shiver: float = strain * strain
			_body.rotation = Vector3(-0.12 * strain + data.sway * 0.6 * sin(_time * 1.9 + _seed), data.spin * TAU * _time + 0.25 * sin(_time * 0.8 + _seed),
				data.sway * sin(_time * 2.4 + _seed * 2.0)) + Vector3(sin(_time * 61.0), 0.0, sin(_time * 53.0)) * 0.012 * shiver
			_mesh.set_instance_shader_parameter(&"strain", strain)
		Mood.ADRIFT:
			var calm: float = 1.0 / (1.0 + data.size * 0.08)
			global_position.y = _float_y + 0.10 * data.size * calm * sin(_time * 0.9 + _seed)
			_body.rotation = _lean + Vector3(0.05 * sin(_time * 0.7 + _seed), 0.02 * _time * calm, 0.06 * sin(_time * 0.9 + _seed * 1.3)) * calm
	if _light != null:
		var pulse: float = 1.0 - data.beat * (0.5 - 0.5 * sin(_time * 3.4 + 1.2 * sin(_time * 3.4)))
		_light.light_energy = data.power * 0.5 * pulse * (1.0 + strain) * smoothstep(-data.size, 0.0, global_position.y) * (0.35 if mood == Mood.ADRIFT else 1.0)
