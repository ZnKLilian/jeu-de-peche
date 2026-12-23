class_name SurroundingsDecor
extends PondDecor
## Abords : ce qui rend les lieux crédibles. Cours et clôtures, potagers, remises, outils, matériel de rive, haies et
## murets qui découpent les prés, lierre et herbes folles au pied des murs, sous-bois ; et les lieux du second plan :
## hameau des pêcheurs, verger, moulin à vent sur sa butte, ruines de l'abbaye (`PondZone.OUTER_SITES`).
## `build` pose le bâti (avant le folklore et les arbres, qui l'évitent) ; `grow` sème les plantes une fois tout en place.
## Mêmes lanternes que `PondDecor`.

## Emprise au sol (demi-largeur, demi-profondeur, m) de ce qui arrête le passage ; les autres modèles se traversent.
const SOLID := {
	"maison_pierre": Vector2(2.9, 2.3), "remise": Vector2(1.7, 1.3), "poulailler": Vector2(0.8, 0.6), "pigeonnier": Vector2(1.3, 1.3),
	"four_pain": Vector2(1.2, 1.3), "moulin_vent": Vector2(2.1, 2.1), "arche_ruine": Vector2.ZERO, "mur_ruine_0": Vector2(1.7, 0.25),
	"mur_ruine_1": Vector2(1.7, 0.25), "cabane_filets": Vector2(1.2, 1.2), "brouette": Vector2(0.3, 0.7), "auge": Vector2(0.8, 0.3),
	"ruches": Vector2(1.1, 0.3), "enclume": Vector2(0.25, 0.2), "tonneaux": Vector2(0.6, 0.4), "caisses": Vector2(0.75, 0.35),
	"sacs": Vector2(0.4, 0.3), "paniers": Vector2(0.4, 0.3), "jarres": Vector2(0.3, 0.2), "bucher": Vector2(1.4, 0.4), "billot": Vector2(0.4, 0.4),
	"grumes": Vector2(1.7, 0.9), "planches_tas": Vector2(1.4, 0.45), "charrue": Vector2(0.25, 1.1), "fumier": Vector2(1.0, 0.8),
	"gerbes": Vector2(0.4, 0.4), "borne_chemin": Vector2(0.15, 0.1), "indicateur": Vector2(0.1, 0.1), "table": Vector2(0.9, 0.8),
	"banc_pierre": Vector2(0.8, 0.2), "tas_pierres": Vector2(0.8, 0.6), "nasses": Vector2(1.0, 0.5), "filets_perches": Vector2(1.9, 0.05),
	"barque_retournee": Vector2(0.8, 1.7), "ancre": Vector2(0.5, 0.6), "seaux": Vector2(0.3, 0.25), "meule": Vector2(1.0, 1.0),
	"charrette": Vector2(0.75, 1.1), "tas_bois": Vector2(0.8, 0.5), "puits": Vector2(0.8, 0.8), "tonneau": Vector2(0.2, 0.2),
	"pommier_0": Vector2(0.15, 0.15), "pommier_1": Vector2(0.15, 0.15), "echelle": Vector2(0.2, 0.3), "pierre_levee_0": Vector2(0.2, 0.1),
	"pierre_levee_1": Vector2(0.2, 0.1), "pierre_levee_2": Vector2(0.2, 0.1), "potager_haricots": Vector2(0.3, 1.4),
}
## Sol dégagé de son herbe autour de ces éléments (rayon, m).
const BARE := {"paves": 1.2, "potager_choux": 0.9, "potager_poireaux": 0.9, "potager_haricots": 0.9, "potager_courges": 1.0, "fumier": 1.3,
	"billot": 0.9, "table": 1.1, "enclume": 0.7, "bucher": 0.9, "grumes": 1.1}
## Longueur des modèles de clôture, étirés d'un point à l'autre, et demi-épaisseur qui arrête le passage.
const FENCES := {"muret": Vector2(2.2, 0.35), "haie_0": Vector2(2.0, 0.5), "palissade": Vector2(2.0, 0.28), "clayonnage": Vector2(2.0, 0.28)}
const GARDEN: Array[String] = ["potager_choux", "potager_poireaux", "potager_courges", "potager_haricots"]

## Nombre d'éléments posés, par sorte (vérifié par les tests).
var counts: Dictionary = {"objets": 0, "clotures": 0, "plantes": 0, "maisons_pierre": 0}

var _batch: DecorBatch
var _plants: Dictionary = {}              # modèle -> Array[Transform3D]
var _sails: Array[Node3D] = []            # ailes des moulins à vent
var _turning: float = 0.0


func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 5150
	_glow = LowPolyMesh.new()
	if zone is RiverZone:
		_dress_river(zone as RiverZone)
	else:
		_dress_pond()
	LowPolyShapes.make_instance(self, _glow.commit(glow_material(_pal)), Transform3D.IDENTITY, false)


func _process(delta: float) -> void:
	super._process(delta)
	# Les ailes tournent à peine, plus vite dans les rafales.
	_turning += delta * (0.05 + 0.5 * Atmosphere.wind_force)
	for s: Node3D in _sails:
		s.rotation.z = _turning


# --- Outils -----------------------------------------------------------------------------

## Pose le modèle `id` en (x, z) du repère `site`, tourné de `yaw`. Rien n'est posé sur un chemin ni dans un obstacle.
func _put(site: Transform3D, id: String, x: float, z: float, yaw: float = 0.0, size: float = 1.0) -> bool:
	var w: Vector3 = site * Vector3(x, 0.0, z)
	var p := Vector2(w.x, w.z)
	var half: Vector2 = SOLID.get(id, Vector2(-1.0, -1.0))
	var solid: bool = half.x >= 0.0
	if solid and (_zone.path_distance(p) < 0.75 + minf(half.x, half.y) or _zone.is_blocked_at(p) or _zone.is_on_dock(p)):
		return false
	# Ce qui est long ne doit pas non plus barrer un chemin par un bout.
	var turned: Basis = site.basis * Basis(Vector3.UP, yaw)
	if solid and maxf(half.x, half.y) > 0.9:
		for q: Vector3 in [Vector3(-half.x, 0.0, -half.y), Vector3(half.x, 0.0, half.y), Vector3(-half.x, 0.0, half.y), Vector3(half.x, 0.0, -half.y)]:
			var c: Vector3 = w + turned * q
			if _zone.path_distance(Vector2(c.x, c.z)) < 0.85:
				return false
	var t := Transform3D(site.basis * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), _zone.ground_point(p))
	_batch.add(id, t)
	if solid and half != Vector2.ZERO:
		var nx: int = maxi(ceili(half.x * 2.0 / 0.55), 1)
		var nz: int = maxi(ceili(half.y * 2.0 / 0.55), 1)
		for ix in nx + 1:
			for iz in nz + 1:
				var b: Vector3 = t * Vector3(lerpf(-half.x, half.x, float(ix) / nx), 0.0, lerpf(-half.y, half.y, float(iz) / nz))
				_zone.block(Vector2(b.x, b.z), 0.32)
		_zone.reserve(p, maxf(half.x, half.y) + 0.5)
	if BARE.has(id):
		_zone.clear_grass(p, BARE[id])
	counts["objets"] += 1
	return true


## Série de [modèle, x, z, lacet].
func _lay(site: Transform3D, items: Array) -> void:
	for it: Array in items:
		_put(site, it[0], it[1], it[2], it[3] if it.size() > 3 else 0.0)


## Clôture de `a` à `b` (monde), par tronçons ; `strict` : s'arrête aussi devant les lieux et le décor déjà posés.
func _row(a: Vector2, b: Vector2, kind: String, strict: bool = true, missing: float = 0.0) -> void:
	var spec: Vector2 = FENCES[kind]
	var n: int = maxi(roundi(a.distance_to(b) / spec.x), 1)
	var run: Array[int] = []
	for i in n + 1:
		var mid: Vector2 = a.lerp(b, (i + 0.5) / n)
		var ok: bool = i < n and _rng.randf() >= missing and _zone.path_distance(mid) >= 2.2 and not _zone.is_blocked_at(mid) \
			and _zone.pond_sdf(mid) >= 2.0 and (not strict or _zone.is_free(mid, 0.9))
		if ok:
			run.append(i)
			continue
		# Un bout de moins de trois tronçons, perdu au milieu d'un pré, ne clôt rien : on n'en pose pas.
		if not strict or run.size() >= 3:
			for k in run:
				_section(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), kind, spec)
		run.clear()


func _section(p0: Vector2, p1: Vector2, kind: String, spec: Vector2) -> void:
	var over: Vector2 = (p1 - p0).normalized() * 0.05
	var id: String = "haie_1" if kind == "haie_0" and _rng.randf() < 0.5 else kind
	_batch.span(id, _zone.ground_point(p0 - over), _zone.ground_point(p1 + over), spec.x, _rng.randf_range(0.85, 1.12) if kind != "palissade" else 1.0)
	for k in 5:
		_zone.block(p0.lerp(p1, k / 4.0), spec.y)
	counts["clotures"] += 1
	# Herbes folles et ronces au pied.
	var side: Vector2 = (p1 - p0).normalized().orthogonal() * (0.55 if _rng.randf() < 0.5 else -0.55)
	if _rng.randf() < 0.75:
		_plant(["herbes_0", "herbes_1", "ortie", "herbes_0", "fougere_0", "ronce_0"][_rng.randi() % 6],
			(p0 + p1) * 0.5 + side + Vector2(_rng.randf_range(-0.7, 0.7), 0.0))


## Enclos rectangulaire (repère `site`), ouvert sur le côté `open` (0 avant, 1 droite, 2 arrière, 3 gauche, -1 aucun).
func _pen(site: Transform3D, center: Vector2, half: Vector2, kind: String, open: int = -1) -> void:
	var c: Array[Vector2] = []
	for q: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		var w: Vector3 = site * Vector3(center.x + q.x * half.x, 0.0, center.y + q.y * half.y)
		c.append(Vector2(w.x, w.z))
	for s in 4:
		var a: Vector2 = c[s]
		var b: Vector2 = c[(s + 1) % 4]
		if s == open:
			# Une ouverture de 1,5 m au milieu.
			var gap: float = 0.75 / a.distance_to(b)
			_row(a, a.lerp(b, 0.5 - gap), kind, false)
			_row(a.lerp(b, 0.5 + gap), b, kind, false)
		else:
			_row(a, b, kind, false)


## Potager clos : `n` rangs côte à côte (3 m de long) dans un enclos ouvert vers `open`.
func _garden(site: Transform3D, center: Vector2, n: int, kind: String = "clayonnage", open: int = 0, first: int = 0) -> void:
	for k in n:
		_put(site, GARDEN[(k + first) % GARDEN.size()], center.x + (k - (n - 1) * 0.5) * 1.15, center.y)
	_pen(site, center, Vector2(n * 0.58 + 0.75, 2.35), kind, open)


## Plante `id` au point `p` (ondule au vent, semée par NearField).
func _plant(id: String, p: Vector2, size: float = 1.0) -> void:
	if _zone.path_distance(p) < 0.8 or _zone.is_on_dock(p):
		return
	if not _plants.has(id):
		_plants[id] = []
	var s: float = size * _rng.randf_range(0.8, 1.25)
	(_plants[id] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.85, 1.15), s)),
			_zone.ground_point(p)))
	counts["plantes"] += 1


## Pied d'un bâtiment de demi-tailles `hw` × `hd` : lierre au dos et sur un côté, orties, ronces et herbes contre les murs.
func _dress_walls(t: Transform3D, hw: float, hd: float, ivy: int = 2) -> void:
	var faces: Array = [[Vector3(0.0, 0.0, hd + 0.10), PI, hw], [Vector3(-hw - 0.10, 0.0, 0.2), PI * 0.5, hd],
			[Vector3(hw + 0.10, 0.0, 0.2), -PI * 0.5, hd]]
	for k in mini(ivy, faces.size()):
		var f: Array = faces[k]
		var width: float = f[2]
		for j in maxi(roundi(width / 1.4), 1):
			var along: float = (j + 0.5) / maxi(roundi(width / 1.4), 1) * 2.0 - 1.0
			var basis: Basis = t.basis * Basis(Vector3.UP, f[1])
			var at: Vector3 = t * (f[0] as Vector3) + basis.x * along * width * 0.62
			at.y = maxf(_zone.ground_height(Vector2(at.x, at.z)), t.origin.y - 0.4)
			if _rng.randf() < 0.8:
				_climb(Transform3D(basis, at))
	for k in int((hw + hd) * 3.2):
		var a: float = _rng.randf_range(-1.0, 1.0)
		var side: int = _rng.randi() % 3
		var off: float = _rng.randf_range(0.35, 0.75)
		var local := Vector3(a * hw, 0.0, hd + off) if side == 0 else Vector3((hw + off) * (1.0 if side == 1 else -1.0), 0.0, a * hd)
		var w: Vector3 = t * local
		_plant(["herbes_0", "ortie", "herbes_1", "fougere_0", "digitale", "ronce_1", "ortie"][_rng.randi() % 7], Vector2(w.x, w.z), 0.9)
	for sx: float in [-1.0, 1.0]:   # deux touffes aux coins de la façade
		var w: Vector3 = t * Vector3(sx * (hw + 0.2), 0.0, -hd - 0.35)
		_plant("herbes_0" if sx < 0.0 else "digitale", Vector2(w.x, w.z), 0.8)


func _climb(t: Transform3D) -> void:
	var id: String = "lierre_%d" % (_rng.randi() % 2)
	if not _plants.has(id):
		_plants[id] = []
	(_plants[id] as Array).append(t.scaled_local(Vector3(_rng.randf_range(0.85, 1.15), _rng.randf_range(0.8, 1.05), 1.0)))


## Lanterne sur poteau, tournée vers `look` (repère du lieu).
func _light_at(site: Transform3D, x: float, z: float, look: Vector2) -> void:
	var w: Vector3 = site * Vector3(x, 0.0, z)
	var l: Vector3 = site * Vector3(look.x, 0.0, look.y)
	_lantern_post(Vector2(w.x, w.z), Vector2(l.x - w.x, l.z - w.z).normalized())


## Direction depuis le ponton, et point à `back` mètres derrière le sentier.
func _dir(angle: float) -> Vector2:
	return _zone.dock_direction.normalized().rotated(angle)


func _back(angle: float, back: float) -> Vector2:
	return _zone.walk_point(angle) + _dir(angle) * back


## Repère au bord de l'eau, -Z vers le large, à `out` mètres dans l'eau (négatif : sur la terre).
func _shore(angle: float, out: float) -> Transform3D:
	var d: Vector2 = _dir(angle)
	var p: Vector2 = _zone.shore_along(d) - d * out
	return Transform3D(Basis.looking_at(Vector3(-d.x, 0.0, -d.y), Vector3.UP), Vector3(p.x, 0.0, p.y))


# --- L'étang ------------------------------------------------------------------------------

func _dress_pond() -> void:
	_dress_houses()
	_dress_cabin(_zone.cabin_xform)
	_dress_village()
	_dress_hamlet(_zone.hamlet_sites[&"hameau"])
	_dress_farm(_zone.hamlet_sites[&"ferme"])
	_dress_cemetery(_zone.hamlet_sites[&"cimetiere"])
	_build_fishers(_zone.outer_sites[&"pecheurs"])
	_build_orchard(_zone.outer_sites[&"verger"])
	_build_windmill(_zone.outer_sites[&"moulin"])
	_build_ruins(_zone.outer_sites[&"ruines"])
	_dress_shore()
	_build_fields()


## Maisons du hameau et de la ferme : lierre, herbes, tonneau sous la gouttière, bûches contre le pignon.
func _dress_houses() -> void:
	_batch = DecorBatch.new()
	for k in _zone.hamlet.houses.size():
		var h: Dictionary = _zone.hamlet.houses[k]
		var t: Transform3D = h["t"]
		var hw: float = float(h["w"]) * 0.5
		var hd: float = float(h["d"]) * 0.5
		_dress_walls(t, hw, hd, 3 if h["ruin"] else 1 + k % 2)
		if not h["ruin"]:
			_beside(t, "tonneau", Vector3(hw - 0.3, 0.0, -hd - 0.55), 0.0)
			_beside(t, "bucher" if k % 2 == 0 else "echelle", Vector3(0.6, 0.0, hd + 0.72), 0.0 if k % 2 == 0 else PI)
	_batch.flush(self, true)


## Objet posé contre un mur : dans la marge que le bâtiment bloque déjà.
func _beside(t: Transform3D, id: String, local: Vector3, yaw: float) -> void:
	var w: Vector3 = t * local
	var p := Vector2(w.x, w.z)
	if _zone.path_distance(p) < 1.0:
		return
	_batch.add(id, Transform3D(t.basis * Basis(Vector3.UP, yaw), _zone.ground_point(p)))
	_zone.block(p, 0.45)
	counts["objets"] += 1


func _dress_cabin(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	_dress_walls(t, 2.8, 2.2, 1)
	_garden(t, Vector2(-7.3, 0.6), 4, "clayonnage", 0)
	_lay(t, [["barque_retournee", 6.4, -3.6, 0.35], ["bucher", 5.3, 2.2, -PI * 0.5], ["billot", 5.4, -0.2, 0.0], ["nasses", 4.3, -6.3, 0.2],
		["table", 2.6, -7.0, 0.15], ["seaux", 3.6, -2.4, 0.6], ["ruches", -7.6, 5.4, 0.1], ["remise", 1.2, 6.2, PI], ["brouette", -4.2, 3.3, 0.8],
		["filets_perches", -6.8, -4.6, 0.25], ["paniers", -3.6, -5.6, 0.0]])
	_row(_at(t, -10.5, 7.8), _at(t, 8.0, 7.8), "haie_0", false)
	_row(_at(t, 8.0, 7.8), _at(t, 8.6, -1.0), "haie_0", false)
	_batch.flush(self, true)


func _at(t: Transform3D, x: float, z: float) -> Vector2:
	var w: Vector3 = t * Vector3(x, 0.0, z)
	return Vector2(w.x, w.z)


func _dress_village() -> void:
	_batch = DecorBatch.new()
	# Musée : petit jardin clos de haies, bancs et jarres de part et d'autre du perron.
	var m: Transform3D = _zone.village_sites[&"musee"]
	_dress_walls(m, 3.0, 2.4, 3)
	_lay(m, [["banc_pierre", -4.2, -4.6, 0.5], ["banc_pierre", 4.2, -4.6, -0.5], ["jarres", -2.5, -5.0, 0.3], ["jarres", 2.5, -5.0, 2.0],
		["pierre_levee_1", 5.4, 0.5, 0.4], ["caisses", 3.9, 2.0, 1.4], ["tonneaux", -3.9, 1.6, 1.2]])
	for s: float in [-1.0, 1.0]:
		_row(_at(m, s * 6.6, -5.0), _at(m, s * 6.6, 4.6), "haie_0", false)
	_row(_at(m, -6.6, 4.8), _at(m, 6.6, 4.8), "haie_0", false)
	# Atelier : chantier de charpentier.
	var a: Transform3D = _zone.village_sites[&"atelier"]
	_dress_walls(a, 2.55, 1.75, 2)
	_lay(a, [["planches_tas", -5.0, 0.6, PI * 0.5], ["grumes", 0.6, 4.4, 0.1], ["enclume", 2.4, -3.0, 0.7], ["barque_retournee", 6.4, 1.6, 0.4],
		["billot", -3.6, -3.4, 0.0], ["caisses", 4.6, -2.2, 0.4], ["brouette", -5.6, -2.8, 2.4], ["tas_bois", -3.6, 3.2, 0.3],
				["seaux", 1.7, -2.6, 0.0]])
	_row(_at(a, -7.4, 5.8), _at(a, 7.8, 5.8), "palissade", false, 0.15)
	_row(_at(a, -7.4, 5.8), _at(a, -7.4, -2.0), "palissade", false, 0.15)
	# Arbre des talents : bancs en cercle, ronde de champignons, fougères entre les racines.
	var o: Transform3D = _zone.village_sites[&"talents"]
	for k in 5:
		var ang: float = PI * (0.12 + 0.19 * k)
		_put(o, "banc_pierre", cos(ang) * 5.4, sin(ang) * 5.4, -ang + PI * 0.5)
	for k in 26:
		var ang: float = TAU * k / 26.0 + _rng.randf() * 0.2
		var r: float = _rng.randf_range(1.9, 3.1) if k % 3 else _rng.randf_range(4.0, 6.5)
		_plant(["fougere_0", "champignons", "fougere_0", "feuilles_mortes", "digitale"][k % 5], _at(o, cos(ang) * r, sin(ang) * r), 0.85)
	_row(_at(o, -7.6, 3.0), _at(o, -3.0, 8.2), "muret", false, 0.1)
	_row(_at(o, 3.0, 8.2), _at(o, 7.6, 3.0), "muret", false, 0.1)
	# Tableau des défis, comptoir, grand ponton : là où l'on passe et où l'on décharge.
	var b: Transform3D = _zone.village_sites[&"defis"]
	_lay(b, [["banc_pierre", -3.0, -0.4, 0.4], ["borne_chemin", 2.4, -2.2, 0.0], ["tonneaux", 2.7, 0.8, 0.4]])
	_dress_walls(b, 1.2, 0.2, 0)
	var s2: Transform3D = _zone.stand.global_transform
	_lay(s2, [["tonneaux", 3.2, 0.9, 0.3], ["caisses", -3.4, 1.2, 1.3], ["nasses", 3.4, 3.0, 1.2], ["filets_perches", 0.2, 4.4, 0.0],
			["sacs", -2.9, -0.4, 0.0],
		["indicateur", -3.0, -3.0, 0.6], ["paniers", 2.7, -0.7, 0.4]])
	_dress_walls(s2, 1.8, 2.1, 1)
	_batch.flush(self, true)


## Hameau : place pavée autour du puits, jardins et remises derrière les maisons, haies entre les cours.
func _dress_hamlet(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	for p: Vector2 in [Vector2(1.8, 0.4), Vector2(3.9, 1.6), Vector2(3.6, 4.0), Vector2(1.4, 5.0), Vector2(-0.4, 3.2), Vector2(-0.2, 0.9),
			Vector2(1.8, 2.6), Vector2(0.0, -1.6)]:
		_put(t, "paves", p.x, p.y, _rng.randf() * TAU)
	_dress_walls(t * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 11.0)), 2.7, 3.9, 3)
	_lay(t, [["auge", 4.4, 3.2, 1.3], ["four_pain", -3.9, 11.8, 0.7], ["remise", 12.4, 9.4, -1.9], ["poulailler", -12.4, 4.0, 1.4],
			["fumier", 12.6, 1.6, 0.0],
		["tonneaux", 4.7, 7.4, 0.5], ["charrue", -4.4, 3.6, 0.8], ["sacs", -5.3, 1.5, 0.3], ["banc_pierre", -3.4, 0.6, 1.2],
				["paniers", 5.0, -3.2, 0.0],
		["brouette", 11.4, -4.6, 0.6], ["jarres", 4.3, 5.8, 0.0], ["bucher", -11.7, 9.4, 1.1], ["indicateur", 1.9, -13.2, 0.4],
				["borne_chemin", -1.9, -12.6, 0.0],
		["pommier_0", 13.6, 5.6], ["pommier_1", -14.0, -4.2], ["pommier_0", -13.6, 12.0], ["pommier_1", 5.4, 14.2]])
	_garden(t, Vector2(-13.2, -8.4), 4, "clayonnage", 1)
	_garden(t, Vector2(13.0, -8.6), 3, "palissade", 3, 2)
	_row(_at(t, -5.0, -10.8), _at(t, -9.6, -11.4), "muret", false, 0.1)
	_row(_at(t, 4.6, -10.8), _at(t, 9.4, -11.2), "muret", false, 0.1)
	_light_at(t, 1.6, -6.6, Vector2(-1.0, -6.6))
	_batch.flush(self, true)


## Ferme : basse-cour, potager, ruches, gerbes sur le champ voisin.
func _dress_farm(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	_dress_walls(t * Transform3D(Basis.IDENTITY, Vector3(-1.0, 0.0, 7.0)), 4.15, 3.15, 1)
	_lay(t, [["remise", 7.0, 9.0, -0.5], ["poulailler", -5.4, 3.0, 0.5], ["fumier", 4.6, 5.8, 0.0], ["auge", -3.6, 1.2, 0.2],
			["charrue", 2.0, 0.6, 0.5], ["pigeonnier", 10.6, 6.0, 0.6],
		["ruches", -12.6, -1.6, 1.4], ["brouette", -1.8, 2.4, 1.1], ["sacs", 2.9, 3.2, 0.2], ["bucher", -6.2, 9.4, 0.4],
				["grumes", 11.6, 1.2, 1.5], ["tonneaux", -5.8, 5.9, 0.7],
		["table", -4.6, -2.0, 0.6], ["seaux", -2.6, 3.4, 0.0], ["pommier_1", -13.0, 7.0], ["pommier_0", -8.4, 12.6]])
	_garden(t, Vector2(-5.4, -10.6), 4, "clayonnage", 2, 1)
	for k in 9:
		_put(t, "gerbes", 15.0 + 2.6 * (k % 3) + _rng.randf_range(-0.4, 0.4), -9.0 + 3.0 * floorf(k / 3.0), _rng.randf() * TAU)
	_batch.flush(self, true)


func _dress_cemetery(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	_dress_walls(t * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 6.3)), 1.7, 1.3, 3)
	_lay(t, [["mur_ruine_0", -11.6, 2.0, 1.2], ["mur_ruine_1", 11.4, -1.0, -1.4], ["tas_pierres", 9.6, 5.8, 0.0],
			["banc_pierre", -2.6, -10.4, 0.3], ["pas_pierre", 0.0, 1.4], ["pas_pierre", 0.0, -1.7]])
	for k in 70:   # herbes folles entre les tombes et contre le mur
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(7.2, 9.3) if k % 2 else _rng.randf_range(2.0, 7.0)
		_plant(["herbes_1", "herbes_0", "digitale", "fougere_1", "ronce_0", "feuilles_mortes"][_rng.randi() % 6], _at(t, cos(a) * r, sin(a) * r), 0.8)
	_batch.flush(self, true)


# --- Lieux du second plan -------------------------------------------------------------------

## Hameau des pêcheurs : trois maisons de pierre, deux cabanes à filets, four et puits, filets qui sèchent.
func _build_fishers(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	for h: Array in [[-7.4, -1.0, 0.0, true], [7.2, 0.4, 0.0, false], [0.4, 9.0, 0.0, true]]:
		var at := Vector2(h[0], h[1])
		var look: Vector2 = Vector2(0.0, -1.5) - at
		_stone_house(t * Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.y)), Vector3(at.x, 0.0, at.y)), h[3])
	_lay(t, [["cabane_filets", -7.6, -8.2, 0.5], ["cabane_filets", -4.4, -9.8, 0.3], ["puits", 2.8, 2.6, 0.3], ["four_pain", -5.8, 6.4, 0.9],
			["filets_perches", 6.6, -7.6, 0.2], ["filets_perches", 7.4, -9.4, 0.1],
		["barque_retournee", 3.2, -8.6, 1.2], ["nasses", -9.8, -5.4, 0.4], ["caisses", -4.6, -6.6, 0.3], ["tonneaux", 4.2, 5.6, 0.8],
				["ancre", 3.4, -4.6, 0.7], ["table", -2.8, 3.8, 0.4], ["bucher", 8.8, 5.6, -0.8],
		["remise", 9.6, 9.0, -2.2], ["poulailler", -9.4, 9.8, 1.1], ["paniers", 2.4, -2.6, 0.0], ["sacs", 4.8, -2.0, 0.0],
				["seaux", 1.4, 3.6, 0.0], ["indicateur", 1.8, -11.4, 0.2], ["pommier_1", -12.4, 4.6], ["pommier_0", 12.6, 1.4]])
	for p: Vector2 in [Vector2(2.6, 1.0), Vector2(1.0, 2.4), Vector2(3.4, 4.2), Vector2(0.2, 0.0), Vector2(0.4, 4.6)]:
		_put(t, "paves", p.x, p.y, _rng.randf() * TAU)
	_garden(t, Vector2(-1.6, 14.6), 4, "palissade", 0)
	_garden(t, Vector2(13.6, -4.0), 3, "clayonnage", 3, 1)
	_row(_at(t, -12.5, -11.5), _at(t, -13.5, 11.5), "muret", false, 0.12)
	_row(_at(t, -13.5, 12.0), _at(t, -6.0, 16.0), "haie_0", false)
	_row(_at(t, 6.0, 16.0), _at(t, 14.0, 11.0), "haie_0", false)
	_light_at(t, 1.8, -5.4, Vector2(-1.0, -5.4))
	_light_at(t, -2.4, 6.2, Vector2(0.0, 4.0))
	_batch.flush(self, true)


func _stone_house(t: Transform3D, lit: bool) -> void:
	_zone.hamlet.add_house(t, "maison_pierre", 5.6, 4.4, 2.5, lit)
	for z: float in [-1.4, 0.0, 1.4]:   # l'appentis, contre le pignon droit
		_zone.block(_at(t, 3.9, z), 0.7)
	_dress_walls(t, 2.9, 2.3, 1 + _rng.randi() % 2)
	if lit:
		_build_smoke(t * Vector3(2.35, 6.4, 0.2))
	counts["maisons_pierre"] += 1


## Verger à l'abandon : pommiers en quinconce dans leur muret, ruches, échelle et paniers oubliés.
func _build_orchard(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	for row in 4:
		for col in 4:
			var x: float = -7.2 + 4.8 * col + (1.2 if row % 2 else -1.2)
			var z: float = -6.6 + 4.6 * row
			if absf(x) < 1.6 and row < 2:
				continue   # l'allée
			if _put(t, "pommier_%d" % ((row + col) % 2), x + _rng.randf_range(-0.4, 0.4), z + _rng.randf_range(-0.4, 0.4), _rng.randf() * TAU,
					_rng.randf_range(0.85, 1.15)):
				_plant("feuilles_mortes", _at(t, x + 0.6, z - 0.5))
				_plant("herbes_0", _at(t, x - 0.5, z + 0.5), 0.8)
	_pen(t, Vector2(0.0, 0.4), Vector2(11.5, 10.6), "muret", 0)
	_lay(t, [["ruches", -9.4, 9.0, 0.2], ["ruches", -6.0, 9.6, 0.0], ["paniers", 2.2, 0.6, 0.0], ["brouette", 3.8, -2.4, 0.9],
			["remise", 8.6, 8.6, 0.6], ["tonneaux", 5.6, 8.8, 0.2], ["charrette", -3.4, -4.0, 0.5], ["billot", 1.4, 6.0, 0.0]])
	_batch.flush(self, true)


## Moulin à vent sur sa butte ; ses ailes tournent à peine. Meules et sacs au pied, champ de gerbes sur la pente.
func _build_windmill(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	_mill(t, 1.0)
	_lay(t, [["sacs", 2.2, -3.4, 0.2], ["charrette", 4.6, -3.0, 0.9], ["tonneaux", -3.6, -2.4, 0.3], ["meule", -6.6, 2.4, 0.0],
			["meule", 6.2, 5.0, 1.0], ["banc_pierre", -2.4, -4.2, 0.3], ["tas_pierres", 5.6, 1.0, 0.0], ["indicateur", 1.8, -8.6, 0.5]])
	for k in 8:
		_put(t, "gerbes", -13.0 + 2.8 * (k % 4) + _rng.randf_range(-0.4, 0.4), 10.0 + 3.0 * floorf(k / 4.0), _rng.randf() * TAU)
	_row(_at(t, -9.0, -6.0), _at(t, -9.6, 8.0), "muret", false, 0.2)
	_row(_at(t, 9.0, -6.0), _at(t, 9.6, 8.0), "palissade", false, 0.25)
	_light_at(t, 1.9, -5.8, Vector2(-0.6, -5.8))
	_batch.flush(self, true)


## Tour du moulin et ses ailes, posées en `t` (façade -Z).
func _mill(t: Transform3D, size: float) -> void:
	var foot: Vector3 = t.origin
	foot.y = _zone.ground_height(Vector2(foot.x, foot.z))
	var m := Transform3D(t.basis * Basis.from_scale(Vector3.ONE * size), foot)
	DecorModels.place(self, "moulin_vent", m)
	var pivot := Node3D.new()
	pivot.transform = m * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.75, -2.2))
	add_child(pivot)
	_sails.append(DecorModels.place(pivot, "moulin_vent_ailes"))
	for ix in 7:
		for iz in 7:
			var q := Vector2(ix - 3, iz - 3) * 0.75 * size
			if q.length() < 2.5 * size:
				_zone.block(_at(t, q.x, q.y), 0.45)
	_zone.clear_grass(Vector2(foot.x, foot.z), 3.0 * size)


## Ruines de l'abbaye : l'arche encore debout, pans de murs qui dessinent la nef, tour éventrée ; la forêt y revient.
func _build_ruins(t: Transform3D) -> void:
	_batch = DecorBatch.new()
	for s: float in [-1.0, 1.0]:   # les piles de l'arche ; on passe dessous
		for z: float in [-0.35, 0.35]:
			_zone.block(_at(t, s * 1.75, z - 3.0), 0.5)
	for k in 7:
		_zone.block(_at(t, 2.5 + 0.55 * k, -3.0), 0.4)
	_lay(t, [["arche_ruine", 0.0, -3.0, 0.0]])
	for k in 4:
		_put(t, "mur_ruine_%d" % (k % 2), -4.6, 0.6 + 3.7 * k, PI * 0.5)
		if k != 1:
			_put(t, "mur_ruine_%d" % ((k + 1) % 2), 5.2, 0.6 + 3.7 * k, -PI * 0.5)
	_put(t, "mur_ruine_1", -1.7, 14.6, PI)
	# Tour éventrée, un peu à l'écart : on y entre par la porte.
	var tower: Transform3D = t * Transform3D(Basis(Vector3.UP, 0.5), Vector3(-10.6, 0.0, 5.0))
	_batch.add("tour_ruine", Transform3D(tower.basis, _zone.ground_point(_at(tower, 0.0, 0.0))))
	for k in 22:
		var a: float = TAU * k / 22.0
		if absf(wrapf(a + PI * 0.5, -PI, PI)) > 0.28:
			_zone.block(_at(tower, cos(a) * 2.15, sin(a) * 2.15), 0.42)
	_zone.reserve(_at(tower, 0.0, 0.0), 4.0)
	_lay(t, [["tas_pierres", 2.4, 3.6, 0.4], ["tas_pierres", -2.0, 9.8, 1.3], ["pas_pierre", 0.0, 0.2], ["pas_pierre", 0.2, 3.4],
			["pas_pierre", 0.0, 6.6], ["pierre_levee_0", 0.4, 11.8, PI], ["banc_pierre", 3.4, 8.0, 1.5], ["mur_ruine_0", 8.6, -5.6, 0.5]])
	for wall: Array in [[-4.6, 0.6, PI * 0.5], [-4.6, 8.0, PI * 0.5], [5.2, 0.6, -PI * 0.5], [5.2, 11.7, -PI * 0.5]]:
		var g: Vector2 = _at(t, wall[0], wall[1])
		_climb(Transform3D(t.basis * Basis(Vector3.UP, wall[2]), _zone.ground_point(g)) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.34)))
	for k in 60:
		var q := Vector2(_rng.randf_range(-8.5, 8.0), _rng.randf_range(-5.0, 15.5))
		_plant(["fougere_0", "fougere_0", "herbes_0", "ronce_0", "arbuste_0", "fougere_1", "digitale", "champignons"][_rng.randi() % 8], _at(t,
				q.x, q.y))
	_batch.flush(self, true)


# --- Rives et prés ----------------------------------------------------------------------------

## Rives : filets et nasses, bois flotté, pieux d'un ponton disparu, épave à demi noyée dans la roselière.
func _dress_shore() -> void:
	_batch = DecorBatch.new()
	for it: Array in [["pieux", 1.12, 3.0], ["pieux", 2.62, 3.4], ["pieux", -2.9, 3.2], ["epave", 2.28, 2.6], ["epave", -2.62, 3.4]]:
		var t: Transform3D = _shore(it[1], it[2])
		var p := Vector2(t.origin.x, t.origin.z)
		if not _zone.is_free(p, 2.0):
			continue
		var bed: float = _zone.ground_height(p)
		var y: float = 0.0 if it[0] == "pieux" else bed + 0.05
		var lean := Basis(Vector3.UP, _rng.randf_range(0.5, 1.2)) * Basis(Vector3.BACK, 0.0 if it[0] == "pieux" else 0.28)
		_batch.add(it[0], Transform3D(t.basis * lean, Vector3(p.x, y, p.y)))
		_zone.reserve(p, 3.2)
		counts["objets"] += 1
	for a: float in [0.42, 0.95, 1.45, 2.32, 2.62, 2.98, -2.15, -2.72, -2.98]:
		var land: Transform3D = _shore(a, -1.4)
		var q := Vector2(land.origin.x, land.origin.z)
		if _zone.is_free(q, 1.4):
			_put(land, ["nasses", "bois_flotte_0", "filets_perches", "bois_flotte_1", "barque_retournee", "tonneaux"][_rng.randi() % 6], 0.0,
					0.0, _rng.randf_range(-0.6, 0.6))
	for k in 16:
		var t: Transform3D = _shore(_rng.randf() * TAU, _rng.randf_range(-0.8, 0.5))
		if _zone.is_free(Vector2(t.origin.x, t.origin.z), 1.2):
			_put(t, "bois_flotte_%d" % (k % 2), 0.0, 0.0, _rng.randf() * TAU, _rng.randf_range(0.7, 1.1))
	_batch.flush(self, true)


## Prés découpés par des murets et des haies : deux ceintures autour de l'étang, et des limites qui partent vers les bois.
## Des brèches régulières laissent passer partout.
func _build_fields() -> void:
	_batch = DecorBatch.new()
	var kinds: Array[String] = ["muret", "haie_0", "palissade", "muret", "haie_0", "haie_0"]
	for ring: Vector2 in [Vector2(15.5, 0.0), Vector2(40.0, 3.0)]:
		var steps: int = 26 if ring.x < 20.0 else 40
		for k in steps:
			if k % 4 == 3:
				continue   # brèche
			var a0: float = TAU * k / steps
			var a1: float = TAU * (k + 1) / steps
			var kind: String = kinds[(k / 4 + int(ring.y)) % kinds.size()]
			# Côté caméra de pêche : rien de haut près de l'eau.
			if kind == "haie_0" and _zone.is_foreground(_back(a0, ring.x)):
				kind = "muret"
			_row(_back(a0, ring.x + 2.2 * sin(k * 1.7)), _back(a1, ring.x + 2.2 * sin((k + 1) * 1.7)), kind, true, 0.08)
	for k in 14:
		var a: float = TAU * (k + 0.35) / 14.0
		var from: float = _rng.randf_range(17.0, 21.0)
		for part in 2:   # deux morceaux séparés par une brèche
			_row(_back(a + 0.02 * part, from + part * 13.0), _back(a + 0.03 + 0.02 * part, from + 10.5 + part * 13.0),
					kinds[(k + part) % kinds.size()], true, 0.10)
	# Petits signes de passage au bord du sentier.
	for it: Array in [["indicateur", 0.46], ["borne_chemin", 1.02], ["borne_chemin", 2.5], ["indicateur", 2.2], ["borne_chemin", -2.75],
			["indicateur", -2.05], ["borne_chemin", -1.2], ["indicateur", -0.95], ["borne_chemin", -0.35]]:
		var p: Vector2 = _back(it[1], 1.7)
		if _zone.is_free(p, 0.4):
			var d: Vector2 = _dir(it[1])
			_put(Transform3D(Basis.looking_at(Vector3(-d.x, 0.0, -d.y), Vector3.UP), Vector3(p.x, 0.0, p.y)), it[0], 0.0, 0.0, 0.0)
	_batch.flush(self, true)


# --- La Rivière ---------------------------------------------------------------------------------

func _dress_river(river: RiverZone) -> void:
	_batch = DecorBatch.new()
	var s2: Transform3D = river.stand.global_transform
	_lay(s2, [["tonneaux", 3.2, 0.9, 0.3], ["caisses", -3.4, 1.2, 1.3], ["nasses", 3.4, 3.0, 1.2], ["filets_perches", 0.2, 4.4, 0.0],
			["sacs", -2.9, -0.4, 0.0], ["paniers", 2.7, -0.7, 0.4]])
	_dress_walls(s2, 1.8, 2.1, 1)
	# Maison du passeur : cour, potager, barque à l'envers, remise.
	var home: Transform3D = _river_site(river, 82.0, 1.0, 13.0)
	_river_house(home)
	_lay(home, [["remise", -7.0, 2.6, 0.4], ["bucher", 1.0, 5.0, PI], ["barque_retournee", 6.6, -3.4, 0.5], ["nasses", 5.6, -6.0, 0.2],
		["billot", 5.6, 1.6, 0.0], ["table", 2.8, -5.4, 0.2], ["poulailler", -7.6, -2.4, 0.9], ["filets_perches", -3.6, -6.4, 0.1],
		["pommier_0", 8.4, 6.0], ["pommier_1", -10.4, 6.4]])
	_garden(home, Vector2(-1.6, 9.6), 4, "clayonnage", 0)
	_light_at(home, 1.8, -4.4, Vector2(-1.0, -4.4))
	# Hameau des passeurs, entre le ponton des barques et le pont rompu : deux maisons, une cabane à filets, un four.
	var ham: Transform3D = _river_site(river, 9.0, 1.0, 21.0)
	_river_house(ham * Transform3D(Basis(Vector3.UP, -0.35), Vector3(-6.4, 0.0, 0.6)))
	_river_house(ham * Transform3D(Basis(Vector3.UP, 0.4), Vector3(6.2, 0.0, 1.8)))
	_lay(ham, [["cabane_filets", 0.8, -7.6, 0.2], ["four_pain", 0.0, 5.4, 0.1], ["puits", 0.2, -0.6, 0.4], ["filets_perches", -6.4, -6.8, 0.15],
		["barque_retournee", 5.8, -6.4, 1.1], ["tonneaux", -2.4, -2.0, 0.4], ["caisses", 2.8, -3.6, 0.3], ["nasses", -2.6, -8.2, 0.3],
		["remise", -11.8, 5.0, -0.9], ["fumier", 11.4, 6.6, 0.0], ["charrette", 10.6, -2.4, 0.7], ["pommier_1", -10.8, -3.4], ["pommier_0", 3.6, 9.4],
		["bucher", 6.6, 6.6, 2.8], ["ruches", -6.0, 10.4, 0.1], ["indicateur", 3.2, -11.0, 0.3], ["banc_pierre", -1.8, 2.4, 0.9]])
	for q: Vector2 in [Vector2(0.2, 1.4), Vector2(2.0, 0.2), Vector2(-1.6, 0.4), Vector2(0.6, -2.6), Vector2(0.4, -5.0)]:
		_put(ham, "paves", q.x, q.y, _rng.randf() * TAU)
	_garden(ham, Vector2(-6.2, 7.0), 3, "clayonnage", 2, 1)
	_garden(ham, Vector2(11.6, 11.2), 3, "palissade", 0, 2)
	_row(_at(ham, -14.0, -5.0), _at(ham, -14.0, 11.0), "haie_0", false)
	_row(_at(ham, -13.6, 12.6), _at(ham, 7.0, 13.4), "muret", false, 0.1)
	_light_at(ham, 2.6, -5.8, Vector2(0.4, -5.8))
	# Halte du gué, en amont : remise, bois débardé, barque à refaire.
	var stop: Transform3D = _river_site(river, -62.0, 1.0, 11.0)
	_lay(stop, [["remise", 0.0, 2.0, 0.0], ["grumes", 5.4, 1.0, 0.3], ["planches_tas", -4.6, 1.4, 1.3], ["billot", 3.0, -2.2, 0.0],
			["barque_retournee", -4.4, -3.4, 0.7],
		["enclume", 1.6, -2.6, 0.4], ["seaux", -1.8, -1.6, 0.0], ["pommier_0", 7.6, 5.4]])
	# Tour ruinée en amont, au-dessus du gué ; moulin à vent sur les hauteurs d'en face.
	var tower: Transform3D = _river_site(river, -82.0, 1.0, 17.0)
	_batch.add("tour_ruine", _grounded(tower))
	for k in 22:
		var a: float = TAU * k / 22.0
		if absf(wrapf(a + PI * 0.5, -PI, PI)) > 0.28:
			river.block(_at(tower, cos(a) * 2.15, sin(a) * 2.15), 0.42)
	river.reserve(_at(tower, 0.0, 0.0), 6.0)
	_lay(tower, [["mur_ruine_0", 6.4, 1.0, 0.4], ["mur_ruine_1", -6.2, 2.6, -0.6], ["tas_pierres", 4.0, -3.8, 0.0]])
	for k in 34:
		var q := Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-6.0, 7.0))
		_plant(["fougere_0", "herbes_0", "ronce_0", "arbuste_0", "digitale"][_rng.randi() % 5], _at(tower, q.x, q.y))
	var mill: Transform3D = _river_site(river, -34.0, -1.0, 40.0)
	_mill(mill, 1.15)
	river.reserve(_at(mill, 0.0, 0.0), 8.0)
	_batch.flush(self, true)
	_dress_banks(river)


## Maison de pierre au bord de la Rivière (pas de `HamletDecor` ici : fenêtre éclairée et fumée posées à part).
func _river_house(at: Transform3D) -> void:
	var t: Transform3D = _grounded(at)
	DecorModels.place(self, "maison_pierre", t)
	for ix in 14:
		for iz in 9:
			_zone.block(_at(t, -2.8 + 0.56 * ix, -2.2 + 0.55 * iz), 0.42)
	_zone.reserve(_at(t, 0.0, 0.0), 5.0)
	_zone.clear_grass(_at(t, 0.0, 0.0), 3.2)
	_dress_walls(t, 2.9, 2.3, 2)
	LowPolyShapes.beveled_box(_glow, t * Transform3D(Basis.IDENTITY, Vector3(1.176, 1.8, -2.315)), Vector3(0.7, 0.6, 0.02), 0.004, _pal.hamlet_window)
	_lamp(t * Vector3(1.176, 1.8, -3.1), 1.0, 5.0, _pal.hamlet_window)
	_build_smoke(t * Vector3(2.35, 6.4, 0.2))
	counts["maisons_pierre"] += 1


## Repère sur la rive `side`, à `back` mètres de l'eau, -Z vers la rivière.
func _river_site(river: RiverZone, x: float, side: float, back: float) -> Transform3D:
	var n: Vector2 = river.outward(x, side)
	var p: Vector2 = river.bank_point(x, side) + n * back
	return Transform3D(Basis.looking_at(Vector3(-n.x, 0.0, -n.y), Vector3.UP), Vector3(p.x, river.ground_height(p), p.y))


func _grounded(t: Transform3D) -> Transform3D:
	return Transform3D(t.basis, _zone.ground_point(Vector2(t.origin.x, t.origin.z)))


## Rives de la Rivière : pieux, épave, bois flotté, filets ; murets et haies le long du chemin de halage, prés en face.
func _dress_banks(river: RiverZone) -> void:
	_batch = DecorBatch.new()
	for it: Array in [["epave", -70.0, 1.0, 2.8], ["pieux", 32.0, 1.0, 3.0], ["pieux", -20.0, -1.0, 3.0], ["epave", 96.0, -1.0, 3.0],
			["pieux", 88.0, 1.0, 3.2], ["pieux", -100.0, -1.0, 3.0]]:
		var n: Vector2 = river.outward(it[1], it[2])
		var p: Vector2 = river.bank_point(it[1], it[2]) - n * float(it[3])
		if river.is_free(p, 1.6):
			var y: float = 0.0 if it[0] == "pieux" else river.ground_height(p) + 0.05
			_batch.add(it[0], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.BACK, 0.0 if it[0] == "pieux" else 0.28),
					Vector3(p.x, y, p.y)))
			river.reserve(p, 3.0)
			counts["objets"] += 1
	for k in 26:
		var side: float = 1.0 if k % 3 else -1.0
		var t: Transform3D = _river_site(river, _rng.randf_range(-110.0, 110.0), side, _rng.randf_range(0.3, 1.8))
		if river.is_free(Vector2(t.origin.x, t.origin.z), 1.3):
			_put(t, ["bois_flotte_0", "bois_flotte_1", "nasses", "bois_flotte_0", "filets_perches", "tas_pierres"][_rng.randi() % 6], 0.0, 0.0,
					_rng.randf_range(-0.7, 0.7))
	var kinds: Array[String] = ["muret", "haie_0", "palissade", "muret", "haie_0"]
	for side: float in [1.0, -1.0]:
		for belt: float in [13.0, 32.0]:
			for k in 20:
				if k % 4 == 3:
					continue
				var x0: float = -112.0 + 11.2 * k
				var a: Vector2 = river.bank_point(x0, side) + river.outward(x0, side) * (belt + 2.0 * sin(k * 1.7))
				var b: Vector2 = river.bank_point(x0 + 9.0, side) + river.outward(x0 + 9.0, side) * (belt + 2.0 * sin((k + 1) * 1.7))
				_row(a, b, kinds[(k / 4 + int(belt)) % kinds.size()], true, 0.10)
		for k in 9:
			var x1: float = -104.0 + 25.0 * k
			var n: Vector2 = river.outward(x1, side)
			var c: Vector2 = river.bank_point(x1, side)
			_row(c + n * 15.0, c + n * 29.0, kinds[(k + 1) % kinds.size()], true, 0.12)
	_batch.flush(self, true)


# --- Sous-bois ----------------------------------------------------------------------------------

## Une fois arbres, rochers et buissons plantés : fougères sous les arbres, ronces et arbustes en lisière, hautes herbes
## dans les prés, joncs au bord de l'eau. Semé par taches, jamais sur un chemin.
func grow() -> void:
	for tree: Vector3 in _zone.leafy_trees:
		for k in _rng.randi_range(1, 4):
			var p := Vector2(tree.x, tree.z) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.7, 2.4)
			_sprout(["feuilles_mortes", "fougere_0", "herbes_0", "feuilles_mortes", "champignons", "fougere_1", "digitale"][_rng.randi() % 7], p)
	for _attempt in 1500:
		var c: Vector2 = _zone.scatter_point(PondZone.WALK_RADIUS)
		var d: float = _zone.pond_sdf(c)
		if d < 3.0:
			continue
		var forest: float = _zone.forest_at(c)
		var menu: Array[String] = ["herbes_1", "herbes_0", "herbes_1", "herbes_0", "digitale", "ortie", "arbuste_1"]
		if forest > 0.55:
			menu = ["fougere_0", "fougere_0", "fougere_0", "fougere_1", "jeune_sapin", "ronce_0", "champignons", "feuilles_mortes"]
		elif forest > 0.42:
			menu = ["ronce_0", "arbuste_0", "fougere_0", "herbes_0", "ronce_1", "arbuste_1", "digitale", "herbes_1"]
		var kind: String = menu[_rng.randi() % menu.size()]
		var tall: bool = kind.begins_with("arbuste") or kind == "jeune_sapin"
		if tall and _zone.is_foreground(c):
			continue
		for k in (_rng.randi_range(1, 2) if tall else _rng.randi_range(3, 6)):
			_sprout(kind, c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 2.6))
	for _attempt in 900:
		var p: Vector2 = _zone.scatter_point(_zone.pond_radii.x + 5.0)
		var d: float = _zone.pond_sdf(p)
		if d > 0.1 and d < 2.4:
			_sprout("herbes_2" if d < 1.6 else "herbes_0", p)
	var field := NearField.new()
	field.name = "SousBois"
	add_child(field)
	field.setup(_plants)
	counts["plantes"] = field.count
	_plants.clear()


## Sème `id` en `p` si la place est libre (ni chemin, ni obstacle, ni sol nu d'une cour).
func _sprout(id: String, p: Vector2) -> void:
	# Les ronces et les arbustes s'étalent : ils restent plus loin des cours et des feux.
	var wide: bool = id.begins_with("ronce") or id.begins_with("arbuste") or id == "jeune_sapin"
	if _zone.path_distance(p) < (1.7 if wide else 1.15) or _zone.is_blocked_at(p) or _zone.is_bare(p, 1.2 if wide else 0.2):
		return
	_plant(id, p)
