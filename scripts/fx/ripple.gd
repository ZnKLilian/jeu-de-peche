class_name Ripple
extends MeshInstance3D
## Onde circulaire nette qui s'élargit et s'efface à la surface de l'eau.

static var _ring_meshes: Dictionary = {}  # bord intérieur -> maillage


static func spawn(parent: Node, at: Vector3, max_radius: float = 1.2, duration: float = 1.1, inner: float = 0.86) -> Ripple:
	var r := Ripple.new()
	parent.add_child(r)
	r.global_position = at
	r._play(max_radius, duration, inner)
	return r


## `inner` : bord intérieur de l'anneau (proche de 1 = anneau fin, pour les très grandes ondes).
func _play(max_radius: float, duration: float, inner: float) -> void:
	if not _ring_meshes.has(inner):
		var b := LowPolyMesh.new()
		var segs: int = 24 if max_radius < 5.0 else 72
		for s in segs:
			var a0: float = TAU * float(s) / float(segs)
			var a1: float = TAU * float(s + 1) / float(segs)
			var i0 := Vector3(cos(a0), 0.0, sin(a0)) * inner
			var i1 := Vector3(cos(a1), 0.0, sin(a1)) * inner
			b.quad(i0, i1, i1 / inner, i0 / inner, Color.WHITE, Vector3.UP)
		_ring_meshes[inner] = b.commit(null)
	mesh = _ring_meshes[inner]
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
