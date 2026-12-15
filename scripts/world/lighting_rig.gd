class_name LightingRig
extends Node3D
## Soleil chaud, ambiance froide, ombres douces, SSAO discret, brouillard léger, tonemapping AgX.

@export var sun_pitch_deg: float = -48.0
@export var sun_yaw_deg: float = -35.0
@export var sun_energy: float = 1.15
@export var ambient_energy: float = 0.7

var sun: DirectionalLight3D
var world_environment: WorldEnvironment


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
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = pal.sky
	sky_mat.sky_horizon_color = pal.sky_horizon
	sky_mat.ground_horizon_color = pal.sky_horizon
	sky_mat.ground_bottom_color = pal.sky
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = pal.ambient
	env.ambient_light_energy = ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.1
	env.ssao_power = 1.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = pal.sky_horizon
	env.fog_density = 1.0
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 480.0
	env.fog_depth_curve = 1.4
	env.glow_enabled = false

	world_environment = WorldEnvironment.new()
	world_environment.environment = env
	add_child(world_environment)


## Assombrit la scène (0 = normal, 1 = nuit) : le temps d'une prise légendaire.
func set_dim(amount: float) -> void:
	var k: float = 1.0 - clampf(amount, 0.0, 1.0)
	sun.light_energy = sun_energy * k
	var env: Environment = world_environment.environment
	env.ambient_light_energy = ambient_energy * k
	env.background_energy_multiplier = k
	env.fog_light_energy = k
