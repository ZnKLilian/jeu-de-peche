class_name PondZone
extends Node3D
## Zone de l'étang à l'échelle réelle (pêcheur d'environ 1,80 m) : étang d'une soixantaine de mètres,
## ponton, bosquets et prairies sur environ 340 m de diamètre praticable, collines et montagnes au loin.
## Tout est généré à partir d'une graine ; le décor répété (arbres, rochers, buissons, herbe) est instancié.

const WALK_RADIUS: float = 170.0       ## distance au centre de l'étang au-delà de laquelle on ne marche plus
const DOCK_HALF_WIDTH: float = 0.95
## Dimensions des modèles du ponton (m), étirés à la largeur et à la longueur voulues.
const PLANK_WIDTH: float = 1.9
const BEAM_LENGTH: float = 2.2
## Distance (m) jusqu'où chaque famille garde sa version détaillée, en qualité haute.
const TERRAIN_TILES: int = 10          ## dalles du sol par côté
const TREES_REACH: float = 34.0
const GROUND_REACH: float = 24.0
const PATH_SPAN: float = 210.0         ## côté de la carte du sentier, en mètres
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
## Lieux du second plan (SurroundingsDecor) : identifiant → [angle depuis le ponton, recul (m), rayon aplani (m), butte (m)].
const OUTER_SITES := {
	&"pecheurs": [-0.92, 38.0, 15.0, 0.0],
	&"verger": [0.98, 40.0, 13.0, 0.0],
	&"moulin": [2.52, 50.0, 7.0, 3.5],
	&"ruines": [-2.70, 54.0, 13.0, 0.0],
}
const OUTER_DOOR: float = 0.55         ## leur chemin s'arrête à cette part du rayon, devant le cœur du lieu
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
## Hameau des pêcheurs, verger, moulin à vent, ruines : repères locaux (-Z vers le sentier).
var outer_sites: Dictionary = {}
## Cours, clôtures, potagers, sous-bois et lieux du second plan.
var surroundings: SurroundingsDecor
## Cabane de la rive d'en face (repère local : -Z vers l'étang).
var cabin_xform: Transform3D
## Lieux du village (arbre des talents, musée, atelier, tableau des défis, départ au grand ponton) :
## identifiant → repère local, -Z tourné vers ceux qui arrivent.
var village_sites: Dictionary = {}
## Arbre des talents, musée, atelier, tableau des défis et arche du grand ponton.
var village: VillagePlaces
var _flats: Array[Vector4] = []        # terrains aplanis : x, z, rayon, hauteur
var _knolls: Array[Vector4] = []       # buttes : x, z, rayon du sommet, hauteur
var _bare: Array[Vector3] = []         # sol nu, sans herbe ni fleurs : x, z, rayon
var _path_map := PackedFloat32Array()  # distance au sentier en mètres (plafonnée à 3), `_path_size` cases de côté
var _path_size: int = 0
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
	surroundings = SurroundingsDecor.new()
	surroundings.name = "Abords"
	add_child(surroundings)
	surroundings.build(self)
	_build_reeds()
	_build_rocks()
	_build_trees()
	folk.hang_in_trees()
	_build_bushes()
	_build_stumps()
	_build_pebbles()
	_build_lily_pads()
	surroundings.grow()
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
	surroundings.set_night(night)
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
	for k: Vector4 in _knolls:
		h += k.w * (1.0 - smoothstep(k.z, k.z + 24.0, p.distance_to(Vector2(k.x, k.y))))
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
	# À pas de 0,8 m, puis de 5 cm dans le dernier intervalle : même point, seize fois moins de calculs.
	var k: int = 0
	while k < 2400 and ground_height(pond_center + dir * (k * 0.05)) < 0.0:
		k += 16
	k = maxi(k - 16, 0)
	while k < 2400 and ground_height(pond_center + dir * (k * 0.05)) < 0.0:
		k += 1
	return pond_center + dir * (k * 0.05)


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
		_insert(_placed, p - d * (float(site[2]) + 3.0), 4.0)  # rien de haut devant la façade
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
		_insert(_placed, p - d * (float(site[2]) + 2.5), 5.0)
		_bare.append(Vector3(p.x, p.y, float(site[2]) * 0.55))
	for id: StringName in OUTER_SITES:
		var site: Array = OUTER_SITES[id]
		var d: Vector2 = dir.rotated(site[0])
		var p: Vector2 = walk_point(site[0]) + d * float(site[1])
		if float(site[3]) > 0.0:
			_knolls.append(Vector4(p.x, p.y, site[2], site[3]))
		var level: float = clampf(ground_height(p), 0.8, 8.0)
		_flats.append(Vector4(p.x, p.y, site[2], level))
		outer_sites[id] = Transform3D(Basis.looking_at(Vector3(-d.x, 0.0, -d.y), Vector3.UP), Vector3(p.x, level, p.y))
		_insert(_placed, p, float(site[2]) + 2.0)
		_insert(_placed, p - d * (float(site[2]) + 3.5), 5.0)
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


## Vrai si un obstacle couvre `p`.
func is_blocked_at(p: Vector2) -> bool:
	return _hits(_obstacles, p, 0.05)


## Vrai sur le sol nu d'un lieu (cour, champ).
func is_bare(p: Vector2, margin: float = 0.0) -> bool:
	return _bare.any(func(o: Vector3) -> bool: return p.distance_to(Vector2(o.x, o.y)) < o.z + margin)


## Densité de la forêt en `p` (0 : pré, 1 : cœur des bois).
func forest_at(p: Vector2) -> float:
	return _forest(p)


## Point au hasard pour semer du décor.
func scatter_point(radius: float) -> Vector2:
	return _random_point(radius)


## Fait suivre les vagues à `node`.
func add_floater(node: Node3D, base: float) -> void:
	_floaters.append(node)
	_float_bases.append(base)


## Sentier de terre battue : il fait le tour de l'étang et relie les trois spots, le comptoir et la cabane.
func _compute_paths() -> void:
	var n: int = 520
	_open_path_map(n)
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
	for id: StringName in OUTER_SITES:
		var inner: Vector3 = outer_sites[id] * Vector3(0.0, 0.0, -float(OUTER_SITES[id][2]) * OUTER_DOOR)
		_stamp_path(walk_point(OUTER_SITES[id][0]), Vector2(inner.x, inner.z))
	var board: Vector3 = village_sites[&"defis"] * Vector3(0.0, 0.0, -1.8)
	_stamp_path(walk_point(BOARD_ANGLE), Vector2(board.x, board.z))
	_close_path_map()


func _open_path_map(n: int) -> void:
	_path_size = n
	_path_map.resize(n * n)
	_path_map.fill(3.0)


func _close_path_map() -> void:
	_path_texture = ImageTexture.create_from_image(
		Image.create_from_data(_path_size, _path_size, false, Image.FORMAT_RF, _path_map.to_byte_array()))


func _stamp_path(a: Vector2, b: Vector2) -> void:
	var n: int = _path_size
	var scale_px: float = float(n) / path_span
	var corner: Vector2 = pond_center - Vector2.ONE * path_span * 0.5
	var lo: Vector2 = ((a.min(b) - Vector2.ONE * 3.0 - corner) * scale_px).floor()
	var hi: Vector2 = ((a.max(b) + Vector2.ONE * 3.0 - corner) * scale_px).ceil()
	for j in range(maxi(int(lo.y), 0), mini(int(hi.y), n - 1) + 1):
		for i in range(maxi(int(lo.x), 0), mini(int(hi.x), n - 1) + 1):
			var d: float = _segment_distance(corner + Vector2(i + 0.5, j + 0.5) / scale_px, a, b)
			if d < _path_map[j * n + i]:
				_path_map[j * n + i] = d


## Distance au milieu du sentier (3 m au plus).
func path_distance(p: Vector2) -> float:
	var n: int = _path_size
	var q: Vector2 = ((p - pond_center) / path_span + Vector2.ONE * 0.5) * n
	if q.x < 0.0 or q.y < 0.0 or q.x >= n or q.y >= n:
		return 3.0
	return _path_map[int(q.y) * n + int(q.x)]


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
	if path_distance(p) < 0.9 + minf(radius, 2.05):   # la carte du sentier plafonne à 3 m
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
	var n: int = terrain_cells
	var coords: Array[float] = []
	for i in n + 1:
		coords.append(_grid_coord(float(i) / float(n) * 2.0 - 1.0))
	var flat: Array[Vector2] = []
	for j in n + 1:
		for i in n + 1:
			var p := Vector2(coords[i], coords[j]) + pond_center
			if i > 0 and i < n and j > 0 and j < n:
				var sx: float = (coords[i + 1] - coords[i - 1]) * 0.5
				var sz: float = (coords[j + 1] - coords[j - 1]) * 0.5
				p += Vector2(_rng.randf_range(-0.3, 0.3) * sx, _rng.randf_range(-0.3, 0.3) * sz)
			flat.append(p)
	var tall: PackedFloat32Array = _sample_heights(n + 1, n + 1, func(i: int, j: int) -> Vector2: return flat[j * (n + 1) + i])
	var pts: Array[Vector3] = []
	for k in flat.size():
		pts.append(Vector3(flat[k].x, tall[k], flat[k].y))
	# Le sol est découpé en dalles : celles qui sont hors champ ne coûtent rien. Chaque dalle garde à côté un maillage
	# nu aux sommets partagés, pour les passes qui n'ont besoin que de la forme (profondeur, ombres).
	var tiles: Array[LowPolyMesh] = []
	var bare: Array[PackedInt32Array] = []
	for k in TERRAIN_TILES * TERRAIN_TILES:
		tiles.append(LowPolyMesh.new())
		bare.append(PackedInt32Array())
	for j in n:
		for i in n:
			var k: int = (j * TERRAIN_TILES / n) * TERRAIN_TILES + i * TERRAIN_TILES / n
			var b: LowPolyMesh = tiles[k]
			var ia: int = j * (n + 1) + i
			var ib: int = ia + 1
			var ic: int = ib + n + 1
			var id: int = ia + n + 1
			var a: Vector3 = pts[ia]
			var bq: Vector3 = pts[ib]
			var c: Vector3 = pts[ic]
			var d: Vector3 = pts[id]
			if (i + j) % 2 == 0:
				_ground_tri(b, a, bq, c)
				_ground_tri(b, a, c, d)
				bare[k].append_array([ia, ib, ic, ia, ic, id])
			else:
				_ground_tri(b, a, bq, d)
				_ground_tri(b, bq, c, d)
				bare[k].append_array([ia, ib, id, ib, ic, id])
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
	mat.set_shader_parameter("lattice", _lattice())
	var ground := Node3D.new()
	ground.name = "Sol"
	add_child(ground)
	for k in tiles.size():
		var tile: ArrayMesh = tiles[k].commit(mat)
		tile.shadow_mesh = _bare_mesh(bare[k], pts)
		LowPolyShapes.make_instance(ground, tile)


## Maillage réduit à sa forme : sommets de la grille partagés entre triangles.
static func _bare_mesh(corners: PackedInt32Array, pts: Array[Vector3]) -> ArrayMesh:
	var rank: Dictionary = {}
	var verts := PackedVector3Array()
	var order := PackedInt32Array()
	for c: int in corners:
		if not rank.has(c):
			rank[c] = verts.size()
			verts.append(pts[c])
		order.append(rank[c])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static var _lattice_texture: Texture2D


## Grille de valeurs au hasard lue par le shader du sol (son bruit ne la calcule plus à chaque pixel).
static func _lattice() -> Texture2D:
	if _lattice_texture == null:
		var r := RandomNumberGenerator.new()
		r.seed = 77
		var data := PackedByteArray()
		data.resize(256 * 256)
		for i in data.size():
			data[i] = r.randi() & 255
		_lattice_texture = ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_R8, data))
	return _lattice_texture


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
	var length: float = root.distance_to(end)
	var dir: Vector2 = (root - end).normalized()
	var dir3 := Vector3(dir.x, 0.0, dir.y)
	var side := Vector3(-dir.y, 0.0, dir.x)
	var root3 := Vector3(root.x, deck, root.y)
	var end3 := Vector3(end.x, deck, end.y)
	var plank_basis := Basis(side, Vector3.UP, -dir3)
	var count: int = int(length / 0.33)
	var planks: Array = _empty_lists(6)
	for i in count:
		var c: Vector3 = end3.lerp(root3, (float(i) + 0.5) / float(count)) + Vector3(0.0, -0.045, 0.0)
		var basis: Basis = plank_basis.rotated(Vector3.UP, _rng.randf_range(-0.025, 0.025))
		if _rng.randf() < 0.5:  # retournée : les six modèles en font douze
			basis = basis.rotated(Vector3.UP, PI)
		(planks[_rng.randi() % 6] as Array).append(Transform3D(
			basis * Basis.from_scale(Vector3((width + _rng.randf_range(-0.08, 0.08)) / PLANK_WIDTH, 1.0, 1.0)), c))
	_instance_variants(DecorModels.variants("planche", 6), planks)
	var half: float = width * 0.5
	var beams: Array = _empty_lists(2)
	var beam_count: int = ceili(length / BEAM_LENGTH)
	var beam: float = length / float(beam_count)
	for s: float in [-half + 0.15, half - 0.15]:
		for i in beam_count:
			var mid: Vector3 = end3.lerp(root3, (float(i) + 0.5) / float(beam_count)) + side * s + Vector3(0.0, -0.19, 0.0)
			(beams[i % 2] as Array).append(Transform3D(Basis(dir3, Vector3.UP, side) * Basis.from_scale(Vector3(beam / BEAM_LENGTH, 1.0, 1.0)), mid))
	_instance_variants(DecorModels.variants("poutre", 2), beams)
	var posts: Array = _empty_lists(2)
	var post_count: int = int(length / 2.2) + 1
	for i in post_count:
		var along: Vector3 = end3.lerp(root3, float(i) / float(post_count - 1) * 0.88)
		for s: float in [-half - 0.08, half + 0.08]:
			# Un poteau sur trois porte des tours de corde.
			(posts[1 if (i * 2 + int(s > 0.0)) % 3 == 0 else 0] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), along + side * s))
	_instance_variants(DecorModels.variants("poteau", 2), posts)


## Dalle du gros rocher et panneaux en bois qui signalent les spots de pêche.
func _build_spot_props() -> void:
	LowPolyShapes.make_instance(self, DecorModels.mesh("dalle"), _rock_spot)
	for t: Transform3D in _signs:
		DecorModels.place(self, "panneau", t * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.05, 0.05)), Vector3.ZERO))


func _build_stand() -> void:
	stand = MarketStand.new()
	stand.name = "Comptoir"
	add_child(stand)
	stand.global_transform = _stand_xform


# --- Décor instancié ------------------------------------------------------------

## Crée une MultiMeshInstance3D par variante de maillage ; `spread` : semé sur toute la carte, regroupé par carrés de
## 30 m pour que ce qui est hors champ ou trop loin ne coûte rien.
func _instance_variants(meshes: Array[Mesh], xforms_by_variant: Array, shadows: bool = true,
		visibility_end: float = 0.0, spread: bool = false) -> void:
	for v in meshes.size():
		var groups: Dictionary = {}
		for t: Transform3D in xforms_by_variant[v]:
			var cell: Vector2i = Vector2i(roundi(t.origin.x / DecorBatch.CELL), roundi(t.origin.z / DecorBatch.CELL)) if spread else Vector2i.ZERO
			if not groups.has(cell):
				groups[cell] = []
			(groups[cell] as Array).append(t)
		for xforms: Array in groups.values():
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
			add_child(mmi)


func _empty_lists(count: int) -> Array:
	var lists: Array = []
	for i in count:
		lists.append([])
	return lists


## Essences : 0 à 4 feuillus (dont un doré), 5 à 7 sapins, 8 à 10 bouleaux, 11 et 12 saules.
func _build_trees() -> void:
	var lists: Array = _empty_lists(13)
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
	var near: Array[Mesh] = []
	var far: Array[Mesh] = []
	for kind: Array in [["feuillu", 5], ["sapin", 3], ["bouleau", 3], ["saule", 2]]:
		near.append_array(DecorModels.variants(kind[0], kind[1]))
		far.append_array(DecorModels.variants(kind[0], kind[1], true))
	_scatter(near, far, lists, TREES_REACH, 8)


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


## Sème des éléments en deux versions, détaillée près de la caméra et allégée au loin (voir LodField).
func _scatter(near: Array[Mesh], far: Array[Mesh], lists: Array, reach: float, sectors: int = 0) -> void:
	var field := LodField.new()
	field.name = "Arbres" if reach == TREES_REACH else "Semis%d" % get_child_count()
	add_child(field)
	field.setup(near, far, lists, reach, pond_center, sectors)


func _forest(p: Vector2) -> float:
	return _noise.get_noise_2d(p.x * 0.25 - 300.0, p.y * 0.25) * 0.5 + 0.5


func _plant(lists: Array, v: int, p: Vector2, s: float, room: float, trunk: float) -> void:
	_insert(_placed, p, room)
	_insert(_obstacles, p, trunk)
	if v < 5 or v > 7:
		leafy_trees.append(ground_point(p))
	(lists[v] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.92, 1.12), s)),
		ground_point(p) + Vector3(0.0, -0.15, 0.0)))


## Souches et troncs couchés, avec mousse et champignons, à l'orée des bois.
func _build_stumps() -> void:
	var lists: Array = _empty_lists(4)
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
	_scatter(DecorModels.variants("souche", 2) + DecorModels.variants("tronc", 2),
		DecorModels.variants("souche", 2, true) + DecorModels.variants("tronc", 2, true), lists, GROUND_REACH)


## Galets semés à la limite de l'eau.
func _build_pebbles() -> void:
	var lists: Array = _empty_lists(3)
	for cluster in 130:
		var d: Vector2 = Vector2.from_angle(_rng.randf() * TAU)
		var c: Vector2 = _shore_along(d) + d * _rng.randf_range(-0.9, 0.9)
		for k in _rng.randi_range(3, 8):
			var p: Vector2 = c + Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.8, 0.8))
			(lists[_rng.randi() % 3] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(
				Vector3.ONE * _rng.randf_range(0.05, 0.17)), ground_point(p)))
	_instance_variants(DecorModels.variants("galet", 3), lists, false, 80.0, true)


func _build_rocks() -> void:
	var lists: Array = _empty_lists(6)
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
		var r: float = _rng.randf_range(0.4, 1.2) if _rng.randf() < 0.85 else _rng.randf_range(1.6, 2.5)
		if pond_sdf(p) < 3.0 or _is_blocked(p, r + 0.5):
			continue
		_insert(_placed, p, r + 0.5)
		_insert(_obstacles, p, r * 0.95)
		(lists[_rng.randi() % 6] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * r),
			ground_point(p) + Vector3(0.0, r * 0.1, 0.0)))
		made += 1
	_scatter(DecorModels.variants("rocher", 6), DecorModels.variants("rocher", 6, true), lists, GROUND_REACH)


func _build_bushes() -> void:
	var lists: Array = _empty_lists(4)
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
	_scatter(DecorModels.variants("buisson", 4), DecorModels.variants("buisson", 4, true), lists, GROUND_REACH, 4)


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
	var lists: Array = _empty_lists(4)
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
	_scatter(DecorModels.variants("roseaux", 4), DecorModels.variants("roseaux", 4, true), lists, GROUND_REACH)


func _build_lily_pads() -> void:
	# D'abord une touffe à droite de chaque place de pêche, au premier plan : tirage à part, elle y reste
	# quoi qu'on change au reste du décor.
	var near := RandomNumberGenerator.new()
	near.seed = seed_value + 404
	for spot: FishingSpot in spots:
		var ahead: Vector3 = spot.facing()
		var c3: Vector3 = spot.seat.origin + ahead * 5.2 + ahead.cross(Vector3.UP) * 4.4
		var c := Vector2(c3.x, c3.z)
		if pond_sdf(c) > -1.5:
			continue
		_insert(_placed, c, 2.0)
		for k in 4:
			var pad := Node3D.new()
			add_child(pad)
			pad.position = Vector3(c.x + near.randf_range(-1.5, 1.5), 0.0, c.y + near.randf_range(-1.5, 1.5))
			pad.rotation.y = near.randf() * TAU
			_lily_pad(pad, near.randf_range(0.34, 0.58), k == 0)
			_floaters.append(pad)
			pads.append(pad)
			_float_bases.append(0.02)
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
	LowPolyShapes.make_instance(parent, DecorModels.mesh("nenuphar_fleur" if flower else "nenuphar"),
		Transform3D(Basis.from_scale(Vector3.ONE * r), Vector3.ZERO))


## Hauteurs du sol aux points `at(i, j)`, réparties sur les cœurs du processeur, ligne par ligne.
func _sample_heights(columns: int, lines: int, at: Callable) -> PackedFloat32Array:
	var rows: Array[PackedFloat32Array] = []
	rows.resize(lines)
	var task: int = WorkerThreadPool.add_group_task(func(j: int) -> void:
		var row := PackedFloat32Array()
		row.resize(columns)
		for i in columns:
			row[i] = ground_height(at.call(i, j))
		rows[j] = row, lines, -1, true, "relief")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := PackedFloat32Array()
	for row: PackedFloat32Array in rows:
		out.append_array(row)
	return out


## Herbe : cartes de hauteur et de teinte du sol, lues par le shader de l'herbe.
func _build_grass() -> void:
	var n: int = int(MAP_SPAN / 1.5)
	var corner: Vector2 = pond_center - Vector2.ONE * MAP_SPAN * 0.5
	var step: float = MAP_SPAN / n
	var heights: PackedFloat32Array = _sample_heights(n, n, func(i: int, j: int) -> Vector2:
		return corner + Vector2(i + 0.5, j + 0.5) * step)
	var tints := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			var p: Vector2 = pond_center + (Vector2(i + 0.5, j + 0.5) / float(n) - Vector2.ONE * 0.5) * MAP_SPAN
			var col: Color = _grass_color(p, heights[j * n + i])
			var thick: float = _noise.get_noise_2d(p.x * 0.9 - 40.0, p.y * 0.9 + 25.0)
			col.a = clampf(0.72 + thick * 0.9, 0.25, 1.0)
			tints.set_pixel(i, j, col)
	# Sol nu : seuls les pixels autour de chaque cour sont relus.
	for o: Vector3 in _bare:
		var at := Vector2(o.x, o.y)
		var lo: Vector2i = Vector2i(((at - corner - Vector2.ONE * (o.z + 1.0)) / step).floor()).clampi(0, n - 1)
		var hi: Vector2i = Vector2i(((at - corner + Vector2.ONE * (o.z + 1.0)) / step).ceil()).clampi(0, n - 1)
		for j in range(lo.y, hi.y + 1):
			for i in range(lo.x, hi.x + 1):
				var px: Color = tints.get_pixel(i, j)
				px.a *= smoothstep(o.z - 0.2, o.z + 1.0, (corner + Vector2(i + 0.5, j + 0.5) * step).distance_to(at))
				tints.set_pixel(i, j, px)
	var height_image := Image.create_from_data(n, n, false, Image.FORMAT_RF, heights.to_byte_array())
	grass = GrassField.new()
	grass.name = "Herbe"
	add_child(grass)
	grass.setup(_rng, ImageTexture.create_from_image(height_image), ImageTexture.create_from_image(tints), MAP_SPAN,
		_path_texture, path_span, pond_center)


## Fleurs des champs, en nappes d'une même couleur.
func _build_flowers() -> void:
	var colors: Array[Color] = [_pal.panel, _pal.flower_yellow, _pal.flower_violet, _pal.accent.lightened(0.15)]
	var meshes: Array[Mesh] = []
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
	_instance_variants(meshes, lists, false, 80.0, true)
