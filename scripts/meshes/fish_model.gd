class_name FishModel
extends RefCounted
## Modèles lisses et texturés des poissons (assets/models/poissons/<espèce>), produits par
## tools/blockbench/poissons.py et chargés à la première rencontre. Tête vers +X, dos vers +Y, comme les portraits.
## Le shader fait onduler le corps (`set_swim`) et relit la peinture aux couleurs des mutations.

const FOLDER: String = "res://assets/models/poissons/"
const SHADER: Shader = preload("res://shaders/fish.gdshader")
## Corps en ruban : l'onde parcourt tout le corps, tête comprise.
const RIBBONS: Array[StringName] = [&"anguille", &"anguille_bleme", &"lamproie"]

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


static func mesh(data: FishData) -> Mesh:
	if not _meshes.has(data.id):
		var root: Node = (load(FOLDER + data.id + ".glb") as PackedScene).instantiate()
		_meshes[data.id] = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		root.free()
	return _meshes[data.id]


## Poisson prêt à poser ; `muts` : mutations de la prise.
static func instance(data: FishData, muts: Array = [], swim: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(data)
	mi.material_override = material(data, muts)
	mi.extra_cull_margin = data.length * 0.2  # la queue balaie hors de la boîte du modèle
	set_swim(mi, swim)
	return mi


## Force de l'ondulation : 0 immobile, 1 nage franche.
static func set_swim(mi: MeshInstance3D, strength: float) -> void:
	mi.set_instance_shader_parameter(&"swim", strength)


## Lumière propre du poisson présenté à la caméra : on doit bien le voir, même la nuit (0,05 dans l'eau).
static func set_shown(mi: MeshInstance3D) -> void:
	mi.set_instance_shader_parameter(&"self_light", 0.24)


## Phase imposée (radians), pour un ornement qui doit suivre la peau (voir `sway`).
static func set_phase(mi: MeshInstance3D, phase: float) -> void:
	mi.set_instance_shader_parameter(&"swim_phase", fposmod(phase, TAU))


## Ondulation d'une espèce : [amplitude, nombre d'ondes, part gardée au museau, vitesse (rad/s)].
static func wave(data: FishData) -> Array[float]:
	var speed: float = clampf(10.0 * sqrt(18.0 / data.size_max_cm), 2.2, 10.0)
	if data.id in RIBBONS:
		return [0.065, 1.7, 0.18, speed * 1.3]
	return [0.055 if data.boss else 0.075, 0.9, 0.06, speed]


## Écart de côté (Z du modèle) de la peau en `x` : même formule que le shader, à garder d'accord avec lui.
static func sway(data: FishData, x: float, phase: float, strength: float) -> float:
	var w: Array[float] = wave(data)
	var k: float = clampf(0.5 - x / data.length, 0.0, 1.3)
	return w[0] * strength * (w[2] + (1.0 - w[2]) * k * k) * data.length * sin(phase - k * w[1] * TAU)


static func material(data: FishData, muts: Array = []) -> ShaderMaterial:
	var shown: Array = muts.filter(func(m: Variant) -> bool: return StringName(m) in Mutations.TINTED)
	var key: String = "%s|%s" % [data.id, ",".join(shown)]
	if _materials.has(key):
		return _materials[key]
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"albedo_texture", load(FOLDER + data.id + ".png"))
	mat.set_shader_parameter(&"body_length", data.length)
	var w: Array[float] = wave(data)
	mat.set_shader_parameter(&"wave_amp", w[0])
	mat.set_shader_parameter(&"wave_count", w[1])
	mat.set_shader_parameter(&"wave_head", w[2])
	mat.set_shader_parameter(&"wave_speed", w[3])
	if not shown.is_empty():
		var d: FishData = Mutations.looks(data, shown)
		mat.set_shader_parameter(&"tint", 1.0)
		# Albinos : ombres rosées et plus creusées, sinon tout le poisson vire au blanc.
		var pale: bool = StringName(shown[-1]) == &"albinos"
		mat.set_shader_parameter(&"tone_level", data.color_side.srgb_to_linear().get_luminance() * (2.0 if pale else 1.0))
		mat.set_shader_parameter(&"tint_low", d.color_fin if pale else d.color_back)
		mat.set_shader_parameter(&"tint_mid", d.color_side)
		mat.set_shader_parameter(&"tint_high", d.color_belly)
		Mutations.finish(mat, StringName(shown[-1]))
	_materials[key] = mat
	return mat
