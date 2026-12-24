class_name HaulEyes
extends Node3D
## Les yeux du Guetteur : à la remontée, ils s'ouvrent un à un dans le ciel, chacun portant un multiplicateur de chance.
## Plus il est fort, plus l'œil est grand, et plus le ciel réagit. Ils restent ouverts et suivent la ligne pendant que
## les forces tirent, puis se ferment quand le poisson paraît.

const EYE: Shader = preload("res://shaders/sky_eye.gdshader")
const BEAM: Shader = preload("res://shaders/gaze_beam.gdshader")
const RING: Shader = preload("res://shaders/sky_ring.gdshader")
const DISTANCE: float = 105.0
## Les nombres flottent plus près que les yeux, devant la brume qui les ternirait.
const NUMBERS: float = 24.0
## Taille apparente d'un œil (radians) selon sa valeur.
const SIZE: Array[float] = [0.075, 0.075, 0.088, 0.108, 0.145, 0.180, 0.200]
const SIZE_BLOOD: float = 0.235
const SIZE_GOLD: float = 0.135

static var _smoke: NoiseTexture2D

var _pal: Palette
var _from: Vector3                      ## d'où on les regarde
var _forward: Vector3
var _right: Vector3
var _water: Vector3                     ## là où la ligne entre dans l'eau
var _eyes: Array[Dictionary] = []
var _time: float = 0.0
var _focus: float = 0.0                 ## 0 : ils regardent autour, 1 : ils fixent la ligne
var _rng: RandomNumberGenerator


## Bruit partagé par tous les effets de la remontée.
static func smoke() -> NoiseTexture2D:
	if _smoke == null:
		_smoke = NoiseTexture2D.new()
		_smoke.width = 256
		_smoke.height = 256
		_smoke.seamless = true
		_smoke.normalize = true
		var f := FastNoiseLite.new()
		f.frequency = 0.018
		f.fractal_octaves = 5
		f.fractal_gain = 0.55
		_smoke.noise = f
	return _smoke


static func color_of(value: int) -> Color:
	var pal: Palette = Palette.get_default()
	match value:
		1:
			return pal.watcher_eye.darkened(0.45)
		2:
			return pal.watcher_eye.darkened(0.12)
		3:
			return pal.folk_flame.lerp(pal.watcher_eye, 0.35)
		4:
			return pal.deep_glow_cold.lerp(pal.deep_ray, 0.35)
		5:
			return pal.ui_wax.lightened(0.25)
	return UITheme.rarity(&"epique").lightened(0.2)


static func color_for(kind: EyeRules.Kind, value: int) -> Color:
	var pal: Palette = Palette.get_default()
	match kind:
		EyeRules.Kind.BLOOD:
			return pal.watcher_eye.lerp(pal.deep_frenzy, 0.5)
		EyeRules.Kind.GOLD:
			return pal.ui_wax.lerp(pal.folk_flame, 0.35)
		EyeRules.Kind.BLIND:
			return pal.folk_bone
	return color_of(value)


static func size_for(kind: EyeRules.Kind, value: int) -> float:
	match kind:
		EyeRules.Kind.BLOOD:
			return SIZE_BLOOD
		EyeRules.Kind.GOLD:
			return SIZE_GOLD
	return SIZE[clampi(value, 0, SIZE.size() - 1)]


func setup(from: Vector3, forward: Vector3, right: Vector3, water: Vector3, rng: RandomNumberGenerator) -> void:
	_pal = Palette.get_default()
	_from = from
	_forward = forward
	_right = right
	_water = water
	_rng = rng


## Prépare les yeux, encore clos, rangés en arc au-dessus des crêtes ; ceux des profondeurs, sur un second arc, plus haut.
func lay_out(eyes: Array[EyeRules.Eye]) -> void:
	var gilded: Array[EyeRules.Eye] = eyes.filter(func(e: EyeRules.Eye) -> bool: return e.layer.deep)
	_arc(eyes.filter(func(e: EyeRules.Eye) -> bool: return not e.layer.deep), 0.0 if gilded.is_empty() else -0.055, 1.0 if gilded.is_empty() else 0.82)
	_arc(gilded, 0.095, 0.66)


## Un arc ; les plus forts plus grands et plus haut.
func _arc(eyes: Array[EyeRules.Eye], lift: float, scale_by: float) -> void:
	var n: int = eyes.size()
	var total: float = 0.0
	for e: EyeRules.Eye in eyes:
		total += size_for(e.kind, e.value) * 1.75
	var fit: float = minf(1.0, 1.12 / maxf(total, 0.01))
	var x: float = -total * fit * 0.5
	for i in n:
		var size: float = size_for(eyes[i].kind, eyes[i].value)
		var w: float = size * 1.75 * fit
		var az: float = x + w * 0.5
		x += w
		var u: float = az / 0.62
		var el: float = 0.335 + lift - 0.085 * u * u + (0.045 if i % 2 == 0 else -0.045) * (1.0 if n > 2 else 0.0) + 0.10 * (size - 0.085)
		var dir: Vector3 = (_forward * cos(az) + _right * sin(az)).normalized() * cos(el) + Vector3.UP * sin(el)
		_eyes.append(_make(eyes[i], _from + dir * DISTANCE, size * maxf(fit, 0.62) * scale_by * DISTANCE,
			_water + _right * az * 9.0 + _forward * (1.0 - 2.0 * absf(u))))


## Là où se trouve l'œil `i` dans le ciel.
func spot(i: int) -> Vector3:
	return _eyes[i]["at"]


func _make(data: EyeRules.Eye, at: Vector3, r: float, ground: Vector3) -> Dictionary:
	var kind: EyeRules.Kind = data.kind
	var col: Color = color_for(kind, data.base)
	var eye := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * r * 2.4 * 1.3
	eye.mesh = q
	var m := ShaderMaterial.new()
	m.shader = EYE
	m.set_shader_parameter(&"smoke", smoke())
	m.set_shader_parameter(&"iris", col)
	m.set_shader_parameter(&"ember", col.lerp(_pal.folk_wax, 0.32))
	m.set_shader_parameter(&"seed", _rng.randf())
	m.set_shader_parameter(&"open", 0.0)
	m.set_shader_parameter(&"power", 1.0)
	m.set_shader_parameter(&"twin", 1.0 if kind == EyeRules.Kind.TWIN else 0.0)
	m.set_shader_parameter(&"coin", 1.0 if kind == EyeRules.Kind.GOLD else 0.0)
	m.set_shader_parameter(&"blind", 1.0 if kind == EyeRules.Kind.BLIND else 0.0)
	eye.material_override = m
	eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(eye)
	eye.look_at_from_position(at, at * 2.0 - _from, Vector3.UP)
	eye.scale = Vector3.ONE * size_for(kind, data.base) / size_for(kind, data.value)
	var beam := MeshInstance3D.new()
	var strip := QuadMesh.new()
	strip.size = Vector2.ONE
	beam.mesh = strip
	var bm := ShaderMaterial.new()
	bm.shader = BEAM
	bm.set_shader_parameter(&"smoke", smoke())
	bm.set_shader_parameter(&"tint", col)
	bm.set_shader_parameter(&"seed", _rng.randf())
	bm.set_shader_parameter(&"strength", 0.0)
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	# Bande tendue de l'œil à l'eau, tournée vers la caméra.
	var axis: Vector3 = ground - at
	var side: Vector3 = axis.cross(_from - (at + ground) * 0.5).normalized()
	beam.global_transform = Transform3D(Basis(side * r * 1.5, -axis, side.cross(-axis.normalized())), (at + ground) * 0.5)
	var glow := OmniLight3D.new()
	glow.light_color = col
	glow.light_energy = 0.0
	glow.omni_range = 5.0 + mini(data.value, 6) * 1.6
	glow.position = ground + Vector3(0.0, 1.1, 0.0)
	add_child(glow)
	var label: Label3D = _label("or ×2" if kind == EyeRules.Kind.GOLD else "×%d" % data.base, &"black", 128, col)
	label.pixel_size = r * (0.0060 if kind == EyeRules.Kind.GOLD else 0.0085) * NUMBERS / DISTANCE
	label.position = _near(at - Vector3(0.0, r * 1.15, 0.0))
	var word: Label3D = _label("", &"bold", 64, col)
	word.pixel_size = maxf(r, 7.0) * 0.0066 * NUMBERS / DISTANCE
	word.position = _near(at - Vector3(0.0, r * 1.15 + maxf(r, 7.0) * 0.72, 0.0))
	return {"eye": eye, "mat": m, "beam": bm, "light": glow, "label": label, "word": word, "at": at, "r": r, "kind": kind, "value": data.base,
		"full": data.value, "color": col, "seed": _rng.randf(), "ground": ground, "number": label.pixel_size, "closed": false, "deep": data.layer.deep}


## Même direction que `at`, mais devant la brume.
func _near(at: Vector3) -> Vector3:
	return _from + (at - _from) * NUMBERS / DISTANCE


func _label(text: String, font: StringName, size: int, col: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = UITheme.font(font)
	label.font_size = size
	label.outline_size = size / 4
	label.modulate = Color(_pale(col), 0.0)
	label.outline_modulate = Color(_pal.ui_shade, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 4
	label.outline_render_priority = 3
	add_child(label)
	return label


func _pale(col: Color) -> Color:
	return col.lerp(_pal.folk_wax, 0.5).lightened(0.25)


## Ouvre l'œil `i` : la déchirure, puis le regard qui tombe sur l'eau. `word` : petit mot sous le nombre.
func open(i: int, word: String = "") -> void:
	var e: Dictionary = _eyes[i]
	var v: int = mini(e["value"], 6)
	var kind: EyeRules.Kind = e["kind"]
	var m: ShaderMaterial = e["mat"]
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"open", x), 0.0, 1.0, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"power", x), 1.6 + 0.5 * v, 1.0,
		0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"dilate", x), 1.0, 0.0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if kind == EyeRules.Kind.BLOOD:
		tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"drip", x), 0.02, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var beam: ShaderMaterial = e["beam"]
	var glow: float = 0.25 if kind == EyeRules.Kind.BLIND else 1.0
	tw.tween_method(func(x: float) -> void: beam.set_shader_parameter(&"strength", x), 0.0, (0.16 + 0.05 * v) * glow, 0.22).set_delay(0.06)
	tw.tween_property(e["light"], "light_energy", (1.4 + 0.9 * v) * glow, 0.2).set_delay(0.10)
	_pop(e, 0.0)
	if i > 0:
		_hush(_eyes[i - 1])
		if _eyes[i - 1]["deep"]:   # le compteur dit déjà le total
			(_eyes[i - 1]["label"] as Label3D).visible = false
	if word != "":
		_say(e, word, kind != EyeRules.Kind.PLAIN)
	Ripple.spawn(get_parent(), (e["ground"] as Vector3) * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, 0.03, 0.0), 1.2 + 0.8 * v, 1.3)
	_embers(e["at"], e["color"], (40 if kind == EyeRules.Kind.GOLD else 14) * v, e["r"])


## La valeur bouge : l'œil grandit ou se crispe, change de couleur, et un mot dit pourquoi.
func shift(i: int, value: int, word: String) -> void:
	var e: Dictionary = _eyes[i]
	var up: bool = value > int(e["value"])
	e["value"] = value
	var col: Color = color_for(e["kind"], value)
	e["color"] = col
	var m: ShaderMaterial = e["mat"]
	m.set_shader_parameter(&"iris", col)
	m.set_shader_parameter(&"ember", col.lerp(_pal.folk_wax, 0.32))
	(e["beam"] as ShaderMaterial).set_shader_parameter(&"tint", col)
	(e["light"] as OmniLight3D).light_color = col
	var label: Label3D = e["label"]
	label.text = "×%d" % value
	label.modulate = Color(_pale(col), label.modulate.a)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(e["eye"], "scale", Vector3.ONE * size_for(e["kind"], value) / size_for(e["kind"], e["full"]),
		0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if up:
		tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"power", x), 2.4, 1.0, 0.35)
		_embers(e["at"], col, 16, e["r"])
	else:
		tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"open", x), 0.30, 1.0, 0.35)
	_pop(e, 0.0)
	_say(e, ("+1 " if up else "−1 ") + word, false)


## Grosse valeur : onde dans le ciel. Le nombre s'efface le temps que le géant frappe l'écran.
func react(i: int) -> void:
	var e: Dictionary = _eyes[i]
	_ring(e["at"], e["color"], float(e["r"]) * (5.0 if int(e["value"]) == 4 else 8.0))
	var label: Label3D = e["label"]
	label.modulate.a = 0.0
	label.outline_modulate.a = 0.0
	_pop(e, 0.72)


## L'œil jumeau regarde celui qu'il copie : un trait de lumière les relie.
func link(i: int, source: int) -> void:
	var a: Vector3 = _eyes[source]["at"]
	var b: Vector3 = _eyes[i]["at"]
	var col: Color = _eyes[source]["color"]
	var strip := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	strip.mesh = q
	var m := ShaderMaterial.new()
	m.shader = BEAM
	m.set_shader_parameter(&"smoke", smoke())
	m.set_shader_parameter(&"tint", col)
	strip.material_override = m
	add_child(strip)
	var axis: Vector3 = b - a
	var side: Vector3 = axis.cross(_from - (a + b) * 0.5).normalized()
	strip.global_transform = Transform3D(Basis(side * float(_eyes[i]["r"]) * 0.5, -axis, side.cross(-axis.normalized())), (a + b) * 0.5)
	var from: ShaderMaterial = _eyes[source]["mat"]
	var tw: Tween = strip.create_tween()
	tw.tween_method(func(x: float) -> void:
		m.set_shader_parameter(&"strength", x)
		from.set_shader_parameter(&"power", 1.0 + 2.0 * x), 0.9, 0.0, 0.9)
	tw.tween_callback(strip.queue_free)


## L'œil de sang en fait taire un autre : il se referme pour de bon, et son nombre tombe.
func shut(i: int) -> void:
	var e: Dictionary = _eyes[i]
	e["closed"] = true
	var m: ShaderMaterial = e["mat"]
	var beam: ShaderMaterial = e["beam"]
	var red: Color = color_for(EyeRules.Kind.BLOOD, 1)
	m.set_shader_parameter(&"iris", red)
	var label: Label3D = e["label"]
	label.modulate = Color(_pale(red), label.modulate.a)
	(e["word"] as Label3D).visible = false
	_embers(e["at"], red, 40, e["r"])
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"open", x), 1.0, 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_method(func(x: float) -> void: beam.set_shader_parameter(&"strength", x), 0.2, 0.0, 0.2)
	tw.tween_property(e["light"], "light_energy", 0.0, 0.2)
	tw.tween_property(label, "position:y", label.position.y - 3.4, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(label, "modulate:a", 0.0, 0.6)
	tw.tween_property(label, "outline_modulate:a", 0.0, 0.6)


## Le nombre claque à sa place, après `late` secondes.
func _pop(e: Dictionary, late: float) -> void:
	var label: Label3D = e["label"]
	var full: float = e["number"]
	if e.has("pop") and (e["pop"] as Tween).is_valid():
		(e["pop"] as Tween).kill()
	var tw: Tween = label.create_tween().set_parallel(true)
	e["pop"] = tw
	label.pixel_size = full * 2.0
	tw.tween_property(label, "pixel_size", full, 0.2).set_delay(late).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(label, "modulate:a", 1.0, 0.08).set_delay(late)
	tw.tween_property(label, "outline_modulate:a", 0.9, 0.08).set_delay(late)


## Petit mot sous le nombre ; il s'efface, plus tard pour un œil spécial (`long`), et dès que l'œil suivant s'ouvre.
func _say(e: Dictionary, text: String, long: bool) -> void:
	var word: Label3D = e["word"]
	word.text = text
	if e.has("say") and (e["say"] as Tween).is_valid():
		(e["say"] as Tween).kill()
	var tw: Tween = word.create_tween()
	e["say"] = tw
	word.modulate = Color(_pale(e["color"]), 1.0)
	word.outline_modulate.a = 0.9
	tw.tween_interval(2.0 if long else 0.9)
	tw.tween_property(word, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(word, "outline_modulate:a", 0.0, 0.25)


func _hush(e: Dictionary) -> void:
	if e.has("say") and (e["say"] as Tween).is_valid():
		(e["say"] as Tween).kill()
	var word: Label3D = e["word"]
	var tw: Tween = word.create_tween().set_parallel(true)
	e["say"] = tw
	tw.tween_property(word, "modulate:a", 0.0, 0.12)
	tw.tween_property(word, "outline_modulate:a", 0.0, 0.12)


## Onde de feu qui s'élargit dans le ciel.
func _ring(at: Vector3, color: Color, r: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * r * 2.0
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = RING
	m.set_shader_parameter(&"smoke", smoke())
	m.set_shader_parameter(&"tint", color)
	m.set_shader_parameter(&"grow", 0.0)
	mi.material_override = m
	add_child(mi)
	mi.look_at_from_position(at, at * 2.0 - _from, Vector3.UP)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"grow", x), 0.0, 1.0, 1.5)
	tw.tween_callback(mi.queue_free)


## Braises arrachées à la déchirure, qui retombent.
func _embers(at: Vector3, color: Color, amount: int, r: float) -> void:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.4
	p.one_shot = true
	p.explosiveness = 0.92
	p.visibility_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = r * 0.6
	m.direction = Vector3.UP
	m.spread = 180.0
	m.initial_velocity_min = r * 0.4
	m.initial_velocity_max = r * 2.6
	m.gravity = Vector3(0.0, -r * 0.9, 0.0)
	m.damping_min = r * 0.4
	m.damping_max = r * 0.9
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 2.0
	m.scale_min = 0.3
	m.scale_max = 1.4
	m.color_ramp = DescentSet._fade_ramp()
	p.process_material = m
	p.draw_pass_1 = ember_quad(r * 0.10, color)
	p.position = at
	add_child(p)
	p.finished.connect(p.queue_free)
	p.restart()


## Étincelle ronde et vive, toujours face à la caméra.
static func ember_quad(size: float, color: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var d := StandardMaterial3D.new()
	d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d.vertex_color_use_as_albedo = true
	d.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	d.billboard_keep_scale = true
	d.disable_fog = true
	d.albedo_texture = Atmosphere._dot_texture(32, 0.0)
	d.albedo_color = color.lightened(0.35) * 1.6
	q.material = d
	return q


## Tous fixent la ligne, et leurs nombres filent se fondre au centre du ciel.
func gather(to: Vector3) -> void:
	create_tween().tween_property(self, "_focus", 1.0, 0.3)
	for i in _eyes.size():
		(_eyes[i]["word"] as Label3D).visible = false
		if _eyes[i]["closed"] or _eyes[i]["kind"] == EyeRules.Kind.GOLD:
			continue  # l'or ne compte pas dans la chance : il reste au ciel
		var label: Label3D = _eyes[i]["label"]
		if _eyes[i].has("pop"):
			(_eyes[i]["pop"] as Tween).kill()
		label.pixel_size = _eyes[i]["number"]
		label.modulate.a = 1.0
		label.outline_modulate.a = 0.9
		var tw: Tween = create_tween()
		tw.tween_interval(0.02 * i)
		tw.tween_property(label, "position", to, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(label, "pixel_size", label.pixel_size * 0.5, 0.34)
		tw.tween_callback(label.hide)


## Ils restent, plus sourds, pendant que la ligne remonte.
func smoulder() -> void:
	for e: Dictionary in _eyes:
		if e["closed"]:
			continue
		var m: ShaderMaterial = e["mat"]
		var beam: ShaderMaterial = e["beam"]
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"power", x), 1.0, 0.42, 0.8)
		tw.tween_method(func(x: float) -> void: beam.set_shader_parameter(&"strength", x), 0.16 + 0.05 * mini(e["value"], 6), 0.05, 0.8)
		tw.tween_property(e["light"], "light_energy", 0.7, 0.8)


func close() -> void:
	for i in _eyes.size():
		var e: Dictionary = _eyes[i]
		(e["label"] as Label3D).visible = false
		if e["closed"]:
			continue
		var m: ShaderMaterial = e["mat"]
		var beam: ShaderMaterial = e["beam"]
		var tw: Tween = create_tween().set_parallel(true)
		tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"open", x), 1.0, 0.0, 0.35).set_delay(0.03 * i)
		tw.tween_method(func(x: float) -> void: beam.set_shader_parameter(&"strength", x), 0.05, 0.0, 0.3)
		tw.tween_property(e["light"], "light_energy", 0.0, 0.3)
	get_tree().create_timer(1.2).timeout.connect(queue_free)


func _process(delta: float) -> void:
	_time += delta
	for e: Dictionary in _eyes:
		var s: float = e["seed"]
		var wander := Vector2(sin(floorf(_time * 1.4 + s * 5.0) * 12.9 + s * 40.0), sin(floorf(_time * 1.1 + s * 3.0) * 7.7 + s * 20.0) * 0.6)
		var to: Vector3 = (_water - (e["at"] as Vector3)).normalized()
		var stare := Vector2(clampf(to.dot(_right) * 1.6, -1.0, 1.0), -1.0)
		var m: ShaderMaterial = e["mat"]
		var now: Vector2 = m.get_shader_parameter(&"gaze") if m.get_shader_parameter(&"gaze") != null else Vector2.ZERO
		m.set_shader_parameter(&"gaze", now.lerp(wander.lerp(stare, maxf(_focus, 0.35)), 1.0 - exp(-9.0 * delta)))
