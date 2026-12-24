class_name DescentPlace
extends Node3D
## Un lieu sculpté sous l'eau (tools/descente/<nom>.py) : son sol, ses racines, ses plantes, ses objets et ses lueurs, posés
## d'avance contre le relief. Lit assets/models/descente/<nom>.glb (formes) et <nom>.json (tout le reste) :
## - poses : exemplaires des modèles répétés ; objets : modèles du jeu [id, x, y, z, lacet, taille, dévers, roulis] ;
## - solides, vivants : matières propres au lieu (voir SOLID et LIVING) ; clarte, teinte, battement, force : sa lumière ;
## - lampes : [x, y, z, couleur, énergie, portée, halo, battement] ; tourne, balance : objets qui bougent ;
## - noyes, griffes, tentacules, yeux, poussieres, porte : posés par DescentSet ; vide : place libre où nagent les poissons.

const FOLDER: String = "res://assets/models/descente/"
const GROUND: Shader = preload("res://shaders/descent_sol.gdshader")
const PLANT: Shader = preload("res://shaders/descent_plante.gdshader")
const HALO: Shader = preload("res://shaders/descent_lueur.gdshader")
const TEXTURES: String = "res://assets/textures/descente/"
## Matière du sol de chaque famille : raide, à plat, taille du motif (m), mousse, suit la forme, écart de teinte, fentes qui luisent.
const SOLID := {"sol": ["glaise", "limon", 5.4, 1.0, false, 0.0, 0.0], "racines": ["ecorce", "ecorce", 1.0, 0.85, true, 0.0, 0.0],
	"bois": ["ecorce", "ecorce", 1.0, 0.75, true, 0.0, 0.0], "pierre": ["caillou", "caillou", 1.9, 0.62, false, 0.12, 0.0],
	"bloc": ["moellon", "moellon", 2.6, 0.55, false, 0.16, 0.0]}
## Ce qui n'est pas un sol : balancement (m), finesse (1 : traversé par la lumière), lumière propre, alpha = ce qui luit.
const LIVING := {"massette": [0.30, 1.0, 0.0, false], "vallisnerie": [0.34, 1.0, 0.0, false], "potamot": [0.30, 1.0, 0.0, false],
	"laitue": [0.12, 1.0, 0.0, false], "filasse": [0.16, 1.0, 0.0, false], "nenuphars": [0.16, 0.9, 0.0, false], "radicelles": [0.05, 0.2, 0.0, false],
	"cordes": [0.10, 0.0, 0.0, false], "champignon": [0.0, 0.3, 1.5, true], "cierge": [0.0, 0.2, 2.2, true], "bulbe": [0.0, 0.3, 2.2, true],
	"fenetre": [0.0, 0.0, 1.7, true], "crane": [0.0, 0.0, 0.0, true], "drap": [0.22, 0.8, 0.05, false], "pleureur": [0.45, 1.0, 0.10, false]}
const SHADOWS: Array[String] = ["sol", "racines", "bois"]

var data: Dictionary
var materials: Array[ShaderMaterial] = []
## Vrai pour un reflet dans l'eau (y = 0) : rien de ce qui est sous l'eau n'y paraît.
var mirror: bool = false

var _layer: DescentLayer
var _pal: Palette
var _base_y: float
var _flow: float


## Construit le lieu. `base_y` : hauteur de son sommet dans le monde ; `flow` : force du courant.
func build(id: String, layer: DescentLayer, base_y: float, flow: float = 0.0) -> void:
	name = id.capitalize()
	_layer = layer
	_base_y = base_y
	_flow = flow
	_pal = Palette.get_default()
	data = (load(FOLDER + id + ".json") as JSON).data
	var root: Node = (load(FOLDER + id + ".glb") as PackedScene).instantiate()
	var poses: Dictionary = data["poses"]
	var made: Dictionary = {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var kit: String = String(mi.name).trim_prefix("maille_")
		var family: String = kit.rstrip("0123456789").trim_suffix("_")
		var many: bool = poses.has(kit)
		if (not many and family != kit) or (mirror and kit == "lit"):
			continue
		var key: String = "%s%s" % [family, many]
		if not made.has(key):
			made[key] = _material(family, many)
		if many:
			_scatter(mi.mesh, poses[kit].filter(func(r: Array) -> bool: return r[10] > -0.12) if mirror else poses[kit], made[key])
		else:
			var one := MeshInstance3D.new()
			one.mesh = mi.mesh
			one.material_override = made[key]
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if family in SHADOWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(one)
	root.free()
	for o: Array in data["objets"]:
		if mirror and float(o[2]) < -0.12:
			continue
		DecorModels.place(self, o[0], pose(o)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_halos()


static func pose(o: Array) -> Transform3D:
	return Transform3D((Basis(Vector3.UP, o[4]) * Basis(Vector3.BACK, o[6]) * Basis(Vector3.RIGHT, o[7])).scaled(Vector3.ONE * float(o[5])),
		Vector3(o[1], o[2], o[3]))


func tint(key: String) -> Color:
	match key:
		"lampe":
			return _pal.lamp_light
		"fenetre":
			return _pal.hamlet_window
		"flamme":
			return _pal.folk_flame
		"pale":
			return _pal.deep_glow_pale
		"froide":
			return _pal.deep_glow_cold
	return _layer.glow


func _material(family: String, many: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var solids: Dictionary = data.get("solides", {})
	var living: Dictionary = data.get("vivants", {})
	if solids.has(family) or (SOLID.has(family) and not living.has(family)):
		var s: Array = solids.get(family, SOLID.get(family))
		m.shader = GROUND
		for pair: Array in [["steep", s[0]], ["flat", s[1]], ["moss", "mousse"]]:
			m.set_shader_parameter(pair[0] + "_c", load(TEXTURES + pair[1] + "_c.png"))
			m.set_shader_parameter(pair[0] + "_n", load(TEXTURES + pair[1] + "_n.png"))
		m.set_shader_parameter(&"tile", s[2])
		m.set_shader_parameter(&"moss_amount", s[3])
		m.set_shader_parameter(&"along", s[4])
		m.set_shader_parameter(&"vary", s[5])
		m.set_shader_parameter(&"ember", s[6])
		m.set_shader_parameter(&"breathe", _layer.breathe if family == "sol" else 0.0)
	else:
		var p: Array = living.get(family, LIVING.get(family, [0.0, 0.0, 0.0, false]))
		m.shader = PLANT
		m.set_shader_parameter(&"sway", p[0])
		m.set_shader_parameter(&"thin", p[1])
		m.set_shader_parameter(&"shine", p[2])
		m.set_shader_parameter(&"lit_alpha", p[3])
		m.set_shader_parameter(&"shade_foot", 0.5 if float(p[0]) > 0.25 else 1.0)
		m.set_shader_parameter(&"flow", _flow * minf(float(p[0]) * 4.5, 1.6))
	m.set_shader_parameter(&"many", many)
	_light(m)
	return m


## La lumière du lieu, la même pour toutes ses matières.
func _light(m: ShaderMaterial) -> void:
	var clear: float = data.get("clarte", 0.85)
	m.set_shader_parameter(&"origin_y", _base_y)
	m.set_shader_parameter(&"moon_color", _pal.deep_ray if _layer.rays > 0.5 else _layer.abyss.lightened(0.30))
	m.set_shader_parameter(&"moon", clear)
	m.set_shader_parameter(&"ripples", _layer.rays)
	if data.get("monte", false):
		m.set_shader_parameter(&"moon_dir", Vector3(0.1, -0.85, 0.35))
	m.set_shader_parameter(&"rim_color", _layer.abyss)
	m.set_shader_parameter(&"glow_color", tint(data.get("teinte", "lueur")))
	m.set_shader_parameter(&"glow_power", data.get("force", 2.4))
	m.set_shader_parameter(&"glow_beat", data.get("battement", 1))
	materials.append(m)


func _scatter(mesh: Mesh, rows: Array, material: ShaderMaterial) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = rows.size()
	for i in rows.size():
		var r: Array = rows[i]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]), Vector3(r[6], r[7], r[8])),
			Vector3(r[9], r[10], r[11])))
		mm.set_instance_custom_data(i, Color(r[12], r[13], r[14], r[15]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Un halo par lueur, tous en un seul dessin ; une vraie lampe pour celles qui ont de l'énergie.
func _build_halos() -> void:
	var lamps: Array = data.get("lampes", [])
	if lamps.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	mm.mesh = q
	mm.instance_count = lamps.size()
	for i in lamps.size():
		var l: Array = lamps[i]
		var at := Vector3(l[0], l[1], l[2])
		var color: Color = tint(l[3])
		var own: float = fposmod(float(l[0]) * 7.3 + float(l[1]) * 3.1, 1.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(l[6], 0.001)), at))
		mm.set_instance_color(i, color)
		mm.set_instance_custom_data(i, Color(l[7], own, 1.0, 0.0))
		if float(l[4]) > 0.0:
			var o := OmniLight3D.new()
			o.position = at
			o.light_color = color
			o.light_energy = l[4]
			o.omni_range = l[5]
			o.omni_attenuation = 1.2
			o.light_specular = 0.35
			o.set_meta(&"beat", int(l[7]))
			add_child(o)
	var m := ShaderMaterial.new()
	m.shader = HALO
	_light(m)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Place libre entre l'axe et la terre, du côté `side` (-1 ou 1), à cette hauteur et cette profondeur de champ (m).
func room(side: float, y: float, z: float) -> float:
	var free: Dictionary = data["vide"]
	var rows: Array = free["gauche" if side < 0.0 else "droite"]
	var r: int = clampi(roundi((float(free["haut"]) - y) / float(free["pas_y"])), 0, rows.size() - 1)
	var line: Array = rows[r]
	return line[clampi(roundi((float(free["devant"]) - z) / float(free["pas_z"])), 0, line.size() - 1)]
