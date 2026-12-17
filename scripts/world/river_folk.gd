class_name RiverFolk
extends Node3D
## Folklore de la Rivière (zone 2) : les lavandières de nuit.
##   Lavoir couvert sur la rive sud : pierres à laver, garde-genoux, battoirs, panier de linge, lanterne.
##   Linceuls blancs qui sèchent sur des cordes, surtout sur la rive d'en face ; ils ondulent au vent.
##   Moulin de la rive nord : sa roue tourne à l'envers, à contre-courant, en grinçant.
##   Pont rompu des noyés : l'arche du milieu est tombée dans l'eau ; sur la culée de la rive sud, des plaques,
##   des croix, une couronne et des bougies pour ceux que la rivière a pris.
##   Lavandières : silhouettes pâles agenouillées au bord de l'eau, qui battent le linge. Le claquement des
##   battoirs arrive avec le retard du son. Quand on approche (ou qu'on les fixe longtemps), elles s'effacent
##   en chuchotant, et reviennent plus tard quand on s'est éloigné. De temps en temps, des battoirs claquent
##   au loin, sans personne en vue.

enum Fig { SHOWN, FADING, GONE }

const VANISH_NEAR: float = 16.0        ## plus près que ça (m), elle s'efface sous les yeux
const RETURN_FAR: float = 35.0         ## elle ne revient que si l'on est plus loin que ça
const SOUND_SPEED: float = 340.0       ## le claquement arrive avec le retard du son
const WHEEL_SPEED: float = 0.45        ## roue du moulin (rad/s), à contre-courant

var in_game: bool = false
var fishing: bool = false
## Ce qui a été posé (contrôle des tests) : lavoir, linceuls, moulin, pont, ex_voto, lavandieres.
var counts: Dictionary = {}
## Lavandières : { node, arm, mat, state, alpha, seen, limit, wait, strike, burst, pending, player, site }.
var washers: Array[Dictionary] = []

var _zone: RiverZone
var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _live := RandomNumberGenerator.new()
var _camera: Camera3D
var _fisher: Node3D
var _time: float = 0.0
var _glow: LowPolyMesh
var _sheets: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _candle_lights: Array[OmniLight3D] = []
var _wheel: Node3D
var _wheel_player: AudioStreamPlayer3D
var _creak_wait: float = 4.0
var _voice: AudioStreamPlayer3D
var _far_player: AudioStreamPlayer3D
var _far_wait: float = 20.0
var _far_claps: int = 0
var _far_gap: float = 0.0
var _washer_mesh: ArrayMesh
var _arm_mesh: ArrayMesh
var _flame_mesh: ArrayMesh


func build(zone: RiverZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 6611
	_live.randomize()
	_glow = LowPolyMesh.new()
	counts = {"lavoir": 0, "linceuls": 0, "moulin": 0, "pont": 0, "ex_voto": 0, "lavandieres": 0}
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = _pal.folk_flame
	var fb := LowPolyMesh.new()
	LowPolyShapes.lathe(fb, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.018, 0.02), Vector2(0.02, 0.04),
		Vector2(0.012, 0.07), Vector2(0.0, 0.1)]), 6, PackedColorArray([Color.WHITE]), Transform3D.IDENTITY)
	_flame_mesh = fb.commit(fm)
	_build_washer_meshes()
	_build_lavoir()
	_build_lines()
	_build_mill()
	_build_bridge()
	_build_washers()
	_voice = _player3d(Vector3.ZERO, 6.0)
	_far_player = _player3d(Vector3.ZERO, 30.0)
	LowPolyShapes.make_instance(self, _glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)


func watch(camera: Camera3D, fisher: Node3D) -> void:
	_camera = camera
	_fisher = fisher


# --- Lavoir --------------------------------------------------------------------------

func _build_lavoir() -> void:
	var t: Transform3D = _zone.lavoir_xform
	var b := LowPolyMesh.new()
	var stone: Color = _pal.hamlet_stone
	# Pierres à laver inclinées vers l'eau, sur un rebord maçonné.
	_box(b, t, Vector3(0.0, -0.15, 0.1), Vector3(6.4, 0.7, 1.6), stone.darkened(0.08))
	for k in 4:
		var slab := t * Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(-2.25 + k * 1.5, 0.12, -0.75))
		LowPolyShapes.beveled_box(b, slab, Vector3(1.4, 0.12, 0.85), 0.03, stone.lightened(0.04 * (k % 2)), _rng, 0.03)
	_box(b, t, Vector3(0.0, 0.3, 1.5), Vector3(6.4, 0.2, 2.2), stone.lerp(_pal.sand, 0.25))
	# Toit de tuiles sur quatre poteaux.
	var wood: Color = _pal.hamlet_timber
	for sx: float in [-2.9, 2.9]:
		for sz: float in [-0.25, 2.3]:
			LowPolyShapes.limb(b, t * Vector3(sx, 0.1, sz), t * Vector3(sx, 2.55, sz), 0.1, 0.09, 6, wood, _rng)
			var post: Vector3 = t * Vector3(sx, 0.0, sz)
			_zone.block(Vector2(post.x, post.z), 0.25)
	LowPolyShapes.limb(b, t * Vector3(-3.3, 3.25, 1.02), t * Vector3(3.3, 3.25, 1.02), 0.09, 0.09, 5, wood.darkened(0.1), _rng)
	for side: float in [-1.0, 1.0]:
		for sx: float in [-2.9, 2.9]:
			LowPolyShapes.limb(b, t * Vector3(sx, 2.5, 1.02 + side * 1.28), t * Vector3(sx, 3.22, 1.02), 0.06, 0.06, 5, wood, _rng)
		var tilt: float = -side * 0.5
		var slope := t * Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0.0, 2.88, 1.02 + side * 0.88))
		LowPolyShapes.beveled_box(b, slope, Vector3(7.0, 0.1, 2.05), 0.03, _pal.hamlet_slate, _rng, 0.04)
		for row in 4:
			var lip := t * Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0.0, 2.95 - row * 0.2 + 0.07, 1.02 + side * (0.25 + row * 0.5)))
			LowPolyShapes.beveled_box(b, lip, Vector3(7.02, 0.04, 0.08), 0.01, _pal.hamlet_slate.darkened(0.15), _rng, 0.03)
	# Garde-genoux de bois garnis de paille, battoirs, panier de linge.
	for sx: float in [-1.6, 1.4]:
		_box(b, t, Vector3(sx, 0.4, -0.05), Vector3(0.62, 0.3, 0.5), wood.lightened(0.08))
		LowPolyShapes.blob(b, t * Vector3(sx, 0.56, -0.05), Vector3(0.24, 0.05, 0.18), 0, _pal.folk_straw, _rng, 0.15)
	for k in 3:
		var at: Vector3 = Vector3(-0.4 + k * 0.55, 0.43, 0.7 + 0.1 * k)
		var paddle := t * Transform3D(Basis(Vector3.UP, 0.4 * k - 0.3), at)
		LowPolyShapes.beveled_box(b, paddle, Vector3(0.13, 0.03, 0.34), 0.01, wood.lightened(0.2), _rng)
		LowPolyShapes.limb(b, paddle * Vector3(0.0, 0.0, 0.17), paddle * Vector3(0.0, 0.0, 0.42), 0.02, 0.018, 5, wood.lightened(0.15), _rng)
	var basket := t * Transform3D(Basis.IDENTITY, Vector3(2.2, 0.4, 1.4))
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.38, 0.32), Vector2(0.35, 0.34)]), 9,
		PackedColorArray([_pal.folk_straw]), basket, _rng)
	LowPolyShapes.blob(b, basket * Vector3(0.0, 0.32, 0.0), Vector3(0.34, 0.14, 0.32), 1, _linen(), _rng, 0.2)
	_zone.block(Vector2(basket.origin.x, basket.origin.z), 0.4)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MASONRY))
	# Lanterne pendue à la panne faîtière.
	var hook: Vector3 = t * Vector3(0.0, 3.15, 1.02)
	var lb := LowPolyMesh.new()
	PondDecor.lantern(lb, _glow, hook, _pal)
	LowPolyShapes.make_instance(self, lb.commit(LowPolyShapes.MATTE))
	var lamp := OmniLight3D.new()
	lamp.position = hook - Vector3(0.0, 0.3, 0.0)
	lamp.light_color = _pal.lamp_light
	lamp.light_energy = 1.4
	lamp.omni_range = 5.0
	lamp.omni_attenuation = 1.6
	lamp.light_specular = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.set_meta(&"energy", 1.4)
	add_child(lamp)
	_candle_lights.append(lamp)
	LightHalo.attach(lamp, 0.7, 0.32)
	_zone.clear_grass(Vector2(t.origin.x, t.origin.z) + Vector2(t.basis.z.x, t.basis.z.z) * 1.4, 3.4)
	counts["lavoir"] = 1


# --- Linceuls --------------------------------------------------------------------------

## Cordes à linge : une derrière le lavoir, les autres sur la rive d'en face (vues depuis les spots).
func _build_lines() -> void:
	var places: Array[Vector3] = [Vector3(RiverZone.LAVOIR_X - 9.0, 1.0, 9.5)]
	for x: float in [-74.0, -36.0, -4.0, 32.0, 90.0]:
		places.append(Vector3(x, -1.0, _rng.randf_range(4.0, 7.0)))
	for p: Vector3 in places:
		var side: float = p.y
		var n: Vector2 = _zone.outward(p.x, side)
		var c: Vector2 = _zone.bank_point(p.x, side) + n * p.z
		var along: Vector2 = _zone.downstream(p.x).rotated(_rng.randf_range(-0.25, 0.25))
		if side > 0.0 and not _zone.is_free(c, 3.0):
			continue
		_clothesline(c, along)
		_zone.reserve(c, 3.6)
		counts["linceuls"] += 1


func _clothesline(c: Vector2, along: Vector2) -> void:
	var b := LowPolyMesh.new()
	var half: float = 2.6
	var ends: Array[Vector3] = []
	for k: float in [-1.0, 1.0]:
		var p: Vector2 = c + along * half * k
		var foot: Vector3 = _zone.ground_point(p)
		var lean := Vector3(_rng.randf_range(-0.08, 0.08), 2.15, _rng.randf_range(-0.08, 0.08))
		LowPolyShapes.limb(b, foot - Vector3(0.0, 0.2, 0.0), foot + lean, 0.07, 0.055, 6, _pal.folk_wood, _rng)
		ends.append(foot + lean - Vector3(0.0, 0.08, 0.0))
		_zone.block(p, 0.25)
	var prev: Vector3 = ends[0]
	for i in range(1, 9):
		var u: float = i / 8.0
		var q: Vector3 = ends[0].lerp(ends[1], u) - Vector3(0.0, sin(u * PI) * 0.22, 0.0)
		LowPolyShapes.limb(b, prev, q, 0.012, 0.012, 4, _pal.folk_rope)
		prev = q
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))
	# Trois draps, chacun pendu à la corde par son bord haut : ils ondulent séparément.
	for k in 3:
		var u: float = 0.2 + 0.3 * k
		var top: Vector3 = ends[0].lerp(ends[1], u) - Vector3(0.0, sin(u * PI) * 0.22, 0.0)
		var node := Node3D.new()
		node.position = top
		node.rotation.y = atan2(along.x, along.y) - PI * 0.5
		node.set_meta(&"phase", _rng.randf() * TAU)
		add_child(node)
		LowPolyShapes.make_instance(node, _sheet_mesh(_rng.randf_range(1.0, 1.35), _rng.randf_range(1.2, 1.6)), Transform3D.IDENTITY, false)
		_sheets.append(node)


## Drap pendu : maillage plissé, accroché par son bord haut (Y = 0), le long de X.
func _sheet_mesh(w: float, h: float) -> ArrayMesh:
	var b := LowPolyMesh.new()
	var col: Color = _linen()
	var cols: int = 4
	var rows: int = 4
	var pts: Array[Vector3] = []
	for j in rows + 1:
		for i in cols + 1:
			var fold: float = sin(i * 2.4 + j * 0.7) * 0.06 * (j / float(rows))
			pts.append(Vector3((i / float(cols) - 0.5) * w, -h * j / float(rows) - absf(i - cols * 0.5) * 0.03 * j, fold))
	for j in rows:
		for i in cols:
			var a: Vector3 = pts[j * (cols + 1) + i]
			var bq: Vector3 = pts[j * (cols + 1) + i + 1]
			var c2: Vector3 = pts[(j + 1) * (cols + 1) + i + 1]
			var d: Vector3 = pts[(j + 1) * (cols + 1) + i]
			var tone: Color = LowPolyShapes.shade(col, _rng, 0.03).darkened(0.03 * j)
			b.double_tri(a, bq, c2, tone, Vector3.BACK, 0.003)
			b.double_tri(a, c2, d, tone, Vector3.BACK, 0.003)
	return b.commit(LowPolyShapes.MATTE)


func _linen() -> Color:
	return _pal.folk_bone.lerp(_pal.foam, 0.45)


# --- Moulin ----------------------------------------------------------------------------

## Moulin de pierre sur la rive nord ; sa roue, au bord de l'eau, tourne à contre-courant.
func _build_mill() -> void:
	var t: Transform3D = _zone.mill_xform
	var b := LowPolyMesh.new()
	var stone: Color = _pal.hamlet_stone.darkened(0.05)
	const H: float = 6.6  # centre du bâtiment, en retrait de la berge
	_box(b, t, Vector3(0.0, 1.6, H), Vector3(5.2, 4.2, 4.6), stone)
	_box(b, t, Vector3(0.0, -0.3, H), Vector3(5.5, 0.5, 4.9), stone.darkened(0.12))
	for side: float in [-1.0, 1.0]:
		var slope := t * Transform3D(Basis(Vector3.RIGHT, side * 0.62), Vector3(0.0, 4.55, H + side * 1.32))
		LowPolyShapes.beveled_box(b, slope, Vector3(5.8, 0.14, 3.15), 0.04, _pal.hamlet_slate, _rng, 0.04)
	# Pignons triangulaires.
	for sx: float in [-2.6, 2.6]:
		var out: Vector3 = t.basis.x * signf(sx)
		b.tri(t * Vector3(sx, 3.7, H - 2.3), t * Vector3(sx, 3.7, H + 2.3), t * Vector3(sx, 5.45, H), stone, out)
	# Porte et fenêtre faiblement éclairée, côté rivière.
	_box(b, t, Vector3(1.4, 0.75, H - 2.32), Vector3(0.95, 1.7, 0.08), _pal.hamlet_timber.darkened(0.2))
	LowPolyShapes.beveled_box(_glow, t * Transform3D(Basis.IDENTITY, Vector3(-1.0, 2.3, H - 2.34)), Vector3(0.6, 0.55, 0.05), 0.01,
		_pal.hamlet_window.darkened(0.35))
	# Coursier de bois qui amène l'eau sous la roue, et l'axe qui entre dans le mur.
	_box(b, t, Vector3(-0.6, 3.5 - t.origin.y, (H - 2.3) * 0.5), Vector3(0.24, 0.24, H - 2.3), _pal.hamlet_timber)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MASONRY))
	for k in 6:
		var w: Vector3 = t * Vector3(-2.6 + k * 1.04, 0.0, H)
		_zone.block(Vector2(w.x, w.z), 2.4)
	# La roue : axe le long de +Z (vers le moulin) ; tourner autour de +Z fait remonter le bas de la roue vers l'amont.
	_wheel = Node3D.new()
	_wheel.transform = t * Transform3D(Basis.IDENTITY, Vector3(-0.6, 1.15 - t.origin.y + 0.2, -0.35))
	add_child(_wheel)
	var wb := LowPolyMesh.new()
	var timber: Color = _pal.hamlet_timber.lightened(0.05)
	var r: float = 2.0
	var spokes: int = 12
	for ring: float in [-0.35, 0.35]:
		for k in spokes:
			var a0: float = TAU * k / spokes
			var a1: float = TAU * (k + 1) / spokes
			LowPolyShapes.limb(wb, Vector3(cos(a0) * r, sin(a0) * r, ring), Vector3(cos(a1) * r, sin(a1) * r, ring), 0.06, 0.06, 4, timber)
	for k in 6:
		var a: float = TAU * k / 6.0
		LowPolyShapes.limb(wb, Vector3(0.0, 0.0, 0.0), Vector3(cos(a) * r, sin(a) * r, 0.0), 0.06, 0.05, 4, timber.darkened(0.1))
	for k in spokes:
		var a: float = TAU * (k + 0.5) / spokes
		var paddle := Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a) * (r - 0.1), sin(a) * (r - 0.1), 0.0))
		LowPolyShapes.beveled_box(wb, paddle, Vector3(0.5, 0.06, 0.78), 0.015, timber.darkened(0.05 * (k % 2)), _rng)
	LowPolyShapes.limb(wb, Vector3(0.0, 0.0, -0.5), Vector3(0.0, 0.0, 1.6), 0.12, 0.12, 6, timber.darkened(0.25))
	LowPolyShapes.make_instance(_wheel, wb.commit(LowPolyShapes.MATTE))
	_wheel_player = _player3d(_wheel.position, 8.0)
	counts["moulin"] = 1


# --- Pont rompu des noyés --------------------------------------------------------------

func _build_bridge() -> void:
	var sb: Vector2 = _zone.bridge_ends[0]
	var nb: Vector2 = _zone.bridge_ends[1]
	var u: Vector2 = (nb - sb).normalized()
	var length: float = sb.distance_to(nb)
	var z3 := Vector3(u.x, 0.0, u.y)
	var basis := Basis(Vector3.UP.cross(z3), Vector3.UP, z3)
	var at := func(s: float, y: float, x: float = 0.0) -> Vector3:
		var p: Vector2 = sb + u * s
		return Vector3(p.x, y, p.y) + basis.x * x
	var b := LowPolyMesh.new()
	var stone: Color = _pal.hamlet_stone.lerp(_pal.foam, 0.18)
	var deck: float = 3.2
	var width: float = 3.0
	var piers: Array[float] = [length * 0.3, length * 0.7]
	# Culées sur chaque rive.
	for k in 2:
		var s0: float = -2.4 if k == 0 else length - 1.0
		var s1: float = 1.0 if k == 0 else length + 2.4
		LowPolyShapes.beveled_box(b, Transform3D(basis, at.call((s0 + s1) * 0.5, deck * 0.5 - 0.6)), Vector3(width + 0.4, deck + 1.2, s1 - s0),
			0.06, stone.darkened(0.06), _rng, 0.04)
	# Piles dans le courant, avec leurs becs.
	for s: float in piers:
		LowPolyShapes.beveled_box(b, Transform3D(basis, at.call(s, deck * 0.5 - 1.6)), Vector3(width + 0.3, deck + 3.0, 1.5), 0.05, stone, _rng, 0.04)
		LowPolyShapes.blob(b, at.call(s, -0.2, 0.0) - basis.x * (width * 0.5 + 0.5), Vector3(0.6, 0.9, 0.75), 0, stone.darkened(0.1), _rng, 0.1)
	# Arches et tabliers des deux travées qui tiennent encore ; celle du milieu est tombée.
	for span: Vector2 in [Vector2(1.0, piers[0] - 0.75), Vector2(piers[1] + 0.75, length - 1.0)]:
		var mid: float = (span.x + span.y) * 0.5
		var half: float = (span.y - span.x) * 0.5
		LowPolyShapes.beveled_box(b, Transform3D(basis, at.call(mid, deck - 0.25)), Vector3(width, 0.5, span.y - span.x + 0.4), 0.04, stone, _rng, 0.04)
		for k in 9:
			var a: float = PI * (k + 0.5) / 9.0
			var y: float = 0.2 + sin(a) * minf(half, 2.3)
			var s: float = mid - cos(a) * half
			var stone_t := Transform3D(basis * Basis(Vector3.RIGHT, cos(a) * 0.9), at.call(s, y))
			LowPolyShapes.beveled_box(b, stone_t, Vector3(width, 0.36, 0.55), 0.03, stone.darkened(0.04 * (k % 2)), _rng, 0.04)
		# Tympans pleins entre l'arche et le tablier.
		for k in 4:
			var s2: float = span.x + (span.y - span.x) * (0.08 + 0.28 * k)
			var top_y: float = deck - 0.5
			var arch_y: float = 0.2 + sin(PI * (s2 - span.x) / (span.y - span.x)) * minf(half, 2.3)
			if top_y - arch_y > 0.3:
				LowPolyShapes.beveled_box(b, Transform3D(basis, at.call(s2, (top_y + arch_y) * 0.5)),
					Vector3(width - 0.1, top_y - arch_y, (span.y - span.x) * 0.25), 0.03, stone.lightened(0.03), _rng, 0.04)
	# Parapets, rompus au bout des travées.
	for k in 2:
		var s0: float = -2.2 if k == 0 else piers[1] - 0.2
		var s1: float = piers[0] + 0.3 if k == 0 else length + 2.2
		for side: float in [-1.0, 1.0]:
			LowPolyShapes.beveled_box(b, Transform3D(basis, at.call((s0 + s1) * 0.5, deck + 0.3, side * (width * 0.5 - 0.15))),
				Vector3(0.28, 0.6, s1 - s0), 0.04, stone.lightened(0.05), _rng, 0.04)
	# Éboulis de l'arche tombée, qui affleurent dans le courant.
	for k in 10:
		var s: float = lerpf(piers[0] + 1.0, piers[1] - 1.0, _rng.randf())
		var p: Vector3 = at.call(s, -0.2 + _rng.randf_range(-0.2, 0.15), _rng.randf_range(-1.6, 1.6))
		LowPolyShapes.beveled_box(b, Transform3D(Basis(Vector3(_rng.randf(), _rng.randf(), _rng.randf()).normalized(), _rng.randf() * TAU), p),
			Vector3(_rng.randf_range(0.6, 1.1), 0.4, 0.55), 0.04, stone.darkened(0.12), _rng, 0.05)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MASONRY))
	# La culée sud barre le passage : on en fait le tour par le chemin de halage.
	for k in 7:
		var p: Vector2 = sb + u * lerpf(-2.0, 1.0, k / 6.0)
		_zone.block(p, width * 0.5 + 0.1)
	counts["pont"] = 1
	_build_ex_voto(at.call(-2.4, 0.0), -z3, basis)


## Ex-voto des noyés sur la face de la culée tournée vers le chemin : plaques, croix, couronne et bougies.
func _build_ex_voto(wall: Vector3, facing: Vector3, basis: Basis) -> void:
	var b := LowPolyMesh.new()
	var ground: float = _zone.ground_height(Vector2(wall.x, wall.z))
	var face: Basis = basis  # -Z vers le chemin
	var plaque_col: Color = _pal.folk_bone
	# Appareil de pierres : chaînes d'angle et corniche, pour que la culée se lise comme de la maçonnerie.
	var mason: Color = _pal.hamlet_stone.lerp(_pal.foam, 0.18)
	for row in 7:
		var y: float = ground - 0.2 + row * 0.42
		for side: float in [-1.0, 1.0]:
			var wide: float = 0.55 if row % 2 == 0 else 0.35
			var q := Transform3D(face, wall + face * Vector3(side * (1.72 - wide * 0.5), y, -0.05))
			LowPolyShapes.beveled_box(b, q, Vector3(wide, 0.38, 0.14), 0.03, mason.darkened(_rng.randf_range(0.0, 0.12)), _rng)
	LowPolyShapes.beveled_box(b, Transform3D(face, wall + face * Vector3(0.0, 3.12, -0.08)), Vector3(3.7, 0.22, 0.2), 0.03, mason.lightened(0.05), _rng)
	LowPolyShapes.beveled_box(b, Transform3D(face, wall + face * Vector3(0.0, ground + 0.05, -0.12)), Vector3(3.8, 0.3, 0.3), 0.04, mason.darkened(0.1), _rng)
	var plaques: Array[Vector3] = [Vector3(-0.9, 1.5, 0.0), Vector3(-0.25, 1.75, 0.0), Vector3(0.45, 1.45, 0.0), Vector3(1.05, 1.7, 0.0),
		Vector3(-0.6, 0.95, 0.0), Vector3(0.2, 1.05, 0.0), Vector3(0.95, 1.0, 0.0)]
	for p: Vector3 in plaques:
		var xf := Transform3D(face * Basis(Vector3.BACK, _rng.randf_range(-0.08, 0.08)), wall + face * (p + Vector3(0.0, ground, -0.04)))
		var size := Vector3(_rng.randf_range(0.28, 0.42), _rng.randf_range(0.2, 0.3), 0.04)
		LowPolyShapes.beveled_box(b, xf, size, 0.01, plaque_col.darkened(_rng.randf_range(0.0, 0.2)), _rng)
		for line in 2:
			LowPolyShapes.beveled_box(b, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.03 - line * 0.06, -0.022)),
				Vector3(size.x * (0.7 - 0.2 * line), 0.012, 0.008), 0.002, plaque_col.darkened(0.5))
		counts["ex_voto"] += 1
	# Inscription peinte au-dessus des plaques.
	var label := Label3D.new()
	label.text = "À nos noyés"
	label.font = UITheme.font(&"black")
	label.font_size = 48
	label.pixel_size = 0.004
	label.modulate = _pal.folk_bone.darkened(0.15)
	label.outline_size = 0
	label.shaded = true
	label.double_sided = false
	label.transform = Transform3D(Basis(-basis.x, Vector3.UP, facing),
		wall + face * Vector3(0.0, ground + 2.25, -0.05))
	add_child(label)
	# Croix de bois plantées au pied, couronne de fleurs fanées.
	for k in 3:
		var foot: Vector3 = wall + face * Vector3(-1.2 + k * 1.1, ground, -0.55 - 0.15 * (k % 2))
		var lean := Vector3(_rng.randf_range(-0.06, 0.06), 0.85, _rng.randf_range(-0.06, 0.06))
		LowPolyShapes.limb(b, foot - Vector3(0.0, 0.15, 0.0), foot + lean, 0.025, 0.022, 4, _pal.folk_wood)
		LowPolyShapes.limb(b, foot + lean * 0.72 - face.x * 0.2, foot + lean * 0.72 + face.x * 0.2, 0.022, 0.022, 4, _pal.folk_wood)
		counts["ex_voto"] += 1
	var wreath: Vector3 = wall + face * Vector3(0.05, ground + 0.55, -0.1)
	for k in 14:
		var a: float = TAU * k / 14.0
		var col: Color = [_pal.flower_violet.darkened(0.3), _pal.folk_paint, _pal.grass.darkened(0.3)][k % 3]
		LowPolyShapes.blob(b, wreath + face * Vector3(cos(a) * 0.28, sin(a) * 0.28, 0.0), Vector3(0.07, 0.07, 0.06), 0, col, _rng, 0.1)
	counts["ex_voto"] += 1
	# Bougies au pied du mur.
	var candles := Node3D.new()
	add_child(candles)
	for k in 6:
		var base: Vector3 = wall + face * Vector3(-0.9 + k * 0.36, ground, -0.3 - 0.12 * (k % 2))
		var h: float = _rng.randf_range(0.12, 0.3)
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.035, 0.0), Vector2(0.032, h), Vector2(0.0, h + 0.01)]), 6,
			PackedColorArray([_pal.folk_wax]), Transform3D(Basis.IDENTITY, base), _rng, 0.05)
		var flame := MeshInstance3D.new()
		flame.mesh = _flame_mesh
		flame.position = base + Vector3(0.0, h + 0.012, 0.0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		candles.add_child(flame)
		_flames.append(flame)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MASONRY))
	var lamp := OmniLight3D.new()
	lamp.position = wall + face * Vector3(0.0, ground + 0.5, -0.7)
	lamp.light_color = _pal.folk_flame
	lamp.light_energy = 1.1
	lamp.omni_range = 3.4
	lamp.light_specular = 0.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.set_meta(&"energy", 1.1)
	add_child(lamp)
	_candle_lights.append(lamp)
	LightHalo.attach(lamp, 0.45, 0.4)


# --- Lavandières -----------------------------------------------------------------------

## Silhouette agenouillée (coiffe blanche, châle, jupe étalée) et son bras qui tient le battoir.
## Repère : -Z vers l'eau ; le bras pivote autour de l'épaule (origine du bras).
func _build_washer_meshes() -> void:
	var b := LowPolyMesh.new()
	var robe: Color = _pal.folk_robe
	var shawl: Color = _pal.cloth_dark
	LowPolyShapes.blob(b, Vector3(0.0, 0.18, 0.1), Vector3(0.42, 0.2, 0.5), 1, robe, _rng, 0.08)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.24, 0.2), Vector2(0.22, 0.5), Vector2(0.17, 0.78), Vector2(0.1, 0.86),
		Vector2(0.0, 0.88)]), 8, PackedColorArray([shawl]), Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, 0.05, 0.05)), _rng, 0.03)
	var head := Vector3(0.0, 0.95, -0.22)
	LowPolyShapes.blob(b, head, Vector3(0.12, 0.14, 0.13), 1, _pal.folk_face, _rng, 0.04)
	LowPolyShapes.blob(b, head + Vector3(0.0, 0.04, 0.04), Vector3(0.16, 0.15, 0.15), 1, _linen(), _rng, 0.06)
	LowPolyShapes.blob(b, head + Vector3(0.0, -0.1, 0.1), Vector3(0.13, 0.05, 0.09), 0, _linen(), _rng, 0.05)
	# Bras gauche plongé dans l'eau, qui tient le linge.
	LowPolyShapes.limb(b, Vector3(-0.2, 0.72, -0.12), Vector3(-0.18, 0.2, -0.5), 0.05, 0.04, 5, shawl, _rng)
	LowPolyShapes.blob(b, Vector3(-0.1, 0.12, -0.6), Vector3(0.3, 0.05, 0.22), 1, _linen(), _rng, 0.2)
	_washer_mesh = b.commit(LowPolyShapes.MATTE)
	var a := LowPolyMesh.new()
	LowPolyShapes.limb(a, Vector3.ZERO, Vector3(0.0, -0.32, -0.28), 0.05, 0.04, 5, shawl, _rng)
	LowPolyShapes.blob(a, Vector3(0.0, -0.34, -0.31), Vector3(0.04, 0.04, 0.04), 0, _pal.folk_face, _rng)
	var paddle := Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0.0, -0.45, -0.52))
	LowPolyShapes.beveled_box(a, paddle, Vector3(0.12, 0.03, 0.34), 0.01, _pal.hamlet_timber.lightened(0.2), _rng)
	_arm_mesh = a.commit(LowPolyShapes.MATTE)


func _build_washers() -> void:
	var t: Transform3D = _zone.lavoir_xform
	var sites: Array[Transform3D] = []
	for sx: float in [-1.6, 1.4]:
		sites.append(t * Transform3D(Basis.IDENTITY, Vector3(sx, 0.36, 0.05)))
	for x: float in [-62.0, -14.0, 36.0]:
		var n: Vector2 = _zone.outward(x, -1.0)
		var p: Vector2 = _zone.bank_point(x, -1.0) + n * 0.35
		var z3 := Vector3(n.x, 0.0, n.y)  # dos à la rive, face à l'eau
		sites.append(Transform3D(Basis(Vector3.UP.cross(z3), Vector3.UP, z3), Vector3(p.x, maxf(_zone.ground_height(p), 0.0) - 0.05, p.y)))
	for site: Transform3D in sites:
		var node := Node3D.new()
		node.transform = site
		add_child(node)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
		var body := LowPolyShapes.make_instance(node, _washer_mesh, Transform3D.IDENTITY, false)
		body.material_override = mat
		var arm := Node3D.new()
		arm.position = Vector3(0.2, 0.74, -0.12)
		node.add_child(arm)
		var arm_mi := LowPolyShapes.make_instance(arm, _arm_mesh, Transform3D.IDENTITY, false)
		arm_mi.material_override = mat
		washers.append({"node": node, "arm": arm, "mat": mat, "state": Fig.SHOWN, "alpha": 0.85, "seen": 0.0,
			"limit": _live.randf_range(22.0, 40.0), "wait": 0.0, "strike": _live.randf_range(0.0, 3.0), "burst": 0,
			"pending": -1.0, "swing": 0.0, "player": _player3d(site.origin + Vector3(0.0, 0.5, 0.0), 7.0)})
		counts["lavandieres"] += 1


func _update_washers(delta: float) -> void:
	var calm: bool = GameOptions.reduce_flashes
	for w: Dictionary in washers:
		var node: Node3D = w["node"]
		var chest: Vector3 = node.global_position + Vector3(0.0, 0.6, 0.0)
		var near: float = Vector2(_fisher.global_position.x - chest.x, _fisher.global_position.z - chest.z).length()
		var seen: bool = _camera.is_position_in_frustum(chest) and _camera.global_position.distance_to(chest) < 120.0
		match int(w["state"]):
			Fig.SHOWN:
				w["alpha"] = move_toward(float(w["alpha"]), 0.85, delta * 0.15)
				w["seen"] = float(w["seen"]) + delta if seen else maxf(0.0, float(w["seen"]) - delta * 0.5)
				if near < VANISH_NEAR:
					w["state"] = Fig.FADING
					w["fade"] = 1.6
					_say(&"chuchotement", chest, -10.0)
				elif float(w["seen"]) > float(w["limit"]):
					w["state"] = Fig.FADING
					w["fade"] = 0.3  # fixée trop longtemps : elle pâlit lentement
				else:
					_beat(w, delta, near)
			Fig.FADING:
				w["alpha"] = move_toward(float(w["alpha"]), 0.0, delta * float(w["fade"]))
				if float(w["alpha"]) <= 0.0:
					w["state"] = Fig.GONE
					w["wait"] = _live.randf_range(45.0, 100.0)
					node.visible = false
			Fig.GONE:
				w["wait"] = float(w["wait"]) - delta
				if float(w["wait"]) <= 0.0 and near > RETURN_FAR and not seen:
					w["state"] = Fig.SHOWN
					w["alpha"] = 0.0
					w["seen"] = 0.0
					w["limit"] = _live.randf_range(22.0, 40.0)
					node.visible = true
		(w["mat"] as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0, float(w["alpha"]))
		# Le bras se lève puis frappe ; le claquement arrive avec le retard du son.
		var arm: Node3D = w["arm"]
		w["swing"] = maxf(0.0, float(w["swing"]) - delta * 3.2)
		var lift: float = sin(float(w["swing"]) * PI)
		arm.rotation.x = -0.1 + (1.6 if not calm else 0.9) * lift
		if float(w["pending"]) >= 0.0:
			w["pending"] = float(w["pending"]) - delta
			if float(w["pending"]) < 0.0:
				_clap(w["player"], -4.0)


func _beat(w: Dictionary, delta: float, near: float) -> void:
	w["strike"] = float(w["strike"]) - delta
	if float(w["strike"]) > 0.0:
		return
	if int(w["burst"]) <= 0:
		w["burst"] = _live.randi_range(4, 7)
		w["strike"] = _live.randf_range(2.0, 5.0)
		return
	w["burst"] = int(w["burst"]) - 1
	w["strike"] = _live.randf_range(0.5, 0.65)
	w["swing"] = 1.0
	if near < 80.0:
		w["pending"] = 0.3 + near / SOUND_SPEED


# --- Sons et animation -----------------------------------------------------------------

func _process(delta: float) -> void:
	if _zone == null:
		return
	_time += delta
	_wheel.rotate_object_local(Vector3.BACK, WHEEL_SPEED * delta)
	var gust: float = 0.6 + 0.4 * sin(_time * 0.23) * sin(_time * 0.61 + 1.0)
	for node: Node3D in _sheets:
		var ph: float = node.get_meta(&"phase")
		node.rotation.x = gust * (0.16 * sin(_time * 1.1 + ph) + 0.06 * sin(_time * 2.7 + ph * 2.0))
		node.rotation.z = gust * 0.04 * sin(_time * 0.8 + ph)
	for k in _flames.size():
		_flames[k].scale = Vector3(1.0, 1.0 + 0.2 * sin(_time * (7.0 + k % 4) + k) + 0.08 * sin(_time * 13.0 + k), 1.0)
	var calm: bool = GameOptions.reduce_flashes
	for lamp: OmniLight3D in _candle_lights:
		var wobble: float = 0.0 if calm else 0.1 * sin(_time * 9.0 + lamp.position.x * 7.0) + 0.05 * sin(_time * 17.0)
		lamp.light_energy = float(lamp.get_meta(&"energy")) * (1.0 + wobble) * (1.0 - 0.8 * PondDecor.dread)
	if not in_game or not is_instance_valid(_camera) or not is_instance_valid(_fisher):
		return
	_update_washers(delta)
	# La roue grince ; des battoirs claquent au loin, sans personne en vue.
	_creak_wait -= delta
	if _creak_wait <= 0.0:
		_creak_wait = _live.randf_range(5.0, 11.0)
		_say_at(_wheel_player, &"grincement", -10.0)
	_update_far_claps(delta)


func _update_far_claps(delta: float) -> void:
	if _far_claps > 0:
		_far_gap -= delta
		if _far_gap <= 0.0:
			_far_claps -= 1
			_far_gap = _live.randf_range(0.55, 0.7)
			_clap(_far_player, -2.0)
		return
	_far_wait -= delta
	if _far_wait > 0.0:
		return
	_far_wait = _live.randf_range(25.0, 60.0)
	var x: float = clampf(_fisher.global_position.x + _live.randf_range(-70.0, 70.0), -150.0, 150.0)
	var p: Vector2 = _zone.bank_point(x, -1.0)
	_far_player.global_position = Vector3(p.x, 0.5, p.y)
	_far_claps = _live.randi_range(3, 6)
	_far_gap = 0.0


func _clap(player: AudioStreamPlayer3D, volume_db: float) -> void:
	player.stream = AudioManager.stream(&"battoir")
	player.volume_db = volume_db
	player.pitch_scale = _live.randf_range(0.9, 1.1)
	player.play()


func _say(sound: StringName, at: Vector3, volume_db: float) -> void:
	_voice.global_position = at
	_say_at(_voice, sound, volume_db)


func _say_at(player: AudioStreamPlayer3D, sound: StringName, volume_db: float) -> void:
	if player.playing:
		return
	player.stream = AudioManager.stream(sound)
	player.volume_db = volume_db
	player.pitch_scale = _live.randf_range(0.9, 1.08)
	player.play()


func _player3d(at: Vector3, unit: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"Ambiance"
	p.unit_size = unit
	p.max_distance = 110.0
	p.position = at
	add_child(p)
	return p


func _box(b: LowPolyMesh, t: Transform3D, at: Vector3, size: Vector3, color: Color) -> void:
	LowPolyShapes.beveled_box(b, t * Transform3D(Basis.IDENTITY, at), size, 0.04, color, _rng, 0.03)
