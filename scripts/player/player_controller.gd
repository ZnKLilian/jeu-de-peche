class_name PlayerController
extends Node
## Balade à pied : déplacement relatif à la caméra, 3e personne par défaut, 1re personne avec V.
## Pas de physique : le sol et les obstacles viennent de la zone (aucune chute possible hors de la carte).

@export var walk_speed: float = 2.3
@export var run_speed: float = 5.0
## Course lancée : en gardant Maj, le pêcheur accélère de `run_speed` à `sprint_speed`.
@export var sprint_speed: float = 8.0
@export var sprint_delay: float = 0.7
@export var sprint_rise: float = 1.3
## Course ninja : après `ninja_delay` secondes de course sans s'arrêter, buste penché et bras en arrière.
@export var ninja_speed: float = 14.0
@export var ninja_delay: float = 5.0
@export var ninja_rise: float = 0.5
@export var acceleration: float = 6.0
@export var deceleration: float = 8.0
@export var turn_speed: float = 8.0
## Rotation maximale du personnage (rad/s) : il pivote avec un peu de poids.
@export var max_turn_rate: float = 7.0
@export var camera_distance: float = 4.2
@export var camera_height: float = 1.55
@export var eye_height: float = 1.6
@export var mouse_scale: float = 0.0022

var active: bool = false
var fisher: Fisher
var zone: PondZone
var camera: Camera3D
var yaw: float = 0.0
var pitch: float = -0.28
var first_person: bool = false
## Débogage : 0 = caméra normale, 1 = de profil, 2 = de face (captures d'animation).
var debug_side_view: int = 0

var _velocity: Vector3 = Vector3.ZERO
## Élan de la course : 0 = course normale, 1 = vitesse maximale.
var sprint: float = 0.0
## Course ninja : 0 = non, 1 = pleine vitesse (pose, effets et champ de vision la suivent).
var ninja: float = 0.0
var _run_time: float = 0.0
## Point suivi par la caméra, lissé pour une caméra plus douce.
var _cam_target: Vector3 = Vector3.INF


func reset_view(new_yaw: float, new_pitch: float) -> void:
	yaw = new_yaw
	pitch = new_pitch
	sprint = 0.0
	ninja = 0.0
	if fisher != null:
		fisher.ninja = 0.0
	_run_time = 0.0
	_velocity = Vector3.ZERO
	_cam_target = Vector3.INF


func set_first_person(on: bool) -> void:
	first_person = on
	pitch = clampf(pitch, _pitch_min(), _pitch_max())
	if fisher != null:
		fisher.set_head_visible(not on)
		if on:
			fisher.rotation.y = yaw


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = (event as InputEventMouseMotion).relative * mouse_scale * GameOptions.mouse_sensitivity
		yaw -= rel.x
		pitch = clampf(pitch - rel.y * (-1.0 if GameOptions.invert_y else 1.0), _pitch_min(), _pitch_max())
	elif event.is_action_pressed(&"toggle_view"):
		set_first_person(not first_person)


func _process(delta: float) -> void:
	if not active:
		sprint = 0.0
		ninja = 0.0
		fisher.ninja = 0.0
		_run_time = 0.0
		_cam_target = fisher.global_position
		return
	var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if input.length() > 0.1 and fisher.is_inspecting():
		fisher.cancel_inspect()
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish: Vector3 = right * input.x - forward * input.y
	var running: bool = Input.is_action_pressed(&"run") and wish.length() > 0.5
	_run_time = minf(_run_time + delta, ninja_delay + ninja_rise) if running else 0.0
	var momentum: float = smoothstep(sprint_delay, sprint_delay + sprint_rise, _run_time)
	sprint = momentum if momentum > sprint else AnimMath.damp(sprint, momentum, 5.0, delta)
	var unleashed: float = smoothstep(ninja_delay, ninja_delay + ninja_rise, _run_time)
	ninja = unleashed if unleashed > ninja else AnimMath.damp(ninja, unleashed, 6.0, delta)
	fisher.ninja = ninja
	var speed: float = lerpf(lerpf(run_speed, sprint_speed, momentum), ninja_speed, unleashed) if running else walk_speed
	var target_v: Vector3 = wish * speed
	var rate: float = acceleration if target_v.length() > _velocity.length() else deceleration
	_velocity = _velocity.lerp(target_v, 1.0 - exp(-rate * delta))

	var pos: Vector3 = fisher.global_position
	var step: Vector3 = _velocity * delta
	# À grande vitesse, le pas est découpé pour ne pas traverser un obstacle mince.
	var parts: int = maxi(1, ceili(step.length() / 0.25))
	var moved: Vector3 = pos
	for i in parts:
		moved = _try_move(moved, step / float(parts))
	if moved == pos and step.length() > 0.0001:
		_velocity *= 0.5
		_run_time = maxf(0.0, _run_time - 14.0 * delta)  # bloqué : l'élan se perd vite, mais un simple frôlement est pardonné
	var target_y: float = zone.floor_height(Vector2(moved.x, moved.z))
	moved.y = lerpf(pos.y, target_y, 1.0 - exp(-16.0 * delta))
	fisher.global_position = moved

	var horizontal_speed: float = Vector2(_velocity.x, _velocity.z).length()
	if first_person:
		fisher.rotation.y = yaw
	elif horizontal_speed > 0.3:
		var target_yaw: float = atan2(-_velocity.x, -_velocity.z)
		var step_yaw: float = angle_difference(fisher.rotation.y, target_yaw) * (1.0 - exp(-turn_speed * delta))
		fisher.rotation.y += clampf(step_yaw, -max_turn_rate * delta, max_turn_rate * delta)
	var p: Vector3 = fisher.global_position
	if _cam_target == Vector3.INF:
		_cam_target = p
	_cam_target = Vector3(AnimMath.damp(_cam_target.x, p.x, 12.0, delta), AnimMath.damp(_cam_target.y, p.y, 8.0, delta),
		AnimMath.damp(_cam_target.z, p.z, 12.0, delta))
	camera.global_transform = get_camera_transform()


## Glisse le long des obstacles : essaie le pas complet, puis chaque axe séparément.
func _try_move(pos: Vector3, step: Vector3) -> Vector3:
	for candidate: Vector3 in [step, Vector3(step.x, 0.0, 0.0), Vector3(0.0, 0.0, step.z)]:
		var p: Vector3 = pos + candidate
		if candidate.length_squared() > 0.0 and zone.can_stand(Vector2(p.x, p.z)):
			return p
	return pos


func get_camera_transform() -> Transform3D:
	var p: Vector3 = fisher.global_position if _cam_target == Vector3.INF else _cam_target
	if debug_side_view > 0:
		var fb: Basis = fisher.global_basis.orthonormalized()
		var focus: Vector3 = fisher.global_position + Vector3(0.0, 0.95 if debug_side_view == 1 else 1.2, 0.0)
		var off: Vector3 = fb.x * 3.2 + fb.z * 0.6 if debug_side_view == 1 else -fb.z * 2.3 + fb.x * 1.0
		return Transform3D(Basis.IDENTITY, focus + off + Vector3(0.0, 0.2, 0.0)).looking_at(focus)
	var inspect: float = smoothstep(0.0, 1.0, fisher.inspect_camera_weight())
	if first_person:
		var look_fp := Basis.from_euler(Vector3(pitch - 0.4 * inspect, yaw, 0.0))
		var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var eye: Vector3 = fisher.global_position + Vector3(0.0, eye_height + fisher.body_bob * 0.6 * (1.0 - 0.75 * ninja), 0.0) + forward * 0.08
		return Transform3D(look_fp, eye)
	# Inspection de la canne : la caméra tourne autour du pêcheur jusqu'à un plan de face, de trois quarts.
	var cam_yaw: float = lerp_angle(yaw, fisher.rotation.y + PI - 0.55, inspect)
	var look := Basis.from_euler(Vector3(lerpf(pitch, -0.1, inspect), cam_yaw, 0.0))
	var target: Vector3 = p + Vector3(0.0, lerpf(camera_height, 1.2, inspect), 0.0)
	var cam: Vector3 = target + look * Vector3(0.0, 0.0, lerpf(camera_distance, 2.5, inspect))
	cam.y = maxf(cam.y, zone.floor_height(Vector2(cam.x, cam.z)) + 0.4)
	return Transform3D(Basis.IDENTITY, cam).looking_at(target, Vector3.UP)


func _pitch_min() -> float:
	return -1.25 if first_person else -1.0


func _pitch_max() -> float:
	return 1.1 if first_person else 0.3
