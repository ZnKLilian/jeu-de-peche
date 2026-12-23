class_name LightingRig
extends Node3D
## Nuit sans fin : lune voilée, ambiance froide, brouillard proche et lourd, couleurs ternies.
## Le Guetteur (`SkyWatcher`) passe par `apply_watcher` : sa lueur rougit la nuit quand elle approche.

const SKY_SHADER: Shader = preload("res://shaders/sky.gdshader")

@export var sun_pitch_deg: float = -48.0
@export var sun_yaw_deg: float = -35.0
@export var sun_energy: float = 0.55
@export var ambient_energy: float = 0.5

var sun: DirectionalLight3D
var world_environment: WorldEnvironment

## Couleur de l'horizon : la brume dans laquelle baigne le Guetteur.
var horizon: Color = Palette.get_default().dread_horizon
var _sky_mat: ShaderMaterial
var _dim: float = 0.0
## Exposition de la nuit, multipliée par le réglage de luminosité du joueur.
const EXPOSURE: float = 1.05
var _ambient_base: Color
var _fog_base: Color
var _glow: float = 0.0


func _ready() -> void:
	add_to_group(&"eclairage")
	var pal: Palette = Palette.get_default()

	sun = DirectionalLight3D.new()
	sun.name = "Lune"
	sun.rotation_degrees = Vector3(sun_pitch_deg, sun_yaw_deg, 0.0)
	sun.light_color = pal.dread_moon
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
	sky_mat.set_shader_parameter("top_color", pal.dread_top)
	sky_mat.set_shader_parameter("mid_color", pal.dread_sky)
	sky_mat.set_shader_parameter("horizon_color", pal.dread_horizon)
	sky_mat.set_shader_parameter("sun_color", pal.dread_moon)
	sky_mat.set_shader_parameter("body_dir", sun.basis.z)
	sky_mat.set_shader_parameter("cloud_color", pal.cloud_dark)
	sky_mat.set_shader_parameter("cloud_rim", pal.cloud_rim)
	sky_mat.set_shader_parameter("eye_color", pal.watcher_eye)
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32  # ni reflets ni ambiance tirés du ciel : inutile de le calculer finement
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_ambient_base = pal.dread_ambient
	_fog_base = pal.dread_fog
	env.ambient_light_color = _ambient_base
	env.ambient_light_energy = ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = EXPOSURE * GameOptions.brightness
	# La nuit ternit les couleurs : moins de saturation, un peu plus de contraste (noirs lourds).
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.8
	env.adjustment_contrast = 1.14
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.1
	env.ssao_power = 1.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	# Brouillard proche : la rive d'en face se devine, les montagnes ne sont plus que des ombres.
	env.fog_light_color = _fog_base
	env.fog_density = 0.92
	env.fog_depth_begin = 16.0
	env.fog_depth_end = 210.0
	env.fog_depth_curve = 0.9
	env.fog_sky_affect = 0.0
	# Le brouillard s'éclaire vers la lune : toute la carte baigne dans une brume argentée.
	env.fog_sun_scatter = 0.18
	# Lampes, yeux et lune débordent un peu sur l'image, comme à travers un œil humide.
	env.glow_intensity = 0.55
	env.glow_strength = 0.95
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	world_environment = WorldEnvironment.new()
	world_environment.environment = env
	add_child(world_environment)
	_apply_quality()
	EventBus.graphics_changed.connect(_apply_quality)
	EventBus.brightness_changed.connect(func() -> void:
		world_environment.environment.tonemap_exposure = EXPOSURE * GameOptions.brightness)


## Qualité basse : sans ombres. La SSAO reste toujours allumée (allégée hors haute, dans GameOptions) :
## l'éteindre en cours de partie noircit les objets au matériau standard (pêcheur, barque, comptoir),
## constaté en captures avec Godot 4.7.2.
func _apply_quality() -> void:
	sun.shadow_enabled = GameOptions.level() > GameOptions.LOW
	world_environment.environment.glow_enabled = GameOptions.level() > GameOptions.LOW


## Lumière de la nuit, calculée par `NightCycle.state_at`.
func apply_daylight(s: Dictionary) -> void:
	sun_energy = s["light"]
	ambient_energy = s["ambient"]
	sun.rotation_degrees = Vector3(-float(s["height"]), float(s["yaw"]), 0.0)
	sun.light_color = s["light_color"]
	_ambient_base = s["ambient_color"]
	_apply_tint()
	_sky_mat.set_shader_parameter("top_color", s["top"])
	_sky_mat.set_shader_parameter("mid_color", s["sky"])
	horizon = s["horizon"]
	_sky_mat.set_shader_parameter("horizon_color", horizon)
	_sky_mat.set_shader_parameter("sun_color", s["light_color"])
	_sky_mat.set_shader_parameter("body_dir", sun.basis.z)
	_sky_mat.set_shader_parameter("disc", s["disc"])
	_sky_mat.set_shader_parameter("halo", float(s["halo"]) * float(s["disc"]))
	_sky_mat.set_shader_parameter("moon", 1.0 if s["moon"] else 0.0)
	_sky_mat.set_shader_parameter("stars", smoothstep(0.55, 1.0, float(s["night"])))
	_apply_energy()


## Lueur du Guetteur, calculée par `SkyWatcher` ; `head` : direction de sa tête vue de la caméra.
func apply_watcher(w: Dictionary, head: Vector3) -> void:
	_sky_mat.set_shader_parameter("watcher_dir", head)
	_sky_mat.set_shader_parameter("watcher_rise", float(w["rise"]) * (1.0 - float(w["hidden"])))
	_glow = w["glow"]
	_apply_tint()


## Part d'obscurité en cours (voir `set_dim`).
func dim() -> float:
	return _dim


## Plus la silhouette est proche, plus sa lueur rougit l'ambiance et le brouillard.
func _apply_tint() -> void:
	var eye: Color = Palette.get_default().watcher_eye
	var env: Environment = world_environment.environment
	env.ambient_light_color = _ambient_base.lerp(eye, 0.16 * _glow)
	env.fog_light_color = _fog_base.lerp(eye.darkened(0.6), 0.22 * _glow)


## Assombrit encore la scène (0 = normal, 1 = noir) : le temps d'une prise légendaire.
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
