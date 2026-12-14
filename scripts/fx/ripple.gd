class_name Ripple
extends MeshInstance3D
## Onde circulaire nette qui s'élargit et s'efface à la surface de l'eau.

static var _ring_mesh: ArrayMesh


static func spawn(parent: Node, at: Vector3, max_radius: float = 1.2, duration: float = 1.1) -> Ripple:
	var r := Ripple.new()
	parent.add_child(r)
	r.global_position = at
	r._play(max_radius, duration)
	return r


func _play(max_radius: float, duration: float) -> void:
	if _ring_mesh == null:
		var b := LowPolyMesh.new()
		var segs: int = 24
		for s in segs:
			var a0: float = TAU * float(s) / float(segs)
			var a1: float = TAU * float(s + 1) / float(segs)
			var i0 := Vector3(cos(a0), 0.0, sin(a0)) * 0.86
			var i1 := Vector3(cos(a1), 0.0, sin(a1)) * 0.86
			b.quad(i0, i1, i1 / 0.86, i0 / 0.86, Color.WHITE, Vector3.UP)
		_ring_mesh = b.commit(null)
	mesh = _ring_mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.albedo_color = Palette.get_default().foam
	material_override = mat
	scale = Vector3.ONE * 0.2
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector3.ONE * max_radius, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)
