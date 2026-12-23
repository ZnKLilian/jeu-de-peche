class_name FisherModel
extends RefCounted
## Habillage du pêcheur : maillages lisses et texturés de assets/models/pecheur.glb (un par os), à accrocher aux
## articulations de Fisher. Modèle et texture viennent de tools/blockbench/ : ne pas les modifier à la main.

const SCENE: PackedScene = preload("res://assets/models/pecheur.glb")
const MATERIAL: Material = preload("res://materials/pecheur.tres")
## Verre de la lanterne : seule pièce qui garde sa propre matière lumineuse.
const GLASS: StringName = &"lanterne_verre"
const PREFIX: String = "maille_"
## Finesse des niveaux de détail automatiques selon la qualité graphique (1 = réglage normal du moteur).
const LOD_BIAS: Dictionary = {GameOptions.LOW: 0.3, GameOptions.MEDIUM: 0.7, GameOptions.HIGH: 1.0}

var triangle_count: int = 0

var _meshes: Dictionary = {}
var _parts: Array[MeshInstance3D] = []


func _init() -> void:
	var scene: Node = SCENE.instantiate()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[StringName(String(mi.name).trim_prefix(PREFIX))] = mi.mesh
	scene.free()


## Accroche la pièce de l'os `bone` à `parent`. `offset` : place de l'os dans le repère de `parent`.
func attach(bone: StringName, parent: Node3D, offset: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var mesh: Mesh = _meshes.get(bone)
	if mesh == null:
		push_error("Pêcheur : la pièce « %s » manque dans le modèle." % bone)
		return null
	var mi: MeshInstance3D = LowPolyShapes.make_instance(parent, mesh, offset)
	mi.material_override = MATERIAL
	for s in mesh.get_surface_count():
		triangle_count += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	_parts.append(mi)
	return mi


## Suit la qualité graphique choisie.
func apply_quality() -> void:
	var bias: float = LOD_BIAS[GameOptions.level()]
	for mi: MeshInstance3D in _parts:
		if is_instance_valid(mi):
			mi.lod_bias = bias
