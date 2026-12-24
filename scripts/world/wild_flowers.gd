class_name WildFlowers
extends RefCounted
## Fleurs des champs modelées par le code : marguerite, bouton d'or, campanule et coquelicot, tiges et feuilles comprises.
## `far` : version allégée, pour les fleurs lointaines. Matière : shaders/fleurs.gdshader (pétales translucides, vent).

const SHADER: Shader = preload("res://shaders/fleurs.gdshader")
const LEAF := SmoothMesh.Matter.LEAF
const HEART := SmoothMesh.Matter.WAX

static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Les quatre fleurs, dans l'ordre des nappes : blanche, jaune, violette, rouge.
static func meshes(pal: Palette, far: bool) -> Array[Mesh]:
	return [_daisy(pal, far), _buttercup(pal, far), _bellflower(pal, far), _poppy(pal, far)]


static func _stem(b: SmoothMesh, foot: Vector3, head: Vector3, color: Color, far: bool, lean: float = 0.03) -> void:
	var mid: Vector3 = foot.lerp(head, 0.55) + Vector3(lean, 0.0, -lean * 0.6)
	b.tube(PackedVector3Array([foot, mid, head]) if far else SmoothMesh.curve(PackedVector3Array([foot, mid, head]), 4),
		PackedFloat32Array([0.0050, 0.0036]), 3 if far else 6, color, LEAF)


## Feuille basse, en lance, qui retombe.
static func _blade(b: SmoothMesh, at: Vector3, angle: float, long: float, wide: float, color: Color) -> void:
	var out := Vector3(cos(angle), 0.0, sin(angle))
	b.leaf(PackedVector3Array([at, at + out * long * 0.35 + Vector3(0.0, long * 0.42, 0.0), at + out * long * 0.75 + Vector3(0.0, long * 0.46, 0.0),
		at + out * long + Vector3(0.0, long * 0.20, 0.0)]), PackedFloat32Array([wide * 0.3, wide, wide * 0.8, 0.001]), out.cross(Vector3.UP), color, LEAF,
			0.35)


## Couronne de pétales autour de `head`, tournée vers `up`. `shape` : longueur, demi-largeur, levée, retombée.
static func _petals(b: SmoothMesh, head: Vector3, up: Vector3, count: int, shape: Vector4, color: Color, turn: float, far: bool) -> void:
	var pose: Basis = LowPolyShapes.basis_from_y(up)
	var wide: float = shape.y
	var rise: float = shape.z
	var droop: float = shape.w
	for k in count:
		var a: float = TAU * k / count + turn + 0.10 * sin(k * 5.1)
		var out: Vector3 = pose * Vector3(cos(a), 0.0, sin(a))
		var n: Vector3 = pose.y
		var l: float = shape.x * (1.0 + 0.10 * sin(k * 3.7 + turn))
		var tone: Color = color.darkened(0.05 + 0.05 * sin(k * 2.3))
		var spine := PackedVector3Array([head, head + out * l * 0.55 + n * l * rise, head + out * l + n * l * (rise - droop)])
		var widths := PackedFloat32Array([wide * 0.35, wide, wide * 0.30])
		if not far:
			spine = PackedVector3Array([head, head + out * l * 0.32 + n * l * rise * 0.75, head + out * l * 0.68 + n * l * rise,
				head + out * l * 0.92 + n * l * (rise - droop * 0.6), head + out * l + n * l * (rise - droop)])
			widths = PackedFloat32Array([wide * 0.30, wide * 0.85, wide, wide * 0.72, wide * 0.22])
		b.leaf(spine, widths, n.cross(out), tone, LEAF, 0.22)


static func _daisy(pal: Palette, far: bool) -> Mesh:
	var b := SmoothMesh.new()
	b.leaf_points = 3
	var green: Color = pal.grass.darkened(0.12)
	for f in 1 if far else 3:
		var foot := Vector3(0.075 * f, 0.0, 0.06 * f - 0.05 * (f % 2))
		var head: Vector3 = foot + Vector3(0.03 - 0.04 * (f % 2), 0.31 - 0.075 * f, 0.02 + 0.03 * f)
		var up := Vector3(0.25 - 0.3 * f, 1.0, 0.18).normalized()
		_stem(b, foot, head, green, far)
		_petals(b, head, up, 8 if far else 15, Vector4(0.062 - 0.006 * f, 0.016 if far else 0.0098, 0.10, 0.20), pal.panel, f, far)
		b.blob(head + up * 0.005, Vector3(0.020, 0.011, 0.020), pal.flower_yellow.lerp(pal.accent, 0.12), HEART, 4 if far else 8, 0.06)
	if not far:
		for k in 5:
			_blade(b, Vector3(0.05, 0.0, 0.02), k * 1.3, 0.085, 0.010, green.darkened(0.08 * (k % 2)))
	return b.commit(material())


static func _buttercup(pal: Palette, far: bool) -> Mesh:
	var b := SmoothMesh.new()
	b.leaf_points = 3
	var green: Color = pal.grass.darkened(0.05)
	for f in 2 if far else 4:
		var a: float = f * 1.9
		var foot := Vector3(0.012 * f, 0.0, 0.0)
		var head: Vector3 = Vector3(cos(a) * 0.055, 0.29 - 0.045 * f, sin(a) * 0.055)
		_stem(b, foot, head, green, far, 0.012)
		_petals(b, head, Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35).normalized(), 5, Vector4(0.036, 0.0175, 0.62, 0.02), pal.flower_yellow, f, far)
		b.blob(head + Vector3(0.0, 0.009, 0.0), Vector3(0.0085, 0.008, 0.0085), pal.flower_yellow.darkened(0.28), HEART, 4 if far else 6)
	if not far:
		for k in 4:
			for s in 3:  # feuilles découpées en trois doigts
				_blade(b, Vector3(0.01, 0.03 * (k % 2), 0.0), k * 1.6 + (s - 1) * 0.42, 0.070 - 0.012 * absi(s - 1), 0.0062, green.darkened(0.12))
	return b.commit(material())


static func _bellflower(pal: Palette, far: bool) -> Mesh:
	var b := SmoothMesh.new()
	b.leaf_points = 3
	var green: Color = pal.grass.darkened(0.18)
	var top := Vector3(0.05, 0.36, 0.02)
	_stem(b, Vector3.ZERO, top, green, far, -0.02)
	for f in 3 if far else 6:
		var u: float = 0.46 + 0.54 * f / (2.0 if far else 5.0)
		var at: Vector3 = Vector3.ZERO.lerp(top, u)
		var a: float = f * 2.4
		var out := Vector3(cos(a), 0.0, sin(a))
		var hang: Vector3 = at + out * 0.030 + Vector3(0.0, 0.004, 0.0)
		b.limb(at, hang, 0.0020, 0.0016, 3 if far else 5, green, LEAF)
		var down: Vector3 = (out * 0.55 + Vector3.DOWN).normalized()
		var size: float = 1.0 - 0.09 * f
		# Clochette : calice étroit, ventre, bord évasé en cinq pointes.
		var pose := Transform3D(LowPolyShapes.basis_from_y(down) * Basis.from_scale(Vector3.ONE * size), hang)
		b.lathe(PackedVector2Array([Vector2(0.001, 0.0), Vector2(0.0105, 0.006), Vector2(0.0135, 0.020), Vector2(0.0150, 0.032)]), 5 if far else 10,
			pal.flower_violet.darkened(0.06 * (f % 2)), LEAF, pose, 1 if far else 2)
		if not far:
			_petals(b, hang + down * 0.031 * size, down, 5, Vector4(0.021 * size, 0.0085 * size, 0.45, -0.05), pal.flower_violet.lightened(0.08), a, false)
	if not far:
		for k in 5:
			_blade(b, Vector3(0.004 * k, 0.012 * k, 0.0), k * 1.9, 0.075 - 0.006 * k, 0.0085, green)
	return b.commit(material())


static func _poppy(pal: Palette, far: bool) -> Mesh:
	var b := SmoothMesh.new()
	b.leaf_points = 3
	var green: Color = pal.grass.darkened(0.2)
	var red: Color = pal.accent.darkened(0.06)
	for f in 1 if far else 2:
		var foot := Vector3(0.06 * f, 0.0, -0.04 * f)
		var head: Vector3 = foot + Vector3(0.02 - 0.05 * f, 0.34 - 0.10 * f, 0.03)
		var up := Vector3(0.30 - 0.7 * f, 1.0, 0.25).normalized()
		_stem(b, foot, head, green, far, 0.018)
		_petals(b, head, up, 2, Vector4(0.060, 0.044, 0.34, 0.06), red.darkened(0.1), 0.3 + f, far)
		_petals(b, head + up * 0.003, up, 2, Vector4(0.056, 0.040, 0.48, 0.02), red, 0.3 + f + PI * 0.5, far)
		b.blob(head + up * 0.012, Vector3(0.0105, 0.012, 0.0105), pal.text.lerp(green, 0.25), HEART, 4 if far else 8)
		if not far:
			for k in 12:  # étamines noires
				var a: float = TAU * k / 12.0
				var out: Vector3 = LowPolyShapes.basis_from_y(up) * Vector3(cos(a), 0.0, sin(a))
				b.limb(head + up * 0.006, head + out * 0.019 + up * 0.017, 0.0007, 0.0018, 4, pal.text, HEART)
	if not far:  # un bouton qui penche, et des feuilles dentelées
		var bud := Vector3(-0.050, 0.205, 0.035)
		b.tube(SmoothMesh.curve(PackedVector3Array([Vector3(0.0, 0.05, 0.0), Vector3(-0.030, 0.19, 0.02), Vector3(-0.046, 0.232, 0.032), bud + Vector3(0.0,
			0.012, 0.0)]), 4),
			PackedFloat32Array([0.0036, 0.0026]), 5, green, LEAF)
		b.blob(bud, Vector3(0.0105, 0.0170, 0.0105), green.lightened(0.05), HEART, 7)
		for k in 6:
			_blade(b, Vector3(0.0, 0.02 * (k % 3), 0.0), k * 1.12, 0.095, 0.0066, green.lightened(0.05 * (k % 2)))
	return b.commit(material())
