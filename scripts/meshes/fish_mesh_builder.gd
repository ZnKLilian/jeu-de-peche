class_name FishMeshBuilder
extends RefCounted
## Génère un poisson low-poly à partir d'une FishData ; les motifs (FishPattern) sont posés à plat sur les facettes.
## Le corps est orienté vers +X (tête), le dos vers +Y.

const T_SAMPLES := [0.0, 0.1, 0.22, 0.36, 0.5, 0.64, 0.77, 0.88, 0.96, 1.0]
const SIDES: int = 10
const FIN_HALF_THICKNESS: float = 0.006


static func build(data: FishData, seed_value: int = 1) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pal: Palette = Palette.get_default()
	var L: float = data.length
	var H: float = L * data.height_ratio
	var W: float = L * data.width_ratio

	# Anneaux du corps.
	var rings: Array[PackedVector3Array] = []
	for tv: float in T_SAMPLES:
		var f: float = radius_at(tv, data.head_bluntness)
		var ring := PackedVector3Array()
		for s in SIDES:
			var a: float = TAU * float(s) / float(SIDES)
			var y: float = cos(a) * H * 0.5 * f
			if y < 0.0:
				y *= 1.06
			ring.append(Vector3((tv - 0.5) * L, y, sin(a) * W * 0.5 * f))
		rings.append(ring)

	for i in rings.size() - 1:
		var t_mid: float = (float(T_SAMPLES[i]) + float(T_SAMPLES[i + 1])) * 0.5
		var axis := Vector3((t_mid - 0.5) * L, 0.0, 0.0)
		var f_mid: float = maxf(radius_at(t_mid, data.head_bluntness), 0.05)
		for s in SIDES:
			var s2: int = (s + 1) % SIDES
			var a0: Vector3 = rings[i][s]
			var a1: Vector3 = rings[i][s2]
			var b0: Vector3 = rings[i + 1][s]
			var b1: Vector3 = rings[i + 1][s2]
			var yn: float = ((a0 + a1 + b0 + b1).y * 0.25) / (H * 0.5 * f_mid)
			var col: Color = _body_color(data, yn, rng)
			b.quad_c(a0, a1, b1, b0, col, axis)

	# Fermeture côté queue.
	var tail_x: float = -0.5 * L
	for s in SIDES:
		b.tri(rings[0][s], rings[0][(s + 1) % SIDES], Vector3(tail_x, 0.0, 0.0), data.color_side, Vector3.LEFT)

	# Yeux : blanc mat + pupille.
	var t_eye: float = 0.86
	var f_eye: float = radius_at(t_eye, data.head_bluntness)
	var eye_r: float = 0.05 * L
	for side: float in [-1.0, 1.0]:
		var eye_c := Vector3((t_eye - 0.5) * L, 0.28 * H * 0.5 * f_eye,
			side * W * 0.5 * f_eye * 0.92)
		LowPolyShapes.blob(b, eye_c, Vector3(eye_r, eye_r, eye_r * 0.6), 0, pal.panel, null, 0.0, 0.0)
		LowPolyShapes.blob(b, eye_c + Vector3(eye_r * 0.15, 0.0, side * eye_r * 0.45),
			Vector3(eye_r, eye_r, eye_r * 0.5) * 0.6, 0, data.eye_color if data.eye_color.a > 0.0 else pal.text, null, 0.0, 0.0)

	_add_fins(b, data, L, H, W)
	_add_pattern(b, data, rings, L, rng)
	_add_barbels(b, data, L, H, W)
	return b.commit(LowPolyShapes.MATTE)


## Rayon relatif du corps (0 à 1) le long du poisson : t = 0 queue, t = 1 museau.
static func radius_at(t: float, bluntness: float) -> float:
	if t < 0.55:
		return lerpf(0.16, 1.0, smoothstep(0.0, 0.55, t))
	var u: float = (t - 0.55) / 0.45
	return pow(maxf(1.0 - u * u, 0.0), lerpf(0.9, 0.35, bluntness))


static func _body_color(data: FishData, yn: float, rng: RandomNumberGenerator) -> Color:
	var col: Color = data.color_side
	if yn > 0.38:
		col = data.color_back
	elif yn < -0.42:
		col = data.color_belly
	return LowPolyShapes.shade(col, rng, 0.03)


## Découpe chaque forme du motif selon les triangles du corps, pour qu'elle en épouse exactement les facettes.
static func _add_pattern(b: LowPolyMesh, data: FishData, rings: Array[PackedVector3Array], L: float, rng: RandomNumberGenerator) -> void:
	@warning_ignore("integer_division")
	var half: int = SIDES / 2
	for shape: Dictionary in FishPattern.shapes(data):
		var points: PackedVector2Array = shape["points"]
		var color: Color = LowPolyShapes.shade(shape["color"], rng, 0.02)
		var lift: float = (0.0025 + 0.002 * int(shape["layer"])) * L
		var box := Rect2(points[0], Vector2.ZERO)
		for p: Vector2 in points:
			box = box.expand(p)
		for i in rings.size() - 1:
			var t0: float = T_SAMPLES[i]
			var t1: float = T_SAMPLES[i + 1]
			if box.end.x <= t0 or box.position.x >= t1:
				continue
			for s in range(maxi(floori(box.position.y), 0), mini(ceili(box.end.y), half)):
				for mirrored: bool in [false, true]:
					# Mêmes coins et même diagonale que le quadrilatère du corps.
					var va: float = float(s + 1) if mirrored else float(s)
					var vb: float = float(s) if mirrored else float(s + 1)
					var ka: int = SIDES - 1 - s if mirrored else s
					var kb: int = (ka + 1) % SIDES
					var a0: Vector3 = rings[i][ka]
					var a1: Vector3 = rings[i][kb]
					var b0: Vector3 = rings[i + 1][ka]
					var b1: Vector3 = rings[i + 1][kb]
					_add_patch(b, points, color, lift, Vector2(t0, vb), Vector2(t1, vb), Vector2(t0, va), a1, b1, a0)
					_add_patch(b, points, color, lift, Vector2(t1, va), Vector2(t0, va), Vector2(t1, vb), b0, a0, b1)


## Partie de la forme qui tombe dans un triangle du corps. `c`, `ct`, `cv` : coin, voisin le long de t, voisin le long
## de v (repère du flanc) ; `p`, `pt`, `pv` : les mêmes en 3D.
static func _add_patch(b: LowPolyMesh, points: PackedVector2Array, color: Color, lift: float, c: Vector2, ct: Vector2, cv: Vector2,
		p: Vector3, pt: Vector3, pv: Vector3) -> void:
	var normal: Vector3 = (pt - p).cross(pv - p)
	if normal.length_squared() < 1e-14:
		return
	normal = normal.normalized()
	var mid: Vector3 = (p + pt + pv) / 3.0
	if normal.dot(Vector3(0.0, mid.y, mid.z)) < 0.0:
		normal = -normal
	for part: PackedVector2Array in FishPattern.clip(points, PackedVector2Array([c, ct, cv])):
		var verts := PackedVector3Array()
		for q: Vector2 in part:
			verts.append(p + (pt - p) * ((q.x - c.x) / (ct.x - c.x)) + (pv - p) * ((q.y - c.y) / (cv.y - c.y)) + normal * lift)
		for k in range(1, verts.size() - 1):
			b.tri(verts[0], verts[k], verts[k + 1], color, normal)


## Barbillons au coin de la bouche ; les très longs (silure) ont en plus une paire courte sous le menton.
static func _add_barbels(b: LowPolyMesh, data: FishData, L: float, H: float, W: float) -> void:
	if data.barbels <= 0.0:
		return
	var t: float = 0.94
	var f: float = radius_at(t, data.head_bluntness)
	var reach: float = data.barbels * L
	var col: Color = data.color_back.lerp(data.color_side, 0.4)
	for side: float in [-1.0, 1.0]:
		var root := Vector3((t - 0.5) * L, -0.1 * H * f, side * W * 0.42 * f)
		var elbow: Vector3 = root + Vector3(0.1, -0.2, side * 0.45) * reach
		LowPolyShapes.limb(b, root, elbow, 0.008 * L, 0.006 * L, 5, col, null, 0.0, 0.2)
		LowPolyShapes.limb(b, elbow, elbow + Vector3(-0.4, -0.25, side * 0.25) * reach, 0.006 * L, 0.002 * L, 5, col, null, 0.0, 0.2)
		if data.barbels > 0.2:
			var chin := Vector3((t - 0.54) * L, -0.42 * H * f, side * W * 0.22 * f)
			LowPolyShapes.limb(b, chin, chin + Vector3(-0.08, -0.3, side * 0.08) * reach, 0.006 * L, 0.002 * L, 5, col, null, 0.0, 0.2)


static func _add_fins(b: LowPolyMesh, data: FishData, L: float, H: float, W: float) -> void:
	var fin: Color = data.color_fin
	var th: float = FIN_HALF_THICKNESS * L
	var x_t: float = -0.5 * L
	var ped: float = 0.16 * H * 0.5

	# Queue (fourchue selon tail_fork).
	var root_top := Vector3(x_t + 0.03 * L, ped, 0.0)
	var root_bot := Vector3(x_t + 0.03 * L, -ped, 0.0)
	var tip_top := Vector3(x_t - 0.24 * L, 0.38 * H, 0.0)
	var tip_bot := Vector3(x_t - 0.24 * L, -0.38 * H, 0.0)
	var notch := Vector3(x_t - 0.24 * L * (1.0 - data.tail_fork * 0.7), 0.0, 0.0)
	b.double_tri(root_top, tip_top, notch, fin, Vector3.BACK, th)
	b.double_tri(root_top, notch, root_bot, fin, Vector3.BACK, th)
	b.double_tri(root_bot, notch, tip_bot, fin.darkened(0.05), Vector3.BACK, th)

	# Dorsale.
	var t0: float = data.dorsal_position - 0.13
	var t1: float = data.dorsal_position + 0.1
	var y0: float = H * 0.5 * radius_at(t0, data.head_bluntness) * 0.92
	var y1: float = H * 0.5 * radius_at(t1, data.head_bluntness) * 0.92
	var apex := Vector3((t0 - 0.5) * L - 0.04 * L, maxf(y0, y1) + data.dorsal_size * 0.45 * H, 0.0)
	b.double_tri(Vector3((t0 - 0.5) * L, y0, 0.0), apex, Vector3((t1 - 0.5) * L, y1, 0.0), fin, Vector3.BACK, th)

	# Pectorales.
	var tp: float = 0.7
	var fp: float = radius_at(tp, data.head_bluntness)
	for side: float in [-1.0, 1.0]:
		var root := Vector3((tp - 0.5) * L, -0.25 * H * 0.5 * fp, side * W * 0.5 * fp * 0.9)
		var p1: Vector3 = root + Vector3(-0.09 * L, 0.0, 0.0)
		var p2: Vector3 = root + Vector3(-0.15 * L, -0.1 * H, side * 0.12 * W)
		var nrm: Vector3 = (p1 - root).cross(p2 - root)
		b.double_tri(root, p1, p2, fin, nrm, th)

	# Anale et ventrale.
	for spec: Vector2 in [Vector2(0.27, 0.8), Vector2(0.5, 0.6)]:
		var tv: float = spec.x
		var yb: float = -H * 0.5 * radius_at(tv, data.head_bluntness) * 1.0
		var a := Vector3((tv - 0.5) * L + 0.05 * L, yb, 0.0)
		var c := Vector3((tv - 0.5) * L - 0.06 * L, yb * 0.9, 0.0)
		var tip := Vector3((tv - 0.5) * L - 0.08 * L, yb - 0.2 * H * spec.y, 0.0)
		b.double_tri(a, tip, c, fin, Vector3.BACK, th)
