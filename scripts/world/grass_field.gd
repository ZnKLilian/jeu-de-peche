class_name GrassField
extends Node3D
## Herbe dense sur toute la prairie à coût constant : des carrés de touffes suivent la caméra,
## et le shader pose chaque touffe sur le sol (cartes de hauteur et de teinte fournies par la zone).

const SHADER: Shader = preload("res://shaders/grass.gdshader")
const CHUNK: float = 10.0
const RADIUS: int = 6              ## en carrés, autour de la caméra
const TUFTS_PER_SIDE: int = 34     ## touffes par côté d'un carré proche
const FAR_SHARE: float = 0.3       ## part des touffes gardée dans les carrés lointains

## Position des pieds du pêcheur : l'herbe s'y couche.
var walker: Vector3 = Vector3(0.0, -100.0, 0.0)
var material: ShaderMaterial

## Touffes de plus en plus clairsemées : le shader fait rétrécir chaque touffe jusqu'à disparaître à une distance qui
## dépend de son rang. Un carré lointain ne dessine donc que les touffes qui y sont encore visibles.
const LEVELS: int = 14
const REACH_NEAR: float = 15.0     ## distance où disparaît la dernière touffe (mêmes valeurs que dans le shader)
const REACH_FAR: float = 58.0      ## et la première
const STEP: float = 1.5            ## déplacement de la caméra qui refait le choix

var _levels: Array[MultiMesh] = []
var _share: float = 1.0
var _last := Vector2.INF
var _chunks: Array[MultiMeshInstance3D] = []
var _center := Vector2i(1 << 20, 0)
## Rayon (en carrés) de l'herbe visible et des carrés denses, selon la qualité graphique.
var _radius: int = RADIUS
var _near_radius: int = 3


func setup(rng: RandomNumberGenerator, height_map: Texture2D, tint_map: Texture2D, map_span: float,
		path_map: Texture2D, path_span: float, pond_center: Vector2) -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("height_map", height_map)
	material.set_shader_parameter("tint_map", tint_map)
	material.set_shader_parameter("path_map", path_map)
	material.set_shader_parameter("map_span", map_span)
	material.set_shader_parameter("path_span", path_span)
	material.set_shader_parameter("pond_center", pond_center)
	_build_multimeshes(rng)
	for i in (RADIUS * 2 + 1) * (RADIUS * 2 + 1):
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = _levels[0]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-0.8, -4.0, -0.8) - Vector3(CHUNK, 0.0, CHUNK) * 0.5,
			Vector3(CHUNK + 1.6, 34.0, CHUNK + 1.6))
		add_child(mmi)
		_chunks.append(mmi)
	_apply_quality()
	EventBus.graphics_changed.connect(_apply_quality)


## Basse : herbe clairsemée et proche ; moyenne : un peu moins dense et moins loin ; haute : tout.
func _apply_quality() -> void:
	var lvl: int = GameOptions.level()
	var share: float = {GameOptions.LOW: 0.3, GameOptions.MEDIUM: 0.6, GameOptions.HIGH: 1.0}[lvl]
	_radius = {GameOptions.LOW: 3, GameOptions.MEDIUM: 5, GameOptions.HIGH: RADIUS}[lvl]
	_near_radius = {GameOptions.LOW: 1, GameOptions.MEDIUM: 2, GameOptions.HIGH: 3}[lvl]
	_share = share
	_last = Vector2.INF
	_center = Vector2i(1 << 20, 0)  # replace les carrés à la prochaine image


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	material.set_shader_parameter("walker", walker)
	var at: Vector3 = camera.global_position
	var here := Vector2(at.x, at.z)
	if here.distance_to(_last) < STEP:
		return
	_last = here
	var center := Vector2i(roundi(at.x / CHUNK), roundi(at.z / CHUNK))
	var moved: bool = center != _center
	_center = center
	var i: int = 0
	for dz in range(-RADIUS, RADIUS + 1):
		for dx in range(-RADIUS, RADIUS + 1):
			var cell: Vector2i = center + Vector2i(dx, dz)
			var mmi: MultiMeshInstance3D = _chunks[i]
			i += 1
			if moved:
				# Un quart de tour différent par carré : le motif ne se répète pas.
				var turn: int = posmod(hash(cell), 4)
				mmi.transform = Transform3D(Basis(Vector3.UP, turn * PI * 0.5), Vector3(cell.x * CHUNK, 0.0, cell.y * CHUNK))
			var most: float = _share if maxi(absi(dx), absi(dz)) <= _near_radius else _share * FAR_SHARE
			# Du point du carré le plus proche : plus loin que `reach(rang)`, une touffe n'a plus de taille.
			var gap: Vector2 = ((here - Vector2(cell) * CHUNK).abs() - Vector2.ONE * CHUNK * 0.5).max(Vector2.ZERO)
			var left: float = clampf((REACH_FAR - gap.length() + STEP + 0.5) / (REACH_FAR - REACH_NEAR), 0.0, 1.0)
			var level: int = ceili(minf(most, left * left) * LEVELS)
			mmi.visible = level > 0 and dx * dx + dz * dz <= (_radius + 1) * (_radius + 1)
			if level > 0:
				mmi.multimesh = _levels[level - 1]


func _build_multimeshes(rng: RandomNumberGenerator) -> void:
	var spots: Array[Vector2] = []
	var step: float = CHUNK / TUFTS_PER_SIDE
	for a in TUFTS_PER_SIDE:
		for b in TUFTS_PER_SIDE:
			spots.append(Vector2((a + rng.randf()) * step, (b + rng.randf()) * step) - Vector2.ONE * CHUNK * 0.5)
	for i in range(spots.size() - 1, 0, -1):  # mélange : les premières touffes sont celles qu'on garde au loin
		var j: int = rng.randi_range(0, i)
		var tmp: Vector2 = spots[i]
		spots[i] = spots[j]
		spots[j] = tmp
	var tuft: ArrayMesh = _tuft(rng)
	for k in LEVELS:
		_levels.append(_new_multimesh(tuft, ceili(spots.size() * float(k + 1) / LEVELS)))
	for i in spots.size():
		var rank: float = float(i) / float(spots.size())
		var s: float = rng.randf_range(0.75, 1.25)
		var xform := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)),
			Vector3(spots[i].x, 0.0, spots[i].y))
		var custom := Color(rank, rng.randf(), rng.randf(), 0.0)
		for mm: MultiMesh in _levels:
			if i < mm.instance_count:
				mm.set_instance_transform(i, xform)
				mm.set_instance_custom_data(i, custom)


func _new_multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	return mm


## Touffe de brins larges et effilés. Couleur : r = hauteur le long du brin, g = écart de teinte du brin.
func _tuft(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var a: float = TAU * (float(k) + rng.randf_range(-0.3, 0.3)) / 6.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x) * rng.randf_range(0.024, 0.034)
		var base: Vector3 = out * rng.randf_range(0.02, 0.09)
		var tip: Vector3 = base + out * rng.randf_range(0.04, 0.13) + Vector3.UP * rng.randf_range(0.17, 0.32)
		var tone: float = rng.randf()
		for v: Array in [[base - side, 0.0], [base + side, 0.0], [tip, 1.0]]:
			st.set_color(Color(v[1], tone, 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, material)
	return mesh
