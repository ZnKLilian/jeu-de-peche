class_name FleetView
extends Node3D
## Les aides automatiques dans le décor : pêcheur engagé sur son radeau, moulinet auto au bout du ponton,
## nasse flottante, bateau en tournée, drone. Chacune apparaît à l'achat et s'anime quand elle attrape un poisson
## (`EventBus.helper_caught`). Purement visuel : les prises sont calculées par `EconomyManager`.
## Tout est sur l'eau, en l'air ou au bord du ponton : rien ne gêne la marche.

const HELPERS: Array[StringName] = [&"pecheur", &"moulinet_auto", &"nasse", &"bateau", &"drone"]
## Durée (s) du geste de prise ; les prises qui tombent pendant ce temps ne sont pas animées.
const CATCH_TIME: float = 1.5
const REST_TIME: float = 1.0
const BOAT_SCALE: float = 1.35


## Une aide : son nœud, et l'avancement de son geste (inactif au-delà de CATCH_TIME).
class Helper:
	extends RefCounted

	var root: Node3D
	var extras: Array[Node3D] = []   # fil et bouchon, hors du nœud principal
	var busy: float = 99.0
	var fish: MeshInstance3D
	var from: Vector3
	var fish_scale: float = 1.0

	func show_all(on: bool) -> void:
		root.visible = on
		for n: Node3D in extras:
			n.visible = on
		if not on:
			fish.visible = false


## Une canne posée : le fil va du scion au bouchon.
class Rig:
	extends RefCounted

	var rod: Node3D
	var tip: Vector3
	var line: MeshInstance3D
	var bob: Node3D
	var at: Vector3
	var rest: float = 0.0


var _zone: PondZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _time: float = 0.0
var _helpers: Dictionary = {}
var _fisher_rig: Rig
var _reel_rig: Rig
var _fisher_head: Node3D
var _crank: Node3D
var _crank_speed: float = 0.0
var _boat_center: Vector2
var _boat_along: Vector2
var _boat_radii := Vector2(5.5, 3.2)
var _boat_s: float = 0.0
var _boom: Node3D
var _wake: float = 0.0
var _rotors: Array[Node3D] = []
var _bucket: Node3D
var _tether: MeshInstance3D
var _meshes: Dictionary = {}


## À appeler avant de semer roseaux et nénuphars : les places des aides sont réservées.
func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 2718
	for id: StringName in HELPERS:
		var h := Helper.new()
		h.root = Node3D.new()
		h.root.name = String(id)
		add_child(h.root)
		h.fish = MeshInstance3D.new()
		h.fish.visible = false
		h.fish.material_override = LowPolyShapes.MATTE
		add_child(h.fish)
		_helpers[id] = h
	_build_boat()
	_build_fisher()
	_build_auto_reel()
	_build_trap()
	_build_drone()
	for id: StringName in HELPERS:
		(_helpers[id] as Helper).show_all(false)


func _ready() -> void:
	EventBus.upgrade_bought.connect(func(id: StringName, _level: int, _milestone: bool) -> void:
		if id in HELPERS:
			refresh(true))
	EventBus.game_loaded.connect(refresh.bind(false))
	EventBus.helper_caught.connect(_on_caught)


## Montre les aides achetées ; `animated` fait surgir les nouvelles.
func refresh(animated: bool) -> void:
	for id: StringName in HELPERS:
		var h: Helper = _helpers[id]
		var owned: bool = EconomyManager.level(id) > 0
		if owned == h.root.visible:
			continue
		h.show_all(owned)
		h.busy = 99.0
		h.root.scale = Vector3.ONE
		if owned and animated:
			h.root.scale = Vector3.ONE * 0.05
			create_tween().tween_property(h.root, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if id in [&"pecheur", &"nasse", &"bateau"]:
				_splash(h.root.global_position, 0.9)


func _process(delta: float) -> void:
	_time += delta
	for id: StringName in HELPERS:
		var h: Helper = _helpers[id]
		if not h.root.visible:
			continue
		h.busy += delta
		match id:
			&"pecheur":
				_animate_fisher(h, delta)
			&"moulinet_auto":
				_animate_auto_reel(h, delta)
			&"nasse":
				_animate_trap(h)
			&"bateau":
				_animate_boat(h, delta)
			&"drone":
				_animate_drone(h, delta)
		_animate_fish(id, h)


# --- Prises ------------------------------------------------------------------------

func _on_caught(id: StringName, fish: FishData) -> void:
	var h: Helper = _helpers.get(id)
	if h == null or not h.root.visible or h.busy < CATCH_TIME + REST_TIME:
		return
	h.busy = 0.0
	if not _meshes.has(fish.id):
		_meshes[fish.id] = FishMeshBuilder.build(fish, hash(fish.id))
	h.fish.mesh = _meshes[fish.id]
	h.fish_scale = 0.5 / maxf(fish.length, 0.01)
	h.from = _water_source(id, h)
	_splash(h.from, 0.45)


## Endroit de l'eau d'où sort le poisson.
func _water_source(id: StringName, h: Helper) -> Vector3:
	var p: Vector3
	match id:
		&"pecheur":
			p = _fisher_rig.at
		&"moulinet_auto":
			p = _reel_rig.at
		&"bateau":
			p = h.root.global_transform * Vector3(1.9, 0.0, -0.4)
		_:
			p = h.root.global_position
	return Vector3(p.x, 0.0, p.z)


## Endroit où le poisson est rangé.
func _landing(id: StringName, h: Helper) -> Vector3:
	match id:
		&"pecheur":
			return h.root.global_transform * Vector3(0.62, 0.45, 0.35)
		&"moulinet_auto":
			return h.root.global_transform * Vector3(0.0, 0.35, 0.3)
		&"bateau":
			return h.root.global_transform * Vector3(0.0, 0.5, -0.6)
		&"drone":
			return _bucket.global_position
	return h.root.global_position + Vector3(0.0, 0.25, 0.0)


func _animate_fish(id: StringName, h: Helper) -> void:
	var u: float = clampf((h.busy - 0.25) / (CATCH_TIME - 0.35), 0.0, 1.0)
	h.fish.visible = h.busy > 0.25 and u < 1.0
	if not h.fish.visible:
		return
	var to: Vector3 = _landing(id, h)
	var hop: float = {&"nasse": 0.6, &"drone": 0.2}.get(id, 1.1)
	var p: Vector3 = h.from.lerp(to, u) + Vector3(0.0, sin(u * PI) * hop, 0.0)
	var flat := Vector3(to.x - h.from.x, 0.0, to.z - h.from.z)
	var yaw: float = atan2(-flat.z, flat.x) if flat.length() > 0.05 else _time
	var s: float = h.fish_scale * smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.8, 1.0, u) * 0.9)
	h.fish.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, (0.5 - u) * 2.2 + sin(_time * 22.0) * 0.15)
		* Basis.from_scale(Vector3.ONE * maxf(s, 0.001)), p)


func _splash(at: Vector3, strength: float) -> void:
	if not is_inside_tree():
		return
	var p := Vector3(at.x, _zone.water.height_at(at), at.z)
	Splash.spawn(self, p, strength)
	Ripple.spawn(self, p + Vector3(0.0, 0.03, 0.0), 0.6 + strength * 0.5)


# --- Placement et outils -------------------------------------------------------------

func _dir(angle: float) -> Vector2:
	return _zone.dock_direction.normalized().rotated(angle)


## Premier endroit libre sur l'eau, à `depth` mètres au large de la rive, dans l'une des directions données.
func _water_point(angles: Array[float], depth: float, radius: float) -> Vector2:
	for extra: float in [0.0, 1.0, 2.0, 3.0]:
		for a: float in angles:
			var d: Vector2 = _dir(a)
			var p: Vector2 = _zone.shore_along(d) - d * (depth + extra)
			if _zone.is_free(p, radius):
				return p
	var first: Vector2 = _dir(angles[0])
	return _zone.shore_along(first) - first * depth


func _add(parent: Node3D, b: LowPolyMesh) -> MeshInstance3D:
	return LowPolyShapes.make_instance(parent, b.commit(LowPolyShapes.MATTE))


func _node(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


func _box(b: LowPolyMesh, at: Vector3, size: Vector3, color: Color, bevel: float = 0.02, rot: Basis = Basis.IDENTITY) -> void:
	LowPolyShapes.beveled_box(b, Transform3D(rot, at), size, bevel, color, _rng, 0.03)


## Canne tenue par `parent` : `grip` est le pivot, `tip` le scion dans le repère du pivot, `at` le bouchon sur l'eau.
func _make_rig(h: Helper, grip: Vector3, tip: Vector3, at: Vector3, color: Color, float_color: Color) -> Rig:
	var r := Rig.new()
	r.rod = _node(h.root, grip)
	r.tip = tip
	r.at = at
	var b := LowPolyMesh.new()
	LowPolyShapes.limb(b, tip * -0.12, tip * 0.14, 0.022, 0.02, 6, _pal.wood.lightened(0.3), _rng)
	LowPolyShapes.limb(b, tip * 0.14, tip, 0.015, 0.004, 5, color, _rng)
	_add(r.rod, b)
	var l := LowPolyMesh.new()
	LowPolyShapes.limb(l, Vector3.ZERO, Vector3.UP, 0.005, 0.005, 3, _pal.panel, null, 0.0, 0.0)
	r.line = LowPolyShapes.make_instance(self, l.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
	r.bob = _node(self, at)
	var f := LowPolyMesh.new()
	LowPolyShapes.blob(f, Vector3(0.0, 0.02, 0.0), Vector3(0.07, 0.07, 0.07), 1, _pal.panel, null, 0.0, 0.0)
	LowPolyShapes.blob(f, Vector3(0.0, 0.07, 0.0), Vector3(0.06, 0.06, 0.06), 1, float_color, null, 0.0, 0.0)
	_add(r.bob, f)
	h.extras.append(r.line)
	h.extras.append(r.bob)
	return r


## Geste de prise : la canne se relève et le bouchon plonge. `busy` est l'avancement du geste de l'aide.
func _animate_rig(r: Rig, busy: float, working: bool) -> void:
	var pull: float = AnimMath.bump(busy, 0.0, CATCH_TIME * 0.7)
	var nibble: float = 0.02 * sin(_time * 1.7 + r.at.x) if working else 0.0
	r.rod.rotation.x = r.rest + pull * 0.55 + nibble
	var dip: float = AnimMath.bump(busy, 0.0, 0.5) * 0.16
	r.bob.global_position = Vector3(r.at.x, _zone.water.height_at(r.at) - dip, r.at.z)
	var a: Vector3 = r.rod.global_transform * r.tip
	var d: Vector3 = r.bob.global_position + Vector3(0.0, 0.1, 0.0) - a
	_stretch(r.line, a, d)


func _stretch(line: MeshInstance3D, from: Vector3, d: Vector3) -> void:
	if d.length() > 0.01:
		line.global_transform = Transform3D(LowPolyShapes.basis_from_y(d) * Basis.from_scale(Vector3(1.0, d.length(), 1.0)), from)


# --- Pêcheur engagé ------------------------------------------------------------------

## Un vieux pêcheur au chapeau de paille, assis sur un petit radeau à quelques mètres de la rive. Il regarde le large (-Z).
func _build_fisher() -> void:
	var h: Helper = _helpers[&"pecheur"]
	var p: Vector2 = _water_point([-0.5, -0.62, 0.6, 0.8, -0.8, 1.15], 3.2, 1.5)
	_zone.reserve(p, 2.0)
	var out: Vector2 = (_zone.pond_center - p).normalized()
	h.root.position = Vector3(p.x, 0.0, p.y)
	h.root.basis = Basis.looking_at(Vector3(out.x, 0.0, out.y), Vector3.UP)
	_zone.add_floater(h.root, 0.0)
	var b := LowPolyMesh.new()
	# Radeau : rondins et planches.
	for k in 6:
		var x: float = -0.8 + k * 0.32
		LowPolyShapes.limb(b, Vector3(x, 0.0, -0.95), Vector3(x, 0.0, 0.95), 0.15, 0.14, 7, _pal.wood.darkened(0.08 * (k % 2)), _rng)
	for k in 5:
		_box(b, Vector3(0.0, 0.17, -0.76 + k * 0.38), Vector3(1.9, 0.05, 0.34), _pal.wood.lightened(0.14))
	# Tabouret, seau, mât et fanion.
	_box(b, Vector3(0.0, 0.58, 0.28), Vector3(0.42, 0.06, 0.36), _pal.wood.lightened(0.25))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPolyShapes.limb(b, Vector3(sx * 0.17, 0.2, 0.28 + sz * 0.14), Vector3(sx * 0.14, 0.56, 0.28 + sz * 0.11), 0.022, 0.022, 5, _pal.wood, _rng)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.18, 0.28), Vector2(0.15, 0.28), Vector2(0.13, 0.2), Vector2(0.0, 0.2)]), 9,
		PackedColorArray([_pal.rock, _pal.rock.lightened(0.2), _pal.rock, _pal.rock, _pal.water_shallow]), Transform3D(Basis.IDENTITY, Vector3(0.62, 0.2, 0.35)), _rng, 0.02)
	LowPolyShapes.limb(b, Vector3(-0.8, 0.1, 0.78), Vector3(-0.8, 1.75, 0.78), 0.035, 0.025, 6, _pal.wood, _rng)
	b.double_tri(Vector3(-0.8, 1.72, 0.78), Vector3(-0.8, 1.44, 0.78), Vector3(-0.8, 1.58, 1.2), _pal.accent, Vector3.RIGHT, 0.008)
	# Corps assis : jambes pliées, gilet, bras vers la canne.
	var shirt: Color = _pal.flower_yellow.lerp(_pal.wood, 0.35)
	var trousers: Color = _pal.water_deep.darkened(0.15)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(sx * 0.09, 0.7, 0.26), Vector3(sx * 0.14, 0.68, -0.12), 0.085, 0.07, 6, trousers, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 0.14, 0.67, -0.12), Vector3(sx * 0.14, 0.3, -0.14), 0.07, 0.06, 6, trousers, _rng)
		_box(b, Vector3(sx * 0.14, 0.25, -0.2), Vector3(0.13, 0.11, 0.28), _pal.wood.darkened(0.45), 0.03)
		LowPolyShapes.limb(b, Vector3(sx * 0.21, 1.14, 0.2), Vector3(sx * 0.25, 0.9, 0.06), 0.065, 0.055, 6, shirt, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 0.25, 0.9, 0.06), Vector3(sx * 0.04, 0.88, -0.2), 0.05, 0.04, 6, _pal.skin, _rng)
		LowPolyShapes.blob(b, Vector3(sx * 0.04, 0.88, -0.2), Vector3(0.05, 0.05, 0.055), 0, _pal.skin, null, 0.0, 0.0)
	LowPolyShapes.blob(b, Vector3(0.0, 0.98, 0.24), Vector3(0.23, 0.33, 0.19), 1, shirt, _rng, 0.03, 0.02)
	LowPolyShapes.blob(b, Vector3(0.0, 0.96, 0.29), Vector3(0.24, 0.3, 0.17), 1, _pal.grass.darkened(0.4), _rng, 0.03, 0.02)
	_add(h.root, b)
	# Tête : barbe blanche et grand chapeau de paille.
	_fisher_head = _node(h.root, Vector3(0.0, 1.3, 0.2))
	var c := LowPolyMesh.new()
	LowPolyShapes.blob(c, Vector3(0.0, 0.12, 0.0), Vector3(0.135, 0.155, 0.14), 1, _pal.skin, _rng, 0.02, 0.015)
	LowPolyShapes.blob(c, Vector3(0.0, 0.03, -0.07), Vector3(0.115, 0.12, 0.09), 1, _pal.foam, _rng, 0.06, 0.02)
	LowPolyShapes.blob(c, Vector3(0.0, 0.12, -0.145), Vector3(0.03, 0.032, 0.035), 0, _pal.skin.darkened(0.08), null, 0.0, 0.0)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(c, Vector3(sx * 0.052, 0.155, -0.125), Vector3(0.014, 0.018, 0.012), 0, _pal.text, null, 0.0, 0.0)
	var straw: Color = _pal.sand.lerp(_pal.flower_yellow, 0.35)
	LowPolyShapes.lathe(c, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, -0.03), Vector2(0.3, 0.0), Vector2(0.15, 0.04), Vector2(0.13, 0.15), Vector2(0.0, 0.17)]), 11,
		PackedColorArray([straw.darkened(0.12), straw, straw, straw.lightened(0.06), straw]),
		Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.2, 0.01)), _rng, 0.03)
	LowPolyShapes.lathe(c, PackedVector2Array([Vector2(0.153, 0.04), Vector2(0.148, 0.08)]), 11, PackedColorArray([_pal.accent]),
		Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0.0, 0.2, 0.01)), null, 0.0)
	_add(_fisher_head, c)
	var bob: Vector2 = p + out * 3.4
	_zone.reserve(bob, 0.8)
	_fisher_rig = _make_rig(h, Vector3(0.0, 0.88, -0.2), Vector3(0.0, 0.95, -1.9), Vector3(bob.x, 0.0, bob.y), _pal.wood.darkened(0.2), _pal.accent)


func _animate_fisher(h: Helper, _delta: float) -> void:
	h.root.rotation.z = 0.02 * sin(_time * 0.9)
	_animate_rig(_fisher_rig, h.busy, true)
	# Il suit son bouchon, somnole un peu, et relève la tête quand ça mord.
	var awake: float = AnimMath.bump(h.busy, 0.0, CATCH_TIME)
	var nod: float = pow(maxf(sin(_time * 0.31), 0.0), 6.0)
	_fisher_head.rotation = Vector3(-0.1 - 0.28 * nod * (1.0 - awake) + 0.22 * awake, 0.3 * sin(_time * 0.23) * (1.0 - awake), 0.04 * sin(_time * 0.5))


# --- Moulinet auto -------------------------------------------------------------------

## Trépied au bord du grand ponton, en retrait du siège : la canne de rechange pêche quand le joueur ne pêche pas.
func _build_auto_reel() -> void:
	var h: Helper = _helpers[&"moulinet_auto"]
	var dir: Vector2 = _zone.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	var p: Vector2 = _zone.dock_root() - dir * (_zone.dock_length - 2.6) - side * 0.74
	var out: Vector2 = (-side - dir * 0.35).normalized()
	h.root.position = Vector3(p.x, _zone.deck_height, p.y)
	h.root.basis = Basis.looking_at(Vector3(out.x, 0.0, out.y), Vector3.UP)
	var b := LowPolyMesh.new()
	var metal: Color = _pal.rock.darkened(0.2)
	var top := Vector3(0.0, 0.66, 0.0)
	for k in 3:
		var a: float = TAU * k / 3.0 + PI / 6.0
		LowPolyShapes.limb(b, top, Vector3(cos(a) * 0.2, 0.02, sin(a) * 0.2), 0.022, 0.026, 5, _pal.wood.darkened(0.15), _rng)
	_box(b, top + Vector3(0.0, 0.04, 0.02), Vector3(0.12, 0.1, 0.2), metal)
	# Boîtier du moteur, avec son voyant.
	_box(b, top + Vector3(0.0, 0.0, 0.24), Vector3(0.2, 0.24, 0.2), _pal.water_deep, 0.03)
	_box(b, top + Vector3(0.0, 0.14, 0.24), Vector3(0.14, 0.04, 0.14), _pal.panel, 0.015)
	_add(h.root, b)
	var glow := LowPolyMesh.new()
	LowPolyShapes.blob(glow, top + Vector3(0.0, 0.18, 0.24), Vector3(0.03, 0.025, 0.03), 0, _pal.flower_yellow, null, 0.0, 0.0)
	LowPolyShapes.make_instance(h.root, glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)
	_crank = _node(h.root, top + Vector3(0.11, 0.0, 0.24))
	var c := LowPolyMesh.new()
	LowPolyShapes.limb(c, Vector3.ZERO, Vector3(0.05, 0.0, 0.0), 0.018, 0.018, 5, metal, _rng)
	LowPolyShapes.limb(c, Vector3(0.05, 0.0, 0.0), Vector3(0.05, 0.12, 0.0), 0.014, 0.014, 5, metal, _rng)
	LowPolyShapes.blob(c, Vector3(0.08, 0.12, 0.0), Vector3(0.035, 0.022, 0.022), 0, _pal.accent, null, 0.0, 0.0)
	_add(_crank, c)
	var bob: Vector2 = p + out * 4.4
	_zone.reserve(bob, 0.9)
	_reel_rig = _make_rig(h, top + Vector3(0.0, 0.1, 0.0), Vector3(0.0, 1.05, -1.9), Vector3(bob.x, 0.0, bob.y), _pal.water_deep, _pal.flower_yellow)


func _animate_auto_reel(h: Helper, delta: float) -> void:
	var working: bool = EconomyManager.is_helper_working(&"moulinet_auto")
	var wanted: float = (9.0 if h.busy < CATCH_TIME else 1.2) if working else 0.0
	_crank_speed = AnimMath.damp(_crank_speed, wanted, 5.0, delta)
	_crank.rotation.x = fposmod(_crank.rotation.x + _crank_speed * delta, TAU)
	# Au repos, la canne se relève : on voit que le moulinet attend.
	_reel_rig.rest = AnimMath.damp(_reel_rig.rest, 0.0 if working else 0.3, 4.0, delta)
	_animate_rig(_reel_rig, h.busy, working)


# --- Nasse ---------------------------------------------------------------------------

## Panier d'osier à demi immergé, tenu par deux flotteurs et signalé par un petit drapeau.
func _build_trap() -> void:
	var h: Helper = _helpers[&"nasse"]
	var p: Vector2 = _water_point([0.62, 0.85, 1.1, -0.95, -1.4], 4.2, 1.3)
	_zone.reserve(p, 1.8)
	h.root.position = Vector3(p.x, 0.0, p.y)
	h.root.rotation.y = 0.6
	var b := LowPolyMesh.new()
	var wicker: Color = _pal.wood.lightened(0.28)
	var lying := Basis(Vector3.BACK, PI * 0.5)   # axe du panier selon X
	for k in 5:
		var x: float = -0.5 + k * 0.25
		var r: float = 0.34 if k > 0 and k < 4 else 0.27
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(r - 0.025, -0.02), Vector2(r + 0.02, -0.02), Vector2(r + 0.02, 0.03), Vector2(r - 0.025, 0.03), Vector2(r - 0.025, -0.02)]), 12,
			PackedColorArray([wicker.darkened(0.12)]), Transform3D(lying, Vector3(x, 0.08, 0.0)), _rng, 0.04)
	for k in 12:
		var a: float = TAU * k / 12.0
		var ring := Vector3(0.0, sin(a), cos(a))
		for part in 4:
			var x0: float = -0.5 + part * 0.25
			var r0: float = 0.27 if part == 0 else 0.34
			var r1: float = 0.27 if part == 3 else 0.34
			LowPolyShapes.limb(b, ring * r0 + Vector3(x0, 0.08, 0.0), ring * r1 + Vector3(x0 + 0.25, 0.08, 0.0), 0.012, 0.012, 4, wicker, _rng)
	for sz: float in [-1.0, 1.0]:
		LowPolyShapes.blob(b, Vector3(0.0, 0.04, sz * 0.5), Vector3(0.34, 0.13, 0.13), 1, _pal.accent, _rng, 0.03)
		for sx: float in [-0.25, 0.25]:
			LowPolyShapes.limb(b, Vector3(sx, 0.1, sz * 0.3), Vector3(sx, 0.06, sz * 0.5), 0.016, 0.016, 4, _pal.sand)
	LowPolyShapes.limb(b, Vector3(0.0, 0.38, 0.0), Vector3(0.0, 1.15, 0.0), 0.016, 0.012, 5, _pal.wood, _rng)
	b.double_tri(Vector3(0.0, 1.13, 0.0), Vector3(0.0, 0.89, 0.0), Vector3(0.34, 1.01, 0.0), _pal.flower_yellow, Vector3.BACK, 0.008)
	_add(h.root, b)


func _animate_trap(h: Helper) -> void:
	var shake: float = AnimMath.bump(h.busy, 0.0, CATCH_TIME)
	var p: Vector3 = h.root.position
	h.root.position.y = _zone.water.height_at(p) + 0.16 * shake
	h.root.rotation = Vector3(0.05 * sin(_time * 1.1) + 0.22 * shake * sin(_time * 19.0), 0.6, 0.06 * sin(_time * 0.8 + 1.0) + 0.12 * shake * sin(_time * 15.0))


# --- Bateau --------------------------------------------------------------------------

## Petit chalutier qui fait une boucle au large, loin des lignes des trois spots.
func _build_boat() -> void:
	var h: Helper = _helpers[&"bateau"]
	var best: float = -1.0
	for a: float in [-1.15, -0.95, 0.95, -2.4]:
		var d: Vector2 = _dir(a)
		var c: Vector2 = _zone.shore_along(d) - d * 9.5
		var along := Vector2(-d.y, d.x)
		var k: float = 1.0
		while k > 0.35 and not _loop_is_free(c, along, k):
			k -= 0.1
		if k > best:
			best = k
			_boat_center = c
			_boat_along = along
	_boat_radii *= maxf(best, 0.35)
	_zone.reserve(_boat_center, _boat_radii.x + 1.9)
	var hull := LowPolyMesh.new()
	var t := Transform3D(Basis.from_scale(Vector3.ONE * BOAT_SCALE), Vector3.ZERO)
	_zone.decor.boat_hull(hull, t, _pal.water_deep.lerp(_pal.water_shallow, 0.4))
	_add(h.root, hull)
	var b := LowPolyMesh.new()
	# Timonerie à l'arrière, cheminée, mât.
	_box(b, Vector3(0.0, 0.95, -1.25), Vector3(1.0, 1.0, 0.95), _pal.panel, 0.05)
	_box(b, Vector3(0.0, 1.5, -1.25), Vector3(1.22, 0.1, 1.18), _pal.accent, 0.03)
	for sx: float in [-1.0, 1.0]:
		_box(b, Vector3(sx * 0.5, 1.12, -1.25), Vector3(0.03, 0.34, 0.46), _pal.wood.darkened(0.2), 0.01)
	_box(b, Vector3(0.0, 1.12, -0.77), Vector3(0.68, 0.36, 0.03), _pal.wood.darkened(0.2), 0.01)
	LowPolyShapes.limb(b, Vector3(0.3, 1.5, -1.5), Vector3(0.3, 1.95, -1.5), 0.08, 0.09, 8, _pal.text.lightened(0.15), _rng)
	LowPolyShapes.limb(b, Vector3(0.0, 0.4, 0.15), Vector3(0.0, 2.35, 0.15), 0.05, 0.035, 6, _pal.wood, _rng)
	b.double_tri(Vector3(0.0, 2.33, 0.15), Vector3(0.0, 2.05, 0.15), Vector3(0.0, 2.19, -0.3), _pal.accent, Vector3.RIGHT, 0.008)
	# Caisses de pont.
	for k in 2:
		_box(b, Vector3(-0.22 + k * 0.46, 0.42, 1.05), Vector3(0.4, 0.3, 0.36), _pal.wood.lightened(0.2), 0.02, Basis(Vector3.UP, 0.15 - k * 0.3))
	_add(h.root, b)
	var glow := LowPolyMesh.new()
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.beveled_box(glow, Transform3D(Basis.IDENTITY, Vector3(sx * 0.515, 1.12, -1.25)), Vector3(0.03, 0.26, 0.38), 0.01, _pal.sun)
	LowPolyShapes.beveled_box(glow, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.12, -0.755)), Vector3(0.58, 0.28, 0.03), 0.01, _pal.sun)
	LowPolyShapes.blob(glow, Vector3(0.0, 2.4, 0.15), Vector3(0.06, 0.07, 0.06), 0, _pal.flower_yellow, null, 0.0, 0.0)
	LowPolyShapes.make_instance(h.root, glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)
	# Bras de levage et son filet, sur tribord.
	_boom = _node(h.root, Vector3(0.0, 1.5, 0.15))
	var n := LowPolyMesh.new()
	LowPolyShapes.limb(n, Vector3.ZERO, Vector3(1.75, 0.45, 0.0), 0.04, 0.028, 6, _pal.wood.lightened(0.1), _rng)
	LowPolyShapes.limb(n, Vector3(1.72, 0.42, 0.0), Vector3(1.72, -0.55, 0.0), 0.01, 0.01, 4, _pal.sand)
	LowPolyShapes.lathe(n, PackedVector2Array([Vector2(0.04, -1.2), Vector2(0.22, -1.05), Vector2(0.26, -0.8), Vector2(0.06, -0.52)]), 8,
		PackedColorArray([_pal.sand.darkened(0.1), _pal.sand, _pal.sand.darkened(0.06)]), Transform3D(Basis.IDENTITY, Vector3(1.72, 0.0, 0.0)), _rng, 0.05)
	_add(_boom, n)
	_place_boat(h)


func _loop_is_free(c: Vector2, along: Vector2, k: float) -> bool:
	for i in 12:
		var a: float = TAU * i / 12.0
		var p: Vector2 = c + (along * cos(a) * _boat_radii.x + along.orthogonal() * sin(a) * _boat_radii.y) * k
		if not _zone.is_free(p, 1.7) or _zone.pond_sdf(p) > -2.5:
			return false
	return true


func _boat_point(s: float) -> Vector2:
	return _boat_center + _boat_along * cos(s) * _boat_radii.x + _boat_along.orthogonal() * sin(s) * _boat_radii.y


func _place_boat(h: Helper) -> void:
	var p: Vector2 = _boat_point(_boat_s)
	var ahead: Vector2 = _boat_point(_boat_s + 0.05) - p
	var at := Vector3(p.x, 0.0, p.y)
	at.y = _zone.water.height_at(at) if _zone.water.is_inside_tree() else 0.0
	h.root.position = at
	h.root.rotation = Vector3(0.025 * sin(_time * 0.9), atan2(ahead.x, ahead.y), 0.035 * sin(_time * 0.7 + 0.5))


func _animate_boat(h: Helper, delta: float) -> void:
	# Même vitesse partout sur l'ovale ; il ralentit pour remonter son filet.
	var haul: float = AnimMath.bump(h.busy, 0.0, CATCH_TIME)
	var step: float = (_boat_point(_boat_s + 0.02) - _boat_point(_boat_s)).length() / 0.02
	_boat_s = fposmod(_boat_s + delta * lerpf(0.75, 0.25, haul) / maxf(step, 0.2), TAU)
	_place_boat(h)
	_boom.rotation = Vector3(0.0, 0.1 * sin(_time * 0.6), 0.6 * haul - 0.18 + 0.03 * sin(_time * 1.3))
	_wake -= delta
	if _wake <= 0.0:
		_wake = 1.1
		var at: Vector3 = h.root.global_transform * Vector3(0.0, 0.0, -2.0)
		Ripple.spawn(self, Vector3(at.x, _zone.water.height_at(at) + 0.03, at.z), 1.1, 1.8, 0.94)


# --- Drone ---------------------------------------------------------------------------

## Drone à quatre rotors qui patrouille au-dessus de l'étang et plonge son panier au bout d'un câble.
func _build_drone() -> void:
	var h: Helper = _helpers[&"drone"]
	var b := LowPolyMesh.new()
	var dark: Color = _pal.text.lightened(0.12)
	LowPolyShapes.blob(b, Vector3.ZERO, Vector3(0.26, 0.13, 0.32), 1, _pal.panel, _rng, 0.02, 0.02)
	_box(b, Vector3(0.0, 0.11, 0.0), Vector3(0.2, 0.06, 0.3), _pal.accent, 0.02)
	LowPolyShapes.blob(b, Vector3(0.0, -0.05, -0.27), Vector3(0.07, 0.07, 0.07), 1, dark, null, 0.0, 0.0)
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.limb(b, Vector3(sx * 0.16, -0.08, 0.2), Vector3(sx * 0.24, -0.27, 0.2), 0.014, 0.014, 4, dark, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 0.16, -0.08, -0.2), Vector3(sx * 0.24, -0.27, -0.2), 0.014, 0.014, 4, dark, _rng)
		LowPolyShapes.limb(b, Vector3(sx * 0.24, -0.27, -0.28), Vector3(sx * 0.24, -0.27, 0.28), 0.016, 0.016, 4, dark, _rng)
		for sz: float in [-1.0, 1.0]:
			var motor := Vector3(sx * 0.48, 0.06, sz * 0.46)
			LowPolyShapes.limb(b, Vector3(sx * 0.14, 0.02, sz * 0.16), motor, 0.03, 0.024, 5, _pal.rock.lightened(0.1), _rng)
			LowPolyShapes.limb(b, motor - Vector3(0.0, 0.03, 0.0), motor + Vector3(0.0, 0.07, 0.0), 0.045, 0.04, 7, dark, _rng)
			var rotor := _node(h.root, motor + Vector3(0.0, 0.11, 0.0))
			var r := LowPolyMesh.new()
			_box(r, Vector3.ZERO, Vector3(0.56, 0.012, 0.045), _pal.rock.lightened(0.3), 0.004)
			LowPolyShapes.make_instance(rotor, r.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
			_rotors.append(rotor)
	_add(h.root, b)
	var glow := LowPolyMesh.new()
	for sx: float in [-1.0, 1.0]:
		LowPolyShapes.blob(glow, Vector3(sx * 0.2, 0.02, -0.24), Vector3(0.03, 0.025, 0.02), 0, _pal.flower_yellow, null, 0.0, 0.0)
	LowPolyShapes.make_instance(h.root, glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)
	var l := LowPolyMesh.new()
	LowPolyShapes.limb(l, Vector3.ZERO, Vector3.UP, 0.008, 0.008, 4, dark, null, 0.0, 0.0)
	_tether = LowPolyShapes.make_instance(self, l.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
	_bucket = _node(self, Vector3.ZERO)
	var k := LowPolyMesh.new()
	LowPolyShapes.lathe(k, PackedVector2Array([Vector2(0.0, -0.26), Vector2(0.14, -0.26), Vector2(0.22, 0.0), Vector2(0.18, 0.0), Vector2(0.11, -0.22), Vector2(0.0, -0.22)]), 9,
		PackedColorArray([_pal.wood.lightened(0.2), _pal.wood.lightened(0.3), _pal.wood, _pal.wood, _pal.wood.darkened(0.1)]), Transform3D.IDENTITY, _rng, 0.04)
	for a: float in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		LowPolyShapes.limb(k, Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.2), Vector3(0.0, 0.3, 0.0), 0.008, 0.008, 4, _pal.sand)
	_add(_bucket, k)
	h.extras.append(_tether)
	h.extras.append(_bucket)


func _drone_point(t: float) -> Vector3:
	var c: Vector2 = _zone.pond_center
	return Vector3(c.x + 9.0 * cos(t * 0.13), 4.3 + 0.35 * sin(t * 0.8), c.y + 5.5 * sin(t * 0.26))


func _animate_drone(h: Helper, delta: float) -> void:
	for i in _rotors.size():
		_rotors[i].rotation.y = fposmod(_rotors[i].rotation.y + delta * (31.0 if i % 2 == 0 else -31.0), TAU)
	var p: Vector3 = _drone_point(_time)
	var v: Vector3 = _drone_point(_time + 0.2) - p
	h.root.position = p
	# Il pique légèrement dans le sens de la marche (-Z devant).
	h.root.rotation = Vector3(-0.1, atan2(-v.x, -v.z), 0.05 * sin(_time * 1.3))
	var dip: float = smoothstep(0.0, 1.0, AnimMath.bump(h.busy, 0.0, CATCH_TIME))
	var low: float = _zone.water.height_at(p) + 0.12
	var bucket := Vector3(p.x - v.x * 0.5, lerpf(p.y - 1.5, low, dip), p.z - v.z * 0.5)
	_bucket.global_position = bucket
	_bucket.rotation = Vector3(0.1 * sin(_time * 1.9), 0.0, 0.1 * sin(_time * 1.5))
	var hook: Vector3 = p - Vector3(0.0, 0.12, 0.0)
	_stretch(_tether, hook, bucket + Vector3(0.0, 0.29, 0.0) - hook)
