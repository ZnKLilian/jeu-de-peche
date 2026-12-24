class_name GearLook
extends RefCounted
## Apparence du matériel selon les améliorations : cinq allures par amélioration, une par palier (niveaux 2, 4, 6, 8).
## Purement visuel. Les couleurs viennent de la palette. Les niveaux repartent de zéro à chaque run :
## les paliers sont donc à l'échelle d'une run (quelques achats chez le marchand).

const TIERS: int = 5
const LOOK_LEVELS: Array[int] = [2, 4, 6, 8]


## Allure (0 à 4) pour un niveau d'amélioration.
static func tier(level: int) -> int:
	var n: int = 0
	for m: int in LOOK_LEVELS:
		if level >= m:
			n += 1
	return mini(n, TIERS - 1)


## Allures de toutes les améliorations de la partie en cours : { id : 0 à 4 }.
static func current() -> Dictionary:
	var out: Dictionary = {}
	for u: UpgradeData in EconomyManager.upgrades:
		out[u.id] = tier(EconomyManager.level(u.id))
	return out


static func gold(pal: Palette) -> Color:
	return pal.flower_yellow.darkened(0.08)


## Canne : brins, ligatures, métal des anneaux.
static func rod(pal: Palette, t: int) -> Dictionary:
	var steel: Color = pal.rock.lightened(0.25)
	var looks: Array[Array] = [
		[pal.grass.darkened(0.55), pal.accent.darkened(0.25), steel],
		[pal.wood.darkened(0.15), pal.accent, steel],
		[pal.water_deep, pal.panel, steel],
		[pal.accent.darkened(0.35), pal.flower_yellow, gold(pal)],
		[pal.text.darkened(0.2), pal.flower_violet, gold(pal)],
	]
	var l: Array = looks[clampi(t, 0, TIERS - 1)]
	return {"blank": l[0], "wrap": l[1], "metal": l[2]}


## Moulinet : corps, métal, poignée de manivelle.
static func reel(pal: Palette, t: int) -> Dictionary:
	var steel: Color = pal.rock.lightened(0.25)
	var looks: Array[Array] = [
		[pal.text, steel, pal.cloth_dark],
		[pal.water_deep, steel, pal.wood],
		[pal.accent.darkened(0.2), steel.lightened(0.2), pal.panel],
		[pal.panel, gold(pal), pal.accent],
		[gold(pal), pal.text, pal.flower_violet],
	]
	var l: Array = looks[clampi(t, 0, TIERS - 1)]
	return {"body": l[0], "metal": l[1], "knob": l[2]}


## Fil, sur l'eau comme sur la bobine. Jamais rouge : c'est la couleur d'une ligne près de casser.
static func line(pal: Palette, t: int) -> Color:
	var looks: Array[Color] = [pal.panel, pal.flower_yellow.lightened(0.25), pal.grass.lightened(0.35),
		pal.water_shallow.lightened(0.3), pal.flower_violet.lightened(0.25)]
	return looks[clampi(t, 0, TIERS - 1)]


## Hameçon et appât, pendus sous le bouchon (origine : centre du bouchon).
static func tackle(pal: Palette, hook: int, bait: int) -> ArrayMesh:
	var b := SmoothMesh.new()
	var steel: Color = pal.rock.lightened(0.25)
	var hook_colors: Array[Color] = [steel.darkened(0.15), steel.lightened(0.3), pal.water_deep.lightened(0.1), pal.accent.darkened(0.2), gold(pal)]
	var metal: Color = hook_colors[clampi(hook, 0, TIERS - 1)]
	var k: float = 1.0 + 0.1 * hook
	var top := Vector3(0.0, -0.27, 0.0)
	b.tube(SmoothMesh.curve(PackedVector3Array([Vector3(0.0, -0.165, 0.0), Vector3(0.004, -0.22, 0.003), top + Vector3(0.0, 0.006, 0.0)]), 3),
		PackedFloat32Array([0.0016]), 5, pal.panel, SmoothMesh.Matter.THREAD)
	for i in 5:  # nœud
		b.blob(top + Vector3(0.0, 0.004 - 0.0045 * i, 0.0), Vector3(0.0062, 0.0026, 0.0062) * k, pal.panel, SmoothMesh.Matter.THREAD, 5)
	# Courbe en J : la hampe, le coude, la pointe et son ardillon.
	var bend: PackedVector3Array = SmoothMesh.curve(PackedVector3Array([top, top + Vector3(0.0, -0.036, 0.0) * k, top + Vector3(0.0, -0.066, 0.0) * k,
		top + Vector3(0.010, -0.089, 0.0) * k, top + Vector3(0.029, -0.096, 0.0) * k, top + Vector3(0.047, -0.082, 0.0) * k,
		top + Vector3(0.050, -0.044, 0.0) * k]), 4)
	b.tube(bend, PackedFloat32Array([0.0052, 0.0058, 0.0060, 0.0056, 0.0050, 0.0036, 0.0006]), 9, metal, SmoothMesh.Matter.METAL)
	b.limb(top + Vector3(0.0495, -0.055, 0.0) * k, top + Vector3(0.036, -0.066, 0.0) * k, 0.0026 * k, 0.0005, 6, metal, SmoothMesh.Matter.METAL)
	var at: Vector3 = top + Vector3(0.02, -0.088, 0.0) * k
	match clampi(bait, 0, TIERS - 1):
		0:  # boulette de mie
			b.blob(at, Vector3(0.027, 0.024, 0.027), pal.sand.lightened(0.2), SmoothMesh.Matter.FLESH, 12, 0.10)
		1:  # ver de terre, enfilé et pendant
			var worm: Color = pal.skin.lerp(pal.accent, 0.42).darkened(0.12)
			var body: PackedVector3Array = SmoothMesh.curve(PackedVector3Array([at + Vector3(-0.022, 0.030, 0.004), at + Vector3(-0.006, 0.006, -0.012),
				at + Vector3(0.016, -0.008, 0.010), at + Vector3(0.004, -0.036, -0.008), at + Vector3(-0.012, -0.060, 0.008), at + Vector3(0.006, -0.088,
					0.002)]), 7)
			var girth := PackedFloat32Array()
			for i in body.size():  # anneaux
				var u: float = float(i) / (body.size() - 1)
				girth.append(0.0088 * (0.35 + 0.65 * sin(PI * clampf(u * 0.9 + 0.08, 0.0, 1.0))) * (1.0 + 0.09 * (i % 2)))
			b.tube(body, girth, 10, worm, SmoothMesh.Matter.FLESH)
			b.blob(body[12], Vector3(0.0105, 0.0085, 0.0105), worm.lightened(0.15), SmoothMesh.Matter.FLESH, 7)
		2:  # mouche : corps de fil, collerette de plumes, ailes et queue
			b.limb(top + Vector3(0.0, -0.012, 0.0), top + Vector3(0.0, -0.060, 0.0), 0.0100, 0.0070, 10, pal.text, SmoothMesh.Matter.THREAD)
			b.blob(top + Vector3(0.0, -0.008, 0.0), Vector3(0.010, 0.009, 0.010), pal.fisher_brass, SmoothMesh.Matter.METAL, 8)
			for i in 14:
				var a: float = TAU * i / 14.0
				var out := Vector3(cos(a), 0.0, sin(a))
				var root: Vector3 = top + Vector3(0.0, -0.016, 0.0) + out * 0.007
				b.leaf(PackedVector3Array([root, root + out * 0.018 + Vector3(0.0, -0.008, 0.0), root + out * 0.030 + Vector3(0.0, -0.026, 0.0)]),
					PackedFloat32Array([0.0016, 0.0034, 0.0004]), out.cross(Vector3.UP), pal.text.lerp(pal.wood, 0.5 * (i % 2)), SmoothMesh.Matter.LEAF)
			for s: float in [-1.0, 1.0]:
				b.leaf(PackedVector3Array([top + Vector3(0.0, -0.014, 0.004 * s), top + Vector3(-0.012, -0.040, 0.026 * s), top + Vector3(-0.016, -0.074,
					0.044 * s),
					top + Vector3(-0.014, -0.092, 0.050 * s)]), PackedFloat32Array([0.003, 0.012, 0.011, 0.002]), Vector3.RIGHT,
					pal.flower_violet.lightened(0.15), SmoothMesh.Matter.LEAF, 0.3)
		_:  # petit poisson d'acier, puis d'or
			var shine: Color = steel.lightened(0.3) if bait == 3 else gold(pal)
			var turn := Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3(0.62, 1.0, 1.0)), at + Vector3(0.0, 0.030, 0.0))
			b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.013, 0.008), Vector2(0.024, 0.030), Vector2(0.021, 0.058), Vector2(0.009, 0.084),
				Vector2(0.0045, 0.092)]), 16, shine, SmoothMesh.Matter.SCALES, turn, 4)
			for s: float in [-1.0, 1.0]:
				b.blob(at + Vector3(0.0125 * s, 0.014, 0.006), Vector3(0.0034, 0.0052, 0.0052), pal.text, SmoothMesh.Matter.PAINT, 6)
				b.leaf(PackedVector3Array([at + Vector3(0.0, -0.058, 0.0), at + Vector3(0.0, -0.078, 0.012 * s), at + Vector3(0.0, -0.100, 0.030 * s)]),
					PackedFloat32Array([0.004, 0.010, 0.003]), Vector3(0.0, 0.5, s), pal.accent, SmoothMesh.Matter.LEAF)
			b.leaf(PackedVector3Array([at + Vector3(0.0, 0.006, -0.020), at + Vector3(0.0, -0.014, -0.032), at + Vector3(0.0, -0.034, -0.026)]),
				PackedFloat32Array([0.002, 0.009, 0.002]), Vector3(0.0, 0.3, -1.0), pal.accent, SmoothMesh.Matter.LEAF)
	return b.commit()


## Trèfle piqué dans le ruban du chapeau (Chance) : rien, trois feuilles, quatre, plus grand, doré.
## Centre à l'origine, face tournée vers -X.
static func clover(pal: Palette, t: int) -> ArrayMesh:
	var b := SmoothMesh.new()
	var leaves: int = 3 if t <= 1 else 4
	var k: float = [1.0, 1.0, 1.05, 1.3, 1.4][clampi(t, 0, TIERS - 1)]
	var tint: Color = gold(pal) if t >= 4 else pal.grass.darkened(0.12)
	var matter: SmoothMesh.Matter = SmoothMesh.Matter.METAL if t >= 4 else SmoothMesh.Matter.LEAF
	for i in leaves:
		var a: float = TAU * i / leaves + (PI * 0.25 if leaves == 4 else 0.0)
		for lobe: float in [-1.0, 1.0]:  # chaque foliole est un cœur : deux lobes
			var d := Vector3(0.0, cos(a + 0.30 * lobe), sin(a + 0.30 * lobe))
			b.leaf(PackedVector3Array([Vector3.ZERO, d * 0.014 * k + Vector3(-0.002, 0.0, 0.0), d * 0.027 * k + Vector3(-0.003, 0.0, 0.0),
				d * 0.034 * k + Vector3(-0.001, 0.0, 0.0)]), PackedFloat32Array([0.001, 0.0085 * k, 0.0095 * k, 0.002]), d.cross(Vector3.RIGHT),
				tint.lightened(0.06 * (i % 2)), matter, 0.25)
	b.tube(SmoothMesh.curve(PackedVector3Array([Vector3.ZERO, Vector3(0.001, -0.022, 0.003) * k, Vector3(0.0, -0.046, 0.012) * k]), 4),
		PackedFloat32Array([0.0022 * k, 0.0026 * k]), 7, tint.darkened(0.2), matter)
	return b.commit()
