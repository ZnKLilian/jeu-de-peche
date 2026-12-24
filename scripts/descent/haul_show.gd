class_name HaulShow
extends Node3D
## La remontée, en trois temps :
## 1. les yeux du Guetteur s'ouvrent un à un dans le ciel (HaulEyes) : leurs nombres se multiplient (la chance) ;
## 2. une ombre de poisson sort la première (HaulShade), et ne dit rien de la prise. Sous elle, la ligne arrache au fond
##    une chose par degré de chance (HaulLadder, Rarities.ORDER), chacune plus énorme que la
##    précédente. Les premières défilent, les dernières prennent leur temps : plus on approche du but, plus ça résiste.
##    Chacune laisse sa trace à l'ombre, qui enfle et change ; c'est joué d'avance, seul le spectacle le raconte.
##    Au tout dernier degré, plus rien ne tire, et c'est la main du Guetteur (WatcherHand) qui sort de l'eau ;
## 3. la peau d'ombre se déchire sur le vrai poisson, immense, puis sa mutation se joue.

const FISH_SIZE: Array[float] = [1.0, 1.5, 2.6, 3.0, 3.8, 4.6, 5.3, 6.3, 7.5, 8.7, 10.0, 11.5, 13.0, 15.0, 17.0]     ## longueur du poisson montré (m)
## Degrés qui défilent vite avant les derniers, et durées (s) d'un degré rapide et du dernier.
const SLOW_STEPS: float = 4.0
const QUICK: float = 0.50
const HEAVY: float = 1.55
## Moment d'un degré où la chose laisse sa trace à l'ombre, et longueur de l'ombre par rapport au poisson de ce degré.
const GIFT: float = 0.52
const SHADE: float = 0.88
## La main du Guetteur : largeur de la paume (m), et distance où elle sort.
const HAND: float = 13.0
const HAND_FAR: float = 24.0
const HAND_NEAR: float = 11.5         ## à la Rivière : au milieu du courant
## La Rivière est plus étroite : tout s'y passe plus près, et la main y est un peu moins large.
const RIVER: float = 0.72
## Calque des choses que la lune éclaire (sans blanchir la brume autour).
const LIT: int = 1 << 3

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
var _time: float = 0.0
var _ladder: HaulLadder
var _wrecks: Array[HaulTreasure] = []  ## choses déjà arrachées, qui flottent autour
var _last: HaulTreasure                ## celle qui tient encore la ligne
var _shade: HaulShade                  ## l'ombre de poisson, au bout de la ligne
var _chain: MeshInstance3D             ## de l'ombre à la chose qui pend sous elle
var _pit: MeshInstance3D
var _rain: GPUParticles3D
var _hand: WatcherHand
var _hand_at: Vector3
var _near: float = 1.0               ## 1 à l'étang, RIVER à la Rivière
var _key: OmniLight3D
var _back: OmniLight3D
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
	_frame_start()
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
	_chain = _rope.duplicate()
	add_child(_chain)
	# Tout se charge pendant que les yeux s'ouvrent.
	_ladder = HaulLadder.of(zone.map_id)
	_near = RIVER if zone.map_id == &"riviere" else 1.0
	HaulTreasure.warm(_ladder)
	_shade = HaulShade.new()
	add_child(_shade)
	_shade.setup(_w + _f * 1.2 - Vector3(0.0, 2.2, 0.0), Basis(_r, Vector3.UP, -_f), Rarities.color(&"commun"))


func _frame_start() -> void:
	_goal = _w - _f * 4.6 + _r * _side * 1.5 + Vector3(0.0, 2.5, 0.0)
	_goal_look = _w + _f * 2.5 + Vector3(0.0, 0.7, 0.0)


## Cadre une chose haute de `size` posée en `at` : assez près pour qu'elle écrase, assez bas pour qu'elle domine.
func _frame_on(at: Vector3, size: float) -> void:
	var d: float = 2.7 + size * 1.97
	_goal = Vector3(at.x, 0.0, at.z) - _f * d + _r * _side * (1.0 + d * 0.16) + Vector3(0.0, 1.2 + d * 0.14, 0.0)
	_goal_look = Vector3(at.x, 0.45 + size * 0.50, at.z)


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


# --- 2. Ce qui remonte -------------------------------------------------------------------

## `boss` : le boss qu'on remonte, ou null.
func pull(rank: int, boss: FishData = null) -> void:
	pace = 1.3 if rank < 3 else 1.0
	ui.count("Remontée", "1 sur 1", UITheme.rarity(&"commun"), true)
	fisher.rod_bend = 1.0
	_pit = HaulFx.pit(self, _w + _f * 2.0 + Vector3(0.0, 0.16, 0.0), 2.5, -_f)
	if rank == Rarities.ORDER.size() - 1:
		WatcherHand.warm()
	await _raise_shade()
	for k in rank + 1:
		if k >= _ladder.steps.size():
			await _the_hand()
			return
		await _tear_out(k, rank)
	# Suspense : tout s'arrête, la ligne vibre, l'image se vide de sa couleur.
	_shake = 0.0
	ui.strain = 0.0
	if boss != null:
		ui.title("Ce n'était que ce qu'il gardait", boss.display_name, UITheme.ember(), 0.9)
	ui.hush(0.55, 0.85 / pace)
	AudioManager.play(&"grincement")
	AudioManager.play(&"battement", 2.0, 0.0, 1.2)
	_shade.convulse(0.85 / pace)
	await _wait(0.85)


## Un degré : la chose crève la surface, résiste, puis cède. La toute dernière tient encore : c'est le poisson qui l'arrache.
func _tear_out(k: int, rank: int) -> void:
	var d: HaulTreasureData = _ladder.steps[k]
	var near: float = 1.0 - clampf((rank - k) / SLOW_STEPS, 0.0, 1.0)   # 0 : ça défile, 1 : le dernier
	var time: float = lerpf(QUICK, HEAVY + 0.045 * k, near * near)
	var col: Color = UITheme.rarity(Rarities.ORDER[k])
	var raw: Color = Rarities.color(Rarities.ORDER[k])
	ui.haul_rank = k
	_speed = lerpf(4.2, 2.3, near)
	_glow_pit(raw, 1.6 + d.size * 0.95, 0.35 + 0.045 * k)
	if watcher != null:
		watcher.forced = minf(0.35 + 0.045 * k, 1.0)
	var it := HaulTreasure.new()
	add_child(it)
	it.setup(d, _w + _f * (1.0 + d.size * 0.62) + _r * _side * d.size * (0.10 if k % 2 == 0 else -0.10), -_f)
	it.haul()
	_last = it
	_frame_on(it._base, d.size)
	_light_up(d.size, raw)
	_rope.visible = true
	ui.title(d.cue, d.display_name, col, maxf(time + 0.25, 0.7))
	var a: float = DescentRules.ODDS[k - 1] if k > 0 else 1.0
	var b: float = DescentRules.ODDS[k]
	var t: float = 0.0
	var tick: float = 0.0
	var out: bool = false
	var given: bool = false
	while t < 1.0:
		await get_tree().process_frame
		var dt: float = get_process_delta_time() * (10.0 if fast else pace)
		t = minf(t + dt / time, 1.0)
		it.lift = 1.0 - pow(1.0 - t, 2.2)
		it.strain = smoothstep(0.35, 1.0, t) * (0.35 + 0.65 * near)
		ui.strain = (0.12 + 0.045 * k) * t * (0.4 + 0.6 * near)
		if not out and it.lift > 0.42:
			out = true
			_surface(it, k, near, raw)
			HaulSiphon.pour(self, it, _shade, d.glow if d.power > 0.0 else raw, 26 + roundi(110.0 * near) + 4 * k,
				time * (1.0 - t) / pace + 0.25)
		if not given and t >= GIFT:
			given = true
			_mark(d, k, near, raw, time)
		_follow(it)
		tick -= dt
		if tick <= 0.0:
			tick = 0.09
			AudioManager.play(&"tic", -8.0, 0.02, 0.7 + 0.4 * t + 0.05 * k)
		ui.count("Remontée", "1 sur %s" % DescentUI.spaced(roundi(lerpf(a, b, t * t))), col, false)
	ui.count("Remontée", "1 sur %s" % DescentUI.spaced(int(b)), col, true)
	if k == rank:
		await _wait(0.40)
		return
	# Elle cède, et ce n'était pas encore le poisson.
	AudioManager.play(&"dechirure", lerpf(-9.0, -1.0, near), 0.05, clampf(1.35 - 0.045 * k, 0.7, 1.35))
	HaulFx.spill(self, it.middle(), d.spill, d.size, d.glow if d.power > 0.0 else raw)
	it.give_way(_berth(k, d.size))
	_wrecks.append(it)
	_shake = maxf(_shake, lerpf(0.18, 0.40 + 0.03 * k, near))
	if near > 0.3:
		ui.shock(_spot_of(it.middle()), 0.30 + 0.05 * k, col, 0.5)
	await _wait(lerpf(0.05, 0.42, near))


## L'ombre crève la surface, seule, au bout de la ligne : on ne sait pas encore ce que c'est.
func _raise_shade() -> void:
	var at: Vector3 = _w + _f * 1.2
	ui.haul_rank = 0
	_rope.visible = true
	_goal = at - _f * 2.9 + _r * _side * 0.8 + Vector3(0.0, 1.35, 0.0)
	_goal_look = at + Vector3(0.0, 0.85, 0.0)
	_speed = 6.5
	ui.title("Quelque chose a mordu", "Une ombre", UITheme.ink(), 1.1)
	AudioManager.play(&"eclabousse", -4.0, 0.05, 1.15)
	AudioManager.play(&"chuchotement", -5.0)
	_shade.goal = at + Vector3(0.0, 1.15, 0.0)
	_shade.length_goal = 0.95
	_shade.glow(1.1, 0.5)
	await _wait(0.16)
	HaulFx.crown(self, Vector3(at.x, 0.02, at.z), 0.42, 0.75, 1.1)
	HaulFx.spray(self, Vector3(at.x, 0.02, at.z), 90, 0.035, 0.28, 3.4)
	Ripple.spawn(self, Vector3(at.x, 0.03, at.z), 3.0, 1.7, 0.93)
	_shake = 0.12
	await _wait(1.15)


## L'ombre reste au-dessus de la chose qu'elle arrache ; tant que rien ne vient, la charge la tire vers l'eau.
func _follow(it: HaulTreasure) -> void:
	var low: float = 0.45 + _shade.length * 0.42
	var high: float = it.hook_point().y + 0.25 + _shade.length * 0.10 - it.data.size * 0.13
	# Devant elle, jamais derrière : c'est l'ombre qu'on regarde.
	_shade.goal = Vector3(it.global_position.x, maxf(low, high), it.global_position.z) - _f * (it.data.size * 0.34 + _shade.length * 0.10)
	_shade.struggle = 0.35 + 0.65 * it.strain


## La chose laisse sa trace à l'ombre.
func _mark(d: HaulTreasureData, k: int, near: float, raw: Color, time: float) -> void:
	var ink: Color = d.glow if d.power > 0.0 else raw
	_shade.haste = lerpf(11.0, 6.0, near)
	_shade.take(d.trace, ink, SHADE * FISH_SIZE[k], lerpf(0.30, 0.75, near) / pace)
	AudioManager.play(&"battement", lerpf(-6.0, 3.0, near), 0.0, 1.25 - 0.03 * k)
	if near > 0.3:
		ui.title(d.deed, d.display_name, UITheme.rarity(Rarities.ORDER[k]), maxf(time * 0.6, 0.7))
		AudioManager.play(&"chuchotement", -4.0 + 4.0 * near)
		HaulFx.burst(self, _shade.middle(), ink, 40 + 8 * k, 0.04 + 0.012 * _shade.length, _shade.length * 0.3, 1.6 * sqrt(_shade.length), 0.1,
			HaulFx.Look.EMBER, 1.6)
		ui.shock(_spot_of(_shade.middle()), 0.12 + 0.02 * k, ink, 0.45)
		_shake = maxf(_shake, 0.10 + 0.02 * k)


## Elle sort de l'eau : plus elle est rare, plus le lac entier le sent.
func _surface(it: HaulTreasure, k: int, near: float, raw: Color) -> void:
	var s: float = it.data.size
	var at := Vector3(it.global_position.x, 0.02, it.global_position.z)
	HaulFx.crown(self, at, s * 0.40 + 0.25, s * 0.75 + 0.5, 1.2 + s * 0.05)
	HaulFx.spray(self, at, 80 + int(s * 26.0), 0.03 + s * 0.009, s * 0.42, 3.0 * sqrt(s))
	Ripple.spawn(self, at + Vector3(0.0, 0.02, 0.0), s * 2.2 + 1.0, 1.7, 0.92 + 0.004 * k)
	AudioManager.play(it.data.sound, lerpf(-7.0, 2.0, near), 0.0, it.data.pitch)
	AudioManager.play(&"eclabousse", minf(-6.0 + s * 0.6, 2.0), 0.05, clampf(1.25 - s * 0.035, 0.6, 1.25))
	_shake = maxf(_shake, lerpf(0.12, 0.30 + 0.035 * k, near))
	ui.flash(raw, lerpf(0.10, 0.45, near), 0.4)
	if k >= 6:
		# À partir du Légendaire, la lumière monte du fond avec elle.
		HaulFx.burst(self, at, raw, 40 + 14 * k, 0.05 + s * 0.010, s * 0.6, 2.2 * sqrt(s), -0.05, HaulFx.Look.EMBER, 2.8)
	if k >= 8 and near > 0.2:
		ui.haze(raw, 0.10 + 0.02 * (k - 8), 1.2)
		AudioManager.play(&"glas", lerpf(-8.0, 1.0, near), 0.0, 1.0 - 0.05 * (k - 8))
	if k >= 9:
		_reverse_rain(k, raw)
	if k >= 11 and near > 0.5:
		AudioManager.play(&"grondement", 0.0, 0.0, 1.0 - 0.08 * (k - 11))
		for i in 2:
			Ripple.spawn(self, at + Vector3(0.0, 0.03 + 0.01 * i, 0.0), s * (3.2 + 1.4 * i), 2.4 + 0.5 * i, 0.965)


## La lune se penche sur ce qui sort : sans elle, la nuit n'en montrerait qu'une ombre.
func _light_up(size: float, color: Color) -> void:
	if _key == null:
		_key = _plain_light(self, _goal, _pal.dread_moon, 0.0, 10.0)
		_back = _plain_light(self, _goal, color, 0.0, 10.0)
		for l: OmniLight3D in [_key, _back]:
			l.light_volumetric_fog_energy = 0.0
			l.light_cull_mask = LIT
			l.omni_attenuation = 0.7
	var at: Vector3 = _last._base
	_key.global_position = at - _f * size * 1.15 - _r * _side * size * 0.95 + Vector3(0.0, size * 1.35 + 0.8, 0.0)
	_key.omni_range = size * 4.2 + 4.0
	_key.light_energy = 15.0 + size * 1.5
	_back.global_position = at + _f * size * 0.75 + _r * _side * size * 0.12 + Vector3(0.0, size * 0.45, 0.0)
	_back.light_color = color
	_back.omni_range = size * 3.0 + 3.0
	_back.light_energy = 7.0 + size * 0.7


## Où une chose arrachée va s'écraser : tantôt à gauche, tantôt à droite, de plus en plus loin.
func _berth(k: int, size: float) -> Vector3:
	var sign_: float = -1.0 if k % 2 == 0 else 1.0
	return _w + _f * (3.5 + size * 0.9 + k * 1.5) * _near + _r * _side * sign_ * (3.2 + size * 0.95 + k * 0.9)


func _spot_of(at: Vector3) -> Vector2:
	if cam.is_position_behind(at):
		return Vector2(0.5, 0.5)
	return cam.unproject_position(at) / get_viewport().get_visible_rect().size


func _glow_pit(color: Color, radius: float, power: float) -> void:
	var m: ShaderMaterial = _pit.material_override
	m.set_shader_parameter(&"tint", color)
	var tw: Tween = _pit.create_tween().set_parallel()
	tw.tween_property(_pit, "scale", Vector3.ONE * radius, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "shader_parameter/power", power,
		0.35).from(float(m.get_shader_parameter(&"power")) if m.get_shader_parameter(&"power") != null else 0.0)


## Passé l'Englouti, l'eau tombe vers le haut.
func _reverse_rain(k: int, color: Color) -> void:
	if _rain == null:
		_rain = GPUParticles3D.new()
		_rain.amount = 700
		_rain.lifetime = 4.0
		_rain.visibility_aabb = AABB(Vector3(-50.0, -2.0, -50.0), Vector3(100.0, 60.0, 100.0))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(34.0, 0.1, 34.0)
		pm.direction = Vector3.UP
		pm.spread = 3.0
		pm.initial_velocity_min = 1.0
		pm.initial_velocity_max = 4.0
		pm.gravity = Vector3(0.0, 2.6, 0.0)
		pm.scale_min = 0.4
		pm.scale_max = 1.4
		pm.color_ramp = DescentSet._fade_ramp()
		_rain.process_material = pm
		add_child(_rain)
		_rain.global_position = _w + _f * 16.0
	_rain.draw_pass_1 = HaulEyes.ember_quad(0.09, color.lerp(_pal.deep_glow_pale, 0.5))
	_rain.amount_ratio = clampf(0.3 + 0.15 * (k - 9), 0.0, 1.0)


# --- Le dernier degré ----------------------------------------------------------------------

## Plus rien ne tire. Le Guetteur n'est plus derrière les montagnes : il est dessous. Ses doigts percent l'eau un à un,
## la paume se dresse, son œil s'ouvre, regarde le pêcheur, et la main se referme sur tout.
func _the_hand() -> void:
	var k: int = Rarities.ORDER.size() - 1
	var red: Color = _pal.watcher_beam
	var hand: float = HAND * _near
	_hand_at = _w + _f * (HAND_FAR if _near == 1.0 else HAND_NEAR)
	var at: Vector3 = _hand_at
	# 1. Le silence.
	_last = null
	_rope.visible = false
	fisher.rod_bend = 0.0
	ui.strain = 0.0
	for l: OmniLight3D in [_key, _back]:
		create_tween().tween_property(l, "light_energy", 0.0, 1.2)
	_shake = 0.0
	# L'ombre se fige, et tout ce qu'on lui a donné s'éteint.
	_shade.struggle = 0.0
	_shade.haste = 1.6
	_shade.goal = _w + _f * 7.0 * _near + Vector3(0.0, 3.4, 0.0)
	_shade.length_goal = 7.0 * _near
	_shade.fade(0.85, 1.4)
	_shade.glow(0.35, 1.4)
	if watcher != null:
		watcher.forced = 0.0
		watcher.create_tween().tween_property(watcher, "away", 1.0, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _eyes != null:
		_eyes.close()
		_eyes = null
	if _rain != null:
		_rain.emitting = false
	ui.hide_count()
	ui.hush(1.0, 5.0)
	_glow_pit(_pal.dread_fog, 5.0, 0.4)
	_goal = _w - _f * 9.0 + _r * _side * 3.4 + Vector3(0.0, 2.6, 0.0)
	_goal_look = _w + _f * 30.0 + Vector3(0.0, 5.0, 0.0)
	_speed = 1.1
	ui.title("", "Plus rien ne tire", UITheme.ink(), 1.5)
	await _wait(2.1)
	# 2. Ce qui flottait s'enfonce, le lac devient noir, des yeux s'y ouvrent.
	ui.title("Il n'est plus derrière les montagnes", "Regarde l'eau", UITheme.rarity(&"guetteur"), 2.0)
	_pit.global_position = Vector3(at.x, 0.18, at.z)
	_pit.scale = Vector3.ONE * 6.0
	_glow_pit(red, hand * 2.5, 1.0)
	# Elle glisse au-dessus du gouffre, toute noire sur tous ces yeux.
	_shade.goal = at - _f * hand * 0.55 + Vector3(0.0, 3.2, 0.0)
	_shade.color(red, 1.5)
	for i in _wrecks.size():
		_wrecks[i].swallow(at, 1.8 + 0.12 * i)
	var m: ShaderMaterial = _pit.material_override
	m.set_shader_parameter(&"whirl", 1.6)
	create_tween().tween_method(func(x: float) -> void: m.set_shader_parameter(&"eyes", x), 0.0, 1.0, 2.4 / pace)
	_goal = _w - _f * 9.0 + _r * _side * 4.0 + Vector3(0.0, 15.0, 0.0)
	_goal_look = at + Vector3(0.0, 0.0, 0.0)
	for i in 4:
		AudioManager.play(&"battement", 1.0 + i, 0.0, 0.8 + 0.06 * i)
		_shake = 0.14 + 0.05 * i
		ui.haze(red, 0.10 + 0.03 * i, 0.5)
		await _wait(0.72 - 0.07 * i)
	# 3. Les doigts, un à un.
	_hand = WatcherHand.new()
	add_child(_hand)
	_hand.setup(hand)
	_hand.curl = [1.0, 1.0, 1.0, 1.0, 1.0]
	_hand.stare = fisher.global_position + Vector3(0.0, 1.0, 0.0)
	_hand.global_transform = Transform3D(Basis.looking_at(-_f, Vector3.UP).scaled(Vector3.ONE * hand), at - Vector3(0.0, hand * 1.42, 0.0))
	_goal = _w - _f * 17.0 + _r * _side * 7.0 + Vector3(0.0, 5.0, 0.0)
	_goal_look = at + Vector3(0.0, 6.0, 0.0)
	_speed = 2.0
	var order: Array[int] = [1, 3, 0, 4, 2]
	for i in order.size():
		var f: int = order[i]
		_hand.create_tween().tween_method(func(x: float) -> void: _hand.curl[f] = x, 1.0, 0.06 + 0.03 * i,
			0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var spot: Vector3 = _hand.global_transform * (WatcherHand.ROOTS[f] * Vector3(1.35, 0.0, 1.0))
		spot.y = 0.02
		HaulFx.crown(self, spot, 3.4, 9.0 + i, 1.9)
		HaulFx.spray(self, spot, 420, 0.13, 2.4, 13.0)
		Ripple.spawn(self, spot + Vector3(0.0, 0.04, 0.0), 13.0, 2.0, 0.95)
		AudioManager.play(&"glas", 2.0 + i, 0.0, 0.92 - 0.11 * i)
		AudioManager.play(&"eclabousse", 2.0, 0.05, 0.62)
		_shake = 0.42 + 0.08 * i
		await _wait(0.46 - 0.03 * i)
	await _wait(0.35)
	# 4. La paume se dresse ; tout le lac se vide autour d'elle.
	AudioManager.play(&"grondement", 5.0, 0.0, 0.62)
	_hand.tremble = 1.0
	# La paume la soulève : l'ombre repose contre les doigts.
	_shade.held = _hand
	_shade.goal = Vector3(0.0, 0.52, -0.42)
	_shade.haste = 3.0
	_goal = at - _f * hand * 3.0 + _r * _side * hand * 0.35 + Vector3(0.0, 4.0, 0.0)
	_goal_look = at + Vector3(0.0, hand * 1.22, 0.0)
	create_tween().tween_property(cam, "fov", 64.0, 2.4)
	_speed = 1.7
	var up: Tween = _hand.create_tween()
	up.tween_property(_hand, "global_position:y", hand * 0.44, 2.6 / pace).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for i in 5:
		HaulFx.crown(self, Vector3(at.x, 0.02, at.z) - _f * 1.0, hand * (0.55 + 0.10 * i), hand * (0.55 + 0.12 * i), 2.2)
		Ripple.spawn(self, Vector3(at.x, 0.05 + 0.01 * i, at.z), hand * (1.8 + i), 2.6, 0.965)
		HaulFx.spray(self, Vector3(at.x, 0.5, at.z), 700, 0.17, hand * 0.6, 17.0)
		_shake = 0.75
		await _wait(0.46)
	# 5. Elle s'arrête. Rien. Puis l'œil s'ouvre.
	_hand.tremble = 0.0
	_shake = 0.0
	ui.hush(1.0, 2.2)
	ui.title("", "…", UITheme.ink(), 0.7)
	await _wait(1.25)
	ui.haul_rank = k
	_hand.create_tween().tween_property(_hand, "open", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shade.fade(0.0, 0.3)
	_shade.take(HaulTreasureData.Trace.EYES, red, 7.6 * _near, 1.1)
	_shade.take(HaulTreasureData.Trace.GAZE, red, 7.6 * _near, 1.1)
	_shade.glow(1.2, 0.5)
	_shade.struggle = 1.0
	AudioManager.play(&"souffle_proche", 6.0)
	AudioManager.play(&"glas", 7.0, 0.0, 0.42)
	AudioManager.play(&"prise_legendaire", -4.0, 0.0, 0.5)
	ui.flash(red, 1.0, 0.9)
	ui.haze(red, 0.42, 3.2)
	ui.shock(_spot_of(_hand.eye_point()), 3.0, red, 1.2)
	ui.slam("1 sur %s" % DescentUI.spaced(int(DescentRules.ODDS[k])), red, 0.8)
	ui.count("Remontée", "1 sur %s" % DescentUI.spaced(int(DescentRules.ODDS[k])), UITheme.rarity(Rarities.ORDER[k]), true)
	_shake = 1.0
	HaulFx.burst(self, _hand.eye_point(), red, 320, 0.35, 4.0, 16.0, 0.05, HaulFx.Look.EMBER, 3.4)
	_speed = 0.9
	_goal += _f * 12.0 + Vector3(0.0, 0.5, 0.0)
	_goal_look = _hand.eye_point() + Vector3(0.0, 1.5, 0.0)
	await _wait(1.7)
	# Il quitte le pêcheur des yeux, et te regarde, toi.
	_hand.stare = cam.global_position
	ui.title("Il te regarde", "La main du Guetteur", UITheme.rarity(Rarities.ORDER[k]), 1.7)
	for i in 3:
		_hand.stare = cam.global_position
		AudioManager.play(&"battement", 4.0, 0.0, 0.7)
		_shake = 0.2
		await _wait(0.6)
	# 6. Elle se referme sur le ponton, la ligne, l'image.
	AudioManager.play(&"grondement", 6.0, 0.0, 0.8)
	_hand.tremble = 1.0
	_shake = 1.1
	_shade.convulse(0.55)
	_shade.haste = 60.0
	var grab: Tween = _hand.create_tween().set_parallel()
	grab.tween_property(_hand, "global_position", cam.global_position + (at - cam.global_position).normalized() * hand * 0.75 - Vector3(0.0,
		hand * 0.55, 0.0), 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for f in 5:
		grab.tween_method(func(x: float) -> void: _hand.curl[f] = x, _hand.curl[f], 0.80, 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _wait(0.38)
	await ui.cover(UITheme.shade(), 0.22)
	AudioManager.play(&"casse", 4.0, 0.0, 0.5)
	for w: HaulTreasure in _wrecks:
		w.visible = false
	_shade.visible = false
	for i in 2:
		AudioManager.play(&"battement", 6.0, 0.0, 0.62)
		await _wait(0.70)
	# Dans le noir, elle s'est rouverte : elle tend ce qu'elle a pris.
	grab.kill()
	_hand.tremble = 0.0
	_hand.curl = [0.34, 0.22, 0.26, 0.36, 0.42]
	_hand.global_transform = Transform3D((Basis.looking_at(-_f, Vector3.UP) * Basis(Vector3.RIGHT, 0.10)).scaled(Vector3.ONE * hand), at + Vector3(0.0,
		hand * 0.92, 0.0))
	_hand.stare = cam.global_position


# --- 3. L'apparition -----------------------------------------------------------------------

func reveal(fish: FishData, rank: int, muts: Array) -> void:
	var rarity: StringName = Rarities.ORDER[rank]
	var col: Color = Rarities.color(rarity)
	var size: float = FISH_SIZE[rank] * (_near if rank == Rarities.ORDER.size() - 1 else 1.0)
	if fish.boss:
		size = 11.0
	ui.flash(_pal.folk_wax, 1.0, 0.9)
	AudioManager.play(&"prise" if rank < 2 else &"prise_rare" if rank < 4 else &"prise_epique" if rank < 6 else &"prise_legendaire", 2.0)
	AudioManager.play(&"eclabousse", 2.0)
	_rope.visible = false
	fisher.rod_bend = 0.0
	fisher.show_rod(false)
	if _key != null:
		create_tween().tween_property(_key, "light_energy", 0.0, 0.5)
		create_tween().tween_property(_back, "light_energy", 0.0, 0.5)
	if _last != null:
		# Le poisson l'arrache en sortant.
		HaulFx.spill(self, _last.middle(), _last.data.spill, _last.data.size, _last.data.glow if _last.data.power > 0.0 else col)
		_last.give_way(_berth(rank, _last.data.size))
		_last = null
	_glow_pit(col, 2.0 + size, 0.30 if _hand == null else 0.9)
	_shake = 0.2 + 0.04 * rank
	_chain.visible = false
	_fish = FishModel.instance(fish, [], 0.6)
	var peel: ShaderMaterial = _shadow_skin(col)
	_fish.material_overlay = peel
	_fish.set_instance_shader_parameter(&"self_light", 0.34)
	add_child(_fish)
	_fish_at = _w + _f * (1.0 + size * 0.55) + Vector3(0.0, 0.75 + size * 0.24, 0.0)
	if _hand != null:
		# Posé devant la paume, sous l'œil resté ouvert. À la Rivière, la main a reculé pendant le noir :
		# sinon la caméra passerait derrière le panneau du ponton.
		if _near != 1.0:
			var back: Vector3 = _f * (HAND_FAR * _near - HAND_NEAR)
			_hand.position += back
			_hand_at += back
		_fish_at = _hand_at - _f * HAND * 0.90 * _near + Vector3(0.0, HAND * 0.33 * _near, 0.0)
	var pose := Basis(_r, Vector3.UP, _r.cross(Vector3.UP))
	var s: float = size / fish.length
	# Il prend la place exacte de l'ombre, sous sa peau.
	var from_at: Vector3 = _shade.middle() if _hand == null else _fish_at
	var from_s: float = _shade.length / fish.length if _hand == null else s * 0.85
	_shade.queue_free()
	_shade = null
	_fish.transform = Transform3D(pose.scaled(Vector3.ONE * from_s), from_at)
	var tw: Tween = _fish.create_tween()
	tw.tween_method(func(u: float) -> void:
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		var roll: float = 0.0 if _hand != null else TAU * e
		_fish.transform = Transform3D((pose * Basis(Vector3.RIGHT, roll)).scaled(Vector3.ONE * lerpf(from_s, s, e)),
			from_at.lerp(_fish_at, e) + Vector3(0.0, sin(u * PI) * size * 0.22, 0.0)), 0.0, 1.0, 0.95)
	# La peau d'ombre part en lambeaux, de la tête à la queue.
	var strip: Tween = _fish.create_tween()
	strip.tween_property(peel, "shader_parameter/torn", 1.0, 0.85 if rank < 4 else 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	strip.tween_callback(func() -> void: _fish.material_overlay = null)
	HaulFx.burst(self, from_at, col, 60 + 16 * rank, 0.03 + size * 0.008, size * 0.35, 2.0 * sqrt(size), 0.15, HaulFx.Look.EMBER, 2.4)
	HaulFx.burst(self, from_at, _pal.dread_fog.darkened(0.8), 50 + 10 * rank, 0.06 + size * 0.022, size * 0.35, 1.7 * sqrt(size), 0.35,
		HaulFx.Look.FLAKE, 2.2)
	_goal = _fish_at - _f * (size * 0.95 + 1.9) + Vector3(0.0, size * 0.10 + 0.25, 0.0)
	_goal_look = _fish_at + _r * size * 0.12
	if _hand != null:
		_goal = _fish_at - _f * (size * 1.22) + _r * _side * 2.0 - Vector3(0.0, 1.8, 0.0)
		_goal_look = _fish_at + _r * size * 0.06 + Vector3(0.0, HAND * 0.52 * _near, 0.0)
		cam.fov = 68.0
		cam.position = _goal + _f * 3.0
		_look = _goal_look
		_hand.stare = _fish_at
	_speed = 3.2
	for i in 6:
		Splash.spawn(self, _w + _r * (i - 2.5) * size * 0.18, 1.0)
	Ripple.spawn(self, _w + Vector3(0.0, 0.03, 0.0), 3.0 + size * 1.5, 2.0, 0.95)
	_build_rays(col, size, rank)
	if _eyes != null:
		_eyes.close()
		_eyes = null
	ui.shock(Vector2(0.5, 0.55), 0.8 + 0.12 * rank, col, 0.8)
	var from: Vector3 = _fish_at - _f * size * 0.8 + Vector3(0.0, size * 0.5, 0.0)
	var key: OmniLight3D = _plain_light(self, from, col.lerp(Color.WHITE, 0.55), 1.6 + 0.14 * rank, size * 2.2 + 2.0)
	key.light_specular = 0.6
	if _hand != null:
		key.light_energy = 18.0
		key.light_color = _pal.dread_moon
	# On le reconnaît d'abord ; son nom ne vient qu'après.
	await _wait(0.55)
	if fish.boss:
		BossOrnament.attach_for(_fish, fish, s)
	ui.title("Boss" if fish.boss else Rarities.display_name(rarity), fish.display_name,
		UITheme.ember() if fish.boss else UITheme.rarity(rarity), 2.2)
	await _wait(1.2)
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


## La peau d'ombre, posée sur le vrai poisson : même ondulation que lui.
func _shadow_skin(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ombre_peau.gdshader")
	var under: ShaderMaterial = _fish.material_override
	for p: StringName in [&"body_length", &"wave_amp", &"wave_count", &"wave_head", &"wave_speed"]:
		m.set_shader_parameter(p, under.get_shader_parameter(p))
	m.set_shader_parameter(&"night", _pal.dread_fog.darkened(0.93))
	m.set_shader_parameter(&"aura", HaulShade._linear(color))
	m.set_shader_parameter(&"torn", 0.0)
	return m


func _plain_light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)
	return l


func _build_rays(color: Color, size: float, rank: int) -> void:
	_rays = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size * (4.6 + 0.12 * rank)
	_rays.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/reveal_rays.gdshader")
	m.set_shader_parameter(&"smoke", HaulEyes.smoke())
	m.set_shader_parameter(&"tint", color)
	m.set_shader_parameter(&"richness", rank / 14.0)
	m.set_shader_parameter(&"strength", 0.0)
	_rays.material_override = m
	_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rays)
	_rays.global_transform = Transform3D(Basis(_r, Vector3.UP, -_f), _fish_at + _f * (size * 0.55 if _hand == null else HAND * 2.2 * _near))
	var tw: Tween = _rays.create_tween()
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"strength", x), 0.0, 0.45 + 0.033 * rank, 0.5)
	# Gerbe d'eau et de lumière autour du poisson.
	for part: Array in [[Palette.get_default().foam, 60 + 14 * rank, 0.018 / (1.0 + size * 0.10), 1.0], [color, 30 + 16 * rank,
		0.024 / (1.0 + size * 0.10), 0.55]]:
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
		if watcher.away > 0.0:
			watcher.create_tween().tween_property(watcher, "away", 0.0, 6.0).set_delay(3.0)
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
	if _shade == null:
		return
	if _rope.visible and fisher.rod_tip != null:
		_stretch(_rope, fisher.rod_tip.global_position, _shade.mouth(), 0.005 + 0.0028 * _shade.length)
	_chain.visible = _rope.visible and _last != null
	if _chain.visible:
		_stretch(_chain, _shade.belly(), _last.hook_point(), 0.010 + 0.0016 * _last.data.size)


func _stretch(rope: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	rope.global_transform = Transform3D(LowPolyShapes.basis_from_y((b - a).normalized()) * Basis.from_scale(Vector3(thick, a.distance_to(b), thick)),
		(a + b) * 0.5 + Vector3(sin(_time * 60.0) * 0.02, 0.0, 0.0))
