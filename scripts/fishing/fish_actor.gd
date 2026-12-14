class_name FishActor
extends Node3D
## Poisson du diorama : nage en ovale sous la surface et saute de temps en temps (salto).

@export var data: FishData
@export var swim_radius: float = 2.4
@export var swim_depth: float = -0.6
@export var swim_speed: float = 0.32
@export var jump_period: float = 9.0
@export var jump_offset: float = 2.0
@export var jump_duration: float = 1.15
@export var jump_height: float = 1.7
@export var jump_arc: float = 1.1

var water: WaterSurface
var swim_center: Vector3
var mesh_instance: MeshInstance3D

var _angle: float = 0.0
var _time: float = 0.0
var _next_jump: float = 0.0
var _jump_t: float = -1.0
var _jump_from: float = 0.0
var _was_above: bool = false


func _ready() -> void:
	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = FishMeshBuilder.build(data, hash(data.id))
	add_child(mesh_instance)
	_next_jump = jump_offset


func start_angle(a: float) -> void:
	_angle = a


func _process(delta: float) -> void:
	_time += delta
	if _jump_t >= 0.0:
		_update_jump(delta)
		return
	_angle += swim_speed * delta
	global_position = _orbit(_angle) + Vector3(0.0, swim_depth, 0.0)
	var vel: Vector3 = _orbit(_angle + 0.01) - _orbit(_angle)
	var yaw: float = atan2(-vel.z, vel.x) + sin(_time * 7.0) * 0.09
	basis = Basis(Vector3.UP, yaw)
	if _time >= _next_jump:
		_jump_t = 0.0
		_jump_from = _angle
		_next_jump += jump_period


func _orbit(a: float) -> Vector3:
	return swim_center + Vector3(cos(a) * swim_radius, 0.0, sin(a) * swim_radius * 0.7)


func _update_jump(delta: float) -> void:
	_jump_t += delta / jump_duration
	var t: float = minf(_jump_t, 1.0)
	var a: float = _jump_from + jump_arc * t
	var flat: Vector3 = _orbit(a)
	var y: float = swim_depth + (jump_height - swim_depth) * 4.0 * t * (1.0 - t)
	global_position = flat + Vector3(0.0, y, 0.0)
	var vel: Vector3 = _orbit(a + 0.01) - flat
	var yaw: float = atan2(-vel.z, vel.x)
	var climb: float = (jump_height - swim_depth) * 4.0 * (1.0 - 2.0 * t) / jump_duration
	var horiz: float = vel.length() / 0.01 * jump_arc / jump_duration
	var pitch: float = atan2(climb, horiz) + TAU * smoothstep(0.2, 0.8, t)
	basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
	var above: bool = y > 0.0
	if above != _was_above and water != null:
		Ripple.spawn(get_parent(), Vector3(flat.x, water.height_at(flat) + 0.02, flat.z), 0.9)
	_was_above = above
	if _jump_t >= 1.0:
		_jump_t = -1.0
		_angle = _jump_from + jump_arc
