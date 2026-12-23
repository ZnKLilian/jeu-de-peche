class_name LodField
extends Node3D
## Semis d'éléments identiques (arbres, rochers…) : version détaillée près de la caméra, allégée au loin.
## Le lointain est découpé en un cœur et des secteurs : ceux qui sont hors champ ne coûtent rien.

const CORE: float = 58.0
## Marge (m) avant de repasser en version allégée, et déplacement de caméra qui relance le tri.
const MARGIN: float = 3.0
const STEP: float = 2.5

var _reach: float = 30.0
var _items: Array[Array] = []            # par variante : Transform3D
var _spots: Array[PackedInt32Array] = []  # par variante : secteur et rang de chaque élément, à la suite
var _is_near: Array[PackedByteArray] = []
var _near: Array[MultiMesh] = []
var _far: Dictionary = {}                 # Vector2i(variante, secteur) -> MultiMesh
var _last := Vector3.INF


## `lists` : positions par variante. `reach` : distance (m) de la version détaillée, en qualité haute.
func setup(near: Array[Mesh], far: Array[Mesh], lists: Array, reach: float, center: Vector2, sectors: int = 0) -> void:
	_reach = reach
	for v in near.size():
		var list: Array = lists[v]
		var by_sector: Dictionary = {}
		var spots := PackedInt32Array()
		for t: Transform3D in list:
			var rel := Vector2(t.origin.x, t.origin.z) - center
			var s: int = 0
			if sectors > 0 and rel.length() >= CORE:
				s = 1 + int(wrapf(rel.angle(), 0.0, TAU) / TAU * sectors) % sectors
			if not by_sector.has(s):
				by_sector[s] = []
			spots.append(s)
			spots.append((by_sector[s] as Array).size())
			(by_sector[s] as Array).append(t)
		_items.append(list)
		_spots.append(spots)
		var flags := PackedByteArray()
		flags.resize(list.size())
		_is_near.append(flags)
		for s: int in by_sector:
			var mm: MultiMesh = _instance(far[v], (by_sector[s] as Array).size())
			for i in mm.instance_count:
				mm.set_instance_transform(i, by_sector[s][i])
			_far[Vector2i(v, s)] = mm
		var close: MultiMesh = _instance(near[v], list.size())
		close.visible_instance_count = 0
		_near.append(close)
	EventBus.graphics_changed.connect(func() -> void: _last = Vector3.INF)


func _instance(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
	return mm


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_to(_last) > STEP:
		_last = camera.global_position
		_sort(_last)


func _sort(at: Vector3) -> void:
	var reach: float = _reach * {GameOptions.LOW: 0.5, GameOptions.MEDIUM: 0.75, GameOptions.HIGH: 1.0}[GameOptions.level()]
	for v in _items.size():
		var flags: PackedByteArray = _is_near[v]
		var n: int = 0
		for i in _items[v].size():
			var t: Transform3D = _items[v][i]
			var close: bool = t.origin.distance_to(at) < reach + (MARGIN if flags[i] == 1 else 0.0)
			if close:
				_near[v].set_instance_transform(n, t)
				n += 1
			if close != (flags[i] == 1):
				flags[i] = int(close)
				# Une seule des deux versions est visible : l'autre est réduite à un point.
				var mm: MultiMesh = _far[Vector2i(v, _spots[v][i * 2])]
				mm.set_instance_transform(_spots[v][i * 2 + 1], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), t.origin) if close else t)
		_is_near[v] = flags
		_near[v].visible_instance_count = n
