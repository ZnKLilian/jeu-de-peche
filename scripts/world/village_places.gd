class_name VillagePlaces
extends Node3D
## Lieux du village autour de la mare (méta-progression, entre deux runs) :
## - l'arbre des talents : un vieux chêne aux trois branches (Pêcheur, Fortune, Marchand, chacune de sa teinte),
##   dont pendent des perles, et un pupitre de pierre à son pied ;
## - le musée de l'Aquapédia : petit pavillon à colonnes, vitrines-aquariums ;
## - l'atelier : appentis ouvert, établi, râtelier de cannes, meule ;
## - le tableau des défis, à l'entrée du ponton ;
## - l'arche du grand ponton et sa cloche : départ des runs.
## La cabane du pêcheur (choix du pêcheur de départ) est construite par PondDecor ; elle figure dans `places`.
## Emplacements : PondZone.village_sites (repères locaux, -Z vers ceux qui arrivent).

## Lieux où l'on parle avec E : { id, name, icon, approach: Vector3, look: Vector3 }.
var places: Array[Dictionary] = []

var _zone: PondZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _glow: LowPolyMesh
var _pearls: LowPolyMesh
var _lamps: Array[OmniLight3D] = []
var _bell: Node3D
var _bell_t: float = -1.0
var _time: float = 0.0
var _lit: float = 0.0
static var _pearl_mat: StandardMaterial3D


func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 4242
	_glow = LowPolyMesh.new()
	_pearls = LowPolyMesh.new()
	_build_talent_tree(zone.village_sites[&"talents"])
	_build_museum(zone.village_sites[&"musee"])
	_build_workshop(zone.village_sites[&"atelier"])
	_build_board(zone.village_sites[&"defis"])
	_build_arch(zone.village_sites[&"depart"])
	LowPolyShapes.make_instance(self, _glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)
	LowPolyShapes.make_instance(self, _pearls.commit(pearl_material(_pal)), Transform3D.IDENTITY, false)
	var porch: Transform3D = zone.cabin_xform
	_add_place(&"cabane", "Cabane du pêcheur", &"home", porch * Vector3(-0.9, 0.0, -4.7), porch.origin)


## Nacre des perles : blanc légèrement rosé, qui luit doucement (davantage la nuit).
static func pearl_material(pal: Palette) -> StandardMaterial3D:
	if _pearl_mat != null:
		return _pearl_mat
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.55
	mat.emission_enabled = true
	mat.emission = pal.panel.lerp(pal.flower_violet, 0.18)
	mat.emission_energy_multiplier = 0.25
	_pearl_mat = mat
	return mat


## Lieu le plus proche de `p` à moins de `reach` mètres de son point d'accès ({} sinon).
func place_near(p: Vector3, reach: float = 1.9) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = reach
	for entry: Dictionary in places:
		var a: Vector3 = entry["approach"]
		var d: float = Vector2(p.x - a.x, p.z - a.z).length()
		if d < best_d:
			best_d = d
			best = entry
	return best


func place(id: StringName) -> Dictionary:
	for p: Dictionary in places:
		if p["id"] == id:
			return p
	return {}


## La cloche du grand ponton sonne : elle se balance quelques secondes.
func ring_bell() -> void:
	_bell_t = 0.0


## Perles et lanternes s'allument à la tombée de la nuit (0 = jour, 1 = nuit).
func set_night(night: float) -> void:
	pearl_material(_pal).emission_energy_multiplier = lerpf(0.25, 1.6, night)
	var lit: float = smoothstep(0.1, 0.8, night)
	_lit = lit
	for lamp: OmniLight3D in _lamps:
		lamp.visible = lit > 0.01
		lamp.light_energy = float(lamp.get_meta(&"energy")) * lit


func _process(delta: float) -> void:
	_time += delta
	if _lit > 0.01:
		for lamp: OmniLight3D in _lamps:
			lamp.light_energy = float(lamp.get_meta(&"energy")) * _lit * PondDecor.lamp_flicker(_time, PondDecor.lamp_seed(lamp))
	if _bell == null or _bell_t < 0.0:
		return
	_bell_t += delta
	var fade: float = exp(-_bell_t * 0.9)
	_bell.rotation.x = sin(_bell_t * 7.5) * 0.45 * fade
	if fade < 0.02:
		_bell_t = -1.0
		_bell.rotation.x = 0.0


# --- Outils ---------------------------------------------------------------------------

func _add_place(id: StringName, label: String, icon: StringName, approach: Vector3, look: Vector3) -> void:
	var a := Vector2(approach.x, approach.z)
	places.append({"id": id, "name": label, "icon": icon,
		"approach": Vector3(a.x, _zone.floor_height(a), a.y), "look": look})


func _box(b: LowPolyMesh, t: Transform3D, at: Vector3, size: Vector3, color: Color, bevel: float = 0.03) -> void:
	LowPolyShapes.beveled_box(b, t * Transform3D(Basis.IDENTITY, at), size, bevel, color, _rng, 0.03)


func _tilted(b: LowPolyMesh, t: Transform3D, basis: Basis, at: Vector3, size: Vector3, color: Color, bevel: float = 0.03) -> void:
	LowPolyShapes.beveled_box(b, t * Transform3D(basis, at), size, bevel, color, _rng, 0.03)


func _done(b: LowPolyMesh) -> void:
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))


func _lamp(at: Vector3, energy: float, reach: float, color: Color) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = 0.0
	lamp.visible = false
	lamp.omni_range = reach
	lamp.light_specular = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 75.0
	lamp.omni_attenuation = 1.6
	lamp.set_meta(&"energy", energy)
	add_child(lamp)
	_lamps.append(lamp)
	LightHalo.attach(lamp, clampf(reach * 0.17, 0.3, 1.3), 0.32)


## Bloque le passage sur un rectangle local (demi-tailles `half`) du repère `t`.
func _block_rect(t: Transform3D, center: Vector3, half: Vector2, step: float = 0.7, radius: float = 0.5) -> void:
	var nx: int = maxi(int(ceilf(half.x * 2.0 / step)), 1)
	var nz: int = maxi(int(ceilf(half.y * 2.0 / step)), 1)
	for ix in nx + 1:
		for iz in nz + 1:
			var w: Vector3 = t * (center + Vector3(-half.x + half.x * 2.0 * ix / nx, 0.0, -half.y + half.y * 2.0 * iz / nz))
			_zone.block(Vector2(w.x, w.z), radius)


func _block_at(t: Transform3D, local: Vector3, radius: float) -> void:
	var w: Vector3 = t * local
	_zone.block(Vector2(w.x, w.z), radius)


## Perle suspendue à un fil sous `hook`.
func _hanging_pearl(b: LowPolyMesh, hook: Vector3, drop: float, r: float) -> void:
	LowPolyShapes.limb(b, hook, hook - Vector3(0.0, drop, 0.0), 0.012, 0.01, 4, _pal.panel.darkened(0.25))
	LowPolyShapes.blob(_pearls, hook - Vector3(0.0, drop + r, 0.0), Vector3.ONE * r, 1,
		_pal.panel.lerp(_pal.flower_violet, 0.12), _rng, 0.03, 0.04)


## Poisson stylisé peint (face vers -Z de `t`).
func _painted_fish(b: LowPolyMesh, t: Transform3D, size: float, color: Color) -> void:
	var front: Vector3 = t * Vector3(0.0, 0.0, -0.01)
	var right: Vector3 = t.basis.x
	var up: Vector3 = t.basis.y
	LowPolyShapes.blob(b, front - right * 0.1 * size, Vector3(0.4, 0.19, 0.03) * size, 0, color, null, 0.0, 0.0, t.basis)
	var tail: Vector3 = front + right * 0.28 * size
	b.tri(tail, tail + (right * 0.28 + up * 0.2) * size, tail + (right * 0.28 - up * 0.2) * size, color, -t.basis.z)
	LowPolyShapes.blob(b, front - right * 0.34 * size + up * 0.05 * size - t.basis.z * 0.01, Vector3.ONE * 0.035 * size, 0,
		_pal.text, null, 0.0, 0.0)


# --- Arbre des talents ---------------------------------------------------------------

func _build_talent_tree(t: Transform3D) -> void:
	var b := LowPolyMesh.new()
	var bark: Color = _pal.wood.darkened(0.3)
	var up := Vector3.UP
	# Racines qui s'étalent, puis un tronc épais et noueux.
	for k in 7:
		var a: float = TAU * k / 7.0 + 0.35
		var out := Vector3(cos(a), 0.0, sin(a))
		LowPolyShapes.limb(b, t * (out * 0.55 + up * 0.7), t * (out * _rng.randf_range(2.0, 2.6) + up * -0.2),
			0.42, 0.14, 7, bark.lightened(0.04 * (k % 2)), _rng, 0.04)
		_block_at(t, out * 1.7, 0.45)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(1.3, -0.3), Vector2(1.05, 0.7), Vector2(0.86, 2.3),
		Vector2(0.95, 3.4), Vector2(0.72, 4.6), Vector2(0.0, 5.0)]), 9,
		PackedColorArray([bark, bark.lightened(0.05), bark, bark.lightened(0.03), bark]), t, _rng, 0.04)
	_zone.block(Vector2(t.origin.x, t.origin.z), 1.45)
	# Trois maîtresses branches, une par branche de talents, chacune avec la teinte de son feuillage.
	var leaves: Array[Color] = [
		_pal.grass.lerp(_pal.water_shallow, 0.3),          # Pêcheur
		_pal.grass.lerp(_pal.flower_yellow, 0.42),         # Fortune
		_pal.grass.lerp(_pal.accent, 0.38).darkened(0.03), # Marchand
	]
	var angles: Array[float] = [PI * 0.95, PI * 0.5, PI * 0.05]
	for k in 3:
		var a: float = angles[k]
		var out := Vector3(cos(a), 0.0, sin(a))
		var start: Vector3 = up * 3.6
		var end: Vector3 = up * 6.3 + out * 3.1
		LowPolyShapes.limb(b, t * start, t * end, 0.5, 0.26, 7, bark.lightened(0.05), _rng, 0.03)
		LowPolyShapes.limb(b, t * (start.lerp(end, 0.55)), t * (end + out * 0.6 + up * 1.4 + out.cross(up) * 0.9), 0.2, 0.1, 6, bark, _rng)
		var leaf: Color = leaves[k]
		var shade := func(dir: Vector3) -> Color: return leaf.darkened(0.16) if dir.y < -0.3 else leaf.lightened(0.04 * dir.y)
		var crown: Vector3 = end + up * 1.0 + out * 0.3
		LowPolyShapes.blob(b, t * crown, Vector3(2.9, 2.1, 2.8), 1, leaf, _rng, 0.13, 0.04, t.basis * Basis(up, a), shade)
		LowPolyShapes.blob(b, t * (crown + out * 1.6 + up * 0.5), Vector3(1.7, 1.4, 1.6), 1, leaf.lightened(0.04), _rng, 0.13, 0.04,
			t.basis, shade)
		# Perles accrochées sous le feuillage.
		for j in 3:
			var side: Vector3 = out.cross(up) * (j - 1) * 1.3
			var hook: Vector3 = t * (crown + side + out * _rng.randf_range(-0.4, 0.9) - up * 1.55)
			_hanging_pearl(b, hook, _rng.randf_range(0.35, 0.85), _rng.randf_range(0.13, 0.18))
	var top := func(dir: Vector3) -> Color: return _pal.grass.darkened(0.15) if dir.y < -0.3 else _pal.grass
	LowPolyShapes.blob(b, t * (up * 8.4), Vector3(2.6, 2.1, 2.6), 1, _pal.grass, _rng, 0.12, 0.04, t.basis, top)
	# Cercle de pierres plates, ouvert devant ; pupitre de pierre et sa perle.
	for k in 16:
		var a: float = TAU * k / 16.0
		if absf(wrapf(a + PI * 0.5, -PI, PI)) < 0.5:
			continue
		var at: Vector3 = Vector3(cos(a), 0.0, sin(a)) * 3.4
		LowPolyShapes.blob(b, t * (at + up * 0.04), Vector3(0.34, 0.12, 0.26), 0, _pal.rock.lightened(0.05 * (k % 3)), _rng,
			0.1, 0.03, t.basis * Basis(up, -a))
	_box(b, t, Vector3(0.0, 0.45, -2.5), Vector3(0.55, 0.95, 0.42), _pal.rock, 0.06)
	_tilted(b, t, Basis(Vector3.RIGHT, 0.35), Vector3(0.0, 0.98, -2.52), Vector3(0.8, 0.08, 0.56), _pal.wood.lightened(0.1), 0.02)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.17, 0.08), Vector2(0.12, 0.09)]), 8,
		PackedColorArray([_pal.rock.darkened(0.1)]), t * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.98, -2.42)), null, 0.0)
	LowPolyShapes.blob(_pearls, t * Vector3(0.0, 1.14, -2.42), Vector3.ONE * 0.12, 1, _pal.panel.lerp(_pal.flower_violet, 0.12), _rng, 0.02, 0.03)
	_block_at(t, Vector3(0.0, 0.0, -2.5), 0.45)
	_done(b)
	_lamp(t * Vector3(0.0, 4.2, -1.2), 1.4, 5.5, _pal.panel.lerp(_pal.flower_violet, 0.3).darkened(0.1))
	_add_place(&"talents", "Arbre des talents", &"tree", t * Vector3(0.0, 0.0, -3.6), t * Vector3(0.0, 2.0, 0.0))


# --- Musée de l'Aquapédia ------------------------------------------------------------------

func _build_museum(t: Transform3D) -> void:
	var b := LowPolyMesh.new()
	var hw: float = 2.8
	var hd: float = 2.2
	var plaster: Color = _pal.panel.darkened(0.07).lerp(_pal.sand, 0.3)
	var slate: Color = _pal.water_deep.lerp(_pal.rock, 0.45)
	var trim: Color = _pal.wood.lightened(0.12)
	# Soubassement, marches.
	_box(b, t, Vector3(0.0, 0.0, 0.0), Vector3(hw * 2.0 + 0.7, 0.62, hd * 2.0 + 0.7), _pal.rock, 0.08)
	_box(b, t, Vector3(0.0, 0.0, -hd - 1.05), Vector3(3.4, 0.62, 1.5), _pal.rock.lightened(0.04), 0.08)
	for k in 2:
		_box(b, t, Vector3(0.0, -0.08 - k * 0.15, -hd - 2.0 - k * 0.3), Vector3(2.0, 0.3, 0.4), _pal.rock.lightened(0.07), 0.05)
	# Murs.
	var wall_h: float = 2.6
	var y: float = 0.31 + wall_h * 0.5
	_box(b, t, Vector3(0.0, y, hd), Vector3(hw * 2.0, wall_h, 0.25), plaster)
	for sx: float in [-1.0, 1.0]:
		_box(b, t, Vector3(sx * hw, y, 0.0), Vector3(0.25, wall_h, hd * 2.0 + 0.25), plaster.darkened(0.03))
		_box(b, t, Vector3(sx * 1.75, y, -hd), Vector3(2.15, wall_h, 0.25), plaster)
		# Vitrine-aquarium de chaque côté de la porte.
		var glass_at := Vector3(sx * 1.75, 1.6, -hd - 0.14)
		_box(b, t, glass_at, Vector3(1.4, 1.0, 0.06), _pal.water_shallow.lerp(_pal.water_deep, 0.25), 0.01)
		_box(b, t, glass_at + Vector3(0.0, -0.56, -0.03), Vector3(1.6, 0.12, 0.14), trim, 0.02)
		_box(b, t, glass_at + Vector3(0.0, 0.56, -0.03), Vector3(1.6, 0.1, 0.12), trim, 0.02)
		var tints: Array[Color] = [_pal.flower_yellow, _pal.accent, _pal.panel]
		for k in 3:
			var fish_t := Transform3D(t.basis, t * (glass_at + Vector3(-0.4 + k * 0.4, -0.25 + (k % 2) * 0.4, -0.05)))
			_painted_fish(b, fish_t, 0.3 + 0.1 * (k % 2), tints[k])
		# Fenêtres des côtés.
		_box(b, t, Vector3(sx * (hw + 0.13), 1.7, 0.0), Vector3(0.05, 0.9, 1.1), _pal.water_shallow.lerp(_pal.water_deep, 0.4), 0.01)
		_box(b, t, Vector3(sx * (hw + 0.16), 1.7, 0.0), Vector3(0.06, 1.02, 0.1), trim, 0.01)
	_box(b, t, Vector3(0.0, 0.31 + wall_h - 0.3, -hd), Vector3(1.4, 0.6, 0.25), plaster)
	_box(b, t, Vector3(0.0, 1.32, -hd - 0.05), Vector3(1.05, 2.0, 0.08), _pal.wood.darkened(0.25))
	LowPolyShapes.blob(b, t * Vector3(0.32, 1.3, -hd - 0.12), Vector3.ONE * 0.05, 0, _pal.flower_yellow, null, 0.0, 0.0)
	# Porche à colonnes et fronton peint d'un poisson.
	var top_y: float = 0.31 + wall_h
	for sx: float in [-1.0, 1.0]:
		var c: Vector3 = Vector3(sx * 1.55, 0.31, -hd - 1.55)
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.24, 0.16), Vector2(0.15, 0.24), Vector2(0.13, wall_h - 0.25),
			Vector2(0.22, wall_h - 0.12), Vector2(0.22, wall_h)]), 8, PackedColorArray([plaster.lightened(0.05)]),
			t * Transform3D(Basis.IDENTITY, c), _rng, 0.02)
		_block_at(t, c, 0.3)
	_box(b, t, Vector3(0.0, top_y + 0.1, -hd - 0.7), Vector3(hw * 2.0 + 0.4, 0.22, hd * 0.5 + 1.9), trim, 0.03)
	var ridge: float = top_y + 1.45
	var front_z: float = -hd - 1.8
	var back_z: float = hd + 0.35
	var a: float = atan2(ridge - top_y - 0.2, hw + 0.55)
	var span: float = (hw + 0.55) / cos(a)
	for sx: float in [-1.0, 1.0]:
		var basis := Basis(Vector3.BACK, sx * a)
		for k in 4:
			var f: float = (k + 0.5) / 4.0
			var at := Vector3(sx * (hw + 0.55) * (1.0 - f), top_y + 0.2 + (ridge - top_y - 0.2) * f + 0.08 + 0.015 * k, (front_z + back_z) * 0.5)
			_tilted(b, t, basis, at, Vector3(span / 4.0 + 0.06, 0.1, back_z - front_z), slate.lightened(0.05) if k % 2 == 0 else slate.darkened(0.04), 0.02)
	_box(b, t, Vector3(0.0, ridge + 0.14, (front_z + back_z) * 0.5), Vector3(0.3, 0.14, back_z - front_z + 0.1), slate.darkened(0.15), 0.04)
	for z: float in [front_z + 0.06, back_z - 0.06]:
		var n: Vector3 = t.basis.z * (-1.0 if z < 0.0 else 1.0)
		b.tri(t * Vector3(-hw - 0.3, top_y + 0.22, z), t * Vector3(hw + 0.3, top_y + 0.22, z), t * Vector3(0.0, ridge, z), plaster.lightened(0.03), n)
	var pediment := Transform3D(t.basis, t * Vector3(0.0, top_y + 0.68, front_z - 0.01))
	_painted_fish(b, pediment, 1.1, _pal.accent)
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.3, hd + 0.3))
	_done(b)
	_lamp(t * Vector3(0.0, top_y - 0.2, -hd - 1.2), 1.65, 4.5, _pal.lamp_light)
	PondDecor.lantern(b, _glow, t * Vector3(0.0, top_y - 0.02, -hd - 1.2), _pal)
	_add_place(&"musee", "Musée de l'Aquapédia", &"book", t * Vector3(0.0, 0.0, -hd - 2.9), t * Vector3(0.0, 1.5, 0.0))


# --- Atelier ------------------------------------------------------------------------------

func _build_workshop(t: Transform3D) -> void:
	var b := LowPolyMesh.new()
	var hw: float = 2.4
	var hd: float = 1.6
	var boards: Color = _pal.wood.lightened(0.1)
	var dark: Color = _pal.wood.darkened(0.15)
	_box(b, t, Vector3(0.0, 0.03, 0.0), Vector3(hw * 2.0 + 0.2, 0.1, hd * 2.0 + 0.2), _pal.wood.lightened(0.02), 0.02)
	# Mur du fond en planches verticales, côtés pleins.
	for k in 8:
		var x: float = -hw + (k + 0.5) * hw * 2.0 / 8.0
		_box(b, t, Vector3(x, 1.25, hd), Vector3(hw * 2.0 / 8.0 - 0.02, 2.5, 0.12), boards.darkened(0.05 * (k % 2)), 0.015)
	for sx: float in [-1.0, 1.0]:
		for k in 5:
			var z: float = -hd + (k + 0.5) * hd * 2.0 / 5.0
			_box(b, t, Vector3(sx * hw, 1.2, z), Vector3(0.12, 2.4, hd * 2.0 / 5.0 - 0.02), boards.darkened(0.03 + 0.04 * (k % 2)), 0.015)
		LowPolyShapes.limb(b, t * Vector3(sx * hw, -0.1, -hd), t * Vector3(sx * hw, 2.75, -hd), 0.11, 0.09, 6, dark, _rng)
	# Toit en appentis, plus haut devant (côté ouvert).
	var front_y: float = 2.85
	var back_y: float = 2.5
	var depth: float = hd * 2.0 + 0.9
	var slope: float = atan2(front_y - back_y, depth)
	var roof: Color = _pal.rock.darkened(0.08)
	for k in 5:
		var f: float = (k + 0.5) / 5.0
		_tilted(b, t, Basis(Vector3.RIGHT, -slope), Vector3(0.0, lerpf(front_y, back_y, f) + 0.06, -hd - 0.6 + depth * f),
			Vector3(hw * 2.0 + 0.7, 0.09, depth / 5.0 + 0.05), roof.lightened(0.05) if k % 2 == 0 else roof.darkened(0.04), 0.02)
	_box(b, t, Vector3(0.0, front_y - 0.1, -hd), Vector3(hw * 2.0 + 0.3, 0.2, 0.2), dark, 0.03)
	# Établi : plateau, pieds, étau, marteau, moulinet en réparation.
	var top_y: float = 0.95
	_box(b, t, Vector3(0.0, top_y, hd - 0.55), Vector3(hw * 1.5, 0.1, 0.75), _pal.wood.lightened(0.22), 0.02)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(b, t, Vector3(sx * (hw * 0.7), top_y * 0.5, hd - 0.55 + sz * 0.28), Vector3(0.09, top_y, 0.09), dark, 0.015)
	_box(b, t, Vector3(-1.2, top_y + 0.14, hd - 0.4), Vector3(0.22, 0.18, 0.24), _pal.cloth_dark.darkened(0.2), 0.02)
	LowPolyShapes.limb(b, t * Vector3(0.1, top_y + 0.07, hd - 0.75), t * Vector3(0.55, top_y + 0.07, hd - 0.6), 0.025, 0.022, 5, _pal.wood.darkened(0.05), _rng)
	_tilted(b, t, Basis(Vector3.UP, 0.35), Vector3(0.6, top_y + 0.09, hd - 0.58), Vector3(0.1, 0.07, 0.18), _pal.cloth_dark.darkened(0.25), 0.015)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.13, 0.07), Vector2(0.0, 0.07)]), 10,
		PackedColorArray([_pal.accent.darkened(0.1)]), t * Transform3D(Basis.IDENTITY, Vector3(1.1, top_y + 0.05, hd - 0.55)), null, 0.0)
	# Râtelier : trois cannes contre le mur du fond.
	var rods: Array[Color] = [_pal.accent, _pal.flower_yellow, _pal.water_shallow.darkened(0.15)]
	for k in 3:
		var x: float = -1.9 + k * 0.32
		LowPolyShapes.limb(b, t * Vector3(x, 1.05, hd - 0.12), t * Vector3(x + 0.18, 2.35, hd - 0.14), 0.022, 0.012, 5, rods[k], _rng)
	_box(b, t, Vector3(-1.6, 2.05, hd - 0.1), Vector3(1.2, 0.07, 0.08), dark, 0.015)
	# Meule de pierre et tonneau, dehors.
	var grind := Vector3(hw + 1.0, 0.0, -0.3)
	for sz: float in [-1.0, 1.0]:
		_box(b, t, grind + Vector3(0.0, 0.45, sz * 0.22), Vector3(0.12, 0.9, 0.08), dark, 0.015)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, -0.07), Vector2(0.42, -0.07), Vector2(0.45, 0.0), Vector2(0.42, 0.07), Vector2(0.0, 0.07)]), 12,
		PackedColorArray([_pal.rock.lightened(0.1), _pal.rock, _pal.rock.darkened(0.05)]),
		t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), grind + Vector3(0.0, 0.85, 0.0)), _rng, 0.02)
	_block_at(t, grind, 0.6)
	var barrel := Vector3(-hw - 0.75, 0.0, -0.6)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.36, 0.42), Vector2(0.3, 0.84), Vector2(0.0, 0.84)]), 10,
		PackedColorArray([_pal.wood, _pal.wood.lightened(0.06), _pal.wood.darkened(0.1)]), t * Transform3D(Basis.IDENTITY, barrel), _rng, 0.03)
	_block_at(t, barrel, 0.45)
	_block_rect(t, Vector3(0.0, 0.0, hd - 0.4), Vector2(hw, 0.6))
	for sx: float in [-1.0, 1.0]:
		_block_rect(t, Vector3(sx * hw, 0.0, 0.0), Vector2(0.15, hd), 0.6, 0.35)
	PondDecor.lantern(b, _glow, t * Vector3(0.0, front_y - 0.22, -hd + 0.05), _pal)
	_done(b)
	_lamp(t * Vector3(0.0, front_y - 0.7, -hd + 0.3), 1.7, 4.5, _pal.lamp_light)
	_add_place(&"atelier", "Atelier", &"hammer", t * Vector3(0.0, 0.0, -hd - 1.3), t * Vector3(0.0, 1.0, 0.0))


# --- Tableau des défis -------------------------------------------------------------------

func _build_board(t: Transform3D) -> void:
	var b := LowPolyMesh.new()
	var wood: Color = _pal.wood.lightened(0.08)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, t * Vector3(sx * 1.15, -0.25, 0.0), t * Vector3(sx * 1.15, 2.35, 0.0), 0.08, 0.065, 6, wood.darkened(0.12), _rng)
		_block_at(t, Vector3(sx * 1.15, 0.0, 0.0), 0.3)
	# Le panneau lui-même arrête le passage entre les poteaux.
	for k in 5:
		_block_at(t, Vector3(-0.8 + 0.4 * k, 0.0, 0.0), 0.3)
	_box(b, t, Vector3(0.0, 1.45, 0.02), Vector3(2.3, 1.35, 0.08), _pal.wood.lightened(0.3), 0.02)
	for y: float in [0.74, 2.16]:
		_box(b, t, Vector3(0.0, y, -0.01), Vector3(2.45, 0.1, 0.12), wood, 0.02)
	for sx: float in [-1.0, 1.0]:
		_tilted(b, t, Basis(Vector3.RIGHT, sx * 0.55), Vector3(0.0, 2.48, sx * 0.17), Vector3(2.75, 0.07, 0.42), _pal.accent.lerp(_pal.wood, 0.45), 0.02)
	# Fiches épinglées.
	var pins: Array[Color] = [_pal.accent, _pal.water_shallow.darkened(0.2), _pal.flower_yellow.darkened(0.1)]
	var notes: Array[Vector3] = [Vector3(-0.75, 1.75, 0.0), Vector3(-0.05, 1.8, 0.0), Vector3(0.7, 1.7, 0.0),
		Vector3(-0.6, 1.15, 0.0), Vector3(0.15, 1.12, 0.0), Vector3(0.78, 1.2, 0.0)]
	for k in notes.size():
		var basis := Basis(Vector3.BACK, _rng.randf_range(-0.12, 0.12))
		_tilted(b, t, basis, notes[k] + Vector3(0.0, 0.0, -0.035), Vector3(0.52, 0.4, 0.015), _pal.panel.darkened(0.03 * (k % 2)), 0.005)
		for line in 2:
			_tilted(b, t, basis, notes[k] + Vector3(0.0, 0.04 - line * 0.11, -0.046), Vector3(0.34, 0.025, 0.006), _pal.text.lightened(0.45), 0.002)
		LowPolyShapes.blob(b, t * (notes[k] + Vector3(0.0, 0.15, -0.055)), Vector3.ONE * 0.035, 0, pins[k % pins.size()], null, 0.0, 0.0)
	LowPolyShapes.blob(_pearls, t * Vector3(0.0, 2.17, -0.1), Vector3.ONE * 0.09, 1, _pal.panel.lerp(_pal.flower_violet, 0.12), _rng, 0.02, 0.03)
	_done(b)
	_add_place(&"defis", "Tableau des défis", &"board", t * Vector3(0.0, 0.0, -1.3), t * Vector3(0.0, 1.4, 0.0))


# --- Arche du grand ponton -------------------------------------------------------------------

func _build_arch(t: Transform3D) -> void:
	var b := LowPolyMesh.new()
	var wood: Color = _pal.wood.darkened(0.05)
	var half: float = PondZone.DOCK_HALF_WIDTH + 0.4
	var top: float = 3.6
	for sx: float in [-1.0, 1.0]:
		var foot: Vector3 = t * Vector3(sx * half, 0.0, 0.0)
		foot.y = _zone.ground_height(Vector2(foot.x, foot.z))
		LowPolyShapes.limb(b, foot - Vector3(0.0, 0.3, 0.0), t * Vector3(sx * half, top + 0.1, 0.0), 0.13, 0.1, 7, wood, _rng)
		_zone.block(Vector2(foot.x, foot.z), 0.28)
	_box(b, t, Vector3(0.0, top, 0.0), Vector3(half * 2.0 + 0.7, 0.24, 0.24), wood.darkened(0.08), 0.04)
	_box(b, t, Vector3(0.0, top + 0.2, 0.0), Vector3(half * 2.0 + 1.0, 0.12, 0.32), _pal.accent.lerp(_pal.wood, 0.4), 0.03)
	# Enseigne suspendue, peinte d'un poisson sur ses deux faces.
	for sx: float in [-0.7, 0.7]:
		LowPolyShapes.limb(b, t * Vector3(sx, top - 0.1, 0.0), t * Vector3(sx, top - 0.38, 0.0), 0.015, 0.015, 4, _pal.cloth_dark)
	_box(b, t, Vector3(0.0, top - 0.6, 0.0), Vector3(1.8, 0.48, 0.07), _pal.wood.lightened(0.3), 0.02)
	_painted_fish(b, Transform3D(t.basis, t * Vector3(0.0, top - 0.6, -0.04)), 0.9, _pal.accent)
	_painted_fish(b, Transform3D(t.basis * Basis(Vector3.UP, PI), t * Vector3(0.0, top - 0.6, 0.04)), 0.9, _pal.accent)
	# Bras de la cloche sur un poteau, lanterne sur l'autre.
	var arm_from: Vector3 = t * Vector3(half, top - 0.55, 0.0)
	var arm_to: Vector3 = t * Vector3(half + 0.75, top - 0.5, 0.0)
	LowPolyShapes.limb(b, arm_from, arm_to, 0.05, 0.045, 5, wood, _rng)
	PondDecor.lantern(b, _glow, t * Vector3(-half - 0.35, top - 0.55, 0.0), _pal)
	LowPolyShapes.limb(b, t * Vector3(-half, top - 0.55, 0.0), t * Vector3(-half - 0.4, top - 0.5, 0.0), 0.04, 0.035, 5, wood, _rng)
	_done(b)
	_lamp(t * Vector3(-half - 0.35, top - 1.1, -0.4), 1.7, 5.0, _pal.lamp_light)
	# Cloche : nœud à part, pour qu'elle se balance quand une run part.
	_bell = Node3D.new()
	_bell.name = "Cloche"
	add_child(_bell)
	_bell.global_transform = Transform3D(t.basis, arm_to)
	var bell := LowPolyMesh.new()
	var bronze: Color = _pal.fisher_brass.darkened(0.25)
	LowPolyShapes.limb(bell, Vector3.ZERO, Vector3(0.0, -0.14, 0.0), 0.02, 0.02, 4, _pal.cloth_dark)
	LowPolyShapes.lathe(bell, PackedVector2Array([Vector2(0.0, -0.13), Vector2(0.1, -0.15), Vector2(0.14, -0.3), Vector2(0.24, -0.46),
		Vector2(0.22, -0.48), Vector2(0.0, -0.44)]), 10, PackedColorArray([bronze.lightened(0.05), bronze, bronze, bronze.darkened(0.1), bronze.darkened(0.2)]),
		Transform3D.IDENTITY, _rng, 0.02)
	LowPolyShapes.limb(bell, Vector3(0.0, -0.42, 0.0), Vector3(0.0, -1.55, 0.0), 0.012, 0.012, 4, _pal.sand.darkened(0.15))
	LowPolyShapes.make_instance(_bell, bell.commit(LowPolyShapes.MATTE))
	_add_place(&"depart", "Grand ponton", &"bell", t * Vector3(0.0, 0.0, -1.4), t * Vector3(0.0, 1.0, -9.0))
