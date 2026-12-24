class_name PondDecor
extends Node3D
## Lieux marquants de l'étang : cabane du pêcheur, barques, clôtures, lanternes, feu de camp, bancs.
## Chaque élément réserve sa place (le décor aléatoire l'évite) et bloque le passage là où il est plein.

const CABIN_HALF := Vector2(2.7, 2.1)   ## demi-largeur et demi-profondeur des murs

const FIRE_SHADER: Shader = preload("res://shaders/feu.gdshader")

var _zone: PondZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _lamps: Array[OmniLight3D] = []
var _fire: Node3D
var _fire_lamp: OmniLight3D
var _time: float = 0.0
var _lit: float = 0.0
static var _glow_mat: StandardMaterial3D
var _glow: LowPolyMesh   # verre des lanternes et vitres, regroupés dans un matériau lumineux


func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 915
	_glow = LowPolyMesh.new()
	_build_cabin()
	_build_boats()
	_build_fences()
	_build_lanterns()
	_build_campfire()
	_build_benches()
	_build_dock_gear()
	LowPolyShapes.make_instance(self, _glow.commit(glow_material(_pal)), Transform3D.IDENTITY, false)


## Verre éclairé de l'intérieur : lanternes et vitres.
static func glow_material(pal: Palette) -> StandardMaterial3D:
	if _glow_mat != null:
		return _glow_mat
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.emission_enabled = true
	mat.emission = pal.lamp_glass
	mat.emission_energy_multiplier = 0.4
	_glow_mat = mat
	return mat


## Lanternes, fenêtres et feu de camp s'allument à la tombée de la nuit (0 = jour, 1 = nuit).
func set_night(night: float) -> void:
	glow_material(_pal).emission_energy_multiplier = lerpf(0.4, 0.75, night)
	var lit: float = smoothstep(0.1, 0.8, night)
	_lit = lit
	for lamp: OmniLight3D in _lamps:
		lamp.visible = lit > 0.01
		lamp.light_energy = float(lamp.get_meta(&"energy")) * lit
	if _fire != null:
		_fire.visible = lit > 0.01
		_fire.scale = Vector3.ONE * maxf(lit, 0.01)


## Combat d'un boss : les lampes de l'étang, du village et de l'étal faiblissent (0 = normales, 1 = presque éteintes).
static var dread: float = 0.0


## Vacillement d'une lanterne (environ 0,8 à 1) ; de temps en temps, elle faiblit quelques secondes et crachote,
## chacune à son heure (`phase`). Jamais d'extinction brutale ni de flash.
static func lamp_flicker(t: float, phase: float) -> float:
	var f: float = (0.92 + 0.05 * sin(t * 5.3 + phase * 7.1) + 0.03 * sin(t * 13.7 + phase * 3.3)) * (1.0 - 0.8 * dread)
	if GameOptions.reduce_flashes:
		return f
	var period: float = 31.0 + fposmod(phase * 17.0, 23.0)
	var c: float = fposmod(t + phase * 29.0, period)
	var dip: float = smoothstep(0.0, 0.6, c) * (1.0 - smoothstep(2.2, 3.6, c))
	return f * (1.0 - dip * (0.55 + 0.15 * sin(t * 23.0 + phase)))


## Graine de vacillement propre à une lampe, tirée de sa position.
static func lamp_seed(lamp: Node3D) -> float:
	return fposmod(lamp.position.x * 0.37 + lamp.position.z * 0.71, 10.0)


func _process(delta: float) -> void:
	_time += delta
	if _lit > 0.01:
		for lamp: OmniLight3D in _lamps:
			if lamp != _fire_lamp:
				lamp.light_energy = float(lamp.get_meta(&"energy")) * _lit * lamp_flicker(_time, lamp_seed(lamp))
	if _fire == null or not _fire.visible:
		return
	# Flammes qui dansent ; la lumière reste stable avec « Réduire les flashs ».
	var dance: float = sin(_time * 7.0) * 0.5 + sin(_time * 11.3 + 1.0) * 0.3 + sin(_time * 17.9) * 0.2
	for k in _fire.get_child_count():
		var flame: Node3D = _fire.get_child(k) as Node3D
		flame.scale = Vector3(1.0, 1.0 + 0.16 * sin(_time * (6.0 + k * 1.7) + k * 2.0), 1.0)
		flame.rotation.z = 0.07 * sin(_time * (4.1 + k) + k)
	var flare: float = 1.0 if GameOptions.reduce_flashes else 1.0 + dance * 0.12
	_fire_lamp.light_energy = float(_fire_lamp.get_meta(&"energy")) * _fire.scale.x * (1.0 - 0.7 * dread) * flare


func _lamp(at: Vector3, energy: float, reach: float, color: Color) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = 0.0
	lamp.visible = false
	lamp.omni_range = reach
	lamp.light_specular = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 75.0
	# Halo serré : une flaque de lumière, et le noir juste après.
	lamp.omni_attenuation = 1.6
	lamp.set_meta(&"energy", energy)
	add_child(lamp)
	_lamps.append(lamp)
	LightHalo.attach(lamp, clampf(reach * 0.17, 0.3, 1.3), 0.32)
	return lamp


func _done(b: LowPolyMesh) -> void:
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- Cabane --------------------------------------------------------------------

## Repère local : -Z vers l'étang (terrasse et porte), faîtage le long de X.
func _build_cabin() -> void:
	var t: Transform3D = _zone.cabin_xform
	var hw: float = CABIN_HALF.x
	var hd: float = CABIN_HALF.y
	DecorModels.place(self, "cabane", t)
	# Vitres éclairées, dans les encadrements du modèle.
	for pane: Transform3D in [Transform3D(Basis.IDENTITY, Vector3(1.2, 1.55, -hd - 0.217)),
			Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-hw - 0.217, 1.55, 0.0)),
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(hw + 0.217, 1.55, -0.4))]:
		LowPolyShapes.beveled_box(_glow, t * pane, Vector3(0.9, 0.8, 0.02), 0.004, _pal.sun.lerp(_pal.flower_yellow, 0.35))
	_build_smoke(t * Vector3(hw + 0.42, 5.1, 1.1))
	_lamp(t * Vector3(0.6, 1.6, -hd - 1.1), 1.6, 4.5, _warm())


## Lumière des lanternes : ambre sale et blafard, pas le doré rassurant d'un camping.
func _warm() -> Color:
	return _pal.lamp_light


## Fumée : bouffées molles que le vent couche, grossissent et s'effacent.
func _build_smoke(at: Vector3) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = Atmosphere.smoke_texture()
	m.vertex_color_use_as_albedo = true
	quad.material = m
	var p := CPUParticles3D.new()
	p.mesh = quad
	p.amount = 26
	p.lifetime = 7.5
	p.preprocess = 7.5
	p.direction = Vector3(0.4, 1.0, 0.25)
	p.spread = 9.0
	p.gravity = Vector3(Atmosphere.WIND.x * 0.22, 0.02, Atmosphere.WIND.y * 0.22)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 0.9
	p.angle_max = 360.0
	p.angular_velocity_min = -14.0
	p.angular_velocity_max = 14.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.28))
	grow.add_point(Vector2(1.0, 1.7))
	p.scale_amount_curve = grow
	var tint: Color = _pal.folk_mist.darkened(0.45)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	fade.colors = PackedColorArray([Color(_pal.lamp_light.darkened(0.45), 0.0), Color(tint, 0.34), Color(tint, 0.0)])
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	add_child(p)


# --- Barques --------------------------------------------------------------------

func _build_boats() -> void:
	var dir: Vector2 = _zone.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	# Amarrée le long du grand ponton.
	var at: Vector2 = _zone.dock_root() - dir * 4.6 + side * 2.15
	var boat := LowPolyShapes.make_instance(self, DecorModels.mesh("barque_rouge"),
		Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) + 0.08), Vector3(at.x, 0.0, at.y)))
	_zone.add_floater(boat, 0.0)
	_zone.reserve(at, 2.4)
	var post: Vector2 = _zone.dock_root() - dir * 2.2 + side * 1.1
	LowPolyShapes.make_instance(self, SmoothMesh.rope(Vector3(post.x, 0.62, post.y), Vector3(at.x + dir.x * 1.6, 0.56, at.y + dir.y * 1.6), _pal.folk_rope))
	# Tirée au sec devant la cabane.
	var t: Transform3D = _zone.cabin_xform
	var d := Vector2(t.basis.z.x, t.basis.z.z)
	var shore: Vector2 = _zone.shore_along(d.rotated(0.16)) + d * 0.9
	LowPolyShapes.make_instance(self, DecorModels.mesh("barque_bleue"), Transform3D(
		Basis(Vector3.UP, atan2(d.x, d.y) + 0.35) * Basis(Vector3.BACK, 0.16), Vector3(shore.x, _zone.ground_height(shore) + 0.2, shore.y)))
	_zone.reserve(shore, 2.2)
	_zone.block(shore + d * 0.8, 0.8)
	_zone.block(shore - d * 0.6, 0.8)


# --- Petits aménagements ----------------------------------------------------------

## Clôtures basses le long du sentier, avec des ouvertures.
func _build_fences() -> void:
	var batch := DecorBatch.new()
	for span: Vector2 in [Vector2(0.3, 0.62), Vector2(0.74, 1.1), Vector2(-0.5, -0.86), Vector2(-1.0, -1.4), Vector2(2.2, 2.36)]:
		var count: int = maxi(int(absf(span.y - span.x) * 33.0 / 1.9), 2)
		var prev := Vector3.INF
		for i in count + 1:
			var ang: float = lerpf(span.x, span.y, float(i) / count)
			var p: Vector2 = _zone.walk_point(ang) + _zone.dock_direction.normalized().rotated(ang) * 1.9
			# On laisse passer les chemins qui partent vers les lieux du second plan.
			if PondZone.OUTER_SITES.values().any(func(o: Array) -> bool: return absf(float(o[0]) - ang) < 0.065):
				prev = Vector3.INF
				continue
			var foot: Vector3 = _zone.ground_point(p)
			var lean := Vector3(_rng.randf_range(-0.04, 0.04), 1.0, _rng.randf_range(-0.04, 0.04))
			batch.add("cloture_poteau", Transform3D(LowPolyShapes.basis_from_y(lean.normalized())
				* Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.0, 0.85, 1.0)), foot))
			if prev != Vector3.INF:
				for h: float in [0.42, 0.74]:
					var j := Vector3(0.0, _rng.randf_range(-0.03, 0.03), 0.0)
					batch.span("cloture_lisse", prev + Vector3.UP * h + j, foot + Vector3.UP * h - j)
				for k in 5:
					_zone.block(_flat(prev.lerp(foot, k / 5.0)), 0.32)
			_zone.block(p, 0.32)
			_zone.reserve(p, 1.0)
			prev = foot
	batch.flush(self)


func _build_lanterns() -> void:
	var dir: Vector2 = _zone.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	var places: Array[Vector2] = [_zone.dock_root() - side * 1.5 + dir * 0.5]
	for ang: float in [0.68, -1.0, 1.5, 2.42, -1.62, -2.6]:
		places.append(_zone.walk_point(ang) + dir.rotated(ang) * 1.5)
	places.append(_flat(_zone.cabin_xform * Vector3(-2.9, 0.0, -5.4)))
	for p: Vector2 in places:
		_lantern_post(p, (_zone.pond_center - p).normalized())


## Lanterne sur poteau, plantée en `p`, bras tourné vers `toward`.
func _lantern_post(p: Vector2, toward: Vector2) -> void:
	var foot: Vector3 = _zone.ground_point(p)
	var arm := Vector3(toward.x, 0.0, toward.y)
	DecorModels.place(self, "poteau_lanterne", Transform3D(Basis.looking_at(arm, Vector3.UP), foot))
	lantern(self, _glow, foot + Vector3(0.0, 2.02, 0.0) + arm * 0.43, _pal)
	_lamp(foot + Vector3(0.0, 1.7, 0.0) + arm * 0.6, 1.85, 5.0, _warm())
	_zone.block(p, 0.28)
	_zone.reserve(p, 0.8)


## Petite lanterne suspendue sous `hook` : monture de fer posée dans `parent`, verre lumineux ajouté à `glow`.
static func lantern(parent: Node, glow: LowPolyMesh, hook: Vector3, pal: Palette) -> MeshInstance3D:
	LowPolyShapes.lathe(glow, PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.075, 0.05), Vector2(0.09, 0.09), Vector2(0.095, 0.16),
		Vector2(0.09, 0.23), Vector2(0.07, 0.27), Vector2(0.0, 0.27)]), 12, PackedColorArray([pal.lamp_glass.darkened(0.45)]),
		Transform3D(Basis.IDENTITY, hook - Vector3(0.0, 0.45, 0.0)), null, 0.0)
	return DecorModels.place(parent, "lanterne", Transform3D(Basis.IDENTITY, hook))


## Près du gros rocher : feu de camp éteint, rondins pour s'asseoir et cairn.
func _build_campfire() -> void:
	var dir: Vector2 = _zone.dock_direction.normalized()
	var c: Vector2 = _zone.walk_point(1.62) + dir.rotated(1.62) * 4.2
	var at: Vector3 = _zone.ground_point(c)
	DecorModels.place(self, "feu_camp", Transform3D(Basis.IDENTITY, at))
	_build_fire(at + Vector3(0.0, 0.1, 0.0))
	for k in 3:
		var a: float = TAU * k / 3.0 + 0.9
		var along := Vector3(-sin(a), 0.0, cos(a))
		var m: Vector3 = at + Vector3(cos(a), 0.0, sin(a)) * 1.75
		for s: float in [-0.5, 0.0, 0.5]:
			_zone.block(_flat(m + along * s), 0.42)
	_zone.block(c, 0.65)
	_zone.reserve(c, 3.2)
	_zone.clear_grass(c, 1.5)
	# Cairn au bord du sentier.
	var e: Vector2 = _zone.walk_point(2.02) + dir.rotated(2.02) * 1.8
	DecorModels.place(self, "cairn", Transform3D(Basis(Vector3.UP, 1.3), _zone.ground_point(e)))
	_zone.block(e, 0.55)
	_zone.reserve(e, 1.0)


## Flammes, visibles la nuit seulement.
func _build_fire(at: Vector3) -> void:
	_fire = Node3D.new()
	_fire.position = at
	_fire.visible = false
	add_child(_fire)
	for k in 4:
		var h: float = [0.95, 0.68, 0.56, 0.62][k]
		var mat := ShaderMaterial.new()
		mat.shader = FIRE_SHADER
		mat.set_shader_parameter(&"core", _pal.flower_yellow.lerp(_pal.folk_flame, 0.4))
		mat.set_shader_parameter(&"rim", _pal.accent.lerp(_pal.dusk_horizon, 0.4))
		mat.set_shader_parameter(&"height", h)
		mat.set_shader_parameter(&"seed", float(k))
		var b := SmoothMesh.new()
		b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(h * 0.17, h * 0.05), Vector2(h * 0.25, h * 0.20), Vector2(h * 0.20, h * 0.45),
			Vector2(h * 0.09, h * 0.75),
			Vector2(0.0, h)]), 20, Color.WHITE, SmoothMesh.Matter.WAX, Transform3D.IDENTITY, 4)
		var out := Vector3(cos(k * 2.1), 0.0, sin(k * 2.1)) * (0.0 if k == 0 else 0.17)
		LowPolyShapes.make_instance(_fire, b.commit(mat), Transform3D(Basis.IDENTITY, out), false)
	_fire_lamp = _lamp(at + Vector3(0.0, 0.9, 0.0), 2.6, 7.0, _pal.dusk_horizon)


## Deux bancs tournés vers l'eau.
func _build_benches() -> void:
	for ang: float in [2.48, -2.35]:
		var d: Vector2 = _zone.dock_direction.normalized().rotated(ang)
		var p: Vector2 = _zone.walk_point(ang) + d * 1.8
		var t := Transform3D(Basis.looking_at(Vector3(-d.x, 0.0, -d.y), Vector3.UP), _zone.ground_point(p))
		DecorModels.place(self, "banc", t)
		for sx: float in [-0.62, 0.62]:
			_zone.block(_flat(t * Vector3(sx, 0.0, 0.0)), 0.5)
		_zone.block(p, 0.5)
		_zone.reserve(p, 1.3)


## À l'entrée du ponton : caisse, seau, et une bouée accrochée à un poteau.
func _build_dock_gear() -> void:
	var dir: Vector2 = _zone.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	var p: Vector2 = _zone.dock_root() - side * 2.5 + dir * 0.9
	DecorModels.place(self, "caisse", Transform3D(Basis(Vector3.UP, 0.5), _zone.ground_point(p)))
	_zone.block(p, 0.55)
	_zone.reserve(p, 1.0)
	var post: Vector2 = _zone.dock_root() - dir * 9.0 + side * 1.22
	var out := Vector3(side.x, 0.0, side.y)
	DecorModels.place(self, "bouee", Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), Vector3(post.x, 0.36, post.y) + out * 0.1))
