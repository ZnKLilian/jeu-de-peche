class_name LightHalo
extends MeshInstance3D
## Halo lumineux autour d'une lampe (lanterne, fenêtre, bougie, feu) : il suit à chaque image l'intensité
## de sa lumière, donc son vacillement, ses défaillances et son extinction, sans code de plus côté lampe.
## Un disque additif tourné vers la caméra (`light_halo.gdshader`) : presque gratuit, même en qualité Basse.

const SHADER: Shader = preload("res://shaders/light_halo.gdshader")

static var _quad: QuadMesh

var _light: Light3D
var _gain: float = 1.0
var _material: ShaderMaterial
var _last: float = -1.0


## Ajoute un halo à `light` (déjà dans l'arbre) : rayon `radius` (m), force `gain` par unité d'énergie.
## `at` : position dans le repère du parent de la lampe (par défaut, sur la lampe).
static func attach(light: Light3D, radius: float, gain: float = 0.35, at: Variant = null) -> LightHalo:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2.0, 2.0)
	var halo := LightHalo.new()
	halo.name = "Halo"
	halo._light = light
	halo._gain = gain
	halo.mesh = _quad
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin = radius * 2.0
	halo._material = ShaderMaterial.new()
	halo._material.shader = SHADER
	halo._material.set_shader_parameter("halo_color", light.light_color)
	halo._material.set_shader_parameter("radius", radius)
	halo._material.set_shader_parameter("fade_end", maxf(light.distance_fade_begin + light.distance_fade_length, 30.0)
		if light.distance_fade_enabled else 90.0)
	halo.material_override = halo._material
	halo.position = (at as Vector3) if at != null else light.position
	light.get_parent().add_child(halo)
	return halo


func _process(_delta: float) -> void:
	if _light == null:
		return
	var e: float = _light.light_energy * _gain if _light.visible and _light.is_visible_in_tree() else 0.0
	visible = e > 0.005
	if not is_equal_approx(e, _last):
		_last = e
		_material.set_shader_parameter("intensity", e)
