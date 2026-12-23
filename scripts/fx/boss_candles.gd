class_name BossCandles
extends BossOrnament
## Flammes des bougies plantées dans le dos de la Vieille Mère (la cire et les ex-voto font partie du modèle).
## Elles restent allumées sous l'eau ;
## en phase 3 du combat elles s'éteignent une à une (`set_lit`), et se rallument quand on la sort.
## À poser comme enfant du modèle du poisson (repère du modèle : tête vers +X, dos vers +Y) ;
## `world_scale` est l'échelle de ce modèle, pour garder des bougies de taille réelle.

## Mèche de chaque bougie et sa direction, dans le repère du modèle (données par tools/blockbench/poissons.py).
const WICKS: Array[Vector3] = [Vector3(-0.3362, 0.1366, 0.0086), Vector3(-0.2472, 0.147, -0.0253), Vector3(-0.1404, 0.1385, 0.0207),
	Vector3(-0.0497, 0.1592, -0.0125), Vector3(0.0387, 0.1675, 0.0402), Vector3(0.3062, 0.1708, -0.0349), Vector3(0.3846, 0.1705, 0.0276)]
const WICK_UP: Array[Vector3] = [Vector3(0.0273, 0.9972, 0.0698), Vector3(-0.0027, 0.985, -0.1724), Vector3(0.0508, 0.9891, 0.1385),
	Vector3(0.0368, 0.9969, -0.0698), Vector3(-0.005, 0.9813, 0.1923), Vector3(-0.0901, 0.9863, -0.1381), Vector3(-0.0757, 0.9917, 0.1041)]
## Ordre d'extinction (la première de la liste s'éteint en premier).
const OUT_ORDER: Array[int] = [0, 6, 2, 4, 1, 5, 3]
const LIGHT_ENERGY: float = 0.9

static var _flame_mesh: ArrayMesh

var _fish: FishData
var _flames: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _time: float = 0.0


static func attach(fish_mesh: MeshInstance3D, fish: FishData, world_scale: float) -> BossCandles:
	var c := BossCandles.new()
	c.name = "Bougies"
	c._build(fish, maxf(world_scale, 0.01))
	fish_mesh.add_child(c)
	return c


func _build(fish: FishData, world_scale: float) -> void:
	var pal: Palette = Palette.get_default()
	_fish = fish
	var L: float = fish.length
	var u: float = 1.0 / world_scale  # 1 m réel dans le repère du modèle
	if _flame_mesh == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = pal.folk_flame
		var fb := LowPolyMesh.new()
		LowPolyShapes.lathe(fb, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.010, 0.008), Vector2(0.0145, 0.02), Vector2(0.015, 0.03),
			Vector2(0.011, 0.047), Vector2(0.005, 0.064), Vector2(0.0, 0.078)]), 12, PackedColorArray([Color.WHITE]), Transform3D.IDENTITY)
		_flame_mesh = fb.commit(mat)
	for i in COUNT:
		var flame := MeshInstance3D.new()
		flame.mesh = _flame_mesh
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.transform = Transform3D(LowPolyShapes.basis_from_y(WICK_UP[i].normalized()).scaled(Vector3.ONE * 1.3 * u), WICKS[i])
		add_child(flame)
		_flames.append(flame)
	_light = OmniLight3D.new()
	_light.light_color = pal.folk_flame
	_light.omni_range = 3.2
	_light.omni_attenuation = 1.4
	_light.light_specular = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(-0.05 * L, L * fish.height_ratio * 1.2, 0.0)
	add_child(_light)
	set_lit(COUNT)


## Nombre de bougies allumées (les autres sont soufflées, dans l'ordre d'OUT_ORDER).
func set_lit(n: int) -> void:
	lit = clampi(n, 0, COUNT)
	for k in COUNT:
		_flames[OUT_ORDER[k]].visible = k >= COUNT - lit
	_light.visible = lit > 0
	_light.light_energy = LIGHT_ENERGY * float(lit) / float(COUNT)


func _process(delta: float) -> void:
	_time += delta
	# Les flammes suivent la peau qui ondule : c'est ce script qui donne la phase de la nage au modèle.
	var body := get_parent() as MeshInstance3D
	var strength: Variant = body.get_instance_shader_parameter(&"swim") if body != null else null
	if strength != null:
		var phase: float = _time * FishModel.wave(_fish)[3]
		FishModel.set_phase(body, phase)
		for k in _flames.size():
			_flames[k].position.z = WICKS[k].z + FishModel.sway(_fish, WICKS[k].x, phase, float(strength))
	if GameOptions.reduce_flashes:
		return
	for k in _flames.size():
		var f: MeshInstance3D = _flames[k]
		if f.visible:
			var s: float = 1.0 + 0.18 * sin(_time * (8.0 + k * 1.3) + k) + 0.08 * sin(_time * 19.0 + k * 2.1)
			f.scale = Vector3(f.scale.x, f.scale.x * s, f.scale.z)
	_light.light_energy = LIGHT_ENERGY * float(lit) / float(COUNT) * (0.9 + 0.1 * sin(_time * 11.0))
