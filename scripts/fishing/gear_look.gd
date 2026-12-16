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
	var b := LowPolyMesh.new()
	var steel: Color = pal.rock.lightened(0.25)
	var hook_colors: Array[Color] = [steel, steel.lightened(0.3), pal.water_deep, pal.accent.darkened(0.2), gold(pal)]
	var metal: Color = hook_colors[clampi(hook, 0, TIERS - 1)]
	var k: float = 1.0 + 0.1 * hook
	var top := Vector3(0.0, -0.27, 0.0)
	LowPolyShapes.limb(b, Vector3(0.0, -0.11, 0.0), top, 0.004, 0.004, 4, pal.panel)
	# Courbe en J : la hampe, le coude, la pointe.
	var pts: Array[Vector3] = [Vector3.ZERO, Vector3(0.0, -0.065, 0.0), Vector3(0.012, -0.088, 0.0), Vector3(0.034, -0.092, 0.0),
		Vector3(0.05, -0.076, 0.0), Vector3(0.05, -0.045, 0.0)]
	for i in pts.size() - 1:
		LowPolyShapes.limb(b, top + pts[i] * k, top + pts[i + 1] * k, 0.007 * k, 0.007 * k if i < pts.size() - 2 else 0.002, 5, metal)
	var at: Vector3 = top + Vector3(0.02, -0.088, 0.0) * k
	match clampi(bait, 0, TIERS - 1):
		0:  # boulette de mie
			LowPolyShapes.blob(b, at, Vector3(0.026, 0.023, 0.026), 0, pal.sand.lightened(0.2), null, 0.0, 0.0)
		1:  # ver
			for i in 4:
				LowPolyShapes.blob(b, at + Vector3(0.0, -0.022 * i, 0.012 * sin(i * 1.9)), Vector3(0.013, 0.016, 0.013), 0,
					pal.skin.lerp(pal.accent, 0.35 + 0.1 * (i % 2)), null, 0.0, 0.0)
		2:  # mouche à plumes
			LowPolyShapes.blob(b, top + Vector3(0.0, -0.03, 0.0), Vector3(0.015, 0.034, 0.015), 0, pal.text, null, 0.0, 0.0)
			for s: float in [-1.0, 1.0]:
				b.double_tri(top, top + Vector3(0.012, -0.075, s * 0.045), top + Vector3(-0.012, -0.05, s * 0.055),
					pal.flower_violet.lightened(0.15), Vector3.RIGHT, 0.002)
		_:  # petit poisson d'acier, puis d'or
			var shine: Color = steel.lightened(0.3) if bait == 3 else gold(pal)
			LowPolyShapes.blob(b, at + Vector3(0.0, -0.015, 0.0), Vector3(0.016, 0.046, 0.026), 0, shine, null, 0.0, 0.0)
			b.double_tri(at + Vector3(0.0, -0.05, 0.0), at + Vector3(0.0, -0.09, 0.026), at + Vector3(0.0, -0.09, -0.026),
				pal.accent, Vector3.RIGHT, 0.003)
	return b.commit(LowPolyShapes.MATTE)


## Trèfle piqué dans le ruban du chapeau (Chance) : rien, trois feuilles, quatre, plus grand, doré.
## Centre à l'origine, face tournée vers -X.
static func clover(pal: Palette, t: int) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var leaves: int = 3 if t <= 1 else 4
	var k: float = [1.0, 1.0, 1.05, 1.3, 1.4][clampi(t, 0, TIERS - 1)]
	var tint: Color = gold(pal) if t >= 4 else pal.grass.darkened(0.12)
	for i in leaves:
		var a: float = TAU * i / leaves + (PI * 0.25 if leaves == 4 else 0.0)
		LowPolyShapes.blob(b, Vector3(0.0, cos(a), sin(a)) * 0.019 * k, Vector3(0.006, 0.017, 0.017) * k, 0,
			tint.lightened(0.08 * (i % 2)), null, 0.0, 0.0)
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, -0.045, 0.01) * k, 0.003 * k, 0.003 * k, 4, tint.darkened(0.2))
	return b.commit(LowPolyShapes.MATTE)
