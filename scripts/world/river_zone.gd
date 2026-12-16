class_name RiverZone
extends PondZone
## La Rivière (zone 2, manches 2-A et 2-B) : une rivière d'une vingtaine de mètres de large qui serpente au fond
## d'une vallée, de l'ouest (amont) vers l'est (aval). On arrive en barque au ponton des barques ; la rive sud se
## parcourt à pied par le chemin de halage, la rive nord reste de l'autre côté de l'eau.
## Trois spots : le ponton des barques, la pierre du gué et le petit ponton des saules noyés ; le comptoir est
## à quelques pas du premier.
## Le courant (`current_at`) fait dériver le bouchon et tire sur la ligne pendant le combat ; il est deux fois
## plus fort en manche boss (`RunState.current_strength`).
## Même socle que l'étang (`PondZone`) : relief, sentier, décor semé et pêche s'en servent de la même façon.

const FLOW_SPEED: float = 0.42         ## courant au milieu du lit (m/s), en manche normale
const WALK_X: float = 118.0            ## on ne marche pas plus loin le long de la vallée
const WALK_BACK: float = 70.0          ## ni plus loin de la rive
const WATER_X: float = 175.0           ## demi-longueur de la surface d'eau (la rivière se perd plus loin entre les monts)
## Position (x, le long de la vallée) des trois spots : ponton des barques, pierre du gué, saules noyés.
const SPOT_X: Array[float] = [-6.0, -50.0, 44.0]
## Folklore (RiverFolk) : lavoir couvert (rive sud), moulin (rive nord), pont rompu des noyés.
const LAVOIR_X: float = -28.0
const MILL_X: float = 64.0
const BRIDGE_X: float = 20.0

## Où la barque dépose le pêcheur : { at: Vector3, yaw }.
var arrival: Dictionary = {}
## Repères du folklore : X le long du courant, -Z vers l'eau ; origine au bord de l'eau.
var lavoir_xform: Transform3D
var mill_xform: Transform3D
## Pont rompu : bouts sur la rive sud et sur la rive nord.
var bridge_ends: Array[Vector2] = []
## Lavandières, lavoir, linceuls, moulin, pont des noyés.
var river_folk: RiverFolk


func _init() -> void:
	map_id = &"riviere"
	seed_value = 23
	pond_radii = Vector2(40.0, 40.0)   # rayon des tirages du décor semé, pas une vraie forme d'eau
	path_span = 260.0
	cast_distance = 10.0


func _ready() -> void:
	_pal = Palette.get_default()
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_value
	_noise = FastNoiseLite.new()
	_noise.seed = seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.05
	pond_center = Vector2(0.0, center_z(0.0))
	_compute_layout()
	_compute_paths()
	_build_terrain()
	_build_water()
	for pier: Array in _piers:
		_build_pier(pier[0], pier[1], float(pier[2]) * 2.0, float(pier[3]))
	_build_spot_props()
	_build_stand()
	decor = RiverDecor.new()
	decor.name = "Rivière"
	add_child(decor)
	decor.build(self)
	river_folk = RiverFolk.new()
	river_folk.name = "Lavandieres"
	add_child(river_folk)
	river_folk.build(self)
	_build_reeds()
	_build_rocks()
	_build_trees()
	_build_bushes()
	_build_stumps()
	_build_pebbles()
	_build_grass()
	_build_flowers()


func _process(delta: float) -> void:
	super._process(delta)
	water.set_flow(Vector2(FLOW_SPEED * _strength(), 0.0))


func set_daylight(sky: Color, night: float) -> void:
	water.set_sky(sky)
	decor.set_night(night)
	stand.set_night(night)


func arrival_title() -> String:
	return "La Rivière"


func set_presence(in_game: bool, fishing: bool) -> void:
	river_folk.in_game = in_game
	river_folk.fishing = fishing


func watch(camera: Camera3D, fisher: Node3D) -> void:
	river_folk.watch(camera, fisher)


# --- Lit de la rivière ----------------------------------------------------------

## Milieu du lit à l'abscisse `x` (méandres lents).
func center_z(x: float) -> float:
	return 9.0 * sin(0.03 * x + 0.4) + 4.0 * sin(0.075 * x + 1.0)


func _center_slope(x: float) -> float:
	return 0.27 * cos(0.03 * x + 0.4) + 0.3 * cos(0.075 * x + 1.0)


func _half_width(x: float) -> float:
	return 10.0 + 2.0 * sin(0.045 * x + 2.0)


## Direction du courant (vers l'aval, +x) à l'abscisse `x`.
func downstream(x: float) -> Vector2:
	return Vector2(1.0, _center_slope(x)).normalized()


## Direction de la rive : `side` 1 vers la rive sud (celle où l'on marche), -1 vers la rive nord.
func outward(x: float, side: float = 1.0) -> Vector2:
	return Vector2(-_center_slope(x), 1.0).normalized() * side


## Premier point de terre ferme en partant du milieu du lit vers la rive `side`.
func bank_point(x: float, side: float = 1.0) -> Vector2:
	var o := Vector2(x, center_z(x))
	var n: Vector2 = outward(x, side)
	var r: float = _half_width(x) * 0.75
	while r < 40.0 and ground_height(o + n * r) < 0.0:
		r += 0.05
	return o + n * r


## Point du chemin de halage (rive sud) à l'abscisse `x`.
func trail_point(x: float) -> Vector2:
	return bank_point(x) + outward(x) * (4.2 + 0.8 * sin(x * 0.11))


## Distance signée au bord de l'eau (négative dans la rivière).
func pond_sdf(p: Vector2) -> float:
	var k: float = _center_slope(p.x)
	return (absf(p.y - center_z(p.x)) - _half_width(p.x)) / sqrt(1.0 + k * k)


func ground_height(p: Vector2) -> float:
	var d: float = pond_sdf(p)
	var n: float = _noise.get_noise_2d(p.x, p.y)
	# Aux deux bouts, la vallée se referme : la rivière se perd entre les monts.
	var ends: float = smoothstep(150.0, 250.0, absf(p.x)) * (30.0 + 18.0 * _noise.get_noise_2d(p.x * 0.1 + 40.0, p.y * 0.1))
	if d < 0.0:
		return -0.35 - smoothstep(0.0, 6.0, -d) * 2.5 + n * 0.15 + ends
	var rolling: float = (_noise.get_noise_2d(p.x * 0.35 + 70.0, p.y * 0.35) * 0.5 + 0.5) * 4.0 * smoothstep(6.0, 45.0, d)
	var bumps: float = n * 0.35 * smoothstep(2.0, 10.0, d)
	var flank: float = smoothstep(20.0, 95.0, d) * 8.0
	var mountains: float = smoothstep(WALK_BACK + 20.0, 210.0, d) \
		* (36.0 + 24.0 * _noise.get_noise_2d(p.x * 0.12 + 200.0, p.y * 0.12))
	var h: float = -0.3 + smoothstep(0.0, 3.0, d) * 0.9 + rolling + bumps + flank + mountains + ends
	for f: Vector4 in _flats:
		h = lerpf(f.w, h, smoothstep(f.z, f.z + 5.0, p.distance_to(Vector2(f.x, f.y))))
	return h


## Courant de surface : fort au milieu du lit, nul sur la rive.
func current_at(p: Vector2) -> Vector2:
	var d: float = pond_sdf(p)
	if d >= 0.0:
		return Vector2.ZERO
	return downstream(p.x) * FLOW_SPEED * _strength() * smoothstep(0.0, 4.0, -d)


func _strength() -> float:
	return maxf(RunState.current_strength(), 1.0)


# --- Spots, comptoir, sentier ----------------------------------------------------

func _compute_layout() -> void:
	# Ponton des barques : la barque y dépose le pêcheur ; le comptoir est juste en amont.
	var x1: float = SPOT_X[0]
	var n1: Vector2 = outward(x1)
	var n13 := Vector3(n1.x, 0.0, n1.y)
	var side1 := Vector2(-n1.y, n1.x)
	_dock_root = bank_point(x1) + n1 * 0.9
	_dock_end = _dock_root - n1 * 6.0
	dock_direction = n1
	_piers.append([_dock_root, _dock_end, DOCK_HALF_WIDTH, deck_height])
	fisher_transform = Transform3D(Basis.looking_at(-n13, Vector3.UP), Vector3(_dock_end.x, deck_height, _dock_end.y) + n13 * 0.25)
	var bob: Vector2 = _dock_end - n1 * cast_distance
	bobber_position = Vector3(bob.x, 0.0, bob.y)
	var dock := FishingSpot.new()
	dock.display_name = "Ponton des barques"
	dock.zone = map_id
	dock.seat = fisher_transform
	dock.approach = fisher_transform.origin + n13 * 1.4
	dock.cast_min = 6.0
	dock.cast_max = 15.0
	dock.weights = {&"vandoise": 1.5, &"chevesne": 1.5, &"aspe": 2.0, &"saumon": 1.5}
	spots.append(dock)
	_signs.append(Transform3D(Basis.looking_at(n13, Vector3.UP), ground_point(_dock_root + side1 * 1.5 + n1 * 0.6)))
	var land: Vector2 = _dock_root + n1 * 0.6
	arrival = {"at": Vector3(land.x, deck_height, land.y), "yaw": atan2(-n1.x, -n1.y)}

	# Pierre du gué : grosse dalle à moitié dans l'eau, sur un banc de galets.
	var x2: float = SPOT_X[1]
	var n2: Vector2 = outward(x2)
	var n23 := Vector3(n2.x, 0.0, n2.y)
	var side2 := Vector2(-n2.y, n2.x)
	var shore: Vector2 = bank_point(x2)
	var center: Vector2 = shore - n2 * 0.7
	var top: float = 0.55
	_rock_spot = Transform3D(Basis.looking_at(-n23, Vector3.UP), Vector3(center.x, top - 0.65, center.y))
	var rock := FishingSpot.new()
	rock.display_name = "Pierre du gué"
	rock.zone = map_id
	rock.seat = Transform3D(_rock_spot.basis, Vector3(center.x, top, center.y) - n23 * 0.92)
	var rland: Vector2 = shore + n2 * 1.9
	rock.approach = Vector3(rland.x, maxf(ground_height(rland), 0.0), rland.y)
	rock.cast_min = 5.0
	rock.cast_max = 14.0
	rock.weights = {&"barbeau": 2.5, &"hotu": 2.0, &"truite_fario": 2.0, &"ombre": 2.0, &"truite_marbree": 1.5}
	spots.append(rock)
	_insert(_placed, center, 4.0)
	_insert(_obstacles, center, 1.15)
	_signs.append(Transform3D(Basis.looking_at(n23, Vector3.UP), ground_point(rland + side2 * 1.1)))
	_insert(_placed, shore + n2 * 4.5, 4.5)

	# Saules noyés : petit ponton bas entre les roseaux, là où l'eau tourne et s'enfonce.
	var x3: float = SPOT_X[2]
	var n3: Vector2 = outward(x3)
	var n33 := Vector3(n3.x, 0.0, n3.y)
	var side3 := Vector2(-n3.y, n3.x)
	var proot: Vector2 = bank_point(x3) + n3 * 0.8
	var pend: Vector2 = proot - n3 * 4.0
	var pdeck: float = 0.5
	_piers.append([proot, pend, 0.8, pdeck])
	var pier := FishingSpot.new()
	pier.display_name = "Saules noyés"
	pier.zone = map_id
	var pend3 := Vector3(pend.x, pdeck, pend.y)
	pier.seat = Transform3D(Basis.looking_at(-n33, Vector3.UP), pend3 + n33 * 0.25)
	pier.approach = pend3 + n33 * 1.4
	pier.cast_min = 5.0
	pier.cast_max = 13.0
	pier.weights = {&"anguille": 2.5, &"lotte": 2.5, &"lamproie": 2.0, &"spirlin": 1.5, &"anguille_bleme": 1.5}
	spots.append(pier)
	_signs.append(Transform3D(Basis.looking_at(n33, Vector3.UP), ground_point(proot + side3 * 1.4 + n3 * 0.6)))
	_insert(_placed, pend, 2.5)
	for k: float in [-1.0, 1.0]:
		for off: float in [2.6, 3.4, 4.3, 5.2, 6.4]:
			var x: float = x3 + k * off
			_reed_spots.append(bank_point(x) - outward(x) * _rng.randf_range(0.1, 1.2))

	# Comptoir : sur la rive, en amont du ponton des barques, tourné vers le chemin de halage.
	var t1: Vector2 = downstream(x1)
	var spos: Vector2 = _dock_root + n1 * 7.2 - t1 * 6.0
	var look_at: Vector2 = trail_point(x1 - 4.0)
	var face: Vector3 = Vector3(look_at.x - spos.x, 0.0, look_at.y - spos.y).normalized()
	var level: float = clampf(ground_height(spos), 0.5, 2.5)
	_flats.append(Vector4(spos.x, spos.y, 3.2, level))
	_stand_xform = Transform3D(Basis.looking_at(face, Vector3.UP), Vector3(spos.x, level, spos.y))
	_insert(_placed, spos, 5.0)
	for local: Vector3 in [Vector3(-0.85, 0.0, 0.45), Vector3(0.0, 0.0, 0.45), Vector3(0.85, 0.0, 0.45),
			Vector3(-0.6, 0.0, 1.2), Vector3(0.6, 0.0, 1.2), Vector3(-1.1, 0.0, 1.7), Vector3(0.0, 0.0, 1.75),
			Vector3(1.1, 0.0, 1.7)]:
		var w: Vector3 = _stand_xform * local
		_insert(_obstacles, Vector2(w.x, w.z), 0.75)
	for local: Vector3 in [Vector3(-1.75, 0.0, -0.5), Vector3(1.75, 0.0, -0.45)]:
		var w2: Vector3 = _stand_xform * local
		_insert(_obstacles, Vector2(w2.x, w2.z), 0.45)
	_bare.append(Vector3(spos.x, spos.y, 2.6))
	for t: Transform3D in _signs:
		_insert(_obstacles, Vector2(t.origin.x, t.origin.z), 0.25)
		_insert(_placed, Vector2(t.origin.x, t.origin.z), 0.6)
	for k: float in [-1.0, 1.0]:
		_insert(_placed, _dock_root + side1 * k * (DOCK_HALF_WIDTH + 0.4), 1.0)
	_compute_folk_sites()


## Terrains aplanis et repères du lavoir, du moulin et du pont rompu (le décor est posé par RiverFolk).
func _compute_folk_sites() -> void:
	var t: Vector2 = downstream(LAVOIR_X)
	var n: Vector2 = outward(LAVOIR_X)
	var bank: Vector2 = bank_point(LAVOIR_X)
	var floor_at: Vector2 = bank + n * 2.6
	_flats.append(Vector4(floor_at.x, floor_at.y, 2.0, 0.32))
	_insert(_placed, floor_at, 5.0)
	# Le terrain aplani déborde un peu sur l'eau : le lavoir se pose sur la nouvelle berge.
	bank = _water_edge(bank, n)
	lavoir_xform = Transform3D(Basis(Vector3(t.x, 0.0, t.y), Vector3.UP, Vector3(n.x, 0.0, n.y)), Vector3(bank.x, 0.0, bank.y))
	# Moulin : sur la rive nord, sa roue au bord de l'eau.
	var nm: Vector2 = outward(MILL_X, -1.0)
	var bm: Vector2 = bank_point(MILL_X, -1.0)
	var heart: Vector2 = bm + nm * 6.4
	var level: float = clampf(ground_height(heart), 0.8, 2.0)
	_flats.append(Vector4(heart.x, heart.y, 3.2, level))
	bm = _water_edge(bm, nm)
	var z3 := Vector3(nm.x, 0.0, nm.y)
	mill_xform = Transform3D(Basis(Vector3.UP.cross(z3), Vector3.UP, z3), Vector3(bm.x, level, bm.y))
	_insert(_placed, heart, 7.0)
	_insert(_placed, bm, 3.5)
	# Pont rompu : une culée sur chaque rive, aplanie.
	bridge_ends = [bank_point(BRIDGE_X), bank_point(BRIDGE_X, -1.0)]
	var u: Vector2 = (bridge_ends[1] - bridge_ends[0]).normalized()
	for k in 2:
		var away: Vector2 = -u if k == 0 else u
		var foot: Vector2 = bridge_ends[k] + away * 1.2
		_flats.append(Vector4(foot.x, foot.y, 2.4, clampf(ground_height(foot), 0.4, 1.2)))
		_insert(_placed, foot, 4.0)


## Avance depuis `from` vers l'eau (à l'opposé de `n`) jusqu'au bord, une fois les terrains aplanis.
func _water_edge(from: Vector2, n: Vector2) -> Vector2:
	var p: Vector2 = from
	for k in 60:
		if ground_height(p - n * 0.2) < 0.0:
			break
		p -= n * 0.2
	return p


func _build_stand() -> void:
	stand = MarketStand.new()
	stand.name = "Comptoir"
	stand.display_name = "Comptoir de la Rivière"
	add_child(stand)
	stand.global_transform = _stand_xform


## Chemin de halage le long de la rive sud, et allées vers les spots et le comptoir.
func _compute_paths() -> void:
	var n: int = 400
	_path_image = Image.create_empty(n, n, false, Image.FORMAT_RF)
	_path_image.fill(Color(3.0, 0.0, 0.0))
	var prev := Vector2.INF
	var x: float = -WALK_X - 8.0
	while x <= WALK_X + 8.0:
		var p: Vector2 = trail_point(x)
		if prev != Vector2.INF:
			_stamp_path(prev, p)
		prev = p
		x += 4.0
	_stamp_path(_dock_root, trail_point(SPOT_X[0]))
	_stamp_path(Vector2(spots[1].approach.x, spots[1].approach.z), trail_point(SPOT_X[1]))
	_stamp_path(_piers[1][0], trail_point(SPOT_X[2]))
	var front: Vector3 = _stand_xform * Vector3(0.0, 0.0, -1.5)
	_stamp_path(trail_point(SPOT_X[0] - 4.0), Vector2(front.x, front.z))
	_path_texture = ImageTexture.create_from_image(_path_image)


func _sand_radii() -> Vector2:
	return Vector2(1000.0, 1000.0)  # du sable tout le long des deux rives


func plan_outline() -> Dictionary:
	var south := PackedVector2Array()
	var north := PackedVector2Array()
	var path := PackedVector2Array()
	for i in 41:
		var x: float = lerpf(-WALK_X, WALK_X, i / 40.0)
		south.append(bank_point(x))
		north.append(bank_point(x, -1.0))
		path.append(trail_point(x))
	north.reverse()
	south.append_array(north)
	return {"water": south, "path": path}


func walk_point(angle: float) -> Vector2:
	return trail_point(wrapf(angle, -PI, PI) / PI * WALK_X)


## En run comme après : les spots et le comptoir (pas de village à la Rivière).
func places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spot: FishingSpot in spots:
		out.append(_place(spot.display_name, &"rod", spot.approach, spot.seat.origin + spot.facing() * 4.0))
	out.append(_place(stand.display_name, &"bag", stand.approach, stand.global_position))
	return out


func can_stand(p: Vector2) -> bool:
	if is_on_dock(p):
		return true
	if absf(p.x) > WALK_X or p.y < center_z(p.x) or pond_sdf(p) > WALK_BACK or ground_height(p) < -0.06:
		return false
	return not _hits(_obstacles, p, 0.0)


## Derrière chaque spot (côté caméra de pêche) : rien de haut ne doit y masquer l'eau.
func _is_foreground(p: Vector2) -> bool:
	for spot: FishingSpot in spots:
		var seat := Vector2(spot.seat.origin.x, spot.seat.origin.z)
		var f := Vector2(spot.facing().x, spot.facing().z)
		var rel: Vector2 = p - seat
		var along: float = rel.dot(f)
		if along > -16.0 and along < 2.0 and absf(rel.dot(Vector2(-f.y, f.x))) < 11.0:
			return true
	return false


## Tirage du décor : le long de la vallée plutôt qu'en rond.
func _random_point(radius: float) -> Vector2:
	var x: float = _rng.randf_range(-1.0, 1.0) * minf(radius * 1.4, 280.0)
	return Vector2(x, center_z(x) + _rng.randf_range(-1.0, 1.0) * radius)


# --- Décor propre à la rivière --------------------------------------------------

func _build_water() -> void:
	var lo: float = INF
	var hi: float = -INF
	var x: float = -WATER_X
	while x <= WATER_X:
		lo = minf(lo, center_z(x) - _half_width(x) - 4.0)
		hi = maxf(hi, center_z(x) + _half_width(x) + 4.0)
		x += 2.5
	water = WaterSurface.new()
	water.name = "Eau"
	water.size = Vector2(WATER_X * 2.0, hi - lo)
	water.subdivisions = Vector2i(int(water.size.x / 1.25), int(water.size.y / 1.0))
	water.position = Vector3(0.0, 0.0, (lo + hi) * 0.5)
	add_child(water)


## Saules penchés sur l'eau : deux autour des saules noyés, d'autres sur la rive nord.
func _shore_willows(lists: Array) -> int:
	var willows: int = 0
	for k: float in [-1.0, 1.0]:
		var x: float = SPOT_X[2] + k * 8.5
		_plant(lists, 11 + willows % 2, bank_point(x) + outward(x) * 1.6, 1.0, 3.5, 0.75)
		willows += 1
	for x: float in [-88.0, -31.0, 12.0, 70.0, 101.0]:
		var p: Vector2 = bank_point(x, -1.0) + outward(x, -1.0) * _rng.randf_range(2.0, 4.0)
		_plant(lists, 11 + willows % 2, p, _rng.randf_range(0.9, 1.15), 4.0, 0.75)
		willows += 1
	return willows


## Galets : un banc au gué, et des grappes le long des deux rives.
func _build_pebbles() -> void:
	var meshes: Array[ArrayMesh] = []
	for v in 3:
		var b := LowPolyMesh.new()
		var col: Color = [_pal.rock.lightened(0.3), _pal.rock.lerp(_pal.sand, 0.6), _pal.rock.lightened(0.1)][v]
		LowPolyShapes.blob(b, Vector3.ZERO, Vector3(1.0, 0.5, 0.75), 0, col, _rng, 0.12, 0.05)
		meshes.append(b.commit(LowPolyShapes.MATTE))
	var lists: Array = _empty_lists(3)
	for cluster in 170:
		var gue: bool = cluster < 30
		var x: float = SPOT_X[1] + _rng.randf_range(-9.0, 9.0) if gue else _rng.randf_range(-WALK_X, WALK_X)
		var side: float = 1.0 if gue or _rng.randf() < 0.6 else -1.0
		var c: Vector2 = bank_point(x, side) - outward(x, side) * _rng.randf_range(-0.9, 1.6 if gue else 0.9)
		for k in (_rng.randi_range(4, 9) if gue else _rng.randi_range(3, 7)):
			var p: Vector2 = c + Vector2(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.9, 0.9))
			(lists[_rng.randi() % 3] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(
				Vector3.ONE * _rng.randf_range(0.05, 0.2 if gue else 0.17)), ground_point(p)))
	_instance_variants(meshes, lists, false)
