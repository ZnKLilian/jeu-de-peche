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
## Nombre d'éléments posés, par sorte (vérifié par les tests).
var counts: Dictionary = {}

var _zone: PondZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _b: LowPolyMesh                       # décor fixe du lieu en cours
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

func _box(t: Transform3D, at: Vector3, size: Vector3, color: Color, bevel: float = 0.04) -> void:
	LowPolyShapes.beveled_box(_b, t * Transform3D(Basis.IDENTITY, at), size, bevel, color, _rng, 0.04)


func _tilted(t: Transform3D, basis: Basis, at: Vector3, size: Vector3, color: Color, bevel: float = 0.04) -> void:
	LowPolyShapes.beveled_box(_b, t * Transform3D(basis, at), size, bevel, color, _rng, 0.04)


func _stick(t: Transform3D, a: Vector3, c: Vector3, r0: float, r1: float, color: Color) -> void:
	LowPolyShapes.limb(_b, t * a, t * c, r0, r1, 5, color, _rng, 0.04)


## Repère d'un élément du lieu `site` : en `at` (local), -Z tourné vers `look` (local).
func _sub(site: Transform3D, at: Vector2, look: Vector2) -> Transform3D:
	var to: Vector2 = look - at
	var yaw: float = atan2(-to.x, -to.y)
	return site * Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0.0, at.y))


func _sub_yaw(site: Transform3D, at: Vector2, yaw: float) -> Transform3D:
	return site * Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0.0, at.y))


func _flush(shadows: bool = true) -> void:
	LowPolyShapes.make_instance(self, _b.commit(LowPolyShapes.MASONRY), Transform3D.IDENTITY, shadows)
	_b = LowPolyMesh.new()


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


## Pyramide à base carrée (flèche, toit de clocher, toit de puits).
func _pyramid(t: Transform3D, base: Vector3, half: float, height: float, color: Color) -> void:
	var apex: Vector3 = t * (base + Vector3(0.0, height, 0.0))
	var c: Vector3 = t * (base + Vector3(0.0, height * 0.3, 0.0))
	var corners: Array[Vector3] = [Vector3(-half, 0.0, -half), Vector3(half, 0.0, -half), Vector3(half, 0.0, half),
		Vector3(-half, 0.0, half)]
	for i in 4:
		_b.tri_c(t * (base + corners[i]), t * (base + corners[(i + 1) % 4]), apex, LowPolyShapes.shade(color, _rng, 0.04), c)


## Toit à deux pentes (faîtage le long de X), en rangs ; `holes` : rangs manquants côté +Z (toit crevé).
func _roof(t: Transform3D, hw: float, hd: float, wall_top: float, rise: float, color: Color, thick: float,
		gable: Color, holes: Array[int] = []) -> void:
	var ridge := Vector3(0.0, wall_top + rise, 0.0)
	var a: float = atan2(rise, hd)
	var run: float = (hd + 0.5) / cos(a)
	var rows: int = 5
	for sz: float in [-1.0, 1.0]:
		var down := Vector3(0.0, -sin(a), sz * cos(a))
		var up := Vector3(0.0, cos(a), sz * sin(a))
		var basis := Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))
		for k in rows:
			if sz > 0.0 and holes.has(k):
				# Chevrons à nu dans le trou.
				for x: float in [-hw * 0.6, -hw * 0.1, hw * 0.45]:
					_stick(t, ridge + Vector3(x, -0.1, 0.0), ridge + down * run * 0.95 + Vector3(x, -0.1, 0.0), 0.06, 0.05,
						_pal.hamlet_timber)
				continue
			var mid: Vector3 = ridge + down * run * (k + 0.5) / rows + up * (thick * 0.5)
			LowPolyShapes.beveled_box(_b, t * Transform3D(basis, mid), Vector3(hw * 2.0 + 0.8, thick, run / rows + 0.12),
				thick * 0.3, color.lightened(0.04) if k % 2 == 0 else color.darkened(0.06), _rng, 0.05)
	_box(t, ridge + Vector3(0.0, thick * 0.9, 0.0), Vector3(hw * 2.0 + 0.9, thick * 1.1, 0.34), color.darkened(0.18), 0.06)
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * hw
		_b.tri(t * Vector3(x, wall_top, -hd), t * Vector3(x, wall_top, hd), t * Vector3(x, ridge.y, 0.0),
			gable, t.basis.x * sx)
		perches.append(t * Vector3(sx * (hw + 0.2), ridge.y + thick * 1.4, 0.0))


## Fenêtre à volets (dans le plan XY de `t`, tournée vers -Z) ; `glow` : vitre éclairée ajoutée à ce maillage.
func _window(t: Transform3D, size: Vector2, glow: LowPolyMesh) -> void:
	_box(t, Vector3.ZERO, Vector3(size.x + 0.18, size.y + 0.18, 0.1), _pal.hamlet_timber, 0.02)
	if glow != null:
		LowPolyShapes.beveled_box(glow, t * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.06)),
			Vector3(size.x, size.y, 0.05), 0.01, _pal.hamlet_window)
	else:
		_box(t, Vector3(0.0, 0.0, -0.06), Vector3(size.x, size.y, 0.05), _pal.folk_robe, 0.01)
	_box(t, Vector3(0.0, 0.0, -0.08), Vector3(0.05, size.y, 0.04), _pal.hamlet_timber, 0.01)
	_box(t, Vector3(0.0, 0.0, -0.08), Vector3(size.x, 0.05, 0.04), _pal.hamlet_timber, 0.01)
	# Un volet fermé de travers, l'autre qui pend à un seul gond.
	_tilted(t, Basis(Vector3.BACK, 0.05), Vector3(-size.x * 0.5 - 0.2, 0.0, -0.06), Vector3(0.36, size.y + 0.1, 0.05),
		_pal.hamlet_timber.lightened(0.1), 0.02)
	_tilted(t, Basis(Vector3.BACK, -0.42), Vector3(size.x * 0.5 + 0.28, -0.12, -0.1), Vector3(0.36, size.y + 0.1, 0.05),
		_pal.hamlet_timber.lightened(0.06), 0.02)


## Fenêtre éclairée : matériau propre (pour s'éteindre seule) et petite lumière derrière la vitre.
func _lit_window(t: Transform3D, size: Vector2) -> void:
	var glow := LowPolyMesh.new()
	_window(t, size, glow)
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

## Maison de torchis à colombages et au chaume pourri ; -Z : façade (porte). `ruined` : mur écroulé, toit crevé.
func _house(t: Transform3D, w: float, d: float, wall_h: float, ruined: bool, lit: bool) -> void:
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var base: float = 0.25
	var top: float = base + wall_h
	var plaster: Color = _pal.hamlet_plaster
	var timber: Color = _pal.hamlet_timber
	_box(t, Vector3(0.0, -0.15, 0.0), Vector3(w + 0.3, 0.8, d + 0.3), _pal.hamlet_stone, 0.1)
	for sz: float in [-1.0, 1.0]:
		_box(t, Vector3(0.0, base + wall_h * 0.5, sz * hd), Vector3(w, wall_h, 0.22), plaster.darkened(0.05 if sz > 0.0 else 0.0), 0.03)
	_box(t, Vector3(-hw, base + wall_h * 0.5, 0.0), Vector3(0.22, wall_h, d), plaster.darkened(0.08), 0.03)
	if ruined:
		# Pignon droit effondré : un pan de mur bas et des gravats.
		_box(t, Vector3(hw, base + 0.55, -hd * 0.3), Vector3(0.22, 1.1, d * 0.7), plaster.darkened(0.12), 0.05)
		for k in 7:
			LowPolyShapes.blob(_b, t * Vector3(hw + _rng.randf_range(0.1, 1.4), 0.1, _rng.randf_range(-hd, hd)),
				Vector3(0.3, 0.16, 0.25) * _rng.randf_range(0.6, 1.3), 0, plaster.darkened(0.2), _rng, 0.2)
		_stick(t, Vector3(hw - 0.2, top, -hd), Vector3(hw + 1.1, 0.0, hd * 0.6), 0.09, 0.08, timber)
	else:
		_box(t, Vector3(hw, base + wall_h * 0.5, 0.0), Vector3(0.22, wall_h, d), plaster.darkened(0.08), 0.03)
	# Colombages : poteaux d'angle, sablières, écharpes en façade.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			if ruined and sx > 0.0 and sz > 0.0:
				continue
			_box(t, Vector3(sx * hw, base + wall_h * 0.5, sz * hd), Vector3(0.22, wall_h + 0.05, 0.22), timber, 0.03)
	for sz: float in [-1.0, 1.0]:
		_box(t, Vector3(0.0, top - 0.06, sz * (hd + 0.04)), Vector3(w + 0.1, 0.16, 0.16), timber, 0.03)
		_box(t, Vector3(0.0, base + wall_h * 0.48, sz * (hd + 0.04)), Vector3(w, 0.11, 0.1), timber, 0.02)
	for sx: float in [-1.0, 1.0]:
		var ang: float = atan2(wall_h * 0.48, hw * 0.55) * sx
		_tilted(t, Basis(Vector3.BACK, ang), Vector3(sx * hw * 0.62, base + wall_h * 0.25, -hd - 0.06),
			Vector3(sqrt(pow(hw * 0.55, 2.0) + pow(wall_h * 0.48, 2.0)), 0.1, 0.08), timber, 0.02)
	# Porte (arrachée si la maison est en ruine) et fenêtres.
	var door_x: float = -hw * 0.38
	_box(t, Vector3(door_x, base + 0.95, -hd - 0.08), Vector3(1.05, 1.95, 0.1), timber, 0.02)
	if ruined:
		_box(t, Vector3(door_x, base + 0.9, -hd - 0.1), Vector3(0.85, 1.8, 0.06), _pal.folk_robe, 0.01)
		_tilted(t, Basis(Vector3.RIGHT, -1.45), Vector3(door_x + 0.3, 0.12, -hd - 1.0), Vector3(0.85, 1.8, 0.07),
			timber.lightened(0.12), 0.02)
	else:
		# Porte entrouverte sur le noir.
		_box(t, Vector3(door_x, base + 0.9, -hd - 0.1), Vector3(0.85, 1.8, 0.06), _pal.folk_robe, 0.01)
		_tilted(t, Basis(Vector3.UP, 0.5), Vector3(door_x - 0.25, base + 0.9, -hd - 0.3), Vector3(0.8, 1.8, 0.07),
			timber.lightened(0.14), 0.02)
	var front := Transform3D(Basis.IDENTITY, Vector3(hw * 0.42, base + wall_h * 0.62, -hd - 0.12))
	if lit:
		_lit_window(t * front, Vector2(0.7, 0.6))
	else:
		_window(t * front, Vector2(0.7, 0.6), null)
	_window(t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-hw - 0.12, base + wall_h * 0.62, 0.0)), Vector2(0.6, 0.55), null)
	# Toit de chaume, cheminée de pierre.
	var holes: Array[int] = []
	if ruined:
		holes = [1, 2]
	_roof(t, hw, hd, top, d * 0.5, _pal.hamlet_thatch, 0.26, plaster.darkened(0.12), holes)
	if not ruined:
		for k in 8:
			_box(t, Vector3(-hw + 0.55, 0.2 + k * 0.62, hd * 0.35), Vector3(0.7, 0.64, 0.7), _pal.hamlet_stone.lightened(0.05 * (k % 2)), 0.08)
	# Chaume qui pend en mèches sous l'avant-toit.
	for k in 10:
		var x: float = _rng.randf_range(-hw, hw)
		var sz: float = -1.0 if k % 2 == 0 else 1.0
		var eave := Vector3(x, top + 0.05, sz * (hd + 0.45))
		_stick(t, eave, eave + Vector3(_rng.randf_range(-0.05, 0.05), -_rng.randf_range(0.3, 0.6), sz * 0.05), 0.03, 0.01,
			_pal.hamlet_thatch.darkened(0.1))
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.15, hd + 0.15))
	var o: Vector3 = t.origin
	_zone.clear_grass(Vector2(o.x, o.z), maxf(hw, hd) + 0.6)
	counts["maisons"] += 1


## Chapelle de pierre : nef, clocher-porche ouvert avec sa cloche, flèche coiffée d'une arête de poisson,
## œil peint au-dessus de la porte, vitraux étroits où brûle une bougie.
func _chapel(t: Transform3D) -> void:
	var stone: Color = _pal.hamlet_stone
	var hw: float = 2.4
	var hd: float = 3.6
	var wall_h: float = 3.4
	_box(t, Vector3(0.0, -0.1, 0.0), Vector3(hw * 2.0 + 0.4, 0.8, hd * 2.0 + 0.4), stone.darkened(0.1), 0.1)
	for sz: float in [-1.0, 1.0]:
		_box(t, Vector3(0.0, wall_h * 0.5, sz * hd), Vector3(hw * 2.0, wall_h, 0.35), stone, 0.06)
	for sx: float in [-1.0, 1.0]:
		_box(t, Vector3(sx * hw, wall_h * 0.5, 0.0), Vector3(0.35, wall_h, hd * 2.0), stone.darkened(0.05), 0.06)
		# Contreforts et vitraux étroits.
		for z: float in [-hd * 0.5, hd * 0.5]:
			_box(t, Vector3(sx * (hw + 0.25), wall_h * 0.35, z), Vector3(0.45, wall_h * 0.7, 0.5), stone.darkened(0.1), 0.08)
		for z: float in [-hd * 0.05]:
			var win := Transform3D(Basis(Vector3.UP, -sx * PI * 0.5), Vector3(sx * (hw + 0.19), wall_h * 0.58, z))
			if sx < 0.0:
				_lit_window(t * win, Vector2(0.35, 1.1))
			else:
				_window(t * win, Vector2(0.35, 1.1), null)
	_roof(t, hw, hd, wall_h, 2.7, _pal.hamlet_slate, 0.16, stone.darkened(0.05))
	# Clocher-porche, devant la nef.
	var tz: float = -hd - 1.0
	var th: float = wall_h + 2.6
	_box(t, Vector3(0.0, th * 0.5, tz), Vector3(2.2, th, 2.1), stone.lightened(0.04), 0.08)
	_box(t, Vector3(0.0, 1.05, tz - 1.08), Vector3(1.0, 2.1, 0.06), _pal.folk_robe, 0.01)
	_tilted(t, Basis(Vector3.UP, -0.7), Vector3(0.62, 1.05, tz - 1.35), Vector3(0.5, 2.0, 0.07), _pal.hamlet_timber.lightened(0.1), 0.02)
	for k in 3:
		_box(t, Vector3(0.0, 0.08 - k * 0.14, tz - 1.25 - k * 0.3), Vector3(1.6, 0.14, 0.3), stone.darkened(0.08 * k), 0.03)
	# Œil peint au-dessus de la porte.
	var eye: Transform3D = t * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.85, tz - 1.08))
	var out: Vector3 = eye.basis * Vector3(0.0, 0.0, -1.0)
	_b.quad(eye * Vector3(-0.42, 0.0, 0.0), eye * Vector3(0.0, 0.2, 0.0), eye * Vector3(0.42, 0.0, 0.0), eye * Vector3(0.0, -0.2, 0.0),
		_pal.folk_paint, out)
	_b.quad(eye * Vector3(-0.05, 0.0, -0.005), eye * Vector3(0.0, 0.17, -0.005), eye * Vector3(0.05, 0.0, -0.005),
		eye * Vector3(0.0, -0.17, -0.005), _pal.folk_robe, out)
	# Beffroi ouvert : quatre piliers, la cloche, puis la flèche.
	var bt: float = th
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(t, Vector3(sx * 0.85, bt + 0.8, tz + sz * 0.8), Vector3(0.3, 1.6, 0.3), stone, 0.05)
	_box(t, Vector3(0.0, bt + 1.68, tz), Vector3(2.3, 0.2, 2.2), stone.darkened(0.06), 0.05)
	_pyramid(t, Vector3(0.0, bt + 1.78, tz), 1.2, 3.4, _pal.hamlet_slate)
	LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.0, -0.5), Vector2(0.42, -0.5), Vector2(0.36, -0.3),
		Vector2(0.24, 0.05), Vector2(0.14, 0.18), Vector2(0.0, 0.2)]), 9, PackedColorArray([_pal.rock.darkened(0.35)]),
		t * Transform3D(Basis.IDENTITY, Vector3(0.0, bt + 1.2, tz)), _rng)
	bell_point = t * Vector3(0.0, bt + 1.0, tz)
	# Arête de poisson plantée au sommet, en guise de croix.
	var tip: Vector3 = Vector3(0.0, bt + 5.15, tz)
	_stick(t, tip, tip + Vector3(0.0, 1.0, 0.0), 0.04, 0.03, _pal.folk_bone)
	for k in 4:
		var y: float = tip.y + 0.25 + 0.18 * k
		var reach: float = 0.32 - 0.06 * k
		for s: float in [-1.0, 1.0]:
			_stick(t, Vector3(0.0, y, tz), Vector3(s * reach, y - 0.1, tz), 0.018, 0.01, _pal.folk_bone)
	perches.append(t * (tip + Vector3(0.0, 1.05, 0.0)))
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.5, hd + 0.2))
	_block_rect(t, Vector3(0.0, 0.0, tz), Vector2(1.15, 1.1))
	var o: Vector3 = t.origin
	_zone.clear_grass(Vector2(o.x, o.z), hd + 1.0)
	counts["chapelle"] += 1


## Grange de planches noires : porte à deux battants dont un arraché, lucarne du fenil où pend une corde.
func _barn(t: Transform3D) -> void:
	var hw: float = 4.0
	var hd: float = 3.0
	var wall_h: float = 3.3
	var board: Color = _pal.hamlet_timber.lightened(0.12)
	_box(t, Vector3(0.0, -0.1, 0.0), Vector3(hw * 2.0 + 0.3, 0.5, hd * 2.0 + 0.3), _pal.hamlet_stone.darkened(0.1), 0.08)
	for sz: float in [-1.0, 1.0]:
		_box(t, Vector3(0.0, wall_h * 0.5, sz * hd), Vector3(hw * 2.0, wall_h, 0.18), board, 0.02)
	for sx: float in [-1.0, 1.0]:
		_box(t, Vector3(sx * hw, wall_h * 0.5, 0.0), Vector3(0.18, wall_h, hd * 2.0), board.darkened(0.06), 0.02)
	# Couvre-joints verticaux, tous un peu de travers.
	for k in 13:
		var x: float = -hw + 0.3 + k * (hw * 2.0 - 0.6) / 12.0
		for sz: float in [-1.0, 1.0]:
			_tilted(t, Basis(Vector3.BACK, _rng.randf_range(-0.03, 0.03)), Vector3(x, wall_h * 0.5, sz * (hd + 0.1)),
				Vector3(0.1, wall_h - 0.1, 0.05), board.darkened(0.15), 0.01)
	# Grande porte : un battant ouvert sur le noir, l'autre tombé dans l'herbe.
	_box(t, Vector3(0.0, 1.35, -hd - 0.1), Vector3(2.6, 2.7, 0.05), _pal.folk_robe, 0.01)
	_tilted(t, Basis(Vector3.UP, -1.1), Vector3(-1.75, 1.35, -hd - 0.62), Vector3(1.3, 2.6, 0.1), board.lightened(0.08), 0.02)
	_tilted(t, Basis(Vector3.RIGHT, -1.5) * Basis(Vector3.UP, 0.25), Vector3(1.0, 0.08, -hd - 1.6), Vector3(1.3, 2.6, 0.1),
		board.lightened(0.04), 0.02)
	var holes: Array[int] = [3]
	_roof(t, hw, hd, wall_h, 2.9, _pal.hamlet_slate.lerp(_pal.hamlet_thatch, 0.3), 0.18, board.darkened(0.08), holes)
	# Lucarne du fenil et corde qui pend.
	_box(t, Vector3(0.0, wall_h + 1.0, -hd - 0.12), Vector3(1.1, 1.0, 0.05), _pal.folk_robe, 0.01)
	_stick(t, Vector3(0.0, wall_h + 2.1, -hd - 0.7), Vector3(0.0, wall_h + 2.1, -hd + 0.2), 0.07, 0.07, _pal.hamlet_timber)
	_stick(t, Vector3(0.0, wall_h + 2.05, -hd - 0.65), Vector3(0.05, 0.9, -hd - 0.7), 0.02, 0.02, _pal.folk_rope)
	# Bottes de foin gâté devant la porte.
	for k in 3:
		_tilted(t, Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)), Vector3(2.6 + 0.4 * k, 0.28 + 0.52 * float(k == 2), -hd - 1.1 - 0.9 * float(k % 2)),
			Vector3(1.1, 0.5, 0.65), _pal.hamlet_thatch.darkened(0.05 * k), 0.08)
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.15, hd + 0.15))
	var o: Vector3 = t.origin
	_zone.clear_grass(Vector2(o.x, o.z), hw + 0.6)
	counts["grange"] += 1


## Puits de pierre, toit de planches, manivelle, seau au bout de sa corde.
func _well(t: Transform3D) -> void:
	LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.95, -0.2), Vector2(0.98, 0.45), Vector2(0.95, 0.85), Vector2(0.72, 0.88),
		Vector2(0.7, 0.3)]), 10, PackedColorArray([_pal.hamlet_stone]), t, _rng, 0.06)
	LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.71, 0.3), Vector2(0.0, 0.3)]), 10, PackedColorArray([_pal.folk_robe]),
		t, null, 0.0)
	for sx: float in [-1.0, 1.0]:
		_box(t, Vector3(sx * 0.85, 1.25, 0.0), Vector3(0.14, 2.0, 0.14), _pal.hamlet_timber, 0.02)
	_stick(t, Vector3(-0.95, 1.65, 0.0), Vector3(0.95, 1.65, 0.0), 0.05, 0.05, _pal.hamlet_timber.lightened(0.1))
	_stick(t, Vector3(0.95, 1.65, 0.0), Vector3(1.15, 1.45, 0.0), 0.025, 0.025, _pal.rock.darkened(0.3))
	_stick(t, Vector3(0.1, 1.6, 0.0), Vector3(0.12, 0.95, 0.0), 0.012, 0.012, _pal.folk_rope)
	LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.16, 0.25), Vector2(0.14, 0.27)]), 7,
		PackedColorArray([_pal.hamlet_timber.lightened(0.15)]), t * Transform3D(Basis.IDENTITY, Vector3(0.12, 0.7, 0.0)), _rng)
	for sz: float in [-1.0, 1.0]:
		_tilted(t, Basis(Vector3.RIGHT, sz * 0.75), Vector3(0.0, 2.38, sz * 0.38), Vector3(2.1, 0.07, 1.05),
			_pal.hamlet_timber.lightened(0.08), 0.02)
	_zone.block(Vector2(t.origin.x, t.origin.z), 1.05)
	perches.append(t * Vector3(0.0, 2.75, 0.0))


## Charrette à bras ; `broken` : renversée, une roue à plat dans l'herbe.
func _cart(t: Transform3D, broken: bool) -> void:
	var wood: Color = _pal.hamlet_timber.lightened(0.16)
	var bed: Transform3D = t
	if broken:
		bed = t * Transform3D(Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, 0.12), Vector3(0.0, -0.15, 0.0))
	_box(bed, Vector3(0.0, 0.7, 0.0), Vector3(1.3, 0.1, 2.1), wood, 0.02)
	for sx: float in [-1.0, 1.0]:
		_box(bed, Vector3(sx * 0.62, 0.92, 0.0), Vector3(0.07, 0.38, 2.1), wood.darkened(0.08), 0.02)
		_stick(bed, Vector3(sx * 0.4, 0.68, 1.0), Vector3(sx * 0.35, 0.45, 2.4), 0.04, 0.035, wood)
	var axle := Basis(Vector3.BACK, PI * 0.5)
	var wheel := PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.55, -0.05), Vector2(0.55, 0.05), Vector2(0.0, 0.05)])
	LowPolyShapes.lathe(_b, wheel, 10, PackedColorArray([wood.darkened(0.1)]), bed * Transform3D(axle, Vector3(-0.75, 0.55, -0.2)), _rng)
	if broken:
		LowPolyShapes.lathe(_b, wheel, 10, PackedColorArray([wood.darkened(0.12)]), t * Transform3D(Basis.IDENTITY, Vector3(1.6, 0.06, 0.6)), _rng)
	else:
		LowPolyShapes.lathe(_b, wheel, 10, PackedColorArray([wood.darkened(0.1)]), bed * Transform3D(axle, Vector3(0.75, 0.55, -0.2)), _rng)
	_block_rect(t, Vector3.ZERO, Vector2(0.75, 1.1), 0.4)
	counts["charrettes"] += 1


## Meule de foin qui pourrit, fourche plantée dedans.
func _haystack(t: Transform3D) -> void:
	var hay: Color = _pal.hamlet_thatch
	LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(1.3, -0.2), Vector2(1.35, 0.6), Vector2(1.1, 1.5), Vector2(0.55, 2.2),
		Vector2(0.0, 2.45)]), 9, PackedColorArray([hay, hay.darkened(0.05), hay.darkened(0.1), hay.darkened(0.15)]), t, _rng, 0.06)
	_stick(t, Vector3(0.0, 2.3, 0.0), Vector3(0.0, 2.9, 0.0), 0.05, 0.04, _pal.hamlet_timber)
	_stick(t, Vector3(0.7, 1.6, -0.6), Vector3(1.4, 2.9, -1.1), 0.025, 0.025, _pal.hamlet_timber.lightened(0.2))
	for k in 3:
		_stick(t, Vector3(0.7, 1.6, -0.6), Vector3(0.6 + 0.08 * k, 1.1, -0.45 - 0.08 * k), 0.012, 0.008, _pal.rock.darkened(0.3))
	_zone.block(Vector2(t.origin.x, t.origin.z), 1.3)
	counts["meules"] += 1


## Tas de bûches sous un bout d'auvent.
func _woodpile(t: Transform3D) -> void:
	var wood: Color = _pal.hamlet_timber.lightened(0.22)
	for row in 4:
		for k in 6 - row:
			var at := Vector3(-0.65 + k * 0.26 + row * 0.13, 0.13 + row * 0.22, 0.0)
			_stick(t, at - Vector3(0.0, 0.0, 0.45), at + Vector3(0.0, 0.0, 0.45), 0.12, 0.12, wood.darkened(0.05 * ((row + k) % 3)))
	_stick(t, Vector3(1.0, 0.3, 0.2), Vector3(1.05, 0.75, 0.25), 0.025, 0.02, _pal.hamlet_timber)
	_tilted(t, Basis(Vector3.BACK, 0.2), Vector3(1.05, 0.78, 0.25), Vector3(0.3, 0.12, 0.05), _pal.rock.darkened(0.3), 0.01)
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
		LowPolyShapes.limb(_b, foot - Vector3(0.0, 0.2, 0.0), foot + lean * 1.1, 0.07, 0.055, 5, _pal.hamlet_timber.lightened(0.12), _rng, 0.05)
		_zone.block(p, 0.25)
		if prev.is_finite() and _rng.randf() < 0.78:
			for h: float in [0.45, 0.85]:
				if _rng.randf() < 0.85:
					var j := Vector3(0.0, _rng.randf_range(-0.08, 0.08), 0.0)
					LowPolyShapes.limb(_b, prev + Vector3.UP * h + j, foot + Vector3.UP * h - j, 0.04, 0.04, 5,
						_pal.hamlet_timber.lightened(0.2), _rng, 0.05)
			_block_line(prev, foot, 0.28)
		if _rng.randf() < 0.25:
			perches.append(foot + lean * 1.15)
		prev = foot


## Croix de bois ou stèle de pierre penchées, petit tertre de terre.
func _grave(t: Transform3D, cross: bool, open: bool) -> void:
	var lean := Basis(Vector3.BACK, _rng.randf_range(-0.18, 0.18)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
	if cross:
		_tilted(t, lean, Vector3(0.0, 0.6, 0.0), Vector3(0.12, 1.5, 0.1), _pal.hamlet_timber.lightened(0.15), 0.02)
		_tilted(t, lean, Vector3(0.0, 0.62, 0.0) + lean * Vector3(0.0, 0.45, 0.0), Vector3(0.7, 0.1, 0.09),
			_pal.hamlet_timber.lightened(0.15), 0.02)
		perches.append(t * (Vector3(0.0, 0.6, 0.0) + lean * Vector3(0.0, 0.78, 0.0)))
	else:
		_tilted(t, lean, Vector3(0.0, 0.45, 0.0), Vector3(0.62, 0.95, 0.16), _pal.hamlet_stone.lightened(_rng.randf_range(-0.05, 0.1)), 0.08)
		LowPolyShapes.blob(_b, t * (Vector3(0.0, 0.9, 0.0) + lean * Vector3(0.0, 0.05, 0.0)), Vector3(0.3, 0.16, 0.08), 0,
			_pal.hamlet_stone, _rng, 0.08, 0.03, t.basis * lean)
	if open:
		_box(t, Vector3(0.0, -0.02, 1.15), Vector3(0.95, 0.1, 1.9), _pal.folk_robe, 0.02)
		LowPolyShapes.blob(_b, t * Vector3(0.95, 0.15, 1.1), Vector3(0.45, 0.32, 0.95), 0, _pal.hamlet_soil, _rng, 0.15)
		_stick(t, Vector3(0.9, 0.2, 0.6), Vector3(1.05, 1.3, 0.4), 0.025, 0.025, _pal.hamlet_timber.lightened(0.2))
		_tilted(t, Basis.IDENTITY, Vector3(0.88, 0.16, 0.62), Vector3(0.22, 0.3, 0.04), _pal.rock.darkened(0.3), 0.01)
	else:
		LowPolyShapes.blob(_b, t * Vector3(0.0, 0.0, 1.0), Vector3(0.45, 0.14, 0.85), 0, _pal.hamlet_soil, _rng, 0.12)
	_zone.block(Vector2(t.origin.x, t.origin.z), 0.32)
	counts["tombes"] += 1


## Linge gris et déchiré sur une corde entre deux perches.
func _laundry(a: Vector3, c: Vector3) -> void:
	for p: Vector3 in [a, c]:
		LowPolyShapes.limb(_b, p - Vector3(0.0, 0.2, 0.0), p + Vector3(0.0, 2.0, 0.0), 0.05, 0.04, 5, _pal.hamlet_timber, _rng)
		_zone.block(Vector2(p.x, p.z), 0.2)
	var top_a: Vector3 = a + Vector3(0.0, 1.95, 0.0)
	var top_c: Vector3 = c + Vector3(0.0, 1.95, 0.0)
	LowPolyShapes.limb(_b, top_a, top_c, 0.01, 0.01, 3, _pal.folk_rope)
	var along: Vector3 = (top_c - top_a)
	var side: Vector3 = along.cross(Vector3.UP).normalized()
	for k in 4:
		var f0: float = 0.12 + k * 0.21
		var f1: float = f0 + 0.15
		var p0: Vector3 = top_a.lerp(top_c, f0) - Vector3(0.0, 0.08 * sin(f0 * PI), 0.0)
		var p1: Vector3 = top_a.lerp(top_c, f1) - Vector3(0.0, 0.08 * sin(f1 * PI), 0.0)
		var drop: float = _rng.randf_range(0.6, 1.1)
		var cloth: Color = _pal.hamlet_plaster.lerp(_pal.folk_sack, _rng.randf()).darkened(0.1)
		var lo0: Vector3 = p0 + Vector3(0.0, -drop, 0.0) + side * 0.05
		var lo1: Vector3 = p1 + Vector3(0.0, -drop * _rng.randf_range(0.6, 0.9), 0.0) + side * 0.08
		_b.double_tri(p0, p1, lo1, cloth, side, 0.005)
		_b.double_tri(p0, lo1, lo0, cloth.darkened(0.05), side, 0.005)


# --- Lieux ---------------------------------------------------------------------------

## Hameau : quatre maisons autour d'une place, la chapelle au fond, le puits au milieu.
func _build_hamlet(site: Transform3D) -> void:
	_b = LowPolyMesh.new()
	var center := Vector2.ZERO
	_house(_sub(site, Vector2(-8.5, -1.5), center), 5.0, 4.0, 2.4, false, true)
	_house(_sub(site, Vector2(8.5, -0.5), center), 5.5, 4.2, 2.5, true, false)
	_house(_sub(site, Vector2(-7.5, 7.0), center), 4.6, 4.0, 2.3, false, false)
	_house(_sub(site, Vector2(7.5, 7.5), center), 5.0, 4.0, 2.4, false, true)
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
	_flush()


## Ferme : grange au fond, maison sur le côté, champ de sillons morts gardé par deux épouvantails.
func _build_farm(site: Transform3D) -> void:
	_b = LowPolyMesh.new()
	_barn(_sub_yaw(site, Vector2(-1.0, 7.0), 0.0))
	_house(_sub(site, Vector2(-9.0, 0.5), Vector2.ZERO), 5.0, 4.0, 2.4, false, true)
	_haystack(_sub_yaw(site, Vector2(-7.0, -7.0), 0.0))
	_haystack(_sub_yaw(site, Vector2(-10.0, -4.0), 1.0))
	_woodpile(_sub_yaw(site, Vector2(-10.5, 5.6), PI * 0.5))
	_cart(_sub_yaw(site, Vector2(5.6, 3.0), 1.2), false)
	# Champ : sillons de terre, chaumes morts.
	var lo := Vector2(3.0, -10.0)
	var hi := Vector2(11.5, -1.5)
	for k in 8:
		var x: float = lerpf(lo.x + 0.4, hi.x - 0.4, k / 7.0)
		_tilted(site, Basis.IDENTITY, Vector3(x, 0.02, (lo.y + hi.y) * 0.5), Vector3(0.55, 0.22, hi.y - lo.y - 0.6),
			_pal.hamlet_soil.lightened(0.04 * (k % 2)), 0.08)
		for s in 7:
			var z: float = _rng.randf_range(lo.y + 0.5, hi.y - 0.5)
			var foot: Vector3 = site * Vector3(x + _rng.randf_range(-0.15, 0.15), 0.1, z)
			LowPolyShapes.limb(_b, foot, foot + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(0.4, 0.8), _rng.randf_range(-0.2, 0.2)),
				0.015, 0.006, 3, _pal.hamlet_thatch.darkened(0.15), _rng)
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
	_flush()


## Cimetière : muret rond écroulé par endroits, rangs de tombes, ossuaire au fond, arbre mort.
func _build_cemetery(site: Transform3D) -> void:
	_b = LowPolyMesh.new()
	var stone: Color = _pal.hamlet_stone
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
		var span: float = p0.distance_to(p1) + 0.1
		var basis := Basis(Vector3.UP, atan2(-(p1 - p0).z, (p1 - p0).x))
		LowPolyShapes.beveled_box(_b, Transform3D(basis, (p0 + p1) * 0.5 + Vector3(0.0, h * 0.5 - 0.1, 0.0)), Vector3(span, h, 0.45),
			0.08, stone.darkened(_rng.randf_range(0.0, 0.12)), _rng, 0.05)
		_block_line(p0, p1, 0.35)
	for sx: float in [-1.0, 1.0]:
		var post: Vector3 = Vector3(sx * 1.3, 0.0, -r)
		_box(site, post + Vector3(0.0, 0.8, 0.0), Vector3(0.5, 1.6, 0.5), stone.lightened(0.05), 0.06)
		_zone.block(Vector2((site * post).x, (site * post).z), 0.4)
		perches.append(site * (post + Vector3(0.0, 1.65, 0.0)))
	# Arche de fer au-dessus du portail.
	for k in 6:
		var a0: float = PI * k / 6.0
		var a1: float = PI * (k + 1) / 6.0
		_stick(site, Vector3(cos(a0) * 1.3, 1.6 + sin(a0) * 0.8, -r), Vector3(cos(a1) * 1.3, 1.6 + sin(a1) * 0.8, -r), 0.03, 0.03,
			_pal.rock.darkened(0.35))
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
	_box(crypt, Vector3(0.0, 0.9, 0.0), Vector3(3.0, 1.9, 2.2), stone.lightened(0.03), 0.08)
	_roof(crypt, 1.5, 1.1, 1.85, 0.9, _pal.hamlet_slate, 0.14, stone)
	_box(crypt, Vector3(0.0, 0.75, -1.12), Vector3(0.9, 1.5, 0.05), _pal.folk_robe, 0.01)
	_tilted(crypt, Basis(Vector3.UP, 0.6), Vector3(-0.6, 0.75, -1.35), Vector3(0.45, 1.45, 0.05), _pal.rock.darkened(0.35), 0.01)
	for k in 5:
		LowPolyShapes.blob(_b, crypt * Vector3(-0.9 + 0.4 * k, 0.12, -1.4 - 0.15 * (k % 2)), Vector3(0.09, 0.08, 0.1), 0,
			_pal.folk_bone, _rng, 0.15)
	_block_rect(crypt, Vector3.ZERO, Vector2(1.6, 1.2))
	_dead_tree(site * Vector3(-5.6, 0.0, 5.4), 1.1)
	effigy_spots.append(_spot(site, Vector2(5.4, 5.2), PI * 1.2))
	_zone.clear_grass(Vector2(site.origin.x, site.origin.z), 6.0)
	_flush()


func _spot(site: Transform3D, at: Vector2, yaw: float) -> Vector4:
	var p: Vector3 = site * Vector3(at.x, 0.0, at.y)
	var y: float = atan2(site.basis.z.x, site.basis.z.z) + yaw
	_zone.reserve(Vector2(p.x, p.z), 1.0)
	_zone.block(Vector2(p.x, p.z), 0.35)
	return Vector4(p.x, p.y, p.z, y)


func _barrel_at(t: Transform3D) -> void:
	var wood: Color = _pal.hamlet_timber.lightened(0.18)
	LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.33, 0.4), Vector2(0.27, 0.8),
		Vector2(0.0, 0.8)]), 9, PackedColorArray([wood, wood.lightened(0.06), wood.lightened(0.06), wood.darkened(0.1)]), t, _rng)
	_zone.block(Vector2(t.origin.x, t.origin.z), 0.35)


# --- Sur toute la carte ----------------------------------------------------------------

## Point libre au hasard entre `near` et `far` mètres de la rive ; Vector2.INF si rien ne convient.
## `path` : au bord du sentier (entre 1,6 et 2,8 m), sinon loin de lui.
func _free(near: float, far: float, radius: float, tall: bool, path: bool = false) -> Vector2:
	# Le long du chemin, la bande permise est étroite : on essaie plus souvent.
	for _attempt in (2400 if path else 400):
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
	_b = LowPolyMesh.new()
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
			_house(Transform3D(Basis(Vector3.UP, yaw), at), 3.4, 2.8, 2.0, true, false)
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
	_flush()


func _face_toward(p: Vector2, target: Vector2) -> float:
	var to: Vector2 = target - p
	return atan2(-to.x, -to.y)


## Cap qui tourne le devant vers le sentier le plus proche (on prend la direction de l'étang, qui y mène).
func _face_path(p: Vector2) -> float:
	return _face_toward(p, _zone.pond_center)


## Arbre mort : tronc tordu et creux, branches nues ; les bouts de branche servent de perchoirs.
func _dead_tree(base: Vector3, s: float) -> void:
	var bark: Color = _pal.dead_bark
	var h: float = _rng.randf_range(4.5, 7.0) * s
	var top: Vector3 = base + Vector3(_rng.randf_range(-0.7, 0.7), h, _rng.randf_range(-0.7, 0.7))
	var mid: Vector3 = base.lerp(top, 0.5) + Vector3(_rng.randf_range(-0.35, 0.35), 0.0, _rng.randf_range(-0.35, 0.35))
	LowPolyShapes.limb(_b, base + Vector3(0.0, -0.3, 0.0), mid, 0.3 * s, 0.19 * s, 7, bark, _rng, 0.05)
	LowPolyShapes.limb(_b, mid, top, 0.19 * s, 0.05 * s, 6, bark.lightened(0.04), _rng, 0.05)
	# Creux noir dans le tronc.
	var face: float = _rng.randf() * TAU
	LowPolyShapes.blob(_b, base + Vector3(cos(face) * 0.27 * s, 0.9 * s, sin(face) * 0.27 * s), Vector3(0.1, 0.22, 0.1) * s, 0,
		_pal.folk_robe, _rng, 0.1)
	for k in 4:
		var a: float = TAU * k / 4.0 + _rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0.0, sin(a))
		LowPolyShapes.limb(_b, base + out * 0.12 * s + Vector3(0.0, 0.25, 0.0), base + out * 0.95 * s + Vector3(0.0, -0.2, 0.0),
			0.13 * s, 0.04 * s, 5, bark.darkened(0.06), _rng)
	var n: int = _rng.randi_range(3, 5)
	for k in n:
		var f: float = _rng.randf_range(0.4, 0.9)
		var start: Vector3 = (base.lerp(mid, f * 2.0)) if f < 0.5 else mid.lerp(top, (f - 0.5) * 2.0)
		var a: float = TAU * k / n + _rng.randf_range(-0.5, 0.5)
		var dir := Vector3(cos(a), _rng.randf_range(0.25, 0.9), sin(a)).normalized()
		_branch(start, dir, _rng.randf_range(1.4, 2.6) * s * (1.15 - f * 0.5), 0.11 * s * (1.0 - f * 0.5), 2, k == 0)
	_zone.block(Vector2(base.x, base.z), 0.4 * s)
	_zone.reserve(Vector2(base.x, base.z), 2.2 * s)
	counts["arbres_morts"] += 1


func _branch(start: Vector3, dir: Vector3, length: float, r: float, depth: int, perch: bool) -> void:
	var end: Vector3 = start + dir * length
	LowPolyShapes.limb(_b, start, end, r, r * 0.45, 5, _pal.dead_bark.lightened(0.03 * depth), _rng)
	if depth == 0 or length < 0.45:
		if perch:
			perches.append(end + Vector3(0.0, 0.04, 0.0))
		return
	for k in 2:
		var nd := (dir + Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.15, 0.7), _rng.randf_range(-0.9, 0.9))).normalized()
		_branch(start.lerp(end, 0.65 + 0.3 * k), nd, length * _rng.randf_range(0.5, 0.7), r * 0.5, depth - 1, perch and k == 0)


## Calvaire au bord du chemin : niche de bois sur un poteau avec une figurine sans visage, ou croix de pierre
## ficelée de cordes, bougies éteintes et fleurs séchées au pied.
func _shrine(at: Vector3, yaw: float, niche: bool) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	if niche:
		_stick(t, Vector3(0.0, -0.3, 0.0), Vector3(0.0, 1.5, 0.0), 0.07, 0.06, _pal.hamlet_timber)
		_box(t, Vector3(0.0, 1.85, 0.0), Vector3(0.6, 0.7, 0.45), _pal.hamlet_timber.lightened(0.1), 0.02)
		_box(t, Vector3(0.0, 1.85, -0.2), Vector3(0.45, 0.55, 0.08), _pal.folk_robe, 0.01)
		LowPolyShapes.blob(_b, t * Vector3(0.0, 1.75, -0.12), Vector3(0.08, 0.15, 0.06), 0, _pal.folk_face, _rng, 0.1)
		LowPolyShapes.blob(_b, t * Vector3(0.0, 1.96, -0.12), Vector3(0.06, 0.07, 0.06), 0, _pal.folk_face, _rng, 0.1)
		for sx: float in [-1.0, 1.0]:
			_tilted(t, Basis(Vector3.BACK, -sx * 0.75), Vector3(sx * 0.2, 2.35, 0.0), Vector3(0.55, 0.05, 0.6), _pal.hamlet_slate, 0.01)
		perches.append(t * Vector3(0.0, 2.55, 0.0))
	else:
		_box(t, Vector3(0.0, 0.2, 0.0), Vector3(0.7, 0.4, 0.7), _pal.hamlet_stone.darkened(0.1), 0.06)
		_box(t, Vector3(0.0, 1.2, 0.0), Vector3(0.22, 1.8, 0.2), _pal.hamlet_stone, 0.04)
		_box(t, Vector3(0.0, 1.7, 0.0), Vector3(0.9, 0.2, 0.18), _pal.hamlet_stone, 0.04)
		for y: float in [0.9, 1.35]:
			LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.14, y), Vector2(0.15, y + 0.03), Vector2(0.14, y + 0.06)]), 6,
				PackedColorArray([_pal.folk_rope]), t)
		perches.append(t * Vector3(0.0, 2.15, 0.0))
	for k in 3:
		var c: Vector3 = t * Vector3(-0.2 + 0.2 * k, 0.0, -0.45)
		LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.03, -0.05), Vector2(0.028, 0.1 + 0.05 * k), Vector2(0.0, 0.11 + 0.05 * k)]), 6,
			PackedColorArray([_pal.folk_wax.darkened(0.25)]), Transform3D(Basis.IDENTITY, c), _rng)
	for k in 4:
		var f: Vector3 = t * Vector3(_rng.randf_range(-0.3, 0.3), 0.0, -0.6)
		LowPolyShapes.limb(_b, f, f + Vector3(_rng.randf_range(-0.15, 0.15), 0.35, _rng.randf_range(-0.15, 0.15)), 0.01, 0.006, 3,
			_pal.hamlet_thatch.darkened(0.2))
	_zone.block(Vector2(at.x, at.z), 0.4)
	_zone.reserve(Vector2(at.x, at.z), 1.0)
	counts["calvaires"] += 1


## Gibet : potence de bois, chaîne et cage de fer où restent des os.
func _gibbet(at: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	var wood: Color = _pal.hamlet_timber
	var iron: Color = _pal.rock.darkened(0.4)
	_stick(t, Vector3(0.0, -0.4, 0.0), Vector3(0.0, 4.2, 0.0), 0.14, 0.11, wood)
	_stick(t, Vector3(0.0, 3.9, 0.0), Vector3(1.6, 3.95, 0.0), 0.09, 0.08, wood)
	_stick(t, Vector3(0.0, 3.0, 0.0), Vector3(0.8, 3.9, 0.0), 0.06, 0.05, wood)
	_stick(t, Vector3(1.45, 3.9, 0.0), Vector3(1.45, 3.1, 0.0), 0.015, 0.015, iron)
	var cage: Transform3D = t * Transform3D(Basis(Vector3.BACK, 0.06), Vector3(1.45, 1.6, 0.0))
	for k in 8:
		var a: float = TAU * k / 8.0
		LowPolyShapes.limb(_b, cage * Vector3(cos(a) * 0.38, 0.0, sin(a) * 0.38), cage * Vector3(cos(a) * 0.3, 1.45, sin(a) * 0.3),
			0.014, 0.014, 3, iron)
	for y: float in [0.0, 0.75, 1.45]:
		LowPolyShapes.lathe(_b, PackedVector2Array([Vector2(0.4 - y * 0.06, y - 0.02), Vector2(0.4 - y * 0.06, y + 0.02)]), 8,
			PackedColorArray([iron]), cage)
	LowPolyShapes.blob(_b, cage * Vector3(0.05, 0.12, 0.0), Vector3(0.09, 0.1, 0.11), 0, _pal.folk_bone, _rng, 0.1)
	for k in 4:
		LowPolyShapes.limb(_b, cage * Vector3(-0.15, 0.05, -0.1 + 0.07 * k), cage * Vector3(0.2, 0.08, -0.15 + 0.1 * k), 0.016, 0.012,
			3, _pal.folk_bone)
	_zone.block(Vector2(at.x, at.z), 0.3)
	var under: Vector3 = t * Vector3(1.45, 0.0, 0.0)
	_zone.block(Vector2(under.x, under.z), 0.5)
	_zone.reserve(Vector2(at.x, at.z), 2.0)
	perches.append(t * Vector3(1.0, 4.05, 0.0))
	counts["gibets"] += 1


## Crâne cornu de bête sur un pieu, un ruban rouge noué dessous.
func _skull_pike(at: Vector3, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	_stick(t, Vector3(0.0, -0.3, 0.0), Vector3(0.0, 1.9, 0.0), 0.05, 0.035, _pal.hamlet_timber)
	LowPolyShapes.blob(_b, t * Vector3(0.0, 2.0, -0.05), Vector3(0.13, 0.12, 0.2), 0, _pal.folk_bone, _rng, 0.08, 0.03, t.basis)
	LowPolyShapes.blob(_b, t * Vector3(0.0, 1.95, -0.25), Vector3(0.07, 0.06, 0.12), 0, _pal.folk_bone.darkened(0.05), _rng, 0.08,
		0.03, t.basis)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(_b, t * Vector3(sx * 0.07, 2.04, -0.2), Vector3(0.03, 0.03, 0.02), 0, _pal.folk_robe)
		var h0: Vector3 = Vector3(sx * 0.1, 2.08, 0.0)
		var h1: Vector3 = Vector3(sx * 0.35, 2.2, 0.08)
		var h2: Vector3 = Vector3(sx * 0.42, 2.45, -0.05)
		_stick(t, h0, h1, 0.035, 0.025, _pal.folk_bone.darkened(0.1))
		_stick(t, h1, h2, 0.025, 0.008, _pal.folk_bone.darkened(0.15))
	_b.double_tri(t * Vector3(0.0, 1.7, 0.0), t * Vector3(0.05, 1.2, -0.03), t * Vector3(0.13, 1.3, 0.02), _pal.folk_cloth,
		t.basis.z, 0.004)
	_zone.block(Vector2(at.x, at.z), 0.2)
	_zone.reserve(Vector2(at.x, at.z), 0.8)
	perches.append(t * Vector3(0.0, 2.15, 0.0))
	counts["cranes"] += 1


## Cairn de pierres plates empilées.
func _cairn(at: Vector3) -> void:
	var y: float = 0.0
	for k in 5:
		var r: float = 0.45 - 0.07 * k
		LowPolyShapes.blob(_b, at + Vector3(_rng.randf_range(-0.05, 0.05), y + r * 0.35, _rng.randf_range(-0.05, 0.05)),
			Vector3(r, r * 0.4, r * 0.9), 0, _pal.hamlet_stone.lightened(_rng.randf_range(-0.05, 0.08)), _rng, 0.12)
		y += r * 0.62
	_zone.block(Vector2(at.x, at.z), 0.45)
	counts["cairns"] += 1
