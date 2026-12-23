class_name DescentShapes
extends RefCounted
## Formes du gouffre : la paroi entière (un relief continu, découpé en une surface par zone), les saillies rocheuses
## et les tubes (côtes, crocs, racines). Toutes portent des coordonnées de texture à l'échelle : 6,4 m par motif.

const TILE: float = 6.4
const NEAR_Z: float = 7.0
const FAR_Z: float = -27.0
const ROWS_PER_LAYER: int = 36
const COLS: int = 46

static var _noise: FastNoiseLite


static func noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.085
		_noise.fractal_octaves = 4
		_noise.fractal_gain = 0.48
	return _noise


## Écart de la paroi à l'axe, à la profondeur `z` : resserré autour de la ligne, il s'ouvre vers le fond.
static func half_width(width: float, z: float) -> float:
	return width + (0.10 * z if z > -2.0 else -0.2 + 0.36 * pow(-z - 2.0, 1.12))


## Où passe la roche du côté `side`, sans les saillies : distance à l'axe (m).
static func rock(side: float, widths: PackedFloat32Array, height: float, y: float, z: float) -> float:
	var f: float = clampf(-y / height - 0.5, 0.0, widths.size() - 1.0)
	var k: int = mini(int(f), widths.size() - 2)
	var w: float = lerpf(widths[k], widths[k + 1], smoothstep(0.25, 0.75, f - k))
	var n: FastNoiseLite = noise()
	return half_width(w, z) + n.get_noise_3d(side * 40.0 + z * 0.8, y, z) * 2.6 + n.get_noise_3d(side * 90.0, y * 3.2, z * 3.0) * 0.55


## De combien la saillie `l` avance ici. Son dessus est presque plat, son dessous repart en biais dans la paroi,
## et son bord est rongé : elle sort de la roche, elle n'est pas posée dessus. `l` : [y, z, avancée, demi-longueur, épaisseur, graine].
static func _ledge(l: PackedFloat32Array, y: float, z: float) -> float:
	var n: FastNoiseLite = noise()
	var ragged: float = n.get_noise_2d(z * 6.0, l[5] * 31.0)
	var along: float = absf(z - l[1]) / (l[3] * (1.0 + 0.45 * n.get_noise_2d(y * 5.0, l[5] * 17.0)))
	if along >= 1.0:
		return 0.0
	var below: float = l[0] + 0.22 * ragged - y                       # > 0 : sous le dessus de la saillie
	if below < -0.10 or below > l[4] * 1.5:
		return 0.0
	var top: float = smoothstep(-0.10, 0.16, below)
	var under: float = 1.0 - smoothstep(0.05, 1.0, below / (l[4] * (1.0 + 0.5 * ragged)))
	return l[2] * top * pow(under, 0.8) * sqrt(maxf(1.0 - along * along, 0.0)) * (1.0 + 0.40 * n.get_noise_3d(y * 4.0, z * 7.0, l[5]))


## Paroi du côté `side` (-1 ou 1), une surface par zone. `widths` : demi-largeur de chaque zone ; `height` : d'une
## zone (m) ; `ledges` : saillies de ce côté. Calcul pur : peut tourner dans un autre fil.
static func wall(side: float, widths: PackedFloat32Array, height: float, ledges: Array[PackedFloat32Array]) -> Array[Array]:
	var layers: int = widths.size()
	var rows: int = layers * ROWS_PER_LAYER
	var grid: Array[PackedVector3Array] = []
	for r in rows + 1:
		var y: float = 3.0 - (layers * height + 3.0) * r / rows
		var here: Array[PackedFloat32Array] = []
		for l: PackedFloat32Array in ledges:
			if y < l[0] + 0.5 and y > l[0] - l[4] * 1.6 - 0.5:
				here.append(l)
		var line := PackedVector3Array()
		for c in COLS + 1:
			var z: float = lerpf(NEAR_Z, FAR_Z, pow(float(c) / COLS, 1.35))
			var x: float = rock(side, widths, height, y, z)
			var push: float = 0.0
			for l: PackedFloat32Array in here:
				push = maxf(push, _ledge(l, y, z))
			line.append(Vector3(side * (x - push), y, z))
		grid.append(line)
	var out: Array[Array] = []
	for l in layers:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var uvs := PackedVector2Array()
		var index := PackedInt32Array()
		for r in range(l * ROWS_PER_LAYER, (l + 1) * ROWS_PER_LAYER + 1):
			var arc: float = 0.0
			for c in COLS + 1:
				var p: Vector3 = grid[r][c]
				if c > 0:
					arc += p.distance_to(grid[r][c - 1])
				var along: Vector3 = grid[r][mini(c + 1, COLS)] - grid[r][maxi(c - 1, 0)]
				var down: Vector3 = grid[mini(r + 1, rows)][c] - grid[maxi(r - 1, 0)][c]
				var normal: Vector3 = along.cross(down).normalized()
				if normal.x * side > 0.0:
					normal = -normal
				var tangent: Vector3 = (along - normal * along.dot(normal)).normalized()
				verts.append(p)
				normals.append(normal)
				tangents.append_array([tangent.x, tangent.y, tangent.z, signf(normal.cross(tangent).y)])
				uvs.append(Vector2(arc, -p.y) / TILE)
		for r in ROWS_PER_LAYER:
			for c in COLS:
				var a: int = r * (COLS + 1) + c
				var b: int = a + COLS + 1
				if side > 0.0:
					index.append_array([a, b, a + 1, a + 1, b, b + 1])
				else:
					index.append_array([a, a + 1, b, a + 1, b + 1, b])
		out.append(_arrays(verts, normals, tangents, uvs, index))
	return out


## Marche ou dalle isolée (l'escalier de la porte). Rayons `r` ; centrée sur son dessus.
static func shelf(r: Vector3, seed_: int) -> ArrayMesh:
	var n: FastNoiseLite = noise()
	const RINGS: int = 12
	const SIDES: int = 20
	var pts: Array[PackedVector3Array] = []
	for i in RINGS + 1:
		var line := PackedVector3Array()
		var lat: float = PI * i / RINGS
		for k in SIDES + 1:
			var a: float = TAU * (k % SIDES) / SIDES
			var d := Vector3(sin(lat) * cos(a), cos(lat), sin(lat) * sin(a))
			var rough: float = 1.0 + 0.42 * n.get_noise_3dv(d * 9.0 + Vector3(seed_ * 7.3, 0.0,
				0.0)) + 0.16 * n.get_noise_3dv(d * 30.0 + Vector3(0.0, seed_, 0.0))
			var p: Vector3 = d * rough
			p.y = minf(p.y, 0.14 + 0.05 * p.y)
			line.append(Vector3(p.x * r.x, (p.y - 0.14) * r.y, p.z * r.z))
		pts.append(line)
	return _boxed(_lattice(pts, 1.0, 1.0))


## Même forme, dépliée à plat face par face (dessus, devant, côtés) : la matière garde son échelle partout.
static func _boxed(mesh: ArrayMesh) -> ArrayMesh:
	var src: Array = mesh.surface_get_arrays(0)
	var from: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var from_n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	var order: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	for t in range(0, order.size(), 3):
		var face: Vector3 = (from_n[order[t]] + from_n[order[t + 1]] + from_n[order[t + 2]]).abs()
		for k in 3:
			var v: Vector3 = from[order[t + k]]
			var n: Vector3 = from_n[order[t + k]]
			var along := Vector3.RIGHT
			var uv := Vector2(v.x, -v.y)
			if face.y > face.x and face.y > face.z:
				uv = Vector2(v.x, v.z)
			elif face.x > face.z:
				along = Vector3.BACK
				uv = Vector2(v.z, -v.y)
			var up: Vector3 = Vector3.FORWARD if face.y > face.x and face.y > face.z else Vector3.UP
			var tan_: Vector3 = (along - n * along.dot(n)).normalized()
			verts.append(v)
			normals.append(n)
			tangents.append_array([tan_.x, tan_.y, tan_.z, signf(n.cross(tan_).dot(up))])
			uvs.append(uv / TILE)
			index.append(index.size())
	return _mesh(verts, normals, tangents, uvs, index)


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
