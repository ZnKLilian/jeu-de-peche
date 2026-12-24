class_name Fisher
extends Node3D
## Vieux pêcheur de nuit articulé : assis au bord du ponton, debout, en marche.
## Pull de laine, veste cirée, écharpe, bottes de caoutchouc, mitaines, chapeau de feutre à mouches, lanterne au dos.
## Origine : sous les pieds quand il est debout, au bord des planches quand il est assis. Regarde vers -Z.

const SEAT_PELVIS_Y: float = 0.14
const STAND_PELVIS_Y: float = 0.975
## Genoux légèrement fléchis au repos : jamais de jambe raide.
const STAND_SOFT: float = 0.02
const THIGH: float = 0.43
const SHIN: float = 0.43
const UPPER_ARM: float = 0.29
## Coude → poignet, puis poignet → creux de la paume.
const FOREARM: float = 0.245
const PALM: float = 0.05
const SHOULDER := Vector3(0.214, 0.5, -0.04)
## Creux de la main refermée (repère du poignet ; x est à multiplier par -côté).
const GRIP := Vector3(0.044, -0.078, 0.0)
## Hauteur de la cheville au-dessus de la semelle, et appuis de la pointe et du talon (repère du pied).
const ANKLE_H: float = 0.095
const TOE_Z: float = -0.2
const HEEL_Z: float = 0.07
## Vitesses de référence (m/s) : marche et course du joueur.
const WALK_REF: float = 2.3
const RUN_REF: float = 5.0
## Longueur d'un cycle de deux pas en marche (unités locales) ; en course elle découle de la cadence.
const C_WALK: float = 1.45
## Où la main droite tient la canne (repère de la canne).
const ROD_HOLD := Vector3(0.0, -0.05, 0.035)
## Centre du moulinet (repère de la canne).
const REEL_CENTER := Vector3(0.0, -0.075, -0.13)
const ROD_SECTIONS: int = 5
const INSPECT_DURATION: float = 4.9
## Gestes d'attente : montre, barbe, chapeau, visière, étirement, pied qui tape.
const FIDGET_LENGTHS: Array[float] = [2.8, 2.6, 2.2, 3.8, 3.8, 3.0]
const WATCH_TWIST: float = 0.0
## Part de la rotation du bras suivie par l'épaulette de la veste.
const CAP_FOLLOW: float = 0.7
## Lanterne accrochée au dos : intensité moyenne (elle vacille autour).
const LANTERN_ENERGY: float = 0.5

## Foulée de course (un cycle = deux pas, 0 = pose du pied). Part du cycle passée au sol, puis trajectoire de la
## cheville en l'air : (instant, avance, hauteur), calquée sur une vraie foulée : talon vers la fesse, genou qui
## passe devant, pied qui recule déjà quand il se pose.
const RUN_BETA: float = 0.25
const RUN_FRONT: float = 0.28
const RUN_SWING: PackedVector3Array = [Vector3(0.14, -0.6, 0.34), Vector3(0.33, -0.42, 0.42), Vector3(0.52, 0.0, 0.35),
	Vector3(0.7, 0.33, 0.3), Vector3(0.86, 0.39, 0.2)]
## Inclinaison du pied en l'air : (instant, angle).
const RUN_PITCH: PackedVector2Array = [Vector2(0.0, -0.95), Vector2(0.18, -1.25), Vector2(0.42, -0.85), Vector2(0.65, -0.25),
	Vector2(0.86, 0.12), Vector2(1.0, 0.06)]
const RUN_PELVIS_Y: float = 0.93
const RUN_BOUNCE: float = 0.034

## Expressions : sourcils levés, sourcils penchés (+ triste, - sévère), yeux ouverts, sourire, bouche ouverte.
const EXPRESSIONS := {
	&"neutre": [0.15, -0.2, 1.0, 0.4, 0.0], &"joie": [0.9, 0.15, 0.72, 1.0, 0.75],
	&"surprise": [1.3, 0.25, 1.3, 0.1, 0.9], &"effort": [-0.7, -0.8, 0.62, -0.35, 0.2],
	&"depit": [0.5, 1.0, 0.8, -0.8, 0.0], &"attention": [-0.25, -0.3, 0.85, 0.0, 0.0],
	&"reflexion": [0.5, -0.2, 0.8, -0.1, 0.0], &"aise": [0.4, 0.2, 0.15, 0.7, 0.3],
}
const FIDGET_EXPRESSIONS: Array[StringName] = [&"attention", &"reflexion", &"neutre", &"attention", &"aise", &"attention"]
const REACTION_LENGTHS := {&"brandir": 1.9, &"epaules": 1.7, &"hourra": 1.6}
## Rayons des points témoins du bras (voir _arm_points).
## Manches de laine : l'avant-bras est plus épais qu'à l'époque des manches courtes.
const ARM_RADII: Array[float] = [0.058, 0.056, 0.05, 0.046, 0.045, 0.042, 0.032]

@export var figure_scale: float = 0.9
@export var rod_angle_deg: float = 55.0
@export var rod_length: float = 3.2

## 0 = assis au bord du ponton, 1 = debout.
var pose: float = 0.0
## 0 = canne en main, 1 = canne repliée dans le dos.
var rod_stow: float = 0.0
## Course ninja (0 à 1) : buste penché, bras tendus vers l'arrière. Sans effet hors de la course.
var ninja: float = 0.0
## Gestes d'attente autorisés (balade) ; la locomotion, elle, se déduit seule du déplacement.
var fidgets_enabled: bool = false
## Hauteur du sol en (x, z) monde : les pieds suivent le relief.
var ground_sampler: Callable
## Rebond vertical du bassin (mètres), pour la caméra à la 1re personne.
var body_bob: float = 0.0
## Inclinaison ajoutée à la canne en main (radians) : négatif = relevée vers l'arrière, positif = vers l'eau.
var rod_swing: float = 0.0
## Vitesse de rotation de la manivelle (tours par seconde) pendant le moulinage.
var reel_speed: float = 0.0
## Flexion de la canne (0 = droite, 1 = pliée au maximum) pendant le combat.
var rod_bend: float = 0.0
var rod_tip: Marker3D
var triangle_count: int = 0

var _model: FisherModel
var _pelvis: Node3D
var _upper: Node3D
var _head: Node3D
var _rod: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _wrists: Array[Node3D] = []
var _hands: Array[Dictionary] = []
var _caps: Array[Node3D] = []
var _flaps: Array[Node3D] = []
var _flap_rest: Array[Transform3D] = []
var _flap_sp: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _crank: Node3D
var _crank_angle: float = 0.0
var _rod_hand: Transform3D
var _rod_back: Transform3D
var _sections: Array[Node3D] = []
var _section_out: Array[float] = []
var _gear: Dictionary = {}
var _gear_parts: Dictionary = {}
var _clover: MeshInstance3D
var _ankles: Array[Node3D] = []
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()

## Un pied vient de se poser. `run` : 0 en marche, 1 en course ; `strength` : amplitude du pas.
signal footstep(run: float, strength: float)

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
var _ninja: float = 0.0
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
var _face: Dictionary = {}
var _expr: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 1.0, 0.15, 0.0])
var _expr_name: StringName = &"neutre"
var _expr_left: float = 0.0
var _expr_hint: StringName = &""
var _hat: Node3D
## Chapeau bougé par la main qui l'ajuste.
var _hat_push: Vector2 = Vector2.ZERO
var _life: FisherLife
var _lantern_hook: Node3D
var _scarf: Array[Node3D] = []
var _lantern: OmniLight3D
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

# Prises : la main se referme sur un axe (canne, poisson) au lieu de viser un point.
var _g_w: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _g_point: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _g_axis: PackedVector3Array = PackedVector3Array([Vector3.UP, Vector3.UP])
var _g_pole: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _o_curl: PackedFloat32Array = PackedFloat32Array([-1.0, -1.0])
var _o_shrug: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _curl: PackedFloat32Array = PackedFloat32Array([0.3, 0.3])
## Direction du coude à l'image précédente : le coude glisse vers sa position voulue au lieu de se retourner.
var _elbow_dir: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _swivel: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
## Bras levé (0 à 1), poignets relâchés (tangage), et poignet voulu par un geste.
var _raise: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
## Le corps accompagne les gestes : buste penché de côté, élan du lancer (ressorts).
var _reach_sp: Vector2 = Vector2.ZERO
var _cast_sp: Vector2 = Vector2.ZERO
var _wrist_sp: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _o_wrist: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _pelvis_y: float = STAND_PELVIS_Y - STAND_SOFT
var _pelvis_vy: float = 0.0

# Réactions (brandir la prise, hausser les épaules, lever le poing).
var _reaction: StringName = &""
var _reaction_t: float = 0.0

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
var _ins_push: Vector3 = Vector3.ZERO

# Volumes de collision du corps (repère du buste), recalculés à chaque image :
# [0, centre, demi-axes, base] pour un ellipsoïde, [1, a, b, rayon] pour une capsule, [2] pour le buste habillé.
var _proxies: Array = []


func _ready() -> void:
	scale = Vector3.ONE * figure_scale
	_rng.randomize()
	_life = FisherLife.new(_rng.randi())
	_model = FisherModel.new(self)
	_build_legs()
	_build_torso()
	_build_arms()
	_build_head()
	triangle_count += _model.triangle_count
	_model.apply_quality()
	EventBus.graphics_changed.connect(_model.apply_quality)

	_build_rod()
	_apply_pose(0.0)


## Bassin et jambes : hanche → genou → botte, chaque segment orienté vers -Y ; le pied s'articule à la cheville.
func _build_legs() -> void:
	_pelvis = _node(self, Vector3(0.0, SEAT_PELVIS_Y, 0.02))
	_model.bind(&"bassin", _pelvis)
	for sx: float in [-1.0, 1.0]:
		var side: String = "_g" if sx < 0.0 else "_d"
		var hip: Node3D = _node(_pelvis, Vector3(sx * 0.1, -0.02, 0.0))
		_model.bind(StringName("cuisse" + side), hip)
		_model.bind_half(StringName("hanche_mi" + side), hip)
		var knee: Node3D = _node(hip, Vector3(0.0, -THIGH, 0.0))
		_model.bind(StringName("tibia" + side), knee)
		_model.bind_half(StringName("genou_mi" + side), knee)
		var ankle: Node3D = _node(knee, Vector3(0.0, -SHIN, 0.0))
		_model.bind(StringName("pied" + side), ankle)
		_hips.append(hip)
		_knees.append(knee)
		_ankles.append(ankle)


## Buste d'un bloc (pull, dos de la veste, écharpe, ceinture et ce qui y pend), plus les deux pans mobiles.
func _build_torso() -> void:
	_upper = _node(_pelvis, Vector3.ZERO)
	_model.bind(&"buste", _upper)
	for sx: float in [-1.0, 1.0]:
		var rest: Transform3D = FisherBody.flap_hinge(sx)
		var flap: Node3D = _node(_upper, rest.origin)
		flap.transform = rest
		_model.bind(&"pan_g" if sx < 0.0 else &"pan_d", flap, rest.affine_inverse())
		_flaps.append(flap)
		_flap_rest.append(rest)
	# Écharpe : les deux pans pendent sous le nœud, en deux morceaux.
	_scarf = [_node(_upper, FisherLife.SCARF_TOP)]
	_scarf.append(_node(_scarf[0], FisherLife.SCARF_MIDDLE - FisherLife.SCARF_TOP))
	_model.bind(&"echarpe_1", _scarf[0])
	_model.bind(&"echarpe_2", _scarf[1])
	# Lanterne de poche pendue au dos de la ceinture : la seule lumière qu'il emporte.
	_lantern_hook = _node(_upper, FisherLife.LANTERN_HOOK)
	_model.bind(&"lanterne", _lantern_hook)
	var pal: Palette = Palette.get_default()
	var glass: MeshInstance3D = _model.part(FisherModel.GLASS)
	glass.name = "Lanterne"
	glass.material_override = PondDecor.glow_material(pal)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern = OmniLight3D.new()
	_lantern.position = Vector3(0.0, -0.09, 0.0)
	_lantern.light_color = pal.folk_flame
	_lantern.light_energy = LANTERN_ENERGY
	_lantern.omni_range = 3.4
	_lantern.omni_attenuation = 1.4
	_lantern.light_specular = 0.0
	_lantern.shadow_enabled = false
	_lantern.distance_fade_enabled = true
	_lantern.distance_fade_begin = 45.0
	_lantern.distance_fade_length = 10.0
	_lantern_hook.add_child(_lantern)
	LightHalo.attach(_lantern, 0.3, 0.7)


## Bras : épaule → coude → main articulée. L'épaulette de la veste ne suit le bras qu'en partie.
func _build_arms() -> void:
	for sx: float in [-1.0, 1.0]:
		var side: String = "_g" if sx < 0.0 else "_d"
		var shoulder: Node3D = _node(_upper, Vector3(sx * SHOULDER.x, SHOULDER.y, SHOULDER.z))
		_model.bind(StringName("epaule" + side), shoulder)
		var cap: Node3D = _node(_upper, shoulder.position)
		_model.bind(StringName("epaulette" + side), cap)
		_caps.append(cap)
		var elbow: Node3D = _node(shoulder, Vector3(0.0, -UPPER_ARM, 0.0))
		_model.bind(StringName("coude" + side), elbow)
		_model.bind_half(StringName("coude_mi" + side), elbow)
		var wrist: Node3D = _node(elbow, Vector3(0.0, -FOREARM, 0.0))
		_model.bind(StringName("main" + side), wrist)
		_shoulders.append(shoulder)
		_elbows.append(elbow)
		_wrists.append(wrist)
		_hands.append(FisherBody.build_hand(wrist, sx, _model))


## Tête, visage mobile, et chapeau à part : il bouge un peu en retard sur la tête.
func _build_head() -> void:
	_head = _node(_upper, Vector3(0.0, 0.6, -0.06))
	_model.bind(&"tete", _head)
	_face = FisherBody.build_face(_head, _model)
	_hat = _node(_head, FisherBody.HAT)
	_model.bind(&"chapeau", _hat)


## Canne télescopique : poignée en liège, porte-moulinet, moulinet, et cinq brins qui coulissent
## les uns dans les autres quand on la range dans le dos.
func _build_rod() -> void:
	_rod_hand = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(rod_angle_deg)), Vector3(0.03, 0.33, -0.47))
	_rod_back = Transform3D(Basis.from_euler(Vector3(0.18, 0.0, 0.42)) * Basis(Vector3.UP, PI), Vector3(0.05, 0.3, 0.21))
	_rod = _node(_upper, Vector3.ZERO)
	# Manivelle à gauche, sur un axe qui tourne pendant le moulinage.
	_crank = _node(_rod, REEL_CENTER)
	var start: float = 0.1
	_sections.clear()
	_section_out.clear()
	for i in ROD_SECTIONS:
		var sec: Node3D = _node(_rod, Vector3(0.0, start + i * (_section_length() - 0.04), 0.0))
		_sections.append(sec)
		_section_out.append(sec.position.y)
	rod_tip = Marker3D.new()
	rod_tip.position = Vector3(0.0, _section_length(), 0.0)
	_sections[-1].add_child(rod_tip)
	_dress_rod()


func _section_length() -> float:
	return (rod_length - 0.1) / float(ROD_SECTIONS) + 0.04


## Change l'allure du matériel (voir GearLook) sans toucher aux articulations : { id d'amélioration : 0 à 4 }.
func set_gear(tiers: Dictionary) -> void:
	if tiers == _gear:
		return
	_gear = tiers.duplicate()
	_dress_rod()
	var luck: int = int(_gear.get(&"chance", 0))
	if _clover == null:
		_clover = MeshInstance3D.new()
		_clover.position = Vector3(-0.121, 0.055, -0.03)
		_clover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hat.add_child(_clover)
	_clover.visible = luck > 0
	if luck > 0:
		_clover.mesh = GearLook.clover(Palette.get_default(), luck)


## Maillage d'une pièce de la canne : créé la première fois, remplacé ensuite.
func _gear_mesh(key: String, parent: Node3D, b: SmoothMesh) -> void:
	if _gear_parts.has(key):
		(_gear_parts[key] as MeshInstance3D).mesh = b.commit()
		return
	triangle_count += b.triangle_count
	var mi: MeshInstance3D = LowPolyShapes.make_instance(parent, b.commit())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gear_parts[key] = mi


## La canne disparaît du cadre pendant qu'on présente la prise.
func show_rod(on: bool) -> void:
	_rod.visible = on


func _dress_rod() -> void:
	var pal: Palette = Palette.get_default()
	var look: Dictionary = GearLook.rod(pal, int(_gear.get(&"canne", 0)))
	var reel_tier: int = int(_gear.get(&"moulinet", 0))
	var reel: Dictionary = GearLook.reel(pal, reel_tier)
	var thread: Color = GearLook.line(pal, int(_gear.get(&"ligne", 0)))
	# Métal patiné, accordé aux matières usées du pêcheur.
	var reel_body: Color = (reel["body"] as Color).darkened(0.18)
	var reel_metal: Color = (reel["metal"] as Color).darkened(0.3)
	var cork: Color = pal.sand.darkened(0.12)
	var metal: Color = (look["metal"] as Color).darkened(0.3)
	var dark: Color = pal.text
	var blank: Color = look["blank"]
	var wrap: Color = look["wrap"]
	const M := SmoothMesh.Matter
	var base := SmoothMesh.new()
	# Talon de caoutchouc, liège tourné en trois bagues usées, porte-moulinet de métal et avant-poignée.
	base.lathe(PackedVector2Array([Vector2(0.0, -0.335), Vector2(0.024, -0.333), Vector2(0.034, -0.322), Vector2(0.037, -0.300), Vector2(0.0365, -0.288)]),
		18, dark, M.FLESH, Transform3D.IDENTITY, 2)
	base.lathe(PackedVector2Array([Vector2(0.0365, -0.288), Vector2(0.0385, -0.262), Vector2(0.0378, -0.236), Vector2(0.0360, -0.232), Vector2(0.0378,
		-0.228),
		Vector2(0.0374, -0.200), Vector2(0.0352, -0.176), Vector2(0.0338, -0.172), Vector2(0.0346, -0.168), Vector2(0.0318, -0.138), Vector2(0.0305,
			-0.120)]),
		18, cork, M.CORK, Transform3D.IDENTITY, 2)
	base.lathe(PackedVector2Array([Vector2(0.0330, -0.122), Vector2(0.0335, -0.112), Vector2(0.0300, -0.106), Vector2(0.0275, -0.100)]), 18, metal, M.METAL)
	base.lathe(PackedVector2Array([Vector2(0.0275, -0.100), Vector2(0.0270, -0.036)]), 18, dark, M.PAINT)
	for i in 5:  # pas de vis
		base.lathe(PackedVector2Array([Vector2(0.0272, -0.040 + 0.0032 * i), Vector2(0.0290, -0.0384 + 0.0032 * i), Vector2(0.0272,
			-0.0368 + 0.0032 * i)]), 18, metal, M.METAL)
	base.lathe(PackedVector2Array([Vector2(0.0300, -0.024), Vector2(0.0330, -0.020), Vector2(0.0330, -0.013), Vector2(0.0310, -0.010)]), 18, metal, M.METAL)
	base.lathe(PackedVector2Array([Vector2(0.0310, -0.010), Vector2(0.0322, 0.020), Vector2(0.0312, 0.060), Vector2(0.0280, 0.092), Vector2(0.0255, 0.100)]),
		18, cork, M.CORK, Transform3D.IDENTITY, 3)
	base.lathe(PackedVector2Array([Vector2(0.0262, 0.099), Vector2(0.0262, 0.114), Vector2(0.0232, 0.122)]), 18, wrap, M.THREAD)
	# Moulinet sous la canne (côté -Z) : pied, carter, bobine garnie de fil, pick-up et frein.
	var reel_c: Vector3 = REEL_CENTER
	base.tube(SmoothMesh.curve(PackedVector3Array([Vector3(0.0, -0.066, -0.026), Vector3(0.0, -0.070, -0.058), Vector3(0.0, -0.078, -0.098)]), 4),
		PackedFloat32Array([0.0165, 0.0105, 0.0150]), 12, reel_body, M.PAINT)
	base.tube(PackedVector3Array([Vector3(0.0, -0.108, -0.0285), Vector3(0.0, -0.066, -0.0300), Vector3(0.0, -0.030, -0.0285)]),
		PackedFloat32Array([0.0045, 0.0085, 0.0045]), 10, reel_metal, M.METAL)
	base.blob(reel_c + Vector3(0.0, -0.006, 0.0), Vector3(0.036, 0.052, 0.042), reel_body, M.PAINT, 14)
	base.lathe(PackedVector2Array([Vector2(0.018, -0.006), Vector2(0.026, 0.0), Vector2(0.026, 0.004), Vector2(0.0, 0.006)]), 16, reel_metal, M.METAL,
		Transform3D(LowPolyShapes.basis_from_y(Vector3.RIGHT), reel_c + Vector3(0.030, -0.004, 0.0)))
	var spool := Transform3D(Basis.IDENTITY, reel_c + Vector3(0.0, 0.045, 0.0))
	base.lathe(PackedVector2Array([Vector2(0.0, -0.026), Vector2(0.040, -0.024), Vector2(0.0455, -0.016), Vector2(0.0455, 0.000), Vector2(0.0415,
		0.004)]), 20, reel_metal, M.METAL, spool, 2)
	base.lathe(PackedVector2Array([Vector2(0.0385, 0.004), Vector2(0.0405, 0.012), Vector2(0.0405, 0.032), Vector2(0.0385, 0.038)]), 20, thread,
		M.THREAD, spool)
	base.lathe(PackedVector2Array([Vector2(0.0395, 0.037), Vector2(0.0450, 0.040), Vector2(0.0450, 0.046), Vector2(0.0300, 0.052), Vector2(0.0190,
		0.053)]), 20, reel_metal, M.METAL, spool)
	base.lathe(PackedVector2Array([Vector2(0.0190, 0.053), Vector2(0.0185, 0.063), Vector2(0.0120, 0.067), Vector2(0.0, 0.068)]), 14, reel["knob"],
		M.PAINT, spool)
	base.tube(SmoothMesh.curve(PackedVector3Array([reel_c + Vector3(0.048, 0.036, 0.0), reel_c + Vector3(0.052, 0.074, 0.018), reel_c + Vector3(0.030,
		0.104, 0.040),
		reel_c + Vector3(-0.008, 0.106, 0.050), reel_c + Vector3(-0.040, 0.078, 0.034), reel_c + Vector3(-0.047, 0.040, 0.0)]), 4),
			PackedFloat32Array([0.0026]), 7, reel_metal, M.METAL)
	base.blob(reel_c + Vector3(0.048, 0.036, 0.0), Vector3(0.0075, 0.009, 0.009), reel_metal, M.METAL, 7)
	base.blob(reel_c + Vector3(-0.047, 0.040, 0.0), Vector3(0.0065, 0.008, 0.008), reel_metal, M.METAL, 7)
	_gear_mesh("base", _rod, base)
	# Manivelle : simple, puis double à partir de la troisième allure.
	var crank := SmoothMesh.new()
	crank.limb(Vector3(-0.030, 0.0, 0.0), Vector3(-0.082, 0.0, 0.0), 0.0085, 0.0070, 12, reel_metal, M.METAL)
	crank.blob(Vector3(-0.082, 0.0, 0.0), Vector3(0.0080, 0.0110, 0.0110), reel_metal, M.METAL, 8)
	for side: float in ([-1.0, 1.0] if reel_tier >= 2 else [-1.0]):
		crank.tube(SmoothMesh.curve(PackedVector3Array([Vector3(-0.082, 0.0, 0.0), Vector3(-0.087, 0.026 * side, 0.0), Vector3(-0.083, 0.050 * side,
			0.0)]), 4),
			PackedFloat32Array([0.0072, 0.0056, 0.0060]), 10, reel_metal, M.METAL)
		crank.lathe(PackedVector2Array([Vector2(0.0050, 0.0), Vector2(0.0110, 0.004), Vector2(0.0145, 0.014), Vector2(0.0135, 0.026), Vector2(0.0085,
			0.033), Vector2(0.0, 0.034)]),
			14, reel["knob"], M.CORK if reel_tier <= 1 else M.PAINT, Transform3D(LowPolyShapes.basis_from_y(Vector3.LEFT), Vector3(-0.083, 0.050 * side,
				0.0)), 2)
	_gear_mesh("crank", _crank, crank)

	var count: int = ROD_SECTIONS
	var seg: float = _section_length()
	var r_base: float = 0.023
	var r_tip: float = 0.007
	for i in count:
		var t0: float = float(i) / float(count)
		var t1: float = float(i + 1) / float(count)
		var r0: float = lerpf(r_base, r_tip, t0)
		var r1: float = lerpf(r_base, r_tip, t1)
		var m := SmoothMesh.new()
		m.limb(Vector3.ZERO, Vector3(0.0, seg, 0.0), r0, r1, 11, blank, M.PAINT)
		if i < count - 1:  # virole
			m.lathe(PackedVector2Array([Vector2(r1 + 0.0008, seg - 0.056), Vector2(r1 + 0.0040, seg - 0.052), Vector2(r1 + 0.0036, seg - 0.030),
				Vector2(r1 + 0.0044, seg - 0.026), Vector2(r1 + 0.0036, seg - 0.022), Vector2(r1 + 0.0040, seg - 0.004), Vector2(r1 + 0.0008, seg)]), 14, metal,
					M.METAL)
		# Anneau guide-fil (côté moulinet) sur ses deux pattes, avec ses ligatures.
		var gy: float = seg - 0.12 if i < count - 1 else seg - 0.012
		var gr: float = lerpf(0.026, 0.011, t0)
		var stand: float = r1 + lerpf(0.050, 0.020, t0)
		var foot: float = lerpf(0.034, 0.016, t0)
		for s2: float in [-1.0, 1.0]:
			var y0: float = gy + foot * s2
			if y0 + foot * 0.4 < seg:
				m.lathe(PackedVector2Array([Vector2(r1 + 0.0010, y0 - foot * 0.42), Vector2(r1 + 0.0034, y0 - foot * 0.32), Vector2(r1 + 0.0034,
					y0 + foot * 0.32),
					Vector2(r1 + 0.0010, y0 + foot * 0.42)]), 11, wrap, M.THREAD)
			m.tube(SmoothMesh.curve(PackedVector3Array([Vector3(0.0, minf(y0, seg - 0.004), -r1), Vector3(0.0, gy + foot * 0.45 * s2,
				-r1 - (stand - r1) * 0.45),
				Vector3(gr * 0.45 * s2, gy, -stand)]), 3), PackedFloat32Array([0.0030, 0.0022]), 5, metal, M.METAL)
		var guide := PackedVector3Array()
		for q in 12:
			guide.append(Vector3(cos(TAU * q / 12.0) * gr, gy, -stand - gr * 0.85 + sin(TAU * q / 12.0) * gr))
		m.tube(guide, PackedFloat32Array([lerpf(0.0036, 0.0022, t0)]), 6, metal, M.METAL, true)
		_gear_mesh("brin%d" % i, _sections[i], m)


## Place le pêcheur en conservant son échelle de figurine.
func place(xform: Transform3D) -> void:
	global_transform = xform.orthonormalized().scaled_local(Vector3.ONE * figure_scale)
	_has_prev = false


## Position d'une main dans le monde (0 = gauche, 1 = droite).
func hand_position(i: int) -> Vector3:
	return _wrists[i].global_transform * Vector3(0.0, -0.06, 0.0)


func set_head_visible(on: bool) -> void:
	_head.visible = on
	_model.show_head(on)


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
	_ins_push = Vector3.ZERO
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
	if _lantern != null:
		_lantern.light_energy = LANTERN_ENERGY * (0.86 + 0.09 * sin(_time * 7.3) + 0.05 * sin(_time * 17.9 + 1.3))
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
	_ninja = AnimMath.damp(_ninja, clampf(ninja, 0.0, 1.0) * g * stand_w, 9.0, delta)
	var n: float = _ninja
	if n > 0.001:
		# Le buste plonge vers l'avant et la tête se relève d'autant ; à la 1re personne, on se penche moins.
		var dive: float = (0.52 if _head.visible else 0.2) * n
		_o_upper.x -= dive
		_o_head.x += dive * 0.85
		if n > 0.4:
			_expr_hint = &"effort"
	_stride = AnimMath.damp(_stride, clampf(speed_world / (WALK_REF * 0.75), 0.0, 1.0), 7.0, delta)
	var shuffle: float = clampf(absf(_yaw_rate) * 0.22, 0.0, 0.6) * stand_w * (1.0 - _stride)
	_lift_amp = AnimMath.damp(_lift_amp, maxf(_stride, shuffle), 8.0, delta)
	if _vel.length() > 0.05:
		_move_dir = _move_dir.lerp(Vector2(_vel.x, _vel.z).normalized(), 1.0 - exp(-10.0 * delta)).normalized()
	# En course, la cadence reste presque constante (environ 170 pas par minute) : c'est la foulée qui s'allonge.
	# Au-delà de RUN_REF, la foulée est à son maximum : ce sont les pas qui s'accélèrent.
	var longest: float = RUN_REF / figure_scale / (1.2 + 0.05 * RUN_REF)
	var run_cycle: float = maxf(minf(_vel.length() / (1.2 + 0.05 * speed_world), longest), 1.6)
	var cycle: float = lerpf(C_WALK, run_cycle, g) * lerpf(0.6, 1.0, _stride)
	var phase_before: float = _phase
	_phase = fposmod(_phase + _vel.length() * stand_w * delta / cycle
		+ delta * lerpf(1.7, 2.5, clampf(absf(_yaw_rate) / 6.0, 0.0, 1.0)) * maxf(0.0, _lift_amp - _stride), 1.0)
	if stand_w > 0.5 and _lift_amp > 0.3:
		# Chaque pied touche le sol au début de son cycle (l'autre est décalé d'un demi-cycle).
		if _phase < phase_before or (phase_before < 0.5 and _phase >= 0.5):
			footstep.emit(g, _lift_amp)
	_exertion = AnimMath.damp(_exertion, g * _stride, 0.35 if g * _stride > _exertion else 0.1, delta)
	_breath_phase += delta * TAU * lerpf(0.27, 0.75, _exertion)
	# On inspire plus vite qu'on n'expire.
	var breath: float = sin(_breath_phase + 0.45 * sin(_breath_phase))

	_update_fidget(delta, stand_w)
	_update_inspect(delta)
	_update_reaction(delta)
	_follow_gesture(delta)

	# Trajectoire des pieds : appui (le pied reste posé au sol) puis envol en arc.
	var beta: float = 0.6
	var stride_len: float = minf(beta * cycle * 0.92, 0.78) * _stride
	var lift: float = 0.11 * _lift_amp
	var heel: float = 0.25 * _stride
	var toe: float = 0.45 * clampf(_lift_amp * 1.3, 0.0, 1.0)
	# Pivot sur place : pendant l'appui, le pied reste planté au sol alors que le corps tourne au-dessus.
	var pivot: float = clampf(_yaw_rate * 0.24, -1.0, 1.0) * stand_w * (1.0 - g)
	var md3 := Vector3(_move_dir.x, 0.0, _move_dir.y)
	var ankles: Array[Vector3] = []
	var pitches: Array[float] = []
	var foot_yaws: Array[float] = []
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
		else:
			var v: float = (ph - beta) / (1.0 - beta)
			var arc: float = sin(PI * v)
			along = stride_len * (-0.5 + v * v * (3.0 - 2.0 * v))
			up = lift * pow(arc, 0.8)
			pitch = lerpf(-toe, heel, smoothstep(0.1, 1.0, v))
		var idle_z: float = (-0.035 if i == 0 else 0.03) * (1.0 - _stride)
		var plant: float = 0.5 - ph / beta if ph < beta else -0.5 + smoothstep(0.0, 1.0, (ph - beta) / (1.0 - beta))
		var foot_yaw: float = -pivot * plant * _lift_amp
		var gpt := Basis(Vector3.UP, foot_yaw) * Vector3(sx * lerpf(0.115, 0.092, _stride), up, idle_z - 0.01) + md3 * along
		if stand_w > 0.0:
			gpt.y += _ground_offset(gpt) * stand_w
		pitch += _o_foot_pitch[i]
		var ankle: Vector3 = _ankle_from_ground(gpt, pitch)
		if g > 0.001:
			var run: Vector3 = _run_foot(ph, run_cycle)
			var run_ankle := Vector3(sx * 0.07, run.y, -0.01) + md3 * run.x
			run_ankle.y += _ground_offset(run_ankle) * stand_w
			ankle = ankle.lerp(run_ankle, g)
			pitch = lerpf(pitch, run.z, g)
		ankles.append(ankle)
		pitches.append(pitch)
		foot_yaws.append(foot_yaw)

	# Bassin : balancement, rotation, transfert du poids au repos, inclinaison dans les virages.
	var sway_c: float = cos(TAU * (_phase - beta * 0.5))
	var walk_k: float = _stride * (1.0 - g * 0.6)
	var idle_k: float = (1.0 - _stride) * stand_w
	# Au repos, le poids passe d'une jambe à l'autre : la hanche libre descend et son genou se détend.
	var calm: float = (1.0 - _stride) * (1.0 - smoothstep(0.02, 0.2, _o_head.length()))
	_life.update(delta, calm)
	var shift: float = _life.stance
	var sway: float = sin(_time * 1.13) * 0.6 + sin(_time * 0.71 + 2.0)
	var px: float = -0.022 * sway_c * walk_k + (0.028 * shift + 0.0025 * sway) * idle_k + _o_pelvis.x
	var pz: float = _o_pelvis.z
	var pel_yaw: float = -0.13 * cos(TAU * _phase) * _stride * lerpf(1.0, 0.9, g)
	var pel_roll: float = -0.045 * sway_c * walk_k + 0.042 * shift * idle_k
	_bank = AnimMath.damp(_bank, clampf(_yaw_rate * speed_world * 0.018, -0.16, 0.16), 6.0, delta)
	# Le bassin descend juste assez pour que chaque pied atteigne son appui : le rebond naît du pas.
	var stand_h: float = STAND_PELVIS_Y - STAND_SOFT * lerpf(0.4, 0.75, _stride) - _stride * 0.005
	var h_target: float = stand_h
	for i in 2:
		var hip_x: float = (-1.0 if i == 0 else 1.0) * 0.1 + px
		var horiz: float = Vector2(ankles[i].x - hip_x, ankles[i].z - pz).length()
		var reach: float = (THIGH + SHIN) * 0.985
		h_target = minf(h_target, ankles[i].y + sqrt(maxf(0.0, reach * reach - horiz * horiz)) + 0.02)
	h_target += _o_pelvis.y
	_pelvis_spring = AnimMath.spring(_pelvis_spring, h_target, 7.0, 0.8, delta)
	# En course, le bassin suit un arc : au plus bas au milieu de l'appui, au plus haut en plein vol.
	var run_h: float = RUN_PELVIS_Y - RUN_BOUNCE * cos(2.0 * TAU * (_phase - RUN_BETA * 0.5)) + _o_pelvis.y
	var prev_y: float = _pelvis_y
	_pelvis_y = lerpf(_pelvis_spring.x, run_h, g)
	if delta > 0.0:
		_pelvis_vy = AnimMath.damp(_pelvis_vy, (_pelvis_y - prev_y) / delta, 30.0, delta)
	body_bob = (_pelvis_y - (STAND_PELVIS_Y - STAND_SOFT)) * figure_scale * stand_w
	# En montée il se penche davantage, en descente il se redresse et retient le pas.
	var slope_t: float = 0.0
	if stand_w > 0.0 and _stride > 0.05:
		slope_t = (_ground_offset(md3 * 0.35) - _ground_offset(-md3 * 0.35)) / 0.7
	_slope = AnimMath.damp(_slope, clampf(slope_t, -0.6, 0.6), 4.0, delta)
	_lean = AnimMath.spring(_lean, (_stride * (0.1 + 0.03 * g + _slope * 0.45) + clampf(_accel * 0.03, lerpf(-0.1, -0.14, g), 0.12)) * stand_w,
		2.2, 0.55, delta)

	var stand_pos := Vector3(px, _pelvis_y, pz)
	var pel_pitch: float = -(0.04 + 0.05 * g) * _stride
	var pel_basis := Basis.from_euler(Vector3(pel_pitch, pel_yaw, pel_roll + _bank) * stand_w)
	_pelvis.transform = Transform3D(pel_basis, Vector3(0.0, SEAT_PELVIS_Y, 0.02).lerp(stand_pos, p))

	# Jambes par IK : hanche → genou → cheville, le genou part vers l'avant.
	var sit_hip := Basis(Vector3.RIGHT, PI * 0.5)
	var sit_knee := Basis(Vector3.RIGHT, -PI * 0.5)
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var hip_root: Vector3 = _pelvis.transform * _hips[i].position
		var sol: Array[Basis] = AnimMath.two_bone(hip_root, ankles[i], THIGH, SHIN, Vector3(sx * 0.15, 0.0, -1.0), 1.0)
		var foot_basis: Basis = Basis(Vector3.UP, -sx * lerpf(0.1, 0.04, g) + foot_yaws[i]) * Basis(Vector3.RIGHT, pitches[i])
		# Assis, les jambes pendent au bord des planches et se balancent à peine, chacune à son rythme.
		var dangle: float = sin(_time * (0.83 + 0.11 * i) + 2.3 * i) * 0.5 + sin(_time * 0.37 + 1.7 * i) * 0.5
		var hang_hip: Basis = Basis(Vector3.UP, -sx * 0.07) * sit_hip
		var hang_knee: Basis = sit_knee * Basis(Vector3.RIGHT, 0.05 + 0.09 * dangle)
		var hang_foot := Basis.from_euler(Vector3(-0.16 - 0.07 * sin(_time * 0.9 + 2.0 * i - 0.6), -sx * 0.10, 0.0))
		_hips[i].basis = hang_hip.slerp(pel_basis.inverse() * sol[0], p)
		_knees[i].basis = hang_knee.slerp(sol[0].inverse() * sol[1], p)
		_ankles[i].basis = hang_foot.slerp(sol[1].inverse() * foot_basis, p)

	# Buste : penché vers l'avant en courant, contre-rotation des épaules, respiration.
	# Le buste suit le bassin avec un léger retard (ressort) et regarde déjà dans le virage.
	var turn_lead: float = clampf(_yaw_rate * 0.05, -0.16, 0.16) * stand_w
	_torso_sp[0] = AnimMath.spring(_torso_sp[0], (-pel_yaw * lerpf(1.9, 1.15, n) + turn_lead) * stand_w, 5.5, 0.55, delta)
	_torso_sp[1] = AnimMath.spring(_torso_sp[1], (-pel_roll * 1.1 - _bank * 0.45) * stand_w, 5.5, 0.55, delta)
	var up_rot := Vector3(
		lerpf(0.0, 0.09, p) - _lean.x + _o_upper.x,
		_torso_sp[0].x + _o_upper.y,
		_torso_sp[1].x + _o_upper.z)
	_upper.rotation = up_rot
	var bk: float = lerpf(1.0, 2.4, _exertion)
	_upper.scale = Vector3(1.0 + breath * 0.006 * bk, 1.0 + breath * 0.007 * bk, 1.0 + breath * 0.014 * bk)

	# Tête : stabilisée (le regard reste droit malgré le buste), regarde un peu autour au repos.
	var look_idle: float = (1.0 - _stride) * stand_w
	var gaze: Vector2 = _life.head_look
	var sit_head := Vector3(gaze.x + 0.01 * breath, gaze.y * 0.7, -gaze.y * 0.12)
	var stand_head := Vector3(
		(_lean.x - pel_pitch) * 0.35 + gaze.x * look_idle + breath * 0.012 * bk * look_idle,
		-(up_rot.y - _o_upper.y + pel_yaw) * 0.85 + gaze.y * look_idle + clampf(_yaw_rate * 0.09, -0.3, 0.3) * stand_w,
		-(up_rot.z - _o_upper.z + pel_roll + _bank) * 0.7 - gaze.y * 0.12 * look_idle)
	var head_goal: Vector3 = sit_head.lerp(stand_head, p) + _o_head
	_head_rot = AnimMath.damp_v(_head_rot, head_goal, 7.0, delta)
	_head.rotation = _head_rot
	_update_face(delta, p, _life.eyes(delta, _head_rot, head_goal, calm))
	_update_vest(delta, p)
	_shoulder_pose(g * (1.0 - n), breath * bk, delta)
	_build_proxies()
	if _inspect_w > 0.0 and _ins_push_w > 0.0:
		_ins_push = AnimMath.damp_v(_ins_push, _rod_push(_ins_rod_xf, _ins_rod_length()) * _ins_push_w, 22.0, delta)
		var push: Vector3 = _ins_push
		_ins_rod_xf.origin += push
		for i in 2:
			_o_hand[i] += push
			_g_point[i] += push

	# Bras : balancier opposé aux jambes, avec un léger retard et du ressort ; IK pour les gestes.
	var arm_a: float = 0.4 * _stride
	var c: float = cos(TAU * (_phase - 0.05))
	var rc: float = cos(TAU * (_phase + 0.05))
	var hold: float = 1.0 - maxf(rod_stow, p)
	_pose_rod(delta)
	if hold > 0.0:
		_hold_rod(hold)
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		# Le bras part plus loin devant que derrière ; le coude, puis la main, suivent en retard.
		var swing: float = arm_a * (sx * c * 0.88 + 0.10)
		var late: float = 0.5 + 0.5 * sx * cos(TAU * (_phase - 0.13))
		# Course : coude plié à angle droit, l'élan vient de l'épaule et part surtout vers l'arrière.
		var rs: float = sx * rc
		var targets: Array[float] = [
			lerpf(swing + breath * 0.015 * (1.0 - _stride), -0.2 + 0.62 * rs, g),
			sx * lerpf(0.075 + 0.010 * breath - 0.05 * sx * c * _stride, 0.14, g),
			lerpf(0.21 + 0.04 * sin(_time * 0.5 + sx) * (1.0 - _stride) + _stride * (0.04 + 0.34 * late * late), 1.62 + 0.26 * rs, g)]
		if n > 0.001:
			# Course ninja : les bras traînent derrière, tendus, et vibrent à peine avec la foulée.
			targets[0] = lerpf(targets[0], -0.92 + 0.05 * rs, n)
			targets[1] = lerpf(targets[1], sx * 0.26, n)
			targets[2] = lerpf(targets[2], 0.08, n)
		for j in 3:
			_arm_springs[i * 3 + j] = AnimMath.spring(_arm_springs[i * 3 + j], targets[j], lerpf(3.1, 9.0, g), 0.72, delta)
		var fk_sh := Basis.from_euler(Vector3(lerpf(_arm_springs[i * 3].x, 0.6, hold), 0.0,
			lerpf(_arm_springs[i * 3 + 1].x, sx * 0.1, hold))) * Basis(Vector3.UP, sx * 0.3 * g * (1.0 - n) * (0.5 + 0.5 * rs))
		# Bras ballant : l'avant-bras tourne un peu vers l'intérieur, la main pend et traîne derrière l'élan.
		var limp: float = 1.0 - 0.6 * g
		var fk_el := Basis(Vector3.RIGHT, lerpf(_arm_springs[i * 3 + 2].x, 0.9, hold)) * Basis(Vector3.UP, sx * 0.38 * limp)
		_wrist_sp[i] = AnimMath.spring(_wrist_sp[i], clampf(-(_arm_springs[i * 3].y + _arm_springs[i * 3 + 2].y) * 0.07, -0.4, 0.4), 4.0, 0.5, delta)
		var fk_wr := Basis.from_euler(Vector3(_wrist_sp[i].x, 0.0, -sx * 0.14 * limp))
		var root: Vector3 = _shoulders[i].position
		var w: float = clampf(_o_hand_w[i], 0.0, 1.0)
		if w > 0.001:
			# La main se pose à la surface du corps, jamais dedans.
			var target: Vector3 = _push_out(_o_hand[i], 0.047)
			var sol: Array[Basis] = AnimMath.two_bone(root, target, UPPER_ARM, FOREARM + PALM, _smooth_pole(i, _o_pole[i], delta), -1.0, _o_twist[i])
			fk_sh = fk_sh.slerp(sol[0], w)
			fk_el = fk_el.slerp(sol[0].inverse() * sol[1], w)
			fk_wr = fk_wr.slerp(Basis.from_euler(_o_wrist[i]), w)
		var gw: float = clampf(_g_w[i], 0.0, 1.0)
		if gw > 0.001:
			var grip: Array[Basis] = _solve_grip(i, sx, root, _smooth_pole(i, _g_pole[i], delta))
			fk_sh = fk_sh.slerp(grip[0], gw)
			fk_el = fk_el.slerp(grip[0].inverse() * grip[1], gw)
			fk_wr = fk_wr.slerp(grip[1].inverse() * grip[2], gw)
		fk_sh = _clear_arm(i, fk_sh, fk_el, fk_wr, maxf(w, gw), delta)
		_shoulders[i].basis = fk_sh.orthonormalized()
		_caps[i].basis = Basis.IDENTITY.slerp(_shoulders[i].basis, CAP_FOLLOW)
		_elbow_dir[i] = -fk_sh.y.normalized()
		_elbows[i].basis = fk_el.orthonormalized()
		_wrists[i].basis = fk_wr.orthonormalized()
		var curl: float = lerpf(lerpf(0.42, 1.25, g), 0.12, n)
		if _o_curl[i] >= 0.0:
			curl = lerpf(curl, _o_curl[i], maxf(w, gw))
		_curl[i] = AnimMath.damp(_curl[i], curl, 14.0, delta)
		FisherBody.curl_hand(_hands[i], sx, _curl[i], clampf(1.0 - _curl[i] * 2.0, 0.0, 1.0), _time)
	_update_hanging(delta, p)
	_model.follow()


## Écharpe, barbe et lanterne : poussées par l'élan, les pas et les virages.
func _update_hanging(delta: float, p: float) -> void:
	var body: Basis = (_pelvis.basis * _upper.basis).orthonormalized()
	var push := Vector3(-_yaw_rate * (0.6 + 0.35 * _vel.length()), -_pelvis_vy * 4.0, -_accel * 0.8) * p
	var hung: Array[Basis] = _life.scarf(delta, body, push, clampf(_vel.length() / 5.0, 0.0, 1.0) * p)
	for k in 2:
		_scarf[k].basis = hung[k]
	_lantern_hook.basis = _life.lantern(delta, body, push, maxf(0.0, -_hips[0].basis.y.z) * p)
	(_face["beard"] as Node3D).basis = _life.beard(delta, _head_rot, push)


func _smooth_pole(i: int, pole: Vector3, delta: float) -> Vector3:
	if _elbow_dir[i] == Vector3.ZERO:
		return pole
	return _elbow_dir[i].lerp(pole.normalized(), 1.0 - exp(-9.0 * delta))


## La main droite serre la poignée, la gauche tient la manivelle (sauf pendant une réaction).
func _hold_rod(w: float) -> void:
	var xf: Transform3D = _rod.transform
	_set_grip(1, xf * Vector3(ROD_HOLD.x, ROD_HOLD.y, 0.0), xf.basis.y, w, Vector3(0.7, -1.0, 0.35), 1.0)
	var free: float = 1.0 - _o_hand_w[0]
	if free > 0.001:
		var knob: Vector3 = xf * _crank.transform * Vector3(-0.098, -0.05, 0.0)
		var raised: float = _o_curl[0]
		_set_hand(0, knob + xf.basis.x * 0.012 + xf.basis.y * 0.02, w * free, false, Vector3(-1.0, -0.15, 0.1), 0.0)
		_o_curl[0] = lerpf(0.75, raised, 1.0 - free) if raised >= 0.0 else 0.75


func _set_grip(i: int, point: Vector3, axis: Vector3, w: float, pole: Vector3, curl: float) -> void:
	_g_w[i] = w
	_g_point[i] = point
	_g_axis[i] = axis.normalized()
	_g_pole[i] = pole
	_o_curl[i] = curl


## Bras dont la main est refermée sur un axe : [bras, avant-bras, main] dans le repère du buste.
## Le poignet ne plie jamais au-delà d'environ 50°.
func _solve_grip(i: int, sx: float, root: Vector3, pole: Vector3) -> Array[Basis]:
	var local := Vector3(-sx * GRIP.x, GRIP.y, GRIP.z)
	var wrist: Vector3 = _g_point[i]
	var sol: Array[Basis] = []
	var hb := Basis.IDENTITY
	for pass_i in 5:
		sol = AnimMath.two_bone(root, wrist, UPPER_ARM, FOREARM, pole, -1.0)
		var d: Vector3 = -sol[1].y
		var z: Vector3 = -_g_axis[i]
		var y: Vector3 = -(d - z * d.dot(z))
		if y.length_squared() < 0.0004:
			y = sol[1].x.cross(z)
		y = y.normalized()
		hb = Basis(y.cross(z), y, z)
		var ang: float = y.angle_to(-d)
		if ang > 0.9:
			hb = Basis(y.cross(-d).normalized(), ang - 0.9) * hb
		wrist = _g_point[i] - hb * local
	return [sol[0], sol[1], hb]


## Épaules : montent avec un haussement, et accompagnent l'élan du bras en course.
## L'omoplate suit aussi le bras : passé l'horizontale, l'épaule monte et rentre.
func _shoulder_pose(g: float, breath: float, delta: float) -> void:
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var rs: float = sx * cos(TAU * (_phase + 0.05)) * g
		var dir: Vector3 = _elbow_dir[i]
		_raise[i] = AnimMath.damp(_raise[i], smoothstep(1.0, 2.6, acos(clampf(-dir.y, -1.0, 1.0))) if dir != Vector3.ZERO else 0.0, 9.0, delta)
		var reach: float = clampf(-dir.z, -0.6, 1.0) * 0.022
		_shoulders[i].position = Vector3(sx * (SHOULDER.x - 0.012 * _o_shrug[i] - 0.014 * _raise[i]),
			SHOULDER.y + 0.055 * _o_shrug[i] + 0.008 * g + 0.040 * _raise[i] + 0.0035 * breath, SHOULDER.z - 0.018 * rs - reach)
		_caps[i].position = _shoulders[i].position


## Pans du gilet : le vent de la course, les rebonds et les virages les écartent ; ils ne rentrent jamais dans le buste.
func _update_vest(delta: float, p: float) -> void:
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var target: float = 0.015 + (0.012 * _vel.length() - _pelvis_vy * 0.09 - sx * _yaw_rate * 0.018
			+ clampf(-_accel * 0.012, 0.0, 0.08)) * p
		_flap_sp[i] = AnimMath.spring(_flap_sp[i], clampf(target, 0.0, 0.2), 2.6, 0.3, delta)
		if _flap_sp[i].x < 0.0:
			_flap_sp[i] = Vector2(0.0, -_flap_sp[i].y * 0.2)
		_flaps[i].transform = _flap_rest[i] * Transform3D(Basis(Vector3.UP, -sx * minf(_flap_sp[i].x, 0.24)), Vector3.ZERO)


## Canne : en main, dans le dos (avec un petit rebond), ou pilotée par l'inspection.
func _pose_rod(delta: float) -> void:
	var collapse: float = smoothstep(0.0, 1.0, rod_stow)
	_rod_bounce = AnimMath.spring(_rod_bounce, clampf(-_pelvis_vy * 0.1, -0.12, 0.12), 2.6, 0.22, delta)
	_rod_sway = AnimMath.spring(_rod_sway, clampf(_yaw_rate * 0.04 + _bank * 0.5, -0.15, 0.15), 2.2, 0.25, delta)
	var back: Transform3D = _rod_back * Transform3D(Basis.from_euler(Vector3(_rod_bounce.x, 0.0, _rod_sway.x)), Vector3.ZERO)
	var rod_xf: Transform3D = _rod_hand.interpolate_with(back, collapse)
	var sway: float = 1.0 - rod_stow
	rod_xf.origin.y += -minf(rod_swing, 0.0) * 0.16 * sway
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
	_crank_angle = fposmod(_crank_angle + reel_speed * TAU * delta, TAU)
	_crank.rotation.x = _crank_angle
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
func _update_face(delta: float, p: float, eyes: Vector3) -> void:
	_blink_in -= delta
	if _life.wants_blink:
		_blink_in = minf(_blink_in, 0.05)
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
	_update_expression(delta, close, eyes.x)
	for eye: Node3D in _face["eyes"]:
		eye.rotation = eyes
	# Chapeau : poussé par la vitesse verticale du corps, l'inclinaison et la rotation, il revient en oscillant.
	var stand: float = p
	var tx: float = (-_pelvis_vy * 0.06 + _lean.y * 0.05) * stand
	var tz: float = (-_yaw_rate * 0.012 + _torso_sp[1].y * 0.04) * stand
	_hat_sp[0] = AnimMath.spring(_hat_sp[0], clampf(tx, -0.07, 0.07) + _hat_push.x, 9.0, 0.35, delta)
	_hat_sp[1] = AnimMath.spring(_hat_sp[1], clampf(tz, -0.06, 0.06) + _hat_push.y, 9.0, 0.35, delta)
	_hat.rotation = Vector3(_hat_sp[0].x, 0.0, _hat_sp[1].x)


# --- Anti-traversée : volumes simples du corps ---------------------------------

func _build_proxies() -> void:
	_proxies.clear()
	# Le buste suit exactement le profil du maillage (chemise + gilet).
	_proxies.append([2])
	_proxies.append([0, Vector3(0.0, -0.02, 0.0), Vector3(0.175, 0.125, 0.155), Basis.IDENTITY])
	var hx: Transform3D = _head.transform
	_proxies.append([0, hx * Vector3(0.0, 0.18, 0.01), Vector3(0.125, 0.15, 0.15), hx.basis])  # crâne
	_proxies.append([0, hx * Vector3(0.0, 0.03, -0.07), Vector3(0.095, 0.1, 0.085), hx.basis])  # barbe
	_proxies.append([0, hx * Vector3(0.0, 0.225, 0.01), Vector3(0.25, 0.05, 0.27), hx.basis * Basis(Vector3.RIGHT, 0.08)])
	# Jambes (calculées dans le repère du pêcheur, ramenées dans celui du buste).
	var to_upper: Transform3D = (_pelvis.transform * _upper.transform).affine_inverse()
	for i in 2:
		var hip_xf: Transform3D = _pelvis.transform * _hips[i].transform
		var knee_xf: Transform3D = hip_xf * _knees[i].transform
		var ankle: Vector3 = knee_xf * _ankles[i].position
		_proxies.append([1, to_upper * hip_xf.origin, to_upper * knee_xf.origin, 0.085])
		_proxies.append([1, to_upper * knee_xf.origin, to_upper * ankle, 0.075])
	# Canne rangée : les coudes passent à côté du manche et du moulinet.
	if rod_stow > 0.9 and _inspect_t < 0.0:
		_proxies.append([1, _rod_back * Vector3(0.0, -0.33, 0.0), _rod_back * Vector3(0.0, 0.7, 0.0), 0.035])
		_proxies.append([1, _rod_back * Vector3(0.0, -0.1, -0.13), _rod_back * Vector3(0.0, 0.0, -0.13), 0.05])


## Ramène un point (repère du buste) à la surface des volumes du corps, à `margin` près.
func _push_out(p: Vector3, margin: float) -> Vector3:
	for pass_i in 2:
		for pr: Array in _proxies:
			if int(pr[0]) == 2:
				var q2: Vector3 = FisherBody.tilt().affine_inverse() * p
				if q2.y > -0.02 and q2.y < 0.62 + margin:
					# Devant, les poches et les pans du gilet dépassent un peu.
					var flat := Vector2(q2.x, q2.z / FisherBody.SQUASH)
					var rho: float = flat.length()
					var front: float = smoothstep(0.2, 0.7, -flat.y / maxf(rho, 0.001))
					var rr: float = FisherBody.torso_radius(q2.y) + margin + 0.03 * front
					if rho < rr:
						flat = flat / rho * rr if rho > 0.0001 else Vector2(0.0, -rr)
						p = FisherBody.tilt() * Vector3(flat.x, q2.y, flat.y * FisherBody.SQUASH)
			elif int(pr[0]) == 0:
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


## Points témoins du bras (repère du buste) : bas du bras, coude, avant-bras, poignet, paume, doigts.
func _arm_points(i: int, sh: Basis, el: Basis, wr: Basis) -> PackedVector3Array:
	var elbow: Vector3 = _shoulders[i].position + sh * Vector3(0.0, -UPPER_ARM, 0.0)
	var fb: Basis = sh * el
	var wrist: Vector3 = elbow + fb * Vector3(0.0, -FOREARM, 0.0)
	var hb: Basis = fb * wr
	return PackedVector3Array([_shoulders[i].position.lerp(elbow, 0.7), elbow, elbow.lerp(wrist, 0.35), elbow.lerp(wrist, 0.7),
		wrist, wrist + hb * Vector3(0.0, -0.05, 0.0), wrist + hb * Vector3(0.0, -0.1, 0.0)])


## Écarte le bras du corps. Un bras qui vise un point pivote d'abord autour de l'axe épaule-main (la main ne bouge
## pas) ; ensuite, quel que soit le geste, l'épaule tourne juste assez pour sortir le point le plus enfoncé.
func _clear_arm(i: int, sh: Basis, el: Basis, wr: Basis, aim_w: float, delta: float) -> Basis:
	var sx: float = -1.0 if i == 0 else 1.0
	var root: Vector3 = _shoulders[i].position
	if aim_w > 0.3:
		var pts: PackedVector3Array = _arm_points(i, sh, el, wr)
		var axis: Vector3 = (pts[5] - root).normalized()
		var best: float = 0.0
		var best_cost: float = INF
		for k in 13:
			var a: float = (float(k) - 6.0) * 0.16
			var cost: float = absf(a) * 0.01
			var rot := Basis(axis, a)
			for j in 5:
				var pt: Vector3 = root + rot * (pts[j] - root)
				cost += (_push_out(pt, ARM_RADII[j]) - pt).length()
			if cost < best_cost:
				best_cost = cost
				best = a
		_swivel[i] = AnimMath.damp(_swivel[i], best, 12.0, delta)
		sh = Basis(axis, _swivel[i] * smoothstep(0.3, 0.7, aim_w)) * sh
	else:
		_swivel[i] = AnimMath.damp(_swivel[i], 0.0, 12.0, delta)
	for pass_i in 10:
		var pts2: PackedVector3Array = _arm_points(i, sh, el, wr)
		var worst: float = 0.002
		var push := Vector3.ZERO
		var at := Vector3.ZERO
		for j in pts2.size():
			var v: Vector3 = _push_out(pts2[j], ARM_RADII[j]) - pts2[j]
			if v.length() > worst:
				worst = v.length()
				push = v
				at = pts2[j] - root
		if push == Vector3.ZERO:
			break
		var rot_axis: Vector3 = at.cross(push)
		if rot_axis.length_squared() < 1e-8:
			rot_axis = Vector3(0.0, 0.0, sx)
		sh = Basis(rot_axis.normalized(), minf(push.length() / maxf(at.length(), 0.08) * 1.1, 0.5)) * sh
	return sh


## Distance entre l'avant-bras gauche et l'axe de la canne tenue en main : sert aux tests.
func left_arm_rod_distance() -> float:
	var pts: PackedVector3Array = _arm_points(0, _shoulders[0].basis, _elbows[0].basis, _wrists[0].basis)
	var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(pts[1], pts[4],
		_rod.transform * Vector3(0.0, -0.33, 0.0), _rod.transform * Vector3(0.0, 1.0, 0.0))
	return near[0].distance_to(near[1])


## Enfoncement maximal des bras dans le corps (mètres locaux), mesuré sur la pose affichée : sert aux tests.
func arm_penetration() -> float:
	_build_proxies()
	var worst: float = 0.0
	for i in 2:
		var pts: PackedVector3Array = _arm_points(i, _shoulders[i].basis, _elbows[i].basis, _wrists[i].basis)
		for j in pts.size():
			worst = maxf(worst, (_push_out(pts[j], ARM_RADII[j]) - pts[j]).length())
	return worst


## Décalage à appliquer à la canne (repère du buste) pour qu'aucun point de son axe ne traverse le corps.
func _rod_push(xf: Transform3D, length: float) -> Vector3:
	var push := Vector3.ZERO
	for pass_i in 3:
		for k in 11:
			var pt: Vector3 = xf * Vector3(0.0, lerpf(-0.33, length, float(k) / 10.0), 0.0) + push
			push += _push_out(pt, 0.03) - pt
	return push


func _ins_rod_length() -> float:
	var full_step: float = _section_out[1] - _section_out[0]
	var length: float = _section_out[0] + full_step + 0.04
	for i in range(1, _ins_ext.size()):
		length += lerpf(0.018, full_step, _ins_ext[i])
	return length


## Pied en course à la phase `ph` : (avance, hauteur de la cheville, inclinaison).
## À l'appui il recule exactement à la vitesse du sol ; en l'air il suit RUN_SWING avec des raccords sans cassure.
func _run_foot(ph: float, cycle: float) -> Vector3:
	var travel: float = RUN_BETA * cycle
	var pitch_off: float = RUN_PITCH[0].y
	var pitch_land: float = RUN_PITCH[RUN_PITCH.size() - 1].y
	if ph < RUN_BETA:
		var u: float = ph / RUN_BETA
		var pitch: float = pitch_land * (1.0 - smoothstep(0.0, 0.25, u)) + pitch_off * smoothstep(0.45, 1.0, u)
		var a: Vector3 = _ankle_from_ground(Vector3(0.0, 0.0, -(RUN_FRONT - travel * u)), pitch)
		return Vector3(-a.z, a.y, pitch)
	var v: float = (ph - RUN_BETA) / (1.0 - RUN_BETA)
	var off: Vector3 = _ankle_from_ground(Vector3(0.0, 0.0, -(RUN_FRONT - travel)), pitch_off)
	var land: Vector3 = _ankle_from_ground(Vector3(0.0, 0.0, -RUN_FRONT), pitch_land)
	var keys: Array[Vector3] = [Vector3(0.0, -off.z, off.y)]
	for k: Vector3 in RUN_SWING:
		keys.append(Vector3(k.x, k.y * clampf(travel / 0.9, 0.5, 1.1), k.z))
	keys.append(Vector3(1.0, -land.z, land.y))
	var pos: Vector2 = AnimMath.keyed(keys, v, Vector2(-1.5, 1.2), Vector2(-1.6, -0.75))
	var pk: Array[Vector3] = []
	for k2: Vector2 in RUN_PITCH:
		pk.append(Vector3(k2.x, k2.y, 0.0))
	return Vector3(pos.x, pos.y, AnimMath.keyed(pk, v, Vector2(-2.5, 0.0), Vector2(-0.3, 0.0)).x)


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
	_hat_push = Vector2.ZERO
	for i in 2:
		_o_hand_w[i] = 0.0
		_o_twist[i] = 0.0
		_o_wrist[i] = Vector3.ZERO
		_o_foot_pitch[i] = 0.0
		_o_curl[i] = -1.0
		_o_shrug[i] = 0.0
		_g_w[i] = 0.0
	_expr_hint = &""


## Personne ne bouge un bras tout seul : le côté qui lève la main monte, le poids passe sur l'autre jambe et la tête
## compense. Au lancer, le buste s'arme en arrière puis accompagne la canne. Des ressorts le font suivre en retard.
func _follow_gesture(delta: float) -> void:
	var side: float = 0.0
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		side += sx * _o_hand_w[i] * clampf(inverse_lerp(0.15, 0.95, _o_hand[i].y), 0.0, 1.0)
	_reach_sp = AnimMath.spring(_reach_sp, side, 1.5, 0.62, delta)
	_o_upper += Vector3(0.0, 0.05, 0.085) * _reach_sp.x
	_o_head.z -= 0.05 * _reach_sp.x
	_o_pelvis.x -= 0.014 * _reach_sp.x
	var free: float = (1.0 - rod_stow) * (1.0 - pose)
	_cast_sp = AnimMath.spring(_cast_sp, clampf(rod_swing, -1.4, 1.0) * free, 2.4, 0.55, delta)
	var back: float = minf(_cast_sp.x, 0.0)
	_o_upper += Vector3(-0.20 * _cast_sp.x + 0.07 * clampf(rod_bend, 0.0, 1.0) * free, 0.26 * back, 0.08 * back)
	_o_head += Vector3(0.16 * _cast_sp.x, -0.22 * back, -0.07 * back)


## Ajoute une cible de main (repère du buste, ou de la tête si `head_space`), mélangée à celles déjà posées.
func _set_hand(i: int, target: Vector3, w: float, head_space: bool, pole: Vector3, twist: float) -> void:
	if w <= 0.0005:
		return
	if head_space:
		target = _head.transform * target
	# Une main tenue en l'air n'est jamais immobile : le souffle et la fatigue la font flotter un peu.
	target += Vector3(sin(_time * 1.7 + i * 2.0), 0.9 * sin(_breath_phase) + 0.5 * sin(_time * 2.3 + i), sin(_time * 1.3 + 1.0)) * 0.0035
	var share: float = w / maxf(w + _o_hand_w[i], 0.0001)
	_o_hand[i] = _o_hand[i].lerp(target, share)
	_o_pole[i] = _o_pole[i].lerp(pole, share)
	_o_twist[i] = lerpf(_o_twist[i], twist, share)
	_o_hand_w[i] = 1.0 - (1.0 - _o_hand_w[i]) * (1.0 - w)


# --- Expressions et réactions ---------------------------------------------------

## Change l'expression du visage pendant `duration` secondes.
func express(expression: StringName, duration: float = 1.5) -> void:
	if EXPRESSIONS.has(expression):
		_expr_name = expression
		_expr_left = duration


## « brandir » (lève la prise à bout de bras), « epaules » (hausse les épaules), « hourra » (poing levé).
func react(reaction: StringName) -> void:
	if REACTION_LENGTHS.has(reaction) and _inspect_t < 0.0:
		_reaction = reaction
		_reaction_t = 0.0


func is_reacting() -> bool:
	return _reaction != &""


## Où placer le poisson tenu dans la main gauche (monde) : +X vers sa tête, +Y vers son dos.
func trophy_transform() -> Transform3D:
	var hand: Transform3D = _wrists[0].global_transform
	var x: Vector3 = -hand.basis.z.normalized()
	var z: Vector3 = x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x), z), hand * Vector3(GRIP.x, GRIP.y, 0.0))


func _update_expression(delta: float, blink: float, eye_pitch: float) -> void:
	_expr_left = maxf(0.0, _expr_left - delta)
	var expression: StringName = _expr_name if _expr_left > 0.0 else _expr_hint if _expr_hint != &"" else &"neutre"
	var goal: Array = EXPRESSIONS[expression]
	var winded: Array[float] = [-0.2, -0.15, 0.88, 0.0, 0.5 + 0.25 * sin(_breath_phase)]  # essoufflé
	for k in 5:
		var t: float = goal[k]
		if expression == &"neutre":
			t = lerpf(t, winded[k], _exertion)
		_expr[k] = AnimMath.damp(_expr[k], t, 11.0, delta)
	# Paupières : 1 = regard fatigué du repos, 0 = fermées ; elles tournent autour de l'œil.
	var open: float = lerpf(1.0, _expr[2], 0.6 if _expr[2] < 1.0 else 1.0) * (1.0 - blink)
	for i in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		(_face["lids"][i] as Node3D).rotation.x = FisherBody.LID_CLOSE * (1.0 - open) + eye_pitch * 0.55 * open
		var brow: Node3D = _face["brows"][i]
		brow.position.y = FisherBody.BROW.y + 0.010 * (_expr[0] - 0.15) - 0.004 * blink
		brow.rotation.z = -sx * 0.30 * (_expr[1] + 0.2)
		var half: Node3D = _face["stache"][i]
		half.rotation.z = sx * 0.36 * (_expr[3] - 0.4)
		half.position.y = FisherBody.STACHE.y + 0.004 * _expr[4]
	# La mâchoire emporte la barbe ; la bouche s'ouvre derrière la moustache.
	(_face["jaw"] as Node3D).rotation.x = -0.07 * _expr[4]
	(_face["mouth"] as Node3D).scale = Vector3(1.0 + 0.2 * _expr[3], maxf(0.05, _expr[4]), clampf(_expr[4] * 3.0, 0.05, 1.0))

func _update_reaction(delta: float) -> void:
	if _reaction == &"":
		return
	_reaction_t += delta
	var dur: float = REACTION_LENGTHS[_reaction]
	if _reaction_t >= dur:
		_reaction = &""
		return
	var t: float = _reaction_t
	var both: bool = rod_stow > 0.5  # assis, la main droite garde la canne
	match _reaction:
		&"brandir":
			var e: float = AnimMath.envelope(t, dur, 0.35, 0.45)
			var shake: float = sin(TAU * (t - 0.5) * 2.2) * AnimMath.ramp(t, 0.45, 0.6) * (1.0 - AnimMath.ramp(t, 1.2, 1.45))
			_set_hand(0, Vector3(-0.43, 0.98 + 0.03 * shake, -0.2), e, false, Vector3(-1.0, 0.1, 0.2), 0.0)
			_o_curl[0] = 0.8
			_o_shrug[0] = 0.6 * e
			_o_head += Vector3(0.16, 0.34, 0.06) * e
			_o_upper += Vector3(0.06, 0.1, -0.05) * e
			_expr_hint = &"joie"
		&"hourra":
			var e2: float = AnimMath.envelope(t, dur, 0.35, 0.45)
			var pump: float = absf(sin(TAU * (t - 0.2) * 1.4)) * (1.0 - AnimMath.ramp(t, 1.0, 1.3))
			_set_hand(0, Vector3(-0.35, 0.9 + 0.1 * pump, -0.17), e2, false, Vector3(-1.0, -0.2, 0.2), 0.0)
			_o_curl[0] = 1.6
			_o_head += Vector3(0.1, 0.12, 0.04) * e2
			_o_upper += Vector3(0.05, 0.05, -0.03) * e2
			_expr_hint = &"joie"
		&"epaules":
			var e3: float = AnimMath.envelope(t, dur, 0.3, 0.45)
			var up: float = AnimMath.envelope(t, dur - 0.3, 0.35, 0.4)
			for i in 2:
				_o_shrug[i] = up
				if i == 1 and not both:
					continue
				var sx: float = -1.0 if i == 0 else 1.0
				_set_hand(i, Vector3(sx * 0.46, 0.27 + 0.05 * up, -0.2), e3, false, Vector3(sx * 0.5, -1.0, 0.5), -sx * 1.3)
				_o_curl[i] = 0.12
			_o_head += Vector3(-0.1, 0.16 * sin(TAU * t * 1.1), 0.14) * e3
			_expr_hint = &"depit"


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
	_expr_hint = FIDGET_EXPRESSIONS[id]
	match id:
		0:  # regarde sa montre
			# La main lâche la manche, le poignet se tourne vers lui ; il plisse les yeux, puis relève la tête.
			_set_hand(0, Vector3(-0.05, 0.38 + 0.02 * AnimMath.bump(t, 0.9, 1.5), -0.33), e, false, Vector3(-1.0, -0.4, 0.3), WATCH_TWIST)
			_o_wrist[0] = Vector3(0.0, 0.0, -0.25)
			_o_curl[0] = 0.55
			_o_head += Vector3(-0.30 - 0.06 * AnimMath.bump(t, 1.2, 1.7), 0.17, 0.05) * e
			_o_upper += Vector3(-0.04, 0.1, 0.0) * e
		1:  # se gratte la barbe, pensif
			var s: float = AnimMath.ramp(t, 0.6, 0.8) * (1.0 - AnimMath.ramp(t, 1.9, 2.1))
			var jitter := Vector3(sin(t * 27.0) * 0.012, sin(t * 19.0) * 0.01, 0.0) * s
			_set_hand(1, Vector3(0.035, -0.035, -0.15) + jitter, e, true, Vector3(0.7, -0.7, 0.4), 0.5)
			_o_curl[1] = 0.65 + 0.2 * sin(t * 27.0) * s
			_o_wrist[1] = Vector3(0.12 * sin(t * 27.0 + 0.8) * s, 0.0, -0.3)
			_o_head += Vector3(0.12, -0.12, 0.08) * e
			_o_upper.y -= 0.05 * e
		2:  # ajuste son chapeau
			var tug: float = AnimMath.bump(t, 0.75, 1.25)
			_set_hand(1, Vector3(0.14, 0.27, -0.19) + Vector3(0.0, -0.025, -0.02) * tug, e, true,
				Vector3(1.0, 0.4, 0.0), 0.0)
			_o_curl[1] = 0.8
			_o_wrist[1] = Vector3(-0.2 * tug, 0.0, -0.25)
			_hat_push = Vector2(-0.05 * tug * e, 0.03 * tug * e)
			_o_head += Vector3(-0.12 * tug - 0.03, 0.05, -0.06) * e
		3:  # main en visière, scrute l'horizon d'un côté puis de l'autre
			var yaw: float = 0.7 * AnimMath.ramp(t, 0.45, 1.25) - 1.25 * AnimMath.ramp(t, 1.75, 2.7) \
				+ 0.55 * AnimMath.ramp(t, 3.0, 3.6)
			_set_hand(1, Vector3(0.150, 0.195, -0.225), e, true, Vector3(1.0, -0.35, 0.0), 0.35)
			_o_wrist[1] = Vector3(0.0, 0.0, -0.22)
			_o_curl[1] = 0.12
			_o_head += Vector3(0.04, yaw * 0.42, -0.05 * yaw) * e
			_o_upper += Vector3(-0.05, yaw * 0.55, 0.0) * e
			_o_pelvis.x += 0.018 * yaw * e
		4:  # s'étire, bras au ciel
			var es: float = AnimMath.envelope(t, FIDGET_LENGTHS[id], 0.9, 1.25) * w
			for i in 2:
				var sx: float = -1.0 if i == 0 else 1.0
				# Les bras montent en s'ouvrant par les côtés, un peu vers l'avant : jamais derrière, où se trouve la canne.
				var a: float = lerpf(0.35, 2.95, es)
				var arc := Vector3(sx * sin(a) * 0.85, -cos(a), -0.42 * sin(a) - 0.06)
				_set_hand(i, _shoulders[i].position + arc * lerpf(0.5, 0.575, es), AnimMath.ramp(es, 0.0, 0.4), false,
					Vector3(sx, -0.2, 0.5), 0.0)
				_o_curl[i] = lerpf(0.4, 0.05, es)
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

## Direction du coude droit : jamais alignée avec l'axe épaule-main, sinon le bras se retourne d'un coup.
const INSPECT_POLE := Vector3(0.25, -0.7, 0.8)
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

	var k: float = AnimMath.ramp(t, 0.46, 0.88)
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
	_ins_push_w = AnimMath.ramp(t, 0.5, 0.72) * (1.0 - AnimMath.ramp(t, 4.5, 4.72))

	for i in _ins_ext.size():
		var x: float = t - (1.98 + float(i - 1) * 0.055)
		var e: float = 0.0 if x <= 0.0 or i == 0 else 1.0 - exp(-x * 16.0) * cos(x * 20.0)
		var t_in: float = 3.72 + float(4 - i) * 0.05
		_ins_ext[i] = clampf(e * (1.0 - AnimMath.ramp(t, t_in, t_in + 0.07)), 0.0, 1.06)
	var xw: float = t - 2.2
	_ins_wobble = 0.0 if xw <= 0.0 else 0.5 * exp(-xw * 3.0) * sin(xw * 22.0)

	var hand: Vector3 = pos + Vector3(0.0, 0.1 * AnimMath.bump(t, 1.02, 1.22) - 0.04 * AnimMath.bump(t, 1.38, 1.55), 0.0)
	# Pour atteindre le dos (et en revenir), la main contourne la hanche par le côté.
	var around: float = 1.0 - AnimMath.ramp(t, 0.2, 0.46) + AnimMath.ramp(t, 4.52, 4.76)
	hand += Vector3(0.4, 0.02, -0.14) * around
	var pole: Vector3 = INSPECT_POLE.lerp(Vector3(0.9, 0.1, 0.5), 1.0 - AnimMath.ramp(t, 0.5, 0.7) + AnimMath.ramp(t, 4.2, 4.4))
	var rw: float = AnimMath.ramp(t, 0.0, 0.26) * (1.0 - AnimMath.ramp(t, 4.66, 4.9))
	if rw * w > 0.0:
		_set_hand(1, hand, rw * w, false, pole, 0.0)
		# Pendant le moulinet et le lancer, la main suit sans se tordre ; sinon elle serre le manche.
		var firm: float = AnimMath.ramp(t, 0.6, 0.8) * (1.0 - AnimMath.ramp(t, 0.85, 1.0)) \
			+ AnimMath.ramp(t, 1.66, 1.85) * (1.0 - AnimMath.ramp(t, 4.1, 4.35))
		_set_grip(1, hand, b.y, rw * w * firm, pole, 1.0)
		var released: float = AnimMath.ramp(t, 1.1, 1.16) * (1.0 - AnimMath.ramp(t, 1.4, 1.46))
		_o_curl[1] = lerpf(1.0, 0.15, released)
	var lw: float = AnimMath.ramp(t, 2.45, 2.75) * (1.0 - AnimMath.ramp(t, 3.5, 3.72))
	_set_hand(0, pos + b * Vector3(0.0, 0.3, 0.0) - Vector3(0.0, 0.04, 0.0), lw * w, false, Vector3(-0.9, -0.6, 0.5), 0.0)
	_o_curl[0] = 0.9
	_expr_hint = &"joie" if t > 3.1 and t < 4.0 else &"attention"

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
	var cues: Array = [[0.5, &"lancer", -9.0, 1.0], [1.0, &"lancer", -11.0, 1.35], [1.25, &"lancer", -10.0, 1.5],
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

