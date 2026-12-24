class_name HaulShade
extends Node3D
## L'ombre de poisson que la ligne sort en premier : une silhouette générique, qui ne dit rien de la prise. Chaque chose
## arrachée au fond (HaulTreasure) lui laisse sa trace (HaulTreasureData.Trace) : elle grossit, se hérisse, ouvre des yeux.
## Tout est joué d'avance, l'ombre ne change rien au tirage. Repère du corps : tête vers +X, dos vers +Y, longueur 1.

## Morceaux du maillage (UV2.x, lu par ombre_corps.gdshaderinc).
enum Bit { BODY, SNOUT, JAW, TAIL, FIN, CRYSTAL, TENDRIL, MANE, STALK, LAMP, TOOTH_UP, TOOTH_DOWN }

const TRACES: int = 22
const BODY: Shader = preload("res://shaders/ombre.gdshader")
const DOUBLE: Shader = preload("res://shaders/ombre_double.gdshader")
const AURA: Shader = preload("res://shaders/ombre_aura.gdshader")
## Profil : place le long du corps, dos, ventre, demi-largeur.
const PROFILE: Array[Vector4] = [Vector4(0.500, 0.003, -0.003, 0.004), Vector4(0.485, 0.018, -0.016, 0.014), Vector4(0.45, 0.038, -0.034, 0.026),
	Vector4(0.40, 0.062, -0.054, 0.037), Vector4(0.32, 0.090, -0.078, 0.048), Vector4(0.22, 0.113, -0.100, 0.056), Vector4(0.10, 0.120, -0.110, 0.058),
	Vector4(-0.02, 0.107, -0.101, 0.051), Vector4(-0.14, 0.079, -0.075, 0.038), Vector4(-0.25, 0.049, -0.046, 0.023), Vector4(-0.33, 0.034, -0.031, 0.013),
	Vector4(-0.37, 0.031, -0.028, 0.007)]
const HINGE: float = 0.385
const MOUTH: float = -0.020
## Éclat que garde une trace quand d'autres sont venues par-dessus.
const EMBER: float = 0.05

var goal := Vector3.ZERO              ## où elle doit être
var length: float = 0.6               ## longueur (m), qui rejoint `length_goal`
var length_goal: float = 0.6
var haste: float = 5.0
var struggle: float = 1.0             ## elle se débat au bout de la ligne
var held: Node3D                      ## si elle est prise dans la main : `goal` est alors dans son repère

static var _mesh: ArrayMesh

var _body: Node3D
var _skin: MeshInstance3D
var _mat: ShaderMaterial
var _aura: MeshInstance3D
var _aura_mat: ShaderMaterial
var _lamp: OmniLight3D
var _drips: GPUParticles3D
var _doubles: Array[MeshInstance3D] = []
var _strings: Array[MeshInstance3D] = []
var _reached: float = 0.0               ## 0 à 1 : les fils descendent jusqu'à elle
var _shape := PackedFloat32Array()
var _lit := PackedFloat32Array()
var _inks := PackedVector3Array()
var _tint := Color.WHITE
var _facing: Basis
var _time: float = 0.0
var _swell: float = 0.0
var _speed := Vector3.ZERO


## `facing` : tête vers +X, face à la caméra.
func setup(at: Vector3, facing: Basis, ink: Color) -> void:
	var pal: Palette = Palette.get_default()
	_facing = facing
	goal = at
	_shape.resize(TRACES)
	_lit.resize(TRACES)
	_inks.resize(TRACES)
	_body = Node3D.new()
	add_child(_body)
	_mat = ShaderMaterial.new()
	_mat.shader = BODY
	_mat.set_shader_parameter(&"night", pal.dread_fog.darkened(0.93))
	_mat.set_shader_parameter(&"moon", pal.dread_moon)
	_skin = MeshInstance3D.new()
	_skin.mesh = body_mesh()
	_skin.material_override = _mat
	_skin.extra_cull_margin = 0.6
	_body.add_child(_skin)
	_aura = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.3, 1.5)
	_aura.mesh = q
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_mat = ShaderMaterial.new()
	_aura_mat.shader = AURA
	_aura_mat.set_shader_parameter(&"smoke", HaulEyes.smoke())
	_aura.material_override = _aura_mat
	_aura.position = Vector3(0.0, 0.0, -0.22)
	_body.add_child(_aura)
	_lamp = OmniLight3D.new()
	_lamp.light_specular = 0.3
	_lamp.light_volumetric_fog_energy = 0.08
	add_child(_lamp)
	_drips = _dripping(pal)
	_body.add_child(_drips)
	basis = Basis.IDENTITY
	global_position = at
	color(ink, 0.0)
	_push()
	_mat.set_shader_parameter(&"sweep", 2.0)
	_aura_mat.set_shader_parameter(&"power", 0.0)


## Bout du museau : c'est là que la ligne tient.
func mouth() -> Vector3:
	return _body.global_transform * Vector3(0.47, -0.01, 0.0)


## Sous le ventre : c'est là que pend ce qu'elle remonte.
func belly() -> Vector3:
	return _body.global_transform * Vector3(0.05, -0.10 * (1.0 + 0.4 * _shape[HaulTreasureData.Trace.BELLY]), 0.0)


func middle() -> Vector3:
	return _body.global_position


## Teinte du halo et du liseré.
func color(ink: Color, time: float) -> void:
	if time <= 0.0:
		_dye(ink)
		return
	var from: Color = _tint
	create_tween().tween_method(func(u: float) -> void: _dye(from.lerp(ink, u)), 0.0, 1.0, time)


func _dye(ink: Color) -> void:
	_tint = ink
	_mat.set_shader_parameter(&"aura", _linear(ink))
	_aura_mat.set_shader_parameter(&"tint", _linear(ink))
	_lamp.light_color = ink
	for d: MeshInstance3D in _doubles:
		(d.material_override as ShaderMaterial).set_shader_parameter(&"tint", _linear(ink))


## Elle reçoit la trace d'une chose : une onde part du ventre, le corps enfle, la marque s'ouvre.
func take(trace: HaulTreasureData.Trace, ink: Color, new_length: float, time: float) -> void:
	length_goal = new_length
	_inks[trace] = _linear(ink)
	_mat.set_shader_parameter(&"inks", _inks)
	color(ink, time * 0.4)
	for i in TRACES:
		if i != trace and _lit[i] > EMBER:
			create_tween().tween_method(_light.bind(i), _lit[i], EMBER, time)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_method(_grow.bind(int(trace)), _shape[trace], 1.0, time * 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(_light.bind(int(trace)), 1.9, 1.0, time * 1.6)
	tw.tween_property(_mat, "shader_parameter/sweep", 1.0, time * 1.1).from(0.0)
	tw.tween_property(self, "_swell", 0.0, time * 1.2).from(0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_lamp, "light_energy", 1.0, time * 1.4).from(1.5 + new_length)
	if trace == HaulTreasureData.Trace.GHOSTS:
		_split()
	elif trace == HaulTreasureData.Trace.STRINGS:
		_hang(ink)


## Juste avant l'apparition : la peau ne tient plus, et tout ce qu'on lui a donné se rallume ensemble.
func convulse(time: float) -> void:
	_mat.set_shader_parameter(&"convulse", 0.0)
	_mat.set_shader_parameter(&"heat", 0.0)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_mat, "shader_parameter/convulse", 1.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_mat, "shader_parameter/heat", 1.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "length_goal", length_goal * 1.12, time)
	for i in TRACES:
		if _shape[i] > 0.0 and _lit[i] < 0.75:
			tw.tween_method(_light.bind(i), _lit[i], 0.75, time * 0.7)


## Toutes ses lumières s'éteignent (1) ou reviennent (0).
func fade(to: float, time: float) -> void:
	if _mat.get_shader_parameter(&"dim") == null:
		_mat.set_shader_parameter(&"dim", 0.0)
	create_tween().tween_property(_mat, "shader_parameter/dim", to, time)


## Le halo monte (elle sort de l'eau) ou retombe.
func glow(to: float, time: float) -> void:
	create_tween().tween_property(_aura_mat, "shader_parameter/power", to, time)


func _grow(x: float, i: int) -> void:
	_shape[i] = x
	_push()


func _light(x: float, i: int) -> void:
	_lit[i] = x
	_mat.set_shader_parameter(&"lit", _lit)


func _push() -> void:
	_mat.set_shader_parameter(&"shape", _shape)
	_mat.set_shader_parameter(&"lit", _lit)
	_mat.set_shader_parameter(&"inks", _inks)
	for d: MeshInstance3D in _doubles:
		(d.material_override as ShaderMaterial).set_shader_parameter(&"shape", _shape)


static func _linear(c: Color) -> Vector3:
	var l: Color = c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


## Elle n'est plus seule : ses doubles nagent en retard sur elle.
func _split() -> void:
	for i in 3:
		var d := MeshInstance3D.new()
		d.mesh = _skin.mesh
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.extra_cull_margin = 0.6
		var m := ShaderMaterial.new()
		m.shader = DOUBLE
		m.set_shader_parameter(&"late", 0.35 + 0.3 * i)
		m.set_shader_parameter(&"tint", _linear(_tint))
		m.set_shader_parameter(&"force", 0.0)
		d.material_override = m
		_body.add_child(d)
		_doubles.append(d)
		var tw: Tween = d.create_tween().set_parallel()
		tw.tween_property(m, "shader_parameter/force", 0.85 - 0.2 * i, 0.5)
		tw.tween_property(d, "position", Vector3(-0.09 * (i + 1), [0.15, -0.13, 0.24][i], -0.12 * (i + 1)),
			0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(d, "scale", Vector3.ONE * (1.0 + 0.10 * (i + 1)), 0.9)
	_push()


## Des fils descendent du ciel : quelqu'un d'autre la tient.
func _hang(ink: Color) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 5
	c.rings = 1
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = ink.lerp(Palette.get_default().folk_bone, 0.6)
	for i in 5:
		var s := MeshInstance3D.new()
		s.mesh = c
		s.material_override = m
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.top_level = true
		add_child(s)
		_strings.append(s)
	create_tween().tween_property(self, "_reached", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	var to: Vector3 = goal if held == null else held.global_transform * goal
	if held != null:
		global_position = global_position.lerp(to, 1.0 - exp(-haste * delta))
	else:
		# Un ressort : elle dépasse un peu, puis revient.
		_speed = _speed.lerp((to - global_position) * haste, 1.0 - exp(-9.0 * delta))
		global_position += _speed * delta
	length = lerpf(length, length_goal, 1.0 - exp(-7.0 * delta))
	var bob: float = 0.03 * length * sin(_time * 1.7)
	var wild: float = struggle * (0.6 + 0.4 * sin(_time * 0.9))
	var tilt := Basis(Vector3.BACK, 0.05 * sin(_time * 1.3) + 0.13 * wild * sin(_time * 7.3) * sin(_time * 2.9)) \
		* Basis(Vector3.UP, 0.10 * sin(_time * 0.8) + 0.10 * wild * sin(_time * 5.1))
	_body.transform = Transform3D((_facing * tilt).scaled(Vector3.ONE * length * (1.0 + _swell)), Vector3(0.0, bob, 0.0))
	_mat.set_shader_parameter(&"swim", 0.55 + 0.65 * struggle)
	_lamp.omni_range = length * 3.2 + 3.0
	_lamp.position = _facing * Vector3(0.05, -0.35, 0.35) * length
	const PINS: Array[Vector3] = [Vector3(0.42, 0.05, 0.0), Vector3(0.24, 0.11, 0.0), Vector3(0.05, 0.12, 0.0), Vector3(-0.15, 0.08, 0.0),
		Vector3(-0.36, 0.03, 0.0)]
	for i in _strings.size():
		var a: Vector3 = _body.global_transform * PINS[i]
		var b: Vector3 = a + Vector3(0.0, 60.0, 0.0) + _facing.x * (i - 2) * 1.6
		a = b.lerp(a, _reached)
		_strings[i].global_transform = Transform3D(LowPolyShapes.basis_from_y((b - a).normalized()) * Basis.from_scale(Vector3(0.0018 * length,
			a.distance_to(b), 0.0018 * length)), (a + b) * 0.5)


func _dripping(pal: Palette) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 46
	p.lifetime = 1.3
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.36, 0.04, 0.03)
	pm.direction = Vector3.DOWN
	pm.spread = 12.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0.0, -6.0, 0.0)
	pm.scale_min = 0.4
	pm.scale_max = 1.3
	pm.color_ramp = DescentSet._fade_ramp()
	p.process_material = pm
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.draw_pass_1 = HaulFx._drop(0.022, pal.deep_glow_pale)
	return p


# --- Le maillage ---------------------------------------------------------------------------

static func _slice(x: float) -> Vector3:
	for i in PROFILE.size() - 1:
		var a: Vector4 = PROFILE[i]
		var b: Vector4 = PROFILE[i + 1]
		if x <= a.x and x >= b.x:
			var before: Vector4 = PROFILE[maxi(i - 1, 0)]
			var after: Vector4 = PROFILE[mini(i + 2, PROFILE.size() - 1)]
			var u: float = (a.x - x) / (a.x - b.x)
			return Vector3(cubic_interpolate(a.y, b.y, before.y, after.y, u), cubic_interpolate(a.z, b.z, before.z, after.z, u),
				cubic_interpolate(a.w, b.w, before.w, after.w, u))
	var e: Vector4 = PROFILE[0] if x > PROFILE[0].x else PROFILE[-1]
	return Vector3(e.y, e.z, e.w)


static func _lip(x: float) -> float:
	return lerpf(MOUTH, 0.0, pow(clampf((x - HINGE) / (0.5 - HINGE), 0.0, 1.0), 1.6))


static func body_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_loft(st, Bit.BODY, HINGE + 0.012, -0.37, 34, func(x: float) -> Vector3: return _slice(x))
	_loft(st, Bit.SNOUT, 0.5, HINGE - 0.02, 14, func(x: float) -> Vector3:
		var s: Vector3 = _slice(x)
		return Vector3(s.x, minf(_lip(x), s.x - 0.002), s.z))
	_loft(st, Bit.JAW, 0.492, HINGE - 0.02, 14, func(x: float) -> Vector3:
		var s: Vector3 = _slice(x)
		return Vector3(maxf(_lip(x) - 0.001, s.y + 0.002), s.y, s.z * 0.92))
	# Caudale échancrée, dorsale, anale, pectorales et pelviennes.
	_sail(st, Bit.TAIL, 22, func(u: float) -> Array:
		var v: float = 2.0 * u - 1.0
		return [Vector3(-0.355, -v * 0.028, 0.0), Vector3(-1.0, -v * 0.95 - 0.05, 0.0).normalized() * (0.095 + 0.105 * pow(absf(v), 1.5))])
	_sail(st, Bit.FIN, 18, func(u: float) -> Array:
		var x: float = lerpf(0.17, -0.12, u)
		return [Vector3(x, _slice(x).x - 0.008, 0.0), Vector3(-0.55 - 0.3 * u, 1.0, 0.0).normalized() * 0.105 * pow(sin(PI * lerpf(0.12, 0.93, u)), 0.8)])
	_sail(st, Bit.FIN, 12, func(u: float) -> Array:
		var x: float = lerpf(-0.10, -0.25, u)
		return [Vector3(x, _slice(x).y + 0.006, 0.0), Vector3(-0.75, -1.0, 0.0).normalized() * 0.075 * pow(sin(PI * lerpf(0.25, 0.95, u)), 0.8)])
	for side: float in [-1.0, 1.0]:
		_sail(st, Bit.FIN, 10, func(u: float) -> Array:
			return [Vector3(0.275 - 0.012 * u, -0.045 - 0.022 * u, side * 0.046), Vector3(-1.0, -0.15 - 0.75 * u,
				side * 0.55).normalized() * (0.135 - 0.055 * u)])
		_sail(st, Bit.FIN, 8, func(u: float) -> Array:
			return [Vector3(0.045 - 0.02 * u, -0.095, side * 0.022), Vector3(-0.8, -0.7 + 0.3 * u, side * 0.35).normalized() * (0.080 - 0.02 * u)])
		for i in 6:
			var x: float = lerpf(0.482, HINGE + 0.012, i / 5.0)
			var w: float = _slice(x).z * 0.72 * side
			_spike(st, Bit.TOOTH_UP, Vector3(x, _lip(x) + 0.004, w), Vector3(0.1, -1.0, 0.0), rng.randf_range(0.032, 0.050) * (0.75 + 0.5 * sin(i * 2.1)),
				0.0058, 4)
			_spike(st, Bit.TOOTH_DOWN, Vector3(x - 0.006, _lip(x) - 0.004, w * 0.92), Vector3(0.12, 1.0, 0.0), rng.randf_range(0.026, 0.044), 0.0052, 4)
	for i in 11:
		var x: float = lerpf(0.27, -0.22, i / 10.0) + rng.randf_range(-0.012, 0.012)
		var big: float = 0.055 + 0.105 * pow(sin(PI * lerpf(0.15, 0.95, i / 10.0)), 1.4) * rng.randf_range(0.6, 1.1)
		_spike(st, Bit.CRYSTAL, Vector3(x, _slice(x).x - 0.014, rng.randf_range(-0.016, 0.016)), Vector3(rng.randf_range(-0.65, 0.05), 1.0,
			rng.randf_range(-0.35, 0.35)),
			big, 0.010 + big * 0.055, 6, 0.72)
	for i in 12:
		var chin: bool = i < 5
		var x: float = lerpf(0.445, 0.36, i / 4.0) if chin else lerpf(0.25, -0.20, (i - 5) / 6.0)
		var from := Vector3(x, _slice(x).y + 0.008, rng.randf_range(-0.6, 0.6) * _slice(x).z)
		var far: float = rng.randf_range(0.13, 0.22) if chin else rng.randf_range(0.14, 0.30)
		_tube(st, Bit.TENDRIL, from, Vector3(rng.randf_range(-0.7, 0.0), -1.0, from.z * 6.0).normalized() * far, Vector3(-0.09, 0.02, 0.0), 0.0065, 9)
	for i in 190:
		var x: float = lerpf(0.34, -0.31, pow(rng.randf(), 0.9))
		var a: float = rng.randf_range(-0.75, 0.75)
		var s: Vector3 = _slice(x)
		var from := Vector3(x, lerpf(s.y, s.x, 0.5 + 0.5 * cos(a)) - 0.004, sin(a) * s.z * 0.9)
		_leaf(st, from, Vector3(rng.randf_range(-1.3, -0.4), cos(a) * 0.9, sin(a) * 0.7).normalized() * rng.randf_range(0.065, 0.150), rng.randf_range(0.009, 0.018))
	_tube(st, Bit.STALK, Vector3(0.375, 0.062, 0.0), Vector3(0.20, 0.045, 0.0), Vector3(-0.03, 0.095, 0.0), 0.0055, 10)
	_lantern(st, Vector3(0.375, 0.062, 0.0), Vector3(0.575, 0.088, 0.0), 0.017)
	st.generate_normals()
	st.index()
	_mesh = st.commit()
	return _mesh


## Un sommet : `root` est l'attache d'où le morceau pousse.
static func _point(st: SurfaceTool, bit: Bit, p: Vector3, root: Vector3, along: float, uv := Vector2.ZERO) -> void:
	st.set_uv(uv)
	st.set_uv2(Vector2(bit, along))
	st.set_custom(0, Color(root.x, root.y, root.z))
	st.add_vertex(p)


static func _quad(st: SurfaceTool, bit: Bit, p: Array[Vector3], roots: Array[Vector3], along: Array[float], uvs: Array[Vector2]) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		_point(st, bit, p[i], roots[i], along[i], uvs[i])


## Corps en tranches ovales, de `from` à `to` ; `cut` : dos, ventre, demi-largeur en un point.
static func _loft(st: SurfaceTool, bit: Bit, from: float, to: float, rows: int, cut: Callable) -> void:
	const SIDES: int = 22
	st.set_smooth_group(0)
	var rings: Array = []
	for j in rows + 1:
		var x: float = lerpf(from, to, j / float(rows))
		var c: Vector3 = cut.call(x)
		var ring := PackedVector3Array()
		for i in SIDES:
			var a: float = TAU * i / SIDES
			ring.append(Vector3(x, (c.x + c.y) * 0.5 + (c.x - c.y) * 0.5 * sin(a), c.z * cos(a) * (1.0 - 0.18 * absf(sin(a)))))
		rings.append(ring)
	for j in rows:
		for i in SIDES:
			var n: int = (i + 1) % SIDES
			var p: Array[Vector3] = [rings[j][i], rings[j][n], rings[j + 1][n], rings[j + 1][i]]
			_quad(st, bit, p, p, [0.0, 0.0, 0.0, 0.0], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	for end: int in [0, rows]:
		var mid := Vector3.ZERO
		for v: Vector3 in rings[end]:
			mid += v / SIDES
		for i in SIDES:
			var a: Vector3 = rings[end][i]
			var b: Vector3 = rings[end][(i + 1) % SIDES]
			for v: Vector3 in ([mid, b, a] if end == 0 else [mid, a, b]):
				_point(st, bit, v, v, 0.0)


## Nageoire : `ray` rend [attache, rayon] pour une place de 0 à 1.
static func _sail(st: SurfaceTool, bit: Bit, rays: int, ray: Callable) -> void:
	const ROWS: int = 6
	st.set_smooth_group(1)
	for i in rays:
		var a: Array = ray.call(i / float(rays))
		var b: Array = ray.call((i + 1) / float(rays))
		for j in ROWS:
			var u: float = j / float(ROWS)
			var v: float = (j + 1) / float(ROWS)
			_quad(st, bit, [a[0] + a[1] * u, b[0] + b[1] * u, b[0] + b[1] * v, a[0] + a[1] * v], [a[0], b[0], b[0], a[0]], [u, u, v, v],
				[Vector2(i / float(rays), u), Vector2((i + 1) / float(rays), u), Vector2((i + 1) / float(rays), v), Vector2(i / float(rays), v)])


## Pointe droite à facettes ; `shoulder` : hauteur où elle commence à s'effiler.
static func _spike(st: SurfaceTool, bit: Bit, root: Vector3, dir: Vector3, high: float, wide: float, sides: int, shoulder: float = 0.0) -> void:
	st.set_smooth_group(-1)
	var up: Vector3 = dir.normalized()
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
	var front: Vector3 = up.cross(side)
	for i in sides:
		var a: Vector3 = (side * cos(TAU * i / sides) + front * sin(TAU * i / sides)) * wide
		var b: Vector3 = (side * cos(TAU * (i + 1) / sides) + front * sin(TAU * (i + 1) / sides)) * wide
		var neck: Vector3 = root + up * high * shoulder
		if shoulder > 0.0:
			_quad(st, bit, [root + a, root + b, neck + b * 0.9, neck + a * 0.9], [root, root, root, root], [0.0, 0.0, shoulder, shoulder],
				[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			a *= 0.9
			b *= 0.9
		_point(st, bit, neck + a, root, shoulder)
		_point(st, bit, neck + b, root, shoulder)
		_point(st, bit, root + up * high, root, 1.0)


## Tige effilée, courbée de `bow` en son milieu.
static func _tube(st: SurfaceTool, bit: Bit, root: Vector3, run: Vector3, bow: Vector3, wide: float, rows: int) -> void:
	const SIDES: int = 5
	st.set_smooth_group(2)
	var rings: Array = []
	for j in rows + 1:
		var u: float = j / float(rows)
		var c: Vector3 = root + run * u + bow * 4.0 * u * (1.0 - u)
		var along: Vector3 = (run + bow * 4.0 * (1.0 - 2.0 * u)).normalized()
		var side: Vector3 = along.cross(Vector3.BACK).normalized()
		var ring := PackedVector3Array()
		for i in SIDES:
			ring.append(c + (side * cos(TAU * i / SIDES) + Vector3.BACK * sin(TAU * i / SIDES)) * wide * lerpf(1.0, 0.18, u))
		rings.append(ring)
	for j in rows:
		var u: float = j / float(rows)
		var v: float = (j + 1) / float(rows)
		for i in SIDES:
			var n: int = (i + 1) % SIDES
			_quad(st, bit, [rings[j][i], rings[j][n], rings[j + 1][n], rings[j + 1][i]], [root, root, root, root], [u, u, v, v],
				[Vector2(0.0, u), Vector2(0.0, u), Vector2(0.0, v), Vector2(0.0, v)])


static func _leaf(st: SurfaceTool, root: Vector3, run: Vector3, wide: float) -> void:
	st.set_smooth_group(-1)
	var side: Vector3 = run.cross(Vector3(0.3, 0.2, 1.0)).normalized() * wide
	var half: Vector3 = root + run * 0.5
	_quad(st, Bit.MANE, [root, half + side, root + run, half - side], [root, root, root, root], [0.0, 0.5, 1.0, 0.5], [Vector2(0.5, root.x),
		Vector2(1.0, root.x), Vector2(0.5,
		root.x), Vector2(0.0, root.x)])


static func _lantern(st: SurfaceTool, root: Vector3, at: Vector3, r: float) -> void:
	st.set_smooth_group(-1)
	const SIDES: int = 6
	for i in SIDES:
		var a := Vector3(cos(TAU * i / SIDES), 0.0, sin(TAU * i / SIDES)) * r
		var b := Vector3(cos(TAU * (i + 1) / SIDES), 0.0, sin(TAU * (i + 1) / SIDES)) * r
		var up := Vector3(0.0, r * 1.7, 0.0)
		for v: Vector3 in [a, b, up, b, a, -up]:
			_point(st, Bit.LAMP, at + v, root, 1.0)
