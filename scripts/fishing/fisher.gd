class_name Fisher
extends Node3D
## Pêcheur articulé (environ 4 000 triangles) : assis au bord du ponton, debout, en marche.
## Origine : sous les pieds quand il est debout, au bord des planches quand il est assis. Regarde vers -Z.

const SEAT_PELVIS_Y: float = 0.14
const STAND_PELVIS_Y: float = 0.975
## Genoux légèrement fléchis au repos : jamais de jambe raide.
const STAND_SOFT: float = 0.02
const THIGH: float = 0.43
const SHIN: float = 0.43
const UPPER_ARM: float = 0.29
const FOREARM: float = 0.29
## Hauteur de la cheville au-dessus de la semelle, et appuis de la pointe et du talon (repère du pied).
const ANKLE_H: float = 0.095
const TOE_Z: float = -0.2
const HEEL_Z: float = 0.07
## Vitesses de référence (m/s) : marche et course du joueur.
const WALK_REF: float = 2.3
const RUN_REF: float = 6.2
## Longueur d'un cycle de deux pas (unités locales) en marche et en course.
const C_WALK: float = 1.45
const C_RUN: float = 2.8
## Où la main droite tient la canne (repère de la canne).
const ROD_HOLD := Vector3(0.0, -0.05, 0.035)
const INSPECT_DURATION: float = 4.9
## Gestes d'attente : montre, barbe, chapeau, visière, étirement, pied qui tape.
const FIDGET_LENGTHS: Array[float] = [2.8, 2.6, 2.2, 3.8, 3.4, 3.0]
const WATCH_TWIST: float = 0.0

@export var figure_scale: float = 0.9
@export var rod_angle_deg: float = 55.0
@export var rod_length: float = 3.2

## 0 = assis au bord du ponton, 1 = debout.
var pose: float = 0.0
## 0 = canne en main, 1 = canne repliée dans le dos.
var rod_stow: float = 0.0
## Gestes d'attente autorisés (balade) ; la locomotion, elle, se déduit seule du déplacement.
var fidgets_enabled: bool = false
## Hauteur du sol en (x, z) monde : les pieds suivent le relief.
var ground_sampler: Callable
## Rebond vertical du bassin (mètres), pour la caméra à la 1re personne.
var body_bob: float = 0.0
## Inclinaison ajoutée à la canne en main (radians) : négatif = relevée vers l'arrière, positif = vers l'eau.
var rod_swing: float = 0.0
## Flexion de la canne (0 = droite, 1 = pliée au maximum) pendant le combat.
var rod_bend: float = 0.0
var rod_tip: Marker3D
var triangle_count: int = 0

var _pelvis: Node3D
var _upper: Node3D
var _head: Node3D
var _rod: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _rod_hand: Transform3D
var _rod_back: Transform3D
var _sections: Array[Node3D] = []
var _section_out: Array[float] = []
var _ankles: Array[Node3D] = []
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()

# Mouvement mesuré (repère local, unités locales).
var _prev_pos: Vector3 = Vector3.ZERO
var _prev_yaw: float = 0.0
var _has_prev: bool = false
var _vel: Vector3 = Vector3.ZERO
var _accel: float = 0.0
var _yaw_rate: float = 0.0
var _move_dir: Vector2 = Vector2(0.0, -1.0)

# Allure.
var _phase: float = 0.0
var _gait: float = 0.0
var _stride: float = 0.0
var _lift_amp: float = 0.0
var _bank: float = 0.0
var _exertion: float = 0.0
var _breath_phase: float = 0.0
var _pelvis_spring: Vector2 = Vector2(STAND_PELVIS_Y - STAND_SOFT, 0.0)
var _lean: Vector2 = Vector2.ZERO
var _arm_springs: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
var _rod_bounce: Vector2 = Vector2.ZERO
var _rod_sway: Vector2 = Vector2.ZERO
var _head_rot: Vector3 = Vector3.ZERO
# Vie du visage et mouvements secondaires.
var _eyes: Node3D
var _hat: Node3D
var _blink_in: float = 2.0
var _blink_t: float = -1.0
var _blink_double: bool = false
var _hat_sp: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _torso_sp: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _slope: float = 0.0

# Couches ajoutées par les gestes et l'inspection (remises à zéro à chaque image).
var _o_head: Vector3 = Vector3.ZERO
var _o_upper: Vector3 = Vector3.ZERO
var _o_pelvis: Vector3 = Vector3.ZERO
var _o_hand: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _o_pole: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _o_hand_w: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _o_twist: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _o_foot_pitch: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])

# Gestes d'attente.
var _still: float = 0.0
var _next_fidget: float = 4.5
var _fidget: int = -1
var _last_fidget: int = -1
var _fidget_t: float = 0.0
var _fidget_w: float = 0.0

# Inspection de la canne.
var _inspect_t: float = -1.0
var _inspect_w: float = 0.0
var _inspect_cancel: bool = false
var _ins_rod_xf: Transform3D = Transform3D.IDENTITY
var _ins_ext: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var _ins_wobble: float = 0.0
var _ins_push_w: float = 0.0

# Volumes de collision du corps (repère du buste), recalculés à chaque image :
# [0, centre, demi-axes, base] pour un ellipsoïde, [1, a, b, rayon] pour une capsule.
var _proxies: Array = []
var _arm_fix: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])


func _ready() -> void:
	scale = Vector3.ONE * figure_scale
	_rng.randomize()
	var pal: Palette = Palette.get_default()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var pants: Color = pal.cloth_dark
	var shirt: Color = pal.accent
	var boots: Color = pal.wood.darkened(0.45)
	var vest: Color = pal.grass.darkened(0.3).lerp(pal.sand, 0.45)
	var hair: Color = pal.panel.darkened(0.06).lerp(pal.sand, 0.15)
	var leather: Color = pal.wood.darkened(0.35)

	_pelvis = _node(self, Vector3(0.0, SEAT_PELVIS_Y, 0.02))
	var hips_mesh := LowPolyMesh.new()
	LowPolyShapes.blob(hips_mesh, Vector3.ZERO, Vector3(0.19, 0.125, 0.16), 1, pants, rng, 0.0, 0.02)
	_add_mesh(_pelvis, hips_mesh)

	# Jambes : hanche → genou → botte, chaque segment orienté vers -Y.
	for sx: float in [-1.0, 1.0]:
		var hip: Node3D = _node(_pelvis, Vector3(sx * 0.1, -0.02, 0.0))
		var thigh := LowPolyMesh.new()
		LowPolyShapes.limb(thigh, Vector3.ZERO, Vector3(0.0, -THIGH, 0.0), 0.09, 0.075, 7, pants, rng)
		_add_mesh(hip, thigh)
		var knee: Node3D = _node(hip, Vector3(0.0, -THIGH, 0.0))
		var shin := LowPolyMesh.new()
		LowPolyShapes.limb(shin, Vector3.ZERO, Vector3(0.0, -0.33, 0.0), 0.075, 0.066, 7, pants, rng)
		# Revers de pantalon retroussé.
		LowPolyShapes.lathe(shin, PackedVector2Array([Vector2(0.06, -0.34), Vector2(0.079, -0.335),
			Vector2(0.08, -0.29), Vector2(0.06, -0.285)]), 7, PackedColorArray([pants.lightened(0.12)]),
			Transform3D.IDENTITY, rng, 0.02)
		# Botte : tige, pied, bout arrondi, semelle.
		LowPolyShapes.limb(shin, Vector3(0.0, -0.3, 0.0), Vector3(0.0, -0.45, -0.01), 0.07, 0.068, 7, boots, rng)
		_add_mesh(knee, shin)
		# Pied articulé à la cheville : il se pose à plat, roule du talon à la pointe.
		var ankle: Node3D = _node(knee, Vector3(0.0, -SHIN, 0.0))
		var foot := LowPolyMesh.new()
		LowPolyShapes.beveled_box(foot, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.035, -0.07)),
			Vector3(0.13, 0.09, 0.2), 0.035, boots, rng)
		LowPolyShapes.blob(foot, Vector3(0.0, -0.04, -0.165), Vector3(0.064, 0.045, 0.055), 0, boots, rng, 0.03, 0.02)
		LowPolyShapes.beveled_box(foot, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.08, -0.065)),
			Vector3(0.142, 0.03, 0.275), 0.012, boots.darkened(0.45), rng)
		LowPolyShapes.beveled_box(foot, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -0.135)),
			Vector3(0.1, 0.012, 0.05), 0.004, pal.sand.darkened(0.3), rng)  # lacets
		_add_mesh(ankle, foot)
		_hips.append(hip)
		_knees.append(knee)
		_ankles.append(ankle)

	# Buste : chemise, ceinture, gilet de pêche ouvert devant avec poches.
	_upper = _node(_pelvis, Vector3.ZERO)
	var torso := LowPolyMesh.new()
	var tf := Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3.ZERO)  # repère penché du buste
	LowPolyShapes.lathe(torso, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.19, 0.02), Vector2(0.215, 0.22), Vector2(0.205, 0.42),
		Vector2(0.16, 0.56), Vector2(0.07, 0.62), Vector2(0.0, 0.63)]), 10,
		PackedColorArray([shirt.darkened(0.1), shirt, shirt, shirt, shirt.lightened(0.04), pal.skin]),
		tf, rng, 0.02, 0.8)
	LowPolyShapes.lathe(torso, PackedVector2Array([Vector2(0.075, 0.57), Vector2(0.095, 0.585), Vector2(0.088, 0.64)]),
		8, PackedColorArray([shirt.lightened(0.08)]), tf, rng, 0.02, 0.9)  # col
	LowPolyShapes.limb(torso, tf * Vector3(0.0, 0.58, 0.0), tf * Vector3(0.0, 0.68, -0.01), 0.058, 0.055, 7, pal.skin, rng)
	for y: float in [0.16, 0.28]:
		LowPolyShapes.blob(torso, tf * Vector3(0.0, y, -0.177), Vector3(0.012, 0.012, 0.008), 0, pal.panel, null, 0.0, 0.0)
	LowPolyShapes.lathe(torso, PackedVector2Array([Vector2(0.196, 0.0), Vector2(0.203, 0.012), Vector2(0.203, 0.055),
		Vector2(0.196, 0.065)]), 10, PackedColorArray([leather]), tf, rng, 0.02, 0.82)  # ceinture
	LowPolyShapes.beveled_box(torso, tf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.034, -0.168)),
		Vector3(0.06, 0.048, 0.016), 0.006, pal.sun.darkened(0.25), rng)  # boucle
	_lathe_open(torso, PackedVector2Array([Vector2(0.205, 0.07), Vector2(0.229, 0.22), Vector2(0.222, 0.42),
		Vector2(0.192, 0.54), Vector2(0.13, 0.6)]), 12, vest, tf, 0.82, 0.36, rng)
	for sx: float in [-1.0, 1.0]:
		for pocket: Vector3 in [Vector3(0.115, 0.36, 0.085), Vector3(0.13, 0.17, 0.1)]:
			var x: float = sx * pocket.x
			var z: float = -0.82 * sqrt(maxf(0.0, 0.226 * 0.226 - x * x)) - 0.012
			var pb: Basis = Basis(Vector3.UP, sx * 0.5)
			LowPolyShapes.beveled_box(torso, tf * Transform3D(pb, Vector3(x, pocket.y, z)),
				Vector3(pocket.z, 0.09, 0.024), 0.01, vest.lightened(0.06), rng)
			LowPolyShapes.beveled_box(torso, tf * Transform3D(pb, Vector3(x, pocket.y + 0.04, z - 0.008)),
				Vector3(pocket.z + 0.008, 0.028, 0.02), 0.008, vest.darkened(0.12), rng)
	# Mouche de pêche accrochée au gilet.
	LowPolyShapes.blob(torso, tf * Vector3(-0.13, 0.45, -0.175), Vector3(0.016, 0.022, 0.014), 0, pal.sun, null, 0.0, 0.0)
	_add_mesh(_upper, torso)

	# Bras : épaule → coude → main (manches courtes retroussées, montre au poignet gauche).
	for sx: float in [-1.0, 1.0]:
		var shoulder: Node3D = _node(_upper, Vector3(sx * 0.19, 0.5, -0.04))
		var upper_arm := LowPolyMesh.new()
		LowPolyShapes.blob(upper_arm, Vector3(0.0, -0.025, 0.0), Vector3(0.082, 0.07, 0.08), 1, vest, rng, 0.0, 0.015)
		LowPolyShapes.limb(upper_arm, Vector3.ZERO, Vector3(0.0, -0.26, 0.0), 0.072, 0.064, 7, shirt, rng)
		LowPolyShapes.lathe(upper_arm, PackedVector2Array([Vector2(0.055, -0.27), Vector2(0.074, -0.262),
			Vector2(0.075, -0.2), Vector2(0.062, -0.195)]), 7, PackedColorArray([shirt.lightened(0.1)]),
			Transform3D.IDENTITY, rng, 0.02)
		LowPolyShapes.limb(upper_arm, Vector3(0.0, -0.25, 0.0), Vector3(0.0, -0.29, 0.0), 0.05, 0.05, 6, pal.skin, rng)
		_add_mesh(shoulder, upper_arm)
		var elbow: Node3D = _node(shoulder, Vector3(0.0, -0.29, 0.0))
		var forearm := LowPolyMesh.new()
		LowPolyShapes.limb(forearm, Vector3.ZERO, Vector3(0.0, -0.24, 0.0), 0.052, 0.042, 7, pal.skin, rng)
		# Main : paume, doigts repliés, pouce.
		LowPolyShapes.beveled_box(forearm, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.285, 0.0)),
			Vector3(0.045, 0.08, 0.075), 0.015, pal.skin, rng)
		LowPolyShapes.beveled_box(forearm, Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(-sx * 0.006, -0.34, 0.006)),
			Vector3(0.042, 0.055, 0.07), 0.014, pal.skin.darkened(0.04), rng)
		LowPolyShapes.limb(forearm, Vector3(0.0, -0.265, -0.035), Vector3(-sx * 0.01, -0.31, -0.058), 0.016, 0.014, 5,
			pal.skin, rng)
		if sx < 0.0:
			LowPolyShapes.lathe(forearm, PackedVector2Array([Vector2(0.047, -0.215), Vector2(0.05, -0.21),
				Vector2(0.05, -0.185), Vector2(0.047, -0.18)]), 7, PackedColorArray([leather]), Transform3D.IDENTITY, rng)
			LowPolyShapes.beveled_box(forearm, Transform3D(Basis.IDENTITY, Vector3(-0.045, -0.198, 0.0)),
				Vector3(0.014, 0.036, 0.036), 0.006, pal.panel, rng)
		_add_mesh(elbow, forearm)
		_shoulders.append(shoulder)
		_elbows.append(elbow)

	# Tête : visage, oreilles, sourcils, moustache et barbe grises, cheveux, chapeau avec mouche.
	_head = _node(_upper, Vector3(0.0, 0.6, -0.06))
	var head := LowPolyMesh.new()
	LowPolyShapes.blob(head, Vector3(0.0, 0.16, 0.0), Vector3(0.145, 0.165, 0.15), 1, pal.skin, rng, 0.02, 0.015)
	LowPolyShapes.blob(head, Vector3(0.0, 0.17, 0.035), Vector3(0.153, 0.135, 0.14), 1, hair, rng, 0.04, 0.02)
	var nose: Basis = Basis(Vector3.RIGHT, 0.25)
	LowPolyShapes.blob(head, Vector3(0.0, 0.14, -0.155), Vector3(0.028, 0.042, 0.036), 0, pal.skin.darkened(0.06),
		null, 0.0, 0.0, nose)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(head, Vector3(sx * 0.143, 0.15, 0.005), Vector3(0.024, 0.045, 0.034), 0, pal.skin.darkened(0.04), null, 0.0, 0.0)
		LowPolyShapes.beveled_box(head, Transform3D(Basis(Vector3.BACK, -sx * 0.12), Vector3(sx * 0.055, 0.215, -0.14)),
			Vector3(0.05, 0.014, 0.02), 0.005, hair.darkened(0.15), rng)
		LowPolyShapes.blob(head, Vector3(sx * 0.085, 0.12, -0.115), Vector3(0.03, 0.022, 0.02), 0, pal.skin.lerp(pal.accent, 0.25), null, 0.0, 0.0)
	LowPolyShapes.blob(head, Vector3(0.0, 0.097, -0.15), Vector3(0.06, 0.02, 0.026), 0, hair.darkened(0.05), rng, 0.03, 0.0)
	LowPolyShapes.blob(head, Vector3(0.0, 0.065, -0.09), Vector3(0.1, 0.065, 0.075), 1, hair, rng, 0.04, 0.02)
	var eyes := LowPolyMesh.new()
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(eyes, Vector3(sx * 0.052, -0.003, 0.004), Vector3(0.017, 0.021, 0.012), 0, pal.text, null, 0.0, 0.0)
		LowPolyShapes.blob(eyes, Vector3(sx * 0.047, 0.004, -0.005), Vector3(0.006, 0.006, 0.004), 0, pal.panel, null, 0.0, 0.0)
	_eyes = _node(_head, Vector3(0.0, 0.183, -0.14))
	_add_mesh(_eyes, eyes)
	# Chapeau à part : il bouge un peu en retard sur la tête.
	var hat := LowPolyMesh.new()
	LowPolyShapes.lathe(hat, PackedVector2Array([
		Vector2(0.12, -0.005), Vector2(0.27, -0.03), Vector2(0.272, 0.0), Vector2(0.15, 0.03),
		Vector2(0.147, 0.065), Vector2(0.14, 0.13), Vector2(0.1, 0.17), Vector2(0.0, 0.18)]), 12,
		PackedColorArray([pal.sand.darkened(0.12), pal.sand, pal.sand, pal.cloth_dark, pal.sand, pal.sand, pal.sand.lightened(0.05)]),
		Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3.ZERO), rng, 0.02)
	var fly := Vector3(0.148, 0.055, -0.02)
	LowPolyShapes.blob(hat, fly, Vector3(0.014, 0.024, 0.014), 0, pal.accent.darkened(0.15), null, 0.0, 0.0)
	hat.double_tri(fly, fly + Vector3(0.01, 0.07, 0.03), fly + Vector3(0.012, 0.035, 0.06), pal.sun, Vector3.RIGHT, 0.003)
	_add_mesh(_head, head)
	_hat = _node(_head, Vector3(0.0, 0.25, 0.0))
	_add_mesh(_hat, hat)

	_build_rod(pal, rng)
	_apply_pose(0.0)


## Canne télescopique : poignée en liège, porte-moulinet, moulinet, et cinq brins qui coulissent
## les uns dans les autres quand on la range dans le dos.
func _build_rod(pal: Palette, rng: RandomNumberGenerator) -> void:
	_rod_hand = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(rod_angle_deg)), Vector3(0.0, 0.24, -0.4))
	_rod_back = Transform3D(Basis.from_euler(Vector3(0.18, 0.0, 0.42)) * Basis(Vector3.UP, PI), Vector3(0.05, 0.3, 0.21))
	_rod = _node(_upper, Vector3.ZERO)
	var cork: Color = pal.sand.darkened(0.12)
	var metal: Color = pal.rock.lightened(0.25)
	var dark: Color = pal.text
	var blank: Color = pal.grass.darkened(0.55)
	var wrap: Color = pal.accent.darkened(0.25)
	var base := LowPolyMesh.new()
	var id := Transform3D.IDENTITY
	LowPolyShapes.lathe(base, PackedVector2Array([Vector2(0.0, -0.43), Vector2(0.03, -0.425), Vector2(0.036, -0.39)]),
		8, PackedColorArray([dark]), id, rng)
	LowPolyShapes.lathe(base, PackedVector2Array([Vector2(0.036, -0.39), Vector2(0.039, -0.3), Vector2(0.037, -0.2),
		Vector2(0.031, -0.12)]), 8, PackedColorArray([cork, cork.lightened(0.05), cork]), id, rng, 0.04)
	LowPolyShapes.lathe(base, PackedVector2Array([Vector2(0.031, -0.12), Vector2(0.03, -0.11), Vector2(0.028, -0.025),
		Vector2(0.031, -0.015)]), 8, PackedColorArray([metal, dark, metal]), id, rng)
	LowPolyShapes.lathe(base, PackedVector2Array([Vector2(0.031, -0.015), Vector2(0.03, 0.08), Vector2(0.024, 0.11),
		Vector2(0.022, 0.12)]), 8, PackedColorArray([cork, cork, wrap]), id, rng, 0.04)
	# Moulinet sous la canne (côté -Z) : pied, corps, bobine garnie de fil, manivelle.
	var reel_c := Vector3(0.0, -0.075, -0.13)
	LowPolyShapes.limb(base, Vector3(0.0, -0.075, -0.025), Vector3(0.0, -0.08, -0.1), 0.012, 0.016, 5, dark, rng)
	LowPolyShapes.blob(base, reel_c, Vector3(0.04, 0.055, 0.042), 0, dark, rng, 0.04, 0.02)
	LowPolyShapes.lathe(base, PackedVector2Array([Vector2(0.0, -0.025), Vector2(0.042, -0.02), Vector2(0.045, 0.0),
		Vector2(0.04, 0.035), Vector2(0.045, 0.045), Vector2(0.02, 0.06), Vector2(0.0, 0.062)]), 8,
		PackedColorArray([metal, metal, pal.panel, metal, metal, metal]),
		Transform3D(Basis.IDENTITY, reel_c + Vector3(0.0, 0.045, 0.0)), rng)
	LowPolyShapes.limb(base, reel_c + Vector3(0.035, 0.0, 0.0), reel_c + Vector3(0.085, 0.0, 0.0), 0.008, 0.008, 5, metal, rng)
	LowPolyShapes.limb(base, reel_c + Vector3(0.085, 0.0, 0.0), reel_c + Vector3(0.085, -0.055, 0.0), 0.008, 0.008, 5, metal, rng)
	LowPolyShapes.blob(base, reel_c + Vector3(0.1, -0.055, 0.0), Vector3(0.02, 0.014, 0.014), 0, pal.cloth_dark, null, 0.0, 0.0)
	LowPolyShapes.limb(base, reel_c + Vector3(-0.045, 0.05, 0.0), reel_c + Vector3(-0.02, 0.1, 0.025), 0.004, 0.004, 4, metal, rng)
	var base_mi: MeshInstance3D = _add_mesh(_rod, base)
	base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var count: int = 5
	var start: float = 0.1
	var seg: float = (rod_length - start) / float(count) + 0.04
	var r_base: float = 0.023
	var r_tip: float = 0.007
	_sections.clear()
	_section_out.clear()
	for i in count:
		var sec: Node3D = _node(_rod, Vector3(0.0, start + i * (seg - 0.04), 0.0))
		var t0: float = float(i) / float(count)
		var t1: float = float(i + 1) / float(count)
		var r0: float = lerpf(r_base, r_tip, t0)
		var r1: float = lerpf(r_base, r_tip, t1)
		var m := LowPolyMesh.new()
		LowPolyShapes.limb(m, Vector3.ZERO, Vector3(0.0, seg, 0.0), r0, r1, 6, blank, rng, 0.02, 0.2)
		if i < count - 1:
			LowPolyShapes.lathe(m, PackedVector2Array([Vector2(r1 + 0.002, seg - 0.05), Vector2(r1 + 0.004, seg - 0.045),
				Vector2(r1 + 0.004, seg - 0.005), Vector2(r1 + 0.002, seg)]), 6, PackedColorArray([metal]), id, rng)
		# Anneau guide-fil (côté moulinet) avec sa ligature.
		var gy: float = seg - 0.12 if i < count - 1 else seg - 0.01
		var gr: float = lerpf(0.028, 0.012, t0)
		var stand: float = r1 + lerpf(0.05, 0.02, t0)
		LowPolyShapes.lathe(m, PackedVector2Array([Vector2(r1 + 0.001, gy - 0.025), Vector2(r1 + 0.004, gy - 0.02),
			Vector2(r1 + 0.004, gy + 0.02), Vector2(r1 + 0.001, gy + 0.025)]), 6, PackedColorArray([wrap]), id, rng)
		LowPolyShapes.limb(m, Vector3(0.0, gy - 0.012, -r1), Vector3(0.0, gy, -stand), 0.004, 0.004, 4, metal, rng)
		LowPolyShapes.lathe(m, PackedVector2Array([Vector2(gr * 0.72, 0.0), Vector2(gr, 0.0), Vector2(gr, 0.007),
			Vector2(gr * 0.72, 0.007), Vector2(gr * 0.72, 0.0)]), 7, PackedColorArray([metal]),
			Transform3D(Basis.IDENTITY, Vector3(0.0, gy, -stand - gr * 0.85)), rng)
		var mi: MeshInstance3D = _add_mesh(sec, m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sections.append(sec)
		_section_out.append(sec.position.y)
		if i == count - 1:
			rod_tip = Marker3D.new()
			rod_tip.position = Vector3(0.0, seg, 0.0)
			sec.add_child(rod_tip)


## Comme LowPolyShapes.lathe, mais ouvert devant (-Z) sur ±`gap` radians : un gilet ouvert.
func _lathe_open(b: LowPolyMesh, profile: PackedVector2Array, sides: int, color: Color, xform: Transform3D,
		squash_z: float, gap: float, rng: RandomNumberGenerator) -> void:
	for i in profile.size() - 1:
		var d: Vector2 = profile[i + 1] - profile[i]
		var n2: Vector2 = Vector2(d.y, -d.x).normalized()
		for s in sides:
			# Répartit les côtés sur le tour moins l'ouverture.
			var a0: float = PI * 1.5 + gap + (TAU - 2.0 * gap) * float(s) / float(sides)
			var a1: float = PI * 1.5 + gap + (TAU - 2.0 * gap) * float(s + 1) / float(sides)
			var am: float = (a0 + a1) * 0.5
			var p00 := xform * Vector3(cos(a0) * profile[i].x, profile[i].y, sin(a0) * profile[i].x * squash_z)
			var p01 := xform * Vector3(cos(a1) * profile[i].x, profile[i].y, sin(a1) * profile[i].x * squash_z)
			var p11 := xform * Vector3(cos(a1) * profile[i + 1].x, profile[i + 1].y, sin(a1) * profile[i + 1].x * squash_z)
			var p10 := xform * Vector3(cos(a0) * profile[i + 1].x, profile[i + 1].y, sin(a0) * profile[i + 1].x * squash_z)
			var radial := Vector3(cos(am), 0.0, sin(am) * squash_z).normalized()
			var outward: Vector3 = xform.basis * (radial * n2.x + Vector3.UP * n2.y)
			b.quad(p00, p01, p11, p10, LowPolyShapes.shade(color, rng, 0.025), outward)


## Place le pêcheur en conservant son échelle de figurine.
func place(xform: Transform3D) -> void:
	global_transform = xform.orthonormalized().scaled_local(Vector3.ONE * figure_scale)
	_has_prev = false


func set_head_visible(on: bool) -> void:
	_head.visible = on


# --- Inspection de la canne -----------------------------------------------------

func can_inspect() -> bool:
	return _inspect_t < 0.0 and pose > 0.99 and rod_stow > 0.99 and _stride < 0.3


## Dégaine la canne, la fait tournoyer, la déploie, l'admire puis la range. Faux si impossible.
func start_inspect() -> bool:
	if not can_inspect():
		return false
	_inspect_t = 0.0
	_inspect_w = 0.0
	_inspect_cancel = false
	return true


## Interrompt l'inspection en douceur (la canne revient dans le dos).
func cancel_inspect() -> void:
	if _inspect_t >= 0.0:
		_inspect_cancel = true


func is_inspecting() -> bool:
	return _inspect_t >= 0.0


## Poids du plan caméra d'inspection (0 = caméra normale, 1 = plan de face).
func inspect_camera_weight() -> float:
	if _inspect_t < 0.0:
		return 0.0
	return smoothstep(0.0, 0.7, _inspect_t) * (1.0 - smoothstep(INSPECT_DURATION - 0.8, INSPECT_DURATION, _inspect_t)) \
		* _inspect_w


## Débogage : lance tout de suite le geste d'attente `id`.
func play_fidget(id: int) -> void:
	_fidget = clampi(id, 0, FIDGET_LENGTHS.size() - 1)
	_fidget_t = 0.0
	_fidget_w = 1.0


# --- Animation ------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_measure_motion(delta)
	_apply_pose(delta)


## Vitesse, accélération et vitesse de rotation déduites du déplacement réel du nœud :
## que le joueur marche ou qu'une transition le déplace, les jambes suivent.
func _measure_motion(delta: float) -> void:
	var gp: Vector3 = global_position
	var yaw: float = global_rotation.y
	if _has_prev and delta > 0.0:
		var dp: Vector3 = gp - _prev_pos
		if dp.length() > 1.5:  # téléportation
			dp = Vector3.ZERO
		var inv: Basis = global_basis.orthonormalized().inverse()
		var v_local: Vector3 = inv * Vector3(dp.x, 0.0, dp.z) / (delta * figure_scale)
		v_local.y = 0.0
		var prev_speed: float = _vel.length()
		_vel = AnimMath.damp_v(_vel, v_local, 14.0, delta)
		_accel = AnimMath.damp(_accel, (_vel.length() - prev_speed) / delta * figure_scale, 6.0, delta)
		_yaw_rate = AnimMath.damp(_yaw_rate, wrapf(yaw - _prev_yaw, -PI, PI) / delta, 10.0, delta)
	_prev_pos = gp
	_prev_yaw = yaw
	_has_prev = true


func _apply_pose(delta: float) -> void:
	_reset_overlay()
	var p: float = smoothstep(0.0, 1.0, clampf(pose, 0.0, 1.0))
	var stand_w: float = smoothstep(0.85, 1.0, pose)
	var speed_world: float = _vel.length() * figure_scale * stand_w

	# Allure : marche ↔ course, amplitude des pas, pas sur place quand il tourne sans avancer.
	_gait = AnimMath.damp(_gait, smoothstep(WALK_REF * 1.1, RUN_REF * 0.85, speed_world), 4.0, delta)
	var g: float = _gait
	_stride = AnimMath.damp(_stride, clampf(speed_world / (WALK_REF * 0.75), 0.0, 1.0), 7.0, delta)
	var shuffle: float = clampf(absf(_yaw_rate) * 0.22, 0.0, 0.6) * stand_w * (1.0 - _stride)
	_lift_amp = AnimMath.damp(_lift_amp, maxf(_stride, shuffle), 8.0, delta)
	if _vel.length() > 0.05:
		_move_dir = _move_dir.lerp(Vector2(_vel.x, _vel.z).normalized(), 1.0 - exp(-10.0 * delta)).normalized()
	var cycle: float = lerpf(C_WALK, C_RUN, g) * lerpf(0.6, 1.0, _stride)
	_phase = fposmod(_phase + _vel.length() * stand_w * delta / cycle
		+ delta * 1.7 * maxf(0.0, _lift_amp - _stride), 1.0)
	_exertion = AnimMath.damp(_exertion, g * _stride, 0.35 if g * _stride > _exertion else 0.1, delta)
	_breath_phase += delta * TAU * lerpf(0.27, 0.75, _exertion)
	var breath: float = sin(_breath_phase)

	_update_fidget(delta, stand_w)
	_update_inspect(delta)

	# Trajectoire des pieds : appui (le pied reste posé au sol) puis envol en arc.
	var beta: float = lerpf(0.6, 0.34, g)
	var stride_len: float = minf(beta * cycle * 0.92, lerpf(0.78, 0.74, g)) * _stride
	var lift: float = lerpf(0.11, 0.15, g) * _lift_amp
	var heel: float = lerpf(0.25, 0.1, g) * _stride
	var toe: float = lerpf(0.45, 0.75, g) * clampf(_lift_amp * 1.3, 0.0, 1.0)
	var md3 := Vector3(_move_dir.x, 0.0, _move_dir.y)
	var ankles: Array[Vector3] = []
	var pitches: Array[float] = []
	var compress: float = 0.0
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var ph: float = fposmod(_phase + 0.5 * float(i), 1.0)
		var along: float = 0.0
		var up: float = 0.0
		var pitch: float = 0.0
		if ph < beta:
			var u: float = ph / beta
			along = stride_len * (0.5 - u)
			pitch = heel * pow(1.0 - u, 4.0) - toe * smoothstep(0.55, 1.0, u)
			compress = maxf(compress, sin(PI * u) * _stride)
		else:
			var v: float = (ph - beta) / (1.0 - beta)
			var arc: float = sin(PI * v)
			along = stride_len * (-0.5 + v * v * (3.0 - 2.0 * v)) - g * 0.1 * arc * (1.0 - v) * _stride
			up = lift * pow(arc, 0.8) + g * 0.07 * arc * (1.0 - v) * _stride
			pitch = lerpf(-toe, heel, smoothstep(0.1, 1.0, v))
		var idle_z: float = (-0.035 if i == 0 else 0.03) * (1.0 - _stride)
		var gpt := Vector3(sx * lerpf(0.115, 0.092, _stride), up, idle_z - 0.01) + md3 * along
		if stand_w > 0.0:
			gpt.y += _ground_offset(gpt) * stand_w
		pitch += _o_foot_pitch[i]
		ankles.append(_ankle_from_ground(gpt, pitch))
		pitches.append(pitch)

	# Bassin : balancement, rotation, transfert du poids au repos, inclinaison dans les virages.
	var sway_c: float = cos(TAU * (_phase - beta * 0.5))
	var walk_k: float = _stride * (1.0 - g * 0.6)
	var idle_k: float = (1.0 - _stride) * stand_w
	var shift: float = sin(TAU * _time / 7.5) + 0.35 * sin(TAU * _time / 3.1)
	var px: float = -0.022 * sway_c * walk_k + 0.024 * shift * idle_k + _o_pelvis.x
	var pz: float = _o_pelvis.z
	var pel_yaw: float = -0.13 * cos(TAU * _phase) * _stride * lerpf(1.0, 0.7, g)
	var pel_roll: float = -0.045 * sway_c * walk_k - 0.028 * shift * idle_k
	_bank = AnimMath.damp(_bank, clampf(_yaw_rate * speed_world * 0.018, -0.16, 0.16), 6.0, delta)
	# Le bassin descend juste assez pour que chaque pied atteigne son appui : le rebond naît du pas.
	var stand_h: float = STAND_PELVIS_Y - STAND_SOFT - _stride * lerpf(0.02, 0.025, g)
	var h_target: float = stand_h
	for i in 2:
		var hip_x: float = (-1.0 if i == 0 else 1.0) * 0.1 + px
		var horiz: float = Vector2(ankles[i].x - hip_x, ankles[i].z - pz).length()
		var reach: float = (THIGH + SHIN) * 0.985
		h_target = minf(h_target, ankles[i].y + sqrt(maxf(0.0, reach * reach - horiz * horiz)) + 0.02)
	h_target += -g * 0.02 * compress + _o_pelvis.y
	_pelvis_spring = AnimMath.spring(_pelvis_spring, h_target, 7.0, 0.8, delta)
	body_bob = (_pelvis_spring.x - (STAND_PELVIS_Y - STAND_SOFT)) * figure_scale * stand_w
	# En montée il se penche davantage, en descente il se redresse et retient le pas.
	var slope_t: float = 0.0
	if stand_w > 0.0 and _stride > 0.05:
		slope_t = (_ground_offset(md3 * 0.35) - _ground_offset(-md3 * 0.35)) / 0.7
	_slope = AnimMath.damp(_slope, clampf(slope_t, -0.6, 0.6), 4.0, delta)
	_lean = AnimMath.spring(_lean, (_stride * (0.1 + 0.27 * g + _slope * 0.45) + clampf(_accel * 0.03, -0.1, 0.12)) * stand_w,
		2.2, 0.55, delta)

	var stand_pos := Vector3(px, _pelvis_spring.x, pz)
	var pel_pitch: float = -(0.04 + 0.12 * g) * _stride
	var pel_basis := Basis.from_euler(Vector3(pel_pitch, pel_yaw, pel_roll + _bank) * stand_w)
	_pelvis.transform = Transform3D(pel_basis, Vector3(0.0, SEAT_PELVIS_Y, 0.02).lerp(stand_pos, p))

	# Jambes par IK : hanche → genou → cheville, le genou part vers l'avant.
	var sit_hip := Basis(Vector3.RIGHT, PI * 0.5)
	var sit_knee := Basis(Vector3.RIGHT, -PI * 0.5)
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var hip_root: Vector3 = _pelvis.transform * _hips[i].position
		var sol: Array[Basis] = AnimMath.two_bone(hip_root, ankles[i], THIGH, SHIN, Vector3(sx * 0.15, 0.0, -1.0), 1.0)
		var foot_basis: Basis = Basis(Vector3.UP, -sx * 0.1) * Basis(Vector3.RIGHT, pitches[i])
		_hips[i].basis = sit_hip.slerp(pel_basis.inverse() * sol[0], p)
		_knees[i].basis = sit_knee.slerp(sol[0].inverse() * sol[1], p)
		_ankles[i].basis = Basis.IDENTITY.slerp(sol[1].inverse() * foot_basis, p)

	# Buste : penché vers l'avant en courant, contre-rotation des épaules, respiration.
	# Le buste suit le bassin avec un léger retard (ressort) et regarde déjà dans le virage.
	var turn_lead: float = clampf(_yaw_rate * 0.05, -0.16, 0.16) * stand_w
	_torso_sp[0] = AnimMath.spring(_torso_sp[0], (-pel_yaw * 1.9 + turn_lead) * stand_w, 5.5, 0.55, delta)
	_torso_sp[1] = AnimMath.spring(_torso_sp[1], (-pel_roll * 1.1 - _bank * 0.45) * stand_w, 5.5, 0.55, delta)
	var up_rot := Vector3(
		lerpf(0.0, 0.09, p) - _lean.x + _o_upper.x,
		_torso_sp[0].x + _o_upper.y,
		_torso_sp[1].x + _o_upper.z)
	_upper.rotation = up_rot
	var bk: float = lerpf(1.0, 2.4, _exertion)
	_upper.scale = Vector3(1.0 + breath * 0.008 * bk, 1.0 + breath * 0.014 * bk, 1.0 + breath * 0.008 * bk)

	# Tête : stabilisée (le regard reste droit malgré le buste), regarde un peu autour au repos.
	var look_idle: float = (1.0 - _stride) * stand_w
	var idle_yaw: float = 0.3 * sin(_time * 0.21) * sin(_time * 0.093 + 1.3)
	var sit_head := Vector3(sin(_time * 0.6) * 0.04, sin(_time * 0.37) * 0.06, 0.0)
	var stand_head := Vector3(
		(_lean.x - pel_pitch) * 0.35 + 0.05 * sin(_time * 0.31) * look_idle + breath * 0.012 * bk * look_idle,
		-(up_rot.y - _o_upper.y + pel_yaw) * 0.85 + idle_yaw * look_idle + clampf(_yaw_rate * 0.09, -0.3, 0.3) * stand_w,
		-(up_rot.z - _o_upper.z + pel_roll + _bank) * 0.7)
	_head_rot = AnimMath.damp_v(_head_rot, sit_head.lerp(stand_head, p) + _o_head, 7.0, delta)
	_head.rotation = _head_rot
	_update_face(delta, p)
	_build_proxies()
	if _inspect_w > 0.0 and _ins_push_w > 0.0:
		var push: Vector3 = _rod_push(_ins_rod_xf, _ins_rod_length()) * _ins_push_w
		_ins_rod_xf.origin += push
		for i in 2:
			_o_hand[i] += push

	# Bras : balancier opposé aux jambes, avec un léger retard et du ressort ; IK pour les gestes.
	var arm_a: float = lerpf(0.4, 0.75, g) * _stride
	var c: float = cos(TAU * (_phase - 0.05))
	var hold: float = 1.0 - maxf(rod_stow, p)
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var swing: float = (-c if i == 0 else c) * arm_a
		var targets: Array[float] = [
			swing + 0.12 * g * _stride + breath * 0.015 * (1.0 - _stride),
			sx * (0.08 + 0.1 * g * _stride + 0.012 * breath),
			lerpf(0.2, 1.45, g * _stride) + 0.3 * maxf(0.0, swing) * (1.0 - g)]
		for j in 3:
			_arm_springs[i * 3 + j] = AnimMath.spring(_arm_springs[i * 3 + j], targets[j], 3.1, 0.72, delta)
		var fk_sh := Basis.from_euler(Vector3(lerpf(_arm_springs[i * 3].x, 0.78 + rod_swing * 0.45, hold), 0.0,
			lerpf(_arm_springs[i * 3 + 1].x, -sx * 0.32, hold)))
		var fk_el := Basis(Vector3.RIGHT, lerpf(_arm_springs[i * 3 + 2].x, 0.72, hold))
		var w: float = clampf(_o_hand_w[i], 0.0, 1.0)
		if w > 0.001:
			# La main se pose à la surface du corps, jamais dedans.
			var target: Vector3 = _push_out(_o_hand[i], 0.07)
			var sol: Array[Basis] = AnimMath.two_bone(_shoulders[i].position, target, UPPER_ARM, FOREARM,
				_o_pole[i], -1.0, _o_twist[i])
			fk_sh = fk_sh.slerp(sol[0], w)
			fk_el = fk_el.slerp(sol[0].inverse() * sol[1], w)
		# Si le coude, l'avant-bras ou la main entrent dans le corps, le bras s'écarte juste assez.
		var need: float = 0.0
		if p > 0.5:
			while need < 0.9 and _arm_penetration(i, Basis(Vector3.BACK, sx * need) * fk_sh, fk_el) > 0.0:
				need += 0.03
		_arm_fix[i] = maxf(need, AnimMath.damp(_arm_fix[i], need, 14.0, delta))
		fk_sh = Basis(Vector3.BACK, sx * _arm_fix[i]) * fk_sh
		_shoulders[i].basis = fk_sh
		_elbows[i].basis = fk_el

	_pose_rod(delta)


## Canne : en main, dans le dos (avec un petit rebond), ou pilotée par l'inspection.
func _pose_rod(delta: float) -> void:
	var collapse: float = smoothstep(0.0, 1.0, rod_stow)
	_rod_bounce = AnimMath.spring(_rod_bounce, clampf(-_pelvis_spring.y * 0.35, -0.12, 0.12), 2.6, 0.22, delta)
	_rod_sway = AnimMath.spring(_rod_sway, clampf(_yaw_rate * 0.04 + _bank * 0.5, -0.15, 0.15), 2.2, 0.25, delta)
	var back: Transform3D = _rod_back * Transform3D(Basis.from_euler(Vector3(_rod_bounce.x, 0.0, _rod_sway.x)), Vector3.ZERO)
	var rod_xf: Transform3D = _rod_hand.interpolate_with(back, collapse)
	var sway: float = 1.0 - rod_stow
	rod_xf.basis = rod_xf.basis * Basis.from_euler(Vector3(sin(_time * 1.3) * 0.012 + rod_swing, 0.0, sin(_time * 0.9) * 0.015) * sway)
	var ext := PackedFloat32Array()
	for i in _sections.size():
		ext.append(1.0 - collapse)
	var wobble: float = 0.0
	if _inspect_w > 0.0:
		rod_xf = rod_xf.interpolate_with(_ins_rod_xf, _inspect_w)
		for i in ext.size():
			ext[i] = lerpf(ext[i], _ins_ext[i], _inspect_w)
		wobble = _ins_wobble * _inspect_w
	_rod.transform = rod_xf
	# Brins télescopiques : chacun sort du précédent. En combat, la canne plie vers l'eau (côté -Z).
	if _sections.size() < 2:
		return
	var bend: float = clampf(rod_bend, 0.0, 1.2) * (1.0 - collapse) + wobble
	var full_step: float = _section_out[1] - _section_out[0]
	var pos := Vector3(0.0, _section_out[0], 0.0)
	var basis := Basis.IDENTITY
	for i in _sections.size():
		_sections[i].transform = Transform3D(basis, pos)
		if i + 1 < _sections.size():
			pos += basis.y * lerpf(0.018, full_step, ext[i + 1])
		basis = basis * Basis(Vector3.RIGHT, -bend * (0.06 + 0.07 * float(i)))


# --- Visage et chapeau ------------------------------------------------------------

## Clignements (parfois doublés, aussi quand la tête tourne vite) et chapeau qui suit en retard.
func _update_face(delta: float, p: float) -> void:
	_blink_in -= delta
	if _blink_t < 0.0 and (_blink_in <= 0.0 or (absf(_yaw_rate) > 3.0 and _blink_in < 1.5)):
		_blink_t = 0.0
		_blink_double = _rng.randf() < 0.2
		_blink_in = _rng.randf_range(2.2, 5.5)
	var close: float = 0.0
	if _blink_t >= 0.0:
		_blink_t += delta
		var dur: float = 0.36 if _blink_double else 0.16
		var u: float = _blink_t / 0.16
		close = sin(PI * clampf(fposmod(u, 1.0) if _blink_t < dur else 1.0, 0.0, 1.0))
		if _blink_t >= dur:
			_blink_t = -1.0
			close = 0.0
	_eyes.scale = Vector3(1.0, maxf(0.08, 1.0 - close), 1.0)
	# Chapeau : poussé par la vitesse verticale du corps, l'inclinaison et la rotation, il revient en oscillant.
	var stand: float = p
	var tx: float = (-_pelvis_spring.y * 0.22 + _lean.y * 0.05) * stand
	var tz: float = (-_yaw_rate * 0.012 + _torso_sp[1].y * 0.04) * stand
	_hat_sp[0] = AnimMath.spring(_hat_sp[0], clampf(tx, -0.07, 0.07), 9.0, 0.35, delta)
	_hat_sp[1] = AnimMath.spring(_hat_sp[1], clampf(tz, -0.06, 0.06), 9.0, 0.35, delta)
	_hat.rotation = Vector3(_hat_sp[0].x, 0.0, _hat_sp[1].x)


# --- Anti-traversée : volumes simples du corps ---------------------------------

func _build_proxies() -> void:
	_proxies.clear()
	var lean := Basis(Vector3.RIGHT, -0.12)  # le buste du maillage est penché
	# Buste et bassin volontairement un peu plus minces que le maillage : les bras y sont attachés.
	_proxies.append([0, Vector3(0.0, 0.36, 0.0), Vector3(0.17, 0.27, 0.17), lean])
	_proxies.append([0, Vector3(0.0, 0.12, 0.0), Vector3(0.17, 0.17, 0.16), lean])
	_proxies.append([0, Vector3(0.0, -0.03, 0.02), Vector3(0.19, 0.13, 0.17), Basis.IDENTITY])
	var hx: Transform3D = _head.transform
	_proxies.append([0, hx * Vector3(0.0, 0.17, 0.0), Vector3(0.165, 0.18, 0.17), hx.basis])  # crâne
	_proxies.append([0, hx * Vector3(0.0, 0.07, -0.09), Vector3(0.11, 0.08, 0.09), hx.basis])  # barbe
	_proxies.append([0, hx * Vector3(0.0, 0.255, 0.0), Vector3(0.29, 0.06, 0.29), hx.basis * Basis(Vector3.RIGHT, 0.08)])
	# Jambes (calculées dans le repère du pêcheur, ramenées dans celui du buste).
	var to_upper: Transform3D = (_pelvis.transform * _upper.transform).affine_inverse()
	for i in 2:
		var hip_xf: Transform3D = _pelvis.transform * _hips[i].transform
		var knee_xf: Transform3D = hip_xf * _knees[i].transform
		var ankle: Vector3 = knee_xf * _ankles[i].position
		_proxies.append([1, to_upper * hip_xf.origin, to_upper * knee_xf.origin, 0.085])
		_proxies.append([1, to_upper * knee_xf.origin, to_upper * ankle, 0.075])


## Ramène un point (repère du buste) à la surface des volumes du corps, à `margin` près.
func _push_out(p: Vector3, margin: float) -> Vector3:
	for pass_i in 2:
		for pr: Array in _proxies:
			if int(pr[0]) == 0:
				var c: Vector3 = pr[1]
				var b: Basis = pr[3]
				var r: Vector3 = (pr[2] as Vector3) + Vector3.ONE * margin
				var q: Vector3 = (b.inverse() * (p - c)) / r
				var l: float = q.length()
				if l < 1.0:
					q = q / l if l > 0.0001 else Vector3.FORWARD
					p = c + b * (q * r)
			else:
				var a: Vector3 = pr[1]
				var ab: Vector3 = (pr[2] as Vector3) - a
				var tt: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
				var closest: Vector3 = a + ab * tt
				var d: Vector3 = p - closest
				var rad: float = float(pr[3]) + margin
				if d.length() < rad:
					p = closest + (d.normalized() if d.length() > 0.0001 else Vector3.FORWARD) * rad
	return p


## Profondeur maximale à laquelle le coude, l'avant-bras ou la main entrent dans le corps.
func _arm_penetration(i: int, sh_b: Basis, el_b: Basis) -> float:
	var sp: Vector3 = _shoulders[i].position
	var elbow: Vector3 = sp + sh_b * Vector3(0.0, -UPPER_ARM, 0.0)
	var hand: Vector3 = elbow + (sh_b * el_b) * Vector3(0.0, -FOREARM, 0.0)
	var worst: float = 0.0
	for pt: Vector3 in [elbow, elbow.lerp(hand, 0.5), hand]:
		worst = maxf(worst, (_push_out(pt, 0.035) - pt).length() - 0.005)
	return worst


## Décalage à appliquer à la canne (repère du buste) pour qu'aucun point de son axe ne traverse le corps.
func _rod_push(xf: Transform3D, length: float) -> Vector3:
	var push := Vector3.ZERO
	for pass_i in 3:
		for k in 11:
			var pt: Vector3 = xf * Vector3(0.0, lerpf(-0.43, length, float(k) / 10.0), 0.0) + push
			push += _push_out(pt, 0.03) - pt
	return push


func _ins_rod_length() -> float:
	var full_step: float = _section_out[1] - _section_out[0]
	var length: float = _section_out[0] + full_step + 0.04
	for i in range(1, _ins_ext.size()):
		length += lerpf(0.018, full_step, _ins_ext[i])
	return length


## Cheville d'un pied dont le point d'appui à plat est `g` : il bascule sur le talon (pointe levée)
## ou sur la pointe (talon levé) selon le signe de `pitch`.
func _ankle_from_ground(g: Vector3, pitch: float) -> Vector3:
	var pivot_z: float = TOE_Z if pitch < 0.0 else HEEL_Z
	return Vector3(g.x, g.y, g.z + pivot_z) + Basis(Vector3.RIGHT, pitch) * Vector3(0.0, ANKLE_H, -pivot_z)


## Écart (unités locales) entre le sol sous ce point et le sol sous le pêcheur.
func _ground_offset(local_pt: Vector3) -> float:
	if not ground_sampler.is_valid():
		return 0.0
	var wp: Vector3 = global_transform * Vector3(local_pt.x, 0.0, local_pt.z)
	var gy: float = ground_sampler.call(wp.x, wp.z)
	return clampf((gy - global_position.y) / figure_scale, -0.25, 0.25)


func _reset_overlay() -> void:
	_o_head = Vector3.ZERO
	_o_upper = Vector3.ZERO
	_o_pelvis = Vector3.ZERO
	for i in 2:
		_o_hand_w[i] = 0.0
		_o_twist[i] = 0.0
		_o_foot_pitch[i] = 0.0


## Ajoute une cible de main (repère du buste, ou de la tête si `head_space`), mélangée à celles déjà posées.
func _set_hand(i: int, target: Vector3, w: float, head_space: bool, pole: Vector3, twist: float) -> void:
	if w <= 0.0005:
		return
	if head_space:
		target = _head.transform * target
	var share: float = w / maxf(w + _o_hand_w[i], 0.0001)
	_o_hand[i] = _o_hand[i].lerp(target, share)
	_o_pole[i] = _o_pole[i].lerp(pole, share)
	_o_twist[i] = lerpf(_o_twist[i], twist, share)
	_o_hand_w[i] = 1.0 - (1.0 - _o_hand_w[i]) * (1.0 - w)


# --- Gestes d'attente -----------------------------------------------------------

func _update_fidget(delta: float, stand_w: float) -> void:
	var allowed: bool = fidgets_enabled and stand_w > 0.99 and rod_stow > 0.99 and _inspect_t < 0.0 and _stride < 0.05
	if allowed and _fidget < 0:
		_still += delta
		if _still >= _next_fidget:
			var id: int = _rng.randi_range(0, FIDGET_LENGTHS.size() - 2)
			if id >= _last_fidget:
				id += 1  # jamais deux fois le même geste de suite
			play_fidget(id)
	elif not allowed:
		_still = 0.0
	if _fidget < 0:
		return
	_fidget_t += delta
	if not allowed:
		_fidget_w = AnimMath.damp(_fidget_w, 0.0, 10.0, delta)
	if _fidget_t >= FIDGET_LENGTHS[_fidget] or _fidget_w < 0.02:
		_last_fidget = _fidget
		_fidget = -1
		_still = 0.0
		_next_fidget = _rng.randf_range(6.0, 10.0)
		return
	_fidget_pose(_fidget, _fidget_t, _fidget_w)


func _fidget_pose(id: int, t: float, w: float) -> void:
	var e: float = AnimMath.envelope(t, FIDGET_LENGTHS[id], 0.5, 0.55) * w
	match id:
		0:  # regarde sa montre
			_set_hand(0, Vector3(-0.06, 0.36, -0.34), e, false, Vector3(-1.0, -0.4, 0.3), WATCH_TWIST)
			_o_head += Vector3(-0.42 - 0.07 * AnimMath.bump(t, 1.3, 1.75), 0.16, 0.05) * e
			_o_upper += Vector3(-0.04, 0.1, 0.0) * e
		1:  # se gratte la barbe, pensif
			var s: float = AnimMath.ramp(t, 0.6, 0.8) * (1.0 - AnimMath.ramp(t, 1.9, 2.1))
			var jitter := Vector3(sin(t * 27.0) * 0.012, sin(t * 19.0) * 0.01, 0.0) * s
			_set_hand(1, Vector3(0.01, 0.05, -0.19) + jitter, e, true, Vector3(0.7, -0.7, 0.4), 0.0)
			_o_head += Vector3(0.12, -0.12, 0.08) * e
			_o_upper.y -= 0.05 * e
		2:  # ajuste son chapeau
			var tug: float = AnimMath.bump(t, 0.75, 1.25)
			_set_hand(1, Vector3(0.14, 0.27, -0.19) + Vector3(0.0, -0.025, -0.02) * tug, e, true,
				Vector3(1.0, 0.4, 0.0), 0.0)
			_o_head += Vector3(-0.12 * tug - 0.03, 0.0, -0.06) * e
		3:  # main en visière, scrute l'horizon d'un côté puis de l'autre
			var yaw: float = 0.7 * AnimMath.ramp(t, 0.45, 1.25) - 1.25 * AnimMath.ramp(t, 1.75, 2.7) \
				+ 0.55 * AnimMath.ramp(t, 3.0, 3.6)
			_set_hand(1, Vector3(0.17, 0.21, -0.24), e, true, Vector3(1.0, -0.5, 0.0), 0.0)
			_o_head += Vector3(0.07, yaw * 0.75, 0.0) * e
			_o_upper.y += yaw * 0.3 * e
		4:  # s'étire, bras au ciel
			var es: float = AnimMath.envelope(t, FIDGET_LENGTHS[id], 0.8, 0.9) * w
			for i in 2:
				var sx: float = -1.0 if i == 0 else 1.0
				_set_hand(i, Vector3(sx * 0.14, 1.2, 0.0), es, false, Vector3(sx, 0.0, 0.6), 0.0)
			_o_upper.x += 0.16 * es
			_o_head.x += 0.3 * es
			_o_pelvis.z -= 0.03 * es
		5:  # mains sur les hanches, tape du pied
			for i in 2:
				var sx: float = -1.0 if i == 0 else 1.0
				_set_hand(i, Vector3(sx * 0.225, 0.1, 0.0), e, false, Vector3(sx, 0.1, 0.5), 0.0)
			var taps: float = AnimMath.ramp(t, 0.6, 0.75) * (1.0 - AnimMath.ramp(t, 2.2, 2.4))
			_o_foot_pitch[1] += 0.32 * maxf(0.0, sin(TAU * (t - 0.6) * 2.0)) * taps * e
			_o_head += Vector3(0.03, 0.22 * AnimMath.ramp(t, 0.5, 1.0), 0.06) * e
			_o_upper.y += 0.06 * e


# --- Inspection : chorégraphie ---------------------------------------------------

const P_LOW := Vector3(0.42, 0.22, -0.45)
const P_UP := Vector3(0.27, 0.45, -0.3)
const P_ADMIRE := Vector3(0.18, 0.33, -0.36)
const P_UP2 := Vector3(0.28, 0.38, -0.25)


func _update_inspect(delta: float) -> void:
	if _inspect_t < 0.0:
		_inspect_w = 0.0
		return
	if _inspect_cancel:
		_inspect_w = AnimMath.damp(_inspect_w, 0.0, 9.0, delta)
		if _inspect_w < 0.02:
			_inspect_t = -1.0
			_inspect_w = 0.0
			return
	else:
		var prev: float = _inspect_t
		_inspect_t += delta
		_inspect_w = minf(1.0, _inspect_w + delta / 0.2)
		_inspect_sounds(prev, _inspect_t)
		if _inspect_t >= INSPECT_DURATION:
			_inspect_t = -1.0
			_inspect_w = 0.0
			return
	_inspect_pose(_inspect_t, _inspect_w)


## 0–0,85 s : dégaine dans le dos · 0,9–1,7 : moulinet de la canne repliée, lancée en l'air et rattrapée ·
## 1,7–2,3 : coup de poignet, les brins jaillissent un à un, le scion vibre · 2,35–3,5 : la présente à deux mains,
## vise le long du blank, la fait rouler · 3,4–3,7 : regard caméra et hochement de tête ·
## 3,55–4,05 : replie les brins · 4,05–4,9 : petit tour et rengaine dans le dos.
func _inspect_pose(t: float, w: float) -> void:
	var p_back: Vector3 = _rod_back * ROD_HOLD
	var b_back: Basis = _rod_back.basis
	var b_low := Basis.from_euler(Vector3(-0.45, 0.0, -0.3))
	var b_up := Basis.from_euler(Vector3(-0.3, 0.0, -0.2))
	var b_admire: Basis = AnimMath.aim_y(Vector3(-0.82, 0.22, -0.52), Vector3.DOWN)

	var k: float = AnimMath.ramp(t, 0.38, 0.85)
	var pos: Vector3 = p_back.lerp(P_LOW, k) + Vector3(0.32, 0.06, 0.0) * sin(PI * k)
	var b: Basis = b_back.slerp(b_low, k)
	k = AnimMath.ramp(t, 1.7, 2.1)
	pos = pos.lerp(P_UP, k)
	b = b.slerp(b_up, k)
	k = AnimMath.ramp(t, 2.35, 2.8)
	pos = pos.lerp(P_ADMIRE, k)
	b = b.slerp(b_admire, k)
	b = b * Basis(Vector3.UP, TAU * AnimMath.ramp(t, 2.75, 3.45))  # la fait rouler entre ses doigts
	k = AnimMath.ramp(t, 3.55, 3.95)
	pos = pos.lerp(P_UP2, k)
	b = b.slerp(b_up, k)
	k = AnimMath.ramp(t, 4.05, 4.75)
	pos = pos.lerp(p_back, k) + Vector3(0.32, 0.1, 0.0) * sin(PI * k)
	b = b.slerp(b_back, k)
	# Rotations autour du point tenu : moulinet (deux tours, devant lui et loin du visage), coup de poignet.
	b = Basis(Vector3(-0.35, 0.0, 1.0).normalized(), -2.0 * TAU * AnimMath.ramp(t, 0.9, 1.68)) * b
	b = Basis(Vector3.RIGHT, -0.35 * AnimMath.bump(t, 1.92, 2.12)) * b
	b = b.orthonormalized()

	# Pendant le moulinet, la main tient la canne en son milieu ; elle la lance un peu en l'air.
	var hold_y: float = ROD_HOLD.y + 0.27 * (AnimMath.ramp(t, 0.82, 0.92) - AnimMath.ramp(t, 1.66, 1.76))
	var toss := Vector3(0.0, 0.45 * AnimMath.bump(t, 1.12, 1.44), 0.0)
	_ins_rod_xf = Transform3D(b, pos + toss - b * Vector3(0.0, hold_y, ROD_HOLD.z))
	# Correction anti-traversée active hors des instants où la canne est posée dans le dos.
	_ins_push_w = AnimMath.ramp(t, 0.42, 0.65) * (1.0 - AnimMath.ramp(t, 4.5, 4.72))

	for i in _ins_ext.size():
		var x: float = t - (1.98 + float(i - 1) * 0.055)
		var e: float = 0.0 if x <= 0.0 or i == 0 else 1.0 - exp(-x * 16.0) * cos(x * 20.0)
		var t_in: float = 3.72 + float(4 - i) * 0.05
		_ins_ext[i] = clampf(e * (1.0 - AnimMath.ramp(t, t_in, t_in + 0.07)), 0.0, 1.06)
	var xw: float = t - 2.2
	_ins_wobble = 0.0 if xw <= 0.0 else 0.5 * exp(-xw * 3.0) * sin(xw * 22.0)

	var hand: Vector3 = pos + Vector3(0.0, 0.1 * AnimMath.bump(t, 1.02, 1.22) - 0.04 * AnimMath.bump(t, 1.38, 1.55), 0.0)
	var rw: float = AnimMath.ramp(t, 0.0, 0.32) * (1.0 - AnimMath.ramp(t, 4.62, 4.88))
	_set_hand(1, hand, rw * w, false, Vector3(1.0, -0.4, 0.7), 0.0)
	var lw: float = AnimMath.ramp(t, 2.45, 2.75) * (1.0 - AnimMath.ramp(t, 3.5, 3.72))
	_set_hand(0, pos + b * Vector3(0.0, 0.36, 0.0), lw * w, false, Vector3(-0.9, -0.6, 0.5), 0.0)

	var look := Vector3(-0.25, -0.35, 0.0) * AnimMath.bump(t, 0.05, 0.9)
	look += Vector3(-0.12, -0.3, 0.0) * AnimMath.ramp(t, 0.8, 1.0) * (1.0 - AnimMath.ramp(t, 1.6, 1.8))
	look += Vector3(0.28, -0.22, 0.0) * AnimMath.ramp(t, 1.85, 2.15) * (1.0 - AnimMath.ramp(t, 2.4, 2.7))
	look += Vector3(0.0, 0.5, 0.05) * AnimMath.ramp(t, 2.5, 2.85) * (1.0 - AnimMath.ramp(t, 3.15, 3.4))
	look += Vector3(-0.06, -0.3, 0.0) * AnimMath.ramp(t, 3.2, 3.4) * (1.0 - AnimMath.ramp(t, 3.9, 4.2))
	look.x -= 0.18 * AnimMath.bump(t, 3.42, 3.68)
	_o_head += look * w
	var present: float = AnimMath.ramp(t, 2.4, 2.8) * (1.0 - AnimMath.ramp(t, 3.5, 3.9))
	_o_upper += (Vector3(0.0, -0.25, 0.0) * AnimMath.bump(t, 0.05, 0.85) + Vector3(0.04, 0.14, 0.0) * present) * w
	_o_pelvis.x -= 0.02 * present * w


func _inspect_sounds(a: float, b: float) -> void:
	var cues: Array = [[0.42, &"lancer", -9.0, 1.0], [1.0, &"lancer", -11.0, 1.35], [1.25, &"lancer", -10.0, 1.5],
		[1.5, &"lancer", -11.0, 1.35], [1.93, &"ferrage", -5.0, 1.1], [4.3, &"lancer", -10.0, 1.2],
		[4.78, &"clac", -6.0, 0.7]]
	for i in range(1, 5):
		cues.append([1.98 + float(i - 1) * 0.055, &"clac", -4.0, 0.95 + 0.1 * float(i)])
		cues.append([3.72 + float(4 - i) * 0.05, &"clac", -8.0, 1.3 - 0.08 * float(4 - i)])
	for cue: Array in cues:
		if a < float(cue[0]) and b >= float(cue[0]):
			AudioManager.play(cue[1], float(cue[2]), 0.03, float(cue[3]))


func _node(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _add_mesh(parent: Node3D, b: LowPolyMesh) -> MeshInstance3D:
	triangle_count += b.triangle_count
	return LowPolyShapes.make_instance(parent, b.commit(LowPolyShapes.MATTE))
