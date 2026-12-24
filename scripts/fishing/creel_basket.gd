class_name CreelBasket
extends Node3D
## Bourriche d'osier posée à gauche du pêcheur assis : simple décor, elle se remplit avec les prises de la séance.

## Place par rapport au siège (mètres) : derrière la hanche gauche, sur le plat du ponton comme du rocher.
const OFFSET := Vector3(-0.55, 0.0, 0.48)
const MAX_FISH: int = 6

var _mesh: MeshInstance3D
var _tier: int = -1
var _shown_fish: int = -1
var _height: float = 0.2
## Prises tombées dedans depuis que le pêcheur s'est installé.
var _caught: int = 0
var _tween: Tween


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	add_child(_mesh)
	visible = false


## Hauteur de l'ouverture (repère monde) : là où glissent les prises.
func mouth() -> Vector3:
	return global_position + Vector3(0.0, _height * 0.9, 0.0)


func place_at(seat: Transform3D) -> void:
	global_transform = Transform3D(seat.basis.orthonormalized(), seat * OFFSET)
	_caught = 0
	refresh()
	visible = true
	_pop(0.2)


func put_away() -> void:
	if not visible:
		return
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_mesh, "scale", Vector3.ONE * 0.05, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void: visible = false)


## Une prise vient d'y tomber.
func receive() -> void:
	_caught += 1
	refresh()
	if visible:
		_pop(0.86)


## Reconstruit la bourriche seulement si son allure ou son remplissage a changé.
func refresh() -> void:
	var tier: int = 0
	var fish: int = clampi(ceili(_caught * 0.5), 0, MAX_FISH)
	if tier == _tier and fish == _shown_fish:
		return
	_tier = tier
	_shown_fish = fish
	_mesh.mesh = _build(tier, fish)


func _pop(from: float) -> void:
	_kill_tween()
	_mesh.scale = Vector3.ONE * from
	_tween = create_tween()
	_tween.tween_property(_mesh, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _kill_tween() -> void:
	if _tween != null:
		_tween.kill()


func _build(tier: int, fish: int) -> ArrayMesh:
	var pal: Palette = Palette.get_default()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var b := SmoothMesh.new()
	var r: float = 0.145 + 0.015 * tier
	var h: float = 0.2 + 0.03 * tier
	_height = h
	var wickers: Array[Color] = [pal.wood.lightened(0.2), pal.sand.darkened(0.15), pal.wood, pal.sand, pal.wood.darkened(0.3)]
	var wicker: Color = wickers[tier]
	# Panier ventru vraiment tressé : montants verticaux, et brins qui passent devant puis derrière, un rang sur deux.
	var belly := func(u: float) -> float: return r * (0.80 + 0.24 * sin(PI * minf(u * 1.05 + 0.02, 1.0)) - 0.06 * u)
	const STAKES: int = 18
	for s in STAKES:
		var a: float = TAU * s / STAKES
		var stake := PackedVector3Array()
		for i in 7:
			var u: float = i / 6.0
			stake.append(Vector3(cos(a) * belly.call(u), h * u, sin(a) * belly.call(u)))
		b.tube(stake, PackedFloat32Array([0.0042]), 5, wicker.darkened(0.25), SmoothMesh.Matter.WICKER)
	var rows: int = int(h / 0.0165)
	for i in rows:
		var u2: float = (i + 0.5) / rows
		var strand := PackedVector3Array()
		var steps: int = STAKES * 2
		for q in steps:
			var a2: float = TAU * q / steps
			var weave: float = 0.0062 * cos(a2 * STAKES * 0.5 + PI * (i % 2) + PI * 0.25)
			var out: float = belly.call(u2) + weave
			strand.append(Vector3(cos(a2) * out, h * u2 + 0.0012 * sin(a2 * 3.0 + i), sin(a2) * out))
		var tone: Color = wicker.lightened(0.07 * rng.randf()) if rng.randf() < 0.6 else wicker.darkened(0.16 * rng.randf())
		b.tube(strand, PackedFloat32Array([0.0086]), 6, tone, SmoothMesh.Matter.WICKER, true)
	# Fond et ombre du dedans, bourrelet torsadé en haut, sangle de cuir et sa boucle.
	b.lathe(PackedVector2Array([Vector2(0.0, 0.004), Vector2(r * 0.80, 0.004), Vector2(r * 0.84, 0.012)]), 20, wicker.darkened(0.45), SmoothMesh.Matter.WOOD)
	b.lathe(PackedVector2Array([Vector2(r * 0.80, h * 0.86), Vector2(r * 0.72, h * 0.72), Vector2(0.0, h * 0.70)]), 20, wicker.darkened(0.75),
		SmoothMesh.Matter.FLESH)
	for turn in 2:
		var rim := PackedVector3Array()
		for q in 48:
			var a3: float = TAU * q / 48.0
			var spin: float = a3 * 14.0 + PI * turn
			var out3: float = belly.call(1.0) + 0.0075 * cos(spin)
			rim.append(Vector3(cos(a3) * out3, h + 0.0075 * sin(spin), sin(a3) * out3))
		b.tube(rim, PackedFloat32Array([0.0082]), 6, wicker.darkened(0.08 + 0.10 * turn), SmoothMesh.Matter.WICKER, true)
	var strap := PackedVector3Array()
	for q in 17:
		var a4: float = PI * q / 16.0
		strap.append(Vector3(0.0, h * 0.97 + sin(a4) * r * 0.95, -cos(a4) * r * 0.86))
	b.tube(strap, PackedFloat32Array([0.0115]), 8, wicker.darkened(0.12), SmoothMesh.Matter.WICKER)
	for s2: float in [-1.0, 1.0]:
		b.lathe(PackedVector2Array([Vector2(0.015, -0.020), Vector2(0.0165, 0.0), Vector2(0.015, 0.020)]), 10, pal.wood.darkened(0.35),
			SmoothMesh.Matter.THREAD,
			Transform3D(Basis.IDENTITY, Vector3(0.0, h * 1.02, r * 0.86 * s2)))
	# Queues de poisson qui dépassent.
	for i in fish:
		var a5: float = TAU * i / MAX_FISH * 2.4 + 0.5
		var away := Vector3(cos(a5), 0.0, sin(a5))
		var root: Vector3 = away * r * 0.36 + Vector3(0.0, h * 0.70, 0.0)
		var dir: Vector3 = (Vector3.UP + away * 0.45).normalized()
		var long: float = rng.randf_range(0.095, 0.13)
		var tints: Array[Color] = [pal.water_shallow.darkened(0.2), pal.rock.lightened(0.3), pal.accent.lerp(pal.wood, 0.45)]
		var tint: Color = tints[i % 3]
		var side: Vector3 = dir.cross(away).normalized()
		var pose := Transform3D(Basis(side, dir, side.cross(dir)).scaled_local(Vector3(1.0, 1.0, 0.55)), root)
		b.lathe(PackedVector2Array([Vector2(0.036, 0.0), Vector2(0.031, long * 0.35), Vector2(0.018, long * 0.72), Vector2(0.0125, long * 0.95),
			Vector2(0.014, long)]),
			14, tint, SmoothMesh.Matter.SCALES, pose, 3)
		var tip: Vector3 = root + dir * long
		for s3: float in [-1.0, 1.0]:  # queue fourchue, deux lobes à rayons
			b.leaf(PackedVector3Array([tip - dir * 0.012, tip + dir * 0.016 + side * s3 * 0.012, tip + dir * 0.042 + side * s3 * 0.030,
				tip + dir * 0.062 + side * s3 * 0.044]),
				PackedFloat32Array([0.008, 0.014, 0.012, 0.002]), side + dir * 0.2, tint.lerp(pal.accent, 0.25).darkened(0.1), SmoothMesh.Matter.LEAF, 0.12)
	return b.commit()
