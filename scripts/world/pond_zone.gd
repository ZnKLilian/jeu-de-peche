class_name PondZone
extends Node3D
## Zone de l'étang à l'échelle réelle (pêcheur d'environ 1,80 m) : étang d'une soixantaine de mètres,
## ponton, bosquets et prairies sur environ 340 m de diamètre praticable, collines et montagnes au loin.
## Tout est généré à partir d'une graine ; le décor répété (arbres, rochers, buissons, herbe) est instancié.

const WALK_RADIUS: float = 170.0       ## distance au centre de l'étang au-delà de laquelle on ne marche plus
const DOCK_HALF_WIDTH: float = 0.95
const PATH_SPAN: float = 160.0         ## côté de la carte du sentier, en mètres
const THICKETS: int = 34               ## fourrés (buissons groupés) semés sur le sol nu
const THICKETS_NEAR: int = 12         ## dont, d'abord, sur la rive côté caméra (restée sans arbres)
const MAP_SPAN: float = 380.0          ## côté des cartes de hauteur et de teinte lues par l'herbe
const GROUND_SHADER: Shader = preload("res://shaders/ground.gdshader")
const CABIN_ANGLE: float = PI + 0.2    ## direction de la cabane par rapport au ponton
const BOARD_ANGLE: float = 0.24    ## tableau des défis : angle (depuis le ponton) et recul derrière le sentier
const BOARD_BACK: float = 5.0
## Lieux abandonnés loin du sentier (HamletDecor) : identifiant → [angle depuis le ponton, recul (m), rayon aplani (m)].
const HAMLET_SITES := {
	&"hameau": [-2.42, 22.0, 15.0],
	&"ferme": [2.02, 23.0, 13.0],
	&"cimetiere": [3.05, 24.0, 10.0],
}
const CELL: float = 8.0                ## taille des cases du hachage spatial du décor
## Lieux du village en retrait du sentier : identifiant → [angle depuis le ponton, recul (m), rayon aplani (m)].
## Tous sont du côté opposé à la caméra de pêche (rive nord et ouest) : ils ne masquent jamais l'eau.
const VILLAGE_SITES := {
	&"talents": [0.68, 14.0, 5.5],
	&"musee": [1.28, 12.5, 5.0],
	&"atelier": [2.78, 11.0, 4.6],
}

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

## Carte : &"etang" ici ; la Rivière (RiverZone) la remplace pendant les manches de la zone 2.
var map_id: StringName = &"etang"
## Côté de la carte du sentier (m) : plus grand le long de la Rivière.
var path_span: float = PATH_SPAN
## Nombre de fourrés posés (buissons groupés sur le sol nu), pour les tests.
var thickets: int = 0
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
var _piers: Array = []                 # [racine: Vector2, bout: Vector2, demi-largeur, hauteur du plancher]
var _rock_spot: Transform3D            # dalle du gros rocher (origine au centre, -Z vers l'eau)
var _signs: Array[Transform3D] = []    # panneaux des spots
var _reed_spots: Array[Vector2] = []   # touffes de roseaux imposées
## Comptoir de vente de l'étang, à quelques pas du ponton.
var stand: MarketStand
var grass: GrassField
var life: PondLife
var decor: PondDecor
## Folklore de la zone 1 : effigies, totems, offrandes, présences et bruitages.
var folk: FolkDecor
var hamlet: HamletDecor
## Hameau abandonné, ferme et cimetière : repères locaux (-Z vers le sentier qui y mène).
var hamlet_sites: Dictionary = {}
var pads: Array[Node3D] = []           ## nénuphars
var flower_points: Array[Vector3] = [] ## centres des nappes de fleurs
var leafy_trees: Array[Vector3] = []   ## pieds des feuillus, bouleaux et saules
## Cabane de la rive d'en face (repère local : -Z vers l'étang).
var cabin_xform: Transform3D
## Lieux du village (arbre des talents, musée, atelier, tableau des défis, départ au grand ponton) :
## identifiant → repère local, -Z tourné vers ceux qui arrivent.
var village_sites: Dictionary = {}
## Arbre des talents, musée, atelier, tableau des défis et arche du grand ponton.
var village: VillagePlaces
var _flats: Array[Vector4] = []        # terrains aplanis : x, z, rayon, hauteur
var _bare: Array[Vector3] = []         # sol nu, sans herbe ni fleurs : x, z, rayon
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
	decor = PondDecor.new()
	decor.name = "Lieux"
	add_child(decor)
	decor.build(self)
	village = VillagePlaces.new()
	village.name = "Village"
	add_child(village)
	village.build(self)
	hamlet = HamletDecor.new()
	hamlet.name = "Hameau"
	add_child(hamlet)
	hamlet.build(self)
	folk = FolkDecor.new()
	folk.name = "Folklore"
	add_child(folk)
	folk.build(self)
	_build_reeds()
	_build_rocks()
	_build_trees()
	folk.hang_in_trees()
	_build_bushes()
	_build_stumps()
	_build_pebbles()
	_build_lily_pads()
	_build_grass()
	_build_flowers()
	# Plus de cumulus en 3D : les nuages de la nuit sont dessinés dans le ciel (sky.gdshader),
	# où ils ne passent pas devant la silhouette qui s'y tient.
	life = PondLife.new()
	life.name = "Vie"
	add_child(life)
	life.build(self)


func _process(_delta: float) -> void:
	for i in _floaters.size():
		var n: Node3D = _floaters[i]
		n.position.y = water.height_at(n.global_position) + _float_bases[i]


## Ciel `sky` et part de nuit (0 à 1), donnés par `NightCycle` (toujours la nuit).
## Ellipse autour de laquelle le shader du sol pose le sable des rives.
func _sand_radii() -> Vector2:
	return pond_radii


## Plan du voyage rapide : contour de l'eau (polygone fermé) et sentier (ligne), en mètres (x, z).
func plan_outline() -> Dictionary:
	const STEPS: int = 72
	var water_line := PackedVector2Array()
	var path := PackedVector2Array()
	for i in STEPS:
		var a: float = TAU * i / STEPS
		water_line.append(shore_along(dock_direction.normalized().rotated(a)))
		path.append(walk_point(a))
	path.append(path[0])
	return {"water": water_line, "path": path}


## Courant de surface en `p` (m/s, sur x et z) : nul à l'étang.
func current_at(_p: Vector2) -> Vector2:
	return Vector2.ZERO


## Le joueur se tient en `at` : l'herbe se couche, les bêtes s'écartent.
func set_walker(at: Vector3) -> void:
	grass.walker = at
	if life != null:
		life.walker = at


## En jeu (hors menu) et en pêche : le folklore s'en sert pour ses apparitions.
func set_presence(in_game: bool, fishing: bool) -> void:
	if folk != null:
		folk.in_game = in_game
		folk.fishing = fishing


## Caméra et pêcheur suivis par le folklore.
func watch(camera: Camera3D, fisher: Node3D) -> void:
	if folk != null:
		folk.watch(camera, fisher)


## Lieu du village devant lequel se tient `p` ({} sinon, et toujours {} hors de l'étang).
func place_near(p: Vector3) -> Dictionary:
	return village.place_near(p) if village != null else {}


## Ce que l'on annonce en arrivant sur la carte (vide à l'étang).
func arrival_title() -> String:
	return ""


func set_daylight(sky: Color, night: float) -> void:
	water.set_sky(sky)
	decor.set_night(night)
	stand.set_night(night)
	village.set_night(night)
	life.set_night(night)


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
	var h: float = -0.3 + smoothstep(0.0, 3.0, d) * 0.9 + rolling + bumps + mountains
	for f: Vector4 in _flats:
		h = lerpf(f.w, h, smoothstep(f.z, f.z + 5.0, p.distance_to(Vector2(f.x, f.y))))
	return h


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
		for a: float in [0.24, 0.3, 0.36, 0.43, 0.5]:
			var rd: Vector2 = pdir.rotated(k * a)
			_reed_spots.append(_shore_along(rd) - rd * _rng.randf_range(0.1, 1.3))
	# Comptoir de l'étang : sur la rive, à quelques pas de l'entrée du ponton, tourné vers le chemin.
	var sside: Vector2 = Vector2(-dir.y, dir.x)
	var spos: Vector2 = _dock_root + dir * 5.5 - sside * 4.2
	var path: Vector2 = _dock_root + dir * 2.5
	var face: Vector3 = Vector3(path.x - spos.x, 0.0, path.y - spos.y).normalized()
	_stand_xform = Transform3D(Basis.looking_at(face, Vector3.UP), Vector3(spos.x, ground_height(spos), spos.y))
	_insert(_placed, spos, 5.0)
	for local: Vector3 in [Vector3(-0.85, 0.0, 0.45), Vector3(0.0, 0.0, 0.45), Vector3(0.85, 0.0, 0.45),
			Vector3(-0.6, 0.0, 1.2), Vector3(0.6, 0.0, 1.2), Vector3(-1.1, 0.0, 1.7), Vector3(0.0, 0.0, 1.75),
			Vector3(1.1, 0.0, 1.7)]:
		var w: Vector3 = _stand_xform * local
		_insert(_obstacles, Vector2(w.x, w.z), 0.75)
	for local: Vector3 in [Vector3(-1.75, 0.0, -0.5), Vector3(1.75, 0.0, -0.45)]:
		var w2: Vector3 = _stand_xform * local
		_insert(_obstacles, Vector2(w2.x, w2.z), 0.45)
	for t: Transform3D in _signs:
		_insert(_obstacles, Vector2(t.origin.x, t.origin.z), 0.25)
		_insert(_placed, Vector2(t.origin.x, t.origin.z), 0.6)
	_bare.append(Vector3(spos.x, spos.y, 2.6))
	# Cabane, presque en face du ponton : terrain aplani et vue dégagée jusqu'à l'eau.
	var cdir: Vector2 = dir.rotated(CABIN_ANGLE)
	var cshore: Vector2 = _shore_along(cdir)
	var cpos: Vector2 = cshore + cdir * 13.5
	var level: float = clampf(ground_height(cpos), 1.0, 1.9)
	_flats.append(Vector4(cpos.x, cpos.y, 5.5, level))
	cabin_xform = Transform3D(Basis.looking_at(Vector3(-cdir.x, 0.0, -cdir.y), Vector3.UP), Vector3(cpos.x, level, cpos.y))
	_insert(_placed, cpos, 6.0)
	_insert(_placed, cshore + cdir * 4.0, 4.0)
	_bare.append(Vector3(cpos.x, cpos.y, 3.4))
	for ix in range(-3, 4):
		for iz in range(-5, 4):
			var w3: Vector3 = cabin_xform * Vector3(ix * 0.95, 0.0, iz * 0.8)
			_insert(_obstacles, Vector2(w3.x, w3.z), 0.65)
	_compute_village()


## Emplacements du village : terrain aplani, décor aléatoire tenu à l'écart, herbe dégagée.
func _compute_village() -> void:
	var dir: Vector2 = dock_direction.normalized()
	for id: StringName in VILLAGE_SITES:
		var site: Array = VILLAGE_SITES[id]
		var d: Vector2 = dir.rotated(site[0])
		var p: Vector2 = walk_point(site[0]) + d * float(site[1])
		var level: float = clampf(ground_height(p), 0.4, 3.0)
		_flats.append(Vector4(p.x, p.y, site[2], level))
		village_sites[id] = Transform3D(Basis.looking_at(Vector3(-d.x, 0.0, -d.y), Vector3.UP), Vector3(p.x, level, p.y))
		_insert(_placed, p, float(site[2]) + 2.5)
		_bare.append(Vector3(p.x, p.y, float(site[2]) * 0.75))
	# Tableau des défis : près du ponton, du côté opposé au comptoir, en retrait du sentier (5 m derrière),
	# tourné vers lui ; une petite allée y mène.
	var side := Vector2(-dir.y, dir.x)
	var on_path: Vector2 = walk_point(BOARD_ANGLE)
	var bp: Vector2 = on_path + dir.rotated(BOARD_ANGLE) * BOARD_BACK
	for k in 20:
		if ground_height(bp) > 0.35:
			break
		bp += dir.rotated(BOARD_ANGLE) * 0.4
	var face: Vector2 = (on_path - bp).normalized()
	var blevel: float = maxf(ground_height(bp), 0.35)
	_flats.append(Vector4(bp.x, bp.y, 1.4, blevel))
	village_sites[&"defis"] = Transform3D(Basis.looking_at(Vector3(face.x, 0.0, face.y), Vector3.UP), Vector3(bp.x, blevel, bp.y))
	_insert(_placed, bp, 2.4)
	_bare.append(Vector3(bp.x, bp.y, 1.6))
	# Hameau, ferme et cimetière : loin derrière le sentier, terrain aplani, tournés vers le chemin qui y mène.
	for id: StringName in HAMLET_SITES:
		var site: Array = HAMLET_SITES[id]
		var d: Vector2 = dir.rotated(site[0])
		var p: Vector2 = walk_point(site[0]) + d * float(site[1])
		var level: float = clampf(ground_height(p), 0.6, 4.0)
		_flats.append(Vector4(p.x, p.y, site[2], level))
		hamlet_sites[id] = Transform3D(Basis.looking_at(Vector3(-d.x, 0.0, -d.y), Vector3.UP), Vector3(p.x, level, p.y))
		_insert(_placed, p, float(site[2]) + 1.0)
		_bare.append(Vector3(p.x, p.y, float(site[2]) * 0.55))
	# Arche du grand ponton : à l'entrée des planches, -Z tourné vers l'eau (le long du ponton).
	village_sites[&"depart"] = Transform3D(Basis.looking_at(Vector3(-dir.x, 0.0, -dir.y), Vector3.UP),
		Vector3(_dock_root.x, 0.0, _dock_root.y))
	for k: float in [-1.0, 1.0]:
		_insert(_placed, _dock_root + side * k * (DOCK_HALF_WIDTH + 0.4), 1.0)


## Point du sentier dans la direction du ponton tournée de `angle` (0 = ponton). Il fait le tour de l'étang.
func walk_point(angle: float) -> Vector2:
	var d: Vector2 = dock_direction.normalized().rotated(angle)
	return _shore_along(d) + d * (3.9 + 0.7 * sin(angle * 6.0))


func shore_along(d: Vector2) -> Vector2:
	return _shore_along(d)


## Lieux du voyage rapide : { name, icon, at: où l'on arrive, yaw: regard } (et id pour ceux du village).
## Au village : les lieux du village ; en run : les spots de pêche et l'étal du marchand.
func places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var spots_out: Array[Dictionary] = []
	for spot: FishingSpot in spots:
		spots_out.append(_place(spot.display_name, &"rod", spot.approach, spot.seat.origin + spot.facing() * 4.0))
	if RunState.active:
		out.append_array(spots_out)
		out.append(_place(stand.display_name, &"bag", stand.approach, stand.global_position))
		return out
	for p: Dictionary in village.places:
		var entry: Dictionary = _place(p["name"], p["icon"], p["approach"], p["look"])
		entry["id"] = p["id"]
		out.append(entry)
	return out


func _place(label: String, icon: StringName, at: Vector3, look: Vector3) -> Dictionary:
	# Si un élément du décor gêne, on arrive juste à côté.
	var p := Vector2(at.x, at.z)
	for k in 49:
		var q: Vector2 = p + Vector2(0.4 * ceilf(k / 8.0), 0.0).rotated(TAU * k / 8.0)
		if can_stand(q):
			p = q
			break
	return {"name": label, "icon": icon, "at": Vector3(p.x, floor_height(p), p.y), "yaw": atan2(p.x - look.x, p.y - look.z)}


## Pontons, pour le plan : [racine, bout, …].
func pier_segments() -> Array:
	return _piers


func dock_root() -> Vector2:
	return _dock_root


## Vrai si rien n'est posé à cet endroit (rocher, nénuphar, barque, ponton…) et qu'aucune ligne n'y passe.
func is_free(p: Vector2, radius: float) -> bool:
	for spot: FishingSpot in spots:
		var seat := Vector2(spot.seat.origin.x, spot.seat.origin.z)
		var facing := Vector2(spot.facing().x, spot.facing().z)
		if _segment_distance(p, seat, seat + facing * (spot.cast_max + 1.0)) < 2.5 + radius:
			return false
	return not _hits(_placed, p, radius) and not _hits(_obstacles, p, radius) and not is_on_dock(p)


## Réserve un cercle : le décor aléatoire n'y pousse pas.
func reserve(p: Vector2, radius: float) -> void:
	_insert(_placed, p, radius)


## Rend un cercle infranchissable à pied.
func block(p: Vector2, radius: float) -> void:
	_insert(_obstacles, p, radius)


func clear_grass(p: Vector2, radius: float) -> void:
	_bare.append(Vector3(p.x, p.y, radius))


## Fait suivre les vagues à `node`.
func add_floater(node: Node3D, base: float) -> void:
	_floaters.append(node)
	_float_bases.append(base)


## Sentier de terre battue : il fait le tour de l'étang et relie les trois spots, le comptoir et la cabane.
func _compute_paths() -> void:
	var n: int = 400
	_path_image = Image.create_empty(n, n, false, Image.FORMAT_RF)
	_path_image.fill(Color(3.0, 0.0, 0.0))
	var dir: Vector2 = dock_direction.normalized()
	var steps: int = 64
	for i in steps:
		_stamp_path(walk_point(TAU * i / steps), walk_point(TAU * (i + 1) / steps))
	_stamp_path(_dock_root, _dock_root + dir * 3.6)
	_stamp_path(_piers[1][0], walk_point(-1.9))
	_stamp_path(Vector2(spots[1].approach.x, spots[1].approach.z), walk_point(1.75))
	var porch: Vector3 = cabin_xform * Vector3(-0.9, 0.0, -4.6)
	_stamp_path(walk_point(CABIN_ANGLE), Vector2(porch.x, porch.z))
	var front: Vector3 = _stand_xform * Vector3(0.0, 0.0, -1.5)
	_stamp_path(_dock_root + dir * 3.0, Vector2(front.x, front.z))
	# Allées du village : du sentier jusqu'au seuil de chaque lieu.
	for id: StringName in VILLAGE_SITES:
		var site: Array = VILLAGE_SITES[id]
		var door: Vector3 = village_sites[id] * Vector3(0.0, 0.0, -float(site[2]) * 0.55)
		_stamp_path(walk_point(site[0]), Vector2(door.x, door.z))
	# Chemins de terre jusqu'au cœur du hameau, de la ferme et du cimetière.
	for id: StringName in HAMLET_SITES:
		var heart: Vector3 = hamlet_sites[id] * Vector3(0.0, 0.0, 0.0)
		_stamp_path(walk_point(HAMLET_SITES[id][0]), Vector2(heart.x, heart.z))
	var board: Vector3 = village_sites[&"defis"] * Vector3(0.0, 0.0, -1.8)
	_stamp_path(walk_point(BOARD_ANGLE), Vector2(board.x, board.z))
	_path_texture = ImageTexture.create_from_image(_path_image)


func _stamp_path(a: Vector2, b: Vector2) -> void:
	var n: int = _path_image.get_width()
	var scale_px: float = float(n) / path_span
	var corner: Vector2 = pond_center - Vector2.ONE * path_span * 0.5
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
	var q: Vector2 = ((p - pond_center) / path_span + Vector2.ONE * 0.5) * n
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


## Rive côté caméra de pêche : rien de haut ne doit y masquer l'eau (version publique, pour le folklore).
func is_foreground(p: Vector2) -> bool:
	return _is_foreground(p)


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
	mat.set_shader_parameter("grass_color", _pal.grass)
	mat.set_shader_parameter("moss_color", _pal.ground_moss)
	mat.set_shader_parameter("dry_color", _pal.ground_dry)
	mat.set_shader_parameter("pond_center", pond_center)
	mat.set_shader_parameter("pond_radii", _sand_radii())
	mat.set_shader_parameter("path_map", _path_texture)
	mat.set_shader_parameter("path_span", path_span)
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
		col = _pal.rock.lerp(_pal.sky, 0.3).lerp(_pal.foam, clampf((p.y - 34.0) / 22.0, 0.0, 0.85))  # sommets enneigés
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
	var wood: Color = _pal.wood.lightened(0.15)
	LowPolyShapes.limb(b, t * Vector3(0.0, -0.1, 0.0), t * Vector3(0.0, 1.09, 0.0), 0.06, 0.05, 6, wood.darkened(0.15), _rng)
	var board := Transform3D(t.basis * Basis(Vector3.BACK, _rng.randf_range(-0.06, 0.06)), t * Vector3(0.0, 1.22, 0.0))
	LowPolyShapes.beveled_box(b, board, Vector3(0.62, 0.34, 0.05), 0.02, _pal.wood.lightened(0.3), _rng)
	_sign_fish(b, board)
	_sign_fish(b, board * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))


func _sign_fish(b: LowPolyMesh, board: Transform3D) -> void:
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


## Essences : 0 à 4 feuillus (dont un doré), 5 à 7 sapins, 8 à 10 bouleaux, 11 et 12 saules.
func _build_trees() -> void:
	var meshes: Array[ArrayMesh] = []
	var golden: Color = _pal.grass.lerp(_pal.flower_yellow, 0.55)
	for leaf: Color in [_pal.grass.darkened(0.14), _pal.grass.darkened(0.04), _pal.grass.lerp(_pal.water_shallow, 0.18).darkened(0.06),
			_pal.grass.lightened(0.08), golden]:
		var b := LowPolyMesh.new()
		_round_tree(b, leaf)
		meshes.append(b.commit(LowPolyShapes.WIND))
	for v in 3:
		var b := LowPolyMesh.new()
		_conifer(b)
		meshes.append(b.commit(LowPolyShapes.WIND))
	for v in 3:
		var b := LowPolyMesh.new()
		_birch(b, golden.lerp(_pal.grass, 0.35) if v == 2 else _pal.grass.lerp(_pal.flower_yellow, 0.16).lightened(0.06))
		meshes.append(b.commit(LowPolyShapes.WIND))
	for v in 2:
		var b := LowPolyMesh.new()
		_willow(b)
		meshes.append(b.commit(LowPolyShapes.WIND))
	var lists: Array = _empty_lists(meshes.size())
	var willows: int = _shore_willows(lists)
	for _attempt in 1500:
		if willows >= 7:
			break
		var p: Vector2 = _random_point(pond_radii.x + 14.0)
		var d: float = pond_sdf(p)
		if d < 3.2 or d > 11.0 or _is_foreground(p) or _is_blocked(p, 5.5):
			continue
		_plant(lists, 11 + willows % 2, p, _rng.randf_range(0.85, 1.1), 4.5, 0.75)
		willows += 1
	var made: int = 0
	for _attempt in 9000:
		if made >= 540:
			break
		var p: Vector2 = _random_point(WALK_RADIUS + 60.0)
		var d: float = pond_sdf(p)
		if d < 5.0 or _is_foreground(p):
			continue
		# Bosquets et forêts : densité donnée par un bruit à grande échelle.
		var forest: float = _forest(p)
		if _rng.randf() > smoothstep(0.38, 0.7, forest) * 0.95 + 0.03:
			continue
		var s: float = _rng.randf_range(0.8, 1.3)
		if _is_blocked(p, 3.0 * s):
			continue
		# Cœur des forêts : surtout des sapins ; ailleurs des feuillus, avec des bosquets de bouleaux.
		var v: int = _rng.randi() % 4
		if forest > 0.62:
			v = 5 + _rng.randi() % 3
		elif _noise.get_noise_2d(p.x * 0.5 + 500.0, p.y * 0.5) > 0.12:
			v = 8 + _rng.randi() % 3
		elif _rng.randf() < 0.1:
			v = 4
		_plant(lists, v, p, s, 3.0 * s, (0.4 if v >= 8 else 0.55) * s)
		made += 1
	_instance_by_area(meshes, lists)


## Saules imposés (variantes 11 et 12) avant ceux semés au hasard ; renvoie leur nombre.
## À l'étang : un de chaque côté de la roselière.
func _shore_willows(lists: Array) -> int:
	var willows: int = 0
	var dir: Vector2 = dock_direction.normalized()
	for a: float in [-1.9 + 0.36, -1.9 - 0.34]:
		var d: Vector2 = dir.rotated(a)
		_plant(lists, 11 + willows % 2, _shore_along(d) + d * 8.2, 1.0, 3.5, 0.75)
		willows += 1
	return willows


## Découpe les arbres en un cœur et huit secteurs lointains : ceux qui sont hors champ ou hors d'ombre ne coûtent rien.
func _instance_by_area(meshes: Array[ArrayMesh], lists: Array) -> void:
	var areas: Array = []
	for a in 9:
		areas.append(_empty_lists(meshes.size()))
	for v in meshes.size():
		for t: Transform3D in lists[v]:
			var rel := Vector2(t.origin.x, t.origin.z) - pond_center
			var area: int = 0 if rel.length() < 58.0 else 1 + int(wrapf(rel.angle(), 0.0, TAU) / TAU * 8.0) % 8
			(areas[area][v] as Array).append(t)
	for a: Array in areas:
		_instance_variants(meshes, a)


func _forest(p: Vector2) -> float:
	return _noise.get_noise_2d(p.x * 0.25 - 300.0, p.y * 0.25) * 0.5 + 0.5


func _plant(lists: Array, v: int, p: Vector2, s: float, room: float, trunk: float) -> void:
	_insert(_placed, p, room)
	_insert(_obstacles, p, trunk)
	if v < 5 or v > 7:
		leafy_trees.append(ground_point(p))
	(lists[v] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.92, 1.12), s)),
		ground_point(p) + Vector3(0.0, -0.15, 0.0)))


func _leaf_shade(leaf: Color) -> Callable:
	return func(dir: Vector3) -> Color:
		return leaf.darkened(0.16) if dir.y < -0.3 else (leaf.lightened(0.09) if dir.y > 0.5 else leaf)


## Feuillu : tronc évasé de 3 à 4 m, houppier de 5 à 7 volumes de tailles variées (8 à 11 m de haut).
func _round_tree(b: LowPolyMesh, leaf: Color) -> void:
	var h: float = _rng.randf_range(2.8, 3.8)
	var bark: Color = _pal.wood.darkened(0.12)
	var lean := Vector3(_rng.randf_range(-0.3, 0.3), h, _rng.randf_range(-0.3, 0.3))
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, 0.7, 0.0), 0.52, 0.34, 7, bark, _rng)
	LowPolyShapes.limb(b, Vector3(0.0, 0.6, 0.0), lean, 0.35, 0.24, 7, bark, _rng)
	for k in 3:
		var branch_dir := Vector3(cos(k * 2.1 + 0.4), 1.1, sin(k * 2.1 + 0.4)).normalized()
		var start: Vector3 = lean * 0.78
		LowPolyShapes.limb(b, start, start + branch_dir * 1.8, 0.14, 0.08, 5, _pal.wood.darkened(0.18), _rng)
	var shade_fn: Callable = _leaf_shade(leaf)
	LowPolyShapes.blob(b, lean + Vector3(0.0, 2.5, 0.0), Vector3(2.3, 2.0, 2.3), 1, leaf, _rng, 0.12, 0.03, Basis.IDENTITY, shade_fn)
	var puffs: int = 4 + _rng.randi() % 3
	for k in puffs:
		var a: float = TAU * (float(k) + _rng.randf_range(-0.25, 0.25)) / float(puffs)
		var r: float = _rng.randf_range(1.15, 1.75)
		LowPolyShapes.blob(b, lean + Vector3(cos(a) * 1.9, _rng.randf_range(0.9, 2.5), sin(a) * 1.9), Vector3(r, r * 0.8, r), 1, leaf,
			_rng, 0.12, 0.03, Basis(Vector3.UP, a), shade_fn)


## Sapin : 4 ou 5 étages aux bords dentelés, légèrement tournés et décentrés (9 à 13 m).
func _conifer(b: LowPolyMesh) -> void:
	var trunk_h: float = 1.5
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, trunk_h, 0.0), 0.36, 0.26, 6, _pal.wood.darkened(0.2), _rng)
	var green: Color = _pal.grass.lerp(_pal.water_deep, 0.38).darkened(0.03)
	var y: float = trunk_h - 0.3
	var r: float = _rng.randf_range(2.5, 3.0)
	for tier in 4 + _rng.randi() % 2:
		var hgt: float = r * 1.3
		var points: int = 8
		var off := Vector3(_rng.randf_range(-0.1, 0.1), y, _rng.randf_range(-0.1, 0.1))
		var turn: float = _rng.randf() * TAU
		var top: Vector3 = off + Vector3(0.0, hgt, 0.0)
		var hub: Vector3 = off + Vector3(0.0, hgt * 0.18, 0.0)
		var rim: Array[Vector3] = []
		for k in points * 2:
			var a: float = turn + PI * k / points
			var tip: bool = k % 2 == 0
			rim.append(off + Vector3(cos(a), 0.0, sin(a)) * r * (_rng.randf_range(0.94, 1.08) if tip else 0.74)
				+ Vector3(0.0, 0.0 if tip else hgt * 0.13, 0.0))
		var tone: Color = green.lightened(tier * 0.035)
		for k in points * 2:
			var p0: Vector3 = rim[k]
			var p1: Vector3 = rim[(k + 1) % rim.size()]
			b.tri(p0, p1, top, LowPolyShapes.shade(tone, _rng, 0.04), (p0 + p1) * 0.5 - off + Vector3(0.0, r * 0.6, 0.0))
			b.tri(p0, p1, hub, green.darkened(0.22), Vector3.DOWN)
		y += hgt * 0.47
		r *= 0.77


## Bouleau : fût blanc marqué de noir, houppier léger et étroit (8 à 10 m).
func _birch(b: LowPolyMesh, leaf: Color) -> void:
	var bark: Color = _pal.foam.lerp(_pal.rock, 0.12)
	var top := Vector3(_rng.randf_range(-0.5, 0.5), 6.6, _rng.randf_range(-0.5, 0.5))
	LowPolyShapes.limb(b, Vector3.ZERO, top, 0.21, 0.08, 7, bark, _rng, 0.02)
	for k in 8:
		var f: float = 0.06 + 0.085 * k + _rng.randf_range(0.0, 0.03)
		var a: float = _rng.randf() * TAU
		var r: float = lerpf(0.21, 0.08, f)
		LowPolyShapes.blob(b, top * f + Vector3(cos(a), 0.0, sin(a)) * r * 0.75, Vector3(0.1, 0.035, 0.1) * (1.2 - f * 0.5), 0,
			_pal.text, null, 0.0, 0.0, Basis(Vector3.UP, a))
	for k in 4:
		var a: float = k * 1.9 + 0.5
		var start: Vector3 = top * (0.45 + 0.1 * k)
		LowPolyShapes.limb(b, start, start + Vector3(cos(a), 1.3, sin(a)).normalized() * 1.3, 0.05, 0.03, 4, bark.darkened(0.1), _rng)
	var shade_fn: Callable = _leaf_shade(leaf)
	for k in 7:
		var f: float = float(k) / 6.0
		var a: float = k * 2.4
		var spread: float = lerpf(1.15, 0.0, f)
		var r: float = lerpf(1.25, 0.75, f) * _rng.randf_range(0.9, 1.1)
		LowPolyShapes.blob(b, Vector3(cos(a) * spread, lerpf(3.9, 7.5, f), sin(a) * spread) + Vector3(top.x, 0.0, top.z) * f,
			Vector3(r * 0.95, r * 0.9, r * 0.95), 1, leaf, _rng, 0.14, 0.035, Basis.IDENTITY, shade_fn)


## Saule pleureur : tronc court et épais, dôme bas et rideaux de branches qui retombent.
func _willow(b: LowPolyMesh) -> void:
	var bark: Color = _pal.wood.lerp(_pal.rock, 0.35).darkened(0.12)
	var leaf: Color = _pal.grass.lerp(_pal.flower_yellow, 0.12)
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.1, 1.2, 0.0), 0.72, 0.48, 8, bark, _rng)
	LowPolyShapes.limb(b, Vector3(0.1, 1.1, 0.0), Vector3(0.3, 3.6, 0.1), 0.5, 0.3, 7, bark, _rng)
	for k in 3:
		var a: float = k * 2.1
		LowPolyShapes.limb(b, Vector3(0.25, 2.6, 0.05), Vector3(0.25 + cos(a) * 1.8, 4.5, sin(a) * 1.8), 0.2, 0.1, 5, bark, _rng)
	LowPolyShapes.blob(b, Vector3(0.2, 5.0, 0.0), Vector3(3.05, 1.6, 3.05), 1, leaf, _rng, 0.14, 0.03, Basis.IDENTITY, _leaf_shade(leaf))
	for ring in 3:
		var n: int = [34, 24, 14][ring]
		var radius: float = [3.0, 2.5, 1.8][ring]
		for k in n:
			var a: float = TAU * (float(k) + _rng.randf_range(-0.3, 0.3)) / n + ring * 0.4
			var out := Vector3(cos(a), 0.0, sin(a))
			var side := Vector3(-sin(a), 0.0, cos(a)) * _rng.randf_range(0.24, 0.36)
			var c := Vector3(0.2, 0.0, 0.0)
			var top: Vector3 = c + out * radius * (0.78 if ring == 0 else 0.86) + Vector3(0.0, 5.95 if ring == 0 else 5.2, 0.0)
			var mid: Vector3 = c + out * radius * 1.13 + Vector3(0.0, 4.2 if ring == 0 else 3.8, 0.0)
			var tip: Vector3 = c + out * radius * 1.07 + Vector3(0.0, _rng.randf_range(0.5, 1.9) + ring * 0.3, 0.0)
			var tone: Color = LowPolyShapes.shade(leaf.darkened(0.07 * ring), _rng, 0.07)
			b.double_tri(top - side, top + side, mid + side * 0.95, tone, out, 0.01)
			b.double_tri(top - side, mid + side * 0.95, mid - side * 0.95, tone, out, 0.01)
			b.double_tri(mid - side * 0.95, mid + side * 0.95, tip, tone.darkened(0.05), out, 0.01)


## Souches et troncs couchés, avec mousse et champignons, à l'orée des bois.
func _build_stumps() -> void:
	var meshes: Array[ArrayMesh] = []
	var bark: Color = _pal.wood.darkened(0.1)
	var cut: Color = _pal.wood.lightened(0.32)
	for v in 2:
		var b := LowPolyMesh.new()
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.62, -0.2), Vector2(0.4, 0.22), Vector2(0.36, 0.55), Vector2(0.0, 0.57)]), 8,
			PackedColorArray([bark, bark, cut]), Transform3D.IDENTITY, _rng, 0.05)
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.2, 0.572), Vector2(0.0, 0.585)]), 8, PackedColorArray([cut.darkened(0.12)]),
			Transform3D.IDENTITY, _rng, 0.02)
		_mushrooms(b, Vector3(0.6, 0.02, 0.2), 3 + v)
		meshes.append(b.commit(LowPolyShapes.MATTE))
	for v in 2:
		var b := LowPolyMesh.new()
		LowPolyShapes.limb(b, Vector3(-1.5, 0.24, 0.0), Vector3(1.5, 0.2, 0.0), 0.32, 0.25, 8, bark, _rng, 0.05, 0.02)
		for sx: float in [-1.0, 1.0]:
			LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.24 if sx < 0.0 else 0.19, 0.0), Vector2(0.0, 0.015)]), 8, PackedColorArray([cut]),
				Transform3D(LowPolyShapes.basis_from_y(Vector3(sx, 0.0, 0.0)), Vector3(sx * 1.515, 0.24 if sx < 0.0 else 0.2, 0.0)), _rng, 0.02)
		LowPolyShapes.limb(b, Vector3(0.5, 0.35, 0.0), Vector3(0.75, 0.85, 0.25), 0.08, 0.05, 5, bark, _rng)
		LowPolyShapes.blob(b, Vector3(-0.5, 0.46, 0.0), Vector3(0.65, 0.12, 0.24), 1, _pal.grass.darkened(0.1), _rng, 0.15, 0.04)
		_mushrooms(b, Vector3(-0.2 + v * 0.8, 0.02, 0.45), 4)
		meshes.append(b.commit(LowPolyShapes.MATTE))
	var lists: Array = _empty_lists(meshes.size())
	var made: int = 0
	for _attempt in 4000:
		if made >= 46:
			break
		var p: Vector2 = _random_point(120.0)
		var v: int = _rng.randi() % 4
		var room: float = 0.9 if v < 2 else 1.8
		if pond_sdf(p) < 5.0 or _forest(p) < 0.42 or _is_blocked(p, room):
			continue
		var turn: float = _rng.randf() * TAU
		_insert(_placed, p, room)
		for k: float in ([0.0] if v < 2 else [-1.1, -0.4, 0.4, 1.1]):
			_insert(_obstacles, p + Vector2(cos(turn), -sin(turn)) * k, 0.55)
		(lists[v] as Array).append(Transform3D(Basis(Vector3.UP, turn), ground_point(p)))
		made += 1
	_instance_variants(meshes, lists, true)


func _mushrooms(b: LowPolyMesh, at: Vector3, count: int) -> void:
	for k in count:
		var p: Vector3 = at + Vector3(_rng.randf_range(-0.16, 0.16), 0.0, _rng.randf_range(-0.1, 0.16))
		var h: float = _rng.randf_range(0.1, 0.2)
		LowPolyShapes.limb(b, p, p + Vector3(0.0, h, 0.0), 0.025, 0.02, 5, _pal.foam)
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.05, 0.05), Vector2(0.0, 0.07)]), 7,
			PackedColorArray([_pal.foam, _pal.accent, _pal.accent.lightened(0.08)]), Transform3D(Basis.IDENTITY, p + Vector3(0.0, h, 0.0)), _rng, 0.03)


## Galets semés à la limite de l'eau.
func _build_pebbles() -> void:
	var meshes: Array[ArrayMesh] = []
	for v in 3:
		var b := LowPolyMesh.new()
		var col: Color = [_pal.rock.lightened(0.3), _pal.rock.lerp(_pal.sand, 0.6), _pal.rock.lightened(0.1)][v]
		LowPolyShapes.blob(b, Vector3.ZERO, Vector3(1.0, 0.5, 0.75), 0, col, _rng, 0.12, 0.05)
		meshes.append(b.commit(LowPolyShapes.MATTE))
	var lists: Array = _empty_lists(3)
	for cluster in 130:
		var d: Vector2 = Vector2.from_angle(_rng.randf() * TAU)
		var c: Vector2 = _shore_along(d) + d * _rng.randf_range(-0.9, 0.9)
		for k in _rng.randi_range(3, 8):
			var p: Vector2 = c + Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.8, 0.8))
			(lists[_rng.randi() % 3] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(
				Vector3.ONE * _rng.randf_range(0.05, 0.17)), ground_point(p)))
	_instance_variants(meshes, lists, false)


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
	_build_thickets(lists)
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


## Fourrés : des buissons serrés, de tailles très variées, posés là où le sol est resté nu (aucun décor
## à 7 m à la ronde). Semés un par un, les buissons laissaient de grands aplats vides entre eux ; groupés,
## ils dessinent des masses qui structurent la vue. La rive côté caméra (sans arbres, pour ne pas masquer
## l'eau) en reçoit d'abord quelques-uns, plus bas que les autres.
func _build_thickets(lists: Array) -> void:
	thickets = 0
	for _attempt in 600:
		if thickets >= THICKETS_NEAR:
			break
		var c: Vector2 = _random_point(pond_radii.x + 32.0)
		if _is_foreground(c) and pond_sdf(c) > 7.0:
			_thicket(lists, c, 1.15, 2.5)
	for _attempt in 1500:
		if thickets >= THICKETS:
			break
		_thicket(lists, _random_point(WALK_RADIUS + 25.0), 1.35, 7.0)


## Un fourré autour de `c` s'il n'y a aucun décor à `clear` mètres : 4 à 7 buissons, les plus gros
## (`biggest`) au cœur. Les buissons eux-mêmes évitent seulement les obstacles (rochers, souches, lieux).
func _thicket(lists: Array, c: Vector2, biggest: float, clear: float) -> void:
	if pond_sdf(c) < 7.0 or _hits(_placed, c, clear) or _is_blocked(c, 3.0):
		return
	var n: int = _rng.randi_range(4, 7)
	var put: int = 0
	for k in n * 3:
		if put >= n:
			break
		var p: Vector2 = c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 2.8)
		var s: float = lerpf(biggest, 0.5, (p - c).length() / 2.8) * _rng.randf_range(0.85, 1.1)
		if pond_sdf(p) < 3.0 or path_distance(p) < 1.8 + s or _hits(_obstacles, p, 0.6 * s):
			continue
		_insert(_obstacles, p, 0.8 * s)
		(lists[_rng.randi() % lists.size()] as Array).append(
			Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.05), s)), ground_point(p)))
		put += 1
	if put >= 3:
		_insert(_placed, c, 3.6)
		thickets += 1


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
			pads.append(pad)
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
	for j in n:
		for i in n:
			var p: Vector2 = pond_center + (Vector2(i + 0.5, j + 0.5) / float(n) - Vector2.ONE * 0.5) * MAP_SPAN
			heights[j * n + i] = ground_height(p)
			var col: Color = _grass_color(p, heights[j * n + i])
			var thick: float = _noise.get_noise_2d(p.x * 0.9 - 40.0, p.y * 0.9 + 25.0)
			col.a = clampf(0.72 + thick * 0.9, 0.25, 1.0)
			for o: Vector3 in _bare:
				col.a *= smoothstep(o.z - 0.2, o.z + 1.0, p.distance_to(Vector2(o.x, o.y)))
			tints.set_pixel(i, j, col)
	var height_image := Image.create_from_data(n, n, false, Image.FORMAT_RF, heights.to_byte_array())
	grass = GrassField.new()
	grass.name = "Herbe"
	add_child(grass)
	grass.setup(_rng, ImageTexture.create_from_image(height_image), ImageTexture.create_from_image(tints), MAP_SPAN,
		_path_texture, path_span, pond_center)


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
		if pond_sdf(c) > 3.2:
			flower_points.append(ground_point(c))
		for k in _rng.randi_range(7, 16):
			var p: Vector2 = c + Vector2.from_angle(_rng.randf() * TAU) * 3.4 * sqrt(_rng.randf())
			if pond_sdf(p) < 3.2 or path_distance(p) < 1.2 or _hits(_obstacles, p, 0.15) \
					or _bare.any(func(o: Vector3) -> bool: return p.distance_to(Vector2(o.x, o.y)) < o.z + 0.4):
				continue
			(lists[kind] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(
				Vector3.ONE * _rng.randf_range(0.85, 1.35)), ground_point(p)))
	_instance_variants(meshes, lists, false, 95.0)
