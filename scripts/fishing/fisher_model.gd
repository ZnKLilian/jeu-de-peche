class_name FisherModel
extends RefCounted
## Habillage du pêcheur : un maillage souple sur squelette (assets/models/pecheur/), produit par tools/pecheur/.
## Le squelette est à plat : chaque os recopie, à chaque image, la place d'une articulation de Fisher.
## Les os « _mi » suivent leur articulation à moitié : genoux et coudes se plient sans s'écraser.

const SCENE: PackedScene = preload("res://assets/models/pecheur/pecheur.glb")
const SKIN: Dictionary = {&"corps": preload("res://materials/pecheur/corps.tres"), &"tete": preload("res://materials/pecheur/tete.tres"),
	&"poils": preload("res://materials/pecheur/poils.tres")}
## Verre de la lanterne : seule pièce qui prend une matière lumineuse du jeu.
const GLASS: StringName = &"verre"
## Finesse des niveaux de détail automatiques selon la qualité graphique (1 = réglage normal du moteur).
const LOD_BIAS: Dictionary = {GameOptions.LOW: 0.3, GameOptions.MEDIUM: 0.7, GameOptions.HIGH: 1.0}

const PREFIX: String = "maille_"

var triangle_count: int = 0

var _skeleton: Skeleton3D
var _parts: Dictionary = {}
## Os suivis : indice, articulation, décalage, et part suivie (1 : entière, 0,5 : à moitié).
var _bones: PackedInt32Array = []
var _nodes: Array[Node3D] = []
var _offsets: Array[Transform3D] = []
var _halves: PackedInt32Array = []
var _half_nodes: Array[Node3D] = []


## Pose le modèle sous `root`, l'origine du pêcheur.
func _init(root: Node3D) -> void:
	var scene: Node = SCENE.instantiate()
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton.owner = null
	_skeleton.get_parent().remove_child(_skeleton)
	for mi: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", true, false):
		mi.owner = null
		var id := StringName(String(mi.name).trim_prefix(PREFIX))
		_parts[id] = mi
		mi.material_override = SKIN.get(id)
		for s in mi.mesh.get_surface_count():
			triangle_count += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	root.add_child(_skeleton)
	scene.free()


func part(id: StringName) -> MeshInstance3D:
	return _parts.get(id)


## L'os `bone` suit l'articulation `joint`. `offset` : place de l'os dans le repère de l'articulation.
func bind(bone: StringName, joint: Node3D, offset: Transform3D = Transform3D.IDENTITY) -> void:
	var i: int = _find(bone)
	if i >= 0:
		_bones.append(i)
		_nodes.append(joint)
		_offsets.append(offset)


## L'os `bone` suit à moitié la rotation de l'articulation `joint` par rapport à son parent.
func bind_half(bone: StringName, joint: Node3D) -> void:
	var i: int = _find(bone)
	if i >= 0:
		_halves.append(i)
		_half_nodes.append(joint)


func is_bound(joint: Node3D) -> bool:
	return joint in _nodes


## Recopie la pose des articulations. À appeler quand elles sont toutes en place.
func follow() -> void:
	var to_skeleton: Transform3D = _skeleton.global_transform.affine_inverse()
	for k in _bones.size():
		_skeleton.set_bone_pose(_bones[k], to_skeleton * _nodes[k].global_transform * _offsets[k])
	for k in _halves.size():
		var joint: Node3D = _half_nodes[k]
		var half := Transform3D(Basis.IDENTITY.slerp(joint.basis, 0.5), joint.position)
		_skeleton.set_bone_pose(_halves[k], to_skeleton * joint.get_parent_node_3d().global_transform * half)


## À la 1re personne, la tête disparaît et le corps reste.
func show_head(on: bool) -> void:
	for id: StringName in [&"tete", &"poils"]:
		part(id).visible = on


## Suit la qualité graphique choisie.
func apply_quality() -> void:
	var bias: float = LOD_BIAS[GameOptions.level()]
	for mi: MeshInstance3D in _parts.values():
		if is_instance_valid(mi):
			mi.lod_bias = bias


func _find(bone: StringName) -> int:
	var i: int = _skeleton.find_bone(bone)
	if i < 0:
		push_error("Pêcheur : l'os « %s » manque dans le modèle." % bone)
	return i
