class_name HamletDecor
extends Node3D
## Zone 1 : ce qu'il reste des gens d'ici, loin du sentier.
## - le hameau abandonné : maisons de torchis au chaume pourri (dont une effondrée), chapelle au clocher
##   ouvert, puits, linge gris qui sèche encore, charrette renversée, palissade ;
## - la ferme : grange à la porte entrouverte, maison, meules qui pourrissent, champ de sillons morts gardé par
##   des épouvantails, clôtures ;
## - le cimetière : muret de pierre écroulé par endroits, croix et stèles penchées, tombe ouverte, ossuaire ;
## - sur toute la carte : arbres morts, calvaires au bord du chemin, cabanes de pêcheurs en ruine, gibets,
##   crânes cornus sur des pieux, tas de bois, charrettes, meules, bouts de clôture, cairns.
## Quelques fenêtres luisent encore ; elles s'éteignent quand on approche et se rallument quand on s'éloigne.
## Les épouvantails du champ et du hameau sont posés par FolkDecor (`effigy_spots`) pour que leurs têtes
## suivent le pêcheur comme les autres ; les corbeaux se posent sur `perches`.

const DEAD_TREES: int = 34
const SHRINES: int = 7
const HUTS: int = 3
const GIBBETS: int = 2
const SKULL_PIKES: int = 7
const WOODPILES: int = 6
const CARTS: int = 3
const HAYSTACKS: int = 5
const FENCES: int = 9
const CAIRNS: int = 6
const LONE_GRAVES: int = 5

## Épouvantails à poser par FolkDecor : x, y, z (pied) et cap (rad).
var effigy_spots: Array[Vector4] = []
## Où les corbeaux peuvent se poser : branches mortes, faîtages, croix, poteaux.
var perches: Array[Vector3] = []
## Cloche de la chapelle (le glas peut en venir).
var bell_point: Vector3 = Vector3.INF
## Pêcheur suivi (fenêtres qui s'éteignent) ; donné par FolkDecor.watch.
var fisher: Node3D
## Maisons posées : { t: repère (façade -Z), w, d, lit, ruin } ; SurroundingsDecor garnit leurs abords.
var houses: Array[Dictionary] = []
## Nombre d'éléments posés, par sorte (vérifié par les tests).
var counts: Dictionary = {}

var _zone: PondZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _batch: DecorBatch                    # éléments répétés du lieu en cours
var _windows: Array[Dictionary] = []      # { mat, light, at: Vector3, level, target, energy, phase }
var _time: float = 0.0


func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 9187
	counts = {"maisons": 0, "chapelle": 0, "grange": 0, "tombes": 0, "arbres_morts": 0, "calvaires": 0,
		"cabanes": 0, "gibets": 0, "cranes": 0, "tas_de_bois": 0, "charrettes": 0, "meules": 0, "clotures": 0,
		"cairns": 0}
	_build_hamlet(zone.hamlet_sites[&"hameau"])
	_build_farm(zone.hamlet_sites[&"ferme"])
	_build_cemetery(zone.hamlet_sites[&"cimetiere"])
	_scatter()


func _process(delta: float) -> void:
	_time += delta
	var fp: Vector3 = fisher.global_position if fisher != null else Vector3.INF
	for w: Dictionary in _windows:
		var at: Vector3 = w["at"]
		var d: float = Vector2(fp.x - at.x, fp.z - at.z).length() if fp.is_finite() else 999.0
		if d < 14.0:
			w["target"] = 0.0
		elif d > 30.0:
			w["target"] = 1.0
		var level: float = float(w["level"])
		var target: float = float(w["target"])
		# On souffle vite ; on rallume lentement, quand on ne regarde plus.
		level = move_toward(level, target, delta * (2.2 if target < level else 0.12))
		w["level"] = level
		var phase: float = float(w["phase"])
		var flicker: float = 0.82 + 0.1 * sin(_time * 7.3 + phase) + 0.08 * sin(_time * 2.9 + phase * 2.0)
		(w["mat"] as StandardMaterial3D).emission_energy_multiplier = float(w["energy"]) * level * flicker
		var lamp: OmniLight3D = w["light"]
		lamp.light_energy = 1.3 * level * flicker
		lamp.visible = level > 0.02


# --- Outils --------------------------------------------------------------------------

## Repère d'un élément du lieu `site` : en `at` (local), -Z tourné vers `look` (local).
func _sub(site: Transform3D, at: Vector2, look: Vector2) -> Transform3D:
	var to: Vector2 = look - at
	var yaw: float = atan2(-to.x, -to.y)
	return site * Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0.0, at.y))


func _sub_yaw(site: Transform3D, at: Vector2, yaw: float) -> Transform3D:
	return site * Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0.0, at.y))


## Bloque un rectangle local (demi-tailles `half`) du repère `t`.
func _block_rect(t: Transform3D, center: Vector3, half: Vector2, radius: float = 0.45) -> void:
	# Pas de 0,6 m : avec des cercles de 0,45 m, aucun trou ne reste entre quatre points voisins.
	var nx: int = maxi(int(ceilf(half.x * 2.0 / 0.6)), 1)
	var nz: int = maxi(int(ceilf(half.y * 2.0 / 0.6)), 1)
	for ix in nx + 1:
		for iz in nz + 1:
			var w: Vector3 = t * (center + Vector3(-half.x + half.x * 2.0 * ix / nx, 0.0, -half.y + half.y * 2.0 * iz / nz))
			_zone.block(Vector2(w.x, w.z), radius)


func _block_line(a: Vector3, c: Vector3, radius: float) -> void:
	var n: int = maxi(int(ceilf(a.distance_to(c) / 0.55)), 1)
	for k in n + 1:
		var p: Vector3 = a.lerp(c, float(k) / n)
		_zone.block(Vector2(p.x, p.z), radius)


## Vitre éclairée (dans le plan XY de `t`, tournée vers -Z) : matériau propre, pour s'éteindre seule, et petite
## lumière devant. L'encadrement et les volets font partie du modèle de la maison.
func _lit_window(t: Transform3D, size: Vector2) -> void:
	var glow := LowPolyMesh.new()
	LowPolyShapes.beveled_box(glow, t, Vector3(size.x, size.y, 0.02), 0.004, _pal.hamlet_window)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.emission_enabled = true
	mat.emission = _pal.hamlet_window
	mat.emission_energy_multiplier = 1.4
	LowPolyShapes.make_instance(self, glow.commit(mat), Transform3D.IDENTITY, false)
	var lamp := OmniLight3D.new()
	lamp.position = t * Vector3(0.0, 0.0, -0.8)
	lamp.light_color = _pal.hamlet_window
	lamp.light_energy = 0.9
	lamp.omni_range = 5.0
	lamp.light_specular = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	add_child(lamp)
	# Halo devant la vitre, côté rue : la fenêtre se voit de loin dans la brume.
	LightHalo.attach(lamp, maxf(size.x, size.y) * 1.6, 0.6, t * Vector3(0.0, 0.0, -0.25))
	_windows.append({"mat": mat, "light": lamp, "at": t.origin, "level": 1.0, "target": 1.0, "energy": 1.4,
		"phase": _rng.randf() * TAU})


# --- Bâtiments -----------------------------------------------------------------------

## Maison d'un autre lieu (SurroundingsDecor) : fenêtre qui s'éteint à l'approche, perchoirs, passage bloqué.
func add_house(t: Transform3D, model: String, w: float, d: float, wall_h: float, lit: bool) -> void:
	_house(t, model, w, d, wall_h, lit)


## Maison de torchis à colombages et au chaume pourri ; -Z : façade (porte). `w`, `d`, `wall_h` : cotes du modèle.
func _house(t: Transform3D, model: String, w: float, d: float, wall_h: float, lit: bool = false) -> void:
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	DecorModels.place(self, model, t)
	if lit:
		_lit_window(t * Transform3D(Basis.IDENTITY, Vector3(hw * 0.42, 0.25 + wall_h * 0.62, -hd - 0.115)), Vector2(0.7, 0.6))
	for sx: float in [-1.0, 1.0]:
		perches.append(t * Vector3(sx * (hw + 0.2), 0.55 + wall_h + hd, 0.0))
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.15, hd + 0.15))
	var o: Vector3 = t.origin
	_zone.clear_grass(Vector2(o.x, o.z), maxf(hw, hd) + 0.6)
	counts["maisons"] += 1
	houses.append({"t": t, "w": w, "d": d, "lit": lit, "ruin": model.contains("ruine")})


## Chapelle de pierre : nef, clocher-porche ouvert avec sa cloche, flèche coiffée d'une arête de poisson,
## œil peint au-dessus de la porte, baies étroites ; derrière celle de gauche brûle une bougie.
func _chapel(t: Transform3D) -> void:
	var hw: float = 2.4
	var hd: float = 3.6
	var tz: float = -hd - 1.0   # clocher-porche, devant la nef
	DecorModels.place(self, "chapelle", t)
	_lit_window(t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-hw - 0.11, 1.97, -0.18)), Vector2(0.35, 1.1))
	bell_point = t * Vector3(0.0, 7.0, tz)
	perches.append(t * Vector3(0.0, 12.2, tz))
	perches.append(t * Vector3(0.0, 6.35, hd + 0.2))
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.5, hd + 0.2))
	_block_rect(t, Vector3(0.0, 0.0, tz), Vector2(1.15, 1.1))
	var o: Vector3 = t.origin
	_zone.clear_grass(Vector2(o.x, o.z), hd + 1.0)
	counts["chapelle"] += 1


## Grange de planches noires : porte à deux battants dont un arraché, lucarne du fenil où pend une corde.
func _barn(t: Transform3D) -> void:
	var hw: float = 4.0
	var hd: float = 3.0
	DecorModels.place(self, "grange", t)
	for sx: float in [-1.0, 1.0]:
		perches.append(t * Vector3(sx * (hw + 0.2), 6.45, 0.0))
	perches.append(t * Vector3(0.0, 5.42, -hd - 1.15))
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.15, hd + 0.15))
	var o: Vector3 = t.origin
	_zone.clear_grass(Vector2(o.x, o.z), hw + 0.6)
	counts["grange"] += 1


## Puits de pierre, toit de bardeaux, manivelle, seau au bout de sa corde.
func _well(t: Transform3D) -> void:
	DecorModels.place(self, "puits", t)
	_zone.block(Vector2(t.origin.x, t.origin.z), 1.05)
	perches.append(t * Vector3(0.0, 2.98, 0.0))


## Charrette à bras ; `broken` : renversée, une roue à plat dans l'herbe.
func _cart(t: Transform3D, broken: bool) -> void:
	DecorModels.place(self, "charrette_renversee" if broken else "charrette", t)
	_block_rect(t, Vector3.ZERO, Vector2(0.75, 1.1), 0.4)
	counts["charrettes"] += 1


## Meule de foin qui pourrit, fourche plantée dedans.
func _haystack(t: Transform3D) -> void:
	DecorModels.place(self, "meule", t)
	_zone.block(Vector2(t.origin.x, t.origin.z), 1.3)
	counts["meules"] += 1


## Tas de bûches entre deux piquets, une hache oubliée à côté.
func _woodpile(t: Transform3D) -> void:
	DecorModels.place(self, "tas_bois", t)
	_block_rect(t, Vector3(0.0, 0.0, 0.0), Vector2(0.8, 0.5), 0.35)
	counts["tas_de_bois"] += 1


## Clôture de `a` à `c` (monde) : poteaux de travers, lisses manquantes, bloque là où il en reste.
func _fence(a: Vector3, c: Vector3) -> void:
	var n: int = maxi(int(ceilf(a.distance_to(c) / 1.8)), 1)
	var prev := Vector3.INF
	for i in n + 1:
		var flat: Vector3 = a.lerp(c, float(i) / n)
		var p := Vector2(flat.x, flat.z)
		var foot := Vector3(p.x, _zone.ground_height(p), p.y)
		var lean := Vector3(_rng.randf_range(-0.12, 0.12), 1.0, _rng.randf_range(-0.12, 0.12))
		_batch.add("cloture_poteau", _leaning(foot, lean))
		_zone.block(p, 0.25)
		if prev.is_finite() and _rng.randf() < 0.78:
			for h: float in [0.45, 0.85]:
				if _rng.randf() < 0.85:
					var j := Vector3(0.0, _rng.randf_range(-0.08, 0.08), 0.0)
					_batch.span("cloture_lisse", prev + Vector3.UP * h + j, foot + Vector3.UP * h - j)
			_block_line(prev, foot, 0.28)
		if _rng.randf() < 0.25:
			perches.append(foot + lean * 1.15)
		prev = foot


## Pied en `at`, dressé vers `up` (un peu de travers), tourné au hasard.
func _leaning(at: Vector3, up: Vector3) -> Transform3D:
	return Transform3D(LowPolyShapes.basis_from_y(up.normalized()) * Basis(Vector3.UP, _rng.randf() * TAU), at)


## Croix de bois ou stèle de pierre penchées, petit tertre de terre ; `open` : fosse ouverte, pelle plantée.
func _grave(t: Transform3D, cross: bool, open: bool) -> void:
	var lean := Basis(Vector3.BACK, _rng.randf_range(-0.09, 0.09)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.05, 0.05))
	var stone: int = _rng.randi() % 2
	if open:
		_batch.add("tombe_ouverte", t)
	elif cross:
		_batch.add("tombe_croix", t * Transform3D(lean, Vector3.ZERO))
		perches.append(t * (lean * Vector3(0.0, 1.38, 0.0)))
	else:
		_batch.add("tombe_stele_%d" % stone, t * Transform3D(lean, Vector3.ZERO))
	_zone.block(Vector2(t.origin.x, t.origin.z), 0.32)
	counts["tombes"] += 1


## Linge gris et déchiré sur une corde entre deux perches.
func _laundry(a: Vector3, c: Vector3) -> void:
	var line: Vector3 = (c - a).normalized()
	for p: Vector3 in [a, c]:
		_batch.add("perche_linge", Transform3D(Basis(line, Vector3.UP, line.cross(Vector3.UP)), p))
		_zone.block(Vector2(p.x, p.z), 0.2)
	var top_a: Vector3 = a + Vector3(0.0, 2.0, 0.0)
	var top_c: Vector3 = c + Vector3(0.0, 2.0, 0.0)
	var at := func(f: float) -> Vector3: return top_a.lerp(top_c, f) - Vector3(0.0, 0.10 * sin(f * PI), 0.0)
	for k in 6:
		_batch.span("corde_linge", at.call(k / 6.0), at.call((k + 1) / 6.0))
	for k in 4:
		_batch.add("haillon_%d" % [0, 2, 1, 0][k], Transform3D(Basis(line, Vector3.UP, line.cross(Vector3.UP)), at.call(0.18 + k * 0.215)))


# --- Lieux ---------------------------------------------------------------------------

## Hameau : quatre maisons autour d'une place, la chapelle au fond, le puits au milieu.
func _build_hamlet(site: Transform3D) -> void:
	_batch = DecorBatch.new()
	var center := Vector2.ZERO
	_house(_sub(site, Vector2(-8.5, -1.5), center), "maison_0", 5.0, 4.0, 2.4, true)
	_house(_sub(site, Vector2(8.5, -0.5), center), "maison_ruine", 5.5, 4.2, 2.5)
	_house(_sub(site, Vector2(-7.5, 7.0), center), "maison_1", 4.6, 4.0, 2.3)
	_house(_sub(site, Vector2(7.5, 7.5), center), "maison_0", 5.0, 4.0, 2.4, true)
	_chapel(_sub_yaw(site, Vector2(0.0, 11.0), 0.0))
	_well(_sub_yaw(site, Vector2(1.8, 2.6), 0.4))
	_cart(_sub(site, Vector2(-3.8, -5.0), Vector2(-1.0, -9.0)), true)
	_woodpile(_sub(site, Vector2(-11.6, -1.0), center))
	_woodpile(_sub(site, Vector2(11.8, 3.8), center))
	_laundry(site * Vector3(2.6, 0.0, -7.6), site * Vector3(5.6, 0.0, -6.4))
	for k in 3:
		_barrel_at(_sub_yaw(site, Vector2(-5.6 + 0.6 * k, -4.2 + 0.3 * k), 0.0))
	# Palissade derrière les maisons, avec des trous.
	for k in 6:
		var a0: float = PI * 0.15 + k * PI * 0.12
		var a1: float = a0 + PI * 0.09
		_fence(site * Vector3(cos(a0) * 16.5, 0.0, sin(a0) * 16.5), site * Vector3(cos(a1) * 16.5, 0.0, sin(a1) * 16.5))
	effigy_spots.append(_spot(site, Vector2(-2.8, 4.2), PI * 0.8))
	_batch.flush(self)


## Ferme : grange au fond, maison sur le côté, champ de sillons morts gardé par deux épouvantails.
func _build_farm(site: Transform3D) -> void:
	_batch = DecorBatch.new()
	_barn(_sub_yaw(site, Vector2(-1.0, 7.0), 0.0))
	_house(_sub(site, Vector2(-9.0, 0.5), Vector2.ZERO), "maison_0", 5.0, 4.0, 2.4, true)
	_haystack(_sub_yaw(site, Vector2(-7.0, -7.0), 0.0))
	_haystack(_sub_yaw(site, Vector2(-10.0, -4.0), 1.0))
	_woodpile(_sub_yaw(site, Vector2(-10.5, 5.6), PI * 0.5))
	_cart(_sub_yaw(site, Vector2(5.6, 3.0), 1.2), false)
	# Champ : sillons de terre, chaumes morts.
	var lo := Vector2(3.0, -10.0)
	var hi := Vector2(11.5, -1.5)
	for k in 8:
		var x: float = lerpf(lo.x + 0.4, hi.x - 0.4, k / 7.0)
		_batch.add("sillon", site * Transform3D(Basis(Vector3.UP, PI * (k % 2)), Vector3(x, 0.0, (lo.y + hi.y) * 0.5)))
	var center3: Vector3 = site * Vector3((lo.x + hi.x) * 0.5, 0.0, (lo.y + hi.y) * 0.5)
	_zone.clear_grass(Vector2(center3.x, center3.z), 4.5)
	# Clôture du champ, ouverte côté chemin.
	var c0: Vector3 = site * Vector3(lo.x - 0.4, 0.0, lo.y - 0.4)
	var c1: Vector3 = site * Vector3(hi.x + 0.4, 0.0, lo.y - 0.4)
	var c2: Vector3 = site * Vector3(hi.x + 0.4, 0.0, hi.y + 0.4)
	var c3: Vector3 = site * Vector3(lo.x - 0.4, 0.0, hi.y + 0.4)
	_fence(c0, c1)
	_fence(c1, c2)
	_fence(c2, c3)
	_fence(c3, site * Vector3(lo.x - 0.4, 0.0, (lo.y + hi.y) * 0.5))
	effigy_spots.append(_spot(site, Vector2(5.0, -7.5), PI * 0.9))
	effigy_spots.append(_spot(site, Vector2(9.8, -3.0), -PI * 0.7))
	_batch.flush(self)


## Cimetière : muret rond écroulé par endroits, rangs de tombes, ossuaire au fond, arbre mort.
func _build_cemetery(site: Transform3D) -> void:
	_batch = DecorBatch.new()
	var r: float = 8.5
	var n: int = 26
	for k in n:
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		var mid: float = (a0 + a1) * 0.5
		# Portail côté chemin (-Z) ; deux brèches.
		if absf(wrapf(mid + PI * 0.5, -PI, PI)) < 0.2 or k == 7 or k == 12:
			continue
		var p0: Vector3 = site * Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1: Vector3 = site * Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		var h: float = _rng.randf_range(0.6, 1.0) if k % 5 != 2 else 0.35
		var over: Vector3 = (p1 - p0).normalized() * 0.05
		_batch.span("muret", p0 - over, p1 + over, 2.2, h / 0.8)
		_block_line(p0, p1, 0.35)
	# Portail : deux piliers et une arche de fer.
	DecorModels.place(self, "portail", site * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -r)))
	for sx: float in [-1.0, 1.0]:
		var post: Vector3 = site * Vector3(sx * 1.3, 0.0, -r)
		_zone.block(Vector2(post.x, post.z), 0.4)
		perches.append(post + Vector3(0.0, 1.98, 0.0))
	# Tombes en rangs irréguliers.
	var open_done: bool = false
	for row in 4:
		for col in 5:
			var x: float = -4.4 + col * 2.2 + _rng.randf_range(-0.3, 0.3)
			var z: float = -4.8 + row * 2.6 + _rng.randf_range(-0.2, 0.2)
			if absf(x) < 1.0:
				continue  # l'allée centrale, jusqu'à l'ossuaire
			if _rng.randf() < 0.15:
				continue
			var open: bool = not open_done and row == 2 and col == 3
			open_done = open_done or open
			_grave(_sub_yaw(site, Vector2(x, z), PI + _rng.randf_range(-0.12, 0.12)), _rng.randf() < 0.5, open)
	# Ossuaire : petite crypte de pierre, porte de fer entrouverte, bougie à l'entrée.
	var crypt: Transform3D = _sub_yaw(site, Vector2(0.0, 6.3), 0.0)
	DecorModels.place(self, "ossuaire", crypt)
	for sx: float in [-1.0, 1.0]:
		perches.append(crypt * Vector3(sx * 1.6, 2.9, 0.0))
	_block_rect(crypt, Vector3.ZERO, Vector2(1.6, 1.2))
	_dead_tree(site * Vector3(-5.6, 0.0, 5.4), 1.1)
	effigy_spots.append(_spot(site, Vector2(5.4, 5.2), PI * 1.2))
	_zone.clear_grass(Vector2(site.origin.x, site.origin.z), 6.0)
	_batch.flush(self)


func _spot(site: Transform3D, at: Vector2, yaw: float) -> Vector4:
	var p: Vector3 = site * Vector3(at.x, 0.0, at.y)
	var y: float = atan2(site.basis.z.x, site.basis.z.z) + yaw
	_zone.reserve(Vector2(p.x, p.z), 1.0)
	_zone.block(Vector2(p.x, p.z), 0.35)
	return Vector4(p.x, p.y, p.z, y)


func _barrel_at(t: Transform3D) -> void:
	_batch.add("tonneau", t)
	_zone.block(Vector2(t.origin.x, t.origin.z), 0.35)


# --- Sur toute la carte ----------------------------------------------------------------

## Point libre au hasard entre `near` et `far` mètres de la rive ; Vector2.INF si rien ne convient.
## `path` : au bord du sentier (entre 1,6 et 2,8 m), sinon loin de lui.
func _free(near: float, far: float, radius: float, tall: bool, path: bool = false) -> Vector2:
	# Le long du chemin ou de la rive, la bande permise est étroite : on essaie plus souvent.
	for _attempt in (2400 if path or far < 20.0 else 400):
		var a: float = _rng.randf() * TAU
		var r: float = sqrt(_rng.randf()) * (PondZone.WALK_RADIUS - 12.0)
		var p: Vector2 = _zone.pond_center + Vector2(cos(a), sin(a)) * r
		var d: float = _zone.pond_sdf(p)
		if d < near or d > far or _zone.ground_height(p) < 0.15 or not _zone.is_free(p, radius):
			continue
		if tall and _zone.is_foreground(p):
			continue
		var pd: float = _zone.path_distance(p)
		if path and (pd < 1.6 or pd > 2.8):
			continue
		if not path and pd < minf(1.2 + radius, 2.95):
			continue
		return p
	return Vector2.INF


func _scatter() -> void:
	_batch = DecorBatch.new()
	for k in DEAD_TREES:
		var p: Vector2 = _free(5.0, 130.0, 2.0, true)
		if p.is_finite():
			_dead_tree(_zone.ground_point(p), _rng.randf_range(0.8, 1.3))
	for k in SHRINES:
		var p: Vector2 = _free(3.0, 60.0, 0.6, true, true)
		if p.is_finite():
			_shrine(_zone.ground_point(p), _face_path(p), k % 2 == 0)
	for k in HUTS:
		var p: Vector2 = _free(4.0, 12.0, 3.2, true)
		if p.is_finite():
			var at: Vector3 = _zone.ground_point(p)
			at.y = maxf(at.y, 0.2)
			var yaw: float = _face_toward(p, _zone.pond_center)
			_house(Transform3D(Basis(Vector3.UP, yaw), at), "cabane_ruine", 3.4, 2.8, 2.0)
			_zone.reserve(p, 3.6)
			counts["cabanes"] += 1
			counts["maisons"] -= 1
	for k in GIBBETS:
		var p: Vector2 = _free(10.0, 70.0, 1.5, true)
		if p.is_finite():
			_gibbet(_zone.ground_point(p), _rng.randf() * TAU)
	for k in SKULL_PIKES:
		var p: Vector2 = _free(4.0, 90.0, 0.6, true)
		if p.is_finite():
			_skull_pike(_zone.ground_point(p), _face_toward(p, _zone.pond_center))
	for k in WOODPILES:
		var p: Vector2 = _free(4.0, 80.0, 1.2, false)
		if p.is_finite():
			_zone.reserve(p, 1.4)
			_woodpile(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), _zone.ground_point(p)))
	for k in CARTS:
		var p: Vector2 = _free(6.0, 90.0, 1.6, false)
		if p.is_finite():
			_zone.reserve(p, 1.8)
			_cart(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), _zone.ground_point(p)), k != 1)
	for k in HAYSTACKS:
		var p: Vector2 = _free(12.0, 100.0, 1.6, true)
		if p.is_finite():
			_zone.reserve(p, 1.8)
			_haystack(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), _zone.ground_point(p)))
	for k in FENCES:
		var p: Vector2 = _free(8.0, 110.0, 3.0, false)
		if p.is_finite():
			var d := Vector2(4.5, 0.0).rotated(_rng.randf() * TAU)
			_zone.reserve(p, 3.2)
			_fence(_zone.ground_point(p - d * 0.5), _zone.ground_point(p + d * 0.5))
			counts["clotures"] += 1
	for k in CAIRNS:
		var p: Vector2 = _free(4.0, 100.0, 0.8, false)
		if p.is_finite():
			_zone.reserve(p, 1.0)
			_cairn(_zone.ground_point(p))
	for k in LONE_GRAVES:
		var p: Vector2 = _free(6.0, 60.0, 1.3, false)
		if p.is_finite():
			_zone.reserve(p, 1.5)
			_grave(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), _zone.ground_point(p)), true, false)
	_batch.flush(self)


func _face_toward(p: Vector2, target: Vector2) -> float:
	var to: Vector2 = target - p
	return atan2(-to.x, -to.y)


## Cap qui tourne le devant vers le sentier le plus proche (on prend la direction de l'étang, qui y mène).
func _face_path(p: Vector2) -> float:
	return _face_toward(p, _zone.pond_center)


## Arbre mort : tronc tordu, branches nues ; les bouts de branche servent de perchoirs.
func _dead_tree(base: Vector3, s: float) -> void:
	var v: int = _rng.randi() % 2
	var k: float = _rng.randf_range(4.5, 7.0) * s / DecorModels.DEAD_TREE_HEIGHT
	var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(lerpf(1.0, k, 0.7), k, lerpf(1.0, k, 0.7))), base)
	LowPolyShapes.make_instance(self, DecorModels.mesh("arbre_mort_%d" % v), t)
	for at: Vector3 in DecorModels.DEAD_TREE_PERCHES[v]:
		perches.append(t * at + Vector3(0.0, 0.04, 0.0))
	_zone.block(Vector2(base.x, base.z), 0.4 * s)
	_zone.reserve(Vector2(base.x, base.z), 2.2 * s)
	counts["arbres_morts"] += 1



## Calvaire au bord du chemin : niche de bois sur un poteau avec une figurine sans visage, ou croix de pierre
## ficelée de cordes, bougies éteintes au pied.
func _shrine(at: Vector3, yaw: float, niche: bool) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	DecorModels.place(self, "calvaire_niche" if niche else "calvaire_croix", t)
	perches.append(t * Vector3(0.0, 2.6 if niche else 2.13, 0.0))
	_zone.block(Vector2(at.x, at.z), 0.4)
	_zone.reserve(Vector2(at.x, at.z), 1.0)
	counts["calvaires"] += 1


## Gibet : potence de bois, chaîne et cage de fer où restent des os.
func _gibbet(at: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	DecorModels.place(self, "gibet", t)
	_zone.block(Vector2(at.x, at.z), 0.3)
	var under: Vector3 = t * Vector3(1.45, 0.0, 0.0)
	_zone.block(Vector2(under.x, under.z), 0.5)
	_zone.reserve(Vector2(at.x, at.z), 2.0)
	perches.append(t * Vector3(1.0, 4.06, 0.0))
	counts["gibets"] += 1


## Crâne cornu de bête sur un pieu, un ruban rouge noué dessous.
func _skull_pike(at: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	DecorModels.place(self, "crane_pieu", t)
	_zone.block(Vector2(at.x, at.z), 0.2)
	_zone.reserve(Vector2(at.x, at.z), 0.8)
	perches.append(t * Vector3(0.0, 2.17, 0.0))
	counts["cranes"] += 1


## Cairn de pierres plates empilées.
func _cairn(at: Vector3) -> void:
	DecorModels.place(self, "cairn", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at))
	_zone.block(Vector2(at.x, at.z), 0.45)
	counts["cairns"] += 1
