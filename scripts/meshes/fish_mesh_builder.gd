class_name FishMeshBuilder
extends RefCounted
## Génère un poisson low-poly (200 à 400 triangles) à partir d'une FishData.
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
			var col: Color = _body_color(data, t_mid, yn, rng)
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
			Vector3(eye_r, eye_r, eye_r * 0.5) * 0.6, 0, pal.text, null, 0.0, 0.0)

	_add_fins(b, data, L, H, W)
	return b.commit(LowPolyShapes.MATTE)


## Rayon relatif du corps (0 à 1) le long du poisson : t = 0 queue, t = 1 museau.
static func radius_at(t: float, bluntness: float) -> float:
	if t < 0.55:
		return lerpf(0.16, 1.0, smoothstep(0.0, 0.55, t))
	var u: float = (t - 0.55) / 0.45
	return pow(maxf(1.0 - u * u, 0.0), lerpf(0.9, 0.35, bluntness))


static func _body_color(data: FishData, t: float, yn: float, rng: RandomNumberGenerator) -> Color:
	var col: Color = data.color_side
	if yn > 0.38:
		col = data.color_back
	elif yn < -0.42:
		col = data.color_belly
	match data.pattern:
		FishData.Pattern.STRIPES:
			if t > 0.2 and t < 0.78 and yn > -0.35 and int(floor(t * 9.0)) % 2 == 0:
				col = data.color_pattern
		FishData.Pattern.SPOTS:
			if yn > -0.3 and t > 0.12 and t < 0.86 and rng.randf() < 0.3:
				col = data.color_pattern
	return LowPolyShapes.shade(col, rng, 0.03)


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
