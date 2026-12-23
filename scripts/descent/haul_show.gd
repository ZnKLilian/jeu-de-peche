class_name HaulShow
extends Node3D
## La remontée, en trois temps :
## 1. les yeux du Guetteur s'ouvrent un à un dans le ciel (HaulEyes) : leurs nombres se multiplient (la chance) ;
## 2. la ligne tire, et pour chaque rang franchi une force plus grande vient tirer avec le pêcheur, pendant que
##    la caméra recule : épouvantails (lavandières à la Rivière), moulin, chapelle noyée, boss du lieu, main du
##    Guetteur. Un rang modeste va vite, une longue remontée annonce déjà une belle prise ;
## 3. le poisson jaillit, immense, puis sa mutation se joue.

const FORCES := {
	&"etang": ["À la main", "Les épouvantails", "Le moulin", "La chapelle noyée", "La Vieille Mère", "Le Guetteur"],
	&"riviere": ["À la main", "Les lavandières", "Le moulin", "La chapelle noyée", "Le Passeur", "Le Guetteur"],
}
const WORDS: Array[String] = ["À la force des bras", "Ça résiste", "C'est lourd", "C'est énorme", "C'est monstrueux", "Il t'aide à tirer"]
## Vitesse de la mise en scène selon le rang.
const PACE: Array[float] = [2.0, 1.6, 1.25, 1.0, 1.0, 1.0]
const REACH: Array[float] = [4.6, 9.0, 15.0, 22.0, 26.0, 36.0]    ## recul de la caméra
const FISH_SIZE: Array[float] = [0.9, 1.5, 2.6, 4.6, 8.0, 15.0]     ## longueur du poisson montré (m)

var ui: DescentUI
var cam: Camera3D
var zone: PondZone
var fisher: Fisher
var watcher: SkyWatcher
var pace: float = 1.0                ## vitesse de la mise en scène
var fast: bool = false               ## un clic accélère toute la mise en scène
var _rng: RandomNumberGenerator
var _pal: Palette
var _f: Vector3
var _r: Vector3
var _w: Vector3                      ## là où la ligne entre dans l'eau
var _side: float = 1.0
var _look: Vector3
var _goal: Vector3
var _goal_look: Vector3
var _speed: float = 2.2
var _shake: float = 0.0
var _rope: MeshInstance3D
var _rope_to: Node3D
var _time: float = 0.0
var _wheel: Node3D
var _bell: OmniLight3D
var _crowd: Array[Node3D] = []
var _hand: Node3D
var _risen: Array[Node3D] = []
var _rays: MeshInstance3D
var _eyes: HaulEyes
var _purse: int = 1                    ## multiplicateur d'or des yeux dorés
var _fish: MeshInstance3D
var _fish_at: Vector3


func setup(seat: Transform3D, side: float, rng: RandomNumberGenerator) -> void:
	_pal = Palette.get_default()
	_rng = rng
	_f = -seat.basis.z
	_f.y = 0.0
	_f = _f.normalized()
	_r = _f.cross(Vector3.UP).normalized()
	_side = side
	_w = seat.origin + _f * 5.0
	_w.y = 0.0
	cam = Camera3D.new()
	cam.far = 900.0
	cam.fov = 55.0
	add_child(cam)
	_frame(0)
	cam.position = _goal
	_look = _goal_look
	_rope = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 8
	_rope.mesh = c
	var m := StandardMaterial3D.new()
	m.albedo_color = _pal.folk_bone
	m.emission_enabled = true
	m.emission = _pal.folk_bone
	m.emission_energy_multiplier = 0.25
	_rope.material_override = m
	_rope.visible = false
	add_child(_rope)


func _frame(k: int) -> void:
	var d: float = REACH[k]
	_goal = _w - _f * d + _r * _side * d * 0.32 + Vector3(0.0, 1.3 + d * 0.27, 0.0)
	_goal_look = _w + _f * d * 0.55 + Vector3(0.0, [0.7, 1.3, 2.4, 5.0, 6.5, 16.0][k], 0.0)


## Attend `t` secondes, dix fois moins si le joueur a cliqué.
func _wait(t: float) -> void:
	var left: float = t
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time() * (10.0 if fast else pace)


# --- 1. Les yeux ----------------------------------------------------------------------------

## Un œil par zone entamée, de plus en plus vite ; un clic accélère. Chacun s'ouvre à la valeur de sa zone, puis ce
## qui s'est passé pendant la descente la fait bouger. `boost` : chance du matériel, des objets et des talents (0,4 =
## +40 %), ajoutée une fois les yeux ouverts. Renvoie la chance.
func open_eyes(eyes: Array[EyeRules.Eye], boost: float = 0.0) -> float:
	var n: int = eyes.size()
	var luck: float = 1.0
	# La caméra lève les yeux avec le pêcheur : l'eau en bas, le ciel partout ailleurs.
	_goal = _w - _f * 9.6 + _r * _side * 2.6 + Vector3(0.0, 2.1, 0.0)
	_goal_look = _w + _f * 26.0 + Vector3(0.0, 8.6, 0.0)
	cam.position = _goal + Vector3(0.0, -0.6, 0.0) - _f * 1.2
	_look = _w + _f * 20.0 + Vector3(0.0, 1.5, 0.0)
	_speed = 2.0
	_purse = 1
	_tally(1.0)
	if watcher != null:
		watcher.forced = 0.55
	_eyes = HaulEyes.new()
	add_child(_eyes)
	_eyes.setup(_goal, _f, _r, _w, _rng)
	_eyes.lay_out(eyes)
	await _wait(0.45)
	var worth: Array[int] = []   # valeur de chaque œil déjà ouvert, telle qu'on la voit
	for k in n:
		var e: EyeRules.Eye = eyes[k]
		# Ça s'emballe : le premier prend son temps, les derniers tombent en rafale.
		var u: float = float(k) / maxf(n - 1, 1.0)
		var beat: float = lerpf(1.0, 0.26, pow(u, 0.7)) if n > 1 else 0.8
		worth.append(e.base)
		_eyes.open(k, _word(e))
		AudioManager.play(&"carillon_os", -2.0, 0.0, 0.72 + 0.075 * k)
		_shake = 0.05 * mini(e.base, 6)
		ui.shock(_on_screen(k), 0.28 * mini(e.base, 4), HaulEyes.color_for(e.kind, e.base), 0.45)
		_tally(_product(worth))
		match e.kind:
			EyeRules.Kind.TWIN:
				if e.source >= 0:
					_eyes.link(k, e.source)
					AudioManager.play(&"chuchotement", -2.0)
			EyeRules.Kind.GOLD:
				_purse += 1
				_tally(_product(worth))
				AudioManager.play(&"caisse", 0.0)
				ui.haze(HaulEyes.color_for(e.kind, 1), 0.18, 0.9)
				await _wait(0.45 * beat)
			EyeRules.Kind.BLIND:
				AudioManager.play(&"rate", -5.0, 0.0, 0.7)
				ui.hush(0.35, 0.5)
		for step: Dictionary in e.steps:
			await _wait(0.46 * beat)
			var up: bool = int(step["value"]) > worth[k]
			worth[k] = step["value"]
			_eyes.shift(k, worth[k], step["text"])
			AudioManager.play(&"cloche" if up else &"craquement", -7.0, 0.0, 1.5 + 0.12 * worth[k] if up else 0.8)
			_tally(_product(worth))
		if e.value >= 4:
			if not e.steps.is_empty():
				await _wait(0.22 * beat)
			_eyes.react(k)
			_sky_answers(e.value, HaulEyes.color_for(e.kind, e.value), _on_screen(k))
			await _wait(lerpf(0.42, 0.62 if e.value == 4 else 0.85, beat))
		for i: int in e.closes:
			# L'œil de sang exige son dû.
			worth[i] = 1
			if eyes[i].kind == EyeRules.Kind.GOLD:
				_purse -= 1
			_eyes.shut(i)
			AudioManager.play(&"casse", -3.0, 0.0, 0.7)
			_shake = 0.4
			_tally(_product(worth))
			await _wait(0.40 * beat + 0.12)
		await _wait(0.72 * beat)
	luck = _product(worth)
	if boost > 0.0:
		luck *= 1.0 + boost
		AudioManager.play(&"parfait", -4.0)
		_tally(luck, "  ·  +%d %%" % roundi(boost * 100.0))
		await _wait(0.35)
	if n > 0:
		# Tous fixent la ligne ; les nombres se rejoignent, et le total tombe.
		_eyes.gather(_goal + (_goal_look - _goal).normalized() * 24.0 + Vector3(0.0, 3.6, 0.0))
		await _wait(0.42)
		var col: Color = _heat(luck)
		var weight: float = clampf(log(maxf(luck, 1.0)) / log(900.0), 0.15, 1.0)
		ui.slam("×%s" % DescentUI.spaced(roundi(luck)), col, 0.55 + 0.45 * weight)
		ui.shock(Vector2(0.5, 0.42), 0.6 + weight, col, 0.7)
		AudioManager.play(&"glas", lerpf(-6.0, 4.0, weight), 0.0, 1.1 - 0.35 * weight)
		if weight > 0.6:
			AudioManager.play(&"ruee", 0.0)
		_shake = 0.25 + 0.5 * weight
		await _wait(0.95)
	_eyes.smoulder()
	return luck


## Compteur du haut : la chance du moment, et l'or des yeux dorés.
func _tally(luck: float, more: String = "") -> void:
	ui.count("Chance%s%s" % [more, "  ·  or ×%d" % _purse if _purse > 1 else ""], "×%s" % DescentUI.spaced(roundi(luck)),
		_heat(luck) if luck > 1.0 else UITheme.ink(), true)


static func _product(values: Array[int]) -> float:
	var out: float = 1.0
	for v: int in values:
		out *= v
	return out


static func _word(e: EyeRules.Eye) -> String:
	match e.kind:
		EyeRules.Kind.TWIN:
			return "œil jumeau"
		EyeRules.Kind.BLOOD:
			return "œil de sang"
		EyeRules.Kind.GOLD:
			return "œil doré"
		EyeRules.Kind.BLIND:
			return "œil aveugle"
	return e.layer.display_name


func _on_screen(k: int) -> Vector2:
	var at: Vector3 = _eyes.spot(k)
	if cam.is_position_behind(at):
		return Vector2(0.5, 0.3)
	return cam.unproject_position(at) / get_viewport().get_visible_rect().size


## Un gros multiplicateur : le Guetteur se dresse, la brume prend la couleur de l'œil, le nombre frappe l'écran.
func _sky_answers(value: int, color: Color, spot: Vector2) -> void:
	if watcher != null:
		watcher.forced = 1.0
	ui.slam("×%d" % value, color, 0.75 if value == 4 else 1.0)
	ui.shock(spot, 1.3 if value == 4 else 2.0, color, 0.9)
	ui.haze(color, 0.20 if value == 4 else 0.32, 1.4)
	ui.flash(color, 0.35 if value == 4 else 0.6, 0.5)
	AudioManager.play(&"glas", 3.0, 0.0, 0.75 if value == 4 else 0.55)
	AudioManager.play(&"prise_epique" if value == 4 else &"prise_legendaire", -3.0)
	_shake = 0.45 if value == 4 else 0.8
	Ripple.spawn(self, _w + Vector3(0.0, 0.03, 0.0), 9.0 + 4.0 * mini(value - 4, 2), 1.8, 0.95)


static func _heat(luck: float) -> Color:
	var k: int = 0
	for i in DescentRules.ODDS.size():
		if luck >= DescentRules.ODDS[i]:
			k = i
	return UITheme.rarity(Rarities.ORDER[k])


# --- 2. La traction ----------------------------------------------------------------------

## `boss` : le boss qu'on remonte (il ne vient pas tirer sa propre ligne), ou null.
func pull(rank: int, boss: FishData = null) -> void:
	pace = PACE[rank]
	ui.count("Remontée", "1 sur 1", UITheme.rarity(&"commun"), true)
	fisher.rod_bend = 1.0
	var names: Array = FORCES.get(zone.map_id, FORCES[&"etang"])
	for k in rank + 1:
		if k == 4 and boss != null:
			continue
		ui.haul_rank = k
		var col: Color = UITheme.rarity(Rarities.ORDER[k])
		_frame(k)
		_speed = 2.6
		if k > 0:
			ui.flash(_pal.folk_wax, 0.75, 0.5)
			AudioManager.play(&"caisse", 0.0, 0.0, 1.0 - 0.06 * k)
			Splash.spawn(self, _w, 1.0)
			Ripple.spawn(self, _w + Vector3(0.0, 0.03, 0.0), 2.0 + k * 3.0, 1.4, 0.9 + 0.015 * k)
			_shake = 0.35 + 0.09 * k
			ui.shock(Vector2(0.5, 0.6), 0.5 + 0.25 * k, col, 0.6)
		_call_force(k)
		ui.title(WORDS[k], names[k], col, 1.0)
		var a: float = DescentRules.ODDS[k - 1] if k > 0 else 1.0
		var b: float = DescentRules.ODDS[k]
		var time: float = 0.9 + 0.22 * k
		var t: float = 0.0
		var tick: float = 0.0
		while t < 1.0:
			await get_tree().process_frame
			var dt: float = get_process_delta_time() * (10.0 if fast else pace)
			t = minf(t + dt / time, 1.0)
			ui.strain = 0.25 + 0.12 * k * t
			tick -= dt
			if tick <= 0.0:
				tick = 0.09
				AudioManager.play(&"tic", -8.0, 0.02, 0.8 + 0.5 * t + 0.1 * k)
			ui.count("Remontée", "1 sur %s" % DescentUI.spaced(roundi(lerpf(a, b, t * t))), col, false)
		ui.count("Remontée", "1 sur %s" % DescentUI.spaced(int(b)), col, true)
		await _wait(0.45)
	# Suspense : tout s'arrête, la ligne vibre, l'image se vide de sa couleur.
	_shake = 0.0
	ui.strain = 0.0
	ui.hush(0.75, 0.75 / pace)
	AudioManager.play(&"grincement")
	await _wait(0.75)


func _call_force(k: int) -> void:
	_rope.visible = k > 0
	match k:
		1:
			if zone.map_id == &"riviere":
				_call_washers()
			else:
				_call_effigies()
		2:
			AudioManager.play(&"craquement")
			var mill: Node3D = _rise("moulin", _w + _f * 7.5 - _r * _side * 7.5, -0.6, 7.0, 1.0)
			_wheel = Node3D.new()
			mill.add_child(_wheel)
			_wheel.position = Vector3(-0.6, 2.2, -0.35)
			DecorModels.place(_wheel, "moulin_roue")
			_lamp(mill, Vector3(-1.0, 2.3, 3.4), _pal.hamlet_window, 2.0, 9.0)
			_rope_to = _anchor(_wheel, Vector3.ZERO)
		3:
			AudioManager.play(&"glas", 4.0)
			var church: Node3D = _rise("chapelle", _w + _f * 17.0 + _r * _side * 2.0, -1.4, 15.0, 1.25)
			_bell = _lamp(church, Vector3(0.0, 7.1, -4.6), _pal.hamlet_window, 5.0, 16.0)
			_lamp(church, Vector3(0.0, 2.0, -7.0), _pal.hamlet_window, 2.5, 9.0)
			_rope_to = _anchor(church, Vector3(0.0, 7.0, -5.8))
		4:
			_call_mother()
		5:
			_call_hand()


func _anchor(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


func _plain_light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)
	return l


func _lamp(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.light_specular = 0.1
	parent.add_child(l)
	LightHalo.attach(l, reach * 0.22, 0.25)
	return l


## Un bâtiment sort de l'eau, ruisselant, la façade vers le pêcheur.
func _rise(id: String, at: Vector3, y: float, depth: float, s: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.transform = Transform3D(Basis.looking_at(-_f, Vector3.UP).scaled(Vector3.ONE * s), Vector3(at.x, y - depth, at.z))
	DecorModels.place(n, id)
	_risen.append(n)
	n.create_tween().tween_property(n, "position:y", y, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 5:
		var a: float = TAU * i / 5.0
		Splash.spawn(self, Vector3(at.x, 0.0, at.z) + Vector3(cos(a), 0.0, sin(a)) * 3.0 * s, 1.0)
	Ripple.spawn(self, Vector3(at.x, 0.03, at.z), 7.0 * s, 1.8, 0.95)
	return n


func _call_effigies() -> void:
	AudioManager.play(&"chuchotement", 4.0)
	if zone.folk == null or zone.folk._heads.is_empty():
		return
	for i in 5:
		var src: Node3D = zone.folk._heads[i % zone.folk._heads.size()].get_parent()
		var e: Node3D = src.duplicate() as Node3D
		add_child(e)
		var at: Vector3 = _w + _f * (2.4 + 0.25 * i) - _r * _side * (1.4 + 1.25 * i)
		e.transform = Transform3D(Basis.looking_at((_w - at).normalized(), Vector3.UP), at + Vector3(0.0, -3.2, 0.0))
		e.create_tween().tween_property(e, "position:y", -0.55, 0.7).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_crowd.append(e)
		Ripple.spawn(self, Vector3(at.x, 0.03, at.z), 1.3, 1.2)
	_lamp(_crowd[1], Vector3(0.0, 1.6, 1.2), _pal.lamp_light, 1.6, 6.0)
	_rope_to = _anchor(_crowd[3], Vector3(0.0, 1.5, -0.3))


## Cinq lavandières sortent de l'eau et tirent, comme on essore un drap.
func _call_washers() -> void:
	AudioManager.play(&"chuchotement", 4.0)
	for i in 5:
		var n := Node3D.new()
		add_child(n)
		DecorModels.place(n, "lavandiere")
		DecorModels.place(n, "lavandiere_bras", Transform3D(Basis.IDENTITY, Vector3(0.2, 0.74, -0.12)))
		var at: Vector3 = _w + _f * (2.4 + 0.25 * i) - _r * _side * (1.4 + 1.25 * i)
		n.transform = Transform3D(Basis.looking_at((_w - at).normalized(), Vector3.UP).scaled(Vector3.ONE * 1.35), at + Vector3(0.0, -3.0, 0.0))
		n.create_tween().tween_property(n, "position:y", -0.15, 0.7).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_crowd.append(n)
		Ripple.spawn(self, Vector3(at.x, 0.03, at.z), 1.3, 1.2)
	_lamp(_crowd[1], Vector3(0.0, 1.6, 1.2), _pal.lamp_light, 1.6, 6.0)
	_rope_to = _anchor(_crowd[3], Vector3(0.0, 1.0, -0.4))


## Le boss du lieu se dresse et tire à son tour.
func _call_mother() -> void:
	AudioManager.play(&"hululement", 4.0)
	var mother: FishData = EconomyManager.boss_of(zone.map_id)
	var n := Node3D.new()
	add_child(n)
	var at: Vector3 = _w + _f * 13.0 - _r * _side * 4.0
	n.transform = Transform3D(Basis(_r * _side, Vector3.UP, (_r * _side).cross(Vector3.UP)), at + Vector3(0.0, -8.0, 0.0))
	var mi: MeshInstance3D = FishModel.instance(mother, [], 1.0)
	n.add_child(mi)
	_risen.append(n)
	mi.set_instance_shader_parameter(&"self_light", 0.2)
	var s: float = 13.0 / mother.length
	mi.scale = Vector3.ONE * s
	mi.rotation.z = 0.35
	BossOrnament.attach_for(mi, mother, s)
	_lamp(n, Vector3(2.0, 3.0, 5.0), _pal.folk_flame, 4.0, 14.0)
	n.create_tween().tween_property(n, "position:y", 9.5, 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Splash.spawn(self, Vector3(at.x, 0.0, at.z), 1.0)
	Ripple.spawn(self, Vector3(at.x, 0.03, at.z), 14.0, 2.0, 0.965)
	_rope_to = _anchor(mi, Vector3(mother.length * 0.5, 0.0, 0.0))


## La main du Guetteur descend du ciel et prend la ligne entre deux doigts.
func _call_hand() -> void:
	AudioManager.play(&"glas", 6.0, 0.0, 0.6)
	if watcher != null:
		watcher.forced = 1.0
	_hand = Node3D.new()
	add_child(_hand)
	var at: Vector3 = _w + _f * 26.0 + _r * _side * 5.0
	_hand.transform = Transform3D(Basis.looking_at(-_f, Vector3.UP), Vector3(at.x, 62.0, at.z))
	var m: ShaderMaterial = WatcherBody.fur(&"patte")
	m.set_shader_parameter(&"haze", 0.12)
	m.set_shader_parameter(&"low", -80.0)
	m.set_shader_parameter(&"brightness", 2.4)
	var paw: MeshInstance3D = LowPolyShapes.make_instance(_hand, WatcherBody.mesh(&"patte"),
		Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3.ONE * 6.2), Vector3.ZERO), false)
	paw.material_override = m
	_plain_light(_hand, Vector3(-9.0, -3.0, -12.0), _pal.watcher_eye, 14.0, 40.0)
	_plain_light(_hand, Vector3(12.0, 14.0, -14.0), _pal.dread_moon, 9.0, 46.0)
	_hand.create_tween().tween_property(_hand, "position:y", 22.0, 1.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_rope_to = _anchor(_hand, Vector3(0.6, -11.5, -2.0))


# --- 3. L'apparition -----------------------------------------------------------------------

func reveal(fish: FishData, rank: int, muts: Array) -> void:
	var col: Color = Rarities.color(fish.rarity)
	var size: float = FISH_SIZE[rank]
	if fish.boss:
		size = 11.0
	ui.flash(_pal.folk_wax, 1.0, 0.9)
	AudioManager.play([&"prise", &"prise", &"prise_rare", &"prise_epique", &"prise_legendaire", &"prise_legendaire"][rank], 2.0)
	AudioManager.play(&"eclabousse", 2.0)
	_rope.visible = false
	fisher.rod_bend = 0.0
	fisher.show_rod(false)
	_sink()
	_shake = 0.2 + 0.08 * rank
	_fish = FishModel.instance(fish, [], 0.6)
	_fish.set_instance_shader_parameter(&"self_light", 0.34)
	add_child(_fish)
	_fish_at = _w + _f * (1.0 + size * 0.55) + Vector3(0.0, 0.75 + size * 0.24, 0.0)
	var pose := Basis(_r, Vector3.UP, _r.cross(Vector3.UP))
	var s: float = size / fish.length
	_fish.transform = Transform3D(pose.scaled(Vector3.ONE * s), _fish_at - Vector3(0.0, size + 1.0, 0.0))
	var tw: Tween = _fish.create_tween()
	tw.tween_method(func(u: float) -> void:
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		_fish.transform = Transform3D((pose * Basis(Vector3.BACK, TAU * (1.0 - e) * 0.75)).scaled(Vector3.ONE * s),
			_fish_at + Vector3(0.0, sin(u * PI) * size * 0.35 - (1.0 - e) * (size + 1.0), 0.0)), 0.0, 1.0, 1.0)
	_goal = _fish_at - _f * (size * 0.95 + 1.9) + Vector3(0.0, size * 0.10 + 0.25, 0.0)
	_goal_look = _fish_at + _r * size * 0.12
	_speed = 3.2
	for i in 6:
		Splash.spawn(self, _w + _r * (i - 2.5) * size * 0.18, 1.0)
	Ripple.spawn(self, _w + Vector3(0.0, 0.03, 0.0), 3.0 + size * 1.5, 2.0, 0.95)
	_build_rays(col, size, rank)
	if _eyes != null:
		_eyes.close()
		_eyes = null
	ui.shock(Vector2(0.5, 0.55), 0.8 + 0.3 * rank, col, 0.8)
	var from: Vector3 = _fish_at - _f * size * 0.8 + Vector3(0.0, size * 0.5, 0.0)
	var key: OmniLight3D = _plain_light(self, from, col.lerp(Color.WHITE, 0.55), 1.6 + 0.35 * rank, size * 2.2 + 2.0)
	key.light_specular = 0.6
	if fish.boss:
		BossOrnament.attach_for(_fish, fish, s)
	ui.title("Boss" if fish.boss else Rarities.display_name(fish.rarity), fish.display_name,
		UITheme.ember() if fish.boss else UITheme.rarity(fish.rarity), 2.2)
	await _wait(1.5)
	if muts == [&"geant"]:
		# Il enfle, encore et encore.
		var grown: Tween = _fish.create_tween()
		grown.tween_property(_fish, "scale", _fish.scale * Mutations.GIANT_SIZE, 1.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		AudioManager.play(&"record", 2.0)
		_shake = 0.3
		ui.title("Mutation", "Géant  ×2", UITheme.muted(Mutations.color(&"geant")), 1.6)
		await _wait(1.4)
	elif not muts.is_empty():
		# La mutation se joue : les robes défilent, de plus en plus lentement, et la bonne s'arrête.
		var wheel: Array[StringName] = Mutations.TINTED
		for k in 13:
			var id: StringName = wheel[k % wheel.size()] if k < 12 else muts[0]
			_fish.material_override = FishModel.material(fish, [id])
			AudioManager.play(&"clic", -4.0, 0.0, 0.8 + 0.06 * k)
			await _wait(0.06 + 0.018 * k)
		ui.flash(Mutations.color(muts[0]), 0.7, 0.6)
		AudioManager.play(&"record", 2.0)
		_shake = 0.3
		ui.title("Mutation", "%s  ×%d" % [Mutations.display_name(muts[0]), int(Mutations.multiplier_of(muts[0]))],
			UITheme.muted(Mutations.color(muts[0])), 1.6)
		await _wait(1.4)


## Les forces rentrent sous l'eau : il ne reste que le poisson, la nuit et ce qui regarde.
func _sink() -> void:
	for n: Node3D in _risen + _crowd:
		n.create_tween().tween_property(n, "position:y", n.position.y - 17.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _hand != null:
		_hand.create_tween().tween_property(_hand, "position:y", 60.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _build_rays(color: Color, size: float, rank: int) -> void:
	_rays = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size * (4.6 + 0.35 * rank)
	_rays.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/reveal_rays.gdshader")
	m.set_shader_parameter(&"smoke", HaulEyes.smoke())
	m.set_shader_parameter(&"tint", color)
	m.set_shader_parameter(&"richness", rank / 5.0)
	m.set_shader_parameter(&"strength", 0.0)
	_rays.material_override = m
	_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rays)
	_rays.global_transform = Transform3D(Basis(_r, Vector3.UP, -_f), _fish_at + _f * size * 0.55)
	var tw: Tween = _rays.create_tween()
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"strength", x), 0.0, 0.45 + 0.09 * rank, 0.5)
	# Gerbe d'eau et de lumière autour du poisson.
	for part: Array in [[Palette.get_default().foam, 60 + 30 * rank, 0.018, 1.0], [color, 30 + 40 * rank, 0.024, 0.55]]:
		var p := GPUParticles3D.new()
		p.amount = part[1]
		p.lifetime = 2.2
		p.one_shot = true
		p.explosiveness = 0.9
		p.visibility_aabb = AABB(Vector3.ONE * -size * 4.0, Vector3.ONE * size * 8.0)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(size * 0.45, 0.1, size * 0.15)
		pm.direction = Vector3.UP
		pm.spread = 34.0
		pm.initial_velocity_min = sqrt(size) * 2.2
		pm.initial_velocity_max = sqrt(size) * 6.2
		pm.gravity = Vector3(0.0, -9.0 * float(part[3]) * maxf(sqrt(size) * 0.6, 0.6), 0.0)
		pm.scale_min = 0.4
		pm.scale_max = 1.5
		pm.color_ramp = DescentSet._fade_ramp()
		p.process_material = pm
		p.draw_pass_1 = HaulEyes.ember_quad(size * float(part[2]), part[0])
		add_child(p)
		p.global_transform = Transform3D(Basis(_r, Vector3.UP, -_f), Vector3(_fish_at.x, 0.1, _fish_at.z))
		p.restart()


func _exit_tree() -> void:
	if watcher != null:
		watcher.forced = -1.0
	if fisher != null:
		fisher.rod_bend = 0.0
		fisher.show_rod(true)


func _process(delta: float) -> void:
	_time += delta
	_shake = move_toward(_shake, 0.0, delta * 0.45)
	var w: float = 1.0 - exp(-_speed * delta * (4.0 if fast else 1.0))
	cam.position = cam.position.lerp(_goal, w)
	_look = _look.lerp(_goal_look, w)
	var calm: float = 0.35 if GameOptions.reduce_flashes else 1.0
	var jolt := Vector3(sin(_time * 53.0) + sin(_time * 37.0), sin(_time * 47.0) + sin(_time * 31.0), sin(_time * 41.0)) * _shake * _shake * 0.42 * calm
	cam.look_at_from_position(cam.position + jolt, _look, Vector3.UP)
	if _wheel != null:
		_wheel.rotate_z(delta * 3.0)
	if _bell != null:
		_bell.light_energy = 4.0 + 2.0 * sin(_time * 5.0)
	for i in _crowd.size():
		_crowd[i].rotation.x = -0.22 + 0.16 * sin(_time * 5.0 - i * 0.35)
	if _hand != null:
		_hand.rotation.z = 0.04 * sin(_time * 1.3)
	if _rope.visible and _rope_to != null:
		var a: Vector3 = _w
		var b: Vector3 = _rope_to.global_position
		var thick: float = 0.016 + 0.0022 * REACH[maxi(ui.haul_rank, 0)]
		var stretch := Basis.from_scale(Vector3(thick, a.distance_to(b), thick))
		_rope.global_transform = Transform3D(LowPolyShapes.basis_from_y((b - a).normalized()) * stretch,
			(a + b) * 0.5 + Vector3(sin(_time * 60.0) * 0.02, 0.0, 0.0))
