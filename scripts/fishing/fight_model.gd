class_name FightModel
extends RefCounted
## Combat d'un poisson, sans rien d'affiché : tension de la ligne, zone verte, progression, casse et décrochage.
## Chaque espèce a sa façon de se battre (`FishData.FightStyle`) et son poids (`FishData.fight_weight`).
## Un boss se bat en trois phases (longues courses, coups de tête, plongée finale) : chaque tiers de la
## progression ouvre la phase suivante, et la progression ne retombe jamais sous le tiers atteint.
## Le courant de la Rivière (`current`) tire sans cesse sur la ligne : la tension monte seule et la zone verte
## se tient plus haut ; il faut mouliner moins.
## La scène de pêche lit l'état chaque image ; les tests jouent des combats entiers en accéléré.

const TENSION_UP: float = 0.9             ## montée par seconde, bouton maintenu
const TENSION_DOWN: float = 0.7           ## descente par seconde, bouton relâché
const BREAK_TIME: float = 0.5             ## tension au maximum pendant ce temps : la ligne casse
const ESCAPE_TIME: float = 1.5            ## ligne détendue pendant ce temps : le poisson se décroche
const ZONE_SPEED: float = 0.9             ## vitesse de déplacement de la zone verte (par seconde) : lisible
## Boss : durée du combat (dans la zone verte, s), nervosité, poids, zone verte un peu plus étroite.
const BOSS_DURATION: float = 30.0
const BOSS_JERK: float = 0.65
const BOSS_WEIGHT: float = 0.45
const BOSS_ZONE: float = 0.9
## Courant (Rivière) : il tire sans cesse sur la ligne et pousse la zone verte vers le haut.
const CURRENT_PULL: float = 0.08
const CURRENT_ZONE: float = 0.07

enum Outcome { ONGOING, LANDED, BROKE, ESCAPED }
## Machine à états des coups de force : CALM → WARN → BURST → CALM.
enum Act { CALM, WARN, BURST }

var style: int = FishData.FightStyle.STEADY
var duration: float = 3.0
var jerk: float = 0.3
var weight: float = 0.0
## Première prise de la run : poisson docile, ni casse ni décrochage.
var tutorial: bool = false
var green_width: float = 0.3
var reel_bonus: float = 0.0

var tension: float = 0.45
var progress: float = 0.0
var zone_center: float = 0.5
var zone_width: float = 0.3
var outcome: int = Outcome.ONGOING
var t: float = 0.0
## Annonce de l'image (« rush », « leap », « dive », « shake », « sulk ») : la scène l'affiche puis l'efface.
var cue: StringName = &""
## Force d'un à-coup de cette image (0 = aucun) : éclaboussure et son.
var jolt: float = 0.0
## Préavis avant un coup de force (0 à 1) : le bouchon tremble.
var warning: float = 0.0
## Course en cours (0 à 1) : le bouchon est entraîné vers le large.
var run: float = 0.0
## Saut hors de l'eau : de 0 à 1 pendant le saut, -1 sinon.
var leap: float = -1.0
## Boss : vrai pour un combat de boss ; phase en cours (1 à 3, 0 hors boss).
var boss: bool = false
var boss_phase: int = 0
## Force du courant (0 : eau dormante, 1 : Rivière, 2 : Rivière en manche boss).
var current: float = 0.0

var _vel: float = 0.0
var _pull: float = 0.0
var _at_max: float = 0.0
var _at_min: float = 0.0
var _jerk_timer: float = 0.6
var _rng := RandomNumberGenerator.new()
var _act: int = Act.CALM
var _burst_started: bool = false
var _act_t: float = 0.0
var _next_act: float = 2.0
var _act_len: float = 1.0
var _shakes_left: int = 0
var _zone_target: float = 0.5
var _zone_scale: float = 1.0
var _gain: float = 1.0


static func for_fish(fish: FishData, first: bool, green: float, bonus: float, seed_: int) -> FightModel:
	var m := FightModel.new()
	m.tutorial = first
	m.style = FishData.FightStyle.STEADY if first else fish.fight_style
	m.duration = 2.2 if first else fish.fight_duration
	m.jerk = 0.15 if first else fish.fight_jerkiness
	m.weight = 0.0 if first else fish.fight_weight
	m.green_width = green
	m.reel_bonus = bonus
	m._rng.seed = seed_
	m._next_act = m._first_delay()
	return m


## Combat de boss : trois phases, plus long et plus dur qu'une prise ordinaire, mêmes commandes.
static func for_boss(green: float, bonus: float, seed_: int) -> FightModel:
	var m := FightModel.new()
	m.boss = true
	m.boss_phase = 1
	m.style = FishData.FightStyle.RUNNER
	m.duration = BOSS_DURATION
	m.jerk = BOSS_JERK
	m.weight = BOSS_WEIGHT
	m.green_width = green * BOSS_ZONE
	m.reel_bonus = bonus
	m._rng.seed = seed_
	m._next_act = m._first_delay()
	return m


func danger() -> float:
	return maxf(_at_max / BREAK_TIME, _at_min / ESCAPE_TIME)


func step(delta: float, pressed: bool) -> void:
	if outcome != Outcome.ONGOING:
		return
	t += delta
	cue = &""
	jolt = 0.0
	_burst_started = false
	_zone_scale = 1.0
	_gain = 1.0
	_pull = 0.0
	if boss:
		_update_boss(delta)
	else:
		_update_style(delta)

	var up: float = TENSION_UP * (1.0 + 0.5 * weight)
	var down: float = TENSION_DOWN * (1.0 - 0.3 * weight)
	tension += (up if pressed else -down) * delta
	tension += (_vel + _pull + current * CURRENT_PULL) * delta
	_vel *= exp(-7.0 * delta)
	tension = clampf(tension, 0.1, 0.9) if tutorial else clampf(tension, 0.0, 1.0)

	# Le courant remonte la zone verte, sans la pousser plus haut qu'une course du poisson ne le fait déjà.
	var target: float = maxf(_zone_target, minf(_zone_target + current * CURRENT_ZONE, 0.7))
	zone_center = move_toward(zone_center, clampf(target, 0.2, 0.8), ZONE_SPEED * delta)
	zone_width = green_width * _zone_scale
	var in_zone: bool = absf(tension - zone_center) <= zone_width * 0.5
	if in_zone or tutorial:
		progress += delta / duration * (1.0 + reel_bonus) * _gain
	else:
		progress = maxf(0.0, progress - delta * 0.05)
	# Les compteurs de casse et de décrochage redescendent au lieu de repartir de zéro : un à-coup qui
	# soulève la ligne un instant ne suffit plus à sauver un joueur qui ne mouline pas.
	_at_max = _at_max + delta if tension >= 0.999 else maxf(0.0, _at_max - delta * 2.0)
	_at_min = _at_min + delta if tension <= 0.02 else maxf(0.0, _at_min - delta * 2.0)
	if boss:
		# Paliers : une phase gagnée reste gagnée ; le tiers suivant ouvre la phase d'après.
		progress = maxf(progress, (boss_phase - 1) / 3.0)
		var reached: int = mini(3, int(progress * 3.0) + 1)
		if reached > boss_phase and progress < 1.0:
			boss_phase = reached
			cue = StringName("phase%d" % boss_phase)
			jolt = 1.0
			_act = Act.CALM
			_act_t = 0.0
			_next_act = 0.8
			warning = 0.0
	if progress >= 1.0:
		progress = 1.0
		outcome = Outcome.LANDED
	elif _at_max >= BREAK_TIME:
		outcome = Outcome.BROKE
	elif _at_min >= ESCAPE_TIME:
		outcome = Outcome.ESCAPED


# --- Façons de se battre -------------------------------------------------------------

func _update_style(delta: float) -> void:
	match style:
		FishData.FightStyle.FRETFUL:
			# Frétille : petits à-coups très rapprochés dans les deux sens, zone qui tremblote.
			_jolts(delta, 0.5, 0.5, 0.9, 0.22, 0.5)
			_zone_target = 0.5 + sin(t * 2.3) * 0.06 + sin(t * 3.7) * 0.03
		FishData.FightStyle.HEAVY:
			# Poids mort : rares à-coups, mais la ligne se tend vite (voir `weight`) ; zone qui roule lentement.
			_jolts(delta, 0.65, 0.7, 1.4, 1.2, 2.6)
			_zone_target = 0.5 + sin(t * 0.45) * 0.12
		FishData.FightStyle.RUNNER:
			# Rushs : un temps de calme, un préavis, puis il file. La zone monte : laisse-le tirer sans mouliner.
			_jolts(delta, 0.6, 0.6, 1.2, 0.9, 1.8)
			_zone_target = 0.5 + sin(t * 0.8) * 0.08
			_bursts(delta, &"rush", 0.45, 0.7, 1.1)
			if _act == Act.BURST:
				_pull = 0.95 * (0.8 + 0.4 * jerk)
				_zone_target = 0.7
				run = minf(1.0, run + delta * 3.0)
		FishData.FightStyle.DIVER:
			# Plongées : longues courses vers le fond. La zone descend : donne du fil, mouline peu.
			_jolts(delta, 0.6, 0.5, 1.0, 1.0, 2.0)
			_zone_target = 0.5 + sin(t * 0.6) * 0.08
			_bursts(delta, &"dive", 0.5, 1.6, 2.6)
			if _act == Act.BURST:
				_pull = 0.45
				_zone_target = 0.32
				run = minf(1.0, run + delta * 1.5)
		FishData.FightStyle.SHAKER:
			# Coups de tête : rafales d'à-coups alternés, puis un répit.
			_jolts(delta, 0.6, 0.5, 1.0, 1.2, 2.2)
			_zone_target = 0.5 + sin(t * 1.1) * 0.1
			_bursts(delta, &"shake", 0.25, 0.6, 0.9)
			if _act == Act.BURST and _shakes_left > 0 and _act_t >= (4 - _shakes_left) * 0.17:
				_shakes_left -= 1
				var s: float = 1.0 if _shakes_left % 2 == 0 else -1.0
				_vel += s * _rng.randf_range(1.3, 1.9) * (0.4 + jerk)
				jolt = 0.7
		FishData.FightStyle.SULKER:
			# Se terre : il colle au fond par moments. La zone monte et la progression ralentit :
			# il faut tenir la ligne plus tendue pour l'en décoller.
			_jolts(delta, 0.6, 0.6, 1.2, 1.0, 2.2)
			_zone_target = 0.5 + sin(t * 0.7) * 0.08
			_bursts(delta, &"sulk", 0.5, 1.8, 2.8)
			if _act == Act.BURST:
				_pull = 0.2
				_zone_target = 0.7
				_zone_scale = 0.85
				_gain = 0.55
		FishData.FightStyle.LEAPER:
			# Sauts : il jaillit hors de l'eau et la ligne mollit d'un coup. Mouline vite pour la reprendre.
			_jolts(delta, 0.6, 0.8, 1.6, 0.7, 1.5)
			_zone_target = 0.5 + sin(t * 0.9) * 0.1
			_bursts(delta, &"leap", 0.35, 0.6, 0.6)
			leap = _act_t / _act_len if _act == Act.BURST else -1.0
			if _burst_started:
				_vel -= 2.2 * (0.8 + 0.6 * jerk)
				jolt = 1.0
		FishData.FightStyle.DRIFTER:
			# Dérive : la zone glisse loin d'un bord à l'autre, sans prévenir ; peu d'à-coups.
			_jolts(delta, 0.5, 0.5, 1.0, 1.4, 2.6)
			_zone_target = 0.5 + sin(t * 0.55) * 0.22 + sin(t * 1.7 + 1.0) * 0.07
		_:
			# Régulier : à-coups au hasard, plutôt vers la casse ; zone qui oscille doucement.
			_jolts(delta, 0.6, 0.8, 1.9, 0.5, 1.5)
			_zone_target = 0.5 + sin(t * 0.8) * 0.14 * jerk
	if _act != Act.BURST or style == FishData.FightStyle.LEAPER:
		run = maxf(0.0, run - delta * 1.2)


## Boss : phase 1, longues courses vers le large ; phase 2, rafales de coups de tête ;
## phase 3, plongée finale (la zone descend et rétrécit, la progression ralentit pendant les plongées).
func _update_boss(delta: float) -> void:
	match boss_phase:
		1:
			_jolts(delta, 0.6, 0.6, 1.2, 0.9, 1.8)
			_zone_target = 0.5 + sin(t * 0.7) * 0.1
			_bursts(delta, &"rush", 0.6, 1.8, 2.8)
			if _act == Act.BURST:
				# Elle tire fort, mais moins vite que la ligne ne se détend : lâcher le moulinet suffit.
				_pull = 0.45
				_zone_target = 0.68
				run = minf(1.0, run + delta * 2.0)
		2:
			_jolts(delta, 0.55, 0.6, 1.2, 0.8, 1.6)
			_zone_target = 0.5 + sin(t * 1.3) * 0.12
			_bursts(delta, &"shake", 0.35, 0.8, 1.1)
			if _act == Act.BURST and _shakes_left > 0 and _act_t >= (4 - _shakes_left) * 0.2:
				_shakes_left -= 1
				var s: float = 1.0 if _shakes_left % 2 == 0 else -1.0
				_vel += s * _rng.randf_range(1.4, 2.0) * (0.4 + jerk)
				jolt = 0.8
		_:
			_jolts(delta, 0.5, 0.5, 1.0, 1.0, 2.0)
			_zone_target = 0.45 + sin(t * 0.6) * 0.08
			_bursts(delta, &"dive", 0.6, 2.2, 3.2)
			if _act == Act.BURST:
				_pull = 0.4
				_zone_target = 0.3
				_zone_scale = 0.9
				_gain = 0.7
				run = minf(1.0, run + delta * 1.2)
	if _act != Act.BURST:
		run = maxf(0.0, run - delta * 1.2)


## À-coups au hasard : `up` = part vers la casse, force entre `lo` et `hi`, intervalle entre `gap_lo` et `gap_hi`
## (raccourci pour les poissons nerveux).
func _jolts(delta: float, up: float, lo: float, hi: float, gap_lo: float, gap_hi: float) -> void:
	if _act == Act.BURST:
		return  # pendant un coup de force, il n'y a que lui
	_jerk_timer -= delta
	if _jerk_timer > 0.0:
		return
	var s: float = 1.0 if _rng.randf() < up else -1.0
	_vel += s * _rng.randf_range(lo, hi) * (0.4 + jerk)
	_jerk_timer = _rng.randf_range(gap_lo, gap_hi) / (0.45 + jerk)
	jolt = 0.3 + jerk * 0.4


## Coups de force à intervalles : préavis de `warn` secondes, puis `len_lo` à `len_hi` secondes de force.
func _bursts(delta: float, kind: StringName, warn: float, len_lo: float, len_hi: float) -> void:
	if tutorial:
		return
	_act_t += delta
	match _act:
		Act.CALM:
			warning = 0.0
			if _act_t >= _next_act:
				_act = Act.WARN
				_act_t = 0.0
				cue = kind
		Act.WARN:
			warning = clampf(_act_t / warn, 0.0, 1.0)
			if _act_t >= warn:
				_act = Act.BURST
				_act_t = 0.0
				_act_len = _rng.randf_range(len_lo, len_hi)
				_shakes_left = 4
				_burst_started = true
				warning = 0.0
		Act.BURST:
			if _act_t >= _act_len:
				_act = Act.CALM
				_act_t = 0.0
				# Plus il est nerveux, plus les coups de force reviennent vite.
				_next_act = _rng.randf_range(1.6, 3.2) * (1.3 - 0.5 * jerk)


func _first_delay() -> float:
	return _rng.randf_range(0.9, 1.8)
