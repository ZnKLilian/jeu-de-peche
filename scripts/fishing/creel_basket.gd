class_name CreelBasket
extends Node3D
## Bourriche d'osier posée à gauche du pêcheur assis : elle grandit avec l'amélioration et se remplit avec les prises.

## Place par rapport au siège (mètres) : derrière la hanche gauche, sur le plat du ponton comme du rocher.
const OFFSET := Vector3(-0.55, 0.0, 0.48)
const MAX_FISH: int = 6

var _mesh: MeshInstance3D
var _tier: int = -1
var _shown_fish: int = -1
var _height: float = 0.2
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
	refresh()
	if visible:
		_pop(0.86)


## Reconstruit la bourriche seulement si son allure ou son remplissage a changé.
func refresh() -> void:
	var tier: int = GearLook.tier(EconomyManager.level(&"bourriche"))
	var fill: float = float(GameState.creel.size()) / float(maxi(EconomyManager.creel_capacity(), 1))
	var fish: int = clampi(ceili(fill * MAX_FISH), 0, MAX_FISH)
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
	var b := LowPolyMesh.new()
	var r: float = 0.145 + 0.015 * tier
	var h: float = 0.2 + 0.03 * tier
	_height = h
	var wickers: Array[Color] = [pal.wood.lightened(0.2), pal.sand.darkened(0.15), pal.wood, pal.sand, pal.wood.darkened(0.3)]
	var wicker: Color = wickers[tier]
	var bands: Array[Color] = [pal.wood.darkened(0.1), pal.accent.darkened(0.1), pal.water_deep, GearLook.gold(pal), GearLook.gold(pal)]
	var band: Color = bands[tier]
	# Panier ventru, tressé en rangs alternés, ouvert sur un fond sombre.
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r * 0.8, 0.0), Vector2(r, h * 0.3), Vector2(r * 1.02, h * 0.42),
		Vector2(r * 0.97, h * 0.7), Vector2(r * 0.84, h * 0.9), Vector2(r * 0.92, h), Vector2(r * 0.78, h), Vector2(r * 0.74, h * 0.78),
		Vector2(0.0, h * 0.78)]), 10,
		PackedColorArray([wicker.darkened(0.2), wicker, band, wicker.darkened(0.08), wicker, band, band, wicker.darkened(0.35), wicker.darkened(0.5)]),
		Transform3D.IDENTITY, rng, 0.05)
	# Anse.
	var last := Vector3(0.0, h * 0.95, -r * 0.86)
	for i in range(1, 7):
		var a: float = PI * i / 6.0
		var next := Vector3(0.0, h * 0.95 + sin(a) * r * 0.95, -cos(a) * r * 0.86)
		LowPolyShapes.limb(b, last, next, 0.011, 0.011, 5, band if tier >= 3 else wicker.darkened(0.15), rng, 0.02, 0.2)
		last = next
	# Queues de poisson qui dépassent.
	for i in fish:
		var a2: float = TAU * i / MAX_FISH * 2.4 + 0.5
		var out := Vector3(cos(a2), 0.0, sin(a2))
		var root: Vector3 = out * r * 0.36 + Vector3(0.0, h * 0.74, 0.0)
		var dir: Vector3 = (Vector3.UP + out * 0.45).normalized()
		var tip: Vector3 = root + dir * rng.randf_range(0.085, 0.12)
		var tints: Array[Color] = [pal.water_shallow, pal.rock.lightened(0.3), pal.accent.lightened(0.1)]
		var tint: Color = tints[i % 3]
		LowPolyShapes.limb(b, root, tip, 0.034, 0.011, 6, tint, rng, 0.03, 0.2)
		var side: Vector3 = dir.cross(out).normalized()
		for s: float in [-1.0, 1.0]:
			b.double_tri(tip - dir * 0.012, tip + dir * 0.055 + side * s * 0.042, tip + dir * 0.02 + side * s * 0.006,
				tint.darkened(0.15), out, 0.003)
	return b.commit(LowPolyShapes.MATTE)
