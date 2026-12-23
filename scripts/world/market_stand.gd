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

func _build_stall() -> void:
	var glow := LowPolyMesh.new()
	DecorModels.place(self, "etal")
	# Crochets : poissons pendus, un squelette, une anguille.
	for k in 6:
		var hook := Vector3(-1.35 + k * 0.54, 2.35, -0.8)
		var node := Node3D.new()
		node.position = hook
		node.rotation.y = _rng.randf_range(-0.5, 0.5)
		add_child(node)
		var model: String = {2: "pendu_squelette", 4: "pendu_anguille"}.get(k, "pendu_poisson")
		var size: float = _rng.randf_range(0.85, 1.25) if model == "pendu_poisson" else 1.0
		DecorModels.place(node, model, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
		_hanging.append(node)
	# Deux lanternes aux coins de la poutre.
	for sx: float in [-1.0, 1.0]:
		PondDecor.lantern(self, glow, Vector3(sx * 1.45, 2.3, -0.62), _pal)
	# Enseigne pendue à deux chaînes sous la poutre, un peu de travers.
	_sign = Node3D.new()
	_sign.position = Vector3(0.0, 2.36, -0.86)
	_sign.rotation.z = 0.04
	add_child(_sign)
	DecorModels.place(_sign, "enseigne")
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
	# Nom peint à la main sur l'enseigne, à la peinture noire.
	var label := Label3D.new()
	label.text = display_name
	label.font = UITheme.font(&"title")
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.font_size = 64
	label.pixel_size = 0.0022
	label.modulate = _pal.folk_robe
	label.outline_size = 0
	label.position = Vector3(0.0, -0.45, -0.045)
	label.rotation.y = PI
	label.double_sided = false
	label.shaded = true
	_sign.add_child(label)


## Vieux pêcheur voûté : long ciré, suroît à large bord, visage pâle et creusé, barbe en filasse, mains trop longues.
func _build_merchant() -> void:
	_merchant = Node3D.new()
	_merchant.position = Vector3(-0.15, 0.08, 0.85)
	add_child(_merchant)
	DecorModels.place(_merchant, "marchand_bas")
	_torso = Node3D.new()
	_torso.position = Vector3(0.0, 1.05, 0.0)
	_merchant.add_child(_torso)
	DecorModels.place(_torso, "marchand_buste")
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.76, -0.02)
	_torso.add_child(_head)
	DecorModels.place(_head, "marchand_tete")
	for sx: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.24, 0.6, 0.0)
		_torso.add_child(arm)
		DecorModels.place(arm, "marchand_bras_g" if sx < 0.0 else "marchand_bras_d")
		_arms.append(arm)


