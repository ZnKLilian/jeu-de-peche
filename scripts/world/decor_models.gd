class_name DecorModels
extends RefCounted
## Modèles lisses et texturés du décor (assets/models/decor_*.glb), produits par tools/blockbench/
## (decor.py : nature et rive ; batiments.py : hameau, village et ouvrages de la Rivière).
## Un maillage par élément, posé sur le sol ; les éléments nombreux ont aussi une version « _loin », allégée.

const NATURE: PackedScene = preload("res://assets/models/decor_nature.glb")
const SHORE: PackedScene = preload("res://assets/models/decor_rive.glb")
const HAMLET: PackedScene = preload("res://assets/models/decor_hameau.glb")
const VILLAGE: PackedScene = preload("res://assets/models/decor_village.glb")
const FOLKLORE: PackedScene = preload("res://assets/models/decor_folklore.glb")
const CRITTERS: PackedScene = preload("res://assets/models/decor_animaux.glb")
const SURROUNDINGS: PackedScene = preload("res://assets/models/decor_abords.glb")
const FLORA: PackedScene = preload("res://assets/models/decor_flore.glb")
const NATURE_MATTE: Material = preload("res://materials/decor_nature.tres")
const NATURE_WIND: Material = preload("res://materials/decor_nature_vent.tres")
const SHORE_MATTE: Material = preload("res://materials/decor_rive.tres")
const HAMLET_MATTE: Material = preload("res://materials/decor_hameau.tres")
const VILLAGE_MATTE: Material = preload("res://materials/decor_village.tres")
const VILLAGE_WIND: Material = preload("res://materials/decor_village_vent.tres")
const FOLKLORE_MATTE: Material = preload("res://materials/decor_folklore.tres")
const CRITTERS_MATTE: Material = preload("res://materials/decor_animaux.tres")
const SURROUNDINGS_MATTE: Material = preload("res://materials/decor_abords.tres")
const FLORA_MATTE: Material = preload("res://materials/decor_flore.tres")
const FLORA_WIND: Material = preload("res://materials/decor_flore_vent.tres")
const PREFIX: String = "maille_"
const FAR: String = "_loin"
## Débuts des noms qui bougent au vent.
const SWAYING: Array[String] = ["feuillu", "sapin", "bouleau", "saule", "buisson", "roseaux",
	"arbre_talents_houppier", "herbes", "fougere", "ronce", "ortie", "arbuste", "jeune_sapin", "digitale", "haie", "pommier",
	"lierre"]
## Bouts de branche des deux arbres morts : les corbeaux s'y posent.
const DEAD_TREE_PERCHES: Array = [
	[Vector3(0.62, 2.66, 1.4), Vector3(-1.48, 3.65, -0.89), Vector3(1.21, 3.89, -1.04), Vector3(-0.82, 4.32, 0.73)],
	[Vector3(-1.28, 2.66, 0.01), Vector3(1.43, 3.65, -1.52), Vector3(0.96, 3.89, 1.14), Vector3(-0.3, 4.32, -1.24)]]
const DEAD_TREE_HEIGHT: float = 4.6

static var _meshes: Dictionary = {}


## Vrai si le modèle existe (les versions « _loin » ne sont pas faites pour tous).
static func has(id: String) -> bool:
	if _meshes.is_empty():
		mesh("galet_0")
	return _meshes.has(id)


## Maillage d'un élément (« rocher_2 », « barque_rouge », « chapelle »…), matière comprise.
static func mesh(id: String) -> Mesh:
	if _meshes.is_empty():
		_load(NATURE, NATURE_MATTE, NATURE_WIND)
		_load(SHORE, SHORE_MATTE)
		_load(HAMLET, HAMLET_MATTE)
		_load(VILLAGE, VILLAGE_MATTE, VILLAGE_WIND)
		_load(FOLKLORE, FOLKLORE_MATTE)
		_load(CRITTERS, CRITTERS_MATTE)
		_load(SURROUNDINGS, SURROUNDINGS_MATTE)
		_load(FLORA, FLORA_MATTE, FLORA_WIND)
	if not _meshes.has(id):
		push_error("Décor : le modèle « %s » manque." % id)
	return _meshes.get(id)


## Matière d'une famille, à part et transparente : pour une présence qui apparaît et s'efface.
static func ghost(matte: Material, alpha: float) -> StandardMaterial3D:
	var mat := matte.duplicate() as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	mat.albedo_color.a = alpha
	return mat


## Pose un élément dans `parent`.
static func place(parent: Node, id: String, xform: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	return LowPolyShapes.make_instance(parent, mesh(id), xform)


## Variantes numérotées d'un même élément : « rocher » → rocher_0, rocher_1…
static func variants(id: String, count: int, far: bool = false) -> Array[Mesh]:
	var out: Array[Mesh] = []
	for k in count:
		out.append(mesh("%s_%d%s" % [id, k, FAR if far else ""]))
	return out


static func _load(scene: PackedScene, matte: Material, wind: Material = null) -> void:
	var root: Node = scene.instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var id: String = String(mi.name).trim_prefix(PREFIX)
		var sways: bool = wind != null and SWAYING.any(func(s: String) -> bool: return id.begins_with(s))
		for s in mi.mesh.get_surface_count():
			mi.mesh.surface_set_material(s, wind if sways else matte)
		_meshes[id] = mi.mesh
	root.free()
