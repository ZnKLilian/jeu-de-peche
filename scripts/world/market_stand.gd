class_name MarketStand
extends Node3D
## Comptoir de l'étang : une baraque de planches noircies au toit de bardeaux affaissé, filet troué jeté sur le
## devant, poissons pendus à des crochets, billot taché où reste planté un hachoir, bocaux d'anguilles sur
## l'étagère, deux lanternes qui fument. Le marchand est un vieux pêcheur voûté, long et maigre, en ciré, le
## visage pâle à l'ombre de son chapeau : il respire, suit le joueur des yeux, lève lentement la main quand on
## approche et incline la tête quand on lui vend quelque chose.
## Repère local : -Z est le devant de l'étal (côté client), le marchand se tient derrière (+Z).

@export var display_name: String = "Comptoir de l'étang"

## Point (global) où le joueur se tient pour parler au marchand.
var approach: Vector3:
	get:
		return global_transform * Vector3(0.0, 0.0, -1.35)
## Position (globale) que le marchand regarde ; Vector3.INF pour regarder droit devant.
var watch_target: Vector3 = Vector3.INF

var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _merchant: Node3D
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _hanging: Array[Node3D] = []
var _sign: Node3D
var _time: float = 0.0
var _head_yaw: float = 0.0
var _wave_t: float = -1.0
var _cheer_t: float = -1.0
var _greeted: bool = false
var _lamps: Array[OmniLight3D] = []


func _ready() -> void:
	_pal = Palette.get_default()
	_rng.seed = 4242
	_build_stall()
	_build_merchant()


## Lanternes : lueur basse et vacillante (toujours la nuit).
func set_night(night: float) -> void:
	for lamp: OmniLight3D in _lamps:
		lamp.set_meta(&"energy", lerpf(0.8, 1.5, night))
		lamp.omni_range = lerpf(2.6, 3.8, night)


func _process(delta: float) -> void:
	_time += delta
	# Salut quand le joueur arrive près de l'étal.
	if watch_target != Vector3.INF:
		var d: float = Vector2(watch_target.x - approach.x, watch_target.z - approach.z).length()
		if d < 3.5 and not _greeted:
			_greeted = true
			greet()
		elif d > 6.0:
			_greeted = false
	_animate(delta)


## Le marchand lève lentement la main.
func greet() -> void:
	if _wave_t < 0.0 and _cheer_t < 0.0:
		_wave_t = 0.0


## Une vente : il incline la tête, frotte ses longues mains l'une contre l'autre.
func cheer() -> void:
	_cheer_t = 0.0
	_wave_t = -1.0


# --- Animation -----------------------------------------------------------------

func _animate(delta: float) -> void:
	var breath: float = sin(_time * TAU * 0.18)
	var arm_up: Array[float] = [0.0, 0.0]
	var arm_in: Array[float] = [0.0, 0.0]
	var tilt: float = 0.0
	if _wave_t >= 0.0:
		_wave_t += delta
		var w: float = AnimMath.envelope(_wave_t, 2.4, 0.6, 0.6)
		arm_up[1] = 1.9 * w
		arm_in[1] = 0.1 * sin(_wave_t * 3.0) * w
		if _wave_t >= 2.4:
			_wave_t = -1.0
	if _cheer_t >= 0.0:
		_cheer_t += delta
		var c: float = AnimMath.envelope(_cheer_t, 1.8, 0.25, 0.5)
		tilt = 0.45 * c
		for i in 2:
			arm_up[i] = 1.0 * c
			arm_in[i] = (0.55 + 0.12 * sin(_cheer_t * 11.0 + i * PI)) * c
		if _cheer_t >= 1.8:
			_cheer_t = -1.0
	_torso.scale = Vector3(1.0 + breath * 0.01, 1.0 + breath * 0.015, 1.0 + breath * 0.01)
	_torso.rotation = Vector3(0.22 + 0.02 * breath, 0.0, sin(_time * 0.4) * 0.02)
	# Regard : fixé sur le joueur (il tourne loin la tête), sinon sur l'étang.
	var yaw: float = sin(_time * 0.13) * 0.3
	if watch_target != Vector3.INF:
		var local: Vector3 = _merchant.global_transform.affine_inverse() * watch_target
		yaw = clampf(atan2(-local.x, -local.z), -1.4, 1.4)
	_head_yaw = AnimMath.damp(_head_yaw, yaw, 3.0, delta)
	_head.rotation = Vector3(-0.2 + 0.04 * sin(_time * 0.3), _head_yaw, tilt)
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var idle: float = 0.05 * sin(_time * 0.8 + i)
		_arms[i].rotation = Vector3(0.35 + idle + arm_up[i], 0.0, sx * (0.05 - arm_in[i]))
	# Ce qui pend au crochet se balance doucement ; l'enseigne grince sur ses chaînes.
	for k in _hanging.size():
		var n: Node3D = _hanging[k]
		n.rotation = Vector3(0.06 * sin(_time * 0.9 + k * 1.3), n.rotation.y, 0.05 * sin(_time * 1.1 + k * 2.1))
	_sign.rotation.x = 0.05 * sin(_time * 0.7)
	for lamp: OmniLight3D in _lamps:
		var e: float = float(lamp.get_meta(&"energy", 1.0))
		lamp.light_energy = e * PondDecor.lamp_flicker(_time, PondDecor.lamp_seed(lamp))


# --- Construction ---------------------------------------------------------------

func _box(b: LowPolyMesh, at: Vector3, size: Vector3, color: Color, basis: Basis = Basis.IDENTITY, bevel: float = 0.025) -> void:
	LowPolyShapes.beveled_box(b, Transform3D(basis, at), size, bevel, color, _rng, 0.05)


func _build_stall() -> void:
	var b := LowPolyMesh.new()
	var glow := LowPolyMesh.new()
	var plank: Color = _pal.hamlet_timber.lightened(0.14)
	var dark: Color = _pal.hamlet_timber
	# Plancher surélevé, planches disjointes.
	for k in 7:
		var z: float = -0.55 + k * 0.4
		_box(b, Vector3(0.0, 0.02, z), Vector3(3.4, 0.12, 0.36), plank.darkened(_rng.randf_range(0.0, 0.15)),
			Basis(Vector3.UP, _rng.randf_range(-0.02, 0.02)))
	# Mur du fond et murs de côté à claire-voie (des planches manquent).
	for k in 11:
		var x: float = -1.55 + k * 0.31
		_box(b, Vector3(x, 1.2, 2.0), Vector3(0.29, 2.4 - 0.12 * (k % 3), 0.06), plank.darkened(0.06 * (k % 2)))
	for sx: float in [-1.0, 1.0]:
		for k in 6:
			if (k == 2 and sx > 0.0) or (k == 4 and sx < 0.0):
				continue
			var z: float = 0.35 + k * 0.29
			_box(b, Vector3(sx * 1.62, 1.1 - 0.05 * (k % 2), z), Vector3(0.06, 2.1 - 0.15 * (k % 3), 0.27), plank.darkened(0.08),
				Basis(Vector3.BACK, sx * _rng.randf_range(-0.02, 0.03)))
	# Poteaux de travers et poutre avant.
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(sx * 1.6, -0.2, -0.75), Vector3(sx * 1.55 + 0.04, 2.5, -0.78), 0.08, 0.07, 6, dark, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 1.6, -0.2, 2.05), Vector3(sx * 1.6, 2.25, 2.05), 0.08, 0.07, 6, dark, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 1.6, 2.4, -0.75), Vector3(sx * 1.6, 2.2, 2.05), 0.05, 0.05, 5, dark, _rng)
	LowPolyShapes.limb(b, Vector3(-1.75, 2.42, -0.8), Vector3(1.75, 2.38, -0.8), 0.07, 0.07, 6, dark, _rng)
	# Toit de bardeaux affaissé ; un bardeau a glissé.
	var front := Vector3(0.0, 2.6, -1.05)
	var back := Vector3(0.0, 2.28, 2.3)
	var rows: int = 6
	for r in rows:
		var f: float = (r + 0.5) / rows
		var mid: Vector3 = front.lerp(back, f) + Vector3(0.0, -0.08 * sin(f * PI), 0.0)
		var slope: float = atan2(front.y - back.y, back.z - front.z) + 0.1 * cos(f * PI)
		for c in 6:
			var x: float = -1.6 + c * 0.64 + _rng.randf_range(-0.04, 0.04)
			var slipped: bool = r == 2 and c == 4
			var at: Vector3 = mid + Vector3(x, 0.03 * (c % 2), 0.0) + (Vector3(0.1, -0.1, 0.35) if slipped else Vector3.ZERO)
			_box(b, at, Vector3(0.66, 0.05, (back.z - front.z) / rows + 0.14),
				_pal.hamlet_slate.lerp(dark, _rng.randf_range(0.2, 0.7)), Basis(Vector3.RIGHT, slope) * Basis(Vector3.BACK, 0.15 if slipped else 0.0))
	# Filet troué jeté sur l'avant du toit, flotteurs de liège.
	for k in 9:
		var x: float = -1.7 + k * 0.42
		var drop: float = _rng.randf_range(0.25, 0.7)
		var top := Vector3(x, 2.58, -1.05)
		LowPolyShapes.limb(b, top, top + Vector3(_rng.randf_range(-0.05, 0.05), -drop, -0.03), 0.008, 0.006, 3, _pal.folk_rope)
		if k < 8:
			var next := Vector3(x + 0.42, 2.58, -1.05)
			LowPolyShapes.limb(b, top + Vector3(0.0, -drop * 0.5, -0.02), next + Vector3(0.0, -0.2, -0.02), 0.006, 0.006, 3,
				_pal.folk_rope)
		if k % 3 == 1:
			LowPolyShapes.blob(b, top + Vector3(0.0, -drop - 0.04, -0.03), Vector3(0.05, 0.04, 0.05), 0, _pal.folk_straw.darkened(0.2), _rng)
	# Étal : épais plateau sur deux tonneaux.
	for sx: float in [-1.0, 1.0]:
		_barrel(b, Transform3D(Basis.IDENTITY, Vector3(sx * 0.9, 0.05, 0.0)), 0.85)
	_box(b, Vector3(0.0, 0.98, 0.0), Vector3(2.9, 0.12, 0.8), _pal.hamlet_timber.lightened(0.22), Basis(Vector3.BACK, 0.012))
	_box(b, Vector3(0.0, 0.55, -0.32), Vector3(2.4, 0.75, 0.05), plank.darkened(0.1))
	# Billot taché, grand poisson ouvert et hachoir planté.
	var block := Vector3(-0.55, 1.04, -0.05)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.25, 0.16), Vector2(0.0, 0.16)]), 9,
		PackedColorArray([_pal.hamlet_timber.lightened(0.3)]), Transform3D(Basis.IDENTITY, block), _rng)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.16, 0.161), Vector2(0.0, 0.161)]), 9, PackedColorArray([_pal.folk_paint.darkened(0.3)]),
		Transform3D(Basis.IDENTITY, block), null, 0.0)
	_dead_fish(b, block + Vector3(0.45, 0.06, 0.1), 0.2, 0.75)
	_box(b, block + Vector3(0.05, 0.3, 0.0), Vector3(0.03, 0.16, 0.22), _pal.rock.lightened(0.1), Basis(Vector3.BACK, 0.25))
	LowPolyShapes.limb(b, block + Vector3(0.09, 0.38, 0.0), block + Vector3(0.16, 0.55, 0.0), 0.02, 0.018, 5, dark)
	# Seau de têtes de poissons, caisse de poissons noirs.
	var bucket := Vector3(1.85, 0.0, -0.55)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.18, 0.0), Vector2(0.22, 0.38), Vector2(0.2, 0.39)]), 8,
		PackedColorArray([_pal.rock.darkened(0.2)]), Transform3D(Basis.IDENTITY, bucket), _rng)
	for k in 4:
		LowPolyShapes.blob(b, bucket + Vector3(_rng.randf_range(-0.1, 0.1), 0.36 + 0.03 * k, _rng.randf_range(-0.1, 0.1)),
			Vector3(0.07, 0.05, 0.06), 0, _pal.folk_dead_fish.darkened(0.1 * (k % 2)), _rng, 0.1)
	var crate := Transform3D(Basis(Vector3.UP, 0.25), Vector3(-1.9, 0.18, -0.5))
	LowPolyShapes.beveled_box(b, crate, Vector3(0.75, 0.36, 0.5), 0.03, plank, _rng)
	for k in 5:
		_dead_fish(b, crate * Vector3(-0.25 + k * 0.12, 0.2, _rng.randf_range(-0.1, 0.1)), PI * 0.5 + _rng.randf_range(-0.4, 0.4), 0.3)
	# Étagère du fond : bocaux d'anguilles dans une eau trouble, bougies.
	_box(b, Vector3(0.6, 1.55, 1.85), Vector3(1.6, 0.05, 0.28), dark)
	for k in 4:
		var jar := Vector3(0.05 + k * 0.36, 1.58, 1.85)
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.11, 0.22), Vector2(0.07, 0.27),
			Vector2(0.0, 0.28)]), 7, PackedColorArray([_pal.water_deep.lerp(_pal.grass, 0.35).darkened(0.3)]), Transform3D(Basis.IDENTITY, jar), _rng)
		LowPolyShapes.limb(b, jar + Vector3(-0.04, 0.05, -0.11), jar + Vector3(0.04, 0.2, -0.11), 0.018, 0.012, 4, _pal.folk_face.darkened(0.2))
	# Crochets : poissons pendus, un squelette, une anguille.
	for k in 6:
		var hook := Vector3(-1.35 + k * 0.54, 2.35, -0.8)
		var node := Node3D.new()
		node.position = hook
		node.rotation.y = _rng.randf_range(-0.5, 0.5)
		add_child(node)
		var h := LowPolyMesh.new()
		var cord: float = _rng.randf_range(0.12, 0.35)
		LowPolyShapes.limb(h, Vector3.ZERO, Vector3(0.0, -cord, 0.0), 0.006, 0.006, 3, _pal.folk_rope)
		if k == 2:
			LowPolyShapes.limb(h, Vector3(0.0, -cord, 0.0), Vector3(0.0, -cord - 0.55, 0.0), 0.012, 0.012, 4, _pal.folk_bone)
			for r in 6:
				var y: float = -cord - 0.12 - 0.07 * r
				for s: float in [-1.0, 1.0]:
					LowPolyShapes.limb(h, Vector3(0.0, y, 0.0), Vector3(s * 0.08, y - 0.04, 0.0), 0.005, 0.003, 3, _pal.folk_bone)
			LowPolyShapes.blob(h, Vector3(0.0, -cord - 0.62, 0.0), Vector3(0.04, 0.08, 0.03), 0, _pal.folk_bone, _rng)
		elif k == 4:
			for s in 5:
				LowPolyShapes.limb(h, Vector3(0.03 * sin(s * 1.7), -cord - 0.15 * s, 0.0),
					Vector3(0.03 * sin((s + 1) * 1.7), -cord - 0.15 * (s + 1), 0.0), 0.025, 0.022, 5, _pal.folk_robe.lightened(0.12))
		else:
			var length: float = _rng.randf_range(0.35, 0.6)
			LowPolyShapes.blob(h, Vector3(0.0, -cord - length * 0.5, 0.0), Vector3(0.045, length * 0.5, 0.11), 0,
				_pal.folk_dead_fish.lerp(_pal.rock, _rng.randf() * 0.4), _rng, 0.06)
			h.double_tri(Vector3(0.0, -cord, 0.0), Vector3(0.0, -cord + 0.08, -0.07), Vector3(0.0, -cord + 0.08, 0.07),
				_pal.folk_dead_fish.darkened(0.2), Vector3.RIGHT, 0.003)
			LowPolyShapes.blob(h, Vector3(0.04, -cord - length * 0.85, -0.04), Vector3.ONE * 0.016, 0, _pal.folk_bone)
		LowPolyShapes.make_instance(node, h.commit(LowPolyShapes.MATTE))
		_hanging.append(node)
	# Deux lanternes aux coins de la poutre.
	for sx: float in [-1.0, 1.0]:
		PondDecor.lantern(b, glow, Vector3(sx * 1.45, 2.3, -0.62), _pal)
	# Enseigne pendue à deux chaînes sous la poutre (un peu de travers), et ardoise des prix.
	_sign = Node3D.new()
	_sign.position = Vector3(0.0, 2.36, -0.86)
	_sign.rotation.z = 0.04
	add_child(_sign)
	var s := LowPolyMesh.new()
	for sx: float in [-0.75, 0.75]:
		LowPolyShapes.limb(s, Vector3(sx, 0.0, 0.0), Vector3(sx, -0.22, 0.0), 0.01, 0.01, 4, _pal.rock.darkened(0.35))
	LowPolyShapes.beveled_box(s, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.45, 0.0)), Vector3(2.0, 0.48, 0.06), 0.02, _pal.hamlet_timber.lightened(0.08), _rng)
	LowPolyShapes.make_instance(_sign, s.commit(LowPolyShapes.MATTE))
	var slate := Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, 0.22), Vector3(-1.75, 0.36, -1.2))
	LowPolyShapes.beveled_box(b, slate, Vector3(0.56, 0.78, 0.05), 0.02, dark, _rng)
	LowPolyShapes.beveled_box(b, slate * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, -0.02)), Vector3(0.46, 0.64, 0.03), 0.01, _pal.ui_paper, _rng)
	for k in 3:
		LowPolyShapes.beveled_box(b, slate * Transform3D(Basis.IDENTITY, Vector3(0.05, 0.2 - k * 0.17, -0.037)), Vector3(0.3 - k * 0.05, 0.035, 0.006),
			0.002, _pal.folk_bone.darkened(0.2))
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))
	LowPolyShapes.make_instance(self, glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)
	for at: Vector3 in [Vector3(-1.45, 1.85, -0.9), Vector3(1.45, 1.85, -0.9), Vector3(0.3, 1.9, 1.2)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = _pal.lamp_light
		lamp.light_energy = 0.9
		lamp.omni_range = 3.0
		lamp.omni_attenuation = 1.6
		lamp.light_specular = 0.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 40.0
		lamp.set_meta(&"energy", 0.9)
		add_child(lamp)
		_lamps.append(lamp)
		LightHalo.attach(lamp, 0.42, 0.34)
	# Nom peint à la main sur l'enseigne, couleur d'os.
	var label := Label3D.new()
	label.text = display_name
	label.font = UITheme.font(&"black")
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.font_size = 64
	label.pixel_size = 0.0026
	label.modulate = _pal.folk_bone.darkened(0.1)
	label.outline_size = 0
	label.position = Vector3(0.0, -0.45, -0.035)
	label.rotation.y = PI
	label.double_sided = false
	label.shaded = true
	_sign.add_child(label)


func _barrel(b: LowPolyMesh, t: Transform3D, h: float) -> void:
	var wood: Color = _pal.hamlet_timber.lightened(0.2)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.32, h * 0.5), Vector2(0.27, h), Vector2(0.0, h)]), 9,
		PackedColorArray([wood, wood.lightened(0.06), wood.lightened(0.06), wood.darkened(0.1)]), t, _rng)
	for y: float in [h * 0.16, h * 0.78]:
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.29, y), Vector2(0.335, y + 0.03), Vector2(0.29, y + 0.06)]), 9,
			PackedColorArray([_pal.rock.darkened(0.35)]), t, null, 0.0)


## Poisson mort couché (œil blanc vers le ciel), long de `length`, tourné de `yaw`.
func _dead_fish(b: LowPolyMesh, at: Vector3, yaw: float, length: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	LowPolyShapes.blob(b, at, Vector3(length * 0.5, 0.045 * length * 3.0, 0.055 * length * 3.0), 0, _pal.folk_dead_fish, _rng, 0.08, 0.04, basis)
	var tail: Vector3 = at + basis * Vector3(length * 0.5, 0.0, 0.0)
	b.double_tri(tail, tail + basis * Vector3(0.09, 0.0, 0.06) * length * 3.0, tail + basis * Vector3(0.09, 0.0, -0.06) * length * 3.0,
		_pal.folk_dead_fish.darkened(0.2), Vector3.UP, 0.004)
	LowPolyShapes.blob(b, at + basis * Vector3(-length * 0.36, 0.035 * length * 3.0, 0.0), Vector3.ONE * 0.014 * length * 3.0, 0, _pal.folk_bone)


## Vieux pêcheur voûté : long ciré, chapeau à large bord, visage pâle et creusé, barbe en filasse, mains trop longues.
func _build_merchant() -> void:
	_merchant = Node3D.new()
	_merchant.position = Vector3(-0.15, 0.08, 0.85)
	add_child(_merchant)
	var coat: Color = _pal.folk_robe.lerp(_pal.cloth_dark, 0.3)
	var face: Color = _pal.folk_face
	var beard: Color = _pal.folk_bone.darkened(0.25)
	# Jambes et bas du ciré (cachés par l'étal depuis l'avant).
	var legs := LowPolyMesh.new()
	LowPolyShapes.lathe(legs, PackedVector2Array([Vector2(0.3, 0.05), Vector2(0.26, 0.6), Vector2(0.22, 1.08), Vector2(0.0, 1.1)]), 8,
		PackedColorArray([coat]), Transform3D.IDENTITY, _rng, 0.03)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.beveled_box(legs, Transform3D(Basis.IDENTITY, Vector3(sx * 0.12, 0.05, -0.06)), Vector3(0.14, 0.1, 0.3), 0.03,
			_pal.folk_robe, _rng)
	_add(_merchant, legs)
	# Buste long et maigre, penché en avant.
	_torso = Node3D.new()
	_torso.position = Vector3(0.0, 1.05, 0.0)
	_merchant.add_child(_torso)
	var t := LowPolyMesh.new()
	LowPolyShapes.lathe(t, PackedVector2Array([Vector2(0.21, 0.0), Vector2(0.23, 0.3), Vector2(0.24, 0.58), Vector2(0.12, 0.7),
		Vector2(0.0, 0.72)]), 8, PackedColorArray([coat, coat, coat.darkened(0.08)]), Transform3D.IDENTITY, _rng, 0.03, 0.8)
	# Col relevé, boutons de corne.
	LowPolyShapes.lathe(t, PackedVector2Array([Vector2(0.13, 0.62), Vector2(0.16, 0.78), Vector2(0.12, 0.8)]), 8,
		PackedColorArray([coat.lightened(0.05)]), Transform3D.IDENTITY, _rng)
	for k in 3:
		LowPolyShapes.blob(t, Vector3(0.0, 0.18 + k * 0.15, -0.195), Vector3.ONE * 0.018, 0, _pal.folk_bone.darkened(0.3))
	_add(_torso, t)
	# Tête : visage étroit et pâle, orbites creuses, lueur dans le fond des yeux, barbe, chapeau de pluie.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.76, -0.02)
	_torso.add_child(_head)
	var h := LowPolyMesh.new()
	LowPolyShapes.blob(h, Vector3(0.0, 0.15, 0.0), Vector3(0.11, 0.16, 0.12), 1, face, _rng, 0.04, 0.02)
	LowPolyShapes.blob(h, Vector3(0.0, 0.13, -0.12), Vector3(0.022, 0.05, 0.03), 0, face.darkened(0.08), null, 0.0, 0.0)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(h, Vector3(sx * 0.045, 0.19, -0.095), Vector3(0.032, 0.025, 0.02), 0, _pal.folk_robe, null, 0.0, 0.0)
		LowPolyShapes.blob(h, Vector3(sx * 0.045, 0.19, -0.108), Vector3.ONE * 0.007, 0, _pal.owl_eye.darkened(0.2), null, 0.0, 0.0)
		LowPolyShapes.blob(h, Vector3(sx * 0.085, 0.12, -0.07), Vector3(0.02, 0.035, 0.02), 0, face.darkened(0.15), null, 0.0, 0.0)
	for k in 7:
		var x: float = -0.07 + k * 0.023
		LowPolyShapes.limb(h, Vector3(x, 0.07, -0.09), Vector3(x * 1.2 + _rng.randf_range(-0.01, 0.01), -0.12 - 0.04 * sin(k * 1.3), -0.1),
			0.016, 0.006, 4, beard.darkened(0.08 * (k % 2)), _rng)
	var hat := Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0.0, 0.25, 0.01))
	LowPolyShapes.lathe(h, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, -0.03), Vector2(0.28, 0.0), Vector2(0.13, 0.03),
		Vector2(0.12, 0.13), Vector2(0.0, 0.15)]), 10, PackedColorArray([_pal.folk_sack.darkened(0.3)]), hat, _rng, 0.03, 0.9)
	_add(_head, h)
	# Bras : manche du ciré, poignet osseux, main aux doigts trop longs.
	for sx: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.24, 0.6, 0.0)
		_torso.add_child(arm)
		var a := LowPolyMesh.new()
		LowPolyShapes.limb(a, Vector3.ZERO, Vector3(sx * 0.03, -0.32, 0.0), 0.07, 0.06, 6, coat, _rng)
		LowPolyShapes.limb(a, Vector3(sx * 0.03, -0.3, 0.0), Vector3(sx * 0.03, -0.58, -0.04), 0.06, 0.05, 6, coat.darkened(0.05), _rng)
		LowPolyShapes.limb(a, Vector3(sx * 0.03, -0.57, -0.04), Vector3(sx * 0.03, -0.64, -0.05), 0.028, 0.03, 5, face, _rng)
		for f in 4:
			var root := Vector3(sx * (0.0 + 0.016 * f), -0.65, -0.05)
			LowPolyShapes.limb(a, root, root + Vector3(sx * 0.008 * f, -0.15 + 0.01 * absf(f - 1.5), -0.02), 0.009, 0.006, 3, face.darkened(0.05))
		_add(arm, a)
		_arms.append(arm)


func _add(parent: Node3D, b: LowPolyMesh) -> void:
	LowPolyShapes.make_instance(parent, b.commit(LowPolyShapes.MATTE))
