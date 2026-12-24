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
	var boat := LowPolyShapes.make_instance(self, DecorModels.mesh("barque_bleue"),
		Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) - 0.1), Vector3(at.x, 0.0, at.y)))
	river.add_floater(boat, 0.0)
	river.reserve(at, 2.4)
	# Amarre jusqu'à un pieu du ponton, et une lanterne de passeur à la proue.
	var post: Vector2 = river.dock_root() - dir * 2.0 - side * 1.1
	LowPolyShapes.make_instance(self, SmoothMesh.rope(Vector3(post.x, 0.62, post.y), Vector3(at.x + dir.x * 1.6, 0.56, at.y + dir.y * 1.6), _pal.folk_rope))
	var bow := Vector3(at.x + dir.x * 1.75, 0.0, at.y + dir.y * 1.75)
	_rng.randf()  # tirage de l'ancienne perche à facettes : le décor semé ensuite ne bouge pas
	var pole := SmoothMesh.new()
	pole.tube(SmoothMesh.curve(PackedVector3Array([bow + Vector3(0.0, 0.42, 0.0), bow + Vector3(0.0, 1.0, 0.0) + Vector3(dir.x, 0.0, dir.y) * 0.10,
		bow + Vector3(0.0, 1.55, 0.0) + Vector3(dir.x, 0.0, dir.y) * 0.35]), 5), PackedFloat32Array([0.036, 0.030, 0.022]), 10, _pal.wood.darkened(0.2),
			SmoothMesh.Matter.WOOD)
	lantern(self, _glow, bow + Vector3(0.0, 1.5, 0.0) + Vector3(dir.x, 0.0, dir.y) * 0.4, _pal)
	LowPolyShapes.make_instance(self, pole.commit())
	_lamp(bow + Vector3(0.0, 1.2, 0.0) + Vector3(dir.x, 0.0, dir.y) * 0.4, 1.4, 4.0, _warm())


## Lanternes sur poteau le long du chemin de halage : des îlots de lumière espacés, le noir entre eux.
func _build_trail_lanterns(river: RiverZone) -> void:
	for x: float in [-96.0, -64.0, -38.0, 14.0, 30.0, 62.0, 92.0]:
		var n: Vector2 = river.outward(x)
		var p: Vector2 = river.trail_point(x) - n * 1.4
		if not river.is_free(p, 0.4):
			p = river.trail_point(x) + n * 1.5
		_lantern_post(p, -n)  # vers l'eau


## Bornes d'amarrage et vieux pieux plantés dans le courant, autour du ponton des barques.
func _build_bollards(river: RiverZone) -> void:
	var batch := DecorBatch.new()
	var x0: float = RiverZone.SPOT_X[0]
	for k in 6:
		var x: float = x0 + 8.0 + k * 3.1
		var p: Vector2 = river.bank_point(x) - river.outward(x) * _rng.randf_range(1.5, 3.5)
		var lean := Vector3(_rng.randf_range(-0.08, 0.08), 1.0, _rng.randf_range(-0.08, 0.08))
		# Le modèle dépasse de 0,45 m au-dessus de son origine.
		batch.add("borne", Transform3D(LowPolyShapes.basis_from_y(lean.normalized()) * Basis(Vector3.UP, _rng.randf() * TAU),
			Vector3(p.x, _rng.randf_range(-0.3, 0.2), p.y)))
		river.reserve(p, 1.0)
	batch.flush(self)
