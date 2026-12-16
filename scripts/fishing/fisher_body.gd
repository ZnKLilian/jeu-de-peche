class_name FisherBody
extends RefCounted
## Pièces du corps du pêcheur : profils du buste, gilet à pans mobiles, mains articulées, visage.
## Les profils servent à la fois au maillage et aux volumes de collision : ce qu'on voit est ce qui arrête les bras.

const TORSO_TILT: float = -0.12
const SQUASH: float = 0.82
const SHIRT_PROFILE: PackedVector2Array = [Vector2(0.0, 0.0), Vector2(0.165, 0.02), Vector2(0.176, 0.2),
	Vector2(0.184, 0.42), Vector2(0.15, 0.55), Vector2(0.07, 0.62), Vector2(0.0, 0.63)]
const VEST_PROFILE: PackedVector2Array = [Vector2(0.18, 0.07), Vector2(0.193, 0.22), Vector2(0.2, 0.42),
	Vector2(0.17, 0.54), Vector2(0.115, 0.6)]
## Demi-ouverture du gilet devant, et nombre de facettes sur le tour.
const VEST_GAP: float = 0.36
const VEST_SIDES: int = 12
const FLAP_SIDES: int = 3

## Phalanges : longueurs et rayon.
const PHALANX: Array[float] = [0.03, 0.025, 0.021]
const FINGER_LENGTHS: Array[float] = [0.95, 1.06, 1.0, 0.82]
const FINGER_BENDS: Array[float] = [0.78, 0.9, 0.72]
const FINGER_R: float = 0.0115


static func tilt() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, TORSO_TILT), Vector3.ZERO)


## Rayon extérieur du buste habillé à la hauteur `y` (repère penché du buste).
static func torso_radius(y: float) -> float:
	if y <= VEST_PROFILE[0].y:
		return lerpf(0.165, VEST_PROFILE[0].x, clampf(y / VEST_PROFILE[0].y, 0.0, 1.0))
	for i in VEST_PROFILE.size() - 1:
		if y <= VEST_PROFILE[i + 1].y:
			return lerpf(VEST_PROFILE[i].x, VEST_PROFILE[i + 1].x,
				(y - VEST_PROFILE[i].y) / (VEST_PROFILE[i + 1].y - VEST_PROFILE[i].y))
	return VEST_PROFILE[VEST_PROFILE.size() - 1].x


static func _vest_angle(s: int) -> float:
	return PI * 1.5 + VEST_GAP + (TAU - 2.0 * VEST_GAP) * float(s) / float(VEST_SIDES)


static func _vest_point(i: int, a: float, inset: float = 0.0) -> Vector3:
	var r: float = VEST_PROFILE[i].x - inset
	return tilt() * Vector3(cos(a) * r, VEST_PROFILE[i].y, sin(a) * r * SQUASH)


## Facettes `from`..`to` du gilet, dehors et doublure, dans le repère `inv`.
static func vest_part(b: LowPolyMesh, from: int, to: int, inv: Transform3D, color: Color, rng: RandomNumberGenerator) -> void:
	for i in VEST_PROFILE.size() - 1:
		for s in range(from, to):
			var a0: float = _vest_angle(s)
			var a1: float = _vest_angle(s + 1)
			var am: float = (a0 + a1) * 0.5
			var out: Vector3 = inv.basis * Vector3(cos(am), 0.2, sin(am))
			b.quad(inv * _vest_point(i, a0), inv * _vest_point(i, a1), inv * _vest_point(i + 1, a1),
				inv * _vest_point(i + 1, a0), LowPolyShapes.shade(color, rng, 0.025), out)
			b.quad(inv * _vest_point(i, a0, 0.005), inv * _vest_point(i, a1, 0.005), inv * _vest_point(i + 1, a1, 0.005),
				inv * _vest_point(i + 1, a0, 0.005), color.darkened(0.25), -out)


## Charnière d'un pan (côté sx) : de la couture de côté, en bas, jusqu'à l'encolure.
## Base : Y le long de la charnière. Une rotation autour de Y ouvre ou ferme le pan.
static func flap_hinge(sx: float) -> Transform3D:
	var side: int = FLAP_SIDES if sx > 0.0 else VEST_SIDES - FLAP_SIDES
	var edge: int = 0 if sx > 0.0 else VEST_SIDES
	var low: Vector3 = _vest_point(0, _vest_angle(side))
	var top: Vector3 = _vest_point(VEST_PROFILE.size() - 1, _vest_angle(edge))
	return Transform3D(LowPolyShapes.basis_from_y(top - low), low)


## Couture : fil sombre qui suit la veste à l'angle `a`, du bas jusqu'à l'épaule.
static func vest_seam(b: LowPolyMesh, a: float, color: Color, inv: Transform3D = Transform3D.IDENTITY) -> void:
	for i in VEST_PROFILE.size() - 1:
		LowPolyShapes.limb(b, inv * _vest_point(i, a, -0.003), inv * _vest_point(i + 1, a, -0.003), 0.004, 0.004, 3, color)


## Pan de devant de la veste cirée : poches à rabat, bord renforcé, brandebourgs de bois (pan gauche) et
## boucles de corde (pan droit), une mouche piquée sur la poche de poitrine, une pièce cousue.
static func flap_mesh(sx: float, pal: Palette, rng: RandomNumberGenerator) -> LowPolyMesh:
	var vest: Color = pal.fisher_coat
	var inv: Transform3D = flap_hinge(sx).affine_inverse()
	var b := LowPolyMesh.new()
	if sx > 0.0:
		vest_part(b, 0, FLAP_SIDES, inv, vest, rng)
	else:
		vest_part(b, VEST_SIDES - FLAP_SIDES, VEST_SIDES, inv, vest, rng)
	# Bord renforcé le long de l'ouverture.
	var edge: float = _vest_angle(0 if sx > 0.0 else VEST_SIDES)
	for i in VEST_PROFILE.size() - 1:
		LowPolyShapes.limb(b, inv * _vest_point(i, edge, -0.004), inv * _vest_point(i + 1, edge, -0.004), 0.009, 0.009, 4,
			vest.darkened(0.25))
	vest_seam(b, _vest_angle(2 if sx > 0.0 else VEST_SIDES - 2), vest.darkened(0.35), inv)
	for k in 3:
		var y: float = 0.2 + 0.12 * k
		var r: float = torso_radius(y)
		var at: Vector3 = Vector3(cos(edge) * (r + 0.006), y, sin(edge) * (r + 0.006) * SQUASH)
		if sx < 0.0:
			LowPolyShapes.limb(b, inv * tilt() * (at + Vector3(-0.022, 0.0, 0.0)), inv * tilt() * (at + Vector3(0.012, 0.0, 0.0)),
				0.008, 0.008, 4, pal.fisher_leather.lightened(0.25))
		else:
			LowPolyShapes.limb(b, inv * tilt() * (at + Vector3(0.0, 0.012, 0.0)), inv * tilt() * (at + Vector3(-0.026, 0.0, -0.004)),
				0.004, 0.004, 3, pal.folk_rope)
			LowPolyShapes.limb(b, inv * tilt() * (at + Vector3(-0.026, 0.0, -0.004)), inv * tilt() * (at + Vector3(0.0, -0.012, 0.0)),
				0.004, 0.004, 3, pal.folk_rope)
	for pocket: Vector3 in [Vector3(0.1, 0.37, 0.075), Vector3(0.11, 0.18, 0.085)]:
		var r: float = torso_radius(pocket.y)
		var x: float = sx * pocket.x
		var z: float = -SQUASH * sqrt(maxf(0.0, r * r - x * x)) - 0.006
		var pb := Basis(Vector3.UP, -sx * 0.5)
		LowPolyShapes.beveled_box(b, inv * tilt() * Transform3D(pb, Vector3(x, pocket.y, z)),
			Vector3(pocket.z, 0.085, 0.022), 0.009, vest.lightened(0.06), rng)
		LowPolyShapes.beveled_box(b, inv * tilt() * Transform3D(pb, Vector3(x, pocket.y + 0.038, z - 0.006)),
			Vector3(pocket.z + 0.008, 0.026, 0.018), 0.007, vest.darkened(0.12), rng)
		# Bouton de laiton du rabat.
		LowPolyShapes.blob(b, inv * tilt() * Vector3(x, pocket.y + 0.03, z - 0.016), Vector3.ONE * 0.007, 0, pal.fisher_brass)
	if sx < 0.0:
		# Mouche de pêche piquée sur la poche de poitrine : corps, collerette, plumes.
		var fly: Vector3 = inv * tilt() * Vector3(-0.12, 0.465, -0.145)
		LowPolyShapes.blob(b, fly, Vector3(0.011, 0.02, 0.011), 0, pal.folk_cloth, null, 0.0, 0.0)
		LowPolyShapes.blob(b, fly + inv.basis * Vector3(0.0, 0.016, 0.0), Vector3.ONE * 0.008, 0, pal.owl_feather, null, 0.0, 0.0)
		b.double_tri(fly, fly + inv.basis * Vector3(0.008, 0.05, -0.012), fly + inv.basis * Vector3(0.016, 0.03, -0.02),
			pal.crow_feather.lightened(0.2), inv.basis * Vector3.RIGHT, 0.002)
	else:
		# Pièce de toile plus claire cousue en bas du pan, points de couture apparents.
		var r: float = torso_radius(0.1)
		var x: float = 0.08
		var z: float = -SQUASH * sqrt(maxf(0.0, r * r - x * x)) - 0.004
		var pb := Basis(Vector3.UP, -0.45) * Basis(Vector3.BACK, 0.12)
		LowPolyShapes.beveled_box(b, inv * tilt() * Transform3D(pb, Vector3(x, 0.1, z)), Vector3(0.06, 0.055, 0.008), 0.003,
			vest.lightened(0.18), rng)
		for k in 6:
			var u: float = -0.025 + 0.01 * k
			LowPolyShapes.beveled_box(b, inv * tilt() * Transform3D(pb, Vector3(x + u, 0.128, z - 0.005)), Vector3(0.004, 0.009, 0.003),
				0.001, pal.folk_rope)
	return b


## Main articulée dans une mitaine de cuir : paume, quatre doigts à trois phalanges (la première gantée), pouce à
## deux. Renvoie { fingers, thumb }.
## Repère : poignet à l'origine, doigts vers -Y, pouce côté -Z, paume tournée vers le corps (-sx X).
static func build_hand(wrist: Node3D, sx: float, skin: Color, glove: Color, rng: RandomNumberGenerator) -> Dictionary:
	var palm := LowPolyMesh.new()
	LowPolyShapes.beveled_box(palm, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.043, 0.0)),
		Vector3(0.038, 0.088, 0.082), 0.012, glove, rng, 0.02)
	# Poignet de laine qui dépasse, couture et jointures marquées sur le dos de la main.
	LowPolyShapes.lathe(palm, PackedVector2Array([Vector2(0.036, -0.012), Vector2(0.042, -0.006), Vector2(0.042, 0.012),
		Vector2(0.036, 0.016)]), 7, PackedColorArray([glove.darkened(0.2)]), Transform3D.IDENTITY, rng, 0.03, 1.0)
	LowPolyShapes.beveled_box(palm, Transform3D(Basis.IDENTITY, Vector3(sx * 0.0195, -0.045, 0.0)), Vector3(0.003, 0.07, 0.004), 0.001,
		glove.darkened(0.35))
	for k in 4:
		LowPolyShapes.blob(palm, Vector3(sx * 0.016, -0.082, -0.0295 + 0.0197 * float(k)), Vector3(0.009, 0.008, 0.009), 0,
			glove.darkened(0.08), null, 0.0, 0.0)
	_mesh(wrist, palm)
	var fingers: Array = []
	for k in 4:
		var parent: Node3D = _node(wrist, Vector3(0.0, -0.082, -0.0295 + 0.0197 * float(k)))
		var joints: Array[Node3D] = [parent]
		for j in 3:
			var length: float = PHALANX[j] * FINGER_LENGTHS[k]
			var seg := LowPolyMesh.new()
			LowPolyShapes.limb(seg, Vector3.ZERO, Vector3(0.0, -length, 0.0), FINGER_R - 0.001 * float(j),
				FINGER_R - 0.001 * float(j + 1) + (0.0012 if j == 0 else 0.0), 5,
				(glove if j == 0 else skin).darkened(0.03 * float(k % 2)), rng, 0.01, 0.4)
			if j == 1:  # ongle usé
				LowPolyShapes.blob(seg, Vector3(sx * 0.007, -length * 0.85, 0.0), Vector3(0.004, 0.006, 0.006), 0,
					skin.lightened(0.12), null, 0.0, 0.0)
			_mesh(parent, seg)
			if j < 2:
				parent = _node(parent, Vector3(0.0, -length, 0.0))
				joints.append(parent)
		fingers.append(joints)
	var t0: Node3D = _node(wrist, Vector3(-sx * 0.008, -0.022, -0.034))
	var a := LowPolyMesh.new()
	LowPolyShapes.limb(a, Vector3.ZERO, Vector3(0.0, -0.036, 0.0), 0.0155, 0.014, 5, glove, rng, 0.01, 0.4)
	_mesh(t0, a)
	var t1: Node3D = _node(t0, Vector3(0.0, -0.036, 0.0))
	var b := LowPolyMesh.new()
	LowPolyShapes.limb(b, Vector3.ZERO, Vector3(0.0, -0.027, 0.0), 0.0125, 0.011, 5, skin, rng, 0.01, 0.4)
	_mesh(t1, b)
	return {"fingers": fingers, "thumb": [t0, t1]}


## Ferme les doigts : 0 = main ouverte, 0,3 = relâchée, 1 = serrée sur la canne, 1,6 = poing fermé.
static func curl_hand(hand: Dictionary, sx: float, curl: float, spread: float) -> void:
	var fingers: Array = hand["fingers"]
	for k in fingers.size():
		var joints: Array = fingers[k]
		var c: float = curl + (0.05 * (float(k) - 1.5) if curl < 0.9 else 0.0)
		for j in 3:
			var b := Basis(Vector3.BACK, -sx * maxf(0.0, c) * FINGER_BENDS[j])
			if j == 0:
				b = Basis(Vector3.RIGHT, (float(k) - 1.5) * -0.16 * spread) * b
			(joints[j] as Node3D).basis = b
	var close: float = clampf(curl, 0.0, 1.0)
	var thumb: Array = hand["thumb"]
	(thumb[0] as Node3D).basis = Basis.from_euler(Vector3(lerpf(0.75, 0.2, close), 0.0, -sx * lerpf(0.2, 0.75, close)))
	(thumb[1] as Node3D).basis = Basis(Vector3.BACK, -sx * 0.75 * close)


## Visage mobile : yeux (avec un reflet), sourcils broussailleux, moitiés de moustache tombante, bouche, pommettes
## rougies par le froid.
static func build_face(head: Node3D, hair: Color, skin: Color, dark: Color, light: Color, accent: Color,
		rng: RandomNumberGenerator) -> Dictionary:
	var eyes: Node3D = _node(head, Vector3(0.0, 0.183, -0.14))
	var em := LowPolyMesh.new()
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(em, Vector3(sx * 0.052, -0.003, 0.004), Vector3(0.015, 0.018, 0.011), 0, dark, null, 0.0, 0.0)
		LowPolyShapes.blob(em, Vector3(sx * 0.048, 0.003, -0.004), Vector3(0.0045, 0.0045, 0.003), 0, light, null, 0.0, 0.0)
		# Paupière basse et poche sous l'œil : regard fatigué.
		LowPolyShapes.blob(em, Vector3(sx * 0.052, -0.017, 0.0), Vector3(0.019, 0.006, 0.011), 0, skin.darkened(0.12), null, 0.0, 0.0)
	_mesh(eyes, em)
	var brows: Array[Node3D] = []
	var stache: Array[Node3D] = []
	var cheeks: Array[Node3D] = []
	for sx: float in [-1.0, 1.0]:
		var brow: Node3D = _node(head, Vector3(sx * 0.054, 0.216, -0.143))
		var bm := LowPolyMesh.new()
		for k in 4:
			var u: float = -0.022 + 0.015 * float(k)
			LowPolyShapes.blob(bm, Vector3(sx * u, 0.002 * float(k % 2), 0.0), Vector3(0.013, 0.009, 0.012), 0,
				hair.darkened(0.08 * float(k % 2)), rng, 0.2, 0.03)
		LowPolyShapes.limb(bm, Vector3(sx * 0.03, 0.0, 0.0), Vector3(sx * 0.04, 0.008, -0.004), 0.004, 0.002, 3, hair.lightened(0.1))
		_mesh(brow, bm)
		brows.append(brow)
		var half: Node3D = _node(head, Vector3(sx * 0.004, 0.104, -0.155))
		var mm := LowPolyMesh.new()
		LowPolyShapes.limb(mm, Vector3(sx * 0.006, 0.0, 0.0), Vector3(sx * 0.05, -0.01, 0.012), 0.022, 0.016, 6,
			hair.darkened(0.06), rng, 0.03)
		LowPolyShapes.limb(mm, Vector3(sx * 0.05, -0.01, 0.012), Vector3(sx * 0.066, -0.042, 0.026), 0.016, 0.006, 5,
			hair.darkened(0.12), rng, 0.03)
		_mesh(half, mm)
		stache.append(half)
		var cheek: Node3D = _node(head, Vector3(sx * 0.085, 0.12, -0.113))
		var cm := LowPolyMesh.new()
		LowPolyShapes.blob(cm, Vector3.ZERO, Vector3(0.03, 0.022, 0.02), 0, skin.lerp(accent, 0.18), null, 0.0, 0.0)
		_mesh(cheek, cm)
		cheeks.append(cheek)
	var mouth: Node3D = _node(head, Vector3(0.0, 0.076, -0.16))
	var om := LowPolyMesh.new()
	LowPolyShapes.blob(om, Vector3.ZERO, Vector3(0.028, 0.018, 0.012), 0, accent.darkened(0.6), null, 0.0, 0.0)
	_mesh(mouth, om)
	return {"eyes": eyes, "brows": brows, "stache": stache, "cheeks": cheeks, "mouth": mouth}


static func _node(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


static func _mesh(parent: Node3D, b: LowPolyMesh) -> void:
	LowPolyShapes.make_instance(parent, b.commit(LowPolyShapes.MATTE))
