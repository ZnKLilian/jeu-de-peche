class_name DescentSetRiver
extends DescentSet
## Sous la Rivière : le courant, le lavoir englouti, les roues, le pont rompu, les barques du Passeur, le mur des
## noyés, et l'autre rive, où l'on est attendu devant une porte de lumière.

var _cloths: Array[Array] = []           ## [pivot, phase]


func _decorate() -> void:
	_flow = 0.55
	_build_surface()
	_build_current()
	_build_washhouse()
	_build_wheels()
	_build_bridge()
	_build_ferry()
	_build_wall()
	_build_far_bank()


func _process(delta: float) -> void:
	super(delta)
	for c: Array in _cloths:
		var n: Node3D = c[0]
		n.rotation.z = 0.30 + 0.18 * sin(_time * 1.1 + float(c[1]))
		n.rotation.x = 0.14 * sin(_time * 0.8 + float(c[1]) * 1.7)


## Linge qui flotte dans le courant, retenu par le haut. `shine` : il luit d'une lumière à lui.
func _cloth(id: String, at: Vector3, s: float, shine: float = 0.0) -> void:
	var pivot := Node3D.new()
	pivot.position = at
	_at.add_child(pivot)
	var mi: MeshInstance3D = DecorModels.place(pivot, id, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5)).scaled(Vector3.ONE * s), Vector3.ZERO))
	if shine > 0.0:
		var m: BaseMaterial3D = DecorModels.FOLKLORE_MATTE.duplicate()
		m.emission_enabled = true
		m.emission = layer(1).glow
		m.emission_energy_multiplier = shine
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_texture = m.albedo_texture
		mi.material_override = m
	_cloths.append([pivot, _rng.randf() * TAU])


func _candle(at: Vector3, s: float = 5.0) -> void:
	_put("cierge_%d" % (_rng.randi() % 2), at, _rng.randf() * TAU, s)
	_glow(at + Vector3(0.0, 0.2 * s, 0.25), _pal.folk_flame, 1.0, 3.4, 0.55, DescentLayer.Beat.FLICKERS)


func _lantern(at: Vector3, color: Color, s: float, energy: float = 1.5) -> void:
	var pivot := Node3D.new()
	pivot.position = at + Vector3(0.0, 1.1, 0.0)
	_at.add_child(pivot)
	DecorModels.place(pivot, "lanterne", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(0.0, -0.7, 0.0)))
	_glow(Vector3(0.0, -0.7 - 0.35 * s, 0.35), color, energy, 5.0, 0.95, DescentLayer.Beat.FLICKERS, pivot)
	_sway.append([pivot, 0.12, _rng.randf_range(0.6, 1.1), _rng.randf() * TAU])


# --- 1. Le Courant : lune qui ondule, herbes couchées, nasses ---------------------------------------

func _build_current() -> void:
	_enter(0)
	_put("barque_bleue", Vector3(-3.6, 2.05, -3.5), 1.7, 1.2)
	_put("bois_flotte_0", Vector3(2.8, 2.0, -3.0), 0.3, 1.8)
	for x: float in [4.6, 6.4]:
		for k in 4:
			_put("poteau_%d" % (k % 2), Vector3(x, 1.4 - k * 2.0, -4.0), k * 1.0, 1.25)
	for spot: Array in [[-1.0, -2.4, 2.2, -3.2, 2.4], [1.0, -4.0, 2.0, -5.0, 2.4], [-1.0, -5.4, 1.4, -6.0, 2.0], [1.0, -8.4, 1.8, -4.4, 2.2]]:
		var p: Vector3 = _shelf(spot[0], spot[1], spot[2], spot[3], spot[4])
		for i in 4:   # herbes couchées par le courant
			_put("roseaux_%d" % i, p + Vector3(float(spot[0]) * _rng.randf_range(-0.7, 1.0), -0.15, _rng.randf_range(-1.3, 1.2)), i * 1.7,
				_rng.randf_range(1.2, 1.9), -0.45)
	_put("nasses", _shelf(1.0, -5.2, 2.6, -2.0, 1.6), 0.5, 1.5)
	_put("filets_perches", _shelf(-1.0, -7.6, 2.8, -2.8, 2.2), 0.2, 1.4, 0.1)
	for k in 5:
		_far("roseaux_%d" % (k % 4), -12.0 + k * 6.0, -10.0 + (k % 2) * 2.0, -20.0 - k, 6.0, k, -0.4)
	_glow(Vector3(0.0, 1.0, -4.0), _pal.deep_ray, 2.2, 13.0, 0.01)


# --- 2. Le Lavoir englouti : linges qui luisent ----------------------------------------------------------

func _build_washhouse() -> void:
	# Seuil : des filets tendus en travers, crevés au milieu.
	var y: float = _lips(1, 3.2)
	for i in 6:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		_put("filets_perches", Vector3(side * _rng.randf_range(3.4, 4.8), y + _rng.randf_range(-0.6, 0.6), -1.6 - i), _rng.randf_range(-0.4,
			0.4), 1.7, side * _rng.randf_range(0.6, 1.2))
	_enter(1)
	y = _top(1)
	_put("lavoir", _shelf(-1.0, y - 5.4, 3.4, -5.8, 4.0) + Vector3(0.0, 0.3, 0.0), 0.35, 1.05, -0.06)
	for i in 3:
		var side: float = 1.0 if i != 1 else -1.0
		var at: Vector3 = _shelf(side, y - 2.4 - i * 2.6, 2.6, -2.4 - 0.5 * i, 1.6)
		_put("lavandiere", at, PI + 0.6 * (i - 1), 1.35)
		_put("lavandiere_bras", at + Vector3(0.0, 1.0, 0.25), PI + 0.6 * (i - 1), 1.35)
		_put("seaux", at + Vector3(-side * 1.0, 0.0, 0.5), i * 1.0, 1.4, 0.2)
	var pale: Color = layer(1).glow
	for i in 12:   # draps suspendus dans le noir, chacun sa lueur
		var at := Vector3(_rng.randf_range(-4.8, 4.8), y + 0.2 - i * 0.78, _rng.randf_range(-9.5, -2.4))
		if absf(at.x) < 1.6:
			at.z = minf(at.z, -5.0)
		_cloth(["drap_0", "drap_1", "drap_2", "haillon_0"][i % 4], at, _rng.randf_range(1.5, 2.3), 0.55)
		if i % 2 == 0:
			_glow(at + Vector3(0.4, -1.4, 0.8), pale, 0.9, 4.2, 1.3, DescentLayer.Beat.BREATHES)
	for i in 6:
		_cloth("drap_%d" % (i % 3), Vector3(-12.0 + i * 4.8, y - 1.0 - (i % 3) * 2.4, -20.0 - i), 5.0, 0.9)
	_put("paniers", _shelf(-1.0, y - 8.8, 2.4, -2.2, 1.4), 0.4, 1.6)


# --- 3. Les Roues : le moulin tourne encore, son foyer aussi --------------------------------------------------

func _wheel(at: Vector3, s: float, yaw: float, speed: float) -> void:
	var axle := Node3D.new()
	axle.position = at
	axle.rotation.y = yaw
	_at.add_child(axle)
	DecorModels.place(axle, "moulin_roue", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
	_spin.append([axle, Vector3.BACK, speed])


func _build_wheels() -> void:
	# Seuil : deux roues géantes entre lesquelles on passe.
	var y: float = _lips(2, 3.8)
	_wheel(Vector3(-5.4, y - 0.4, -4.6), 1.7, 0.2, 0.45)
	_wheel(Vector3(5.6, y - 0.9, -4.8), 1.8, -0.2, -0.5)
	_enter(2)
	y = _top(2)
	_wheel(Vector3(-5.2, y - 5.8, -7.0), 1.5, 0.3, 0.6)
	_wheel(Vector3(5.2, y - 7.6, -7.8), 1.8, -0.3, -0.4)
	_wheel(Vector3(-9.5, y - 6.0, -22.0), 5.0, 0.35, 0.16)
	_wheel(Vector3(9.5, y - 3.0, -26.0), 6.0, -0.3, -0.12)
	_put("meule", _shelf(1.0, y - 3.0, 2.6, -2.8, 2.0), 0.4, 0.95, 0.3)
	_put("moulin_coursier", _shelf(-1.0, y - 4.2, 2.2, -2.8, 1.6), 1.2, 1.3, 0.2)
	_put("grumes", _shelf(1.0, y - 8.8, 3.0, -2.6, 2.2), 0.4, 1.1, 0.1)
	_put("sacs", _shelf(-1.0, y - 7.2, 2.2, -2.0, 1.3), 0.2, 1.5)
	_put("tonneaux", _shelf(1.0, y - 5.8, 2.0, -2.0, 1.4), 1.0, 1.3, 0.1)
	var fire: Color = layer(2).glow
	for w: Array in [[-4.0, 3.0, -4.6], [4.2, 4.8, -5.4], [-3.8, 8.0, -4.4]]:
		_glow(Vector3(w[0], y - w[1], w[2]), fire, 2.4, 6.5, 1.5, DescentLayer.Beat.FLICKERS)
	_glow(Vector3(0.0, y - 9.6, -15.0), fire, 5.0, 17.0, 4.5, DescentLayer.Beat.FLICKERS)   # le foyer, au fond
	_motes(2, fire, 110, 0.06, 2.2)


# --- 4. Le Pont rompu : brume bleue, lampes froides --------------------------------------------------------------

func _build_bridge() -> void:
	var y: float = _lips(3, 3.6)
	_put("pont_travee", Vector3(-5.2, y - 1.6, -4.8), 1.2, 1.3, 0.45)
	_put("pont_travee", Vector3(5.6, y - 1.2, -5.6), -1.3, 1.3, -0.5)
	_enter(3)
	y = _top(3)
	var cold: Color = layer(3).glow
	_put("pont_pile", Vector3(6.2, y - 5.2, -6.2), 0.2, 1.5, -0.12)
	_put("pont_culee", _shelf(-1.0, y - 8.8, 3.0, -4.6, 3.0), 0.5, 1.15, 0.1)
	_put("calvaire_niche", _shelf(-1.0, y - 3.8, 2.4, -2.6, 1.5), 0.3, 1.15, 0.1)
	_put("poteau_lanterne", _shelf(1.0, y - 7.6, 2.4, -2.4, 1.4), 1.6, 1.3, -0.3)
	_put("tas_pierres", _shelf(1.0, y - 9.2, 2.8, -3.0, 1.8), 0.5, 1.3)
	_glow(Vector3(-4.0, y - 1.7, -1.9), cold, 1.8, 5.5, 1.0, DescentLayer.Beat.BREATHES)
	_glow(Vector3(3.8, y - 5.0, -2.0), cold, 1.8, 6.0, 1.0, DescentLayer.Beat.FLICKERS)
	for i in 5:   # les piles du pont s'éloignent dans la brume, une lampe froide sur chacune
		var at := Vector3(-13.0 + i * 6.4, y - 7.0, -21.0 - i * 2.4)
		_far("pont_pile", at.x, at.y, at.z, 2.6, 0.2, _rng.randf_range(-0.14, 0.14))
		_glow(at + Vector3(0.0, 8.6, 2.0), cold, 2.0, 7.0, 1.7, DescentLayer.Beat.BREATHES)
	_put("arche_ruine", Vector3(-1.0, y - 8.6, -14.0), 0.1, 1.9, -0.06)
	for i in 2:
		life_later.append(_drowned_at.bind(_zones[3], _shelf(-1.0 if i % 2 == 0 else 1.0, y - 5.6 + i * 2.6, 2.0, -3.2, 1.0)))
	_motes(3, cold, 70, 0.10, 0.25)


# --- 5. Les Barques du Passeur : une flottille coulée, toujours éclairée --------------------------------------------

func _build_ferry() -> void:
	# Seuil : deux quilles dressées, l'étrave en l'air.
	var y: float = _lips(4, 3.6)
	_put("barque_rouge", Vector3(-4.4, y - 0.6, -3.4), 0.5, 1.7, 0.3, 1.1)
	_put("barque_bleue", Vector3(4.6, y - 0.2, -4.0), -0.6, 1.7, -0.3, 1.0)
	_put("ancre", Vector3(2.8, y - 1.4, -1.8), 0.3, 1.6, 0.9)
	_enter(4)
	y = _top(4)
	var lamp: Color = _pal.lamp_light
	var hulls: Array[String] = ["epave", "barque_bleue", "barque_rouge", "barque_retournee", "barque_bleue", "barque_rouge"]
	for i in hulls.size():
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at: Vector3 = _shelf(side, y - 2.4 - i * 1.4, _rng.randf_range(2.6, 3.4), _rng.randf_range(-5.4, -2.4), 2.2) + Vector3(0.0, 0.5, 0.0)
		_put(hulls[i], at, side * 0.9 + _rng.randf_range(-0.4, 0.4), 1.35, _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.25, 0.25))
		_lantern(at + Vector3(-side * 1.2, 0.9, 0.7), lamp, 1.7)
	for i in 34:   # au loin, des dizaines de lanternes dérivent dans le noir
		var at := Vector3(_rng.randf_range(-19.0, 19.0), y + 1.0 - _rng.randf() * 11.0, _rng.randf_range(-40.0, -15.0))
		_glow(at, lamp, 0.9, 2.5, 0.8 + 0.6 * _rng.randf(), DescentLayer.Beat.FLICKERS)
		if i % 4 == 0:
			_far("barque_bleue", at.x, at.y - 1.4, at.z, 2.0, _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
	_put("cloche", Vector3(3.0, y - 7.6, -3.8), 0.4, 2.8, 0.35)
	for i in 2:
		life_later.append(_drowned_at.bind(_zones[4], _shelf(1.0 if i % 2 == 0 else -1.0, y - 6.0 - i * 2.4, 1.8, -2.0, 1.0)))


# --- 6. Le Mur des noyés : les cierges s'allument au passage ----------------------------------------------------------

func _build_wall() -> void:
	# Seuil : deux linteaux de pierre gravée.
	var y: float = _lips(5, 3.2)
	for side: float in [-1.0, 1.0]:
		_put("pierre_levee_0", Vector3(side * 3.6, y - 1.4, -2.0), side * 0.3, 2.3, side * 0.5)
		_candle(Vector3(side * 3.4, y + 0.6, -1.4), 6.0)
	_enter(5)
	y = _top(5)
	for i in 6:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at: Vector3 = _shelf(side, y - 2.4 - i * 1.35, 2.6, -4.2 + (i % 3) * 0.6, 2.0)
		_put("ex_voto", at, side * -0.42, 0.95, _rng.randf_range(-0.05, 0.05))
		for c in 3:
			_candle(at + Vector3(-side * (0.4 + c * 0.55), 0.05, 1.0 + 0.3 * (c % 2)), _rng.randf_range(4.0, 7.0))
	for i in 7:
		_cloth(["pendu_poupee", "pendu_ruban", "haillon_1"][i % 3], Vector3(_rng.randf_range(2.0, 3.8) * (-1.0 if i % 2 else 1.0),
			y - 0.4 - i * 1.25, _rng.randf_range(-4.8, -2.4)), 2.0)
	for i in 26:   # la paroi du fond en est couverte
		_glow(Vector3(_rng.randf_range(-15.0, 15.0), y - _rng.randf() * 9.6, _rng.randf_range(-34.0, -18.0)), _pal.folk_flame, 0.8, 2.0,
			0.6, DescentLayer.Beat.FLICKERS)
	for i in 4:
		life_later.append(_drowned_at.bind(_zones[5], _shelf(1.0 if i % 2 == 0 else -1.0, y - 3.2 - i * 1.7, 1.6, -2.8, 0.9)))
	for i in 7:
		life_later.append(_arm_at.bind(_zones[5], -1.0 if i % 2 == 0 else 1.0, y - 1.4 - i * 1.2, _rng.randf_range(3.4, 5.0)))
	_motes(5, layer(5).glow, 50, 0.06, 0.9)


# --- 7. L'Autre Rive : silhouettes, et une porte de lumière ---------------------------------------------------------------

func _build_far_bank() -> void:
	# Seuil : un voile blanc déchiré.
	var y: float = _lips(6, 3.2)
	for i in 6:
		_cloth("drap_%d" % (i % 3), Vector3((-1.0 if i % 2 else 1.0) * _rng.randf_range(2.2, 3.6), y + 0.8, -1.4 - i * 0.8), 2.4, 0.8)
	_enter(6)
	y = _top(6)
	var pale: Color = _pal.deep_glow_pale
	for i in 9:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at: Vector3 = _shelf(side, y - 2.6 - i * 1.55, _rng.randf_range(1.8, 3.0), _rng.randf_range(-6.0, -2.4), 1.4)
		if i % 4 == 3:
			_put("pierre_levee_%d" % (i % 3), at, -side * 0.5, 1.4)
		else:
			life_later.append(_drowned_at.bind(_zones[6], at))
		_candle(at + Vector3(-side * 0.8, 0.0, 0.6), 5.5)
	for i in 6:
		life_later.append(_arm_at.bind(_zones[6], 1.0 if i % 2 == 0 else -1.0, y - 2.0 - i * 2.4, _rng.randf_range(3.4, 5.2)))
	# La porte : des marches, deux piliers, et derrière, trop de lumière.
	var gate := Vector3(0.0, y - 17.6, -8.0)
	for i in 4:
		_carve(DescentShapes.shelf(Vector3(5.4 + i * 0.9, 1.3, 2.4 + i * 0.5), i), gate + Vector3(0.0, -0.4 - i * 0.65, 1.0 + i * 0.9), 6)
	_put("portail", gate, 0.0, 2.5)
	for side: float in [-1.0, 1.0]:
		_put("pierre_levee_0", gate + Vector3(side * 5.2, -0.2, 0.8), side * 0.4, 3.4)
		_put("pierre_levee_1", gate + Vector3(side * 8.0, -0.6, -3.0), side * 0.7, 4.6)
	_glow(gate + Vector3(0.0, 3.2, -1.6), pale, 7.0, 18.0, 4.6, DescentLayer.Beat.BREATHES)
	_glow(gate + Vector3(0.0, 9.0, -6.0), pale, 2.6, 16.0, 6.0, DescentLayer.Beat.BREATHES)
	_build_gate_rays(gate + Vector3(0.0, 3.4, -1.0), pale)
	_eye(gate + Vector3(0.0, 9.8, 0.4), 3.6, true)
	for i in 6:
		_eye(Vector3((-1.0 if i % 2 else 1.0) * _rng.randf_range(2.4, 5.0), y - 3.4 - i * 2.4, -5.4), _rng.randf_range(0.7, 1.4), false,
			_rng.randf_range(-0.3, 0.3))
	_motes(6, pale, 110, 0.10, 0.8)


## Rais qui s'échappent de la porte et tournent lentement.
func _build_gate_rays(at: Vector3, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 18:
		var a: float = TAU * k / 18.0
		var w: float = _rng.randf_range(0.04, 0.11)
		var reach: float = _rng.randf_range(9.0, 17.0)
		for v: Array in [[0.0, 0.0, 0.30], [a - w, reach, 0.0], [a + w, reach, 0.0]]:
			st.set_color(Color(color, v[2]))
			st.add_vertex(Vector3(cos(v[0]), sin(v[0]), 0.0) * float(v[1]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	mi.material_override = m
	mi.position = at
	_at.add_child(mi)
	_spin.append([mi, Vector3.BACK, 0.05])


## Bras pâle et trop long, qui sort de la paroi.
func _arm_at(zone: Node3D, side: float, y: float, length: float) -> void:
	life.add_root(zone, side, y, length, 0.13, 6, _pal.folk_face, _rng.randf_range(-3.4, -1.2))
