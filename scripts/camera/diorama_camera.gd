class_name DioramaCamera
extends Camera3D
## Caméra 3/4 stable (FOV 45°), avec des points de vue nommés pour le débogage.

@export var target: Vector3 = Vector3(2.5, 0.0, -2.5)
@export var distance: float = 24.0
@export var pitch_deg: float = 38.0
@export var yaw_deg: float = 0.0

var presets: Dictionary = {}  # nom -> [cible, distance, tangage, lacet]
var current_preset: String = "principal"


func _ready() -> void:
	fov = 45.0
	presets["principal"] = [target, distance, pitch_deg, yaw_deg]
	apply()


func apply() -> void:
	var p: float = deg_to_rad(pitch_deg)
	var offset := Vector3(0.0, sin(p), cos(p)) * distance
	global_position = target + offset.rotated(Vector3.UP, deg_to_rad(yaw_deg))
	look_at(target, Vector3.UP)


func use_preset(preset_name: String) -> void:
	if not presets.has(preset_name):
		return
	var p: Array = presets[preset_name]
	target = p[0]
	distance = p[1]
	pitch_deg = p[2]
	yaw_deg = p[3]
	current_preset = preset_name
	apply()


func cycle_preset() -> void:
	var names: Array = presets.keys()
	var i: int = names.find(current_preset)
	use_preset(names[(i + 1) % names.size()])
