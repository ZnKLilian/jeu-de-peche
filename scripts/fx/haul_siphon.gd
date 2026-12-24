class_name HaulSiphon
extends MultiMeshInstance3D
## Ce qui passe d'une chose arrachée au fond à l'ombre de poisson : des grains de lumière qui montent en s'enroulant autour
## d'elle, puis s'y enfoncent. Suit la chose et l'ombre pendant qu'elles bougent.

var _from: HaulTreasure
var _to: HaulShade
var _time: float = 0.0
var _last: float = 1.0
var _wide: float = 1.0
var _starts := PackedVector3Array()
var _late := PackedFloat32Array()
var _turns := PackedFloat32Array()


static func pour(parent: Node, from: HaulTreasure, to: HaulShade, color: Color, count: int, time: float) -> void:
	var s := HaulSiphon.new()
	s._from = from
	s._to = to
	s._last = time
	s._wide = from.data.size
	var quad: QuadMesh = HaulEyes.ember_quad(0.018 + from.data.size * 0.017, color)
	(quad.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = count
	s.multimesh = mm
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.custom_aabb = AABB(Vector3.ONE * -80.0, Vector3.ONE * 160.0)
	s.top_level = true
	for i in count:
		s._starts.append(Vector3(randf_range(-0.5, 0.5), randf_range(-0.42, 0.45), randf_range(-0.5, 0.5)) * 0.8)
		s._late.append(randf() * 0.55)
		s._turns.append(randf() * TAU)
	parent.add_child(s)
	s._place()


func _process(delta: float) -> void:
	_time += delta
	if _time > _last or not is_instance_valid(_from) or not is_instance_valid(_to):
		queue_free()
		return
	_place()


func _place() -> void:
	var a: Vector3 = _from.middle()
	var b: Vector3 = _to.middle()
	var girth: float = _to.length
	for i in multimesh.instance_count:
		var u: float = clampf((_time / _last - _late[i]) / 0.45, 0.0, 1.0)
		var e: float = u * u * (3.0 - 2.0 * u)
		var turn: float = _turns[i] + e * 5.0
		var p: Vector3 = (a + _starts[i] * _wide).lerp(b, e)
		# Au milieu de sa course, chaque grain s'écarte et tourne.
		p += Vector3(cos(turn), 0.25 * sin(turn * 1.7), sin(turn)) * sin(e * PI) * (0.25 * _wide + 0.30 * girth)
		var s: float = sin(clampf(u * 1.08, 0.0, 1.0) * PI) * (0.6 + 0.8 * fposmod(_turns[i] * 3.7, 1.0))
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(s, 0.001)), p))
