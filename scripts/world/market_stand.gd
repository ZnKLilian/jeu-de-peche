class_name MarketStand
extends Node3D
## Comptoir de vente : étal en bois sous un auvent rayé, caisses de poissons sur glace, balance,
## et un marchand qui respire, suit le joueur du regard, salue quand on approche et se réjouit d'une vente.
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


## Lampes plus fortes et plus larges à la nuit tombée.
func set_night(night: float) -> void:
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = lerpf(0.9, 1.9, night)
		lamp.omni_range = lerpf(2.8, 5.0, night)


func _process(delta: float) -> void:
	_time += delta
	# Salut automatique quand le joueur arrive près de l'étal.
	if watch_target != Vector3.INF:
		var d: float = Vector2(watch_target.x - approach.x, watch_target.z - approach.z).length()
		if d < 3.5 and not _greeted:
			_greeted = true
			greet()
		elif d > 6.0:
			_greeted = false
	_animate(delta)


## Le marchand lève la main pour saluer.
func greet() -> void:
	if _wave_t < 0.0 and _cheer_t < 0.0:
		_wave_t = 0.0


## Le marchand se réjouit d'une vente : petit saut, bras levés.
func cheer() -> void:
	_cheer_t = 0.0
	_wave_t = -1.0


# --- Animation -----------------------------------------------------------------

func _animate(delta: float) -> void:
	var breath: float = sin(_time * TAU * 0.25)
	var hop: float = 0.0
	var arm_up: Array[float] = [0.0, 0.0]
	var arm_out: Array[float] = [0.0, 0.0]
	if _wave_t >= 0.0:
		_wave_t += delta
		var w: float = AnimMath.envelope(_wave_t, 1.6, 0.25, 0.35)
		arm_up[1] = 2.6 * w
		arm_out[1] = (0.35 + 0.35 * sin(_wave_t * 14.0)) * w
		if _wave_t >= 1.6:
			_wave_t = -1.0
	if _cheer_t >= 0.0:
		_cheer_t += delta
		var c: float = AnimMath.envelope(_cheer_t, 1.1, 0.12, 0.35)
		hop = 0.08 * absf(sin(_cheer_t * 9.0)) * c
		arm_up[0] = 2.7 * c
		arm_up[1] = 2.7 * c
		arm_out[0] = 0.45 * c
		arm_out[1] = 0.45 * c
		if _cheer_t >= 1.1:
			_cheer_t = -1.0
	_merchant.position.y = hop
	_torso.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.02, 1.0 + breath * 0.012)
	_torso.rotation.z = sin(_time * 0.7) * 0.025
	# Regard : vers le joueur (dans la limite du cou), sinon il observe l'étang.
	var yaw: float = sin(_time * 0.23) * 0.35
	if watch_target != Vector3.INF:
		var local: Vector3 = _merchant.global_transform.affine_inverse() * watch_target
		yaw = clampf(atan2(-local.x, -local.z), -1.0, 1.0)
	_head_yaw = AnimMath.damp(_head_yaw, yaw, 5.0, delta)
	_head.rotation = Vector3(0.06 * sin(_time * 0.5) - 0.05 * hop * 10.0, _head_yaw, 0.0)
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var idle: float = 0.08 * sin(_time * 1.1 + i)
		_arms[i].rotation = Vector3(0.25 + idle + arm_up[i], 0.0, sx * (0.12 + arm_out[i]))


# --- Construction ---------------------------------------------------------------

func _build_stall() -> void:
	var b := LowPolyMesh.new()
	var wood: Color = _pal.wood
	var dark: Color = _pal.wood.lightened(0.12)
	var paint: Color = _pal.water_shallow.lerp(_pal.panel, 0.35)
	var glow := LowPolyMesh.new()
	# Plancher de planches, un peu enterré pour suivre le relief.
	for k in 6:
		var z: float = -0.5 + k * 0.42
		LowPolyShapes.beveled_box(b, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.02, 0.02)), Vector3(0.0, 0.0, z)),
			Vector3(3.0, 0.12, 0.38), 0.03, wood.darkened(_rng.randf_range(0.05, 0.15)), _rng)
	# Comptoir : caisson, plateau débordant, panneau peint d'un poisson.
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), Vector3(2.5, 0.9, 0.7), 0.05, paint, _rng)
	for k in 5:
		var x: float = -1.0 + k * 0.5
		LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, Vector3(x, 0.5, -0.36)), Vector3(0.05, 0.86, 0.03), 0.01, _pal.panel, _rng)
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.99, -0.02)), Vector3(2.7, 0.08, 0.86), 0.03, wood.lightened(0.25), _rng)
	_painted_fish(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, -0.37)), 1.6)
	# Poteaux et traverses.
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(sx * 1.3, 0.0, -0.45), Vector3(sx * 1.3, 2.35, -0.45), 0.07, 0.06, 6, dark, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 1.3, 0.0, 1.45), Vector3(sx * 1.3, 2.0, 1.45), 0.07, 0.06, 6, dark, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 1.3, 1.95, -0.45), Vector3(sx * 1.3, 1.75, 1.45), 0.04, 0.04, 5, dark, _rng)
	# Auvent rayé en pente, avec un lambrequin festonné à l'avant.
	var front := Vector3(0.0, 2.38, -0.75)
	var back := Vector3(0.0, 2.02, 1.7)
	var slope: float = atan2(front.y - back.y, back.z - front.z)
	var stripes: int = 7
	var width: float = 3.1
	for k in stripes:
		var x: float = -width * 0.5 + (k + 0.5) * width / stripes
		var col: Color = _pal.accent if k % 2 == 0 else _pal.panel
		var mid: Vector3 = (front + back) * 0.5 + Vector3(x, 0.0, 0.0)
		LowPolyShapes.beveled_box(b, Transform3D(Basis(Vector3.RIGHT, slope), mid),
			Vector3(width / stripes + 0.005, 0.035, front.distance_to(back) + 0.1), 0.01, col, _rng, 0.02)
		var top: Vector3 = front + Vector3(x, -0.02, -0.04)
		var hw: float = width / stripes * 0.5
		b.double_tri(top + Vector3(-hw, 0.0, 0.0), top + Vector3(hw, 0.0, 0.0), top + Vector3(0.0, -0.24, 0.0), col, Vector3.FORWARD, 0.008)
	# Enseigne au-dessus de l'auvent.
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.72, -0.7)), Vector3(1.9, 0.42, 0.07), 0.02, _pal.water_deep, _rng)
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.72, -0.68)), Vector3(2.02, 0.54, 0.06), 0.02, wood.lightened(0.3), _rng)
	for sx: float in [-0.7, 0.7]:
		LowPolyShapes.limb(b, Vector3(sx, 2.36, -0.7), Vector3(sx, 2.55, -0.7), 0.025, 0.025, 5, dark, _rng)
	# Caisses de poissons sur glace, devant à gauche ; tonneau à droite.
	for k in 2:
		var at := Vector3(-1.75 + k * 0.05, 0.22 + k * 0.42, -0.55 + k * 0.1)
		var rot := Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2))
		_crate(b, Transform3D(rot, at))
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.32, 0.35),
		Vector2(0.27, 0.72), Vector2(0.0, 0.72)]), 9, PackedColorArray([dark, wood, wood, dark]),
		Transform3D(Basis.IDENTITY, Vector3(1.75, 0.0, -0.45)), _rng)
	for y: float in [0.12, 0.6]:
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.29, y), Vector2(0.33, y + 0.03), Vector2(0.29, y + 0.06)]), 9,
			PackedColorArray([_pal.rock.darkened(0.2)]), Transform3D(Basis.IDENTITY, Vector3(1.75, 0.0, -0.45)), null, 0.0)
	# Sur le comptoir : balance, pile de pièces, petit carnet.
	var scale_at := Vector3(0.8, 1.03, 0.0)
	LowPolyShapes.limb(b, scale_at, scale_at + Vector3(0.0, 0.32, 0.0), 0.03, 0.025, 6, _pal.rock.darkened(0.25), _rng)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.2, 0.02), Vector2(0.17, 0.06), Vector2(0.0, 0.05)]), 10,
		PackedColorArray([_pal.rock.lightened(0.15)]), Transform3D(Basis.IDENTITY, scale_at + Vector3(0.0, 0.32, 0.0)), null, 0.0)
	var gold: Color = Rarities.color(&"legendaire")
	for k in 6:
		var c := Vector3(-0.75 + _rng.randf_range(-0.06, 0.06), 1.04 + k * 0.022, -0.1 + _rng.randf_range(-0.04, 0.04))
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.06, 0.02), Vector2(0.0, 0.02)]), 8,
			PackedColorArray([gold.darkened(_rng.randf_range(0.0, 0.15))]), Transform3D(Basis.IDENTITY, c), null, 0.0)
	LowPolyShapes.beveled_box(b, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.3, 1.05, 0.05)), Vector3(0.22, 0.03, 0.3), 0.01, _pal.panel, _rng)
	_dress_stall(b, glow)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))
	LowPolyShapes.make_instance(self, glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)
	# Éclairage chaud sous l'auvent : la façade tourne le dos au soleil.
	for at: Vector3 in [Vector3(0.0, 1.75, -1.5), Vector3(0.0, 1.9, 0.1)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = _pal.sun.lerp(_pal.flower_yellow, 0.2)
		lamp.light_energy = 0.9
		lamp.omni_range = 2.8
		lamp.light_specular = 0.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 40.0
		add_child(lamp)
		_lamps.append(lamp)
	# Nom du comptoir peint sur l'enseigne.
	var label := Label3D.new()
	label.text = display_name
	label.font = UITheme.font(&"black")
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.font_size = 64
	label.pixel_size = 0.0027
	label.modulate = _pal.panel
	label.outline_size = 0
	label.position = Vector3(0.0, 2.72, -0.74)
	label.rotation.y = PI
	label.double_sided = false
	label.shaded = true
	add_child(label)


## Lanternes sous l'auvent, guirlande de poissons séchés, ardoise des prix et pots de fleurs.
func _dress_stall(b: LowPolyMesh, glow: LowPolyMesh) -> void:
	for sx: float in [-1.05, 1.05]:
		PondDecor.lantern(b, glow, Vector3(sx, 2.26, -0.55), _pal)
	LowPolyShapes.limb(b, Vector3(-1.3, 1.92, 0.5), Vector3(1.3, 1.92, 0.5), 0.015, 0.015, 4, _pal.sand)
	for k in 5:
		var top := Vector3(-0.95 + k * 0.48, 1.9, 0.5)
		var col: Color = [_pal.accent, _pal.rock.lightened(0.25), _pal.flower_yellow][k % 3]
		LowPolyShapes.blob(b, top - Vector3(0.0, 0.2, 0.0), Vector3(0.06, 0.16, 0.035), 0, col, _rng, 0.05)
		b.double_tri(top - Vector3(0.0, 0.05, 0.0), top + Vector3(-0.07, 0.04, 0.0), top + Vector3(0.07, 0.04, 0.0), col, Vector3.FORWARD, 0.006)
	var slate := Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, 0.22), Vector3(-1.55, 0.36, -1.15))
	LowPolyShapes.beveled_box(b, slate, Vector3(0.56, 0.78, 0.05), 0.02, _pal.wood.lightened(0.2), _rng)
	LowPolyShapes.beveled_box(b, slate * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, -0.02)), Vector3(0.46, 0.64, 0.03), 0.01, _pal.cloth_dark, _rng)
	for k in 3:
		LowPolyShapes.beveled_box(b, slate * Transform3D(Basis.IDENTITY, Vector3(0.05, 0.2 - k * 0.17, -0.037)), Vector3(0.3 - k * 0.05, 0.035, 0.006), 0.002, _pal.panel)
	for sx: float in [-1.0, 1.0]:
		var pot := Vector3(sx * 1.28, 0.06, -0.78)
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.16, 0.24), Vector2(0.0, 0.22)]), 8,
			PackedColorArray([_pal.accent.lerp(_pal.wood, 0.5)]), Transform3D(Basis.IDENTITY, pot), _rng)
		LowPolyShapes.blob(b, pot + Vector3(0.0, 0.34, 0.0), Vector3(0.2, 0.17, 0.2), 1, _pal.grass.darkened(0.08), _rng, 0.12)
		for k in 6:
			var a: float = TAU * k / 6.0
			LowPolyShapes.blob(b, pot + Vector3(cos(a) * 0.15, 0.4 + 0.05 * (k % 2), sin(a) * 0.15), Vector3.ONE * 0.05, 0,
				_pal.flower_yellow if sx > 0.0 else _pal.flower_violet, _rng, 0.1)


func _crate(b: LowPolyMesh, t: Transform3D) -> void:
	var wood: Color = _pal.wood.lightened(0.2)
	LowPolyShapes.beveled_box(b, t * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.02, 0.0)), Vector3(0.75, 0.34, 0.5), 0.03, wood, _rng)
	LowPolyShapes.beveled_box(b, t * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, 0.0)), Vector3(0.66, 0.04, 0.42), 0.01, _pal.foam, _rng, 0.02)
	for k in 4:
		var p: Vector3 = t * Vector3(-0.22 + k * 0.15, 0.2, _rng.randf_range(-0.08, 0.08))
		var rot := Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.4, 0.4)) * Basis(Vector3.BACK, 0.2)
		var col: Color = _pal.rock.lightened(0.25).lerp(_pal.water_shallow, 0.3)
		LowPolyShapes.blob(b, p, Vector3(0.15, 0.04, 0.05), 0, col, _rng, 0.05, 0.04, t.basis * rot)


## Poisson stylisé peint sur une planche (face vers -Z de `t`).
func _painted_fish(b: LowPolyMesh, t: Transform3D, size: float) -> void:
	var right: Vector3 = t.basis.x
	var up: Vector3 = t.basis.y
	var front: Vector3 = t.origin - t.basis.z * 0.005
	var s: float = size * 0.25
	LowPolyShapes.blob(b, front - right * 0.1 * s, Vector3(0.6, 0.26, 0.02) * s, 0, _pal.accent, null, 0.0, 0.0, t.basis)
	var tail: Vector3 = front + right * 0.45 * s
	b.tri(tail, tail + right * 0.4 * s + up * 0.28 * s, tail + right * 0.4 * s - up * 0.28 * s, _pal.accent, -t.basis.z)
	LowPolyShapes.blob(b, front - right * 0.5 * s + up * 0.07 * s - t.basis.z * 0.01, Vector3(0.05, 0.05, 0.01) * s, 0, _pal.text, null, 0.0, 0.0)


func _build_merchant() -> void:
	_merchant = Node3D.new()
	_merchant.position = Vector3(-0.25, 0.0, 0.75)
	_merchant.rotation.y = 0.0
	add_child(_merchant)
	var skin: Color = _pal.skin
	var apron: Color = _pal.panel.darkened(0.04)
	var shirt: Color = _pal.water_deep.lightened(0.1)
	# Jambes et bassin (cachés par le comptoir depuis l'avant, visibles de côté).
	var legs := LowPolyMesh.new()
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(legs, Vector3(sx * 0.1, 0.92, 0.0), Vector3(sx * 0.11, 0.08, 0.02), 0.085, 0.07, 6, _pal.cloth_dark, _rng)
		LowPolyShapes.beveled_box(legs, Transform3D(Basis.IDENTITY, Vector3(sx * 0.11, 0.05, -0.04)), Vector3(0.13, 0.1, 0.26), 0.03,
			_pal.wood.darkened(0.45), _rng)
	_add(_merchant, legs)
	# Buste : chemise, gros ventre, tablier, bretelles.
	_torso = Node3D.new()
	_torso.position = Vector3(0.0, 0.95, 0.0)
	_merchant.add_child(_torso)
	var t := LowPolyMesh.new()
	LowPolyShapes.blob(t, Vector3(0.0, 0.3, 0.0), Vector3(0.27, 0.36, 0.23), 1, shirt, _rng, 0.03, 0.02)
	LowPolyShapes.blob(t, Vector3(0.0, 0.18, -0.08), Vector3(0.25, 0.25, 0.2), 1, shirt.darkened(0.04), _rng, 0.03, 0.02)
	LowPolyShapes.blob(t, Vector3(0.0, 0.2, -0.15), Vector3(0.22, 0.32, 0.14), 1, apron, _rng, 0.02, 0.02)
	LowPolyShapes.beveled_box(t, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.53, -0.2)), Vector3(0.18, 0.12, 0.03), 0.01, apron.darkened(0.06), _rng)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(t, Vector3(sx * 0.09, 0.56, -0.21), Vector3(sx * 0.17, 0.62, 0.0), 0.012, 0.012, 4, apron.darkened(0.1))
	_add(_torso, t)
	# Tête : visage rond, grosse moustache, sourcils, béret.
	_head = Node3D.new()
	_head.position = Vector3(0.0, 0.66, -0.02)
	_torso.add_child(_head)
	var h := LowPolyMesh.new()
	LowPolyShapes.blob(h, Vector3(0.0, 0.16, 0.0), Vector3(0.15, 0.17, 0.15), 1, skin, _rng, 0.02, 0.015)
	LowPolyShapes.blob(h, Vector3(0.0, 0.13, -0.155), Vector3(0.035, 0.04, 0.04), 0, skin.darkened(0.08), null, 0.0, 0.0)
	LowPolyShapes.blob(h, Vector3(0.0, 0.085, -0.15), Vector3(0.1, 0.03, 0.035), 0, _pal.wood.darkened(0.55), _rng, 0.05, 0.0)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(h, Vector3(sx * 0.055, 0.18, -0.135), Vector3(0.016, 0.02, 0.012), 0, _pal.text, null, 0.0, 0.0)
		LowPolyShapes.beveled_box(h, Transform3D(Basis(Vector3.BACK, -sx * 0.18), Vector3(sx * 0.06, 0.225, -0.14)),
			Vector3(0.05, 0.016, 0.02), 0.005, _pal.wood.darkened(0.55), _rng)
		LowPolyShapes.blob(h, Vector3(sx * 0.15, 0.15, 0.0), Vector3(0.025, 0.045, 0.035), 0, skin.darkened(0.05), null, 0.0, 0.0)
		LowPolyShapes.blob(h, Vector3(sx * 0.09, 0.115, -0.115), Vector3(0.03, 0.022, 0.02), 0, skin.lerp(_pal.accent, 0.3), null, 0.0, 0.0)
	LowPolyShapes.lathe(h, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.19, 0.04), Vector2(0.14, 0.09),
		Vector2(0.0, 0.1)]), 10, PackedColorArray([_pal.accent.darkened(0.3)]),
		Transform3D(Basis(Vector3.BACK, 0.15), Vector3(0.02, 0.27, 0.01)), _rng, 0.02)
	_add(_head, h)
	# Bras (pivot à l'épaule) : manche, avant-bras, main.
	for sx: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.27, 0.55, 0.0)
		_torso.add_child(arm)
		var a := LowPolyMesh.new()
		LowPolyShapes.limb(a, Vector3.ZERO, Vector3(sx * 0.02, -0.28, 0.0), 0.075, 0.06, 6, shirt, _rng)
		LowPolyShapes.limb(a, Vector3(sx * 0.02, -0.27, 0.0), Vector3(sx * 0.02, -0.5, -0.03), 0.05, 0.045, 6, skin, _rng)
		LowPolyShapes.blob(a, Vector3(sx * 0.02, -0.55, -0.03), Vector3(0.05, 0.06, 0.04), 0, skin, null, 0.0, 0.0)
		_add(arm, a)
		_arms.append(arm)


func _add(parent: Node3D, b: LowPolyMesh) -> void:
	LowPolyShapes.make_instance(parent, b.commit(LowPolyShapes.MATTE))
