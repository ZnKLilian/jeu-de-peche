class_name Splash
extends Node3D
## Éclaboussure à facettes : quelques gouttes low-poly projetées en l'air, qui retombent et disparaissent.

const GRAVITY: float = 9.8

static var _drop_mesh: ArrayMesh

var _drops: Array[MeshInstance3D] = []
var _vel: Array[Vector3] = []
var _life: float = 0.0
var _base_y: float = 0.0


static func spawn(parent: Node, at: Vector3, strength: float = 1.0) -> Splash:
	var s := Splash.new()
	parent.add_child(s)
	s.global_position = at
	s._emit(strength)
	return s


func _emit(strength: float) -> void:
	if _drop_mesh == null:
		var b := LowPolyMesh.new()
		LowPolyShapes.blob(b, Vector3.ZERO, Vector3.ONE, 0, Palette.get_default().foam, null, 0.0, 0.0)
		_drop_mesh = b.commit(LowPolyShapes.MATTE)
	_base_y = global_position.y
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var count: int = 5 + int(strength * 7.0)
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = _drop_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * rng.randf_range(0.03, 0.065) * (0.7 + strength * 0.4)
		add_child(mi)
		var a: float = rng.randf() * TAU
		var spread: float = rng.randf_range(0.4, 1.4) * (0.6 + strength * 0.5)
		_vel.append(Vector3(cos(a) * spread, rng.randf_range(2.0, 3.6) * (0.6 + strength * 0.45), sin(a) * spread))
		_drops.append(mi)


func _process(delta: float) -> void:
	_life += delta
	var alive: bool = false
	for i in _drops.size():
		var d: MeshInstance3D = _drops[i]
		if not d.visible:
			continue
		_vel[i].y -= GRAVITY * delta
		d.position += _vel[i] * delta
		if d.position.y < 0.0 and _vel[i].y < 0.0:
			d.visible = false
		else:
			alive = true
	if not alive or _life > 2.0:
		queue_free()
