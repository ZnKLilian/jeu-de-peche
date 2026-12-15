class_name DashFX
extends Node3D
## Effets de la course ninja : traits de vitesse à l'écran, onde de choc au départ, traînées derrière les mains,
## poussière sous les pieds et souffle du vent. Tout suit `PlayerController.ninja` (0 à 1).

const PUFFS: int = 28
const PUFF_LIFE: float = 0.55
const TRAIL_LIFE: float = 0.3
const TRAIL_WIDTH: float = 0.045
const RING_TIME: float = 0.45

static var _puff_mesh: ArrayMesh

var player: PlayerController
var fisher: Fisher
## Calque des traits de vitesse, à placer sous l'interface.
var lines: ColorRect

var _lines_mat: ShaderMaterial
var _power: float = 0.0
var _ring: float = 1.0
var _armed: bool = true
var _puffs: Array[MeshInstance3D] = []
var _puff_vel: PackedVector3Array = PackedVector3Array()
var _puff_age: PackedFloat32Array = PackedFloat32Array()
var _puff_size: PackedFloat32Array = PackedFloat32Array()
var _next_puff: int = 0
var _trail_mesh := ImmediateMesh.new()
## Par main : positions (monde), de la plus ancienne à la plus récente, et leur âge.
var _trail_points: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _trail_ages: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _rng := RandomNumberGenerator.new()


func setup(p: PlayerController, f: Fisher) -> void:
	player = p
	fisher = f
	fisher.footstep.connect(_on_footstep)


func _init() -> void:
	_lines_mat = ShaderMaterial.new()
	_lines_mat.shader = preload("res://shaders/speed_lines.gdshader")
	_lines_mat.set_shader_parameter(&"tint", Palette.get_default().foam)
	lines = ColorRect.new()
	lines.material = _lines_mat
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.visible = false


func _ready() -> void:
	if _puff_mesh == null:
		var b := LowPolyMesh.new()
		var dust: Color = Palette.get_default().sand.lerp(Palette.get_default().foam, 0.55)
		LowPolyShapes.blob(b, Vector3.ZERO, Vector3.ONE, 0, dust, null, 0.0, 0.0)
		_puff_mesh = b.commit(LowPolyShapes.MATTE)
	for i in PUFFS:
		var mi := MeshInstance3D.new()
		mi.mesh = _puff_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_puffs.append(mi)
		_puff_vel.append(Vector3.ZERO)
		_puff_age.append(PUFF_LIFE)
		_puff_size.append(0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	var trail := MeshInstance3D.new()
	trail.mesh = _trail_mesh
	trail.material_override = mat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)


func _process(delta: float) -> void:
	if player == null:
		return
	var goal: float = player.ninja
	if _armed and goal > 0.05:
		_armed = false
		_burst()
	elif goal < 0.02:
		_armed = true
	_power = AnimMath.damp(_power, goal, 9.0, delta)
	_ring = minf(_ring + delta / RING_TIME, 1.0)
	AudioManager.rush = _power
	_update_lines()
	_update_puffs(delta)
	_update_trails(delta)


## Déclenchement : souffle, onde à l'écran et couronne de poussière.
func _burst() -> void:
	AudioManager.play(&"ruee", -3.0, 0.05)
	if not GameOptions.reduce_flashes:
		_ring = 0.0
	for i in 12:
		var a: float = TAU * i / 12.0
		var out := Vector3(cos(a), 0.0, sin(a))
		_puff(fisher.global_position + out * 0.25, out * 3.2 + Vector3(0.0, 0.6, 0.0), 0.2)


func _on_footstep(_run: float, _strength: float) -> void:
	if player.ninja < 0.4:
		return
	var back: Vector3 = fisher.global_basis.z.normalized()
	for i in 2:
		var side: Vector3 = fisher.global_basis.x.normalized() * _rng.randf_range(-0.8, 0.8)
		_puff(fisher.global_position + back * 0.35 + side * 0.15, back * _rng.randf_range(1.0, 2.4) + side
			+ Vector3(0.0, _rng.randf_range(0.6, 1.3), 0.0), _rng.randf_range(0.1, 0.19))


func _puff(at: Vector3, velocity: Vector3, size: float) -> void:
	var i: int = _next_puff
	_next_puff = (_next_puff + 1) % PUFFS
	_puff_vel[i] = velocity
	_puff_age[i] = 0.0
	_puff_size[i] = size
	_puffs[i].global_position = at + Vector3(0.0, 0.08, 0.0)
	_puffs[i].rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0)
	_puffs[i].scale = Vector3.ONE * 0.01
	_puffs[i].visible = true


func _update_puffs(delta: float) -> void:
	for i in PUFFS:
		if not _puffs[i].visible:
			continue
		_puff_age[i] += delta
		var t: float = _puff_age[i] / PUFF_LIFE
		if t >= 1.0:
			_puffs[i].visible = false
			continue
		_puff_vel[i] = _puff_vel[i] * exp(-4.0 * delta)
		_puffs[i].global_position += _puff_vel[i] * delta
		# Gonfle vite, puis se résorbe.
		_puffs[i].scale = Vector3.ONE * maxf(_puff_size[i] * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.45, 1.0, t)), 0.001)


func _update_lines() -> void:
	lines.visible = _power > 0.01 or _ring < 1.0
	if not lines.visible:
		return
	var calm: bool = GameOptions.reduce_flashes
	_lines_mat.set_shader_parameter(&"power", _power * (0.45 if calm else 1.0))
	_lines_mat.set_shader_parameter(&"flicker", 3.0 if calm else 16.0)
	_lines_mat.set_shader_parameter(&"ring", _ring)
	_lines_mat.set_shader_parameter(&"aspect", lines.size.x / maxf(lines.size.y, 1.0))


## Deux rubans qui s'effilent derrière les mains (inutiles à la 1re personne).
func _update_trails(delta: float) -> void:
	_trail_mesh.clear_surfaces()
	var drawing: bool = _power > 0.3 and not player.first_person
	var tint: Color = Palette.get_default().accent.lerp(Palette.get_default().foam, 0.35)
	for h in 2:
		var points: PackedVector3Array = _trail_points[h]
		var ages: PackedFloat32Array = _trail_ages[h]
		for i in ages.size():
			ages[i] += delta
		while ages.size() > 0 and ages[0] > TRAIL_LIFE:
			ages.remove_at(0)
			points.remove_at(0)
		if drawing:
			var hand: Vector3 = fisher.hand_position(h)
			if points.size() > 0 and points[points.size() - 1].distance_to(hand) > 2.5:  # déplacé d'un coup
				points.clear()
				ages.clear()
			points.append(hand)
			ages.append(0.0)
		_trail_points[h] = points
		_trail_ages[h] = ages
		if points.size() < 2:
			continue
		_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in points.size():
			var k: float = 1.0 - ages[i] / TRAIL_LIFE
			var half := Vector3(0.0, TRAIL_WIDTH * k, 0.0)
			for corner: Vector3 in [half, -half]:
				_trail_mesh.surface_set_color(Color(tint, 0.75 * k))
				_trail_mesh.surface_add_vertex(points[i] + corner)
		_trail_mesh.surface_end()
