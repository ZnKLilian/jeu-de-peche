class_name LowPolyMesh
extends RefCounted
## Assemble un maillage low-poly à facettes : une normale plate et une couleur par face.
## Le sens d'enroulement est corrigé automatiquement à partir d'une direction « extérieure ».

var triangle_count: int = 0
var _st: SurfaceTool = SurfaceTool.new()


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Triangle tourné vers `outward` (Godot : faces avant en sens horaire).
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	if n.dot(outward) > 0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp
		n = -n
	var normal: Vector3 = -n.normalized()
	for v: Vector3 in [a, b, c]:
		_st.set_color(color)
		_st.set_normal(normal)
		_st.add_vertex(v)
	triangle_count += 1


## Triangle tourné à l'opposé du point `center`.
func tri_c(a: Vector3, b: Vector3, c: Vector3, color: Color, center: Vector3) -> void:
	tri(a, b, c, color, (a + b + c) / 3.0 - center)


## Quadrilatère (sommets dans l'ordre du contour).
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3) -> void:
	tri(a, b, c, color, outward)
	tri(a, c, d, color, outward)


func quad_c(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, center: Vector3) -> void:
	quad(a, b, c, d, color, (a + b + c + d) * 0.25 - center)


## Triangle visible des deux côtés (nageoires, brins d'herbe, pétales).
func double_tri(a: Vector3, b: Vector3, c: Vector3, color: Color, normal_dir: Vector3, half_thickness: float) -> void:
	var off: Vector3 = normal_dir.normalized() * half_thickness
	tri(a + off, b + off, c + off, color, normal_dir)
	tri(a - off, b - off, c - off, color, -normal_dir)


func commit(material: Material) -> ArrayMesh:
	var mesh: ArrayMesh = _st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	return mesh


## Même maillage, mais lisse : les normales sont fondues entre faces voisines, sauf aux arêtes de plus de
## `crease_deg` degrés, qui restent franches.
func commit_smooth(material: Material, crease_deg: float = 48.0) -> ArrayMesh:
	var arrays: Array = _st.commit_to_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var flat: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var around: Dictionary = {}
	for i in verts.size():
		var key := Vector3i((verts[i] * 20000.0).round())
		if not around.has(key):
			around[key] = []
		(around[key] as Array).append(i)
	var limit: float = cos(deg_to_rad(crease_deg))
	var soft: PackedVector3Array = flat.duplicate()
	for near: Array in around.values():
		for i: int in near:
			var n := Vector3.ZERO
			for j: int in near:
				if flat[i].dot(flat[j]) >= limit:
					n += flat[j]
			soft[i] = n.normalized()
	arrays[Mesh.ARRAY_NORMAL] = soft
	var mesh := ArrayMesh.new()
	if not verts.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
	return mesh
