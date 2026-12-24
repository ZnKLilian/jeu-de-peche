class_name FisherBody
extends RefCounted
## Articulations fines du pêcheur (pans de veste, mains, visage) et profil du buste habillé.
## Le profil sert aux collisions des bras ; l'habillage vient du modèle (FisherModel), construit aux mêmes cotes.

const TORSO_TILT: float = -0.12
const SQUASH: float = 0.82
const VEST_PROFILE: PackedVector2Array = [Vector2(0.18, 0.07), Vector2(0.193, 0.22), Vector2(0.2, 0.42),
	Vector2(0.17, 0.54), Vector2(0.115, 0.6)]
## Demi-ouverture du gilet devant, et nombre de facettes sur le tour.
const VEST_GAP: float = 0.36
const VEST_SIDES: int = 12
const FLAP_SIDES: int = 3

## Centre de l'œil, sourcil et moustache côté droit (repère de la tête) ; rotation d'une paupière fermée.
## Mêmes cotes que tools/pecheur/atelier.py.
const EYE := Vector3(0.036, 0.172, -0.0835)
const BROW := Vector3(0.04, 0.2, -0.101)
const STACHE := Vector3(0.003, 0.1065, -0.12)
const JAW := Vector3(0.0, 0.125, -0.005)
const MOUTH := Vector3(0.0, 0.088, -0.104)
const HAT := Vector3(0.0, 0.223, 0.008)
const LID_CLOSE: float = -0.55

## Phalanges : longueurs.
const PHALANX: Array[float] = [0.03, 0.025, 0.021]
const FINGER_LENGTHS: Array[float] = [0.95, 1.06, 1.0, 0.82]
const FINGER_BENDS: Array[float] = [0.78, 0.9, 0.72]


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


## Charnière d'un pan (côté sx) : de la couture de côté, en bas, jusqu'à l'encolure.
## Base : Y le long de la charnière. Une rotation autour de Y ouvre ou ferme le pan.
static func flap_hinge(sx: float) -> Transform3D:
	var side: int = FLAP_SIDES if sx > 0.0 else VEST_SIDES - FLAP_SIDES
	var edge: int = 0 if sx > 0.0 else VEST_SIDES
	var low: Vector3 = _vest_point(0, _vest_angle(side))
	var top: Vector3 = _vest_point(VEST_PROFILE.size() - 1, _vest_angle(edge))
	return Transform3D(LowPolyShapes.basis_from_y(top - low), low)


## Main articulée : quatre doigts à trois phalanges, pouce à deux. Renvoie { fingers, thumb }.
## Repère : poignet à l'origine, doigts vers -Y, pouce côté -Z, paume tournée vers le corps (-sx X).
static func build_hand(wrist: Node3D, sx: float, model: FisherModel) -> Dictionary:
	var side: String = "g" if sx < 0.0 else "d"
	var fingers: Array = []
	for k in 4:
		var parent: Node3D = _node(wrist, Vector3(0.0, -0.082, -0.0295 + 0.0197 * float(k)))
		var joints: Array[Node3D] = [parent]
		for j in 3:
			model.bind(StringName("doigt_%s_%d_%d" % [side, k, j]), parent)
			if j < 2:
				parent = _node(parent, Vector3(0.0, -PHALANX[j] * FINGER_LENGTHS[k], 0.0))
				joints.append(parent)
		fingers.append(joints)
	var t0: Node3D = _node(wrist, Vector3(-sx * 0.008, -0.022, -0.034))
	model.bind(StringName("pouce_%s_0" % side), t0)
	var t1: Node3D = _node(t0, Vector3(0.0, -0.036, 0.0))
	model.bind(StringName("pouce_%s_1" % side), t1)
	return {"fingers": fingers, "thumb": [t0, t1]}


## Ferme les doigts : 0 = main ouverte, 0,3 = relâchée, 1 = serrée sur la canne, 1,6 = poing fermé.
## Une main relâchée n'a jamais les doigts alignés : l'index reste presque droit, l'auriculaire se referme le plus.
## `time` : ils bougent à peine, chacun à son rythme.
static func curl_hand(hand: Dictionary, sx: float, curl: float, spread: float, time: float = 0.0) -> void:
	var fingers: Array = hand["fingers"]
	var loose: float = smoothstep(0.05, 0.3, curl) * (1.0 - smoothstep(0.6, 0.95, curl))
	for k in fingers.size():
		var joints: Array = fingers[k]
		var c: float = curl + loose * (0.13 * (float(k) - 1.3) + 0.035 * sin(time * (0.6 + 0.13 * k) + float(k) * 1.9 + sx))
		for j in 3:
			var b := Basis(Vector3.BACK, -sx * maxf(0.0, c) * FINGER_BENDS[j])
			if j == 0:
				b = Basis(Vector3.RIGHT, (float(k) - 1.5) * -0.16 * spread) * b
			(joints[j] as Node3D).basis = b
	var close: float = clampf(curl, 0.0, 1.0)
	var thumb: Array = hand["thumb"]
	(thumb[0] as Node3D).basis = Basis.from_euler(Vector3(lerpf(0.75, 0.2, close), 0.0, -sx * lerpf(0.2, 0.75, close)))
	(thumb[1] as Node3D).basis = Basis(Vector3.BACK, -sx * 0.75 * close)


## Visage mobile : paupières du haut, sourcils, moitiés de moustache, mâchoire (barbe) et bouche.
static func build_face(head: Node3D, model: FisherModel) -> Dictionary:
	var lids: Array[Node3D] = []
	var eyes: Array[Node3D] = []
	var brows: Array[Node3D] = []
	var stache: Array[Node3D] = []
	for sx: float in [-1.0, 1.0]:
		var side: String = "_g" if sx < 0.0 else "_d"
		for part: Array in [["paupiere", EYE, lids], ["oeil", EYE, eyes], ["sourcil", BROW, brows], ["moustache", STACHE, stache]]:
			var at: Vector3 = part[1]
			var n: Node3D = _node(head, Vector3(sx * at.x, at.y, at.z))
			model.bind(StringName(String(part[0]) + side), n)
			(part[2] as Array[Node3D]).append(n)
	var jaw: Node3D = _node(head, JAW)
	model.bind(&"machoire", jaw)
	var beard: Node3D = _node(jaw, FisherLife.BEARD - JAW)
	model.bind(&"barbe", beard)
	var mouth: Node3D = _node(head, MOUTH)
	model.bind(&"bouche", mouth)
	return {"lids": lids, "eyes": eyes, "beard": beard, "brows": brows, "stache": stache, "jaw": jaw, "mouth": mouth}


static func _node(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n

