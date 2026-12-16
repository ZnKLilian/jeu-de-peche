class_name CritterMeshes
extends RefCounted
## Petits animaux low-poly. Tous regardent vers -Z. Les ailes sont des maillages séparés, articulés par `PondLife`.

static var _eye := Color(0.1, 0.11, 0.14)


static func _cone(b: LowPolyMesh, at: Vector3, dir: Vector3, r: float, length: float, color: Color, sides: int = 5) -> void:
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(0.0, length)]), sides,
		PackedColorArray([color]), Transform3D(LowPolyShapes.basis_from_y(dir), at), null, 0.0)


static func _eyes(b: LowPolyMesh, at: Vector3, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(at.x * s, at.y, at.z), Vector3.ONE * r, 0, _eye, null, 0.0, 0.0)


## Aile plate du côté `side` (-1 gauche, 1 droite), articulée à l'origine, bout plus foncé.
static func wing(side: float, span: float, chord: float, color: Color, tip: Color, thickness: float = 0.004) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var a0 := Vector3(0.0, 0.0, -chord * 0.5)
	var a1 := Vector3(0.0, 0.0, chord * 0.5)
	var m0 := Vector3(side * span * 0.5, 0.0, -chord * 0.62)
	var m1 := Vector3(side * span * 0.55, 0.0, chord * 0.42)
	var end := Vector3(side * span, 0.0, chord * 0.12)
	b.double_tri(a0, m0, m1, color, Vector3.UP, thickness)
	b.double_tri(a0, m1, a1, color, Vector3.UP, thickness)
	b.double_tri(m0, end, m1, tip, Vector3.UP, thickness)
	return b.commit(LowPolyShapes.MATTE)


## Passereau (origine aux pattes), 25 cm de long.
static func songbird(pal: Palette, back: Color, belly: Color) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var paint := func(dir: Vector3) -> Color:
		return belly if (dir.y < 0.1 and dir.z < 0.55) or (dir.z < -0.15 and dir.y < 0.6) else back
	LowPolyShapes.blob(b, Vector3(0.0, 0.13, 0.0), Vector3(0.08, 0.082, 0.125), 1, back, null, 0.0, 0.0, Basis(Vector3.RIGHT, 0.2), paint)
	LowPolyShapes.blob(b, Vector3(0.0, 0.225, -0.085), Vector3(0.062, 0.06, 0.065), 1, back, null, 0.0, 0.0)
	_cone(b, Vector3(0.0, 0.22, -0.14), Vector3.FORWARD, 0.02, 0.05, pal.flower_yellow.darkened(0.1), 4)
	_eyes(b, Vector3(0.048, 0.24, -0.115), 0.013)
	b.double_tri(Vector3(0.0, 0.13, 0.08), Vector3(-0.04, 0.13, 0.25), Vector3(0.04, 0.13, 0.25), back.darkened(0.2), Vector3.UP, 0.006)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(0.03 * s, 0.07, 0.0), Vector3(0.035 * s, 0.0, -0.015), 0.008, 0.008, 4, pal.wood)
	return b.commit(LowPolyShapes.MATTE)


## Canard (origine à la ligne de flottaison). `kind` : 0 cane, 1 colvert, 2 caneton, 3 canard noir au bec d'os.
static func duck(pal: Palette, kind: int) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var brown: Color = pal.wood.lightened(0.15)
	var body: Color = [brown, pal.panel.darkened(0.14), pal.flower_yellow.lightened(0.12), pal.crow_feather.lightened(0.07)][kind]
	var head: Color = [brown.darkened(0.08), pal.water_deep.lerp(pal.grass, 0.45).darkened(0.15), pal.flower_yellow.lightened(0.18),
		pal.crow_feather][kind]
	var chest: Color = [brown.lightened(0.12), pal.wood.darkened(0.12), body, body][kind]
	var paint := func(dir: Vector3) -> Color:
		return chest if dir.z < -0.45 else body
	LowPolyShapes.blob(b, Vector3(0.0, 0.07, 0.0), Vector3(0.17, 0.14, 0.29), 1, body, null, 0.0, 0.0, Basis.IDENTITY, paint)
	LowPolyShapes.limb(b, Vector3(0.0, 0.12, -0.18), Vector3(0.0, 0.31, -0.23), 0.075, 0.055, 7, head)
	LowPolyShapes.blob(b, Vector3(0.0, 0.36, -0.25), Vector3(0.082, 0.08, 0.1), 1, head, null, 0.0, 0.0)
	if kind == 1:
		LowPolyShapes.limb(b, Vector3(0.0, 0.2, -0.2), Vector3(0.0, 0.225, -0.207), 0.077, 0.075, 7, pal.foam, null, 0.0, 0.1)
	LowPolyShapes.beveled_box(b, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.335, -0.375)), Vector3(0.075, 0.032, 0.12), 0.01,
		pal.folk_bone if kind == 3 else pal.accent.lerp(pal.flower_yellow, 0.65))
	if kind == 3:  # plaque frontale blanche, comme un masque
		LowPolyShapes.blob(b, Vector3(0.0, 0.39, -0.33), Vector3(0.03, 0.045, 0.02), 0, pal.folk_bone, null, 0.0, 0.0)
	_eyes(b, Vector3(0.064, 0.385, -0.295), 0.016)
	_cone(b, Vector3(0.0, 0.12, 0.2), Vector3(0.0, 0.45, 1.0), 0.07, 0.16, body.darkened(0.1) if kind != 1 else pal.cloth_dark)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(0.14 * s, 0.11, 0.04), Vector3(0.045, 0.08, 0.19), 0, body.darkened(0.1), null, 0.0, 0.0,
			Basis(Vector3.RIGHT, 0.15))
	return b.commit(LowPolyShapes.MATTE)


## Grenouille (origine au sol), 22 cm.
static func frog(pal: Palette) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var skin: Color = pal.grass.lerp(pal.water_deep, 0.12).darkened(0.1)
	var light: Color = pal.grass.lerp(pal.flower_yellow, 0.6).lightened(0.15)
	var paint := func(dir: Vector3) -> Color:
		return light if dir.y < -0.05 else skin
	LowPolyShapes.blob(b, Vector3(0.0, 0.075, 0.0), Vector3(0.09, 0.062, 0.125), 1, skin, null, 0.0, 0.0, Basis(Vector3.RIGHT, 0.28), paint)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(0.048 * s, 0.145, -0.065), Vector3.ONE * 0.029, 0, light, null, 0.0, 0.0)
		LowPolyShapes.blob(b, Vector3(0.06 * s, 0.15, -0.08), Vector3.ONE * 0.016, 0, _eye, null, 0.0, 0.0)
		LowPolyShapes.blob(b, Vector3(0.095 * s, 0.045, 0.06), Vector3(0.035, 0.042, 0.075), 0, skin.darkened(0.08), null, 0.0, 0.0)
		LowPolyShapes.limb(b, Vector3(0.11 * s, 0.015, 0.1), Vector3(0.13 * s, 0.01, 0.0), 0.016, 0.02, 4, skin.darkened(0.08))
		LowPolyShapes.limb(b, Vector3(0.06 * s, 0.07, -0.06), Vector3(0.08 * s, 0.01, -0.1), 0.018, 0.014, 4, skin)
	return b.commit(LowPolyShapes.MATTE)


## Héron cendré, 1,4 m. `flying` : cou replié et pattes tendues vers l'arrière.
static func heron(pal: Palette, flying: bool) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var grey: Color = pal.ambient.lerp(pal.rock, 0.5).lightened(0.12)
	var white: Color = pal.foam
	var beak: Color = pal.flower_yellow.lerp(pal.accent, 0.3)
	var leg: Color = pal.wood.lerp(pal.rock, 0.4)
	var tilt: float = 0.0 if flying else 0.35
	LowPolyShapes.blob(b, Vector3(0.0, 0.76, 0.04), Vector3(0.13, 0.15, 0.31), 1, grey, null, 0.0, 0.0, Basis(Vector3.RIGHT, tilt))
	var neck: Array[Vector3] = [Vector3(0.0, 0.84, -0.18), Vector3(0.0, 1.0, -0.33), Vector3(0.0, 1.2, -0.24), Vector3(0.0, 1.38, -0.31)]
	if flying:
		neck = [Vector3(0.0, 0.78, -0.2), Vector3(0.0, 0.7, -0.38), Vector3(0.0, 0.83, -0.36), Vector3(0.0, 0.87, -0.5)]
	for k in 3:
		LowPolyShapes.limb(b, neck[k], neck[k + 1], 0.06 - 0.012 * k, 0.048 - 0.01 * k, 6, white)
	var head: Vector3 = neck[3] + Vector3(0.0, 0.02, -0.03)
	LowPolyShapes.blob(b, head, Vector3(0.05, 0.052, 0.09), 1, white, null, 0.0, 0.0)
	_cone(b, head + Vector3(0.0, -0.005, -0.07), Vector3(0.0, -0.08, -1.0), 0.026, 0.25, beak)
	_eyes(b, head + Vector3(0.042, 0.012, -0.04), 0.013)
	b.double_tri(head + Vector3(-0.025, 0.04, -0.03), head + Vector3(0.025, 0.04, -0.03), head + Vector3(0.0, 0.0, 0.24), pal.cloth_dark, Vector3.UP, 0.01)
	for s: float in [-1.0, 1.0]:
		if flying:
			LowPolyShapes.limb(b, Vector3(0.05 * s, 0.73, 0.28), Vector3(0.04 * s, 0.7, 0.85), 0.018, 0.014, 4, leg)
		else:
			LowPolyShapes.limb(b, Vector3(0.06 * s, 0.66, 0.06), Vector3(0.06 * s, 0.33, 0.1), 0.02, 0.016, 4, leg)
			LowPolyShapes.limb(b, Vector3(0.06 * s, 0.33, 0.1), Vector3(0.06 * s, -0.25, 0.03), 0.016, 0.016, 4, leg)
			LowPolyShapes.blob(b, Vector3(0.11 * s, 0.76, 0.1), Vector3(0.045, 0.12, 0.31), 0, grey.darkened(0.14), null, 0.0, 0.0,
				Basis(Vector3.RIGHT, tilt + 0.1))
	_cone(b, Vector3(0.0, 0.72 if flying else 0.65, 0.24), Vector3(0.0, 0.0 if flying else -0.4, 1.0), 0.08, 0.22, pal.cloth_dark)
	return b.commit(LowPolyShapes.MATTE)


## Corbeau (origine aux pattes), 45 cm : plumage noir à reflets, gros bec, œil gris et terne, queue effilochée.
static func crow(pal: Palette) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var black: Color = pal.crow_feather
	var sheen: Color = pal.crow_feather.lerp(pal.water_deep, 0.35)
	var paint := func(dir: Vector3) -> Color:
		return sheen if dir.y > 0.45 else black
	LowPolyShapes.blob(b, Vector3(0.0, 0.2, 0.0), Vector3(0.11, 0.11, 0.2), 1, black, null, 0.0, 0.0, Basis(Vector3.RIGHT, 0.25), paint)
	LowPolyShapes.blob(b, Vector3(0.0, 0.33, -0.15), Vector3(0.075, 0.075, 0.085), 1, black, null, 0.0, 0.0, Basis.IDENTITY, paint)
	_cone(b, Vector3(0.0, 0.32, -0.215), Vector3(0.0, -0.18, -1.0), 0.033, 0.12, pal.folk_robe, 5)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(0.052 * s, 0.35, -0.19), Vector3.ONE * 0.012, 0, pal.folk_bone.darkened(0.35), null, 0.0, 0.0)
		LowPolyShapes.limb(b, Vector3(0.04 * s, 0.12, 0.0), Vector3(0.045 * s, 0.0, -0.02), 0.012, 0.01, 4, pal.folk_robe.lightened(0.1))
	# Queue en éventail, plumes inégales.
	for k in 5:
		var x: float = -0.06 + 0.03 * k
		var tip := Vector3(x * 1.6, 0.14, 0.4 + 0.03 * sin(k * 2.3))
		b.double_tri(Vector3(x * 0.5, 0.2, 0.16), tip, tip + Vector3(0.025, 0.0, -0.05), black.lightened(0.02 * (k % 2)), Vector3.UP, 0.004)
	return b.commit(LowPolyShapes.MATTE)


## Chauve-souris (origine au centre du corps), corps de 8 cm, oreilles pointues.
static func bat_body(pal: Palette) -> ArrayMesh:
	var b := LowPolyMesh.new()
	LowPolyShapes.blob(b, Vector3.ZERO, Vector3(0.035, 0.03, 0.06), 0, pal.bat_wing.lightened(0.08), null, 0.0, 0.0)
	LowPolyShapes.blob(b, Vector3(0.0, 0.01, -0.06), Vector3(0.025, 0.025, 0.025), 0, pal.bat_wing.lightened(0.05), null, 0.0, 0.0)
	for s: float in [-1.0, 1.0]:
		_cone(b, Vector3(0.012 * s, 0.03, -0.065), Vector3(0.3 * s, 1.0, 0.0), 0.009, 0.03, pal.bat_wing, 4)
	return b.commit(LowPolyShapes.MATTE)


## Aile de chauve-souris : membrane festonnée entre les doigts.
static func bat_wing(pal: Palette, side: float) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var root := Vector3(0.0, 0.0, 0.01)
	var pts: Array[Vector3] = [Vector3(0.0, 0.0, -0.035), Vector3(side * 0.13, 0.0, -0.075), Vector3(side * 0.25, 0.0, -0.03),
		Vector3(side * 0.17, 0.0, 0.025), Vector3(side * 0.2, 0.0, 0.085), Vector3(side * 0.1, 0.0, 0.06), Vector3(0.0, 0.0, 0.05)]
	for i in pts.size() - 1:
		b.double_tri(root, pts[i], pts[i + 1], pal.bat_wing.lightened(0.03 * (i % 2)), Vector3.UP, 0.002)
	return b.commit(LowPolyShapes.MATTE)


## Chouette (origine aux pattes), 38 cm, sans la tête.
static func owl_body(pal: Palette) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var back: Color = pal.owl_feather
	var belly: Color = pal.owl_feather.lightened(0.18)
	var paint := func(dir: Vector3) -> Color:
		return belly if dir.z < -0.3 else back
	LowPolyShapes.blob(b, Vector3(0.0, 0.17, 0.0), Vector3(0.11, 0.16, 0.1), 1, back, null, 0.0, 0.0, Basis.IDENTITY, paint)
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(0.1 * s, 0.17, 0.01), Vector3(0.03, 0.12, 0.08), 0, back.darkened(0.12), null, 0.0, 0.0,
			Basis(Vector3.BACK, 0.12 * s))
		for f in 3:
			LowPolyShapes.limb(b, Vector3(0.035 * s, 0.03, -0.02), Vector3((0.02 + 0.02 * f) * s, -0.01, -0.07), 0.008, 0.005, 3,
				pal.folk_robe)
	b.double_tri(Vector3(0.0, 0.08, 0.08), Vector3(-0.06, 0.0, 0.14), Vector3(0.06, 0.0, 0.14), back.darkened(0.1), Vector3.UP, 0.005)
	return b.commit(LowPolyShapes.MATTE)


## Tête de chouette (origine au cou) : disque facial pâle, aigrettes, bec crochu. Les yeux sont à part (ils luisent).
static func owl_head(pal: Palette) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var feather: Color = pal.owl_feather
	LowPolyShapes.blob(b, Vector3(0.0, 0.08, 0.0), Vector3(0.105, 0.095, 0.095), 1, feather, null, 0.0, 0.0)
	LowPolyShapes.blob(b, Vector3(0.0, 0.075, -0.07), Vector3(0.09, 0.08, 0.03), 1, feather.lightened(0.28), null, 0.0, 0.0)
	_cone(b, Vector3(0.0, 0.055, -0.1), Vector3(0.0, -0.6, -1.0), 0.012, 0.03, pal.folk_robe, 4)
	for s: float in [-1.0, 1.0]:
		_cone(b, Vector3(0.05 * s, 0.15, -0.02), Vector3(0.35 * s, 1.0, 0.1), 0.022, 0.08, feather.darkened(0.15), 4)
		LowPolyShapes.blob(b, Vector3(0.04 * s, 0.09, -0.098), Vector3(0.026, 0.026, 0.012), 0, pal.folk_robe, null, 0.0, 0.0)
	return b.commit(LowPolyShapes.MATTE)


## Yeux de chouette (à poser avec un matériau qui luit).
static func owl_eyes(pal: Palette) -> LowPolyMesh:
	var b := LowPolyMesh.new()
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(0.04 * s, 0.09, -0.106), Vector3(0.018, 0.018, 0.008), 0, pal.owl_eye, null, 0.0, 0.0)
	return b


## Grand oiseau blanc vu de loin (origine au centre du corps).
static func gull(pal: Palette) -> ArrayMesh:
	var b := LowPolyMesh.new()
	LowPolyShapes.blob(b, Vector3.ZERO, Vector3(0.12, 0.1, 0.34), 0, pal.foam, null, 0.0, 0.0)
	LowPolyShapes.blob(b, Vector3(0.0, 0.05, -0.34), Vector3(0.08, 0.08, 0.1), 0, pal.foam, null, 0.0, 0.0)
	_cone(b, Vector3(0.0, 0.04, -0.42), Vector3.FORWARD, 0.03, 0.12, pal.flower_yellow, 4)
	b.double_tri(Vector3(0.0, 0.0, 0.2), Vector3(-0.12, 0.0, 0.52), Vector3(0.12, 0.0, 0.52), pal.foam.darkened(0.08), Vector3.UP, 0.01)
	return b.commit(LowPolyShapes.MATTE)


static func butterfly_body(pal: Palette) -> ArrayMesh:
	var b := LowPolyMesh.new()
	LowPolyShapes.limb(b, Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 0.06), 0.011, 0.007, 4, pal.text)
	return b.commit(LowPolyShapes.MATTE)


static func butterfly_wing(pal: Palette, side: float, color: Color) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var rim: Color = color.lerp(pal.text, 0.55)
	var p := func(x: float, z: float) -> Vector3:
		return Vector3(x * side, 0.0, z)
	b.double_tri(p.call(0.0, -0.03), p.call(0.1, -0.095), p.call(0.1, -0.005), color, Vector3.UP, 0.002)
	b.double_tri(p.call(0.0, -0.03), p.call(0.1, -0.005), p.call(0.0, 0.015), color, Vector3.UP, 0.002)
	b.double_tri(p.call(0.1, -0.095), p.call(0.135, -0.075), p.call(0.1, -0.005), rim, Vector3.UP, 0.002)
	b.double_tri(p.call(0.0, 0.0), p.call(0.09, 0.015), p.call(0.065, 0.085), color.lightened(0.12), Vector3.UP, 0.002)
	b.double_tri(p.call(0.0, 0.0), p.call(0.065, 0.085), p.call(0.0, 0.035), color.lightened(0.12), Vector3.UP, 0.002)
	return b.commit(LowPolyShapes.MATTE)


static func dragonfly_body(pal: Palette, color: Color) -> ArrayMesh:
	var b := LowPolyMesh.new()
	LowPolyShapes.limb(b, Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 0.03), 0.022, 0.018, 5, color)
	LowPolyShapes.limb(b, Vector3(0.0, 0.0, 0.03), Vector3(0.0, -0.01, 0.22), 0.011, 0.008, 4, color.darkened(0.1))
	for s: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(0.016 * s, 0.006, -0.075), Vector3.ONE * 0.021, 0, pal.text, null, 0.0, 0.0)
	return b.commit(LowPolyShapes.MATTE)


static func dragonfly_wing(pal: Palette, side: float) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var col: Color = pal.foam.lerp(pal.sky, 0.3)
	for z: float in [-0.028, 0.02]:
		var root := Vector3(0.0, 0.0, z)
		var lead := Vector3(side * 0.17, 0.0, z * 1.7 - 0.012)
		var trail := Vector3(side * 0.15, 0.0, z * 1.7 + 0.024)
		b.double_tri(root, lead, trail, col, Vector3.UP, 0.0015)
	return b.commit(LowPolyShapes.MATTE)
