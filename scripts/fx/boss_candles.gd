class_name BossCandles
extends Node3D
## Bougies et ex-voto plantés dans le dos de la Vieille Mère. Elles restent allumées sous l'eau ;
## en phase 3 du combat elles s'éteignent une à une (`set_lit`), et se rallument quand on la sort.
## À poser comme enfant du modèle du poisson (repère du modèle : tête vers +X, dos vers +Y) ;
## `world_scale` est l'échelle de ce modèle, pour garder des bougies de taille réelle.

const COUNT: int = 7
## Position de chaque bougie le long du corps (0 = queue, 1 = museau) et de côté (part de la largeur).
const SPOTS: Array[Vector2] = [Vector2(0.24, 0.1), Vector2(0.31, -0.25), Vector2(0.39, 0.2), Vector2(0.46, -0.1),
	Vector2(0.53, 0.28), Vector2(0.74, -0.2), Vector2(0.8, 0.15)]
## Ordre d'extinction (la première de la liste s'éteint en premier).
const OUT_ORDER: Array[int] = [0, 6, 2, 4, 1, 5, 3]
const LIGHT_ENERGY: float = 0.9

static var _flame_mesh: ArrayMesh

var lit: int = COUNT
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
	var rng := RandomNumberGenerator.new()
	rng.seed = 4407
	var L: float = fish.length
	var H: float = L * fish.height_ratio
	var W: float = L * fish.width_ratio
	var u: float = 1.0 / world_scale  # 1 m réel dans le repère du modèle
	if _flame_mesh == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = pal.folk_flame
		var fb := LowPolyMesh.new()
		LowPolyShapes.lathe(fb, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.013, 0.014), Vector2(0.015, 0.03),
			Vector2(0.009, 0.052), Vector2(0.0, 0.075)]), 6, PackedColorArray([Color.WHITE]), Transform3D.IDENTITY)
		_flame_mesh = fb.commit(mat)
	var b := LowPolyMesh.new()
	for i in COUNT:
		var t: float = SPOTS[i].x
		var r: float = FishMeshBuilder.radius_at(t, fish.head_bluntness)
		var side: float = SPOTS[i].y
		# Sur le dos, un peu enfoncée dans la peau, penchée selon le côté.
		var root := Vector3((t - 0.5) * L, H * 0.5 * r * sqrt(maxf(1.0 - side * side, 0.0)) - 0.02 * u,
			side * W * 0.5 * r)
		var up := Vector3(rng.randf_range(-0.12, 0.12), 1.0, side * 0.6).normalized()
		var height: float = rng.randf_range(0.1, 0.18) * u
		var top: Vector3 = root + up * height
		LowPolyShapes.limb(b, root, top, 0.022 * u, 0.019 * u, 6, pal.folk_wax, rng, 0.04, 0.0)
		# Coulures de cire au pied.
		LowPolyShapes.blob(b, root + up * 0.01 * u, Vector3(0.035, 0.012, 0.035) * u, 0, pal.folk_wax.darkened(0.08), rng, 0.2)
		var flame := MeshInstance3D.new()
		flame.mesh = _flame_mesh
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.transform = Transform3D(LowPolyShapes.basis_from_y(up).scaled(Vector3.ONE * 1.3 * u), top + up * 0.004 * u)
		add_child(flame)
		_flames.append(flame)
	# Ex-voto : petites plaques de laiton ficelées entre les bougies.
	for k in 4:
		var t: float = 0.27 + 0.16 * k
		var r: float = FishMeshBuilder.radius_at(t, fish.head_bluntness)
		var side: float = -0.35 if k % 2 == 0 else 0.35
		var at := Vector3((t - 0.5) * L, H * 0.5 * r * 0.93, side * W * 0.5 * r)
		var tilt := Basis(Vector3.RIGHT, side * 1.1) * Basis(Vector3.UP, rng.randf_range(-0.4, 0.4))
		LowPolyShapes.beveled_box(b, Transform3D(tilt, at), Vector3(0.07, 0.005, 0.09) * u, 0.004 * u,
			pal.fisher_brass, rng, 0.08)
		LowPolyShapes.limb(b, at, at + Vector3(0.04, 0.02, -side * 0.06) * u, 0.004 * u, 0.004 * u, 4, pal.folk_rope)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
	_light = OmniLight3D.new()
	_light.light_color = pal.folk_flame
	_light.omni_range = 3.2
	_light.omni_attenuation = 1.4
	_light.light_specular = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(-0.05 * L, H * 0.9, 0.0)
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
	if GameOptions.reduce_flashes:
		return
	for k in _flames.size():
		var f: MeshInstance3D = _flames[k]
		if f.visible:
			var s: float = 1.0 + 0.18 * sin(_time * (8.0 + k * 1.3) + k) + 0.08 * sin(_time * 19.0 + k * 2.1)
			f.scale = Vector3(f.scale.x, f.scale.x * s, f.scale.z)
	_light.light_energy = LIGHT_ENERGY * float(lit) / float(COUNT) * (0.9 + 0.1 * sin(_time * 11.0))
