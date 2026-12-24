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
var _pearls: SmoothMesh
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
	_pearls = SmoothMesh.new()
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
	mat.roughness = 0.22
	mat.rim_enabled = true
	mat.rim = 0.6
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
func _hanging_pearl(b: SmoothMesh, hook: Vector3, drop: float, r: float) -> void:
	b.limb(hook, hook - Vector3(0.0, drop, 0.0), 0.0075, 0.0065, 8, _pal.folk_rope, SmoothMesh.Matter.ROPE)
	b.lathe(PackedVector2Array([Vector2(r * 0.34, -r * 0.10), Vector2(r * 0.30, r * 0.06), Vector2(0.012, r * 0.22)]), 14, _pal.fisher_brass,
		SmoothMesh.Matter.METAL,
		Transform3D(Basis.IDENTITY, hook - Vector3(0.0, drop + r * 0.02, 0.0)))
	_pearl(hook - Vector3(0.0, drop + r, 0.0), r)


## Grosse perle luisante. (L'ancienne boule à facettes tirait ses bosses au hasard : on garde ces tirages, pour que le
## décor semé ensuite ne change pas de place.)
func _pearl(at: Vector3, r: float) -> void:
	LowPolyShapes.blob(LowPolyMesh.new(), at, Vector3.ONE * r, 1, _pal.panel, _rng, 0.03, 0.04)
	_pearls.blob(at, Vector3.ONE * r, _pal.panel.lerp(_pal.flower_violet, 0.12), SmoothMesh.Matter.PAINT, 16, 0.02)


# --- Arbre des talents ---------------------------------------------------------------

func _build_talent_tree(t: Transform3D) -> void:
	var up := Vector3.UP
	DecorModels.place(self, "arbre_talents", t)
	DecorModels.place(self, "arbre_talents_houppier", t)
	for k in 7:  # racines
		var a: float = TAU * k / 7.0 + 0.35
		_block_at(t, Vector3(cos(a), 0.0, sin(a)) * 1.7, 0.45)
	_zone.block(Vector2(t.origin.x, t.origin.z), 1.45)
	# Perles accrochées sous les trois maîtresses branches (Pêcheur, Fortune, Marchand).
	var threads := SmoothMesh.new()
	for a: float in [PI * 0.95, PI * 0.5, PI * 0.05]:
		var out := Vector3(cos(a), 0.0, sin(a))
		for j in 3:
			var side: Vector3 = out.cross(up) * (j - 1) * 1.3
			var hook: Vector3 = t * (out * (3.4 + _rng.randf_range(-0.4, 0.9)) + side + up * 6.8)
			_hanging_pearl(threads, hook, _rng.randf_range(1.2, 1.75), _rng.randf_range(0.13, 0.18))
	LowPolyShapes.make_instance(self, threads.commit())
	# La perle du pupitre de pierre.
	_pearl(t * Vector3(0.0, 1.14, -2.42), 0.12)
	_block_at(t, Vector3(0.0, 0.0, -2.5), 0.45)
	_lamp(t * Vector3(0.0, 4.2, -1.2), 1.4, 5.5, _pal.panel.lerp(_pal.flower_violet, 0.3).darkened(0.1))
	_add_place(&"talents", "Arbre des talents", &"tree", t * Vector3(0.0, 0.0, -3.6), t * Vector3(0.0, 2.0, 0.0))


# --- Musée de l'Aquapédia ------------------------------------------------------------------

func _build_museum(t: Transform3D) -> void:
	var hw: float = 2.8
	var hd: float = 2.2
	DecorModels.place(self, "musee", t)
	for sx: float in [-1.0, 1.0]:  # colonnes du porche
		_block_at(t, Vector3(sx * 1.55, 0.31, -hd - 1.55), 0.3)
	_block_rect(t, Vector3.ZERO, Vector2(hw + 0.3, hd + 0.3))
	_lamp(t * Vector3(0.0, 2.71, -hd - 1.2), 1.65, 4.5, _pal.lamp_light)
	PondDecor.lantern(self, _glow, t * Vector3(0.0, 2.89, -hd - 1.2), _pal)
	_add_place(&"musee", "Musée de l'Aquapédia", &"book", t * Vector3(0.0, 0.0, -hd - 2.9), t * Vector3(0.0, 1.5, 0.0))


# --- Atelier ------------------------------------------------------------------------------

func _build_workshop(t: Transform3D) -> void:
	var hw: float = 2.4
	var hd: float = 1.6
	DecorModels.place(self, "atelier", t)
	_block_at(t, Vector3(hw + 1.0, 0.0, -0.3), 0.6)     # meule
	_block_at(t, Vector3(-hw - 0.75, 0.0, -0.6), 0.45)  # tonneau
	_block_rect(t, Vector3(0.0, 0.0, hd - 0.4), Vector2(hw, 0.6))
	for sx: float in [-1.0, 1.0]:
		_block_rect(t, Vector3(sx * hw, 0.0, 0.0), Vector2(0.15, hd), 0.6, 0.35)
	PondDecor.lantern(self, _glow, t * Vector3(0.0, 2.63, -hd - 0.08), _pal)
	_lamp(t * Vector3(0.0, 2.15, -hd + 0.3), 1.7, 4.5, _pal.lamp_light)
	_add_place(&"atelier", "Atelier", &"hammer", t * Vector3(0.0, 0.0, -hd - 1.3), t * Vector3(0.0, 1.0, 0.0))


# --- Tableau des défis -------------------------------------------------------------------

func _build_board(t: Transform3D) -> void:
	DecorModels.place(self, "tableau", t)
	for sx: float in [-1.0, 1.0]:
		_block_at(t, Vector3(sx * 1.15, 0.0, 0.0), 0.3)
	# Le panneau lui-même arrête le passage entre les poteaux.
	for k in 5:
		_block_at(t, Vector3(-0.8 + 0.4 * k, 0.0, 0.0), 0.3)
	_pearl(t * Vector3(0.0, 2.17, -0.1), 0.09)
	_add_place(&"defis", "Tableau des défis", &"board", t * Vector3(0.0, 0.0, -1.3), t * Vector3(0.0, 1.4, 0.0))


# --- Arche du grand ponton -------------------------------------------------------------------

func _build_arch(t: Transform3D) -> void:
	var half: float = PondZone.DOCK_HALF_WIDTH + 0.4
	var top: float = 3.6
	DecorModels.place(self, "arche", t)
	for sx: float in [-1.0, 1.0]:
		var foot: Vector3 = t * Vector3(sx * half, 0.0, 0.0)
		_zone.block(Vector2(foot.x, foot.z), 0.28)
	PondDecor.lantern(self, _glow, t * Vector3(-half - 0.35, top - 0.55, 0.0), _pal)
	_lamp(t * Vector3(-half - 0.35, top - 1.1, -0.4), 1.7, 5.0, _pal.lamp_light)
	# Cloche : nœud à part, pour qu'elle se balance quand une run part.
	_bell = Node3D.new()
	_bell.name = "Cloche"
	add_child(_bell)
	_bell.global_transform = Transform3D(t.basis, t * Vector3(half + 0.75, top - 0.5, 0.0))
	DecorModels.place(_bell, "cloche")
	_add_place(&"depart", "Grand ponton", &"bell", t * Vector3(0.0, 0.0, -1.4), t * Vector3(0.0, 1.0, -9.0))
