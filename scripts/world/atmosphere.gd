class_name Atmosphere
extends Node3D
## L'air du jeu : la brume (`atmosphere.gdshader`), le vent et ce qu'il porte. Un seul vent pour tout : il souffle
## par rafales, pousse les bancs de brume, courbe les arbres et l'herbe l'un après l'autre (paramètres globaux
## `rafale` et `derive`), emporte les feuilles et enfle dans le son. Des papillons de nuit tournent autour des lampes.

const LAMPS: int = 10
const LAMP_REACH: float = 75.0          ## au-delà, une lampe n'éclaire plus la brume (m)
const WATER_LAMPS: int = 16              ## traînées sur l'eau : on y voit aussi les lanternes d'en face
const WATER_REACH: float = 130.0
const WIND: Vector2 = Vector2(0.86, 0.51)  ## direction du vent (x, z)
const STEPS: Dictionary = {GameOptions.LOW: 5, GameOptions.MEDIUM: 6, GameOptions.HIGH: 14}
const MOTHS: int = 24

## Force du vent (0 à 1), rafales comprises.
static var wind_force: float = 0.2   ## la même, lisible de partout (ailes des moulins)
var gust: float = 0.2:
	set(value):
		gust = value
		wind_force = value
var _material: ShaderMaterial
var _veil: MeshInstance3D
var _rig: LightingRig
var _zone: PondZone
var _watcher: SkyWatcher
var _lights: Array[OmniLight3D] = []
var _near: Array[OmniLight3D] = []
var _ahead: Array[OmniLight3D] = []     ## celles que le joueur a devant lui : elles seules se reflètent
var _pick_wait: float = 0.0
var _scan_wait: float = 0.0
var _drift: Vector2 = Vector2.ZERO
var _gust_t: float = 0.0
var _gust_length: float = 8.0
var _gust_peak: float = 0.0
var _calm: float = 5.0
var _time: float = 0.0
var _leaves: GPUParticles3D
var _motes: GPUParticles3D
var _moths: MultiMesh
var _rng := RandomNumberGenerator.new()


func setup(rig: LightingRig, watcher: SkyWatcher) -> void:
	_rig = rig
	_watcher = watcher
	_rng.randomize()
	var pal: Palette = Palette.get_default()
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/atmosphere.gdshader")
	_material.render_priority = 127   # par-dessus l'eau, les halos et les nappes
	_material.set_shader_parameter(&"mist_color", pal.air_mist)
	_material.set_shader_parameter(&"moon_color", pal.dread_moon)
	_material.set_shader_parameter(&"dread_color", pal.watcher_beam)
	_material.set_shader_parameter(&"bank_noise", _noise_texture())
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_veil = MeshInstance3D.new()
	_veil.name = "Brume"
	_veil.mesh = quad
	_veil.material_override = _material
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(_veil)
	_build_leaves(pal)
	_build_motes(pal)
	_build_moths(pal)
	_apply_quality()
	EventBus.graphics_changed.connect(_apply_quality)


## Carte en cours : la brume suit son relief et ses lampes.
func set_zone(zone: PondZone) -> void:
	_zone = zone
	for key: StringName in [&"height_map", &"map_span"]:
		_material.set_shader_parameter(key, zone.grass.material.get_shader_parameter(key))
	_material.set_shader_parameter(&"map_center", zone.pond_center)
	var haunts := PackedVector4Array()
	for place: Array in [[&"cimetiere", 19.0, 1.7], [&"hameau", 24.0, 0.85], [&"ferme", 20.0, 0.5]]:
		if zone.hamlet_sites.has(place[0]):
			var o: Vector3 = (zone.hamlet_sites[place[0]] as Transform3D).origin
			haunts.append(Vector4(o.x, o.z, place[1], place[2]))
		else:
			haunts.append(Vector4(0.0, 0.0, 1.0, 0.0))
	_material.set_shader_parameter(&"haunts", haunts)
	_near.clear()
	_scan_wait = 0.0


func _apply_quality() -> void:
	_material.set_shader_parameter(&"steps", STEPS[GameOptions.level()])
	_leaves.amount_ratio = 0.5 if GameOptions.level() == GameOptions.LOW else 1.0
	_motes.amount_ratio = _leaves.amount_ratio


static func _noise_texture() -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 12
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.011
	n.fractal_octaves = 4
	return ImageTexture.create_from_image(n.get_seamless_image(256, 256))


# --- Ce que le vent porte -----------------------------------------------------------------

func _build_leaves(pal: Palette) -> void:
	_leaves = GPUParticles3D.new()
	_leaves.amount = 34
	_leaves.lifetime = 7.0
	_leaves.preprocess = 7.0
	_leaves.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(15.0, 3.0, 15.0)
	m.direction = Vector3(WIND.x, -0.2, WIND.y)
	m.spread = 25.0
	m.initial_velocity_min = 0.3
	m.initial_velocity_max = 1.1
	m.angular_velocity_min = -220.0
	m.angular_velocity_max = 220.0
	m.angle_max = 360.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.6
	m.turbulence_noise_scale = 3.0
	m.turbulence_influence_min = 0.05
	m.turbulence_influence_max = 0.16
	m.scale_min = 0.6
	m.scale_max = 1.3
	_leaves.process_material = m
	var leaf := LowPolyMesh.new()
	var brown: Color = pal.wood.lerp(pal.accent, 0.25).darkened(0.2)
	for s: float in [-1.0, 1.0]:   # deux moitiés repliées le long de la nervure
		leaf.double_tri(Vector3(-0.055, 0.0, 0.0), Vector3(0.0, 0.014, s * 0.028), Vector3(0.06, 0.0, 0.0), brown.lightened(0.06 * s), Vector3.UP, 0.001)
	_leaves.draw_pass_1 = leaf.commit(LowPolyShapes.MATTE)
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leaves.visibility_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	add_child(_leaves)


## Poussières et gouttelettes en suspension, visibles surtout près des lampes.
func _build_motes(pal: Palette) -> void:
	_motes = GPUParticles3D.new()
	_motes.amount = 130
	_motes.lifetime = 9.0
	_motes.preprocess = 9.0
	_motes.local_coords = false
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(9.0, 2.6, 9.0)
	m.direction = Vector3(WIND.x, 0.15, WIND.y)
	m.spread = 60.0
	m.initial_velocity_min = 0.04
	m.initial_velocity_max = 0.22
	m.gravity = Vector3.ZERO
	m.scale_min = 0.5
	m.scale_max = 1.6
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.2, 1.0))
	fade.add_point(Vector2(0.8, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = fade
	m.scale_curve = ct
	_motes.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.016
	var mat := StandardMaterial3D.new()
	mat.albedo_color = pal.folk_mist
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _dot_texture(24, 0.0)
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA  # un grain collé à la caméra ferait une grosse tache
	mat.distance_fade_min_distance = 0.8
	mat.distance_fade_max_distance = 2.6
	mat.emission_enabled = true
	mat.emission = pal.folk_mist
	mat.emission_energy_multiplier = 0.10
	mat.backlight_enabled = true
	mat.backlight = Color.WHITE
	q.material = mat
	_motes.draw_pass_1 = q
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.visibility_aabb = AABB(Vector3.ONE * -30.0, Vector3.ONE * 60.0)
	add_child(_motes)


## Tache douce ; `ragged` : bords effilochés (fumée).
static func _dot_texture(size: int, ragged: float) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 2.6 / size
	var img := Image.create(size, size, true, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5) / size * 2.0 - Vector2.ONE
			var a: float = 1.0 - smoothstep(0.15, 1.0, p.length() + ragged * n.get_noise_2d(x, y))
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func smoke_texture() -> Texture2D:
	return _dot_texture(96, 0.75)


func _build_moths(pal: Palette) -> void:
	var b := LowPolyMesh.new()
	for s: float in [-1.0, 1.0]:
		b.double_tri(Vector3.ZERO, Vector3(s * 0.035, 0.016, -0.018), Vector3(s * 0.028, 0.012, 0.022), pal.folk_bone.darkened(0.15), Vector3.UP, 0.0008)
	_moths = MultiMesh.new()
	_moths.transform_format = MultiMesh.TRANSFORM_3D
	_moths.mesh = b.commit(LowPolyShapes.MATTE)
	_moths.instance_count = MOTHS
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _moths
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	add_child(mmi)


# --- Vie --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _rig == null:
		return
	_time += delta
	visible = cam.global_position.y > -50.0   # l'essai de descente a son eau à lui, loin sous la carte
	if not visible:
		return
	_blow(delta)
	var at: Vector3 = cam.global_position
	_leaves.global_position = at + Vector3(-WIND.x * 6.0, 3.0, -WIND.y * 6.0) - cam.global_basis.z * 8.0
	_motes.global_position = at - cam.global_basis.z * 6.0
	_choose_lamps(at, delta)
	_fly_moths()
	var glow: float = _watcher.presence * _watcher.eye_open() * (1.0 - _watcher.sunk())
	_material.set_shader_parameter(&"dread", glow)
	_material.set_shader_parameter(&"dread_dir", (_watcher.body.eye_world(0) - at).normalized())
	_material.set_shader_parameter(&"moon_dir", _rig.sun.basis.z)
	_material.set_shader_parameter(&"dim", 1.0 - _rig.dim())
	# Plus la menace monte, plus la brume se referme.
	_material.set_shader_parameter(&"low", lerpf(0.050, 0.095, _watcher.presence))
	_material.set_shader_parameter(&"high", lerpf(0.0028, 0.0046, _watcher.presence))


## Lève une rafale tout de suite (essais).
func debug_gust() -> void:
	_calm = 0.0


## Rafales : le vent retombe, puis se lève d'un coup et s'éteint lentement.
func _blow(delta: float) -> void:
	_calm -= delta
	if _calm <= 0.0:
		_gust_t = 0.0
		_gust_length = _rng.randf_range(6.0, 11.0)
		_gust_peak = _rng.randf_range(0.45, 0.95)
		_calm = _gust_length + _rng.randf_range(5.0, 14.0)
	_gust_t += delta
	var u: float = clampf(_gust_t / _gust_length, 0.0, 1.0)
	var swell: float = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.45, 1.0, u)) * _gust_peak
	gust = clampf(0.16 + 0.07 * sin(_time * 0.37) + 0.05 * sin(_time * 0.91) + swell, 0.0, 1.0)
	_drift += WIND * (0.35 + 3.4 * gust * gust) * delta
	RenderingServer.global_shader_parameter_set(&"rafale", gust)
	RenderingServer.global_shader_parameter_set(&"derive", _drift)
	AudioManager.gust = gust
	(_leaves.process_material as ParticleProcessMaterial).gravity = Vector3(WIND.x * 5.0 * gust, -0.55, WIND.y * 5.0 * gust)
	_leaves.speed_scale = 0.7 + 0.8 * gust


## Les lampes les plus présentes autour de la caméra : elles seules éclairent la brume.
func _choose_lamps(at: Vector3, delta: float) -> void:
	_scan_wait -= delta
	if _scan_wait <= 0.0:
		_scan_wait = 12.0
		_lights.clear()
		for n: Node in get_tree().current_scene.find_children("*", "OmniLight3D", true, false):
			_lights.append(n as OmniLight3D)
	_pick_wait -= delta
	if _pick_wait <= 0.0:
		_pick_wait = 0.2
		var found: Array[Array] = []
		for l: OmniLight3D in _lights:
			if is_instance_valid(l) and l.is_inside_tree() and l.is_visible_in_tree() and l.light_energy > 0.02:
				var d: float = l.global_position.distance_to(at)
				if d < WATER_REACH:
					found.append([d / sqrt(l.light_energy), l])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		_near.clear()
		_ahead.clear()
		var look: Vector3 = -get_viewport().get_camera_3d().global_basis.z
		for f: Array in found:
			var l: OmniLight3D = f[1]
			var to: Vector3 = l.global_position - at
			if _near.size() < LAMPS and to.length() < LAMP_REACH:
				_near.append(l)
			if _ahead.size() < WATER_LAMPS and to.dot(look) > to.length() * 0.3:
				_ahead.append(l)
	_material.set_shader_parameter(&"lamps", _lamp_spots(_near, at, LAMPS, LAMP_REACH))
	_material.set_shader_parameter(&"lamp_colors", _lamp_colors(_near, LAMPS))
	_zone.water.set_lamps(_lamp_spots(_ahead, at, WATER_LAMPS, WATER_REACH), _lamp_colors(_ahead, WATER_LAMPS), at)


func _lamp(from: Array[OmniLight3D], k: int) -> OmniLight3D:
	return from[k] if k < from.size() and is_instance_valid(from[k]) and from[k].is_inside_tree() else null


## Place et énergie des `count` premières lampes, éteintes en douceur au bout de `reach` mètres.
func _lamp_spots(from: Array[OmniLight3D], at: Vector3, count: int, reach: float) -> PackedVector4Array:
	var spots := PackedVector4Array()
	for k in count:
		var l: OmniLight3D = _lamp(from, k)
		if l == null or not l.is_visible_in_tree():
			spots.append(Vector4.ZERO)
			continue
		var p: Vector3 = l.global_position
		spots.append(Vector4(p.x, p.y, p.z, l.light_energy * (1.0 - smoothstep(reach * 0.6, reach, p.distance_to(at)))))
	return spots


func _lamp_colors(from: Array[OmniLight3D], count: int) -> PackedVector3Array:
	var colors := PackedVector3Array()
	for k in count:
		var l: OmniLight3D = _lamp(from, k)
		var c: Color = l.light_color.srgb_to_linear() if l != null else Color.BLACK
		colors.append(Vector3(c.r, c.g, c.b))
	return colors


func _fly_moths() -> void:
	for k in MOTHS:
		@warning_ignore("integer_division")
		var lamp: int = k / 4
		if lamp >= _near.size() or not is_instance_valid(_near[lamp]) or not _near[lamp].is_inside_tree():
			_moths.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO))
			continue
		var t: float = _time * (1.5 + 0.23 * (k % 7)) + k * 2.4
		var r: float = 0.24 + 0.16 * sin(t * 0.7 + k) + 0.3 * gust
		var off := Vector3(cos(t) * r, 0.12 * sin(t * 1.7 + k) + 0.05, sin(t * 1.13) * r)
		var flap: float = 0.35 + 0.65 * absf(sin(_time * 26.0 + k))
		_moths.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -t) * Basis.from_scale(Vector3(flap, 1.0, 1.0)), _near[lamp].global_position + off))
