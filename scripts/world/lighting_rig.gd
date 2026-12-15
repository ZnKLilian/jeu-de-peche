class_name LightingRig
extends Node3D
## Soleil chaud, ambiance froide, ombres douces, SSAO discret, brouillard léger, tonemapping AgX.

const SKY_SHADER: Shader = preload("res://shaders/sky.gdshader")

@export var sun_pitch_deg: float = -48.0
@export var sun_yaw_deg: float = -35.0
@export var sun_energy: float = 1.75
@export var ambient_energy: float = 0.75

var sun: DirectionalLight3D
var world_environment: WorldEnvironment

var _sky_mat: ShaderMaterial
var _dim: float = 0.0


func _ready() -> void:
	add_to_group(&"eclairage")
	var pal: Palette = Palette.get_default()

	sun = DirectionalLight3D.new()
	sun.name = "Soleil"
	sun.rotation_degrees = Vector3(sun_pitch_deg, sun_yaw_deg, 0.0)
	sun.light_color = pal.sun
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_split_1 = 0.15
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun)

	var sky_mat := ShaderMaterial.new()
	_sky_mat = sky_mat
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("top_color", pal.sky_top)
	sky_mat.set_shader_parameter("mid_color", pal.sky)
	sky_mat.set_shader_parameter("horizon_color", pal.sky_horizon)
	sky_mat.set_shader_parameter("sun_color", pal.sun)
	sky_mat.set_shader_parameter("body_dir", sun.basis.z)
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32  # ni reflets ni ambiance tirés du ciel : inutile de le calculer finement
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = pal.ambient
	env.ambient_light_energy = ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	# AgX adoucit les hautes lumières mais délave la palette : on lui rend sa fraîcheur ensuite.
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.32
	env.adjustment_contrast = 1.08
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.1
	env.ssao_power = 1.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = pal.sky_horizon.lerp(pal.sky, 0.45)
	env.fog_density = 1.0
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 480.0
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	env.glow_enabled = false

	world_environment = WorldEnvironment.new()
	world_environment.environment = env
	add_child(world_environment)
	_apply_quality()
	EventBus.graphics_changed.connect(_apply_quality)


## Qualité basse : ni ombres ni SSAO ; moyenne : ombres plus proches en un seul plan, sans SSAO.
func _apply_quality() -> void:
	var lvl: int = GameOptions.level()
	sun.shadow_enabled = lvl > GameOptions.LOW
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if lvl == GameOptions.HIGH \
		else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 140.0 if lvl == GameOptions.HIGH else 60.0
	world_environment.environment.ssao_enabled = lvl == GameOptions.HIGH


## Lumière du moment, calculée par `DayCycle.state_at`.
func apply_daylight(s: Dictionary) -> void:
	sun_energy = s["light"]
	ambient_energy = s["ambient"]
	sun.rotation_degrees = Vector3(-float(s["height"]), float(s["yaw"]), 0.0)
	sun.light_color = s["light_color"]
	var env: Environment = world_environment.environment
	env.ambient_light_color = s["ambient_color"]
	env.fog_light_color = (s["horizon"] as Color).lerp(s["sky"], 0.45)
	_sky_mat.set_shader_parameter("top_color", s["top"])
	_sky_mat.set_shader_parameter("mid_color", s["sky"])
	_sky_mat.set_shader_parameter("horizon_color", s["horizon"])
	_sky_mat.set_shader_parameter("sun_color", s["light_color"])
	_sky_mat.set_shader_parameter("body_dir", sun.basis.z)
	_sky_mat.set_shader_parameter("disc", s["disc"])
	_sky_mat.set_shader_parameter("halo", float(s["halo"]) * float(s["disc"]))
	_sky_mat.set_shader_parameter("moon", 1.0 if s["moon"] else 0.0)
	_sky_mat.set_shader_parameter("stars", smoothstep(0.55, 1.0, float(s["night"])))
	_apply_energy()


## Assombrit la scène (0 = normal, 1 = nuit) : le temps d'une prise légendaire.
func set_dim(amount: float) -> void:
	_dim = clampf(amount, 0.0, 1.0)
	_apply_energy()


func _apply_energy() -> void:
	var k: float = 1.0 - _dim
	sun.light_energy = sun_energy * k
	var env: Environment = world_environment.environment
	env.ambient_light_energy = ambient_energy * k
	env.background_energy_multiplier = k
	env.fog_light_energy = k
