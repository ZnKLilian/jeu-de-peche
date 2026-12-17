class_name FolkDecor
extends Node3D
## Folklore de l'étang (zone 1) : les gens d'ici apaisent la chose du ciel.
## Décor : effigies de paille au visage cousu et à l'œil peint, totems d'arêtes coiffés de cornes, autels
## d'offrandes (poissons morts, bougies), cercle de pierres peintes, séchoirs où pendent poupées de brindilles
## et squelettes de poissons, poupées pendues aux arbres, empreintes qui entrent dans l'eau, bougies qui
## dérivent sur l'étang, brume au ras de l'eau.
## Présences discrètes : une silhouette encapuchonnée guette au loin et n'est plus là quand on regarde à
## nouveau ; les têtes des effigies se sont tournées vers le pêcheur ; chuchotements, fredonnement lointain,
## corbeaux, glas, carillons d'os et cordes qui grincent. Tout est plus fort en run (`unease`), sans rien
## changer aux règles du jeu.

const MIST_SHADER: Shader = preload("res://shaders/mist.gdshader")

## Où poser chaque élément : [angle depuis le ponton (rad), recul depuis le sentier (m)].
## La première effigie, près du sentier du village, est le « Guetteur » : la seule qui se retourne hors run.
## Les autres sont loin les unes des autres : trois au bord du sentier, celles du hameau, de la ferme et du
## cimetière (HamletDecor), puis `FIELD_EFFIGIES` éparpillées dans les champs et les bois de toute la carte.
const EFFIGIES: Array = [[0.42, 2.2], [-1.3, 3.0], [2.4, 3.0]]
const FIELD_EFFIGIES: int = 10
## Écart minimal entre deux effigies (m).
const EFFIGY_SPACING: float = 16.0
## Effigie debout dans l'eau, sur la rive d'en face (angle) : on la voit depuis le ponton en pêchant.
const DROWNED_EFFIGY: float = PI + 0.62
const TOTEMS: Array = [[PI + 0.95, 3.0], [1.0, 5.0], [-0.62, 4.0], [PI - 0.95, 2.8]]
const ALTARS: Array = [[PI - 0.12, 2.6], [-2.2, 2.2], [0.15, 1.6]]
const RACKS: Array = [[PI + 1.3, 2.6], [1.62, 3.0]]
const STONE_CIRCLE: Array = [2.25, 10.0]
const FOOTPRINTS: float = -0.88
const BOATS: int = 6
const MISTS: int = 10
const TREE_DOLLS: int = 7

enum Fig { GONE, PLACED, FADING_IN, FADING_OUT }

## Vrai hors du menu (balade, pêche) : les présences ne se montrent qu'en jeu.
var in_game: bool = false
## Vrai pendant la vue de pêche : la silhouette peut alors apparaître lentement, dans le champ, sur l'autre rive.
var fishing: bool = false
## Malaise, de 0 à 1 : fréquence des présences et des bruits (menu 0, village 0,35, run 0,65, boss 0,9).
var unease: float = 0.0
## Nombre d'éléments posés, par sorte (vérifié par les tests).
var counts: Dictionary = {}

var _zone: PondZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _live := RandomNumberGenerator.new()
var _camera: Camera3D
var _fisher: Node3D
var _time: float = 0.0
var _heads: Array[Node3D] = []
var _swingers: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _candle_lights: Array[OmniLight3D] = []
var _boats: Array[Node3D] = []
var _boat_paths: Array[Vector4] = []       # centre x, centre z, rayon, vitesse angulaire
var _mists: Array[MeshInstance3D] = []
var _chimes: Array[AudioStreamPlayer3D] = []
var _creaks: Array[AudioStreamPlayer3D] = []
var _voice: AudioStreamPlayer3D
var _far_voice: AudioStreamPlayer3D
var _crow: AudioStreamPlayer3D
var _bell: AudioStreamPlayer3D
var _effigy_points: Array[Vector2] = []
var _waits: Dictionary = {}
var _watch_points: Array[Vector3] = []     # là où la silhouette peut se tenir
var _figure: Node3D
var _figure_mat: StandardMaterial3D
var _fig_state: int = Fig.GONE
var _fig_alpha: float = 0.0
var _fig_seen: float = 0.0
var _fig_life: float = 0.0
var _fig_fade: float = 1.0
var _flame_mat: StandardMaterial3D
var _flame_mesh: ArrayMesh
var _still: float = 0.0
var _last_fisher := Vector3.INF


# --- Construction ----------------------------------------------------------------------

## Pose le décor fixe ; appelé par PondZone avant le décor aléatoire (rochers, arbres), qui l'évite.
func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 6113
	_live.randomize()
	counts = {"effigies": 0, "totems": 0, "autels": 0, "sechoirs": 0, "pierres": 0, "barques": 0, "brume": 0,
		"poupees": 0, "empreintes": 0}
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.albedo_color = _pal.folk_flame
	var fb := LowPolyMesh.new()
	LowPolyShapes.lathe(fb, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.013, 0.014), Vector2(0.015, 0.03),
		Vector2(0.009, 0.052), Vector2(0.0, 0.075)]), 6, PackedColorArray([Color.WHITE]), Transform3D.IDENTITY)
	_flame_mesh = fb.commit(_flame_mat)

	for e: Array in EFFIGIES:
		var p: Vector2 = _find(e[0], e[1], 0.7, true)
		if p.is_finite():
			_claim(p, 1.0, 0.35)
			_add_effigy(_zone.ground_point(p), _face_pond(p))
	if _zone.hamlet != null:
		for spot: Vector4 in _zone.hamlet.effigy_spots:
			_add_effigy(Vector3(spot.x, spot.y, spot.z), spot.w)
	_scatter_effigies()
	var w: Vector2 = _shallows(DROWNED_EFFIGY)
	if w.is_finite():
		_claim(w, 1.0, 0.0)
		_effigy(Vector3(w.x, _zone.ground_height(w), w.y), _face_pond(w) + PI, true)
		counts["effigies"] += 1
	for t: Array in TOTEMS:
		var p: Vector2 = _find(t[0], t[1], 0.9, true)
		if p.is_finite():
			_claim(p, 1.3, 0.35)
			_totem(_zone.ground_point(p), _face_pond(p) + _rng.randf_range(-0.4, 0.4))
			counts["totems"] += 1
	for a: Array in ALTARS:
		var p: Vector2 = _find(a[0], a[1], 1.7, false)
		if p.is_finite():
			_claim(p, 2.0, 0.8)
			_altar(_zone.ground_point(p), _face_pond(p))
			counts["autels"] += 1
	for r: Array in RACKS:
		var p: Vector2 = _find(r[0], r[1], 1.5, true)
		if p.is_finite():
			_claim(p, 1.6, 0.0)
			for s: float in [-1.0, 1.0]:  # seuls les poteaux arrêtent le passage
				var yaw: float = _face_pond(p) + PI * 0.5
				_zone.block(p + Vector2(s * 1.1, 0.0).rotated(-yaw), 0.2)
			_rack(_zone.ground_point(p), _face_pond(p) + PI * 0.5)
			counts["sechoirs"] += 1
	_stone_circle()
	_footprints(FOOTPRINTS)
	_build_boats()
	_build_mist()
	_build_watch_points()
	_build_figure()
	_voice = _player3d(self, Vector3.ZERO, 3.0)
	_far_voice = _player3d(self, Vector3.ZERO, 14.0)
	_crow = _player3d(self, Vector3.ZERO, 10.0)
	_bell = _player3d(self, Vector3.ZERO, 22.0)
	_bell.max_distance = 160.0
	for key: String in ["figure", "whisper", "hum", "crow", "bell", "snap"]:
		_waits[key] = _live.randf_range(8.0, 30.0)


func _add_effigy(at: Vector3, yaw: float) -> void:
	_effigy(at, yaw, counts["effigies"] % 2 == 1)
	_effigy_points.append(Vector2(at.x, at.z))
	counts["effigies"] += 1


## Effigies loin du sentier, dans les champs et les bois : jamais à moins de `EFFIGY_SPACING` d'une autre.
func _scatter_effigies() -> void:
	var made: int = 0
	for _attempt in 800:
		if made >= FIELD_EFFIGIES:
			break
		var a: float = _rng.randf() * TAU
		var p: Vector2 = _zone.pond_center + Vector2(cos(a), sin(a)) * (_zone.pond_radii.x + 8.0 + sqrt(_rng.randf()) * 105.0)
		var d: float = _zone.pond_sdf(p)
		if d < 9.0 or d > 115.0 or not _fits(p, 0.8, true):
			continue
		var lonely: bool = true
		for q: Vector2 in _effigy_points:
			if q.distance_to(p) < EFFIGY_SPACING:
				lonely = false
				break
		if not lonely:
			continue
		_claim(p, 1.0, 0.35)
		# Tournées vers l'étang, ou vers rien de particulier.
		var yaw: float = _face_pond(p) if _rng.randf() < 0.6 else _rng.randf() * TAU
		_add_effigy(_zone.ground_point(p), yaw)
		made += 1


## Où un corbeau peut croasser : un perchoir du hameau ou un arbre, pas trop loin du pêcheur.
func _crow_perch() -> Vector3:
	var fp: Vector3 = _fisher.global_position
	for _attempt in 6:
		var spot := Vector3.INF
		if _zone.hamlet != null and not _zone.hamlet.perches.is_empty() and _live.randf() < 0.7:
			spot = _zone.hamlet.perches[_live.randi() % _zone.hamlet.perches.size()]
		elif not _zone.leafy_trees.is_empty():
			spot = _zone.leafy_trees[_live.randi() % _zone.leafy_trees.size()] + Vector3(0.0, 4.0, 0.0)
		if spot.is_finite() and spot.distance_to(fp) < 60.0:
			return spot
	return Vector3.INF


## Poupées de brindilles et squelettes de poissons pendus aux branches ; appelé une fois les arbres plantés.
func hang_in_trees() -> void:
	var trees: Array[Vector3] = []
	for t: Vector3 in _zone.leafy_trees:
		var q := Vector2(t.x, t.z)
		var d: float = q.distance_to(_zone.pond_center)
		if d > 28.0 and d < 62.0 and not _zone.is_foreground(q):
			trees.append(t)
	for i in range(trees.size() - 1, 0, -1):  # mélange reproductible
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector3 = trees[i]
		trees[i] = trees[j]
		trees[j] = tmp
	for k in mini(TREE_DOLLS, trees.size()):
		var t: Vector3 = trees[k]
		var to_pond := Vector2(_zone.pond_center.x - t.x, _zone.pond_center.y - t.z).normalized()
		var hook := Vector3(t.x + to_pond.x * 1.0, t.y + 3.1, t.z + to_pond.y * 1.0)
		var node: Node3D = _hang_doll(0.9) if k % 3 != 2 else _hang_fish(0.9)
		node.position = hook
		node.rotation.y = _rng.randf() * TAU
		add_child(node)
		_swingers.append(node)
		counts["poupees"] += 1


## Caméra et pêcheur suivis par les présences (scène principale).
func watch(camera: Camera3D, fisher: Node3D) -> void:
	_camera = camera
	_fisher = fisher
	if _zone.hamlet != null:
		_zone.hamlet.fisher = fisher


# --- Placement ---------------------------------------------------------------------------

func _dir(angle: float) -> Vector2:
	return _zone.dock_direction.normalized().rotated(angle)


## Point libre près de l'angle et du recul voulus (on cherche un peu autour), ou Vector2.INF.
func _find(angle: float, back: float, radius: float, tall: bool) -> Vector2:
	for k in 16:
		var a: float = angle + 0.06 * ceilf(k / 2.0) * (1.0 if k % 2 == 0 else -1.0)
		var b: float = back + 0.6 * floorf(k / 4.0)
		var p: Vector2 = _zone.walk_point(a) + _dir(a) * b
		if _fits(p, radius, tall):
			return p
	return Vector2.INF


## Sur la terre ferme, libre, hors du sentier ; un élément haut ne se met jamais devant la caméra de pêche.
func _fits(p: Vector2, radius: float, tall: bool) -> bool:
	return _zone.ground_height(p) > 0.12 and _zone.is_free(p, radius) \
		and _zone.path_distance(p) > minf(1.0 + radius, 2.9) and not (tall and _zone.is_foreground(p))


## Point de l'eau peu profonde, face à la rive : là où le fond est entre -0,35 et -0,6 m.
func _shallows(angle: float) -> Vector2:
	var d: Vector2 = _dir(angle)
	var shore: Vector2 = _zone.shore_along(d)
	for k in 30:
		var p: Vector2 = shore - d * (0.4 + 0.25 * k)
		var h: float = _zone.ground_height(p)
		if h < -0.35:
			return p if h > -0.8 and _zone.is_free(p, 1.0) else Vector2.INF
	return Vector2.INF


func _claim(p: Vector2, radius: float, solid: float) -> void:
	_zone.reserve(p, radius)
	if solid > 0.0:
		_zone.block(p, solid)
	_zone.clear_grass(p, radius * 0.8)


## Cap qui tourne le devant (-Z) vers le centre de l'étang.
func _face_pond(p: Vector2) -> float:
	var to: Vector2 = _zone.pond_center - p
	return atan2(-to.x, -to.y)


func _root(at: Vector3, yaw: float) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	return root


func _player3d(parent: Node, at: Vector3, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"Ambiance"
	p.unit_size = unit
	p.max_distance = 90.0
	p.position = at
	parent.add_child(p)
	return p


# --- Pièces ------------------------------------------------------------------------------

## Œil peint en amande, pupille fendue, comme ceux du ciel. Dessiné dans le plan XY de `xform`, tourné vers -Z.
func _painted_eye(b: LowPolyMesh, xform: Transform3D, size: float) -> void:
	var out: Vector3 = xform.basis * Vector3(0.0, 0.0, -1.0)
	var s: float = size
	b.quad(xform * Vector3(-s, 0.0, 0.0), xform * Vector3(0.0, 0.42 * s, 0.0), xform * Vector3(s, 0.0, 0.0),
		xform * Vector3(0.0, -0.42 * s, 0.0), _pal.folk_paint, out)
	b.quad(xform * Vector3(-0.13 * s, 0.0, -0.004), xform * Vector3(0.0, 0.38 * s, -0.004),
		xform * Vector3(0.13 * s, 0.0, -0.004), xform * Vector3(0.0, -0.38 * s, -0.004), _pal.folk_robe, out)


## Point de couture sombre (petit bâtonnet incliné de `angle` dans le plan du visage).
func _stitch(b: LowPolyMesh, at: Vector3, length: float, angle: float) -> void:
	LowPolyShapes.beveled_box(b, Transform3D(Basis(Vector3.BACK, angle), at), Vector3(length, 0.014, 0.012), 0.004,
		_pal.folk_robe)


## Cornes de brindilles ou d'os, de `base` vers le haut ; `spread` écarte les pointes.
func _horns(b: LowPolyMesh, base: Vector3, spread: float, height: float, r: float, color: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = [base + Vector3(s * 0.06 * spread, 0.0, 0.0),
			base + Vector3(s * 0.3 * spread, 0.25 * height, 0.02),
			base + Vector3(s * 0.45 * spread, 0.62 * height, 0.05),
			base + Vector3(s * 0.36 * spread, height, 0.1)]
		for i in 3:
			LowPolyShapes.limb(b, pts[i], pts[i + 1], r * (1.0 - 0.28 * i), r * (0.72 - 0.28 * i), 5, color, _rng)


func _flame(parent: Node3D, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _flame_mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_flames.append(mi)


## Bougie de cire (coulures comprises) posée en `base` ; la flamme s'ajoute à `parent`.
func _candle(b: LowPolyMesh, parent: Node3D, base: Vector3, h: float) -> void:
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.03, 0.0), Vector2(0.028, h), Vector2(0.014, h + 0.008),
		Vector2(0.0, h + 0.01)]), 6, PackedColorArray([_pal.folk_wax]), Transform3D(Basis.IDENTITY, base), _rng, 0.05)
	LowPolyShapes.blob(b, base + Vector3(0.026, h * 0.6, 0.0), Vector3(0.012, 0.03, 0.012), 0, _pal.folk_wax, _rng)
	_flame(parent, base + Vector3(0.0, h + 0.012, 0.0))


func _light(parent: Node3D, at: Vector3, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = _pal.folk_flame
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.light_specular = 0.0
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.set_meta(&"energy", energy)
	parent.add_child(lamp)
	_candle_lights.append(lamp)
	LightHalo.attach(lamp, clampf(reach * 0.13, 0.25, 0.7), 0.4)


func _dead_fish(b: LowPolyMesh, at: Vector3, yaw: float, length: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	LowPolyShapes.blob(b, at, Vector3(length * 0.5, 0.045, 0.055), 0, _pal.folk_dead_fish, _rng, 0.08, 0.04, basis)
	var tail: Vector3 = at + basis * Vector3(length * 0.5, 0.0, 0.0)
	b.double_tri(tail, tail + basis * Vector3(0.09, 0.0, 0.06), tail + basis * Vector3(0.09, 0.0, -0.06),
		_pal.folk_dead_fish.darkened(0.2), Vector3.UP, 0.004)
	# Œil blanc et vitreux, tourné vers le ciel.
	LowPolyShapes.blob(b, at + basis * Vector3(-length * 0.36, 0.035, 0.0), Vector3(0.014, 0.012, 0.014), 0,
		_pal.folk_bone)


# --- Effigies ----------------------------------------------------------------------------

## Épouvantail de paille et de sac, bras en croix, visage cousu, un œil peint ; la tête peut se tourner.
func _effigy(at: Vector3, yaw: float, horns: bool) -> void:
	var root := _root(at, yaw)
	var b := LowPolyMesh.new()
	var wood: Color = _pal.folk_wood
	LowPolyShapes.limb(b, Vector3(0.0, -0.35, 0.0), Vector3(0.0, 2.4, 0.0), 0.05, 0.04, 5, wood, _rng)
	LowPolyShapes.limb(b, Vector3(-0.85, 1.72, 0.0), Vector3(0.85, 1.76, 0.0), 0.035, 0.03, 5, wood, _rng)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.31, 0.72), Vector2(0.25, 1.1), Vector2(0.2, 1.45),
		Vector2(0.27, 1.7), Vector2(0.1, 1.86), Vector2(0.0, 1.88)]), 7, PackedColorArray([_pal.folk_sack]),
		Transform3D.IDENTITY, _rng, 0.05)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.235, 1.07), Vector2(0.255, 1.09), Vector2(0.255, 1.15),
		Vector2(0.235, 1.17)]), 7, PackedColorArray([_pal.folk_rope]), Transform3D.IDENTITY)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(s * 0.15, 1.74, 0.0), Vector3(s * 0.8, 1.74, 0.0), 0.075, 0.06, 6, _pal.folk_straw, _rng)
		LowPolyShapes.limb(b, Vector3(s * 0.12, 1.74, 0.0), Vector3(s * 0.46, 1.74, 0.0), 0.1, 0.09, 6, _pal.folk_sack, _rng)
		# Mains de paille : des brins qui pendent.
		for k in 5:
			var tip := Vector3(s * _rng.randf_range(0.85, 1.0), 1.74 - _rng.randf_range(0.2, 0.42), _rng.randf_range(-0.08, 0.08))
			LowPolyShapes.limb(b, Vector3(s * 0.8, 1.73, 0.0), tip, 0.012, 0.006, 3, _pal.folk_straw, _rng)
	for k in 12:
		var a: float = TAU * k / 12.0 + _rng.randf_range(-0.2, 0.2)
		LowPolyShapes.limb(b, Vector3(cos(a) * 0.28, 0.78, sin(a) * 0.28),
			Vector3(cos(a) * 0.34, _rng.randf_range(0.3, 0.5), sin(a) * 0.34), 0.014, 0.006, 3, _pal.folk_straw, _rng)
	LowPolyShapes.make_instance(root, b.commit(LowPolyShapes.MATTE))

	var head := Node3D.new()
	head.position = Vector3(0.0, 1.86, 0.0)
	root.add_child(head)
	var h := LowPolyMesh.new()
	LowPolyShapes.blob(h, Vector3(0.0, 0.2, 0.0), Vector3(0.19, 0.24, 0.18), 1, _pal.folk_sack, _rng, 0.05)
	LowPolyShapes.lathe(h, PackedVector2Array([Vector2(0.1, -0.02), Vector2(0.125, 0.0), Vector2(0.125, 0.05),
		Vector2(0.1, 0.07)]), 7, PackedColorArray([_pal.folk_rope]), Transform3D.IDENTITY)
	LowPolyShapes.limb(h, Vector3(0.0, 0.42, 0.0), Vector3(0.03, 0.56, 0.02), 0.05, 0.02, 5, _pal.folk_sack, _rng)
	var front: float = -0.195
	_stitch(h, Vector3(-0.075, 0.25, front), 0.08, 0.75)
	_stitch(h, Vector3(-0.075, 0.25, front), 0.08, -0.75)
	_painted_eye(h, Transform3D(Basis.IDENTITY, Vector3(0.07, 0.25, front - 0.004)), 0.085)
	LowPolyShapes.beveled_box(h, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, front + 0.01)), Vector3(0.16, 0.01, 0.012),
		0.003, _pal.folk_robe)
	for k in 6:
		_stitch(h, Vector3(-0.065 + 0.026 * k, 0.1, front), 0.04, PI * 0.5)
	if horns:
		_horns(h, Vector3(0.0, 0.36, 0.0), 0.7, 0.55, 0.022, _pal.folk_bone)
	LowPolyShapes.make_instance(head, h.commit(LowPolyShapes.MATTE))
	_heads.append(head)
	_creaks.append(_player3d(root, Vector3(0.0, 1.8, 0.0), 3.0))


# --- Totems ------------------------------------------------------------------------------

## Mât de bois gris, œil peint sur une planche, cornes d'os ; poissons, osselets et rubans y pendent.
func _totem(at: Vector3, yaw: float) -> void:
	var root := _root(at, yaw)
	root.rotation.z = _rng.randf_range(-0.05, 0.05)
	var b := LowPolyMesh.new()
	var wood: Color = _pal.folk_wood
	LowPolyShapes.limb(b, Vector3(0.0, -0.4, 0.0), Vector3(0.0, 3.2, 0.0), 0.09, 0.06, 6, wood, _rng)
	LowPolyShapes.limb(b, Vector3(-0.75, 2.35, 0.0), Vector3(0.75, 2.38, 0.0), 0.04, 0.035, 5, wood, _rng)
	LowPolyShapes.limb(b, Vector3(-0.5, 1.6, 0.0), Vector3(0.5, 1.58, 0.0), 0.035, 0.03, 5, wood, _rng)
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.78, -0.08)), Vector3(0.48, 0.34, 0.04), 0.01,
		wood.lerp(_pal.folk_bone, 0.25), _rng)
	_painted_eye(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.78, -0.104)), 0.18)
	for y: float in [1.15, 2.05, 3.0]:
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.085, y), Vector2(0.1, y + 0.02), Vector2(0.1, y + 0.08),
			Vector2(0.085, y + 0.1)]), 6, PackedColorArray([_pal.folk_rope]), Transform3D.IDENTITY)
	_horns(b, Vector3(0.0, 3.12, 0.0), 1.4, 0.95, 0.055, _pal.folk_bone)
	LowPolyShapes.make_instance(root, b.commit(LowPolyShapes.MATTE))
	var hangs: Array = [[Vector3(-0.7, 2.33, 0.0), 0], [Vector3(0.7, 2.36, 0.0), 1], [Vector3(-0.45, 1.56, 0.0), 2],
		[Vector3(0.45, 1.56, 0.0), 3], [Vector3(0.18, 2.34, 0.0), 2]]
	for item: Array in hangs:
		var node: Node3D
		match int(item[1]):
			0:
				node = _hang_fish(0.25)
			1:
				node = _hang_chime()
			2:
				node = _hang_ribbon()
			_:
				node = _hang_doll(0.2)
		node.position = item[0]
		root.add_child(node)
		_swingers.append(node)
	_chimes.append(_player3d(root, Vector3(0.7, 2.1, 0.0), 4.0))


# --- Choses qui pendent (origine au crochet, elles se balancent autour) ------------------

func _hang_node(b: LowPolyMesh) -> Node3D:
	var node := Node3D.new()
	LowPolyShapes.make_instance(node, b.commit(LowPolyShapes.MATTE))
	node.set_meta(&"phase", _rng.randf() * TAU)
	node.set_meta(&"amp", _rng.randf_range(0.05, 0.11))
	return node


## Squelette de poisson pendu par la queue : arête, côtes, crâne et orbite vide.
func _hang_fish(cord: float) -> Node3D:
	var b := LowPolyMesh.new()
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, -cord, 0.0), 0.006, 0.006, 3, _pal.folk_rope)
	var top: float = -cord
	var length: float = _rng.randf_range(0.45, 0.65)
	b.double_tri(Vector3(0.0, top, 0.0), Vector3(-0.07, top + 0.06, 0.0), Vector3(0.07, top + 0.06, 0.0), _pal.folk_bone,
		Vector3.BACK, 0.003)
	LowPolyShapes.limb(b, Vector3(0.0, top, 0.0), Vector3(0.0, top - length, 0.0), 0.012, 0.014, 4, _pal.folk_bone)
	for k in 7:
		var y: float = top - length * (0.25 + 0.09 * k)
		var reach: float = 0.05 + 0.04 * sin(PI * (k + 1) / 8.0)
		for s: float in [-1.0, 1.0]:
			LowPolyShapes.limb(b, Vector3(0.0, y, 0.0), Vector3(s * reach, y - 0.04, 0.012), 0.005, 0.003, 3, _pal.folk_bone)
	var skull := Vector3(0.0, top - length - 0.06, 0.0)
	LowPolyShapes.blob(b, skull, Vector3(0.04, 0.085, 0.03), 0, _pal.folk_bone, _rng, 0.12)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, skull + Vector3(0.0, -0.01, s * 0.028), Vector3(0.016, 0.016, 0.006), 0, _pal.folk_robe)
	return _hang_node(b)


## Carillon d'osselets : une baguette et cinq os qui pendent à des fils de longueurs inégales.
func _hang_chime() -> Node3D:
	var b := LowPolyMesh.new()
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, -0.15, 0.0), 0.005, 0.005, 3, _pal.folk_rope)
	LowPolyShapes.limb(b, Vector3(-0.13, -0.15, 0.0), Vector3(0.13, -0.15, 0.0), 0.012, 0.012, 4, _pal.folk_wood)
	for k in 5:
		var x: float = -0.11 + 0.055 * k
		var drop: float = _rng.randf_range(0.08, 0.2)
		LowPolyShapes.limb(b, Vector3(x, -0.15, 0.0), Vector3(x, -0.15 - drop, 0.0), 0.003, 0.003, 3, _pal.folk_rope)
		LowPolyShapes.limb(b, Vector3(x, -0.15 - drop, 0.0), Vector3(x + 0.01, -0.3 - drop, 0.0), 0.014, 0.01, 4,
			_pal.folk_bone, _rng)
	return _hang_node(b)


## Ruban rouge délavé, noué et effiloché.
func _hang_ribbon() -> Node3D:
	var b := LowPolyMesh.new()
	var length: float = _rng.randf_range(0.35, 0.6)
	var prev_l := Vector3(-0.025, 0.0, 0.0)
	var prev_r := Vector3(0.025, 0.0, 0.0)
	for k in range(1, 4):
		var y: float = -length * k / 3.0
		var sway: float = 0.03 * sin(k * 1.7)
		var l := Vector3(-0.025 + sway, y, 0.01 * k)
		var r := Vector3(0.022 + sway, y, 0.01 * k)
		b.double_tri(prev_l, prev_r, r, _pal.folk_cloth, Vector3.BACK, 0.002)
		b.double_tri(prev_l, r, l, _pal.folk_cloth, Vector3.BACK, 0.002)
		prev_l = l
		prev_r = r
	return _hang_node(b)


## Poupée de brindilles liées : bras en croix, jambes écartées, tête de mousse nouée, deux cornes, fil rouge.
func _hang_doll(cord: float) -> Node3D:
	var b := LowPolyMesh.new()
	var twig: Color = _pal.folk_wood.lerp(_pal.folk_straw, 0.35)
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, -cord, 0.0), 0.005, 0.005, 3, _pal.folk_rope)
	var top: float = -cord
	LowPolyShapes.blob(b, Vector3(0.0, top - 0.07, 0.0), Vector3(0.055, 0.065, 0.05), 0, _pal.folk_sack, _rng, 0.15)
	_horns(b, Vector3(0.0, top - 0.03, 0.0), 0.35, 0.14, 0.008, twig)
	LowPolyShapes.limb(b, Vector3(0.0, top - 0.12, 0.0), Vector3(0.0, top - 0.42, 0.0), 0.012, 0.01, 4, twig, _rng)
	LowPolyShapes.limb(b, Vector3(-0.17, top - 0.16, 0.0), Vector3(0.17, top - 0.2, 0.0), 0.009, 0.008, 4, twig, _rng)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(0.0, top - 0.4, 0.0), Vector3(s * 0.11, top - 0.62, 0.0), 0.009, 0.007, 4, twig, _rng)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.016, top - 0.3), Vector2(0.022, top - 0.29),
		Vector2(0.022, top - 0.25), Vector2(0.016, top - 0.24)]), 5, PackedColorArray([_pal.folk_cloth]), Transform3D.IDENTITY)
	return _hang_node(b)


# --- Autels, séchoirs, pierres ---------------------------------------------------------

## Dalle sur deux pierres : poissons morts, coupe sombre, bougies ; cercle de bougies et de cailloux autour.
func _altar(at: Vector3, yaw: float) -> void:
	var root := _root(at, yaw)
	var b := LowPolyMesh.new()
	var stone: Color = _pal.rock.darkened(0.25)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(s * 0.42, 0.18, 0.0), Vector3(0.22, 0.26, 0.24), 0, stone, _rng, 0.12)
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), Vector3(1.25, 0.12, 0.62), 0.03, stone, _rng)
	_painted_eye(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, -0.312)), 0.1)
	for k in 3:
		_dead_fish(b, Vector3(-0.38 + 0.36 * k, 0.6, -0.08 + _rng.randf_range(-0.05, 0.05)), _rng.randf_range(-0.3, 0.3),
			_rng.randf_range(0.26, 0.36))
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.06, 0.56), Vector2(0.11, 0.59), Vector2(0.125, 0.66),
		Vector2(0.105, 0.66)]), 7, PackedColorArray([_pal.folk_wood]), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.17)))
	LowPolyShapes.blob(b, Vector3(0.0, 0.645, 0.17), Vector3(0.1, 0.008, 0.1), 0, _pal.folk_paint.darkened(0.45))
	for k in 4:
		_candle(b, root, Vector3(-0.5 + 0.33 * k, 0.56, 0.22), _rng.randf_range(0.08, 0.2))
	# Cercle de bougies et de cailloux, posés sur le sol (qui n'est pas plat).
	for k in 14:
		var a: float = TAU * k / 14.0
		var local := Vector3(cos(a) * 1.35, 0.0, sin(a) * 1.0)
		var world: Vector3 = root.transform * local
		local.y = _zone.ground_height(Vector2(world.x, world.z)) - at.y
		if k % 2 == 0:
			_candle(b, root, local, _rng.randf_range(0.05, 0.14))
		else:
			LowPolyShapes.blob(b, local + Vector3(0.0, 0.03, 0.0), Vector3(0.07, 0.05, 0.06), 0, stone, _rng, 0.2)
	LowPolyShapes.make_instance(root, b.commit(LowPolyShapes.MATTE))
	_light(root, Vector3(0.0, 0.95, 0.1), 1.3, 4.5)


## Séchoir à poissons : deux poteaux, une perche, un filet pourri ; y pendent arêtes, poupées et rubans.
func _rack(at: Vector3, yaw: float) -> void:
	var root := _root(at, yaw)
	var b := LowPolyMesh.new()
	var wood: Color = _pal.folk_wood
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(s * 1.1, -0.3, 0.0), Vector3(s * 1.1, 2.0, 0.0), 0.06, 0.05, 5, wood, _rng)
		LowPolyShapes.limb(b, Vector3(s * 1.1, 1.3, 0.0), Vector3(s * 0.75, 1.92, 0.0), 0.03, 0.03, 4, wood, _rng)
	LowPolyShapes.limb(b, Vector3(-1.28, 1.95, 0.0), Vector3(1.28, 1.97, 0.0), 0.045, 0.04, 5, wood, _rng)
	# Filet qui pend en creux sur la moitié gauche.
	var cols: int = 6
	var rows: int = 4
	var pts: Array[Vector3] = []
	for r in rows + 1:
		for c in cols + 1:
			var u: float = float(c) / cols
			var x: float = lerpf(-1.0, -0.1, u)
			var sag: float = sin(u * PI) * 0.18 * r / rows
			pts.append(Vector3(x, 1.93 - 0.2 * r - sag, 0.02 * r))
	for r in rows + 1:
		for c in cols + 1:
			var i: int = r * (cols + 1) + c
			if c < cols:
				LowPolyShapes.limb(b, pts[i], pts[i + 1], 0.005, 0.005, 3, _pal.folk_rope)
			if r < rows:
				LowPolyShapes.limb(b, pts[i], pts[i + cols + 1], 0.005, 0.005, 3, _pal.folk_rope)
	LowPolyShapes.make_instance(root, b.commit(LowPolyShapes.MATTE))
	var kinds: Array[int] = [0, 3, 0, 2, 0]
	for k in kinds.size():
		var node: Node3D
		match kinds[k]:
			0:
				node = _hang_fish(0.12)
			2:
				node = _hang_ribbon()
			_:
				node = _hang_doll(0.08)
		node.position = Vector3(0.12 + 0.24 * k, 1.93, 0.0)
		root.add_child(node)
		_swingers.append(node)
	_creaks.append(_player3d(root, Vector3(0.5, 1.8, 0.0), 3.5))


## Cercle de pierres levées en retrait du sentier, yeux peints tournés vers l'intérieur, autel au centre.
func _stone_circle() -> void:
	var center: Vector2 = Vector2.INF
	for k in 10:
		var p: Vector2 = _zone.walk_point(STONE_CIRCLE[0] + 0.05 * k) + _dir(STONE_CIRCLE[0] + 0.05 * k) * (STONE_CIRCLE[1] + k * 0.5)
		var ok: bool = _fits(p, 2.0, true)
		for s in 6:
			ok = ok and _fits(p + Vector2(3.3, 0.0).rotated(TAU * s / 6.0 + 0.3), 0.5, true)
		if ok:
			center = p
			break
	if not center.is_finite():
		return
	_claim(center, 4.2, 0.0)
	var stone: Color = _pal.rock.darkened(0.15)
	var b := LowPolyMesh.new()
	for s in 6:
		var q: Vector2 = center + Vector2(3.3, 0.0).rotated(TAU * s / 6.0 + 0.3)
		var h: float = _rng.randf_range(1.0, 1.7)
		var base: Vector3 = _zone.ground_point(q)
		var look: Vector3 = Vector3(center.x, base.y, center.y)
		var basis: Basis = Basis.looking_at(look - base, Vector3.UP) * Basis(Vector3.BACK, _rng.randf_range(-0.08, 0.08))
		var xf := Transform3D(basis, base + Vector3(0.0, h * 0.5 - 0.15, 0.0))
		LowPolyShapes.beveled_box(b, xf, Vector3(0.55, h, 0.36), 0.08, stone, _rng, 0.05)
		if s % 2 == 0:
			_painted_eye(b, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.22, -0.185)), 0.17)
		_zone.block(q, 0.4)
		counts["pierres"] += 1
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))
	_altar(_zone.ground_point(center), _face_pond(center))
	counts["autels"] += 1


## Empreintes de pieds nus qui quittent le sentier et entrent dans l'eau. Aucune ne revient.
func _footprints(angle: float) -> void:
	var d: Vector2 = _dir(angle)
	var from: Vector2 = _zone.walk_point(angle)
	var to: Vector2 = _zone.shore_along(d) - d * 0.6
	var side := Vector2(-d.y, d.x)
	var steps: int = int(from.distance_to(to) / 0.55)
	var b := LowPolyMesh.new()
	var mud: Color = _pal.wood.darkened(0.6)
	var heading: float = atan2(-(to - from).x, -(to - from).y)
	for k in steps:
		var p: Vector2 = from.lerp(to, float(k) / maxf(steps, 1)) + side * (0.12 if k % 2 == 0 else -0.12)
		var y: float = _zone.ground_height(p)
		if y < -0.05:
			break
		var basis := Basis(Vector3.UP, heading + _rng.randf_range(-0.15, 0.15))
		var at := Vector3(p.x, y + 0.025, p.y)
		b.quad(at + basis * Vector3(-0.05, 0.0, -0.12), at + basis * Vector3(0.05, 0.0, -0.12),
			at + basis * Vector3(0.045, 0.0, 0.1), at + basis * Vector3(-0.045, 0.0, 0.1), mud, Vector3.UP)
		counts["empreintes"] += 1
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)


# --- Sur l'eau -------------------------------------------------------------------------

## Petites barques d'écorce portant une bougie, qui tournent lentement sur l'étang.
func _build_boats() -> void:
	var tries: int = 0
	while _boats.size() < BOATS and tries < 200:
		tries += 1
		var p: Vector2 = _zone.pond_center + Vector2(_rng.randf_range(-1.0, 1.0) * _zone.pond_radii.x,
			_rng.randf_range(-1.0, 1.0) * _zone.pond_radii.y) * 0.8
		var orbit: float = _rng.randf_range(1.5, 4.5)
		if _zone.pond_sdf(p) > -(orbit + 2.5) or not _zone.is_free(p, orbit + 0.5):
			continue
		var node := Node3D.new()
		add_child(node)
		var b := LowPolyMesh.new()
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, -0.03), Vector2(0.11, -0.02), Vector2(0.15, 0.03),
			Vector2(0.13, 0.035)]), 7, PackedColorArray([_pal.folk_wood]), Transform3D.IDENTITY, _rng, 0.04, 0.55)
		_candle(b, node, Vector3(0.0, 0.0, 0.0), _rng.randf_range(0.07, 0.12))
		LowPolyShapes.make_instance(node, b.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
		_light(node, Vector3(0.0, 0.25, 0.0), 0.8, 2.6)
		_boats.append(node)
		_boat_paths.append(Vector4(p.x, p.y, orbit, _rng.randf_range(0.015, 0.04) * (1.0 if _rng.randf() < 0.5 else -1.0)))
		node.set_meta(&"phase", _rng.randf() * TAU)
	counts["barques"] = _boats.size()


## Nappes de brume posées à plat au ras de l'eau, qui dérivent.
func _build_mist() -> void:
	var tries: int = 0
	while _mists.size() < MISTS and tries < 200:
		tries += 1
		var p: Vector2 = _zone.pond_center + Vector2(_rng.randf_range(-1.0, 1.0) * _zone.pond_radii.x,
			_rng.randf_range(-1.0, 1.0) * _zone.pond_radii.y)
		var size: float = _rng.randf_range(9.0, 15.0)
		if _zone.pond_sdf(p) > -3.0:
			continue
		var plane := PlaneMesh.new()
		plane.size = Vector2(size, size * _rng.randf_range(0.6, 1.0))
		var mat := ShaderMaterial.new()
		mat.shader = MIST_SHADER
		# Brume sans éclairage : un peu plus sombre que sa teinte pour ne pas luire comme un voile blanc.
		mat.set_shader_parameter("mist_color", _pal.folk_mist.darkened(0.2))
		mat.set_shader_parameter("density", _rng.randf_range(0.22, 0.34))
		mat.set_shader_parameter("seed", _rng.randf_range(0.0, 50.0))
		mat.set_shader_parameter("drift", Vector2(_rng.randf_range(-0.03, 0.03), _rng.randf_range(-0.03, 0.03)))
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(p.x, 0.3 + _rng.randf_range(0.0, 0.25), p.y)
		mi.rotation.y = _rng.randf() * TAU
		mi.set_meta(&"base", mi.position)
		add_child(mi)
		_mists.append(mi)
	counts["brume"] = _mists.size()


# --- Présences -------------------------------------------------------------------------

## Lisière d'en face, hauts-fonds et sous-bois du village : là où la silhouette peut se tenir.
func _build_watch_points() -> void:
	for k in 24:
		var a: float = TAU * k / 24.0
		var d: Vector2 = _dir(a)
		var wood: Vector2 = _zone.walk_point(a) + d * _rng.randf_range(7.0, 15.0)
		if _zone.ground_height(wood) > 0.2 and _zone.is_free(wood, 0.6):
			_zone.reserve(wood, 0.8)  # aucun arbre ne poussera là où elle se tient
			_watch_points.append(_zone.ground_point(wood))
		if absf(wrapf(a - PI, -PI, PI)) < 1.3:
			var wet: Vector2 = _shallows(a)
			if wet.is_finite():
				_watch_points.append(Vector3(wet.x, _zone.ground_height(wet), wet.y))


## Silhouette encapuchonnée, trop grande et trop mince, masque pâle aux orbites noires, longues mains.
func _build_figure() -> void:
	var b := LowPolyMesh.new()
	var robe: Color = _pal.folk_robe
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.4, -0.7), Vector2(0.38, 0.0), Vector2(0.27, 0.85),
		Vector2(0.2, 1.5), Vector2(0.25, 1.66), Vector2(0.18, 1.8), Vector2(0.0, 1.84)]), 8, PackedColorArray([robe]),
		Transform3D.IDENTITY, _rng, 0.03)
	LowPolyShapes.blob(b, Vector3(0.0, 2.0, 0.03), Vector3(0.2, 0.26, 0.22), 1, robe, _rng, 0.06)
	LowPolyShapes.blob(b, Vector3(0.0, 1.97, -0.14), Vector3(0.11, 0.16, 0.06), 0, _pal.folk_face, _rng, 0.04)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(s * 0.045, 2.02, -0.19), Vector3(0.022, 0.032, 0.012), 0, _pal.ui_shade)
		LowPolyShapes.limb(b, Vector3(s * 0.24, 1.62, 0.0), Vector3(s * 0.29, 0.8, -0.03), 0.07, 0.05, 5, robe, _rng)
		for f in 4:
			LowPolyShapes.limb(b, Vector3(s * 0.29, 0.78, -0.03), Vector3(s * (0.27 + 0.015 * f), 0.42 - 0.03 * f,
				-0.06 + 0.03 * f), 0.012, 0.006, 3, _pal.folk_face)
	_figure_mat = StandardMaterial3D.new()
	_figure_mat.vertex_color_use_as_albedo = true
	_figure_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_figure_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	_figure = Node3D.new()
	_figure.visible = false
	add_child(_figure)
	LowPolyShapes.make_instance(_figure, b.commit(_figure_mat), Transform3D.IDENTITY, false)


## Temps avant la prochaine présence ou le prochain bruit : plus court quand le malaise monte.
static func interval(lo: float, hi: float, amount: float, rng: RandomNumberGenerator) -> float:
	return rng.randf_range(lo, hi) * lerpf(1.8, 0.55, clampf(amount, 0.0, 1.0))


func _summon() -> void:
	var fallback := Vector3.INF
	var order: Array[int] = []
	for i in _watch_points.size():
		order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j: int = _live.randi_range(0, i)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	for i: int in order:
		var p: Vector3 = _watch_points[i]
		var d: float = p.distance_to(_fisher.global_position)
		if d < 18.0 or d > 75.0:
			continue
		if not _camera.is_position_in_frustum(p + Vector3(0.0, 1.4, 0.0)):
			_place_figure(p, Fig.PLACED)
			return
		if fishing and d > 25.0 and not fallback.is_finite():
			fallback = p
	if fallback.is_finite():
		_place_figure(fallback, Fig.FADING_IN)


func _place_figure(p: Vector3, state: int) -> void:
	_figure.position = p
	_turn_to_fisher(_figure)
	_fig_state = state
	_fig_alpha = 1.0 if state == Fig.PLACED else 0.0
	_fig_seen = 0.0
	_fig_life = 0.0
	_figure.visible = true


func _turn_to_fisher(node: Node3D) -> void:
	var to: Vector3 = _fisher.global_position - node.global_position
	node.rotation.y = atan2(-to.x, -to.z)


func _update_figure(delta: float) -> void:
	if _fig_state == Fig.GONE:
		_waits["figure"] -= delta
		if _waits["figure"] <= 0.0:
			_waits["figure"] = interval(70.0, 140.0, unease, _live)
			if unease > 0.2 and not _watch_points.is_empty():
				_summon()
		return
	_fig_life += delta
	var chest: Vector3 = _figure.global_position + Vector3(0.0, 1.5, 0.0)
	var seen: bool = _camera.is_position_in_frustum(chest) and _camera.global_position.distance_to(chest) < 110.0
	var near: float = Vector2(_fisher.global_position.x - chest.x, _fisher.global_position.z - chest.z).length()
	if seen:
		_fig_seen += delta
	else:
		_turn_to_fisher(_figure)  # elle se tourne vers lui quand personne ne la regarde
	if _fig_state == Fig.FADING_IN:
		_fig_alpha = move_toward(_fig_alpha, 1.0, delta / 12.0)
		if _fig_alpha >= 1.0:
			_fig_state = Fig.PLACED
	elif _fig_state == Fig.FADING_OUT:
		_fig_alpha = move_toward(_fig_alpha, 0.0, delta * _fig_fade)
		if _fig_alpha <= 0.0:
			_vanish(false)
			return
	if _fig_state != Fig.FADING_OUT:
		if near < 8.0:
			# Trop près : elle se dissout sous les yeux, en chuchotant.
			_fig_state = Fig.FADING_OUT
			_fig_fade = 2.5
			_play(_voice, &"chuchotement", chest, -8.0)
		elif not seen and (_fig_seen > 1.5 or near < 15.0 or _fig_life > 120.0):
			_vanish(_fig_seen > 1.5)
			return
		elif seen and _fig_seen > 16.0:
			_fig_state = Fig.FADING_OUT
			_fig_fade = 0.25
	_figure_mat.albedo_color = Color(1.0, 1.0, 1.0, _fig_alpha)


## Elle n'est plus là. Si on l'avait vue, parfois, une brindille casse derrière soi.
func _vanish(was_seen: bool) -> void:
	_fig_state = Fig.GONE
	_figure.visible = false
	_fig_alpha = 0.0
	_figure_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	if was_seen and unease > 0.5 and _live.randf() < 0.5:
		_play(_voice, &"craquement", _behind(4.0), -6.0)


## Les têtes d'effigies se tournent vers le pêcheur pendant qu'on ne les regarde pas (penchées, un peu).
## Hors run, seul le Guetteur, près du sentier du village, le fait.
func _update_heads() -> void:
	var limit: int = _heads.size() if unease >= 0.5 else mini(1, _heads.size())
	for i in limit:
		var head: Node3D = _heads[i]
		var hp: Vector3 = head.global_position + Vector3(0.0, 0.2, 0.0)
		if _camera.is_position_in_frustum(hp):
			continue
		var to: Vector3 = _fisher.global_position - hp
		var body: float = (head.get_parent() as Node3D).rotation.y
		var rel: float = wrapf(atan2(-to.x, -to.z) - body, -PI, PI) if to.length() < 40.0 else 0.0
		head.rotation = Vector3(0.0, clampf(rel, -1.9, 1.9), 0.2 * signf(rel) * minf(absf(rel), 1.0))


## Point à `dist` mètres derrière la caméra, un peu sur le côté : là où l'on n'a pas les yeux.
func _behind(dist: float) -> Vector3:
	var back: Vector3 = _camera.global_basis.z
	back.y = 0.0
	back = back.normalized().rotated(Vector3.UP, _live.randf_range(-0.8, 0.8))
	return _camera.global_position + back * dist


func _play(player: AudioStreamPlayer3D, sound: StringName, at: Vector3, volume_db: float) -> void:
	if player.playing:
		return
	player.stream = AudioManager.stream(sound)
	player.global_position = at
	player.volume_db = volume_db
	player.pitch_scale = _live.randf_range(0.9, 1.08)
	player.play()


## Chuchotements derrière soi, fredonnement sur l'autre rive, corbeaux, glas, brindille qui casse
## quand on reste immobile ; carillons et grincements des totems et des effigies quand on passe près.
func _update_sounds(delta: float) -> void:
	for key: String in ["whisper", "hum", "crow", "bell", "snap"]:
		_waits[key] -= delta
	if _waits["whisper"] <= 0.0:
		_waits["whisper"] = interval(70.0, 150.0, unease, _live)
		if unease > 0.3:
			_play(_voice, &"chuchotement", _behind(2.5), lerpf(-18.0, -9.0, unease))
	if _waits["hum"] <= 0.0:
		_waits["hum"] = interval(140.0, 260.0, unease, _live)
		if unease >= 0.6 and not _watch_points.is_empty():
			var far: Vector3 = _watch_points[_live.randi() % _watch_points.size()]
			if far.distance_to(_fisher.global_position) > 30.0:
				_play(_far_voice, &"fredonnement", far + Vector3(0.0, 1.6, 0.0), -3.0)
	if _waits["crow"] <= 0.0:
		_waits["crow"] = interval(30.0, 70.0, unease, _live)
		var perch: Vector3 = _crow_perch()
		if perch.is_finite():
			_play(_crow, &"corbeau", perch, -6.0)
	if _waits["bell"] <= 0.0:
		_waits["bell"] = interval(110.0, 220.0, unease, _live)
		if unease > 0.3:
			# La cloche de la chapelle du hameau sonne seule ; de loin, on ne l'entend que comme un glas.
			var bp: Vector3 = _zone.hamlet.bell_point if _zone.hamlet != null else Vector3.INF
			if bp.is_finite() and bp.distance_to(_fisher.global_position) < 120.0:
				_play(_bell, &"glas", bp, lerpf(-6.0, 0.0, unease))
			else:
				AudioManager.far(&"glas", lerpf(-22.0, -11.0, unease))
	# Rester immobile trop longtemps en run : quelque chose bouge dans les herbes, derrière.
	var moved: float = _fisher.global_position.distance_to(_last_fisher) if _last_fisher.is_finite() else 1.0
	_last_fisher = _fisher.global_position
	_still = _still + delta if moved < 0.01 and not fishing else 0.0
	if _still > 7.0 and _waits["snap"] <= 0.0 and unease >= 0.6:
		_waits["snap"] = interval(50.0, 100.0, unease, _live)
		_play(_voice, &"craquement", _behind(5.0), -4.0)
	for p: AudioStreamPlayer3D in _chimes:
		_near_sound(p, &"carillon_os", 28.0, 5.0, 12.0, -8.0, delta)
	for p: AudioStreamPlayer3D in _creaks:
		_near_sound(p, &"grincement", 18.0, 9.0, 22.0, -10.0, delta)


func _near_sound(p: AudioStreamPlayer3D, sound: StringName, reach: float, lo: float, hi: float, db: float,
		delta: float) -> void:
	var wait: float = float(p.get_meta(&"wait", _live.randf_range(1.0, hi))) - delta
	if wait <= 0.0:
		wait = _live.randf_range(lo, hi)
		if p.global_position.distance_to(_fisher.global_position) < reach and not p.playing:
			p.stream = AudioManager.stream(sound)
			p.volume_db = db
			p.pitch_scale = _live.randf_range(0.85, 1.1)
			p.play()
	p.set_meta(&"wait", wait)


# --- Chaque image ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _zone == null:
		return
	_time += delta
	var target: float = 0.0
	if in_game:
		target = 0.35
		if RunState.active:
			target = 0.9 if RunState.is_boss_round(RunState.current_round) else 0.65
		target = clampf(target + AudioManager.dread * 0.2, 0.0, 1.0)
	unease = move_toward(unease, target, delta * 0.1)
	_animate()
	if in_game and is_instance_valid(_camera) and is_instance_valid(_fisher):
		_update_heads()
		_update_figure(delta)
		_update_sounds(delta)
	elif _fig_state != Fig.GONE:
		_vanish(false)


## Tout ce qui pend se balance au vent, les flammes dansent, les barques tournent, la brume dérive.
func _animate() -> void:
	var gust: float = 0.6 + 0.4 * sin(_time * 0.23) * sin(_time * 0.61 + 1.0)
	for node: Node3D in _swingers:
		var ph: float = node.get_meta(&"phase")
		var amp: float = float(node.get_meta(&"amp")) * gust
		node.rotation.x = amp * sin(_time * 1.3 + ph)
		node.rotation.z = amp * 0.7 * sin(_time * 0.9 + ph * 1.7)
	var calm: bool = GameOptions.reduce_flashes
	for k in _flames.size():
		var f: Node3D = _flames[k]
		f.scale = Vector3(1.0, 1.0 + 0.22 * sin(_time * (7.0 + k % 5) + k) + 0.1 * sin(_time * 13.0 + k * 2.3), 1.0)
	for lamp: OmniLight3D in _candle_lights:
		var base: float = lamp.get_meta(&"energy")
		var wobble: float = 0.0 if calm else 0.12 * sin(_time * 9.0 + lamp.position.x * 7.0) + 0.06 * sin(_time * 17.0)
		lamp.light_energy = base * (1.0 + wobble) * (1.0 - 0.8 * PondDecor.dread)
	for i in _boats.size():
		var node: Node3D = _boats[i]
		var path: Vector4 = _boat_paths[i]
		var a: float = float(node.get_meta(&"phase")) + _time * path.w
		var pos := Vector3(path.x + cos(a) * path.z, 0.0, path.y + sin(a) * path.z)
		pos.y = _zone.water.height_at(pos) + 0.02
		node.position = pos
		node.rotation = Vector3(0.05 * sin(_time * 1.1 + i), a, 0.05 * sin(_time * 1.4 + i * 2.0))
	for mi: MeshInstance3D in _mists:
		var base_p: Vector3 = mi.get_meta(&"base")
		mi.position = base_p + Vector3(sin(_time * 0.031 + base_p.x) * 1.5, 0.0, cos(_time * 0.027 + base_p.z) * 1.5)
