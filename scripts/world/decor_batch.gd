class_name DecorBatch
extends RefCounted
## Éléments répétés d'un même lieu (poteaux, lisses, tombes…) : un seul MultiMesh par modèle de `DecorModels`.

const CELL: float = 30.0

var _lists: Dictionary = {}   # nom du modèle -> Array[Transform3D]


func add(id: String, t: Transform3D) -> void:
	if not _lists.has(id):
		_lists[id] = []
	(_lists[id] as Array).append(t)


## Pièce couchée le long de X et longue de `length` : étirée d'un point à l'autre. `height` : échelle en hauteur.
func span(id: String, from: Vector3, to: Vector3, length: float = 1.0, height: float = 1.0) -> void:
	var along: Vector3 = to - from
	var side: Vector3 = along.cross(Vector3.UP).normalized()
	add(id, Transform3D(Basis(along / length, side.cross(along).normalized() * height, side), (from + to) * 0.5))


## `ranged` : pour ce qui est semé sur toute la carte. Les éléments sont regroupés par carrés de 30 m (hors champ, ils
## ne coûtent rien) ; les petits disparaissent au loin, d'autant plus tôt qu'ils sont petits, et ne portent pas d'ombre ;
## ceux qui ont une version « _loin » s'en servent dès 24 m.
func flush(parent: Node3D, ranged: bool = false) -> void:
	for id: String in _lists:
		var groups: Dictionary = {}
		for t: Transform3D in _lists[id]:
			var cell: Vector2i = Vector2i(roundi(t.origin.x / CELL), roundi(t.origin.z / CELL)) if ranged else Vector2i.ZERO
			if not groups.has(cell):
				groups[cell] = []
			(groups[cell] as Array).append(t)
		for cell: Vector2i in groups:
			var near: MultiMeshInstance3D = _instance(parent, id, groups[cell])
			if not ranged:
				continue
			var size: float = near.multimesh.mesh.get_aabb().size.length()
			var end: float = clampf(26.0 + size * 15.0, 38.0, 105.0) if size < 7.0 else 0.0
			near.visibility_range_end = end
			if size < 2.3:
				near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if DecorModels.has(id + DecorModels.FAR):
				near.visibility_range_end = 24.0
				var far: MultiMeshInstance3D = _instance(parent, id + DecorModels.FAR, groups[cell])
				far.visibility_range_begin = 24.0
				far.visibility_range_end = 95.0
				far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lists.clear()


func _instance(parent: Node3D, id: String, list: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = DecorModels.mesh(id)
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	parent.add_child(mmi)
	return mmi
