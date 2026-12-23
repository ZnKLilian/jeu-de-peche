class_name WaterSurface
extends MeshInstance3D
## Surface d'eau stylisée. Le temps est piloté d'ici pour que la hauteur calculée
## en GDScript (bouchon, nénuphars) suive exactement les vagues du shader.

const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")

@export var size: Vector2 = Vector2(40.0, 34.0)
@export var subdivisions: Vector2i = Vector2i(56, 48)
@export var wave_height: float = 0.075
@export var wave_scale: float = 0.35
@export var wave_speed: float = 0.8

var _material: ShaderMaterial
var _time: float = 0.0


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = subdivisions.x
	plane.subdivide_depth = subdivisions.y
	mesh = plane
	var pal: Palette = Palette.get_default()
	_material = ShaderMaterial.new()
	_material.shader = WATER_SHADER
	# Eau trouble de la nuit, pas le bleu d'un lagon.
	_material.set_shader_parameter("shallow_color", pal.murk_shallow)
	_material.set_shader_parameter("deep_color", pal.murk_deep)
	_material.set_shader_parameter("blood_color", pal.boss_blood)
	_material.set_shader_parameter("foam_color", pal.murk_foam)
	_material.set_shader_parameter("glint_color", pal.dread_moon)
	_material.set_shader_parameter("sky_color", pal.sky)
	_material.set_shader_parameter("wave_height", wave_height)
	_material.set_shader_parameter("wave_scale", wave_scale)
	_material.set_shader_parameter("wave_speed", wave_speed)
	_material.set_shader_parameter("horizon_color", pal.dread_horizon)
	_material.set_shader_parameter("ripples", _ripple_texture())
	_apply_quality()
	EventBus.graphics_changed.connect(_apply_quality)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Reflets de la scène : plus fins en haute qualité, absents en basse (il reste le ciel, la lune et les lampes).
func _apply_quality() -> void:
	_material.set_shader_parameter("ssr_steps", {GameOptions.LOW: 0, GameOptions.MEDIUM: 10, GameOptions.HIGH: 26}[GameOptions.level()])


static var _ripples: Texture2D


## Rides de la surface : relief continu bord à bord, converti en normales.
static func _ripple_texture() -> Texture2D:
	if _ripples == null:
		var n := FastNoiseLite.new()
		n.seed = 41
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.017
		n.fractal_octaves = 4
		n.fractal_gain = 0.55
		var img: Image = n.get_seamless_image(256, 256)
		img.convert(Image.FORMAT_RGBA8)
		img.bump_map_to_normal_map(9.0)
		img.generate_mipmaps()
		_ripples = ImageTexture.create_from_image(img)
	return _ripples


## Lampes devant la caméra (en `eye`), choisies par Atmosphere : leurs traînées sur l'eau. Tout ce qui ne dépend pas du
## pixel est calculé ici, une fois par image ; les lampes éteintes sont écartées.
func set_lamps(spots: PackedVector4Array, colors: PackedVector3Array, eye: Vector3) -> void:
	var axes := PackedVector4Array()
	var on: int = 0
	for i in spots.size():
		var s: Vector4 = spots[i]
		if s.w <= 0.001:
			continue
		var across := Vector2(s.x - eye.x, s.z - eye.z)
		var span: float = maxf(across.length(), 0.01)
		spots[on] = s
		colors[on] = colors[i]
		axes.append(Vector4(across.x / span, across.y / span, span, span * eye.y / maxf(eye.y + s.y, 0.1)))
		on += 1
	axes.resize(spots.size())
	_material.set_shader_parameter("lamps", spots)
	_material.set_shader_parameter("lamp_colors", colors)
	_material.set_shader_parameter("lamp_axes", axes)
	_material.set_shader_parameter("lamp_count", on)


func _process(delta: float) -> void:
	_time += delta
	_material.set_shader_parameter("u_time", _time)
	_material.set_shader_parameter("sparkle", 0.35 if GameOptions.reduce_flashes else 1.0)


## Couleur du ciel reprise au loin par la surface.
func set_sky(color: Color) -> void:
	_material.set_shader_parameter("sky_color", color)


## Direction de la lune (monde, vers la lune) : place le chemin de lune sur l'eau.
func set_moon(dir: Vector3) -> void:
	_material.set_shader_parameter("moon_dir", dir.normalized())


## Reflet des yeux de la silhouette du ciel : direction (monde) et force (0 : rien).
func set_eyes(dir: Vector3, glow: float, color: Color) -> void:
	_material.set_shader_parameter("eye_dir", dir.normalized())
	_material.set_shader_parameter("eye_glow", glow)
	_material.set_shader_parameter("eye_color", color)


## Eau qui rougit pendant le combat d'un boss (0 = normale, 1 = au plus rouge).
func set_blood(amount: float) -> void:
	_material.set_shader_parameter("blood", clampf(amount, 0.0, 1.0))


## Courant de surface (m/s, sur x et z) : les motifs de l'eau dérivent avec lui (nul à l'étang).
func set_flow(speed: Vector2) -> void:
	_material.set_shader_parameter("flow", speed)


## Oriente les vaguelettes en travers du regard (à l'installation sur un spot de pêche).
func face_view(forward: Vector3) -> void:
	var dir := Vector2(forward.x, forward.z)
	if dir.length() > 0.01:
		_material.set_shader_parameter("view_dir", dir.normalized())


## Hauteur de la surface (en coordonnées monde) au-dessus du point `p`.
func height_at(p: Vector3) -> float:
	return global_position.y + wave(Vector2(p.x, p.z), _time) * wave_height


func wave(p: Vector2, t: float) -> float:
	return sin(p.x * wave_scale + t * wave_speed) * 0.45 \
		+ sin((p.x * 0.6 + p.y * 0.8) * wave_scale * 1.7 - t * wave_speed * 1.3) * 0.3 \
		+ sin((p.y * 0.9 - p.x * 0.4) * wave_scale * 2.6 + t * wave_speed * 0.7) * 0.15 \
		+ sin((p.x * 0.8 - p.y * 0.6) * wave_scale * 4.5 + t * wave_speed * 1.9) * 0.1
