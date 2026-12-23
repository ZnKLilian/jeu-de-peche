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
		var segs: int = 24 if max_radius < 5.0 else 72
		# Anneau aux deux bords fondus : une ride de lumière, pas un cerceau de papier.
		var mid: float = (1.0 + inner) * 0.5
		var clear := Color(1.0, 1.0, 1.0, 0.0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s in segs:
			var u0 := Vector3(cos(TAU * s / segs), 0.0, sin(TAU * s / segs))
			var u1 := Vector3(cos(TAU * (s + 1) / segs), 0.0, sin(TAU * (s + 1) / segs))
			for band: Array in [[inner - (1.0 - inner) * 0.6, clear, mid, Color.WHITE], [mid, Color.WHITE, 1.0, clear]]:
				for v: Array in [[u0, 0], [u1, 0], [u1, 2], [u0, 0], [u1, 2], [u0, 2]]:
					st.set_color(band[v[1] + 1])
					st.set_normal(Vector3.UP)
					st.add_vertex((v[0] as Vector3) * float(band[v[1]]))
		_ring_meshes[inner] = st.commit()
	mesh = _ring_meshes[inner]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.albedo_color = Color(Palette.get_default().foam.darkened(0.25), 0.6)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	scale = Vector3.ONE * 0.2
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector3.ONE * max_radius, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)
