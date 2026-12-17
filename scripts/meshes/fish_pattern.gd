class_name FishPattern
extends RefCounted
## Motifs des poissons : petites formes décrites une seule fois sur le flanc déplié, puis posées sur le modèle 3D
## (FishMeshBuilder) et sur le portrait 2D (FishIcon), qui se ressemblent donc toujours.
##
## Repère du flanc : x = t (0 queue, 1 museau), y = v (0 arête du dos, 2,5 milieu du flanc, 5 arête du ventre).
## Chaque forme : { points: PackedVector2Array, color: Color, layer: int } ; une couche haute couvre les basses.

const BELLY: float = 5.0
## Clipper arrondit à quelques décimales : on découpe dans un repère agrandi, à peu près carré.
const SCALE := Vector2(1000.0, 100.0)


static func shapes(data: FishData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(data.id)
	var col: Color = data.color_pattern
	match data.pattern:
		FishData.Pattern.STRIPES:
			_stripes(out, data, rng, col)
		FishData.Pattern.SPOTS:
			_spots(out, data, rng, col)
		FishData.Pattern.SADDLES:
			_saddles(out, data, rng, col)
		FishData.Pattern.PIKE:
			_pike(out, data, rng, col)
		FishData.Pattern.KOI:
			_koi(out, data, rng, col)
		FishData.Pattern.MIRROR:
			_mirror(out, data, rng, col)
		FishData.Pattern.LATERAL:
			_lateral(out, data, col)
		FishData.Pattern.BLOTCHES:
			_blotches(out, data, rng, col)
		FishData.Pattern.SCALES:
			_scales(out, data, rng, col)
		FishData.Pattern.STARS:
			_stars(out, data, rng, col)
		FishData.Pattern.MARBLE:
			_marble(out, data, rng, col)
	_gill(out, data)
	return out


## Découpe une forme par une autre, dans le repère du flanc.
static func clip(a: PackedVector2Array, b: PackedVector2Array) -> Array[PackedVector2Array]:
	var big := Transform2D(0.0, SCALE, 0.0, Vector2.ZERO)
	var out: Array[PackedVector2Array] = []
	for part: PackedVector2Array in Geometry2D.intersect_polygons(big * a, big * b):
		if part.size() >= 3:
			out.append(big.affine_inverse() * part)
	return out


# --- Motifs --------------------------------------------------------------------

## Perche : barres qui partent du dos et s'amincissent, longues et courtes en alternance.
static func _stripes(out: Array[Dictionary], _data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for i in 6:
		var t: float = 0.2 + i * 0.1 + rng.randf_range(-0.008, 0.008)
		var down: float = (3.55 if i % 2 == 0 else 2.75) + rng.randf_range(-0.15, 0.15)
		var w: float = 0.026 if i % 2 == 0 else 0.019
		_add(out, [Vector2(t - w, 0.0), Vector2(t + w, 0.0), Vector2(t + w * 0.8, down * 0.6), Vector2(t - 0.004, down), Vector2(t - w * 0.9, down * 0.6)], col)


## Points irréguliers semés sur le dos et les flancs.
static func _spots(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for i in 26:
		var t: float = 0.1 + 0.62 * fposmod(i * 0.618 + 0.1, 1.0)
		_blob(out, data, rng, Vector2(t, rng.randf_range(0.3, 3.1)), rng.randf_range(0.008, 0.019), col)


## Sandre : selles sombres sur le dos, qui se défont en taches sur les flancs.
static func _saddles(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for i in 8:
		var t: float = 0.14 + i * 0.078
		var w: float = rng.randf_range(0.017, 0.027)
		_add(out, [Vector2(t - w, 0.0), Vector2(t + w, 0.0), Vector2(t + w * 0.7, rng.randf_range(1.6, 2.0)), Vector2(t - w * 0.5, rng.randf_range(2.0, 2.4))], col)
		_blob(out, data, rng, Vector2(t + rng.randf_range(-0.02, 0.02), rng.randf_range(2.6, 3.0)), rng.randf_range(0.007, 0.013), col.lerp(data.color_side, 0.25))


## Brochet : rangées de virgules claires, un peu penchées, en quinconce.
static func _pike(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for row in 5:
		for i in 10:
			var t: float = 0.12 + i * 0.064 + (0.032 if row % 2 == 1 else 0.0) + rng.randf_range(-0.008, 0.008)
			var v: float = 1.0 + row * 0.55 + rng.randf_range(-0.07, 0.07)
			var w: float = rng.randf_range(0.013, 0.021)
			_add(out, [Vector2(t - w, v + 0.1), Vector2(t - w * 0.3, v - 0.13), Vector2(t + w, v - 0.1), Vector2(t + w * 0.3, v + 0.13)],
				col.lerp(data.color_side, 0.12 * row * rng.randf()))


## Koï : grandes plaques sur le dos, calotte sur la tête et quelques points d'encre.
static func _koi(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for p: Vector3 in [Vector3(0.2, 0.7, 0.075), Vector3(0.43, 1.1, 0.12), Vector3(0.65, 0.6, 0.07), Vector3(0.87, 0.4, 0.06)]:
		_blob(out, data, rng, Vector2(p.x, p.y), p.z, col, 0, 9)
	var ink: Color = Palette.get_default().text
	for p: Vector3 in [Vector3(0.31, 1.5, 0.02), Vector3(0.52, 0.5, 0.026), Vector3(0.58, 2.2, 0.016), Vector3(0.14, 1.9, 0.014), Vector3(0.71, 1.7, 0.014)]:
		_blob(out, data, rng, Vector2(p.x, p.y), p.z, ink, 1)


## Carpe miroir : quelques très grandes écailles brillantes, bordées d'ombre.
static func _mirror(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	var rim: Color = data.color_back.lerp(data.color_side, 0.35)
	for i in 7:
		_plate(out, data, Vector2(0.17 + i * 0.085, 2.5 + rng.randf_range(-0.1, 0.1)), rng.randf_range(0.038, 0.046), col, rim)
	for i in 5:
		_plate(out, data, Vector2(0.27 + i * 0.09, 0.85 + rng.randf_range(-0.1, 0.1)), rng.randf_range(0.034, 0.042), col, rim)
	for p: Vector2 in [Vector2(0.3, 3.55), Vector2(0.64, 3.5)]:
		_plate(out, data, p, 0.03, col, rim)


static func _plate(out: Array[Dictionary], data: FishData, at: Vector2, r: float, col: Color, rim: Color) -> void:
	_round(out, data, at, r, rim, 0)
	_round(out, data, at + Vector2(r * 0.12, -0.04), r * 0.74, col, 1)


## Ablette : bande brillante le long du flanc, soulignée d'un trait clair.
static func _lateral(out: Array[Dictionary], data: FishData, col: Color) -> void:
	var shine: Color = data.color_belly.lightened(0.3)
	for i in 8:
		var t0: float = 0.08 + i * 0.082
		var t1: float = t0 + 0.082
		_add(out, [Vector2(t0, 2.05), Vector2(t1, 2.05), Vector2(t1, 2.42), Vector2(t0, 2.42)], col)
		_add(out, [Vector2(t0, 2.42), Vector2(t1, 2.42), Vector2(t1, 2.55), Vector2(t0, 2.55)], shine)


## Goujon : file de taches sombres au milieu du flanc, petits points sur le dos.
static func _blotches(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for i in 8:
		_blob(out, data, rng, Vector2(0.13 + i * 0.08, 2.4), rng.randf_range(0.019, 0.025), col)
	for i in 12:
		_blob(out, data, rng, Vector2(0.12 + i * 0.052, rng.randf_range(0.4, 1.5)), rng.randf_range(0.007, 0.012), col.lerp(data.color_back, 0.35))


## Écailles : croissants discrets en quinconce, qui s'effacent vers la queue et le ventre.
static func _scales(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for row in 6:
		for i in 10:
			var t: float = 0.14 + i * 0.061 + (0.03 if row % 2 == 1 else 0.0)
			if t > 0.72:
				continue
			var v: float = 0.55 + row * 0.52
			var under: Color = data.color_back if v < 2.0 else (data.color_side if v < 3.0 else data.color_belly)
			var c: Color = under.lerp(col if v >= 2.0 else col.lightened(0.12), rng.randf_range(0.45, 0.75) * (1.0 if v < 3.0 else 0.45))
			# Croissant ouvert vers la tête : deux pans minces qui se rejoignent côté queue.
			_add(out, [Vector2(t, v), Vector2(t + 0.02, v - 0.24), Vector2(t + 0.026, v - 0.24), Vector2(t + 0.012, v)], c)
			_add(out, [Vector2(t, v), Vector2(t + 0.012, v), Vector2(t + 0.026, v + 0.24), Vector2(t + 0.02, v + 0.24)], c)


## Ciel étoilé : étoiles à quatre branches et poussière claire.
static func _stars(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	var k: float = _v_per_length(data)
	for p: Vector3 in [Vector3(0.2, 1.6, 0.028), Vector3(0.36, 2.5, 0.042), Vector3(0.48, 0.9, 0.034), Vector3(0.6, 2.2, 0.036),
			Vector3(0.72, 1.2, 0.024), Vector3(0.27, 3.1, 0.02)]:
		var at := Vector2(p.x, p.y)
		var r: float = p.z
		var thin: float = r * 0.2
		_add(out, [at + Vector2(-r, 0.0), at + Vector2(0.0, -thin * k), at + Vector2(r, 0.0), at + Vector2(0.0, thin * k)], col)
		_add(out, [at + Vector2(-thin, 0.0), at + Vector2(0.0, -r * k), at + Vector2(thin, 0.0), at + Vector2(0.0, r * k)], col, 1)
	for i in 22:
		var t: float = 0.1 + 0.68 * fposmod(i * 0.618, 1.0)
		_round(out, data, Vector2(t, rng.randf_range(0.3, 3.3)), rng.randf_range(0.003, 0.0065), col.lerp(data.color_fin, rng.randf() * 0.6), 0, 5)


## Silure : marbrures irrégulières, claires, plus rares vers la tête.
static func _marble(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, col: Color) -> void:
	for i in 30:
		var t: float = 0.07 + 0.72 * pow(fposmod(i * 0.618, 1.0), 1.15)
		_blob(out, data, rng, Vector2(t, rng.randf_range(0.5, 3.0)), rng.randf_range(0.01, 0.028), col.lerp(data.color_side, rng.randf_range(0.0, 0.5)))


## Bord de l'ouïe, sur toutes les espèces : sépare la tête du corps.
static func _gill(out: Array[Dictionary], data: FishData) -> void:
	var col: Color = data.color_side.lerp(data.color_back, 0.6)
	for i in 4:
		var v0: float = 1.3 + i * 0.6
		var v1: float = v0 + 0.6
		var t0: float = 0.775 - 0.03 * sin(PI * i / 4.0)
		var t1: float = 0.775 - 0.03 * sin(PI * (i + 1) / 4.0)
		_add(out, [Vector2(t0, v0), Vector2(t0 + 0.011, v0), Vector2(t1 + 0.011, v1), Vector2(t1, v1)], col, 2)


# --- Formes -------------------------------------------------------------------

## Hauteur en v d'une longueur exprimée en parts de la longueur du poisson, au milieu du flanc.
static func _v_per_length(data: FishData) -> float:
	return 1.0 / (0.31 * data.height_ratio)


static func _round(out: Array[Dictionary], data: FishData, at: Vector2, r: float, col: Color, layer: int = 0, sides: int = 7) -> void:
	var k: float = _v_per_length(data)
	var pts: Array = []
	for i in sides:
		var a: float = TAU * i / sides
		pts.append(at + Vector2(cos(a) * r, sin(a) * r * k))
	_add(out, pts, col, layer)


## Tache irrégulière mais toujours convexe.
static func _blob(out: Array[Dictionary], data: FishData, rng: RandomNumberGenerator, at: Vector2, r: float, col: Color,
		layer: int = 0, sides: int = 7) -> void:
	var k: float = _v_per_length(data)
	var pts := PackedVector2Array()
	for i in sides:
		var a: float = TAU * (i + rng.randf_range(-0.25, 0.25)) / sides
		pts.append(Vector2(cos(a) * 1.25, sin(a)) * rng.randf_range(0.7, 1.15) * r)
	var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
	var placed: Array = []
	for i in hull.size() - 1:  # le dernier point répète le premier
		placed.append(at + Vector2(hull[i].x, hull[i].y * k))
	_add(out, placed, col, layer)


## Ajoute une forme, coupée aux arêtes du dos et du ventre.
static func _add(out: Array[Dictionary], pts: Array, col: Color, layer: int = 0) -> void:
	var limits := PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.97, 0.0), Vector2(0.97, BELLY), Vector2(0.03, BELLY)])
	for part: PackedVector2Array in clip(PackedVector2Array(pts), limits):
		out.append({"points": part, "color": col, "layer": layer})
