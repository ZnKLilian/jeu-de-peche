class_name DescentSetPond
extends DescentSet
## Sous l'étang : roseaux, vase, barques noyées, village noyé, ossuaire, racines, et la Gueule.


func _decorate() -> void:
	_build_surface()
	_build_reeds()
	_build_mud()
	_build_boats()
	_build_village()
	_build_bones()
	_build_roots()
	_build_maw()


# --- 1. Les Roseaux : rais de lune, coques et nénuphars vus d'en dessous -------------------------

func _build_reeds() -> void:
	_enter(0)
	for k in 9:
		_put("nenuphar", Vector3(-7.0 + k * 1.9, 2.3, _rng.randf_range(-9.0, -1.5)), _rng.randf() * TAU, _rng.randf_range(1.1, 1.8))
	_put("barque_rouge", Vector3(3.9, 2.05, -3.5), 1.2, 1.15)
	_put("barque_bleue", Vector3(-6.0, 2.05, -12.0), 0.5, 1.3)
	for x: float in [-5.6, -3.5]:
		for k in 4:
			_put("poteau_%d" % (k % 2), Vector3(x, 1.4 - k * 2.0, -4.2), k * 1.0, 1.25)
	for spot: Array in [[-1.0, -2.6, 2.0, -3.4, 2.4], [1.0, -4.4, 2.4, -2.4, 2.2], [-1.0, -6.6, 1.6, -5.2, 2.0], [1.0, -8.0, 1.4, -5.6, 2.6]]:
		var p: Vector3 = _shelf(spot[0], spot[1], spot[2], spot[3], spot[4])
		for i in 4:   # une touffe par saillie, serrée au bord
			var reeds: MeshInstance3D = _put("roseaux_%d" % i, p + Vector3(float(spot[0]) * _rng.randf_range(-0.7, 1.0), -0.15,
				_rng.randf_range(-1.3, 1.2)), i * 1.7,
				_rng.randf_range(1.3, 2.2))
			_sway.append([reeds, 0.06, _rng.randf_range(0.5, 0.9), i * 1.0])
	for k in 5:
		_far("roseaux_%d" % (k % 4), -12.0 + k * 6.0, -10.5 + (k % 2) * 2.0, -20.0 - k, 6.0, k)
	_glow(Vector3(0.0, 1.0, -4.0), _pal.deep_ray, 2.2, 13.0, 0.01)


# --- 2. La Vase : spores, champignons qui luisent -------------------------------------------------

func _build_mud() -> void:
	# Seuil : un tapis de racines qui s'écarte.
	var y: float = _lips(1, 3.0)
	var bark: Material = _plain(_pal.dead_bark.darkened(0.1))
	for i in 12:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var z: float = -1.0 - (i % 5) * 1.5
		_tube([Vector3(side * 8.0, y + _rng.randf_range(0.2, 1.8), z), Vector3(side * 4.6, y + _rng.randf_range(-0.6, 1.0), z),
			Vector3(side * _rng.randf_range(2.1, 3.0), y - _rng.randf_range(0.2, 1.2), z + 0.4),
			Vector3(side * _rng.randf_range(1.5, 2.6), y - _rng.randf_range(1.6, 3.4), z + 0.6)], _rng.randf_range(0.12, 0.30), 0.02, bark, 9, 0.3)
	_enter(1)
	y = _top(1)
	_put("souche_0", _shelf(1.0, y - 2.6, 2.6), 0.4, 1.7)
	_put("arbre_mort_0", _shelf(-1.0, y - 4.2, 2.4) - Vector3(0.0, 0.3, 0.0), 0.6, 0.9, -0.5)
	_put("tonneau", _shelf(1.0, y - 5.6, 2.8, -2.0) + Vector3(-0.4, 0.3, 0.0), 0.2, 1.2, 1.2)
	_put("caisse", Vector3(4.6, y - 5.3, -3.6), 0.5, 1.4, 0.3)
	_put("charrette_renversee", _shelf(-1.0, y - 7.6, 3.0, -3.6, 2.6), 0.9, 1.1)
	for i in 13:   # champignons géants, plantés à même la paroi, par bouquets
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var my: float = y - 1.2 - i * 0.62 + _rng.randf_range(-0.4, 0.4)
		var mz: float = _rng.randf_range(-7.5, -0.8)
		for part in 1 + i % 3:
			var at := Vector3(0.0, my - part * 0.55, mz + part * _rng.randf_range(0.5, 0.9))
			at.x = side * (_wall_x(side, at.y, at.z) + 0.15)
			_mushroom(at, _rng.randf_range(0.6, 1.4) / (1.0 + 0.45 * part), side)
	_far("arbre_mort_1", -9.5, y - 9.0, -19.0, 3.2, 0.4)
	_far("arbre_mort_0", 8.5, y - 9.8, -24.0, 4.2, 2.0)
	_motes(1, layer(1).glow, 90, 0.10, 0.5)


func _mushroom(at: Vector3, s: float, side: float) -> void:
	var glow: Color = layer(1).glow
	# Le pied sort de la roche à l'horizontale, puis se redresse.
	var lean := Vector3(-side * 0.85, 0.62, 0.12)
	_tube([at, at + Vector3(-side * 0.55, 0.08, 0.05) * s, at + Vector3(-side * 0.80, 0.34, 0.10) * s, at + lean * s], 0.13 * s, 0.075 * s,
		_plain(_pal.folk_wax.darkened(0.35), glow, 0.25), 10, 0.15)
	var b := LowPolyMesh.new()
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.30, -0.10), Vector2(0.52, -0.12), Vector2(0.56, -0.02),
		Vector2(0.45, 0.14), Vector2(0.24, 0.27), Vector2(0.0, 0.32)]), 18,
		PackedColorArray([glow, glow.lightened(0.3), glow.darkened(0.1), glow.darkened(0.55), glow.darkened(0.72),
			glow.darkened(0.60)]), Transform3D.IDENTITY, null, 0.0)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.34, 0.31, 0.28)
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 0.07
	m.rim_enabled = true
	m.rim = 0.7
	m.roughness = 0.35
	var cap: MeshInstance3D = LowPolyShapes.make_instance(_at, b.commit_smooth(m, 60.0), Transform3D(Basis(Vector3.BACK,
		side * 0.25).scaled(Vector3.ONE * s), at + lean * s), false)
	_glow(cap.position + Vector3(-side * 0.1, -0.35 * s, 0.4), glow, 0.42 * s, 3.2, 0.6 * s, DescentLayer.Beat.BREATHES)


# --- 3. Les Barques noyées : fanaux encore allumés ---------------------------------------------------

func _build_boats() -> void:
	# Seuil : une coque crevée, ses membrures brisées de part et d'autre.
	var y: float = _lips(2, 3.4)
	_put("epave", Vector3(-4.6, y - 0.2, -3.4), 1.35, 1.7, 0.35, 0.25)
	_put("epave", Vector3(5.0, y + 0.4, -4.6), -1.2, 1.7, -0.45, -0.2)
	for i in 6:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_put("poutre_%d" % (i % 2), Vector3(side * _rng.randf_range(2.8, 4.6), y + _rng.randf_range(-0.8, 1.0), -1.6 - i * 0.9),
			_rng.randf_range(-0.4, 0.4), 1.4, side * _rng.randf_range(0.2, 0.7))
	_enter(2)
	y = _top(2)
	_put("barque_bleue", _shelf(-1.0, y - 3.4, 3.4, -3.4, 2.6) + Vector3(0.0, 0.5, 0.0), 0.5, 1.4, 0.5, 0.35)
	_put("barque_rouge", _shelf(1.0, y - 5.8, 3.4, -3.0, 2.6) + Vector3(0.0, 0.7, 0.0), -0.7, 1.45, -0.6, -0.3)
	_put("barque_retournee", _shelf(-1.0, y - 8.2, 3.2, -4.6, 2.8) + Vector3(0.0, 0.2, 0.0), 2.4, 1.6, 0.2)
	_put("ancre", _shelf(1.0, y - 8.8, 2.6, -2.2, 1.6), 0.3, 1.8, 0.3)
	_put("bouee", _shelf(1.0, y - 2.6, 1.6, -2.4, 1.2) + Vector3(0.0, 0.4, 0.0), 0.6, 1.5, 0.4)
	_put("filets_perches", _shelf(-1.0, y - 5.6, 1.8, -2.0, 1.6), 0.4, 1.3, 0.2)
	for f: Array in [[-3.6, 2.2, -2.2], [3.9, 4.0, -2.4], [-4.4, 6.4, -3.0], [4.6, 7.4, -3.4], [-6.4, 4.4, -7.0], [5.8, 2.4, -7.6]]:
		var at := Vector3(f[0], y - f[1], f[2])
		_lantern(at, _pal.lamp_light, 1.6)
	_far("epave", 7.0, y - 7.0, -20.0, 5.0, 0.7, 0.4)
	_far("barque_retournee", -9.0, y - 4.0, -23.0, 6.0, 1.9, -0.5)
	for i in 7:
		_glow(Vector3(_rng.randf_range(-13.0, 13.0), y - _rng.randf_range(0.5, 9.0), _rng.randf_range(-26.0, -15.0)), _pal.lamp_light, 0.8,
			3.0, 1.1, DescentLayer.Beat.FLICKERS)


## Fanal suspendu à un bout de chaîne, qui se balance.
func _lantern(at: Vector3, color: Color, s: float, beat: int = DescentLayer.Beat.FLICKERS, energy: float = 1.5) -> void:
	var pivot := Node3D.new()
	pivot.position = at + Vector3(0.0, 1.1, 0.0)
	_at.add_child(pivot)
	DecorModels.place(pivot, "lanterne", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(0.0, -0.7, 0.0)))
	_glow(Vector3(0.0, -0.7 - 0.35 * s, 0.35), color, energy, 5.0, 0.95, beat, pivot)
	_sway.append([pivot, 0.12, _rng.randf_range(0.6, 1.1), _rng.randf() * TAU])


# --- 4. Le Village noyé : fenêtres allumées, cloche qui bat -------------------------------------------

func _build_village() -> void:
	# Seuil : une voûte brisée.
	var y: float = _lips(3, 3.6)
	_put("arche_ruine", Vector3(-1.4, y - 5.0, -7.5), 0.05, 1.35)
	for i in 5:
		_put("poutre_%d" % (i % 2), Vector3((-1.0 if i % 2 else 1.0) * _rng.randf_range(3.0, 4.4), y + _rng.randf_range(-0.4, 0.8),
			-2.0 - i), 0.3, 1.6, _rng.randf_range(-0.6, 0.6))
	_enter(3)
	y = _top(3)
	_put("maison_0", _shelf(-1.0, y - 5.2, 3.4, -5.6, 3.6), -0.5, 1.0, -0.08)
	_put("maison_1", _shelf(-1.0, y - 9.4, 3.0, -6.4, 3.6), -0.35, 1.0, 0.1)
	_put("puits", _shelf(1.0, y - 2.4, 2.4, -2.6, 1.8), 0.4, 1.0, 0.15)
	_put("chapelle", Vector3(5.6, y - 11.0, -13.5), 0.35, 1.25, 0.05)
	_put("maison_ruine", _shelf(1.0, y - 8.4, 3.4, -4.6, 3.2), 0.6, 1.0, 0.06)
	_put("poteau_lanterne", _shelf(-1.0, y - 6.8, 1.6, -2.0, 1.3), 2.0, 1.1, 0.12)
	for w: Array in [[-3.9, 3.0, -3.0], [-4.4, 7.4, -3.6], [4.0, 6.6, -2.8], [-6.0, 4.0, -5.0]]:
		_glow(Vector3(w[0], y - w[1], w[2]), _pal.hamlet_window, 2.0, 6.0, 1.3, DescentLayer.Beat.FLICKERS)
	_glow(Vector3(-3.6, y - 5.0, -1.6), _pal.lamp_light, 1.5, 4.5, 0.9, DescentLayer.Beat.FLICKERS)
	# La cloche de la chapelle : elle se balance encore, et sa lueur bat.
	var bell := Node3D.new()
	bell.position = Vector3(5.2, y - 1.6, -9.6)
	_at.add_child(bell)
	DecorModels.place(bell, "cloche", Transform3D(Basis.from_scale(Vector3.ONE * 2.6), Vector3.ZERO))
	_glow(Vector3(0.0, -2.2, 1.0), _pal.hamlet_window, 3.4, 10.0, 2.6, DescentLayer.Beat.HEART, bell)
	_sway.append([bell, 0.34, 1.7, 0.0])
	for i in 6:   # le reste du village, au loin, une fenêtre allumée par maison
		var at := Vector3(-14.0 + i * 5.2, y - 7.5 - (i % 3) * 1.6, -24.0 - (i % 2) * 5.0)
		_far("maison_%d" % (i % 2), at.x, at.y, at.z, 1.8, _rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.12, 0.12))
		_glow(at + Vector3(0.6, 2.2, 4.6), _pal.hamlet_window, 1.6, 6.0, 1.5, DescentLayer.Beat.FLICKERS)
	for i in 3:
		life_later.append(_drowned_at.bind(_zones[3], _shelf(1.0 if i % 2 == 0 else -1.0, y - 3.8 - i * 2.3, 2.2, -2.2, 1.0)))


# --- 5. L'Ossuaire : côtes géantes, moelle verte, feux follets ------------------------------------------

func _build_bones() -> void:
	# Seuil et zone : on descend à travers la cage thoracique d'une chose immense.
	var y: float = _lips(4, 3.6)
	var glow: Color = layer(4).glow
	var bone: Material = _plain(_pal.folk_bone.darkened(0.12), glow, 0.06, 0.6)
	for i in 8:
		var ry: float = y + 0.6 - i * 1.25
		for side: float in [-1.0, 1.0]:
			var z: float = -1.2 - i * 0.12
			_tube([Vector3(side * 1.2, ry + 1.5, -12.0), Vector3(side * 4.2, ry + 1.6, -11.0), Vector3(side * 6.0, ry + 0.8, -6.5),
				Vector3(side * 5.0, ry - 0.3, z - 0.6), Vector3(side * 2.9, ry - 1.2, z)],
				0.34 - 0.014 * i, 0.08, bone, 14, 0.10)
		_put("rocher_%d" % (i % 6), Vector3(0.0, ry + 1.4, -12.4), i * 1.0, 1.0)
	_enter(4)
	y = _top(4)
	_put("ossuaire", _shelf(-1.0, y - 4.0, 3.0, -5.0, 3.0), -0.5, 1.1, -0.06)
	for k in 6:
		var side: float = 1.0 if k % 2 == 0 else -1.0
		_put(["tombe_croix", "tombe_stele_0", "tombe_stele_1"][k % 3], _shelf(side, y - 2.4 - k * 1.25, _rng.randf_range(1.4, 2.6), -2.0 - (k % 3), 1.3),
			PI + _rng.randf_range(-0.6, 0.6), 1.2, _rng.randf_range(-0.3, 0.3))
	_put("crane_pieu", _shelf(1.0, y - 8.8, 2.4, -2.0, 1.1), 0.3, 1.5)
	for i in 9:   # feux follets, qui errent entre les côtes
		var pivot := Node3D.new()
		pivot.position = Vector3(_rng.randf_range(-3.0, 3.0), y - 0.8 - i * 0.95, _rng.randf_range(-7.0, -2.6))
		_at.add_child(pivot)
		_glow(Vector3(_rng.randf_range(0.8, 2.2), 0.3, 0.0), glow, 1.3, 4.0, 0.7, DescentLayer.Beat.BREATHES, pivot)
		_spin.append([pivot, Vector3(0.3, 1.0, 0.2).normalized(), _rng.randf_range(0.25, 0.7) * (-1.0 if i % 2 else 1.0)])
	_far("pendu_squelette", -8.0, y - 3.0, -26.0, 22.0, 0.3, 1.2)
	_far("pendu_squelette", 10.0, y - 8.0, -30.0, 26.0, -0.4, -1.5)
	for i in 3:
		life_later.append(_drowned_at.bind(_zones[4], _shelf(-1.0 if i % 2 == 0 else 1.0, y - 3.0 - i * 2.6, 1.8, -3.2, 1.0)))
	_motes(4, glow, 60, 0.09, 0.35)


# --- 6. Les Racines : la sève de braise bat comme un coeur -------------------------------------------------

func _build_roots() -> void:
	var y: float = _lips(5, 3.0)
	var wood: Material = _walls[5]
	for i in 18:   # seuil et zone : elles descendent en rideaux et se referment sur la ligne
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var ry: float = y + 1.0 - i * 0.55
		var z: float = _rng.randf_range(-8.0, -1.2)
		_tube([Vector3(side * 8.6, ry + 1.4, z), Vector3(side * _rng.randf_range(4.4, 5.6), ry + _rng.randf_range(0.2, 1.2), z),
			Vector3(side * _rng.randf_range(2.4, 3.8), ry - _rng.randf_range(0.4, 1.4), z + 0.5),
			Vector3(side * _rng.randf_range(2.6, 4.4), ry - _rng.randf_range(2.0, 4.4), z + 0.3)], _rng.randf_range(0.22, 0.62), 0.05, wood, 12, 0.35)
	_enter(5)
	y = _top(5)
	var sap: Color = layer(5).glow
	for i in 7:
		_glow(Vector3((-1.0 if i % 2 else 1.0) * _rng.randf_range(3.2, 5.2), y - 1.0 - i * 1.3, _rng.randf_range(-6.0, -2.2)), sap, 2.0,
			5.5, 1.1, DescentLayer.Beat.HEART)
	# Le coeur, au loin : une souche immense, éclairée du dedans.
	_far("souche_1", 0.0, y - 12.0, -25.0, 9.0, 0.6)
	_glow(Vector3(0.0, y - 5.5, -18.0), sap, 5.0, 18.0, 5.0, DescentLayer.Beat.HEART)
	for i in 10:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		life_later.append(_root_at.bind(_zones[5], side, y - 0.9 - i * 0.92, _rng.randf_range(3.8, 5.6), _rng.randf_range(0.16, 0.30), 5))
	_motes(5, sap, 70, 0.075, 1.1)


# --- 7. La Gueule : crocs, gorge qui respire, yeux ------------------------------------------------------------

func _build_maw() -> void:
	var y: float = _lips(6, 3.0)
	var red: Color = layer(6).glow
	var fang: Material = _plain(_pal.folk_bone.lerp(_pal.folk_paint, 0.18), red, 0.10, 0.35)
	for i in 16:   # deux rangées de crocs autour du passage
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var z: float = -0.6 - (i / 2) * 1.25
		var h: float = _rng.randf_range(2.6, 4.2)
		_tube([Vector3(side * 5.6, y + 1.6, z), Vector3(side * 4.0, y + 0.8, z), Vector3(side * 2.7, y - h * 0.45, z + 0.1),
			Vector3(side * 2.1, y - h, z + 0.15)], 0.62, 0.015, fang, 14, 0.06)
	_enter(6)
	y = _top(6)
	for i in 26:   # puis d'autres, tout le long de la gorge
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * 6.6, y - 2.4 - i * 0.78, _rng.randf_range(-7.0, -1.2))
		var out: float = _rng.randf_range(1.6, 3.2)
		_tube([at, at + Vector3(-side * out * 0.6, 0.2, 0.2), at + Vector3(-side * out, -0.9, 0.3)], _rng.randf_range(0.22, 0.42), 0.012, fang, 11, 0.05)
	for i in 13:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_eye(Vector3(side * _rng.randf_range(2.8, 5.0), y - 2.2 - i * 1.25, _rng.randf_range(-5.5, -3.0)), _rng.randf_range(0.7, 1.7),
			false, _rng.randf_range(-0.35, 0.35))
	_eye(Vector3(0.0, y - 17.4, -7.0), 5.6, true)
	for i in 6:
		_glow(Vector3((-1.0 if i % 2 else 1.0) * 3.4, y - 1.6 - i * 2.6, -3.4), red, 1.8, 6.0, 1.0, DescentLayer.Beat.HEART)
	_glow(Vector3(0.0, y - 20.0, -6.0), red, 7.0, 18.0, 5.0, DescentLayer.Beat.HEART)
	for i in 5:
		life_later.append(_claw_at.bind(_zones[6], -1.0 if i % 2 == 0 else 1.0, y - 2.6 - i * 3.0, 0.85))
	life_later.append(_claw_at.bind(_zones[5], 1.0, _top(5) - 6.2, 0.7))
	_motes(6, red, 60, 0.08, 0.7)
