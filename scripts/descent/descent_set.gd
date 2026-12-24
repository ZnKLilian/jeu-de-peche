class_name DescentSet
extends Node3D
## Le gouffre sous une carte, vu de côté : la ligne et sa lanterne descendent de zone en zone. Construit loin sous la
## carte, avec sa propre caméra et sa propre brume. Ici : le fond lointain, la surface, la lanterne, les poussières, la caméra
## et la lumière d'ensemble. Chaque zone est un lieu sculpté (DescentPlace) ; ce qui y vit est dans DescentLife ; noms,
## couleurs et poissons viennent de la DescentMap (resources/descent/).

const STEP: float = 3.2                 ## hauteur d'un palier (m)
const LAMP: float = 5.0                 ## énergie de la lanterne
const CAM_Z: float = 11.4
const ABYSS: Shader = preload("res://shaders/descent_abyss.gdshader")
const SNOW: Shader = preload("res://shaders/descent_snow.gdshader")
const LINE: Shader = preload("res://shaders/descent_line.gdshader")
const EYE: Shader = preload("res://shaders/descent_eye.gdshader")
const TEXTURES: String = "res://assets/textures/descente/"

var map: DescentMap
var cam: Camera3D
var hook: Node3D
var life: DescentLife
var level: float = 0.0                  ## profondeur montrée (paliers, continue)
var panic: float = 0.0                  ## 1 pendant la frénésie
var shake: float = 0.0
var swing: float = 0.0
var risk: float = 0.0                   ## risque de casse du prochain cran (0 à 1)

var _env: Environment
var _abyss: ShaderMaterial
var _snow: ShaderMaterial
var _line: MeshInstance3D
var _line_mat: ShaderMaterial
var _lamp: OmniLight3D
var _glass: StandardMaterial3D
var _zones: Array[Node3D] = []          ## décor de chaque zone, caché quand on en est loin
var _at: Node3D                         ## zone en cours de construction
var _eyes: Array[MeshInstance3D] = []
var _spin: Array[Array] = []            ## [nœud, axe, vitesse]
var _sway: Array[Array] = []            ## [nœud, amplitude, vitesse, phase]
var _pulse: Array[Array] = []           ## [lumière, énergie, façon (DescentLayer.Beat), phase]
var _flakes: GPUParticles3D
var _rng := RandomNumberGenerator.new()
var _pal: Palette
var _time: float = 0.0
var _cam_level: float = 0.0
var _broken: bool = false
var _fall: Vector3
var _punch: float = 0.0                 ## seuil franchi : le champ s'ouvre et la clarté monte, un instant
var _lean: Vector2 = Vector2.ZERO
var _strain: float = 0.0
## Courant : les poussières et la ligne partent de côté (0 à l'étang).
var _flow: float = 0.0
## Présences à poser une fois DescentLife prête.
var life_later: Array[Callable] = []
## Lieux sculptés, un par zone.
var _places: Array[DescentPlace] = []


static func for_map(m: DescentMap) -> DescentSet:
	var out := DescentSet.new()
	out.map = m
	return out


func build() -> void:
	_pal = Palette.get_default()
	_rng.seed = 77
	_flow = map.flow
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_density = 0.030
	_env.fog_sky_affect = 0.0
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.3
	_env.glow_enabled = true
	_env.glow_intensity = 0.85
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 0.9
	cam = Camera3D.new()
	cam.environment = _env
	cam.fov = 50.0
	cam.far = 90.0
	add_child(cam)
	for k in map.layers.size():
		var zone := Node3D.new()
		zone.name = "Zone%d" % k
		add_child(zone)
		_zones.append(zone)
	_build_abyss()
	_build_surface()
	_build_places()
	_at = self
	life = DescentLife.new()
	add_child(life)
	life.build(self, _rng)
	for c: Callable in life_later:
		c.call()
	_build_hook()
	_build_snow()
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		_adopt(n as GeometryInstance3D)
	_process(0.0)
	cam.position = _cam_goal()


## La lune du jeu n'éclaire pas le gouffre (couche de rendu 2) ; seule la lanterne y porte des ombres.
func _adopt(g: GeometryInstance3D) -> void:
	g.layers = 2
	if _lamp != null and not _lamp.shadow_enabled:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Matières ----------------------------------------------------------------------------

func layer(k: int) -> DescentLayer:
	return map.layers[clampi(k, 0, map.layers.size() - 1)]


# --- Outils de décor -------------------------------------------------------------------------

func _top(k: int) -> float:
	return -map.start(k) * STEP


## Lampe et son halo. `beat` : façon de vivre (DescentLayer.Beat).
func _glow(at: Vector3, color: Color, energy: float, reach: float, radius: float = 1.1, beat: int = 0, parent: Node3D = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.light_specular = 0.35
	(parent if parent != null else _at).add_child(l)
	LightHalo.attach(l, radius, 0.16)
	if beat != 0:
		_pulse.append([l, energy, beat, _rng.randf() * TAU])
	return l


func _eye(at: Vector3, s: float, huge: bool = false, tilt: float = 0.0) -> void:
	var eye := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(s * 1.7, s)
	eye.mesh = q
	var m := ShaderMaterial.new()
	m.shader = EYE
	m.set_shader_parameter(&"seed", _rng.randf() * 9.0)
	eye.material_override = m
	eye.position = at
	eye.rotation.z = tilt
	if huge:
		eye.set_meta(&"huge", true)
	_at.add_child(eye)
	_eyes.append(eye)


## Poussières propres à une zone (spores, étincelles, braises…), sur toute sa hauteur.
func _motes(k: int, color: Color, amount: int, size: float, rise: float, spread: float = 5.5, energy: float = 1.5) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 6.0
	var high: float = layer(k).span * STEP
	p.position = Vector3(0.0, _top(k) - high * 0.5, -3.0)
	p.visibility_aabb = AABB(Vector3(-12.0, -high, -9.0), Vector3(24.0, high * 2.0, 18.0))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(spread, high * 0.5, 3.5)
	m.gravity = Vector3(_flow * 0.5, rise * 0.3, 0.0)
	m.direction = Vector3.UP
	m.spread = 60.0
	m.initial_velocity_min = absf(rise) * 0.3
	m.initial_velocity_max = absf(rise)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 2.2
	m.scale_min = 0.4
	m.scale_max = 1.5
	m.color_ramp = _fade_ramp()
	p.process_material = m
	p.draw_pass_1 = _dust_quad(size, color, energy)
	_zones[k].add_child(p)


func _dust_quad(size: float, color: Color, ambient: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := ShaderMaterial.new()
	m.shader = SNOW
	m.set_shader_parameter(&"lamp", _pal.deep_lantern)
	m.set_shader_parameter(&"tint", color)
	m.set_shader_parameter(&"ambient", ambient)
	m.set_shader_parameter(&"hook", Vector3(0.0, -99999.0, 0.0))
	q.material = m
	return q


static func _fade_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


# --- Le gouffre ------------------------------------------------------------------------------

func _build_abyss() -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(110.0, 64.0)
	mi.mesh = q
	_abyss = ShaderMaterial.new()
	_abyss.shader = ABYSS
	var n := NoiseTexture2D.new()
	n.width = 256
	n.height = 256
	n.seamless = true
	var f := FastNoiseLite.new()
	f.frequency = 0.012
	f.fractal_octaves = 4
	n.noise = f
	_abyss.set_shader_parameter(&"mist", n)
	mi.material_override = _abyss
	mi.position = Vector3(0.0, 0.0, -58.0)
	cam.add_child(mi)


func _build_places() -> void:
	for k in map.layers.size():
		var here := DescentPlace.new()
		_zones[k].add_child(here)
		here.build(String(map.layers[k].place), map.layers[k], position.y + _top(k), map.flow)
		here.position.y = _top(k)
		_animate(here, k)
		_places.append(here)


## Ce qui bouge dans un lieu sculpté, et ce qui y guette (clés de son .json, voir DescentPlace).
func _animate(here: DescentPlace, k: int) -> void:
	var d: Dictionary = here.data
	for l: Node in here.get_children():
		if l is OmniLight3D and l.has_meta(&"beat"):
			_pulse.append([l, (l as OmniLight3D).light_energy, l.get_meta(&"beat"), _rng.randf() * TAU])
	for o: Array in d.get("tourne", []):   # objet, puis tours par seconde
		var axle := Node3D.new()
		axle.position = Vector3(o[1], o[2], o[3])
		axle.rotation.y = o[4]
		here.add_child(axle)
		DecorModels.place(axle, o[0], Transform3D(Basis.from_scale(Vector3.ONE * float(o[5])), Vector3.ZERO))
		_spin.append([axle, Vector3.BACK, o[6]])
	for o: Array in d.get("balance", []):   # objet pendu par son origine, puis amplitude
		var pivot := Node3D.new()
		pivot.position = Vector3(o[1], o[2], o[3])
		here.add_child(pivot)
		DecorModels.place(pivot, o[0], Transform3D(Basis(Vector3.UP, o[4]).scaled(Vector3.ONE * float(o[5])), Vector3.ZERO))
		_sway.append([pivot, o[6], _rng.randf_range(0.6, 1.1), _rng.randf() * TAU])
	for o: Array in d.get("follets", []):   # feux errants : milieu, rayon, vitesse
		var pivot := Node3D.new()
		pivot.position = Vector3(o[0], o[1], o[2])
		here.add_child(pivot)
		_at = here
		_glow(Vector3(o[3], 0.3, 0.0), here.tint(here.data.get("teinte", "lueur")), 1.2, 4.2, 0.8, DescentLayer.Beat.BREATHES, pivot)
		_spin.append([pivot, Vector3(0.3, 1.0, 0.2).normalized(), o[4]])
	for o: Array in d.get("yeux", []):
		_at = _zones[k]
		_eye(Vector3(o[0], _top(k) + float(o[1]), o[2]), o[3], o[4], o[5])
	var dust: Array = d.get("poussieres", [])
	if not dust.is_empty():
		_motes(k, here.tint(dust[3]) if dust.size() > 3 else layer(k).glow, dust[0], dust[1], dust[2])
	if d.has("porte"):
		_at = _zones[k]
		_gate_rays(Vector3(d["porte"][0], _top(k) + float(d["porte"][1]), d["porte"][2]), _pal.deep_glow_pale)
	for o: Array in d.get("noyes", []):
		life_later.append(_drowned_at.bind(_zones[k], Vector3(o[0], _top(k) + float(o[1]), o[2])))
	for o: Array in d.get("griffes", []):
		life_later.append(_claw_at.bind(_zones[k], o[0], _top(k) + float(o[1]), o[2]))
	for o: Array in d.get("tentacules", []):
		life_later.append(_root_at.bind(_zones[k], o[0], _top(k) + float(o[1]), o[2], o[3], k))


## Rais qui s'échappent de la porte et tournent lentement.
func _gate_rays(at: Vector3, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 11:   # vers le haut seulement : en bas, il y a l'escalier, puis une autre zone
		var a: float = PI * (0.03 + 0.94 * k / 10.0)
		var w: float = _rng.randf_range(0.04, 0.11)
		var reach: float = _rng.randf_range(9.0, 17.0)
		for v: Array in [[0.0, 0.0, 0.26], [a - w, reach, 0.0], [a + w, reach, 0.0]]:
			st.set_color(Color(color, v[2]))
			st.add_vertex(Vector3(cos(v[0]), sin(v[0]), 0.0) * float(v[1]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	mi.material_override = m
	mi.position = at
	_at.add_child(mi)


## Place libre entre la ligne et le décor, du côté `side`, pour ce qui nage (m).
func room(side: float, y: float, z: float) -> float:
	var k: int = map.layer_index(-y / STEP)
	return _places[k].room(side, y - _top(k), z)


## Surface vue d'en dessous : une fenêtre sur la nuit et sa lune, brisée par les rides, et des rais qui en tombent.
func _build_surface() -> void:
	_at = _zones[0]
	var ripple := NoiseTexture2D.new()
	ripple.width = 256
	ripple.height = 256
	ripple.seamless = true
	ripple.normalize = true
	var f := FastNoiseLite.new()
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = 0.022
	f.fractal_octaves = 3
	f.domain_warp_enabled = true
	f.domain_warp_amplitude = 26.0
	ripple.noise = f
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 90.0)
	mi.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/descent_surface.gdshader")
	m.set_shader_parameter(&"ripple", ripple)
	m.set_shader_parameter(&"sky", _pal.deep_surface)
	m.set_shader_parameter(&"moon_color", _pal.deep_glow_pale)
	m.set_shader_parameter(&"deep", layer(0).water)
	mi.material_override = m
	mi.position = Vector3(0.0, 2.6, -30.0)
	_at.add_child(mi)
	for k in 6:
		var ray := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(_rng.randf_range(2.6, 5.2), 15.0)
		q.center_offset = Vector3(0.0, -7.5, 0.0)
		ray.mesh = q
		var rm := ShaderMaterial.new()
		rm.shader = preload("res://shaders/descent_rai.gdshader")
		rm.set_shader_parameter(&"ripple", ripple)
		rm.set_shader_parameter(&"tint", _pal.deep_ray)
		rm.set_shader_parameter(&"seed", _rng.randf())
		rm.set_shader_parameter(&"strength", _rng.randf_range(0.10, 0.22))
		ray.material_override = rm
		ray.position = Vector3(-9.0 + k * 3.0 + _rng.randf_range(-0.8, 0.8), 2.5, -2.5 - (k * 5 % 7) * 2.0)
		ray.rotation.z = 0.20
		_at.add_child(ray)
		_sway.append([ray, 0.03, _rng.randf_range(0.10, 0.25), _rng.randf() * TAU])


# --- Lanterne et poussières --------------------------------------------------------------------

func _build_hook() -> void:
	hook = Node3D.new()
	add_child(hook)
	DecorModels.place(hook, "lanterne", Transform3D(Basis.from_scale(Vector3.ONE * 1.5),
		Vector3.ZERO)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := LowPolyMesh.new()
	LowPolyShapes.lathe(glass, PackedVector2Array([Vector2(0.0, -0.6), Vector2(0.12, -0.6), Vector2(0.142, -0.42), Vector2(0.12, -0.28),
		Vector2(0.0, -0.27)]), 14, PackedColorArray([_pal.lamp_glass]), Transform3D.IDENTITY)
	_glass = StandardMaterial3D.new()
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.albedo_color = _pal.deep_lantern
	LowPolyShapes.make_instance(hook, glass.commit(_glass), Transform3D.IDENTITY, false)
	var b := LowPolyMesh.new()
	var prev := Vector3(0.0, -0.72, 0.0)
	for k in range(1, 12):
		var a: float = k / 11.0
		var at := Vector3(sin(a * 4.2) * 0.17, -0.72 - 0.42 * minf(a * 2.0, 1.0) + (0.20 * (1.0 - cos((a - 0.5) * 3.6)) if a > 0.5 else 0.0), 0.0)
		LowPolyShapes.limb(b, prev, at, 0.02, 0.018 if k < 11 else 0.004, 8, _pal.folk_bone)
		prev = at
	LowPolyShapes.make_instance(hook, b.commit_smooth(LowPolyShapes.MATTE, 80.0), Transform3D.IDENTITY, false)
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0.0, -0.4, 1.0)
	_lamp.light_color = _pal.deep_lantern
	_lamp.omni_range = 15.0
	_lamp.omni_attenuation = 1.15
	_lamp.light_energy = LAMP
	_lamp.shadow_enabled = GameOptions.level() >= 2
	_lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_lamp.shadow_blur = 1.6
	hook.add_child(_lamp)
	LightHalo.attach(_lamp, 1.5, 0.055, Vector3(0.0, -0.65, 0.1))
	_line = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.016
	c.bottom_radius = 0.016
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 48
	_line.mesh = c
	_line_mat = ShaderMaterial.new()
	_line_mat.shader = LINE
	_line_mat.set_shader_parameter(&"calm", _pal.folk_bone.lightened(0.25))
	_line_mat.set_shader_parameter(&"danger", _pal.ui_ember.lightened(0.1))
	_line.material_override = _line_mat
	_line.extra_cull_margin = 2.0
	add_child(_line)


func _build_snow() -> void:
	_flakes = GPUParticles3D.new()
	_flakes.amount = 420 if GameOptions.level() >= 2 else 200
	_flakes.lifetime = 9.0
	_flakes.preprocess = 9.0
	_flakes.local_coords = false
	_flakes.visibility_aabb = AABB(Vector3(-20.0, -20.0, -14.0), Vector3(40.0, 40.0, 28.0))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(10.0, 11.0, 7.0)
	m.direction = Vector3(0.3 + _flow * 6.0, -1.0, 0.0)
	m.spread = 50.0
	m.initial_velocity_min = 0.04
	m.initial_velocity_max = 0.18 + _flow
	m.gravity = Vector3(0.0, -0.02, 0.0)
	m.scale_min = 0.35
	m.scale_max = 1.6
	m.color_ramp = _fade_ramp()
	_flakes.process_material = m
	var q: QuadMesh = _dust_quad(0.055, _pal.deep_speck, 0.05)
	_snow = q.material
	_flakes.draw_pass_1 = q
	add_child(_flakes)


## Gerbe de bulles autour de la lanterne.
func bubbles(amount: int) -> void:
	var p := CPUParticles3D.new()
	var s := SphereMesh.new()
	s.radius = 0.05
	s.height = 0.1
	s.radial_segments = 8
	s.rings = 5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(_pal.deep_ray, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.rim_enabled = true
	m.rim = 1.0
	s.material = m
	p.mesh = s
	p.amount = amount * 2
	p.one_shot = true
	p.explosiveness = 0.75
	p.lifetime = 1.5
	p.direction = Vector3.UP
	p.spread = 38.0
	p.gravity = Vector3(_flow, 2.5, 0.0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 3.4
	p.scale_amount_min = 0.25
	p.scale_amount_max = 1.5
	p.layers = 2
	p.position = hook.position + Vector3(0.0, -0.4, 0.2)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)


# --- Moments ---------------------------------------------------------------------------------

## Un seuil vient d'être franchi : la clarté de la nouvelle zone monte d'un coup, sans ralentir la descente.
func cross(k: int) -> void:
	_punch = 1.0
	bubbles(26)
	life.enter(k)


## La ligne casse : la lanterne s'éteint et sombre.
func snap() -> void:
	_broken = true
	_fall = Vector3(_rng.randf_range(-0.6, 0.6), 0.6, 0.0)
	life.strike()
	create_tween().tween_property(_lamp, "light_energy", 0.0, 1.1)
	create_tween().tween_property(_glass, "albedo_color", _pal.ui_shade, 1.1)


func restore(from: float = 0.0) -> void:
	_broken = false
	panic = 0.0
	risk = 0.0
	_strain = 0.0
	_punch = 0.0
	_lamp.light_energy = LAMP
	_glass.albedo_color = _pal.deep_lantern
	hook.rotation = Vector3.ZERO
	level = from
	_cam_level = from
	life.reset(map.layer_index(from))


func _cam_goal() -> Vector3:
	# Tout au fond, elle reste au-dessus du sol.
	return Vector3(0.0, maxf(-_cam_level * STEP - 1.3, -map.bottom() * STEP - 0.1), CAM_Z + panic * 0.8)


## Force d'une lueur à cet instant, selon sa façon de vivre.
func _alive(beat: int, phase: float) -> float:
	match beat:
		DescentLayer.Beat.BREATHES:
			return 0.7 + 0.3 * sin(_time * 1.1 + phase)
		DescentLayer.Beat.HEART:
			var t: float = fposmod(_time * (0.55 + 0.7 * panic) + phase * 0.02, 1.0)
			return 0.45 + 1.1 * exp(-pow((t - 0.12) * 14.0, 2.0)) + 0.7 * exp(-pow((t - 0.30) * 12.0, 2.0))
		DescentLayer.Beat.FLICKERS:
			return 0.86 + 0.09 * sin(_time * 7.3 + phase) + 0.05 * sin(_time * 17.1 + phase * 2.0)
	return 1.0


func _process(delta: float) -> void:
	if hook == null:
		return
	_time += delta
	_cam_level = lerpf(_cam_level, level, 1.0 - exp(-7.0 * delta))
	shake = move_toward(shake, 0.0, delta * 2.2)
	swing = move_toward(swing, 0.0, delta * 1.4)
	_punch = move_toward(_punch, 0.0, delta * 1.6)
	_strain = lerpf(_strain, 0.0 if panic > 0.5 else risk, 1.0 - exp(-4.0 * delta))
	_move_hook(delta)
	_move_camera(delta)
	_light()
	for w: Array in _spin:
		(w[0] as Node3D).rotate_object_local(w[1], delta * float(w[2]) * (1.0 + 4.0 * panic))
	for w: Array in _sway:
		(w[0] as Node3D).rotation.z = float(w[1]) * sin(_time * float(w[2]) + float(w[3])) + (0.20 if float(w[1]) < 0.05 else 0.0) + _flow * 0.5
	for w: Array in _pulse:
		(w[0] as OmniLight3D).light_energy = float(w[1]) * _alive(w[2], w[3])
	for e: MeshInstance3D in _eyes:
		var gap: float = hook.position.y - e.position.y
		var huge: bool = e.has_meta(&"huge")
		var near: float = smoothstep(12.0, 5.0, gap) if huge else smoothstep(9.0, 3.0, absf(gap))
		var blink: float = 1.0 if huge else smoothstep(0.0, 0.12, fposmod(_time * 0.23 + e.position.x * 3.7, 1.0))
		var m: ShaderMaterial = e.material_override
		m.set_shader_parameter(&"open", near * blink)
		var to: Vector3 = hook.position - e.position
		m.set_shader_parameter(&"gaze", Vector2(clampf(to.x * 0.4, -1.0, 1.0), clampf(-to.y * 0.4, -1.0, 1.0)))
	life.live(delta)


func _move_hook(delta: float) -> void:
	if _broken:
		_fall.y -= 5.0 * delta
		hook.position += _fall * delta
		hook.rotation.z += delta * 2.4
	else:
		hook.position = Vector3(sin(_time * 0.9) * 0.14 + _flow * (0.45 + 0.2 * sin(_time * 1.6)) + sin(_time * 34.0) * 0.12 * swing, -level * STEP, 0.0)
		hook.rotation.z = sin(_time * 1.7) * 0.07 + sin(_time * 30.0) * 0.22 * swing + sin(_time * 41.0) * 0.05 * _strain
	var top: float = _cam_goal().y + 9.5
	var end: float = hook.position.y if not _broken else -level * STEP + 2.6 + sin(_time * 3.0) * 0.3
	var from := Vector3(hook.position.x * 0.4 if not _broken else 0.3, top, 0.0)
	var to := Vector3(hook.position.x if not _broken else 0.5 * sin(_time * 4.0), end, 0.0)
	_line.transform = Transform3D(LowPolyShapes.basis_from_y((from - to).normalized()) * Basis.from_scale(Vector3(1.0 + shake,
		maxf(from.distance_to(to), 0.1), 1.0 + shake)),
		(from + to) * 0.5)
	_line_mat.set_shader_parameter(&"strain", _strain)
	_line_mat.set_shader_parameter(&"shake", shake)


## Caméra flottante : elle respire, se penche un peu vers la souris, et tremble sur les coups.
func _move_camera(delta: float) -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ONE
	var mouse: Vector2 = (get_viewport().get_mouse_position() / view * 2.0 - Vector2.ONE).clamp(-Vector2.ONE,
		Vector2.ONE) if is_inside_tree() else Vector2.ZERO
	_lean = _lean.lerp(mouse, 1.0 - exp(-1.8 * delta))
	var calm: float = 0.4 if GameOptions.reduce_flashes else 1.0
	var jolt := Vector3(sin(_time * 51.0) + sin(_time * 37.3), sin(_time * 43.7) + sin(_time * 31.1), 0.0) * 0.075 * shake * calm
	cam.position = _cam_goal() + Vector3(0.45 * sin(_time * 0.23) + _lean.x * 0.55, 0.22 * sin(_time * 0.31) - _lean.y * 0.3, 0.0) + jolt
	var look := Vector3(cam.position.x * 0.45, _cam_goal().y + 0.05, -4.0)
	cam.rotation = Vector3(atan2(look.y - cam.position.y, cam.position.z - look.z), atan2(cam.position.x - look.x, cam.position.z - look.z),
		0.012 * sin(_time * 0.19) + 0.02 * shake * calm * sin(_time * 29.0))
	cam.fov = 50.0 + 9.0 * panic + 4.0 * _punch * calm + 5.0 * clampf(absf(level - _cam_level), 0.0, 1.5)
	_flakes.position = Vector3(0.0, cam.position.y, -1.0)


## L'eau, la brume et la clarté du fond glissent d'une zone à l'autre ; loin de là, le décor s'éteint.
func _light() -> void:
	var k: int = map.layer_index(_cam_level)
	var a: DescentLayer = layer(k)
	var b: DescentLayer = layer(k + 1)
	var w: float = smoothstep(a.span - 0.85, float(a.span), _cam_level - map.start(k))
	var water: Color = a.water.lerp(b.water, w).lerp(_pal.deep_frenzy, panic * 0.55)
	var far: Color = a.abyss.lerp(b.abyss, w).lerp(_pal.ui_ember, panic * 0.6)
	var ambient: float = lerpf(a.light, b.light, w)
	var gain: float = ambient * 0.55 + 0.10
	var beat: float = _alive(a.beat, 0.0) if a.beat == DescentLayer.Beat.HEART else 1.0
	_env.background_color = water
	_env.fog_light_color = water.lerp(far, 0.16 + 0.1 * _punch)
	_env.ambient_light_color = water.lerp(far, 0.42).lightened(0.18)
	_env.ambient_light_energy = ambient * 0.62 * (1.0 + 0.8 * _punch) + panic * 0.15
	_abyss.set_shader_parameter(&"deep", water)
	_abyss.set_shader_parameter(&"light", far * gain * (1.0 + 0.9 * _punch) * lerpf(1.0, beat, 0.35))
	_abyss.set_shader_parameter(&"glow_height", lerpf(a.abyss_from, b.abyss_from, w))
	_abyss.set_shader_parameter(&"rays", lerpf(a.rays, b.rays, w))
	_abyss.set_shader_parameter(&"drift", _flow)
	RenderingServer.global_shader_parameter_set(&"abyss_deep", _linear(water))
	RenderingServer.global_shader_parameter_set(&"abyss_light", _linear(far * gain * (1.0 + 0.9 * _punch) * lerpf(1.0, beat, 0.35)))
	RenderingServer.global_shader_parameter_set(&"abyss_height", lerpf(a.abyss_from, b.abyss_from, w))
	_snow.set_shader_parameter(&"tint", far.lightened(0.2))
	var at: Vector3 = to_global(hook.position) if is_inside_tree() else hook.position
	_snow.set_shader_parameter(&"hook", at if not _broken else at + Vector3(0.0, -60.0, 0.0))
	for m: ShaderMaterial in _places[k].materials:
		m.set_shader_parameter(&"haste", panic)
	# Loin de la caméra, une zone s'éteint.
	for i in _zones.size():
		var top: float = _top(i)
		_zones[i].visible = cam.position.y < top + 7.0 and cam.position.y > top - layer(i).span * STEP - 7.0



## Une couleur telle que la lisent les shaders.
static func _linear(c: Color) -> Vector3:
	var l: Color = c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


# --- Présences (posées une fois DescentLife prête) ---------------------------------------------

func _drowned_at(zone: Node3D, at: Vector3) -> void:
	life.add_drowned(zone, at + Vector3(0.0, 0.72, 0.0))


func _claw_at(zone: Node3D, side: float, y: float, s: float) -> void:
	life.add_claw(zone, side, y, s)


func _root_at(zone: Node3D, side: float, y: float, length: float, r: float, k: int) -> void:
	life.add_root(zone, side, y, length, r, k)
