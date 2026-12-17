class_name PondDecor
extends Node3D
## Lieux marquants de l'étang : cabane du pêcheur, barques, clôtures, lanternes, feu de camp, bancs.
## Chaque élément réserve sa place (le décor aléatoire l'évite) et bloque le passage là où il est plein.

const CABIN_HALF := Vector2(2.7, 2.1)   ## demi-largeur et demi-profondeur des murs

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


func _box(b: LowPolyMesh, t: Transform3D, at: Vector3, size: Vector3, color: Color, bevel: float = 0.03) -> void:
	LowPolyShapes.beveled_box(b, t * Transform3D(Basis.IDENTITY, at), size, bevel, color, _rng, 0.03)


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- Cabane --------------------------------------------------------------------

## Repère local : -Z vers l'étang (terrasse et porte), faîtage le long de X.
func _build_cabin() -> void:
	var b := LowPolyMesh.new()
	var t: Transform3D = _zone.cabin_xform
	var log_col: Color = _pal.wood.lightened(0.22)
	var dark: Color = _pal.wood.darkened(0.12)
	var hw: float = CABIN_HALF.x
	var hd: float = CABIN_HALF.y
	# Soubassement de pierre, plancher et terrasse.
	_box(b, t, Vector3(0.0, -0.25, 0.0), Vector3(hw * 2.0 + 0.3, 1.1, hd * 2.0 + 0.3), _pal.rock, 0.08)
	for k in 6:
		_box(b, t, Vector3(0.0, 0.2, -hd - 0.35 - k * 0.3), Vector3(hw * 2.0 + 0.2, 0.1, 0.28), _pal.wood.lightened(0.08 * (k % 2)), 0.02)
	for sx: float in [-1.0, 0.0, 1.0]:
		_box(b, t, Vector3(sx * (hw - 0.1), -0.2, -hd - 1.75), Vector3(0.2, 0.75, 0.2), dark)
	for k in 2:
		_box(b, t, Vector3(-0.9, 0.12 - k * 0.14, -hd - 2.15 - k * 0.28), Vector3(1.3, 0.1, 0.3), _pal.wood, 0.02)
	# Murs en rondins équarris.
	for k in 6:
		var y: float = 0.5 + k * 0.4
		var tone: Color = log_col.darkened(0.05 * (k % 2))
		for sz: float in [-1.0, 1.0]:
			_box(b, t, Vector3(0.0, y, sz * hd), Vector3(hw * 2.0 + 0.35, 0.39, 0.22), tone, 0.06)
		for sx: float in [-1.0, 1.0]:
			_box(b, t, Vector3(sx * hw, y + 0.02, 0.0), Vector3(0.22, 0.39, hd * 2.0 + 0.35), tone.darkened(0.03), 0.06)
	# Toit : deux pentes en rangs de bardeaux, pignons fermés.
	var wall_top: float = 2.68
	var rise: float = 1.75
	var ridge := Vector3(0.0, wall_top + rise, 0.0)
	var a: float = atan2(rise, hd)
	var run: float = (hd + 0.65) / cos(a)
	var roof: Color = _pal.accent.lerp(_pal.wood, 0.35).darkened(0.08)
	for sz: float in [-1.0, 1.0]:
		var down := Vector3(0.0, -sin(a), sz * cos(a))
		var up := Vector3(0.0, cos(a), sz * sin(a))
		for k in 6:
			var mid: Vector3 = ridge + down * run * (k + 0.5) / 6.0 + up * (0.09 + 0.015 * k)
			var basis := Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))
			LowPolyShapes.beveled_box(b, t * Transform3D(basis, mid), Vector3(hw * 2.0 + 1.0, 0.1, run / 6.0 + 0.07), 0.025,
				roof.lightened(0.05) if k % 2 == 0 else roof.darkened(0.05), _rng, 0.02)
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (hw + 0.02)
		b.tri(t * Vector3(x, wall_top, -hd), t * Vector3(x, wall_top, hd), t * Vector3(x, ridge.y, 0.0), log_col.darkened(0.06), t.basis.x * sx)
		_box(b, t, Vector3(x + sx * 0.02, wall_top + 0.55, 0.0), Vector3(0.06, 0.5, 0.5), dark, 0.02)
	_box(b, t, ridge + Vector3(0.0, 0.14, 0.0), Vector3(hw * 2.0 + 1.1, 0.14, 0.26), roof.darkened(0.15), 0.04)
	# Auvent de la terrasse.
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, t * Vector3(sx * (hw - 0.05), 0.2, -hd - 1.7), t * Vector3(sx * (hw - 0.05), 2.2, -hd - 1.7), 0.09, 0.08, 6, dark, _rng)
	var canopy := Basis(Vector3.RIGHT, -0.22)
	for k in 4:
		var f: float = (float(k) + 0.5) / 4.0
		LowPolyShapes.beveled_box(b, t * Transform3D(canopy, Vector3(0.0, lerpf(2.68, 2.24, f), -hd - lerpf(0.1, 2.0, f))),
			Vector3(hw * 2.0 + 0.5, 0.09, 0.56), 0.02, roof.lightened(0.05) if k % 2 == 0 else roof.darkened(0.03), _rng, 0.02)
	# Porte et fenêtres.
	var paint: Color = _pal.water_shallow.lerp(_pal.water_deep, 0.35)
	_box(b, t, Vector3(-0.9, 1.22, -hd - 0.13), Vector3(1.0, 1.95, 0.08), paint)
	_box(b, t, Vector3(-0.9, 2.24, -hd - 0.13), Vector3(1.2, 0.12, 0.12), _pal.panel, 0.02)
	LowPolyShapes.blob(b, t * Vector3(-0.55, 1.2, -hd - 0.2), Vector3.ONE * 0.045, 0, _pal.flower_yellow, null, 0.0, 0.0)
	_window(b, t * Transform3D(Basis.IDENTITY, Vector3(1.2, 1.55, -hd - 0.12)), paint)
	_window(b, t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-hw - 0.12, 1.55, 0.0)), paint)
	_window(b, t * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(hw + 0.12, 1.55, -0.4)), paint)
	# Cheminée de pierre, sur le côté.
	for k in 9:
		_box(b, t, Vector3(hw + 0.42, -0.1 + k * 0.58, 1.1), Vector3(0.85 if k < 5 else 0.62, 0.6, 0.95 if k < 5 else 0.66),
			_pal.rock.lightened(0.06 * (k % 3)), 0.09)
	# Tas de bois, tonneau et cannes contre le mur.
	for row in 3:
		for k in 5 - row:
			var at := Vector3(-hw - 0.55, 0.14 + row * 0.2, -1.7 + k * 0.23 + row * 0.115)
			LowPolyShapes.limb(b, t * (at - Vector3(0.35, 0.0, 0.0)), t * (at + Vector3(0.35, 0.0, 0.0)), 0.11, 0.11, 6, _pal.wood.lightened(0.05), _rng, 0.08, 0.1)
	_barrel(b, t * Transform3D(Basis.IDENTITY, Vector3(hw - 0.5, 0.25, -hd - 0.55)), 0.8)
	for k in 3:
		LowPolyShapes.limb(b, t * Vector3(0.15 + k * 0.12, 0.25, -hd - 0.5), t * Vector3(0.05 + k * 0.2, 2.1, -hd - 0.18), 0.02, 0.012, 5,
			[_pal.accent, _pal.flower_yellow, paint][k], _rng)
	_done(b)
	_build_smoke(t * Vector3(hw + 0.42, 5.1, 1.1))
	_lamp(t * Vector3(0.6, 1.6, -hd - 1.1), 1.6, 4.5, _warm())


## Lumière des lanternes : ambre sale et blafard, pas le doré rassurant d'un camping.
func _warm() -> Color:
	return _pal.lamp_light


func _window(b: LowPolyMesh, t: Transform3D, paint: Color) -> void:
	LowPolyShapes.beveled_box(b, t, Vector3(1.1, 1.0, 0.08), 0.02, _pal.panel, _rng, 0.02)
	LowPolyShapes.beveled_box(_glow, t * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.03)), Vector3(0.9, 0.8, 0.05), 0.01,
		_pal.sun.lerp(_pal.flower_yellow, 0.35))
	_box(b, t, Vector3(0.0, 0.0, -0.06), Vector3(0.06, 0.8, 0.04), _pal.panel, 0.01)
	_box(b, t, Vector3(0.0, 0.0, -0.06), Vector3(0.9, 0.06, 0.04), _pal.panel, 0.01)
	for sx: float in [-1.0, 1.0]:
		_box(b, t, Vector3(sx * 0.74, 0.0, -0.02), Vector3(0.34, 1.02, 0.07), paint, 0.02)
	# Jardinière fleurie.
	_box(b, t, Vector3(0.0, -0.62, -0.14), Vector3(1.1, 0.2, 0.24), _pal.wood, 0.03)
	for k in 6:
		var col: Color = [_pal.accent, _pal.flower_yellow, _pal.panel][k % 3]
		LowPolyShapes.blob(b, t * Vector3(-0.42 + k * 0.17, -0.5, -0.15), Vector3(0.1, 0.08, 0.1), 0, _pal.grass.darkened(0.1), _rng, 0.1)
		LowPolyShapes.blob(b, t * Vector3(-0.42 + k * 0.17, -0.42, -0.17), Vector3(0.055, 0.05, 0.055), 0, col, _rng, 0.1)


## Fumée : bouffées mates qui montent, grossissent puis rétrécissent.
func _build_smoke(at: Vector3) -> void:
	var puff := LowPolyMesh.new()
	LowPolyShapes.blob(puff, Vector3.ZERO, Vector3.ONE * 0.5, 1, _pal.panel, _rng, 0.1, 0.02)
	var p := CPUParticles3D.new()
	p.mesh = puff.commit(LowPolyShapes.MATTE)
	p.amount = 12
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.direction = Vector3(0.45, 1.0, 0.2)
	p.spread = 6.0
	p.gravity = Vector3(0.08, 0.03, 0.04)
	p.initial_velocity_min = 0.55
	p.initial_velocity_max = 0.75
	p.angular_velocity_min = -20.0
	p.angular_velocity_max = 20.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25))
	curve.add_point(Vector2(0.45, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	add_child(p)


func _barrel(b: LowPolyMesh, t: Transform3D, h: float) -> void:
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.33, h * 0.5), Vector2(0.27, h), Vector2(0.0, h)]), 9,
		PackedColorArray([_pal.wood, _pal.wood.lightened(0.08), _pal.wood.lightened(0.08), _pal.wood.darkened(0.1)]), t, _rng)
	for y: float in [h * 0.16, h * 0.78]:
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.29, y), Vector2(0.335, y + 0.03), Vector2(0.29, y + 0.06)]), 9,
			PackedColorArray([_pal.rock.darkened(0.2)]), t, null, 0.0)


# --- Barques --------------------------------------------------------------------

func _build_boats() -> void:
	var dir: Vector2 = _zone.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	# Amarrée le long du grand ponton.
	var at: Vector2 = _zone.dock_root() - dir * 4.6 + side * 2.15
	var b := LowPolyMesh.new()
	boat_hull(b, Transform3D.IDENTITY, _pal.accent)
	var boat := LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE),
		Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) + 0.08), Vector3(at.x, 0.0, at.y)))
	_zone.add_floater(boat, 0.0)
	_zone.reserve(at, 2.4)
	var rope := LowPolyMesh.new()
	var post: Vector2 = _zone.dock_root() - dir * 2.2 + side * 1.1
	LowPolyShapes.limb(rope, Vector3(post.x, 0.62, post.y), Vector3(at.x + dir.x * 1.6, 0.56, at.y + dir.y * 1.6), 0.018, 0.018, 4, _pal.sand)
	_done(rope)
	# Tirée au sec devant la cabane.
	var t: Transform3D = _zone.cabin_xform
	var d := Vector2(t.basis.z.x, t.basis.z.z)
	var shore: Vector2 = _zone.shore_along(d.rotated(0.16)) + d * 0.9
	var dry := LowPolyMesh.new()
	boat_hull(dry, Transform3D(Basis(Vector3.UP, atan2(d.x, d.y) + 0.35) * Basis(Vector3.BACK, 0.16),
		Vector3(shore.x, _zone.ground_height(shore) + 0.2, shore.y)), _pal.water_shallow.lerp(_pal.water_deep, 0.3))
	_done(dry)
	_zone.reserve(shore, 2.2)
	_zone.block(shore + d * 0.8, 0.8)
	_zone.block(shore - d * 0.6, 0.8)


## Barque de 3,4 m (proue vers +Z). Le fond intérieur reste au-dessus de la flottaison : l'eau n'y apparaît pas.
func boat_hull(b: LowPolyMesh, t: Transform3D, paint: Color) -> void:
	var zs: Array[float] = [-1.6, -0.9, 0.0, 0.85, 1.45, 1.85]
	var ws: Array[float] = [0.5, 0.64, 0.7, 0.6, 0.34, 0.03]
	var hs: Array[float] = [0.46, 0.42, 0.4, 0.44, 0.52, 0.62]
	var inner: Color = _pal.wood.lightened(0.18)
	for i in zs.size() - 1:
		for sx: float in [-1.0, 1.0]:
			var out: Vector3 = t.basis * Vector3(sx, 0.0, 0.0)
			var g0: Vector3 = t * Vector3(sx * ws[i], hs[i], zs[i])
			var g1: Vector3 = t * Vector3(sx * ws[i + 1], hs[i + 1], zs[i + 1])
			var c0: Vector3 = t * Vector3(sx * ws[i] * 0.86, 0.13, zs[i])
			var c1: Vector3 = t * Vector3(sx * ws[i + 1] * 0.86, 0.13, zs[i + 1])
			var k0: Vector3 = t * Vector3(sx * ws[i] * 0.4, -0.16, zs[i] * 0.95)
			var k1: Vector3 = t * Vector3(sx * ws[i + 1] * 0.4, -0.16, zs[i + 1] * 0.95)
			b.quad(g0, g1, c1, c0, _pal.panel.darkened(0.03 * (i % 2)), out)
			b.quad(c0, c1, k1, k0, paint.darkened(0.03 * (i % 2)), out - t.basis.y * 0.8)
			# Plat-bord, intérieur et fond.
			var in0: Vector3 = t * Vector3(sx * maxf(ws[i] - 0.07, 0.0), hs[i], zs[i])
			var in1: Vector3 = t * Vector3(sx * maxf(ws[i + 1] - 0.07, 0.0), hs[i + 1], zs[i + 1])
			var f0: Vector3 = t * Vector3(sx * ws[i] * 0.7, 0.14, zs[i])
			var f1: Vector3 = t * Vector3(sx * ws[i + 1] * 0.7, 0.14, zs[i + 1])
			b.quad(g0, g1, in1, in0, paint, t.basis.y)
			b.quad(in0, in1, f1, f0, inner.darkened(0.06), -out)
			b.quad(f0, f1, t * Vector3(0.0, 0.14, zs[i + 1]), t * Vector3(0.0, 0.14, zs[i]), inner.darkened(0.03 * (i % 2)), t.basis.y)
	# Tableau arrière, bancs et rames.
	_box(b, t, Vector3(0.0, 0.2, -1.6), Vector3(0.92, 0.52, 0.07), paint, 0.02)
	for z: float in [-0.75, 0.45]:
		_box(b, t, Vector3(0.0, 0.31, z), Vector3(1.16, 0.05, 0.26), _pal.wood, 0.015)
	for sx: float in [-1.0, 1.0]:
		var tip: Vector3 = t * Vector3(sx * 0.4, 0.42, 1.0)
		LowPolyShapes.limb(b, t * Vector3(sx * 0.22, 0.4, -1.1), tip, 0.022, 0.022, 5, _pal.wood.lightened(0.25), _rng)
		LowPolyShapes.blob(b, tip, Vector3(0.08, 0.02, 0.24), 0, _pal.panel, null, 0.0, 0.0, t.basis)


# --- Petits aménagements ----------------------------------------------------------

## Clôtures basses le long du sentier, avec des ouvertures.
func _build_fences() -> void:
	var b := LowPolyMesh.new()
	for span: Vector2 in [Vector2(0.3, 0.62), Vector2(0.74, 1.1), Vector2(-0.5, -0.86), Vector2(-1.0, -1.4), Vector2(2.2, 2.36)]:
		var count: int = maxi(int(absf(span.y - span.x) * 33.0 / 1.9), 2)
		var prev := Vector3.INF
		for i in count + 1:
			var ang: float = lerpf(span.x, span.y, float(i) / count)
			var p: Vector2 = _zone.walk_point(ang) + _zone.dock_direction.normalized().rotated(ang) * 1.9
			var foot: Vector3 = _zone.ground_point(p)
			var lean := Vector3(_rng.randf_range(-0.04, 0.04), 1.0, _rng.randf_range(-0.04, 0.04))
			LowPolyShapes.limb(b, foot - Vector3(0.0, 0.15, 0.0), foot + lean * 0.92, 0.075, 0.06, 6, _pal.wood.lightened(0.1), _rng, 0.05)
			if prev != Vector3.INF:
				for h: float in [0.42, 0.74]:
					var j := Vector3(0.0, _rng.randf_range(-0.03, 0.03), 0.0)
					LowPolyShapes.limb(b, prev + Vector3.UP * h + j, foot + Vector3.UP * h - j, 0.045, 0.045, 5, _pal.wood.lightened(0.18), _rng, 0.05)
				for k in 5:
					_zone.block(_flat(prev.lerp(foot, k / 5.0)), 0.32)
			_zone.block(p, 0.32)
			_zone.reserve(p, 1.0)
			prev = foot
	_done(b)


func _build_lanterns() -> void:
	var b := LowPolyMesh.new()
	var dir: Vector2 = _zone.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	var places: Array[Vector2] = [_zone.dock_root() - side * 1.5 + dir * 0.5]
	for ang: float in [0.68, -0.93, 1.5, 2.42, -1.62, -2.6]:
		places.append(_zone.walk_point(ang) + dir.rotated(ang) * 1.5)
	places.append(_flat(_zone.cabin_xform * Vector3(-2.9, 0.0, -5.4)))
	for p: Vector2 in places:
		var foot: Vector3 = _zone.ground_point(p)
		var toward: Vector2 = (_zone.pond_center - p).normalized()
		var arm := Vector3(toward.x, 0.0, toward.y)
		var wood: Color = _pal.wood.darkened(0.05)
		LowPolyShapes.limb(b, foot - Vector3(0.0, 0.2, 0.0), foot + Vector3(0.0, 2.15, 0.0), 0.075, 0.055, 6, wood, _rng)
		LowPolyShapes.limb(b, foot + Vector3(0.0, 2.02, 0.0) - arm * 0.1, foot + Vector3(0.0, 2.08, 0.0) + arm * 0.5, 0.04, 0.035, 5, wood, _rng)
		LowPolyShapes.limb(b, foot + Vector3(0.0, 1.7, 0.0), foot + Vector3(0.0, 2.04, 0.0) + arm * 0.3, 0.028, 0.028, 4, wood, _rng)
		lantern(b, _glow, foot + Vector3(0.0, 2.02, 0.0) + arm * 0.43, _pal)
		_lamp(foot + Vector3(0.0, 1.7, 0.0) + arm * 0.6, 1.85, 5.0, _warm())
		_zone.block(p, 0.28)
		_zone.reserve(p, 0.8)
	_done(b)


## Petite lanterne suspendue sous `hook` : monture sombre dans `b`, verre lumineux dans `glow`.
static func lantern(b: LowPolyMesh, glow: LowPolyMesh, hook: Vector3, pal: Palette) -> void:
	var iron: Color = pal.cloth_dark.darkened(0.15)
	LowPolyShapes.limb(b, hook, hook - Vector3(0.0, 0.1, 0.0), 0.01, 0.01, 4, iron)
	var t := Transform3D(Basis.IDENTITY, hook - Vector3(0.0, 0.45, 0.0))
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.27), Vector2(0.15, 0.27), Vector2(0.04, 0.37), Vector2(0.0, 0.38)]), 6,
		PackedColorArray([iron]), t, null, 0.0)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.12, 0.05), Vector2(0.0, 0.05)]), 6,
		PackedColorArray([iron]), t, null, 0.0)
	LowPolyShapes.lathe(glow, PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.09, 0.05), Vector2(0.105, 0.16), Vector2(0.09, 0.27), Vector2(0.0, 0.27)]), 6,
		PackedColorArray([pal.lamp_glass.darkened(0.45)]), t, null, 0.0)


## Près du gros rocher : feu de camp éteint, rondins pour s'asseoir et cairn.
func _build_campfire() -> void:
	var b := LowPolyMesh.new()
	var dir: Vector2 = _zone.dock_direction.normalized()
	var c: Vector2 = _zone.walk_point(1.62) + dir.rotated(1.62) * 4.2
	var at: Vector3 = _zone.ground_point(c)
	for k in 9:
		var a: float = TAU * k / 9.0
		LowPolyShapes.blob(b, at + Vector3(cos(a) * 0.52, 0.06, sin(a) * 0.52), Vector3(0.16, 0.12, 0.14), 0, _pal.rock, _rng, 0.15, 0.06)
	LowPolyShapes.blob(b, at, Vector3(0.42, 0.06, 0.42), 1, _pal.text.lightened(0.15), _rng, 0.1, 0.06)
	for k in 4:
		var a: float = TAU * k / 4.0 + 0.3
		var out := Vector3(cos(a), 0.0, sin(a))
		LowPolyShapes.limb(b, at + out * 0.36 + Vector3(0.0, 0.06, 0.0), at + Vector3(0.0, 0.42, 0.0) - out * 0.05, 0.06, 0.045, 5, _pal.wood.darkened(0.3), _rng)
	_build_fire(at + Vector3(0.0, 0.1, 0.0))
	for k in 3:
		var a: float = TAU * k / 3.0 + 0.9
		var along := Vector3(-sin(a), 0.0, cos(a))
		var m: Vector3 = at + Vector3(cos(a), 0.0, sin(a)) * 1.75
		m.y = _zone.ground_height(_flat(m)) + 0.2
		_log(b, m - along * 0.75, m + along * 0.75, 0.23)
		for s: float in [-0.5, 0.0, 0.5]:
			_zone.block(_flat(m + along * s), 0.42)
	_zone.block(c, 0.65)
	_zone.reserve(c, 3.2)
	_zone.clear_grass(c, 1.5)
	# Cairn au bord du sentier.
	var e: Vector2 = _zone.walk_point(2.02) + dir.rotated(2.02) * 1.8
	var y: float = _zone.ground_height(e)
	for k in 5:
		var r: float = 0.46 - k * 0.08
		LowPolyShapes.blob(b, Vector3(e.x + _rng.randf_range(-0.04, 0.04), y + r * 0.45, e.y + _rng.randf_range(-0.04, 0.04)),
			Vector3(r, r * 0.55, r * 0.9), 1, _pal.rock.lightened(0.05 * (k % 2)), _rng, 0.08, 0.03, Basis(Vector3.UP, k * 1.3))
		y += r * 0.85
	_zone.block(e, 0.55)
	_zone.reserve(e, 1.0)
	_done(b)


## Flammes à facettes, visibles la nuit seulement.
func _build_fire(at: Vector3) -> void:
	_fire = Node3D.new()
	_fire.position = at
	_fire.visible = false
	add_child(_fire)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 4:
		var b := LowPolyMesh.new()
		var h: float = [0.85, 0.6, 0.5, 0.55][k]
		var tint: Color = [_pal.flower_yellow, _pal.accent.lerp(_pal.flower_yellow, 0.4), _pal.accent, _pal.dusk_horizon][k]
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(h * 0.24, h * 0.2), Vector2(h * 0.15, h * 0.55), Vector2(0.0, h)]), 6,
			PackedColorArray([tint]), Transform3D.IDENTITY, null, 0.0)  # sans _rng : le reste du décor ne bouge pas
		var out := Vector3(cos(k * 2.1), 0.0, sin(k * 2.1)) * (0.0 if k == 0 else 0.17)
		LowPolyShapes.make_instance(_fire, b.commit(mat), Transform3D(Basis.IDENTITY, out), false)
	_fire_lamp = _lamp(at + Vector3(0.0, 0.9, 0.0), 2.6, 7.0, _pal.dusk_horizon)


func _log(b: LowPolyMesh, p0: Vector3, p1: Vector3, r: float) -> void:
	LowPolyShapes.limb(b, p0, p1, r, r * 0.95, 8, _pal.wood.darkened(0.08), _rng, 0.06, 0.02)
	var ax: Vector3 = (p1 - p0).normalized()
	for s: float in [-1.0, 1.0]:
		var end: Vector3 = p0 if s < 0.0 else p1
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(r * 0.8, 0.0), Vector2(0.0, 0.012)]), 8, PackedColorArray([_pal.wood.lightened(0.3)]),
			Transform3D(LowPolyShapes.basis_from_y(ax * s), end + ax * s * 0.012), _rng, 0.02)


## Deux bancs tournés vers l'eau.
func _build_benches() -> void:
	var b := LowPolyMesh.new()
	for ang: float in [2.48, -2.35]:
		var d: Vector2 = _zone.dock_direction.normalized().rotated(ang)
		var p: Vector2 = _zone.walk_point(ang) + d * 1.8
		var t := Transform3D(Basis.looking_at(Vector3(-d.x, 0.0, -d.y), Vector3.UP), _zone.ground_point(p))
		for k in 3:
			_box(b, t, Vector3(0.0, 0.46, -0.16 + k * 0.15), Vector3(1.6, 0.06, 0.13), _pal.wood.lightened(0.12), 0.015)
		for k in 2:
			_box(b, t, Vector3(0.0, 0.7 + k * 0.17, 0.26 + k * 0.03), Vector3(1.6, 0.13, 0.05), _pal.wood.lightened(0.12), 0.015)
		for sx: float in [-0.62, 0.62]:
			_box(b, t, Vector3(sx, 0.18, -0.02), Vector3(0.1, 0.54, 0.4), _pal.rock.darkened(0.1), 0.03)
			_box(b, t, Vector3(sx, 0.66, 0.31), Vector3(0.07, 0.5, 0.05), _pal.wood.darkened(0.1), 0.015)
			_zone.block(_flat(t * Vector3(sx, 0.0, 0.0)), 0.5)
		_zone.block(p, 0.5)
		_zone.reserve(p, 1.3)
	_done(b)


## À l'entrée du ponton : caisse, seau, et une bouée accrochée à un poteau.
func _build_dock_gear() -> void:
	var b := LowPolyMesh.new()
	var dir: Vector2 = _zone.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	var p: Vector2 = _zone.dock_root() - side * 2.5 + dir * 0.9
	var t := Transform3D(Basis(Vector3.UP, 0.5), _zone.ground_point(p))
	_box(b, t, Vector3(0.0, 0.2, 0.0), Vector3(0.72, 0.42, 0.5), _pal.wood.lightened(0.15))
	for y: float in [0.1, 0.3]:
		_box(b, t, Vector3(0.0, y, -0.25), Vector3(0.76, 0.06, 0.05), _pal.wood.darkened(0.05), 0.01)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.18, 0.3), Vector2(0.15, 0.3),
		Vector2(0.13, 0.22), Vector2(0.0, 0.22)]), 9,
		PackedColorArray([_pal.rock, _pal.rock.lightened(0.2), _pal.rock, _pal.rock, _pal.water_shallow]),
		t * Transform3D(Basis.IDENTITY, Vector3(0.1, 0.41, 0.0)), null, 0.0)
	_zone.block(p, 0.55)
	_zone.reserve(p, 1.0)
	var post: Vector2 = _zone.dock_root() - dir * 9.0 + side * 1.22
	var c := Vector3(post.x, 0.36, post.y)
	var out := Vector3(side.x, 0.0, side.y)
	var across := Vector3(dir.x, 0.0, dir.y)
	for k in 12:
		var a0: float = TAU * k / 12.0
		var a1: float = TAU * (k + 1) / 12.0
		var p0: Vector3 = c + (across * cos(a0) + Vector3.UP * sin(a0)) * 0.22 + out * 0.1
		var p1: Vector3 = c + (across * cos(a1) + Vector3.UP * sin(a1)) * 0.22 + out * 0.1
		@warning_ignore("integer_division")
		LowPolyShapes.limb(b, p0, p1, 0.06, 0.06, 6, _pal.accent if (k / 3) % 2 == 0 else _pal.panel, null, 0.0, 0.2)
	_done(b)
