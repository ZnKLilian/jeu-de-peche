class_name PondZone
extends Node3D
## Zone de l'étang à l'échelle réelle (pêcheur d'environ 1,80 m) : étang d'une soixantaine de mètres,
## ponton, bosquets et prairies sur environ 340 m de diamètre praticable, collines et montagnes au loin.
## Tout est généré à partir d'une graine ; le décor répété (arbres, rochers, buissons, herbe) est instancié.

const WALK_RADIUS: float = 170.0       ## distance au centre de l'étang au-delà de laquelle on ne marche plus
const DOCK_HALF_WIDTH: float = 0.95
const PATH_SPAN: float = 160.0         ## côté de la carte du sentier, en mètres
const MAP_SPAN: float = 380.0          ## côté des cartes de hauteur et de teinte lues par l'herbe
const GROUND_SHADER: Shader = preload("res://shaders/ground.gdshader")
const CELL: float = 8.0                ## taille des cases du hachage spatial du décor

@export var seed_value: int = 7
@export var pond_center: Vector2 = Vector2(0.0, -2.0)
@export var pond_radii: Vector2 = Vector2(30.0, 22.0)
## Terrain : grille dont les cases grandissent avec la distance (fines près de l'étang, larges au loin).
@export var terrain_cells: int = 220
@export var terrain_half_span: float = 430.0
@export var terrain_center_spacing: float = 1.3
## Direction (depuis le centre de l'étang) de la rive où se trouve le ponton.
@export var dock_direction: Vector2 = Vector2(-0.72, 0.69)
@export var dock_length: float = 9.0
@export var dock_width: float = 2.0
@export var deck_height: float = 0.6
@export var cast_distance: float = 12.0

var fisher_transform: Transform3D
## Spots de pêche : bout du ponton, gros rocher plat, petit ponton de la roselière.
var spots: Array[FishingSpot] = []
var bobber_position: Vector3
var water: WaterSurface

var _pal: Palette
var _noise: FastNoiseLite
var _rng: RandomNumberGenerator
var _dock_root: Vector2
var _dock_end: Vector2
var _placed: Dictionary = {}           # Vector2i -> Array[Vector3] (x, z, rayon) déjà posés
var _obstacles: Dictionary = {}        # Vector2i -> Array[Vector3] (x, z, rayon) infranchissables
var _floaters: Array[Node3D] = []
var _float_bases: Array[float] = []
var _clouds: Array[Node3D] = []
var _piers: Array = []                 # [racine: Vector2, bout: Vector2, demi-largeur, hauteur du plancher]
var _rock_spot: Transform3D            # dalle du gros rocher (origine au centre, -Z vers l'eau)
var _signs: Array[Transform3D] = []    # panneaux des spots
var _reed_spots: Array[Vector2] = []   # touffes de roseaux imposées
## Comptoir de vente de l'étang, à quelques pas du ponton.
var stand: MarketStand
var grass: GrassField
var _path_image: Image                 # distance au sentier en mètres (plafonnée à 3)
var _path_texture: ImageTexture
var _stand_xform: Transform3D


func _ready() -> void:
	_pal = Palette.get_default()
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_value
	_noise = FastNoiseLite.new()
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.05
	_compute_layout()
	_compute_paths()
	_build_terrain()
	_build_water()
	_build_pier(_dock_root, _dock_end, dock_width, deck_height)
	_build_pier(_piers[1][0], _piers[1][1], 1.6, _piers[1][3])
	_build_spot_props()
	_build_stand()
	_build_reeds()
	_build_rocks()
	_build_trees()
	_build_bushes()
	_build_lily_pads()
	_build_grass()
	_build_flowers()
	_build_clouds()


func _process(delta: float) -> void:
	for i in _floaters.size():
		var n: Node3D = _floaters[i]
		n.position.y = water.height_at(n.global_position) + _float_bases[i]
	for c: Node3D in _clouds:
		# Dérive lente autour de la vallée : jamais de nuage qui disparaît d'un coup.
		c.transform = Transform3D(Basis(Vector3.UP, delta * 0.0035), Vector3.ZERO) * c.transform


# --- Relief -------------------------------------------------------------------

## Distance signée approximative au bord de l'étang, en mètres (négative dans l'eau).
func pond_sdf(p: Vector2) -> float:
	var q: Vector2 = p - pond_center
	var ang: float = atan2(q.y, q.x)
	var wobble: float = 1.0 + 0.07 * sin(3.0 * ang + 0.6) + 0.045 * sin(5.0 * ang + 2.1)
	var e: float = Vector2(q.x / pond_radii.x, q.y / pond_radii.y).length()
	var near: float = (e - wobble) * minf(pond_radii.x, pond_radii.y)
	if near < 20.0:
		return near
	# Loin de l'étang : distance radiale, plus fidèle que l'approximation elliptique.
	var far: float = q.length() - (pond_radii.x + pond_radii.y) * 0.5 * wobble
	return lerpf(near, far, smoothstep(20.0, 40.0, near))


func ground_height(p: Vector2) -> float:
	var d: float = pond_sdf(p)
	var n: float = _noise.get_noise_2d(p.x, p.y)
	if d < 0.0:
		return -0.3 - smoothstep(0.0, 9.0, -d) * 3.4 + n * 0.15
	var r: float = (p - pond_center).length()
	var rolling: float = (_noise.get_noise_2d(p.x * 0.35 + 70.0, p.y * 0.35) * 0.5 + 0.5) * 4.5 * smoothstep(5.0, 45.0, d)
	var bumps: float = n * 0.35 * smoothstep(2.0, 10.0, d)
	var mountains: float = smoothstep(WALK_RADIUS + 20.0, 330.0, r) \
		* (38.0 + 26.0 * _noise.get_noise_2d(p.x * 0.12 + 200.0, p.y * 0.12))
	return -0.3 + smoothstep(0.0, 3.0, d) * 0.9 + rolling + bumps + mountains


func ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x, ground_height(p), p.y)


func _compute_layout() -> void:
	var dir: Vector2 = dock_direction.normalized()
	var r: float = 0.0
	while r < 80.0 and ground_height(pond_center + dir * r) < 0.0:
		r += 0.05
	_dock_root = pond_center + dir * (r + 1.0)
	_dock_end = _dock_root - dir * dock_length
	var dir3 := Vector3(dir.x, 0.0, dir.y)
	var end3 := Vector3(_dock_end.x, deck_height, _dock_end.y)
	fisher_transform = Transform3D(Basis.looking_at(-dir3, Vector3.UP), end3 + dir3 * 0.25)
	var bob: Vector2 = _dock_end - dir * cast_distance
	bobber_position = Vector3(bob.x, 0.0, bob.y)
	_piers.append([_dock_root, _dock_end, DOCK_HALF_WIDTH, deck_height])
	_compute_spots()


## Premier point de terre ferme en partant du centre de l'étang dans la direction `dir`.
func _shore_along(dir: Vector2) -> Vector2:
	var r: float = 0.0
	while r < 120.0 and ground_height(pond_center + dir * r) < 0.0:
		r += 0.05
	return pond_center + dir * r


func _compute_spots() -> void:
	var dir: Vector2 = dock_direction.normalized()
	var dir3 := Vector3(dir.x, 0.0, dir.y)
	var side3 := Vector3(-dir.y, 0.0, dir.x)
	var root3 := Vector3(_dock_root.x, 0.0, _dock_root.y)

	var dock := FishingSpot.new()
	dock.display_name = "Bout du ponton"
	dock.seat = fisher_transform
	dock.approach = fisher_transform.origin + dir3 * 1.4
	dock.cast_min = 6.0
	dock.cast_max = 17.0
	dock.weights = {&"gardon": 1.5, &"ablette": 1.5, &"carpe_koi": 1.0}
	spots.append(dock)
	_signs.append(Transform3D(Basis.looking_at(dir3, Vector3.UP), root3 + side3 * 1.5 + dir3 * 0.6))

	# Gros rocher plat, à moitié dans l'eau : on s'assoit sur son bord, jambes au-dessus de l'eau.
	var rdir: Vector2 = dir.rotated(1.75)
	var rdir3 := Vector3(rdir.x, 0.0, rdir.y)
	var rside3 := Vector3(-rdir.y, 0.0, rdir.x)
	var shore: Vector2 = _shore_along(rdir)
	var center: Vector2 = shore - rdir * 0.7
	var top: float = 0.55
	_rock_spot = Transform3D(Basis.looking_at(-rdir3, Vector3.UP), Vector3(center.x, top - 0.65, center.y))
	var rock := FishingSpot.new()
	rock.display_name = "Gros rocher"
	rock.seat = Transform3D(_rock_spot.basis, Vector3(center.x, top, center.y) - rdir3 * 0.92)
	var land: Vector2 = shore + rdir * 1.9
	rock.approach = Vector3(land.x, maxf(ground_height(land), 0.0), land.y)
	rock.cast_min = 5.0
	rock.cast_max = 15.0
	rock.weights = {&"perche": 2.5, &"goujon": 2.0, &"sandre": 2.5, &"silure": 2.0}
	spots.append(rock)
	_insert(_placed, center, 4.0)  # rive dégagée autour du rocher : rien ne masque la vue de pêche
	_insert(_obstacles, center, 1.15)
	var sign_at: Vector2 = land + Vector2(rside3.x, rside3.z) * 1.1
	_signs.append(Transform3D(Basis.looking_at(rdir3, Vector3.UP), ground_point(sign_at)))
	_insert(_placed, shore + rdir * 4.5, 4.5)

	# Petit ponton de la roselière.
	var pdir: Vector2 = dir.rotated(-1.9)
	var pdir3 := Vector3(pdir.x, 0.0, pdir.y)
	var pside: Vector2 = Vector2(-pdir.y, pdir.x)
	var pshore: Vector2 = _shore_along(pdir)
	var proot: Vector2 = pshore + pdir * 0.8
	var pend: Vector2 = proot - pdir * 4.0
	var pdeck: float = 0.5
	_piers.append([proot, pend, 0.8, pdeck])
	var pier := FishingSpot.new()
	pier.display_name = "Roselière"
	var pend3 := Vector3(pend.x, pdeck, pend.y)
	pier.seat = Transform3D(Basis.looking_at(-pdir3, Vector3.UP), pend3 + pdir3 * 0.25)
	pier.approach = pend3 + pdir3 * 1.4
	pier.cast_min = 5.0
	pier.cast_max = 14.0
	pier.weights = {&"rotengle": 2.0, &"tanche": 2.5, &"brochet": 2.5, &"carpe_miroir": 2.0}
	spots.append(pier)
	var psign: Vector2 = proot + pside * 1.4 + pdir * 0.6
	_signs.append(Transform3D(Basis.looking_at(pdir3, Vector3.UP), ground_point(psign)))
	_insert(_placed, pshore + pdir * 4.5, 4.5)
	_insert(_placed, pend, 2.5)
	for k: float in [-1.0, 1.0]:
		_reed_spots.append(pshore + pside * k * 2.7 - pdir * 0.6)
		_reed_spots.append(pshore + pside * k * 4.2 - pdir * 0.3)
	# Comptoir de l'étang : sur la rive, à quelques pas de l'entrée du ponton, tourné vers le chemin.
	var sside: Vector2 = Vector2(-dir.y, dir.x)
	var spos: Vector2 = _dock_root + dir * 5.5 - sside * 4.2
	var path: Vector2 = _dock_root + dir * 2.5
	var face: Vector3 = Vector3(path.x - spos.x, 0.0, path.y - spos.y).normalized()
	_stand_xform = Transform3D(Basis.looking_at(face, Vector3.UP), Vector3(spos.x, ground_height(spos), spos.y))
	_insert(_placed, spos, 5.0)
	for local: Vector3 in [Vector3(-0.85, 0.0, 0.45), Vector3(0.0, 0.0, 0.45), Vector3(0.85, 0.0, 0.45),
			Vector3(-0.6, 0.0, 1.2), Vector3(0.6, 0.0, 1.2)]:
		var w: Vector3 = _stand_xform * local
		_insert(_obstacles, Vector2(w.x, w.z), 0.75)
	for local: Vector3 in [Vector3(-1.75, 0.0, -0.5), Vector3(1.75, 0.0, -0.45)]:
		var w2: Vector3 = _stand_xform * local
		_insert(_obstacles, Vector2(w2.x, w2.z), 0.45)
	for t: Transform3D in _signs:
		_insert(_obstacles, Vector2(t.origin.x, t.origin.z), 0.25)
		_insert(_placed, Vector2(t.origin.x, t.origin.z), 0.6)


## Sentier de terre battue : il longe la rive et relie les trois spots et le comptoir.
func _compute_paths() -> void:
	var n: int = 400
	_path_image = Image.create_empty(n, n, false, Image.FORMAT_RF)
	_path_image.fill(Color(3.0, 0.0, 0.0))
	var dir: Vector2 = dock_direction.normalized()
	var shore_walk: Array[Vector2] = []
	for i in 31:
		var t: float = float(i) / 30.0
		var d: Vector2 = dir.rotated(lerpf(-1.9, 1.75, t))
		shore_walk.append(_shore_along(d) + d * (3.9 + 0.7 * sin(t * 23.0)))
	for i in shore_walk.size() - 1:
		_stamp_path(shore_walk[i], shore_walk[i + 1])
	_stamp_path(_dock_root, _dock_root + dir * 3.6)
	_stamp_path(_piers[1][0], shore_walk[0])
	var rock_at := Vector2(spots[1].approach.x, spots[1].approach.z)
	_stamp_path(rock_at, shore_walk[30])
	var front: Vector3 = _stand_xform * Vector3(0.0, 0.0, -1.5)
	_stamp_path(_dock_root + dir * 3.0, Vector2(front.x, front.z))
	_path_texture = ImageTexture.create_from_image(_path_image)


func _stamp_path(a: Vector2, b: Vector2) -> void:
	var n: int = _path_image.get_width()
	var scale_px: float = float(n) / PATH_SPAN
	var corner: Vector2 = pond_center - Vector2.ONE * PATH_SPAN * 0.5
	var lo: Vector2 = ((a.min(b) - Vector2.ONE * 3.0 - corner) * scale_px).floor()
	var hi: Vector2 = ((a.max(b) + Vector2.ONE * 3.0 - corner) * scale_px).ceil()
	for j in range(maxi(int(lo.y), 0), mini(int(hi.y), n - 1) + 1):
		for i in range(maxi(int(lo.x), 0), mini(int(hi.x), n - 1) + 1):
			var d: float = _segment_distance(corner + Vector2(i + 0.5, j + 0.5) / scale_px, a, b)
			if d < _path_image.get_pixel(i, j).r:
				_path_image.set_pixel(i, j, Color(d, 0.0, 0.0))


## Distance au milieu du sentier (3 m au plus).
func path_distance(p: Vector2) -> float:
	var n: int = _path_image.get_width()
	var q: Vector2 = ((p - pond_center) / PATH_SPAN + Vector2.ONE * 0.5) * n
	if q.x < 0.0 or q.y < 0.0 or q.x >= n or q.y >= n:
		return 3.0
	return _path_image.get_pixel(int(q.x), int(q.y)).r


# --- Déplacement à pied ------------------------------------------------------

## Vrai si le joueur peut se tenir en `p` : ponton, terre ferme ou bord de l'eau, hors obstacles.
func can_stand(p: Vector2) -> bool:
	if is_on_dock(p):
		return true
	if (p - pond_center).length() > WALK_RADIUS or ground_height(p) < -0.06:
		return false
	return not _hits(_obstacles, p, 0.0)


## Hauteur du sol sous `p` (planches du ponton, terrain, ou surface de l'eau).
func floor_height(p: Vector2) -> float:
	var deck: float = _pier_deck(p)
	if not is_nan(deck):
		return deck
	return maxf(ground_height(p), 0.0)


func is_on_dock(p: Vector2) -> bool:
	return not is_nan(_pier_deck(p))


## Hauteur du plancher du ponton sous `p`, ou NAN hors des pontons.
func _pier_deck(p: Vector2) -> float:
	for pier: Array in _piers:
		var root: Vector2 = pier[0]
		var end: Vector2 = pier[1]
		var ab: Vector2 = root - end
		var t: float = (p - end).dot(ab) / ab.length_squared()
		if t < 0.0 or t > 1.1:
			continue
		if _segment_distance(p, end, root + ab.normalized() * 0.8) < float(pier[2]):
			return float(pier[3])
	return NAN


## Spot de pêche le plus proche de `p` (à moins de `reach` mètres de son point d'accès), ou null.
func spot_near(p: Vector3, reach: float = 1.6) -> FishingSpot:
	var best: FishingSpot = null
	var best_d: float = reach
	for spot: FishingSpot in spots:
		var d: float = Vector2(p.x - spot.approach.x, p.z - spot.approach.z).length()
		var d_seat: float = Vector2(p.x - spot.seat.origin.x, p.z - spot.seat.origin.z).length() - 0.4
		d = minf(d, d_seat)
		if d < best_d:
			best_d = d
			best = spot
	return best


func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# --- Hachage spatial du décor ---------------------------------------------------

func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func _insert(grid: Dictionary, p: Vector2, radius: float) -> void:
	var c: Vector2i = _cell(p)
	if not grid.has(c):
		grid[c] = []
	(grid[c] as Array).append(Vector3(p.x, p.y, radius))


## Vrai si un cercle de rayon `radius` en `p` touche un élément de `grid`.
func _hits(grid: Dictionary, p: Vector2, radius: float) -> bool:
	var c: Vector2i = _cell(p)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var key := Vector2i(c.x + dx, c.y + dy)
			if not grid.has(key):
				continue
			for o: Vector3 in grid[key]:
				if p.distance_to(Vector2(o.x, o.y)) < o.z + radius:
					return true
	return false


## Vrai si `p` est trop proche du ponton, du bouchon ou d'un élément déjà posé.
func _is_blocked(p: Vector2, radius: float) -> bool:
	for pier: Array in _piers:
		if _segment_distance(p, pier[0], pier[1]) < float(pier[2]) * 2.0 + 0.4 + radius:
			return true
	if p.distance_to(Vector2(bobber_position.x, bobber_position.z)) < 6.0 + radius:
		return true
	if path_distance(p) < 0.9 + minf(radius, 1.5):
		return true
	return _hits(_placed, p, radius)


## Rive côté caméra de pêche : rien de haut ne doit y masquer l'eau.
func _is_foreground(p: Vector2) -> bool:
	var q: Vector2 = p - pond_center
	return q.y > pond_radii.y * 0.45 and absf(q.x) < pond_radii.x * 1.6 and pond_sdf(p) < 30.0


func _random_point(radius: float) -> Vector2:
	var a: float = _rng.randf() * TAU
	return pond_center + Vector2(cos(a), sin(a)) * radius * sqrt(_rng.randf())


# --- Terrain ----------------------------------------------------------------

## Coordonnée de grille → mètres : cases fines au centre, de plus en plus larges vers les bords.
func _grid_coord(u: float) -> float:
	var a: float = terrain_center_spacing * float(terrain_cells) * 0.5
	var b: float = maxf(terrain_half_span - a, 0.0)
	return signf(u) * (a * absf(u) + b * pow(absf(u), 3.0))


func _build_terrain() -> void:
	var b := LowPolyMesh.new()
	var n: int = terrain_cells
	var coords: Array[float] = []
	for i in n + 1:
		coords.append(_grid_coord(float(i) / float(n) * 2.0 - 1.0))
	var pts: Array[Vector3] = []
	for j in n + 1:
		for i in n + 1:
			var p := Vector2(coords[i], coords[j]) + pond_center
			if i > 0 and i < n and j > 0 and j < n:
				var sx: float = (coords[i + 1] - coords[i - 1]) * 0.5
				var sz: float = (coords[j + 1] - coords[j - 1]) * 0.5
				p += Vector2(_rng.randf_range(-0.3, 0.3) * sx, _rng.randf_range(-0.3, 0.3) * sz)
			pts.append(ground_point(p))
	for j in n:
		for i in n:
			var a: Vector3 = pts[j * (n + 1) + i]
			var bq: Vector3 = pts[j * (n + 1) + i + 1]
			var c: Vector3 = pts[(j + 1) * (n + 1) + i + 1]
			var d: Vector3 = pts[(j + 1) * (n + 1) + i]
			if (i + j) % 2 == 0:
				_ground_tri(b, a, bq, c)
				_ground_tri(b, a, c, d)
			else:
				_ground_tri(b, a, bq, d)
				_ground_tri(b, bq, c, d)
	var mat := ShaderMaterial.new()
	mat.shader = GROUND_SHADER
	mat.set_shader_parameter("sand_color", _pal.sand)
	mat.set_shader_parameter("path_color", _pal.sand.lerp(_pal.wood, 0.42))
	mat.set_shader_parameter("deep_color", _pal.water_deep)
	mat.set_shader_parameter("pond_center", pond_center)
	mat.set_shader_parameter("pond_radii", pond_radii)
	mat.set_shader_parameter("path_map", _path_texture)
	mat.set_shader_parameter("path_span", PATH_SPAN)
	LowPolyShapes.make_instance(self, b.commit(mat))


func _ground_tri(b: LowPolyMesh, a: Vector3, c1: Vector3, c2: Vector3) -> void:
	var centroid: Vector3 = (a + c1 + c2) / 3.0
	var nrm: Vector3 = (c1 - a).cross(c2 - a).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	b.tri(a, c1, c2, _ground_color(centroid, nrm), Vector3.UP)


## Couleur d'une facette. Le sable et le sentier sont peints par le shader du sol.
func _ground_color(p: Vector3, nrm: Vector3) -> Color:
	var col: Color
	if p.y > 30.0:
		col = _pal.rock.lerp(_pal.panel, clampf((p.y - 30.0) / 25.0, 0.0, 0.7))  # sommets enneigés
	elif nrm.y < 0.72 and p.y > 1.0:
		col = _pal.rock.lerp(_pal.grass, 0.2)
	else:
		col = _grass_color(Vector2(p.x, p.z), p.y)
	col = LowPolyShapes.shade(col, _rng, 0.018)
	col.a = _rng.randf()
	return col


## Teinte de l'herbe en `p` : plages plus sombres ou plus dorées, plus froide en altitude.
func _grass_color(p: Vector2, h: float) -> Color:
	var v: float = _noise.get_noise_2d(p.x * 1.1 + 11.0, p.y * 1.1)
	var col: Color = _pal.grass.darkened(0.1 * smoothstep(0.0, 0.45, v))
	col = col.lerp(_pal.grass.lerp(_pal.flower_yellow, 0.3), smoothstep(0.05, 0.5, -v) * 0.6)
	return col.lerp(_pal.grass.lerp(_pal.water_deep, 0.25), clampf((h - 12.0) / 20.0, 0.0, 0.5))


func _build_water() -> void:
	water = WaterSurface.new()
	water.name = "Eau"
	water.size = Vector2(pond_radii.x * 2.0 + 14.0, pond_radii.y * 2.0 + 14.0)
	water.subdivisions = Vector2i(int(water.size.x / 0.75), int(water.size.y / 0.75))
	water.position = Vector3(pond_center.x, 0.0, pond_center.y)
	add_child(water)


# --- Ponton -----------------------------------------------------------------

func _build_pier(root: Vector2, end: Vector2, width: float, deck: float) -> void:
	var b := LowPolyMesh.new()
	var length: float = root.distance_to(end)
	var dir: Vector2 = (root - end).normalized()
	var dir3 := Vector3(dir.x, 0.0, dir.y)
	var side := Vector3(-dir.y, 0.0, dir.x)
	var root3 := Vector3(root.x, deck, root.y)
	var end3 := Vector3(end.x, deck, end.y)
	var plank_basis := Basis(side, Vector3.UP, -dir3)
	var count: int = int(length / 0.33)
	var wood_tones: Array[Color] = [_pal.wood, _pal.wood.darkened(0.08), _pal.wood.lightened(0.06)]
	for i in count:
		var c: Vector3 = end3.lerp(root3, (float(i) + 0.5) / float(count)) + Vector3(0.0, -0.045, 0.0)
		var basis: Basis = plank_basis.rotated(Vector3.UP, _rng.randf_range(-0.025, 0.025))
		var size := Vector3(width + _rng.randf_range(-0.08, 0.08), 0.09, 0.29)
		LowPolyShapes.beveled_box(b, Transform3D(basis, c), size, 0.025, wood_tones[i % 3], _rng, 0.02)
	var half: float = width * 0.5
	for s: float in [-half + 0.15, half - 0.15]:
		var mid: Vector3 = (root3 + end3) * 0.5 + side * s + Vector3(0.0, -0.19, 0.0)
		LowPolyShapes.beveled_box(b, Transform3D(plank_basis, mid), Vector3(0.14, 0.18, length), 0.03,
			_pal.wood.darkened(0.25), _rng)
	var post_count: int = int(length / 2.2) + 1
	for i in post_count:
		var along: Vector3 = end3.lerp(root3, float(i) / float(post_count - 1) * 0.88)
		for s: float in [-half - 0.08, half + 0.08]:
			var profile := PackedVector2Array([Vector2(0.12, -4.0), Vector2(0.12, 0.0), Vector2(0.09, 0.14), Vector2(0.0, 0.18)])
			LowPolyShapes.lathe(b, profile, 6, PackedColorArray([_pal.wood.darkened(0.3)]),
				Transform3D(Basis.IDENTITY, along + side * s), _rng, 0.02)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))


## Dalle du gros rocher et panneaux en bois qui signalent les spots de pêche.
func _build_spot_props() -> void:
	var b := LowPolyMesh.new()
	var col: Color = _pal.rock.lightened(0.04)
	LowPolyShapes.beveled_box(b, _rock_spot, Vector3(2.3, 1.3, 1.85), 0.28, col, _rng, 0.03)
	var top_fn := func(dir: Vector3) -> Color:
		return col.lightened(0.05) if dir.y > 0.5 else col.darkened(0.08)
	for k: float in [-1.0, 1.0]:
		var at: Vector3 = _rock_spot * Vector3(k * 1.25, 0.25, 0.35)
		LowPolyShapes.blob(b, at, Vector3(0.75, 0.55, 0.7), 1, col, _rng, 0.14, 0.03,
			Basis(Vector3.UP, _rng.randf() * TAU), top_fn)
	LowPolyShapes.blob(b, _rock_spot * Vector3(0.3, 0.55, 0.75), Vector3(0.5, 0.3, 0.45), 0, col.darkened(0.05), _rng, 0.12, 0.03)
	# Petite tache de mousse sur le dessus.
	LowPolyShapes.blob(b, _rock_spot * Vector3(0.55, 0.66, 0.4), Vector3(0.38, 0.03, 0.3), 0, _pal.grass.darkened(0.15), _rng, 0.1, 0.03)
	for t: Transform3D in _signs:
		_signpost(b, t)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))


func _build_stand() -> void:
	stand = MarketStand.new()
	stand.name = "Comptoir"
	add_child(stand)
	stand.global_transform = _stand_xform


## Poteau surmonté d'une planchette peinte d'un poisson ; la face peinte regarde vers -Z de `t`.
func _signpost(b: LowPolyMesh, t: Transform3D) -> void:
	var wood: Color = _pal.wood.darkened(0.15)
	LowPolyShapes.limb(b, t * Vector3(0.0, -0.1, 0.0), t * Vector3(0.0, 1.25, 0.0), 0.06, 0.05, 6, wood.darkened(0.15), _rng)
	var board := Transform3D(t.basis * Basis(Vector3.BACK, _rng.randf_range(-0.06, 0.06)), t * Vector3(0.0, 1.2, -0.06))
	LowPolyShapes.beveled_box(b, board, Vector3(0.62, 0.34, 0.05), 0.02, _pal.wood.lightened(0.08), _rng)
	var front: Vector3 = board * Vector3(0.0, 0.0, -0.03)
	var right: Vector3 = board.basis.x
	var up: Vector3 = board.basis.y
	var fish_col: Color = _pal.accent
	LowPolyShapes.blob(b, front - right * 0.04, Vector3(0.16, 0.075, 0.012), 0, fish_col, null, 0.0, 0.0, board.basis)
	var tail: Vector3 = front + right * 0.12
	b.tri(tail, tail + right * 0.12 + up * 0.08, tail + right * 0.12 - up * 0.08, fish_col, -board.basis.z)
	LowPolyShapes.blob(b, front - right * 0.14 + up * 0.02 - board.basis.z * 0.004, Vector3(0.014, 0.014, 0.006), 0, _pal.text, null, 0.0, 0.0)


# --- Décor instancié ------------------------------------------------------------

## Crée une MultiMeshInstance3D par variante de maillage.
func _instance_variants(meshes: Array[ArrayMesh], xforms_by_variant: Array, shadows: bool = true,
		visibility_end: float = 0.0) -> void:
	for v in meshes.size():
		var xforms: Array = xforms_by_variant[v]
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[v]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if visibility_end > 0.0:
			mmi.visibility_range_end = visibility_end
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)


func _empty_lists(count: int) -> Array:
	var lists: Array = []
	for i in count:
		lists.append([])
	return lists


func _build_trees() -> void:
	var meshes: Array[ArrayMesh] = []
	for v in 4:
		var b := LowPolyMesh.new()
		_round_tree(b)
		meshes.append(b.commit(LowPolyShapes.WIND))
	for v in 3:
		var b := LowPolyMesh.new()
		_conifer(b)
		meshes.append(b.commit(LowPolyShapes.WIND))
	var lists: Array = _empty_lists(meshes.size())
	var made: int = 0
	for _attempt in 9000:
		if made >= 520:
			break
		var p: Vector2 = _random_point(WALK_RADIUS + 60.0)
		var d: float = pond_sdf(p)
		if d < 5.0 or _is_foreground(p):
			continue
		# Bosquets et forêts : densité donnée par un bruit à grande échelle.
		var forest: float = _noise.get_noise_2d(p.x * 0.25 - 300.0, p.y * 0.25) * 0.5 + 0.5
		if _rng.randf() > smoothstep(0.38, 0.7, forest) * 0.95 + 0.03:
			continue
		var s: float = _rng.randf_range(0.8, 1.3)
		if _is_blocked(p, 3.0 * s):
			continue
		_insert(_placed, p, 3.0 * s)
		_insert(_obstacles, p, 0.55 * s)
		# Prairies : surtout des feuillus ; cœur des forêts : surtout des conifères.
		var v: int = _rng.randi() % 4 if forest < 0.62 else 4 + _rng.randi() % 3
		var at: Vector3 = ground_point(p) + Vector3(0.0, -0.15, 0.0)
		(lists[v] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), at))
		made += 1
	_instance_variants(meshes, lists)


## Feuillu : tronc de 3 à 4 m, houppier fait de 3 ou 4 volumes (8 à 11 m de haut).
func _round_tree(b: LowPolyMesh) -> void:
	var h: float = _rng.randf_range(3.0, 4.2)
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, h, 0.0), 0.38, 0.22, 7, _pal.wood.darkened(0.15), _rng)
	for k in 2:
		var branch_dir := Vector3(cos(k * 2.6 + 0.4), 1.2, sin(k * 2.6 + 0.4)).normalized()
		var start := Vector3(0.0, h * 0.75, 0.0)
		LowPolyShapes.limb(b, start, start + branch_dir * 1.6, 0.14, 0.08, 5, _pal.wood.darkened(0.2), _rng)
	var leaf: Color = [_pal.grass.darkened(0.12), _pal.grass, _pal.grass.lightened(0.08)][_rng.randi() % 3]
	var shade_fn := func(dir: Vector3) -> Color:
		return leaf.darkened(0.14) if dir.y < -0.3 else (leaf.lightened(0.05) if dir.y > 0.5 else leaf)
	var blobs: int = 3 + _rng.randi() % 2
	for k in blobs:
		var a: float = TAU * float(k) / float(blobs) + _rng.randf()
		var off := Vector3(cos(a) * 1.1, h + 1.6 + _rng.randf_range(-0.3, 1.2), sin(a) * 1.1)
		if k == 0:
			off = Vector3(0.0, h + 2.6, 0.0)
		var r: float = _rng.randf_range(2.0, 2.7) * (1.0 if k == 0 else 0.8)
		LowPolyShapes.blob(b, off, Vector3(r, r * 0.82, r), 1, leaf, _rng, 0.12, 0.03, Basis.IDENTITY, shade_fn)


## Conifère : 3 ou 4 étages de cônes (9 à 13 m).
func _conifer(b: LowPolyMesh) -> void:
	var trunk_h: float = 1.6
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, trunk_h, 0.0), 0.34, 0.26, 6, _pal.wood.darkened(0.25), _rng)
	var green: Color = _pal.grass.lerp(_pal.water_deep, 0.35)
	var y: float = trunk_h - 0.2
	var r: float = _rng.randf_range(2.6, 3.2)
	for tier in 3 + _rng.randi() % 2:
		var hgt: float = r * 1.35
		var profile := PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.35), Vector2(0.0, hgt)])
		LowPolyShapes.lathe(b, profile, 7, PackedColorArray([green.darkened(0.15), green.lightened(tier * 0.04)]),
			Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), _rng, 0.03, 1.0, _rng.randf() * TAU)
		y += hgt * 0.52
		r *= 0.74


func _build_rocks() -> void:
	var meshes: Array[ArrayMesh] = []
	for v in 6:
		var b := LowPolyMesh.new()
		var col: Color = [_pal.rock, _pal.rock.darkened(0.08), _pal.rock.lightened(0.07)][v % 3]
		var top_fn := func(dir: Vector3) -> Color:
			return col.lightened(0.06) if dir.y > 0.55 else (col.darkened(0.1) if dir.y < -0.2 else col)
		LowPolyShapes.blob(b, Vector3.ZERO, Vector3(1.0, 0.62, 0.85), 1, col, _rng, 0.16, 0.03,
			Basis(Vector3.UP, _rng.randf() * TAU), top_fn)
		meshes.append(b.commit(LowPolyShapes.MATTE))
	var lists: Array = _empty_lists(meshes.size())
	# Rochers de rive, en partie immergés (écume nette autour).
	var made: int = 0
	for _attempt in 2000:
		if made >= 22:
			break
		var p: Vector2 = _random_point(pond_radii.x + 6.0)
		var d: float = pond_sdf(p)
		var r: float = _rng.randf_range(0.5, 1.4)
		if d < -2.0 or d > 1.5 or _is_blocked(p, r + 0.4):
			continue
		_insert(_placed, p, r + 0.4)
		_insert(_obstacles, p, r * 0.95)
		var at: Vector3 = ground_point(p)
		at.y = maxf(at.y, -r * 0.35) + r * 0.12
		(lists[_rng.randi() % 6] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * r), at))
		made += 1
	# Rochers et blocs sur la terre ferme.
	made = 0
	for _attempt in 3000:
		if made >= 110:
			break
		var p: Vector2 = _random_point(WALK_RADIUS + 40.0)
		var r: float = _rng.randf_range(0.4, 1.2) if _rng.randf() < 0.85 else _rng.randf_range(1.8, 3.2)
		if pond_sdf(p) < 3.0 or _is_blocked(p, r + 0.5):
			continue
		_insert(_placed, p, r + 0.5)
		_insert(_obstacles, p, r * 0.95)
		(lists[_rng.randi() % 6] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * r),
			ground_point(p) + Vector3(0.0, r * 0.1, 0.0)))
		made += 1
	_instance_variants(meshes, lists)


func _build_bushes() -> void:
	var meshes: Array[ArrayMesh] = []
	for v in 4:
		var b := LowPolyMesh.new()
		var leaf: Color = _pal.grass.darkened(0.05 + v * 0.04)
		var shade_fn := func(dir: Vector3) -> Color:
			return leaf.darkened(0.12) if dir.y < -0.2 else leaf
		for k in 2 + v % 2:
			var r: float = _rng.randf_range(0.6, 0.95)
			LowPolyShapes.blob(b, Vector3(k * 0.7 - 0.4, r * 0.6, _rng.randf_range(-0.3, 0.3)),
				Vector3(r, r * 0.8, r), 1, leaf, _rng, 0.12, 0.03, Basis.IDENTITY, shade_fn)
		meshes.append(b.commit(LowPolyShapes.WIND))
	var lists: Array = _empty_lists(meshes.size())
	var made: int = 0
	for _attempt in 4000:
		if made >= 260:
			break
		var p: Vector2 = _random_point(WALK_RADIUS + 30.0)
		var d: float = pond_sdf(p)
		var s: float = _rng.randf_range(0.8, 1.3)
		if d < 2.5 or _is_blocked(p, 1.2 * s):
			continue
		_insert(_placed, p, 1.2 * s)
		_insert(_obstacles, p, 0.9 * s)
		(lists[_rng.randi() % 4] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), ground_point(p)))
		made += 1
	_instance_variants(meshes, lists)


func _build_reeds() -> void:
	var meshes: Array[ArrayMesh] = []
	for v in 4:
		var b := LowPolyMesh.new()
		var green: Color = _pal.grass.lerp(_pal.sand, 0.15)
		for k in _rng.randi_range(9, 14):
			var base := Vector3(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(-0.8, 0.8))
			var hgt: float = _rng.randf_range(1.6, 2.4)
			var lean := Vector3(_rng.randf_range(-0.25, 0.25), hgt, _rng.randf_range(-0.25, 0.25))
			var side := Vector3(0.06, 0.0, 0.0).rotated(Vector3.UP, _rng.randf() * TAU)
			b.double_tri(base - side, base + side, base + lean, LowPolyShapes.shade(green, _rng, 0.06), side.cross(lean), 0.004)
			if _rng.randf() < 0.4:
				var top: Vector3 = base + lean * 0.82
				LowPolyShapes.limb(b, top - lean.normalized() * 0.3, top, 0.055, 0.05, 5, _pal.wood.darkened(0.35), _rng)
		meshes.append(b.commit(LowPolyShapes.WIND))
	var lists: Array = _empty_lists(meshes.size())
	for p: Vector2 in _reed_spots:
		var at: Vector3 = ground_point(p)
		at.y = minf(at.y, 0.0) - 0.35
		(lists[_rng.randi() % 4] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at))
		_insert(_placed, p, 1.2)
	var made: int = 0
	for _attempt in 2000:
		if made >= 30:
			break
		var p: Vector2 = _random_point(pond_radii.x + 5.0)
		var d: float = pond_sdf(p)
		if d < -1.6 or d > 0.6 or _is_blocked(p, 1.2):
			continue
		_insert(_placed, p, 1.2)
		var at: Vector3 = ground_point(p)
		at.y = minf(at.y, 0.0) - 0.35
		(lists[_rng.randi() % 4] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at))
		made += 1
	_instance_variants(meshes, lists)


func _build_lily_pads() -> void:
	var clusters: int = 0
	for _attempt in 2000:
		if clusters >= 9:
			break
		var p: Vector2 = _random_point(pond_radii.x)
		var d: float = pond_sdf(p)
		if d < -7.0 or d > -2.0 or _is_blocked(p, 2.2):
			continue
		_insert(_placed, p, 2.2)
		clusters += 1
		for k in _rng.randi_range(3, 6):
			var q: Vector2 = p + Vector2(_rng.randf_range(-1.6, 1.6), _rng.randf_range(-1.6, 1.6))
			var pad := Node3D.new()
			add_child(pad)
			pad.position = Vector3(q.x, 0.0, q.y)
			pad.rotation.y = _rng.randf() * TAU
			_lily_pad(pad, _rng.randf_range(0.3, 0.55), _rng.randf() < 0.3)
			_floaters.append(pad)
			_float_bases.append(0.02)


func _lily_pad(parent: Node3D, r: float, flower: bool) -> void:
	var b := LowPolyMesh.new()
	var segs: int = 11
	var top := Vector3(0.0, 0.035, 0.0)
	var col: Color = _pal.grass.darkened(0.06)
	for s in segs - 1:  # un quartier manquant : l'encoche du nénuphar
		var a0: float = TAU * float(s) / float(segs)
		var a1: float = TAU * float(s + 1) / float(segs)
		var p0 := Vector3(cos(a0) * r, 0.02, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.02, sin(a1) * r)
		b.tri(top, p0, p1, LowPolyShapes.shade(col, _rng, 0.05), Vector3.UP)
		b.quad_c(p0, p1, p1 - Vector3(0.0, 0.05, 0.0), p0 - Vector3(0.0, 0.05, 0.0), col.darkened(0.2), Vector3.ZERO)
	if flower:
		var petal: Color = _pal.accent.lightened(0.25)
		var c := Vector3(r * 0.2, 0.05, r * 0.1)
		for k in 6:
			var a: float = TAU * float(k) / 6.0
			var dirp := Vector3(cos(a), 0.0, sin(a))
			var tip: Vector3 = c + dirp * 0.16 + Vector3(0.0, 0.13, 0.0)
			var sidev: Vector3 = dirp.cross(Vector3.UP) * 0.05
			b.double_tri(c - sidev, c + sidev, tip, LowPolyShapes.shade(petal, _rng, 0.05), sidev.cross(tip - c), 0.004)
		LowPolyShapes.blob(b, c + Vector3(0.0, 0.06, 0.0), Vector3(0.04, 0.035, 0.04), 0, _pal.sand, null, 0.0, 0.0)
	LowPolyShapes.make_instance(parent, b.commit(LowPolyShapes.MATTE))


## Herbe : cartes de hauteur et de teinte du sol, lues par le shader de l'herbe.
func _build_grass() -> void:
	var n: int = int(MAP_SPAN / 1.5)
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	var tints := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var stand_at := Vector2(_stand_xform.origin.x, _stand_xform.origin.z)
	for j in n:
		for i in n:
			var p: Vector2 = pond_center + (Vector2(i + 0.5, j + 0.5) / float(n) - Vector2.ONE * 0.5) * MAP_SPAN
			heights[j * n + i] = ground_height(p)
			var col: Color = _grass_color(p, heights[j * n + i])
			var thick: float = _noise.get_noise_2d(p.x * 0.9 - 40.0, p.y * 0.9 + 25.0)
			col.a = clampf(0.72 + thick * 0.9, 0.25, 1.0) * smoothstep(2.4, 3.6, p.distance_to(stand_at))
			tints.set_pixel(i, j, col)
	var height_image := Image.create_from_data(n, n, false, Image.FORMAT_RF, heights.to_byte_array())
	grass = GrassField.new()
	grass.name = "Herbe"
	add_child(grass)
	grass.setup(_rng, ImageTexture.create_from_image(height_image), ImageTexture.create_from_image(tints), MAP_SPAN,
		_path_texture, PATH_SPAN, pond_center)


## Fleurs des champs, en nappes d'une même couleur.
func _build_flowers() -> void:
	var colors: Array[Color] = [_pal.panel, _pal.flower_yellow, _pal.flower_violet, _pal.accent.lightened(0.15)]
	var meshes: Array[ArrayMesh] = []
	for col: Color in colors:
		var b := LowPolyMesh.new()
		for f in 2:
			var foot := Vector3(0.09 * f, 0.0, 0.07 * f)
			var head: Vector3 = foot + Vector3(0.03, 0.3 - 0.07 * f, 0.02)
			var side := Vector3(0.016, 0.0, 0.0)
			b.double_tri(foot - side, foot + side, head, _pal.grass.darkened(0.1), Vector3.FORWARD, 0.002)
			for k in 5:
				var a: float = TAU * float(k) / 5.0 + f
				var out := Vector3(cos(a), 0.55, sin(a)) * 0.085
				var wing := Vector3(-sin(a), 0.0, cos(a)) * 0.05
				b.double_tri(head, head + out - wing, head + out + wing, LowPolyShapes.shade(col, _rng, 0.04), Vector3.UP, 0.002)
			LowPolyShapes.blob(b, head + Vector3(0.0, 0.012, 0.0), Vector3(0.032, 0.028, 0.032), 0,
				_pal.sand if col != _pal.flower_yellow else _pal.wood, null, 0.0, 0.0)
		meshes.append(b.commit(LowPolyShapes.WIND))
	var lists: Array = _empty_lists(meshes.size())
	for patch in 150:
		var c: Vector2 = _random_point(105.0)
		var kind: int = _rng.randi() % meshes.size()
		for k in _rng.randi_range(7, 16):
			var p: Vector2 = c + Vector2.from_angle(_rng.randf() * TAU) * 3.4 * sqrt(_rng.randf())
			if pond_sdf(p) < 3.2 or path_distance(p) < 1.2 or _hits(_obstacles, p, 0.15) \
					or p.distance_to(Vector2(_stand_xform.origin.x, _stand_xform.origin.z)) < 3.0:
				continue
			(lists[kind] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(
				Vector3.ONE * _rng.randf_range(0.85, 1.35)), ground_point(p)))
	_instance_variants(meshes, lists, false, 95.0)


## Deux couches : de gros cumulus au-dessus des montagnes, visibles en balade et au menu, et quelques-uns plus haut.
func _build_clouds() -> void:
	var mat := LowPolyShapes.MATTE.duplicate() as StandardMaterial3D
	mat.disable_fog = true  # ils sont plus loin que le décor mais doivent rester nets et blancs
	mat.emission_enabled = true
	mat.emission = _pal.sky
	mat.emission_energy_multiplier = 0.42
	var white: Color = Color.WHITE.lerp(_pal.panel, 0.35)
	for i in 16:
		var b := LowPolyMesh.new()
		var shade_fn := func(dir: Vector3) -> Color:
			return white.lerp(_pal.sky, 0.12) if dir.y < -0.25 else white
		var puffs: int = _rng.randi_range(4, 6)
		for k in puffs:
			var mid: float = 1.0 - absf(float(k) / float(puffs - 1) * 2.0 - 1.0)  # plus haut au milieu
			var r: float = _rng.randf_range(11.0, 15.0) + mid * 14.0
			LowPolyShapes.blob(b, Vector3((k - puffs * 0.5) * 16.0, r * 0.35, _rng.randf_range(-4.0, 4.0)),
				Vector3(r, r * 0.72, r * 0.8), 1, white, _rng, 0.08, 0.0, Basis.IDENTITY, shade_fn)
		var low: bool = i < 11
		var a: float = TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / 11.0
		var dist: float = _rng.randf_range(330.0, 400.0) if low else _rng.randf_range(150.0, 260.0)
		var height: float = _rng.randf_range(82.0, 125.0) if low else _rng.randf_range(110.0, 150.0)
		var pos := Vector3(cos(a) * dist, height, pond_center.y + sin(a) * dist)
		# Tournés vers l'étang, pour montrer leur grand côté.
		var cloud := LowPolyShapes.make_instance(self, b.commit(mat),
			Transform3D(Basis(Vector3.UP, PI * 0.5 - a), pos), false)
		_clouds.append(cloud)
