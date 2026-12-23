class_name NearField
extends Node3D
## Sous-bois : des milliers de petites plantes dont seules celles qui entourent la caméra sont dessinées,
## détaillées tout près, allégées un peu plus loin, absentes au-delà (la brume et l'herbe les cachent).
## Le coût ne dépend donc pas de la taille de la carte. Le tri se fait par famille, une à la fois.

const REACH: float = 13.0      ## version détaillée (m), en qualité haute
const LIMIT: float = 46.0      ## au-delà, plus rien
const STEP: float = 2.0        ## déplacement de la caméra qui relance le tri

var count: int = 0

var _cells: Array[Dictionary] = []       # par famille : Vector2i -> Array[Transform3D]
var _near: Array[MultiMesh] = []
var _far: Array[MultiMesh] = []          # null : la famille n'a pas de version allégée
var _limits: Array[float] = []           # distance où la famille disparaît : un champignon ne se voit pas à 30 m
var _last := Vector3.INF
var _turn: int = -1

const CELL: float = 12.0
## Familles assez grandes pour porter une ombre.
const TALL: Array[String] = ["arbuste", "jeune_sapin", "haie", "pommier"]


## `lists` : nom du modèle -> Array[Transform3D].
func setup(lists: Dictionary) -> void:
	for id: String in lists:
		var cells: Dictionary = {}
		for t: Transform3D in lists[id]:
			var c := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
			if not cells.has(c):
				cells[c] = []
			(cells[c] as Array).append(t)
		count += (lists[id] as Array).size()
		_cells.append(cells)
		_limits.append(16.0 if id == "champignons" else (30.0 if id == "feuilles_mortes" else (34.0 if id.begins_with("lierre") else LIMIT)))
		var tall: bool = TALL.any(func(s: String) -> bool: return id.begins_with(s))
		_near.append(_instance(DecorModels.mesh(id), (lists[id] as Array).size(), tall))
		_far.append(_instance(DecorModels.mesh(id + DecorModels.FAR), (lists[id] as Array).size(), false) if DecorModels.has(id + DecorModels.FAR) else null)
	EventBus.graphics_changed.connect(func() -> void: _last = Vector3.INF)


func _instance(mesh: Mesh, amount: int, shadows: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = amount
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var at: Vector3 = camera.global_position
	var jump: bool = _last.distance_to(at) > 25.0   # changement de plan : tout, tout de suite
	if _turn < 0 and (jump or _last.distance_to(at) > STEP):
		_last = at
		_turn = 0
	if jump:
		for v in _cells.size():
			_sort(v)
		_turn = -1
	elif _turn >= 0:
		_sort(_turn)
		_turn = _turn + 1 if _turn + 1 < _cells.size() else -1


func _sort(v: int) -> void:
	var k: float = {GameOptions.LOW: 0.55, GameOptions.MEDIUM: 0.8, GameOptions.HIGH: 1.0}[GameOptions.level()]
	var reach: float = REACH * k
	var limit: float = minf(LIMIT, _limits[v]) * k
	var here := Vector2(_last.x, _last.z)
	var lo := Vector2i(((here - Vector2.ONE * limit) / CELL).floor())
	var hi := Vector2i(((here + Vector2.ONE * limit) / CELL).floor())
	var n: int = 0
	var f: int = 0
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			for t: Transform3D in _cells[v].get(Vector2i(cx, cy), []):
				var d: float = here.distance_to(Vector2(t.origin.x, t.origin.z))
				if d < reach or (_far[v] == null and d < limit):
					_near[v].set_instance_transform(n, t)
					n += 1
				elif d < limit:
					# Les dernières rétrécissent : elles sortent du sol au lieu de surgir.
					var s: float = 1.0 - smoothstep(limit * 0.8, limit, d)
					_far[v].set_instance_transform(f, t.scaled_local(Vector3.ONE * maxf(s, 0.01)))
					f += 1
	_near[v].visible_instance_count = n
	if _far[v] != null:
		_far[v].visible_instance_count = f
