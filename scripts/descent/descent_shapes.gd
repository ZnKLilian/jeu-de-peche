class_name DescentShapes
extends RefCounted
## Tubes vivants du gouffre (racines et bras qui se tendent vers la ligne), avec des coordonnées de texture à l'échelle.

const TILE: float = 6.4

static var _noise: FastNoiseLite


static func noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.085
		_noise.fractal_octaves = 4
		_noise.fractal_gain = 0.48
	return _noise


## Tube le long de `path`, de rayon r0 à r1. COLOR.r : place le long du tube.
static func tube(path: PackedVector3Array, r0: float, r1: float, sides: int = 12, bumps: float = 0.0) -> ArrayMesh:
	var n: FastNoiseLite = noise()
	var pts: Array[PackedVector3Array] = []
	var length: float = 0.0
	var side := Vector3.RIGHT
	for i in path.size():
		var t: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		side = (side - t * side.dot(t)).normalized()
		if side.length_squared() < 0.5:
			side = t.cross(Vector3.UP).normalized()
		var up: Vector3 = t.cross(side)
		var u: float = float(i) / (path.size() - 1)
		var line := PackedVector3Array()
		for k in sides + 1:
			var a: float = TAU * (k % sides) / sides
			var out: Vector3 = side * cos(a) + up * sin(a)
			var r: float = lerpf(r0, r1, u) * (1.0 + bumps * n.get_noise_3dv((path[i] + out) * 7.0))
			line.append(path[i] + out * r)
		pts.append(line)
		if i > 0:
			length += path[i].distance_to(path[i - 1])
	return _lattice(pts, maxf(r0 * TAU / TILE, 0.12) * 3.0, length / TILE)


## Surface lisse sur une grille de points fermée en largeur ; normales vers l'extérieur.
static func _lattice(pts: Array[PackedVector3Array], u_span: float, v_span: float) -> ArrayMesh:
	var rows: int = pts.size() - 1
	var cols: int = pts[0].size() - 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for r in rows + 1:
		for c in cols + 1:
			var around: Vector3 = pts[r][(c + 1) % cols] - pts[r][(c - 1 + cols) % cols]
			var down: Vector3 = pts[mini(r + 1, rows)][c] - pts[maxi(r - 1, 0)][c]
			var normal: Vector3 = down.cross(around)
			if normal.length_squared() < 1e-10:
				normal = pts[r][c] - pts[clampi(rows / 2, 0, rows)][c]
			normal = normal.normalized()
			var tangent: Vector3 = around.normalized() if around.length_squared() > 1e-9 else Vector3.RIGHT
			verts.append(pts[r][c])
			normals.append(normal)
			tangents.append_array([tangent.x, tangent.y, tangent.z, 1.0])
			uvs.append(Vector2(u_span * c / cols, v_span * r / rows))
			colors.append(Color(float(r) / rows, 1.0, 1.0))
	# Le sens dépend du parcours : on oriente d'après le centre de la première bande.
	var mid := Vector3.ZERO
	var ring: int = rows / 2
	for c in cols:
		mid += pts[ring][c] / cols
	var flip: bool = normals[ring * (cols + 1)].dot(pts[ring][0] - mid) < 0.0
	if flip:
		for i in normals.size():
			normals[i] = -normals[i]
	for r in rows:
		for c in cols:
			var a: int = r * (cols + 1) + c
			var b: int = a + cols + 1
			if flip:
				index.append_array([a, b, a + 1, a + 1, b, b + 1])
			else:
				index.append_array([a, a + 1, b, a + 1, b + 1, b])
	return _mesh(verts, normals, tangents, uvs, index, colors)


static func _mesh(verts: PackedVector3Array, normals: PackedVector3Array, tangents: PackedFloat32Array, uvs: PackedVector2Array,
		index: PackedInt32Array, colors: PackedColorArray = PackedColorArray()) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(verts, normals, tangents, uvs, index, colors))
	return m


static func _arrays(verts: PackedVector3Array, normals: PackedVector3Array, tangents: PackedFloat32Array, uvs: PackedVector2Array,
		index: PackedInt32Array, colors: PackedColorArray = PackedColorArray()) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	return arrays
