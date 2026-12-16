class_name RiverDecor
extends PondDecor
## Lieux marquants de la Rivière : la barque qui amène le pêcheur, amarrée au ponton des barques, et les
## lanternes du chemin de halage. Mêmes lampes, mêmes lanternes et même barque qu'à l'étang (`PondDecor`).


func build(zone: PondZone) -> void:
	_zone = zone
	_pal = Palette.get_default()
	_rng.seed = 2207
	_glow = LowPolyMesh.new()
	var river := zone as RiverZone
	_build_moored_boat(river)
	_build_trail_lanterns(river)
	_build_bollards(river)
	LowPolyShapes.make_instance(self, _glow.commit(glow_material(_pal)), Transform3D.IDENTITY, false)


## La barque du voyage, amarrée le long du ponton des barques, proue vers la rive.
func _build_moored_boat(river: RiverZone) -> void:
	var dir: Vector2 = river.dock_direction.normalized()
	var side := Vector2(-dir.y, dir.x)
	var at: Vector2 = river.dock_root() - dir * 4.2 - side * 2.15
	var b := LowPolyMesh.new()
	boat_hull(b, Transform3D.IDENTITY, _pal.water_deep.lerp(_pal.wood, 0.35))
	var boat := LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE),
		Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) - 0.1), Vector3(at.x, 0.0, at.y)))
	river.add_floater(boat, 0.0)
	river.reserve(at, 2.4)
	# Amarre jusqu'à un pieu du ponton, et une lanterne de passeur à la proue.
	var rope := LowPolyMesh.new()
	var post: Vector2 = river.dock_root() - dir * 2.0 - side * 1.1
	LowPolyShapes.limb(rope, Vector3(post.x, 0.62, post.y), Vector3(at.x + dir.x * 1.6, 0.56, at.y + dir.y * 1.6), 0.018, 0.018, 4, _pal.sand)
	_done(rope)
	var bow := Vector3(at.x + dir.x * 1.75, 0.0, at.y + dir.y * 1.75)
	var pole := LowPolyMesh.new()
	LowPolyShapes.limb(pole, bow + Vector3(0.0, 0.5, 0.0), bow + Vector3(0.0, 1.55, 0.0) + Vector3(dir.x, 0.0, dir.y) * 0.35,
		0.03, 0.025, 5, _pal.wood.darkened(0.2), _rng)
	lantern(pole, _glow, bow + Vector3(0.0, 1.5, 0.0) + Vector3(dir.x, 0.0, dir.y) * 0.4, _pal)
	_done(pole)
	_lamp(bow + Vector3(0.0, 1.2, 0.0) + Vector3(dir.x, 0.0, dir.y) * 0.4, 1.4, 4.0, _warm())


## Lanternes sur poteau le long du chemin de halage : des îlots de lumière espacés, le noir entre eux.
func _build_trail_lanterns(river: RiverZone) -> void:
	var b := LowPolyMesh.new()
	for x: float in [-96.0, -64.0, -38.0, 14.0, 30.0, 62.0, 92.0]:
		var n: Vector2 = river.outward(x)
		var p: Vector2 = river.trail_point(x) - n * 1.4
		if not river.is_free(p, 0.4):
			p = river.trail_point(x) + n * 1.5
		var foot: Vector3 = river.ground_point(p)
		var arm := Vector3(-n.x, 0.0, -n.y)  # vers l'eau
		var wood: Color = _pal.wood.darkened(0.05)
		LowPolyShapes.limb(b, foot - Vector3(0.0, 0.2, 0.0), foot + Vector3(0.0, 2.15, 0.0), 0.075, 0.055, 6, wood, _rng)
		LowPolyShapes.limb(b, foot + Vector3(0.0, 2.02, 0.0) - arm * 0.1, foot + Vector3(0.0, 2.08, 0.0) + arm * 0.5, 0.04, 0.035, 5, wood, _rng)
		LowPolyShapes.limb(b, foot + Vector3(0.0, 1.7, 0.0), foot + Vector3(0.0, 2.04, 0.0) + arm * 0.3, 0.028, 0.028, 4, wood, _rng)
		lantern(b, _glow, foot + Vector3(0.0, 2.02, 0.0) + arm * 0.43, _pal)
		_lamp(foot + Vector3(0.0, 1.7, 0.0) + arm * 0.6, 1.85, 5.0, _warm())
		river.block(p, 0.28)
		river.reserve(p, 0.8)
	_done(b)


## Bornes d'amarrage et vieux pieux plantés dans le courant, autour du ponton des barques.
func _build_bollards(river: RiverZone) -> void:
	var b := LowPolyMesh.new()
	var x0: float = RiverZone.SPOT_X[0]
	for k in 6:
		var x: float = x0 + 8.0 + k * 3.1
		var p: Vector2 = river.bank_point(x) - river.outward(x) * _rng.randf_range(1.5, 3.5)
		var foot := Vector3(p.x, -1.2, p.y)
		var h: float = _rng.randf_range(1.3, 1.9)
		var lean := Vector3(_rng.randf_range(-0.12, 0.12), h, _rng.randf_range(-0.12, 0.12))
		LowPolyShapes.limb(b, foot, foot + lean, 0.11, 0.08, 6, _pal.wood.darkened(0.35), _rng, 0.04)
		river.reserve(p, 1.0)
	_done(b)
