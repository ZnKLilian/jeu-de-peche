class_name DescentSet
extends Node3D
## Le gouffre sous une carte, vu de côté : la ligne et sa lanterne descendent de zone en zone. Construit loin sous la
## carte, avec sa propre caméra et sa propre brume. Ici : parois, fond lointain, lanterne, poussières, caméra et
## lumière d'ensemble ; le décor de chaque carte est dans DescentSetPond et DescentSetRiver, ce qui y vit dans
## DescentLife ; noms, matières, couleurs et poissons des zones viennent de la DescentMap (resources/descent/).

const STEP: float = 3.2                 ## hauteur d'un palier (m)
const HEIGHT: float = STEP * DescentRules.LAYER   ## hauteur d'une zone (m)
const LAMP: float = 5.0                 ## énergie de la lanterne
const CAM_Z: float = 11.4
const WALL: Shader = preload("res://shaders/descent_wall.gdshader")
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
var _walls: Array[ShaderMaterial] = []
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
var _widths := PackedFloat32Array()
## Saillies de chaque paroi (voir DescentShapes.wall), et parois en cours de taille.
var _ledges_left: Array[PackedFloat32Array] = []
var _ledges_right: Array[PackedFloat32Array] = []
var _carving: Array[Dictionary] = []


static func for_map(m: DescentMap) -> DescentSet:
	var out: DescentSet = DescentSetRiver.new() if m.zone == &"riviere" else DescentSetPond.new()
	out.map = m
	return out


func build() -> void:
	_pal = Palette.get_default()
	_rng.seed = 77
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
	_prepare_walls()
	_decorate()
	_raise_walls()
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
	if not _lamp.shadow_enabled:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Décor propre à la carte, zone par zone.
func _decorate() -> void:
	pass


# --- Matières ----------------------------------------------------------------------------

func layer(k: int) -> DescentLayer:
	return map.layers[clampi(k, 0, map.layers.size() - 1)]


func _wall_material(k: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WALL
	var a: DescentLayer = layer(k)
	var b: DescentLayer = layer(k + 1)
	for pair: Array in [["a", a], ["b", b]]:
		var l: DescentLayer = pair[1]
		m.set_shader_parameter("color_" + pair[0], load(TEXTURES + String(l.wall) + "_c.png"))
		m.set_shader_parameter("relief_" + pair[0], load(TEXTURES + String(l.wall) + "_n.png"))
		m.set_shader_parameter("glow_" + pair[0], l.glow)
		m.set_shader_parameter("glow_energy_" + pair[0], l.glow_energy)
		m.set_shader_parameter("beat_" + pair[0], int(l.beat))
	m.set_shader_parameter(&"seam_y", position.y + _top(k + 1) if k < map.layers.size() - 1 else -99999.0)
	m.set_shader_parameter(&"origin_y", position.y)
	m.set_shader_parameter(&"breathe", a.breathe)
	m.set_shader_parameter(&"caustics", a.rays if k == 0 else layer(0).rays * 0.6 if k == 1 else 0.0)
	m.set_shader_parameter(&"caustic_color", _pal.deep_ray)
	return m


## Matière simple d'une forme faite ici (côtes, crocs, linteaux) : teinte, grain, et sa lueur propre.
func _plain(color: Color, glow: Color = Color.BLACK, energy: float = 0.0, rough: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.normal_enabled = true
	m.normal_texture = load(TEXTURES + "pont_n.png")
	m.normal_scale = 0.5
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = energy
	return m


## Forme taillée dans la matière de la zone `k`.
func _carve(mesh: Mesh, at: Vector3, k: int, basis_: Basis = Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _walls[clampi(k, 0, _walls.size() - 1)]
	mi.transform = Transform3D(basis_, at)
	_at.add_child(mi)
	return mi


# --- Outils de décor -------------------------------------------------------------------------

func _top(k: int) -> float:
	return -k * HEIGHT


## Ouvre la zone `k` : ce qui suit y sera rangé. Renvoie la hauteur de son sommet.
func _enter(k: int) -> float:
	_at = _zones[k]
	return _top(k)


## Demi-largeur libre à cette hauteur, au plan `z`.
func _half(y: float, z: float = -2.0) -> float:
	var f: float = clampf(-y / HEIGHT - 0.5, 0.0, map.layers.size() - 1.0)
	return DescentShapes.half_width(lerpf(layer(int(f)).width, layer(int(f) + 1).width, smoothstep(0.25, 0.75, f - int(f))), z)


func _put(id: String, at: Vector3, yaw: float = 0.0, s: float = 1.0, tilt: float = 0.0, roll: float = 0.0) -> MeshInstance3D:
	return DecorModels.place(_at, id, Transform3D((Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, roll))
		.scaled(Vector3.ONE * s), at))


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


## Saillie sculptée dans la paroi, pour porter un élément. `side` : -1 ou 1 ; `out` : avancée (m) ; `wide` : longueur.
## Renvoie un point de son dessus. (La paroi est taillée une fois tout le décor posé.)
func _shelf(side: float, y: float, out: float = 2.2, z: float = -2.6, wide: float = 2.0) -> Vector3:
	y += _rng.randf_range(-0.35, 0.35)
	var reach: float = out * _rng.randf_range(0.95, 1.2) + 0.5
	(_ledges_left if side < 0.0 else _ledges_right).append(PackedFloat32Array([y, z, reach, wide * _rng.randf_range(1.2, 1.7),
		_rng.randf_range(1.0, 2.0) + 0.35 * out, _rng.randf() * 50.0]))
	return Vector3(side * (_wall_x(side, y, z) - reach * 0.62), y - 0.14, z)


## Distance de la roche à l'axe, du côté `side`.
func _wall_x(side: float, y: float, z: float) -> float:
	return DescentShapes.rock(side, _widths, HEIGHT, y, z)


## Silhouette lointaine, noyée dans la clarté du fond.
func _far(id: String, x: float, y: float, z: float, s: float, yaw: float = 0.0, tilt: float = 0.0) -> MeshInstance3D:
	return _put(id, Vector3(x, y, z), yaw, s, tilt)


## Tube libre (côte, croc, racine). Points en coordonnées du gouffre.
func _tube(points: Array[Vector3], r0: float, r1: float, material: Material, sides: int = 12, bumps: float = 0.12) -> MeshInstance3D:
	var curve := Curve3D.new()
	for i in points.size():
		var pull: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * 0.22
		curve.add_point(points[i], -pull, pull)
	var path := PackedVector3Array()
	var n: int = maxi(int(curve.get_baked_length() / maxf(r0 * 0.7, 0.18)), 8)
	for i in n + 1:
		path.append(curve.sample_baked(curve.get_baked_length() * i / n, true))
	var mi := MeshInstance3D.new()
	mi.mesh = DescentShapes.tube(path, r0, r1, sides, bumps)
	mi.material_override = material
	_at.add_child(mi)
	return mi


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
	p.position = Vector3(0.0, _top(k) - HEIGHT * 0.5, -3.0)
	p.visibility_aabb = AABB(Vector3(-12.0, -9.0, -9.0), Vector3(24.0, 18.0, 18.0))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(spread, HEIGHT * 0.5, 3.5)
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


func _prepare_walls() -> void:
	for l: DescentLayer in map.layers:
		_widths.append(l.width)
	for i in 2:
		_widths.append(_widths[-1] + 0.6)  # sous la dernière zone, jusqu'au fond
	for k in map.layers.size():
		_walls.append(_wall_material(k))
	for i in 2:
		_walls.append(_walls[-1])


## Taille les deux parois dans d'autres fils : c'est le plus long, et le pêcheur est en train de s'asseoir.
func _raise_walls() -> void:
	for side: float in [-1.0, 1.0]:
		var ledges: Array[PackedFloat32Array] = _ledges_left if side < 0.0 else _ledges_right
		var job := {"side": side, "out": []}
		job["task"] = WorkerThreadPool.add_task(func() -> void: job["out"] = DescentShapes.wall(side, _widths, HEIGHT, ledges), true)
		_carving.append(job)


## Pose les parois terminées. `wait` : la descente commence, il les faut maintenant.
func finish_walls(wait: bool = true) -> void:
	for job: Dictionary in _carving.duplicate():
		if not wait and not WorkerThreadPool.is_task_completed(job["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(job["task"])
		_carving.erase(job)
		var pieces: Array = job["out"]
		for k in pieces.size():
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pieces[k])
			_at = _zones[mini(k, _zones.size() - 1)]
			_adopt(_carve(mesh, Vector3.ZERO, k))


func _exit_tree() -> void:
	for job: Dictionary in _carving:
		WorkerThreadPool.wait_for_task_completion(job["task"])
	_carving.clear()


## Surface vue d'en dessous : la lune la traverse en nappe mouvante, et des rais tombent.
func _build_surface() -> void:
	_at = _zones[0]
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 60.0)
	mi.mesh = plane
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = _pal.deep_surface
	mi.material_override = m
	mi.position = Vector3(0.0, 2.6, -18.0)
	_at.add_child(mi)
	var img := Image.create(48, 96, false, Image.FORMAT_RGBA8)   # rai : bords fondus, s'éteint vers le bas
	for py in 96:
		for px in 48:
			var across: float = sin(PI * (px + 0.5) / 48.0)
			img.set_pixel(px, py, Color(_pal.deep_ray, across * across * pow(1.0 - py / 95.0, 1.3) * smoothstep(0.0, 22.0, py) * 0.30))
	var ramp := ImageTexture.create_from_image(img)
	for k in 9:
		var ray := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(_rng.randf_range(0.6, 2.8), 19.0)
		ray.mesh = q
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_texture = ramp
		rm.disable_fog = true
		rm.texture_repeat = false
		ray.material_override = rm
		ray.position = Vector3(-7.5 + k * 1.9 + _rng.randf_range(-0.6, 0.6), -6.8, _rng.randf_range(-14.0, -1.6))
		ray.rotation.z = 0.20
		_at.add_child(ray)
		_sway.append([ray, 0.035, _rng.randf_range(0.2, 0.5), _rng.randf() * TAU])


## Seuil entre deux zones : la roche se resserre autour de la ligne, à des hauteurs différentes de chaque côté.
func _lips(k: int, gap: float = 2.6) -> float:
	var y: float = _enter(k) + 0.2
	for side: float in [-1.0, 1.0]:
		for z: float in [-2.8, -8.0]:
			var at: float = y + _rng.randf_range(-0.7, 0.7)
			var reach: float = _wall_x(side, at, z) - gap - (0.2 if z > -5.0 else 1.8) - _rng.randf_range(0.0, 0.8)
			(_ledges_left if side < 0.0 else _ledges_right).append(PackedFloat32Array([at, z, reach, _rng.randf_range(3.6, 5.0),
				_rng.randf_range(2.4, 3.6), _rng.randf() * 50.0]))
	return y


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
	return Vector3(0.0, -_cam_level * STEP - 1.3, CAM_Z + panic * 0.8)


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
	if not _carving.is_empty():
		finish_walls(false)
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
	var f: float = _cam_level / DescentRules.LAYER
	var a: DescentLayer = layer(int(f))
	var b: DescentLayer = layer(int(f) + 1)
	var w: float = smoothstep(0.72, 1.0, f - floorf(f))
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
	_snow.set_shader_parameter(&"tint", far.lightened(0.2))
	var at: Vector3 = to_global(hook.position) if is_inside_tree() else hook.position
	_snow.set_shader_parameter(&"hook", at if not _broken else at + Vector3(0.0, -60.0, 0.0))
	for m: ShaderMaterial in _walls:
		m.set_shader_parameter(&"hook", at)
		m.set_shader_parameter(&"haste", panic)
	for k in _zones.size():
		_zones[k].visible = absf(k + 0.5 - f) < 1.75 or (k == _zones.size() - 1 and f >= k)


# --- Présences (posées une fois DescentLife prête) ---------------------------------------------

func _drowned_at(zone: Node3D, at: Vector3) -> void:
	life.add_drowned(zone, at + Vector3(0.0, 0.75, 0.0))


func _claw_at(zone: Node3D, side: float, y: float, s: float) -> void:
	life.add_claw(zone, side, y, s)


func _root_at(zone: Node3D, side: float, y: float, length: float, r: float, k: int) -> void:
	life.add_root(zone, side, y, length, r, k)
