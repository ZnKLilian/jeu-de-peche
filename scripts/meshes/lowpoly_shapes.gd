class_name LowPolyShapes
extends RefCounted
## Formes de base low-poly. Aucune n'est un cube ou une sphère bruts :
## biseaux, aplatissements et légères irrégularités donnent l'aspect « figurine peinte ».

const MATTE: Material = preload("res://materials/lowpoly_matte.tres")
const WIND: Material = preload("res://materials/lowpoly_wind.tres")
## Bâtiments (maisons, chapelle, lavoir, moulin, pont) : un peu de clair de lune traverse vers les faces
## tournées à l'opposé de la lune. Sans cela, de nuit, les murs à l'ombre ne recevaient que l'ambiance
## bleu sombre et les maisons devenaient des boîtes noires.
const MASONRY: Material = preload("res://materials/lowpoly_masonry.tres")

const ICO_FACES := [
	Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
	Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
	Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
	Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1),
]


## Légère variation de teinte par facette, pour l'effet peint à la main.
static func shade(color: Color, rng: RandomNumberGenerator, amount: float) -> Color:
	if rng == null or amount <= 0.0:
		return color
	var k: float = rng.randf_range(-amount, amount)
	return color.lightened(k) if k >= 0.0 else color.darkened(-k)


## Base orthonormée dont l'axe Y suit `y`.
static func basis_from_y(y: Vector3) -> Basis:
	var yn: Vector3 = y.normalized()
	var ref: Vector3 = Vector3.FORWARD if absf(yn.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var x: Vector3 = yn.cross(ref).normalized()
	var z: Vector3 = x.cross(yn).normalized()
	return Basis(x, yn, z)


static func icosphere(subdiv: int) -> Dictionary:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var verts: Array[Vector3] = []
	for v: Vector3 in [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]:
		verts.append(v.normalized())
	var faces: Array[Vector3i] = []
	for f: Vector3i in ICO_FACES:
		faces.append(f)
	for _i in subdiv:
		var cache: Dictionary = {}
		var next: Array[Vector3i] = []
		for f: Vector3i in faces:
			var a: int = _midpoint(verts, cache, f.x, f.y)
			var b: int = _midpoint(verts, cache, f.y, f.z)
			var c: int = _midpoint(verts, cache, f.z, f.x)
			next.append(Vector3i(f.x, a, c))
			next.append(Vector3i(f.y, b, a))
			next.append(Vector3i(f.z, c, b))
			next.append(Vector3i(a, b, c))
		faces = next
	return {"verts": verts, "faces": faces}


static func _midpoint(verts: Array[Vector3], cache: Dictionary, i: int, j: int) -> int:
	var key := Vector2i(mini(i, j), maxi(i, j))
	if cache.has(key):
		return cache[key]
	verts.append(((verts[i] + verts[j]) * 0.5).normalized())
	cache[key] = verts.size() - 1
	return verts.size() - 1


## Volume arrondi irrégulier (rocher, feuillage, tête…). subdiv 0 = 20 faces, 1 = 80 faces.
## `color_fn(direction_locale: Vector3) -> Color` permet de peindre par zone (dessous plus sombre…).
static func blob(b: LowPolyMesh, center: Vector3, radii: Vector3, subdiv: int, color: Color,
		rng: RandomNumberGenerator = null, jitter: float = 0.1, color_jitter: float = 0.035,
		basis: Basis = Basis.IDENTITY, color_fn: Callable = Callable()) -> void:
	var data: Dictionary = icosphere(subdiv)
	var verts: Array[Vector3] = data["verts"]
	var faces: Array[Vector3i] = data["faces"]
	var pts: Array[Vector3] = []
	for v: Vector3 in verts:
		var k: float = 1.0
		if rng != null and jitter > 0.0:
			k += rng.randf_range(-jitter, jitter)
		pts.append(center + basis * (v * radii * k))
	for f: Vector3i in faces:
		var col: Color = color
		if color_fn.is_valid():
			col = color_fn.call((verts[f.x] + verts[f.y] + verts[f.z]) / 3.0)
		b.tri_c(pts[f.x], pts[f.y], pts[f.z], shade(col, rng, color_jitter), center)


## Solide de révolution autour de l'axe Y local de `xform`.
## Profil : x = rayon, y = hauteur, parcouru de bas en haut par l'extérieur
## (la matière est à gauche du sens de parcours). Une couleur par segment.
static func lathe(b: LowPolyMesh, profile: PackedVector2Array, sides: int, colors: PackedColorArray,
		xform: Transform3D, rng: RandomNumberGenerator = null, color_jitter: float = 0.03,
		squash_z: float = 1.0, angle_offset: float = 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for p: Vector2 in profile:
		var ring := PackedVector3Array()
		for s in sides:
			var a: float = TAU * float(s) / float(sides) + angle_offset
			ring.append(xform * Vector3(cos(a) * p.x, p.y, sin(a) * p.x * squash_z))
		rings.append(ring)
	for i in profile.size() - 1:
		var col: Color = colors[mini(i, colors.size() - 1)]
		var d: Vector2 = profile[i + 1] - profile[i]
		var n2: Vector2 = Vector2(d.y, -d.x).normalized()
		for s in sides:
			var s2: int = (s + 1) % sides
			var am: float = TAU * (float(s) + 0.5) / float(sides) + angle_offset
			var radial := Vector3(cos(am), 0.0, sin(am) * squash_z).normalized()
			var outward: Vector3 = xform.basis * (radial * n2.x + Vector3.UP * n2.y)
			b.quad(rings[i][s], rings[i][s2], rings[i + 1][s2], rings[i + 1][s], shade(col, rng, color_jitter), outward)


## Membre effilé à bouts arrondis entre deux points (bras, jambes, troncs, canne).
static func limb(b: LowPolyMesh, p0: Vector3, p1: Vector3, r0: float, r1: float, sides: int, color: Color,
		rng: RandomNumberGenerator = null, color_jitter: float = 0.02, cap: float = 0.6) -> void:
	var length: float = p0.distance_to(p1)
	var xform := Transform3D(basis_from_y(p1 - p0), p0)
	var profile := PackedVector2Array([
		Vector2(0.0, -r0 * cap), Vector2(r0, 0.0), Vector2(r1, length), Vector2(0.0, length + r1 * cap)])
	lathe(b, profile, sides, PackedColorArray([color]), xform, rng, color_jitter)


## Pavé aux arêtes biseautées (planches, bottes…). 44 triangles.
static func beveled_box(b: LowPolyMesh, xform: Transform3D, size: Vector3, bevel: float, color: Color,
		rng: RandomNumberGenerator = null, color_jitter: float = 0.03) -> void:
	var h: Vector3 = size * 0.5
	var bv: float = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var center: Vector3 = xform.origin
	var col: Color = shade(color, rng, color_jitter)
	var signs := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	# Faces principales.
	for a in 3:
		for sa: float in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			for sg: Vector2 in signs:
				var s := Vector3.ZERO
				s[a] = sa
				s[(a + 1) % 3] = sg.x
				s[(a + 2) % 3] = sg.y
				pts.append(_bevel_point(xform, h, bv, a, s))
			b.quad_c(pts[0], pts[1], pts[2], pts[3], col, center)
	# Biseaux des arêtes.
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2)]:
		var c: int = 3 - pair.x - pair.y
		for sa: float in [-1.0, 1.0]:
			for sb: float in [-1.0, 1.0]:
				var s_lo := Vector3.ZERO
				s_lo[pair.x] = sa
				s_lo[pair.y] = sb
				s_lo[c] = -1.0
				var s_hi: Vector3 = s_lo
				s_hi[c] = 1.0
				b.quad_c(_bevel_point(xform, h, bv, pair.x, s_lo), _bevel_point(xform, h, bv, pair.x, s_hi),
					_bevel_point(xform, h, bv, pair.y, s_hi), _bevel_point(xform, h, bv, pair.y, s_lo), col, center)
	# Coins.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				b.tri_c(_bevel_point(xform, h, bv, 0, s), _bevel_point(xform, h, bv, 1, s),
					_bevel_point(xform, h, bv, 2, s), col, center)


static func _bevel_point(xform: Transform3D, h: Vector3, bv: float, axis: int, s: Vector3) -> Vector3:
	var p := Vector3((h.x - bv) * s.x, (h.y - bv) * s.y, (h.z - bv) * s.z)
	p[axis] = h[axis] * s[axis]
	return xform * p


static func make_instance(parent: Node, mesh: Mesh, xform: Transform3D = Transform3D.IDENTITY,
		shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xform
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
