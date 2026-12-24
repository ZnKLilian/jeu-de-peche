class_name SmoothMesh
extends RefCounted
## Assemble de petits objets lisses (matériel de pêche, cordages, offrande) : tours, tiges, boules et feuilles aux normales
## continues. Chaque sommet porte sa teinte et le numéro de sa matière, dessinée par shaders/materiel.gdshader.

## Matières, dans l'ordre du shader.
enum Matter { PAINT, CORK, METAL, THREAD, WOOD, WICKER, WAX, ROPE, SCALES, LEAF, BONE, FLESH }

const MATERIAL: Material = preload("res://materials/materiel.tres")

var triangle_count: int = 0
## Points dans la largeur d'une feuille (3 pour ce qui est nombreux, 5 pour ce qu'on voit de près).
var leaf_points: int = 5
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _order := PackedInt32Array()


## Nappe de `rows` × `cols` points déjà placés. `flip` retourne la face.
func grid(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, cols: int, color: Color, matter: Matter,
		flip: bool = false) -> void:
	var from: int = _verts.size()
	var tint := Color(color, float(matter) / 16.0)
	_verts.append_array(points)
	_normals.append_array(normals)
	_uvs.append_array(uvs)
	for k in points.size():
		_colors.append(tint)
	var rows: int = points.size() / cols
	for i in rows - 1:
		for j in cols - 1:
			var a: int = from + i * cols + j
			var quad: Array[int] = [a, a + 1, a + cols + 1, a, a + cols + 1, a + cols]
			if flip:
				quad = [a, a + cols + 1, a + 1, a, a + cols, a + cols + 1]
			_order.append_array(quad)
			triangle_count += 2


## Forme de tour autour de l'axe Y de `xform`. `profile` : (rayon, hauteur), de bas en haut, lissé si `soft` > 1.
func lathe(profile: PackedVector2Array, sides: int, color: Color, matter: Matter, xform: Transform3D = Transform3D.IDENTITY, soft: int = 1) -> void:
	var prof: PackedVector2Array = profile if soft <= 1 else _smoothed(profile, soft)
	var pts := PackedVector3Array()
	var dirs := PackedVector3Array()
	var uvs := PackedVector2Array()
	var along: float = 0.0
	for i in prof.size():
		var before: Vector2 = prof[maxi(i - 1, 0)]
		var after: Vector2 = prof[mini(i + 1, prof.size() - 1)]
		var t: Vector2 = (after - before).normalized()
		if i > 0:
			along += prof[i].distance_to(prof[i - 1])
		for j in sides + 1:
			var a: float = TAU * j / sides
			var out := Vector3(cos(a), 0.0, sin(a))
			pts.append(xform * (out * prof[i].x + Vector3(0.0, prof[i].y, 0.0)))
			dirs.append((xform.basis * (out * t.y - Vector3(0.0, t.x, 0.0))).normalized())
			uvs.append(Vector2(a * maxf(prof[i].x, 0.004), along))
	grid(pts, dirs, uvs, sides + 1, color, matter)


## Tige ronde le long d'un chemin ; `radii` : rayons répartis du début à la fin. Fermée sur elle-même si `loop`.
func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, color: Color, matter: Matter, loop: bool = false) -> void:
	var n: int = path.size()
	var pts := PackedVector3Array()
	var dirs := PackedVector3Array()
	var uvs := PackedVector2Array()
	var side := Vector3.ZERO
	var along: float = 0.0
	for i in n:
		var ahead: Vector3 = path[(i + 1) % n] if loop else path[mini(i + 1, n - 1)]
		var behind: Vector3 = path[(i - 1 + n) % n] if loop else path[maxi(i - 1, 0)]
		var d: Vector3 = (ahead - behind).normalized()
		if side == Vector3.ZERO:
			side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		side = (side - d * side.dot(d)).normalized()
		var other: Vector3 = d.cross(side)
		if i > 0:
			along += path[i].distance_to(path[i - 1])
		var at: float = float(i) / maxf(n - 1, 1) * (radii.size() - 1)
		var r: float = lerpf(radii[int(at)], radii[mini(int(at) + 1, radii.size() - 1)], fposmod(at, 1.0))
		for j in sides + 1:
			var a: float = TAU * j / sides
			var out: Vector3 = side * cos(a) + other * sin(a)
			pts.append(path[i] + out * r)
			dirs.append(out)
			uvs.append(Vector2(a * r, along))
	if loop:
		for j in sides + 1:
			pts.append(pts[j])
			dirs.append(dirs[j])
			uvs.append(Vector2(uvs[j].x, along + path[0].distance_to(path[n - 1])))
	grid(pts, dirs, uvs, sides + 1, color, matter, true)
	if not loop:
		for tip: int in [0, n - 1]:                      # bouts arrondis
			var out2: Vector3 = (path[0] - path[1]).normalized() if tip == 0 else (path[n - 1] - path[n - 2]).normalized()
			var r2: float = radii[0] if tip == 0 else radii[-1]
			if r2 > 0.0012:
				lathe(PackedVector2Array([Vector2(r2, 0.0), Vector2(r2 * 0.8, r2 * 0.34), Vector2(0.0, r2 * 0.5)]), sides, color, matter,
					Transform3D(LowPolyShapes.basis_from_y(out2), path[tip]))


## Tige droite.
func limb(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, color: Color, matter: Matter) -> void:
	tube(PackedVector3Array([a, a.lerp(b, 0.5), b]), PackedFloat32Array([r0, (r0 + r1) * 0.5, r1]), sides, color, matter)


## Boule ou œuf ; `lumps` : bosses, en part du rayon.
func blob(center: Vector3, radii: Vector3, color: Color, matter: Matter, detail: int = 10, lumps: float = 0.0, turn: Basis = Basis.IDENTITY) -> void:
	var cols: int = detail * 3 / 2 + 1
	var pts := PackedVector3Array()
	var dirs := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in detail + 1:
		var b: float = PI * i / detail
		for j in cols:
			var a: float = TAU * j / (cols - 1)
			var u := Vector3(sin(b) * cos(a), -cos(b), sin(b) * sin(a))
			var k: float = 1.0 + lumps * (sin(u.x * 5.3 + u.y * 3.1 + center.x * 40.0) + sin(u.y * 6.7 + u.z * 4.9)) * 0.5
			pts.append(center + turn * (u * radii * k))
			dirs.append((turn * (u / radii)).normalized())
			uvs.append(Vector2(a * radii.x, b * radii.y))
	grid(pts, dirs, uvs, cols, color, matter)


## Feuille souple à deux faces : `spine` (chemin), demi-largeurs, direction de la largeur.
func leaf(spine: PackedVector3Array, widths: PackedFloat32Array, across: Vector3, color: Color, matter: Matter, cup: float = 0.0) -> void:
	var n: int = spine.size()
	for face: float in [1.0, -1.0]:
		var pts := PackedVector3Array()
		var dirs := PackedVector3Array()
		var uvs := PackedVector2Array()
		var along: float = 0.0
		for i in n:
			var d: Vector3 = (spine[mini(i + 1, n - 1)] - spine[maxi(i - 1, 0)]).normalized()
			var w: Vector3 = (across - d * across.dot(d)).normalized()
			var up: Vector3 = w.cross(d)
			if i > 0:
				along += spine[i].distance_to(spine[i - 1])
			for j in leaf_points:
				var s: float = 2.0 * j / (leaf_points - 1) - 1.0
				pts.append(spine[i] + w * widths[i] * s + up * (cup * widths[i] * s * s + face * 0.0004))
				dirs.append((up - w * 2.0 * cup * s).normalized() * face)
				uvs.append(Vector2(widths[i] * s, along))
		grid(pts, dirs, uvs, leaf_points, color, matter, face < 0.0)


## Cordage qui pend entre deux points, noué au premier.
static func rope(from: Vector3, to: Vector3, color: Color, radius: float = 0.019, sag: float = 0.13) -> ArrayMesh:
	var b := SmoothMesh.new()
	b.tube(curve(PackedVector3Array([from, from.lerp(to, 0.35) - Vector3(0.0, sag, 0.0), from.lerp(to, 0.7) - Vector3(0.0, sag * 0.85, 0.0), to]), 6),
		PackedFloat32Array([radius]), 9, color, Matter.ROPE)
	for turn in 3:
		var loop := PackedVector3Array()
		for q in 14:
			var a: float = TAU * q / 14.0
			loop.append(from + Vector3(cos(a) * 0.085, -0.03 + 0.036 * turn + 0.008 * sin(a), sin(a) * 0.085))
		b.tube(loop, PackedFloat32Array([radius]), 7, color, Matter.ROPE, true)
	return b.commit()


## Chemin souple par quelques points.
static func curve(points: PackedVector3Array, steps: int = 6) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in points.size() - 1:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var d: Vector3 = points[mini(i + 2, points.size() - 1)]
		for k in steps:
			out.append(points[i].cubic_interpolate(points[i + 1], a, d, float(k) / steps))
	out.append(points[-1])
	return out


static func _smoothed(p: PackedVector2Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size() - 1:
		for k in steps:
			var q: Vector2 = p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], float(k) / steps)
			out.append(Vector2(maxf(q.x, 0.0), q.y))
	out.append(p[-1])
	return out


func commit(material: Material = MATERIAL) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _verts.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _order
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh
