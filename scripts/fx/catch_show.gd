class_name CatchShow
extends Node3D
## Mise en scène d'une belle prise, de plus en plus ample selon le rang (cahier des charges) :
## Rare : gerbe d'éclats ; Épique : ralenti, zoom et traînée ; Légendaire : colonne de lumière, ciel assombri ;
## Mythique et au-delà : la caméra tourne autour du pêcheur, des ondes parcourent toute l'eau.
## `drive()` est appelé à chaque image pendant la présentation, puis `release()` rend tout à la normale.

const RARE: int = 2
const EPIC: int = 3
const LEGENDARY: int = 4
const MYTHIC: int = 5

const SLOW: float = 0.35              ## vitesse du temps au plus fort du ralenti
const ZOOM_DEG: float = 7.0
const ORBIT_DEG: float = 110.0
const COLUMN_HEIGHT: float = 30.0

const COLUMN_CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
uniform float strength = 0.0;
varying float height01;
void vertex() { height01 = VERTEX.y / 30.0 + 0.5; }
void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	ALBEDO = mix(tint.rgb, vec3(1.0), 0.2 * facing);
	ALPHA = strength * facing * facing * smoothstep(0.0, 0.02, height01) * (1.0 - smoothstep(0.35, 1.0, height01));
}"

static var _column_shader: Shader

## Lus par la scène principale pour la caméra de pêche (radians et degrés).
var orbit: float = 0.0
var zoom: float = 0.0

var _rank: int = RARE
var _color: Color
var _column: MeshInstance3D
var _column_mat: ShaderMaterial
var _trail: CPUParticles3D
var _glitter: CPUParticles3D
var _rig: LightingRig
var _amount: float = 0.0       ## présence de la lumière, de 0 à 1
var _waves: int = 0
var _burst_done: bool = false
var _released: bool = false
var _gentle: bool = false


static func spawn(parent: Node, rank: int, color: Color, water_at: Vector3) -> CatchShow:
	var s := CatchShow.new()
	s._rank = clampi(rank, RARE, MYTHIC)
	s._color = color
	s._gentle = GameOptions.reduce_flashes
	parent.add_child(s)
	s.global_position = Vector3(water_at.x, 0.0, water_at.z)
	s._build()
	return s


func _build() -> void:
	_rig = get_tree().get_first_node_in_group(&"eclairage") as LightingRig
	if _rank >= EPIC:
		AudioManager.play(&"ralenti", -4.0, 0.0)
		_trail = _particles(60, 0.03, 0.9)
		_trail.spread = 180.0
		_trail.initial_velocity_min = 0.05
		_trail.initial_velocity_max = 0.25
		add_child(_trail)
		_glitter = _particles(26, 0.012, 1.6)
		_glitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_glitter.emission_sphere_radius = 0.45
		_glitter.direction = Vector3.UP
		_glitter.spread = 25.0
		_glitter.initial_velocity_min = 0.06
		_glitter.initial_velocity_max = 0.2
		add_child(_glitter)
	if _rank >= LEGENDARY:
		if _column_shader == null:
			_column_shader = Shader.new()
			_column_shader.code = COLUMN_CODE
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.0
		mesh.bottom_radius = 0.8
		mesh.height = COLUMN_HEIGHT
		mesh.radial_segments = 24
		mesh.rings = 6
		mesh.cap_top = false
		mesh.cap_bottom = false
		_column_mat = ShaderMaterial.new()
		_column_mat.shader = _column_shader
		_column_mat.set_shader_parameter("tint", _color.lightened(0.08))
		_column = MeshInstance3D.new()
		_column.mesh = mesh
		_column.material_override = _column_mat
		_column.position.y = COLUMN_HEIGHT * 0.5
		_column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_column)


## `t` : temps de la présentation ; `jump` : durée du saut ; `hold_end` : fin de la présentation.
func drive(t: float, jump: float, hold_end: float, fish_at: Vector3, delta: float) -> void:
	if _released:
		return
	var jumping: bool = t < jump
	if _trail != null:
		_trail.global_position = fish_at
		_trail.emitting = jumping
		_glitter.global_position = fish_at
		_glitter.emitting = not jumping
	if not jumping and not _burst_done:
		_burst_done = true
		_burst(fish_at)
	if _rank >= EPIC:
		var slow: bool = t > jump * 0.2 and t < jump * 0.8
		var real: float = delta / maxf(Engine.time_scale, 0.05)
		Engine.time_scale = move_toward(Engine.time_scale, SLOW if slow else 1.0, real * 4.0)
		zoom = AnimMath.damp(zoom, ZOOM_DEG, 3.0, real)
	if _rank >= LEGENDARY:
		_set_light(move_toward(_amount, 1.0, delta * 1.6))
	if _rank >= MYTHIC:
		orbit = deg_to_rad(ORBIT_DEG) * smoothstep(0.0, 1.0, sin(PI * clampf((t - 0.3) / (hold_end - 0.3), 0.0, 1.0)))
		if t > 0.2 + _waves * 0.7 and _waves < 6:
			_waves += 1
			Ripple.spawn(get_parent(), global_position + Vector3(0.0, 0.05, 0.0), 16.0, 3.4, 0.985)


## Fin (ou passée d'un clic) : le temps, la lumière et la caméra reviennent en douceur.
func release() -> void:
	if _released:
		return
	_released = true
	Engine.time_scale = 1.0
	for p: CPUParticles3D in [_trail, _glitter]:
		if p != null:
			p.emitting = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "zoom", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "orbit", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(_set_light, _amount, 0.0, 0.7)
	tw.chain().tween_interval(1.6)  # les derniers éclats s'éteignent
	tw.chain().tween_callback(queue_free)


func _exit_tree() -> void:
	if not _released:
		Engine.time_scale = 1.0
	if _rig != null and is_instance_valid(_rig) and _amount > 0.0:
		_rig.set_dim(0.0)


func _set_light(amount: float) -> void:
	_amount = amount
	if _rank < LEGENDARY:
		return
	var k: float = 0.4 if _gentle else 1.0
	_column_mat.set_shader_parameter("strength", 0.62 * k * amount)
	_column.scale = Vector3(lerpf(0.25, 1.0, amount), 1.0, lerpf(0.25, 1.0, amount))
	if _rig != null:
		_rig.set_dim(amount * k * 0.6)


func _burst(at: Vector3) -> void:
	var p := _particles(22 + 14 * (_rank - RARE), 0.018, 1.1)
	p.one_shot = true
	p.explosiveness = 0.95
	p.spread = 180.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0.0, -1.2, 0.0)
	p.damping_min = 0.6
	p.damping_max = 1.2
	add_child(p)
	p.global_position = at
	p.emitting = true


## Petits éclats à facettes, mats, à la couleur du rang.
func _particles(amount: int, size: float, lifetime: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.angle_max = 360.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 0.8))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	var tints := Gradient.new()
	tints.set_color(0, _color)
	tints.set_color(1, _color.lightened(0.5))
	p.color_initial_ramp = tints
	var mesh := SphereMesh.new()  # 4 côtés, 1 anneau : un petit octaèdre
	mesh.radius = size
	mesh.height = size * 2.4
	mesh.radial_segments = 4
	mesh.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mesh.material = mat
	p.mesh = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
