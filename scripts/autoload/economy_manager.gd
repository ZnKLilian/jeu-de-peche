extends Node
## Règles de l'économie : valeur des prises, bourriche, ventes, améliorations et objectifs.
## Les données vivent dans GameState ; les changements sont annoncés par EventBus.
##
## Valeur d'une prise (étape actuelle) :
##   espèce × zone × rareté × mutation × taille (0,8 à 1,5) × (1 + canne) × Aquapédia × (1,25 si Parfait) × combo

const UPGRADE_DIR: String = "res://resources/upgrades"
const AUTOMATION_DIR: String = "res://resources/automation"
const FISH_DIR: String = "res://resources/fish"
const ZONE_VALUE := {&"etang": 1.0}
const PERFECT_BONUS: float = 1.25
const BASE_CREEL: int = 10
## Plancher de l'attente, quelles que soient les améliorations (s).
const MIN_WAIT: float = 0.5
## Bonus du lancer parfait (90 à 100 %) sur la Chance.
const LUCKY_CAST_BONUS: float = 0.10
## Aquapédia : +0,5 % de valeur par rang de collection (Bronze = 1 … Diamant = 4),
## +5 % par page dont toutes les espèces accessibles sont découvertes.
const RANK_VALUE_BONUS: float = 0.005
const PAGE_VALUE_BONUS: float = 0.05
## Vivier : places au départ, pour les prises des aides.
const BASE_TANK: int = 40
## Les aides ne profitent que de la moitié de la Chance. Les taux de base et la pitié ne changent pas.
const AUTO_LUCK: float = 0.5
## Tirages automatiques au plus par image, et intervalle (s) entre deux mises à jour de l'affichage.
const AUTO_MAX_DRAWS: int = 30
const AUTO_FLUSH: float = 0.5
## Les petites tailles sont plus courantes : taille = min + (max − min) × aléa^SIZE_BIAS.
const SIZE_BIAS: float = 1.7
## Absence : part du rythme des aides, durée comptée au plus (s) et durée en dessous de laquelle rien n'est versé (s).
const OFFLINE_SHARE: float = 0.5
const OFFLINE_MAX: int = 8 * 3600
const OFFLINE_MIN: int = 60
## Zones et leur nom de page dans l'Aquapédia.
const ZONE_NAMES := {&"etang": "Étang"}

## Améliorations du matériel, triées pour l'affichage.
var upgrades: Array[UpgradeData] = []
## Onglet « Flotte » : aides automatiques, vivier, vente rapide et vente automatique.
var fleet: Array[UpgradeData] = []
## Espèces connues : identifiant → FishData.
var species: Dictionary = {}
## Vrai pendant une partie (le temps de jeu et les objectifs avancent).
var playing: bool = false
## Débogage : rang ou mutation imposés au prochain tirage (&"" = tirage normal).
var forced_rarity: StringName = &""
var forced_mutation: StringName = &""
## Vrai tant que le joueur pêche lui-même : son moulinet auto attend.
var player_fishing: bool = false
## Vrai pendant un versement de la vente automatique : l'interface ne fait pas sauter le compteur d'or.
var quiet_gain: bool = false

var _by_id: Dictionary = {}
var _auto_rng := RandomNumberGenerator.new()
var _auto_due: Dictionary = {}          # aide → fraction de prise en attente
var _auto_gold := BigNumber.new()       # ventes automatiques pas encore versées
var _flush_left: float = 0.0
# Tables des tirages automatiques, refaites à chaque mise à jour (elles ne changent qu'avec les achats et l'Aquapédia).
var _auto_pools: Dictionary = {}        # rang → espèces
var _auto_cumul: Dictionary = {}        # rang garanti par la pitié (ou &"") → bornes cumulées
var _auto_rank_value: Dictionary = {}   # rang → valeur moyenne d'une prise
var _auto_bonus: float = 1.0
var _auto_average: float = 0.0


func _ready() -> void:
	_auto_rng.randomize()
	_load_upgrades(UPGRADE_DIR, upgrades)
	_load_upgrades(AUTOMATION_DIR, fleet)
	EventBus.game_loaded.connect(_reset_automation)
	for path: String in _list_resources(FISH_DIR):
		var f := load(path) as FishData
		if f != null:
			species[f.id] = f


func _process(delta: float) -> void:
	if playing:
		GameState.add_stat("play_time", delta)
		_run_automation(delta)


func _load_upgrades(dir: String, into: Array[UpgradeData]) -> void:
	for path: String in _list_resources(dir):
		var u := load(path) as UpgradeData
		if u != null:
			into.append(u)
			_by_id[u.id] = u
	into.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.sort_order < b.sort_order)


# --- Valeur des prises -----------------------------------------------------------

## Facteur de taille : 0,8 pour la plus petite longueur de l'espèce, 1,5 pour la plus grande.
static func size_factor(fish: FishData, cm: float) -> float:
	var span: float = maxf(fish.size_max_cm - fish.size_min_cm, 0.001)
	return 0.8 + 0.7 * clampf((cm - fish.size_min_cm) / span, 0.0, 1.0)


func catch_value(fish: FishData, cm: float, perfect: bool, combo_multiplier: float, muts: Array = []) -> BigNumber:
	var bonus: float = (1.0 + rod_value_bonus()) * collection_bonus() * combo_multiplier
	return _value_with(fish, cm, muts, bonus * (PERFECT_BONUS if perfect else 1.0))


## Valeur d'une espèce avant taille, mutation et bonus.
static func base_worth(fish: FishData) -> float:
	return fish.base_value * float(ZONE_VALUE.get(fish.zone, 1.0)) * Rarities.value_multiplier(fish.rarity)


static func _value_with(fish: FishData, cm: float, muts: Array, bonus: float) -> BigNumber:
	var v: float = base_worth(fish) * Mutations.multiplier(muts) * size_factor(fish, cm) * bonus
	# Des pièces entières tant que les montants restent lisibles.
	if v < 1.0e9:
		v = maxf(1.0, roundf(v))
	return BigNumber.of(v)


# --- Bourriche -----------------------------------------------------------------

func creel_capacity() -> int:
	return BASE_CREEL + int(round(effect(&"bourriche")))


func creel_full() -> bool:
	return GameState.creel.size() >= creel_capacity()


## Compte une prise (statistiques, objectifs) et la garde dans la bourriche s'il reste de la place.
## Renvoie l'entrée enregistrée, ou un dictionnaire vide si la prise a été relâchée.
func register_catch(fish: FishData, cm: float, kg: float, perfect: bool, combo_count: int, combo_multiplier: float,
		muts: Array[StringName] = []) -> Dictionary:
	# La valeur est calculée avant la mise à jour de la collection : le nouveau rang profite aux suivantes.
	var value: BigNumber = catch_value(fish, cm, perfect, combo_multiplier, muts)
	GameState.add_stat("catches")
	_note_catch(fish, cm)
	EventBus.pity_changed.emit()
	if not muts.is_empty():
		GameState.add_stat("mutations")
	if Rarities.rank(fish.rarity) >= Rarities.rank(&"epique"):
		GameState.add_stat("epics")
	if perfect:
		GameState.add_stat("perfects")
	GameState.add_stat("best_combo", maxf(0.0, combo_count - GameState.stat("best_combo")))
	var entry: Dictionary = {}
	if muts.is_empty() and sells_alone(fish.rarity):
		# Vente automatique : le poisson ne prend pas de place. Les mutants sont toujours gardés.
		entry = {"id": fish.id, "value": value, "auto_sold": true}
		GameState.add_stat("sold")
		_earn(value)
	elif creel_full():
		GameState.add_stat("released")
		EventBus.fish_released.emit(fish)
	else:
		entry = {
			"uid": GameState.new_uid(), "id": fish.id, "cm": cm, "kg": kg,
			"value": value, "perfect": perfect, "fav": false, "mut": muts.duplicate(),
		}
		GameState.creel.append(entry)
		EventBus.fish_stored.emit(entry)
		EventBus.creel_changed.emit(GameState.creel.size(), creel_capacity())
	check_objectives()
	return entry


## Record, collection et pitié : communs aux prises du joueur et à celles des aides.
func _note_catch(fish: FishData, cm: float) -> void:
	if cm > float(GameState.records.get(fish.id, 0.0)):
		GameState.records[fish.id] = cm
	var before: int = CatchTable.collection_rank(fish.rarity, int(GameState.caught.get(fish.id, 0)))
	GameState.caught[fish.id] = int(GameState.caught.get(fish.id, 0)) + 1
	var after: int = CatchTable.collection_rank(fish.rarity, int(GameState.caught[fish.id]))
	if after > before:
		EventBus.collection_rank_up.emit(fish, after)
	GameState.pity = CatchTable.next_pity(GameState.pity, fish.rarity, GameState.prestige_count)


# --- Tirage des prises ------------------------------------------------------------

## Chance totale du joueur : améliorations (+ lancer parfait). Les aides en ont la moitié (AUTO_LUCK).
func luck(lucky_cast: bool) -> float:
	return effect(&"chance") + (LUCKY_CAST_BONUS if lucky_cast else 0.0)


func is_rank_unlocked(rarity: StringName) -> bool:
	return CatchTable.is_unlocked(rarity, GameState.prestige_count)


## Espèces d'une zone, de la plus courante à la plus rare.
func zone_species(zone: StringName) -> Array[FishData]:
	var out: Array[FishData] = []
	for f: FishData in species.values():
		if f.zone == zone:
			out.append(f)
	out.sort_custom(func(a: FishData, b: FishData) -> bool:
		if a.rarity != b.rarity:
			return Rarities.rank(a.rarity) < Rarities.rank(b.rarity)
		return a.display_name < b.display_name)
	return out


## Poids des rangs pour un tirage dans `zone` : un rang sans espèce dans la zone cède son poids au rang
## inférieur le plus proche qui en a une.
func zone_weights(zone: StringName, lucky_cast: bool, with_pity: bool) -> Dictionary:
	var w: Dictionary = CatchTable.weights(luck(lucky_cast), GameState.prestige_count)
	if with_pity:
		w = CatchTable.restrict(w, CatchTable.pity_floor(GameState.pity, GameState.prestige_count))
	return _to_present(zone, w)


func _to_present(zone: StringName, w: Dictionary) -> Dictionary:
	var present: Dictionary = {}
	for f: FishData in zone_species(zone):
		present[f.rarity] = true
	var out: Dictionary = {}
	for r: StringName in Rarities.ORDER:
		out[r] = 0.0
	for r: StringName in Rarities.ORDER:
		var target: int = Rarities.rank(r)
		while target > 0 and not present.has(Rarities.ORDER[target]):
			target -= 1
		out[Rarities.ORDER[target]] += w[r]
	return out


## Tire le prochain poisson d'un spot : rang (Chance, pitié), puis espèce de ce rang selon les affinités du spot.
func draw_fish(zone: StringName, affinity: Dictionary, lucky_cast: bool, rng: RandomNumberGenerator) -> FishData:
	var rarity: StringName = forced_rarity
	if rarity == &"":
		rarity = CatchTable.draw(zone_weights(zone, lucky_cast, true), rng.randf())
	var pool: Array[FishData] = []
	for f: FishData in zone_species(zone):
		if f.rarity == rarity:
			pool.append(f)
	if pool.is_empty():
		pool = zone_species(zone)
	var total: float = 0.0
	for f: FishData in pool:
		total += float(affinity.get(f.id, 1.0))
	var u: float = rng.randf() * total
	for f: FishData in pool:
		u -= float(affinity.get(f.id, 1.0))
		if u < 0.0:
			return f
	return pool[pool.size() - 1]


## Probabilité réelle d'une espèce à un tirage (sans pitié), pour l'Aquapédia.
func species_chance(fish: FishData, affinity: Dictionary = {}, lucky_cast: bool = false) -> float:
	if not is_rank_unlocked(fish.rarity):
		return 0.0
	var w: Dictionary = zone_weights(fish.zone, lucky_cast, false)
	var total: float = 0.0
	for f: FishData in zone_species(fish.zone):
		if f.rarity == fish.rarity:
			total += float(affinity.get(f.id, 1.0))
	return float(w[fish.rarity]) * float(affinity.get(fish.id, 1.0)) / maxf(total, 1e-9)


func roll_mutations(rng: RandomNumberGenerator) -> Array[StringName]:
	if forced_mutation != &"":
		return [forced_mutation]
	return Mutations.roll(rng, 2 if GameState.prestige_count >= 2 else 1)


# --- Aquapédia -------------------------------------------------------------------

func collection_rank(fish: FishData) -> int:
	return CatchTable.collection_rank(fish.rarity, int(GameState.caught.get(fish.id, 0)))


## Toutes les espèces accessibles de la page (zone) sont découvertes.
func page_complete(zone: StringName) -> bool:
	var any: bool = false
	for f: FishData in zone_species(zone):
		if not is_rank_unlocked(f.rarity):
			continue
		any = true
		if int(GameState.caught.get(f.id, 0)) <= 0:
			return false
	return any


func collection_points() -> int:
	var pts: int = 0
	for f: FishData in species.values():
		pts += collection_rank(f)
	return pts


## Multiplicateur de valeur apporté par l'Aquapédia.
func collection_bonus() -> float:
	var b: float = 1.0 + RANK_VALUE_BONUS * collection_points()
	for zone: StringName in ZONE_NAMES:
		if page_complete(zone):
			b += PAGE_VALUE_BONUS
	return b


func set_favorite(uid: int, fav: bool) -> void:
	for f: Dictionary in GameState.creel:
		if int(f["uid"]) == uid:
			f["fav"] = fav
			return


## Valeur totale des prises vendables (hors favoris) parmi `entries`.
static func total_value(entries: Array) -> BigNumber:
	var sum := BigNumber.new()
	for f: Dictionary in entries:
		if not f["fav"]:
			sum = sum.plus(f["value"])
	return sum


## Prises de la bourriche qui passent le filtre (favoris compris).
func creel_where(filter: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f: Dictionary in GameState.creel:
		if filter.call(f):
			out.append(f)
	return out


## Vend les prises données, sauf les favoris. Renvoie la somme encaissée.
func sell(entries: Array) -> BigNumber:
	var uids: Dictionary = {}
	var amount := BigNumber.new()
	for f: Dictionary in entries:
		if f["fav"]:
			continue
		uids[int(f["uid"])] = true
		amount = amount.plus(f["value"])
	if uids.is_empty():
		return amount
	var kept: Array[Dictionary] = []
	for f: Dictionary in GameState.creel:
		if not uids.has(int(f["uid"])):
			kept.append(f)
	GameState.creel = kept
	GameState.add_stat("sold", uids.size())
	_earn(amount)
	EventBus.fish_sold.emit(amount, uids.size())
	EventBus.creel_changed.emit(GameState.creel.size(), creel_capacity())
	check_objectives()
	return amount


# --- Aides automatiques et vivier --------------------------------------------------

func tank_capacity() -> int:
	return BASE_TANK + int(round(effect(&"vivier")))


## Une absence peut faire déborder le vivier : les aides attendent alors la prochaine vente.
func tank_full() -> bool:
	return GameState.tank_count() >= tank_capacity()


func can_sell_anywhere() -> bool:
	return level(&"vente_rapide") > 0


func can_auto_sell() -> bool:
	return level(&"vente_auto") > 0


## Vrai si les prises de ce rang se vendent toutes seules.
func sells_alone(rarity: StringName) -> bool:
	return can_auto_sell() and bool(GameState.auto_sell.get(rarity, false))


func set_auto_sell(rarity: StringName, on: bool) -> void:
	GameState.auto_sell[rarity] = on
	EventBus.tank_changed.emit()


## Prises par seconde d'une aide à son niveau actuel (0 si elle n'est pas achetée).
func helper_rate(id: StringName) -> float:
	var u: UpgradeData = _by_id.get(id)
	if u == null or u.interval <= 0.0:
		return 0.0
	return u.effect_at(level(id)) / u.interval


func has_helpers() -> bool:
	for u: UpgradeData in fleet:
		if u.interval > 0.0 and level(u.id) > 0:
			return true
	return false


## Les aides s'arrêtent quand le vivier est plein, sauf si une partie des prises se vend toute seule.
func helpers_blocked() -> bool:
	if not tank_full():
		return false
	for r: StringName in GameState.auto_sell:
		if sells_alone(r):
			return false
	return true


func is_helper_working(id: StringName) -> bool:
	if level(id) <= 0 or helpers_blocked():
		return false
	return id != &"moulinet_auto" or not player_fishing


## Valeur attrapée par seconde, en moyenne, par les aides au travail.
func auto_income() -> float:
	var rate: float = 0.0
	for u: UpgradeData in fleet:
		if u.interval > 0.0 and is_helper_working(u.id):
			rate += helper_rate(u.id)
	return rate * _auto_average


## Vend tout le vivier. Renvoie la somme encaissée.
func sell_tank() -> BigNumber:
	var n: int = GameState.tank_count()
	var amount: BigNumber = GameState.tank_value()
	if n <= 0:
		return amount
	GameState.tank.clear()
	GameState.add_stat("tank_sold", n)
	_earn(amount)
	EventBus.fish_sold.emit(amount, n)
	EventBus.tank_changed.emit()
	check_objectives()
	return amount


func _reset_automation() -> void:
	_auto_due.clear()
	_auto_gold = BigNumber.new()
	_flush_left = 0.0
	player_fishing = false
	_refresh_auto_tables()


func _run_automation(delta: float) -> void:
	if not has_helpers():
		return
	if _auto_pools.is_empty():
		_refresh_auto_tables()
	var budget: int = AUTO_MAX_DRAWS
	for u: UpgradeData in fleet:
		if u.interval <= 0.0 or not is_helper_working(u.id):
			continue
		var due: float = float(_auto_due.get(u.id, 0.0)) + helper_rate(u.id) * delta
		var n: int = mini(floori(due), budget)
		budget -= n
		_auto_due[u.id] = minf(due - n, float(AUTO_MAX_DRAWS))
		for i in n:
			_auto_catch(u.id)
	_flush_left -= delta
	if _flush_left <= 0.0:
		_flush_left = AUTO_FLUSH
		_flush_automation()


## Une prise d'une aide : compte pour la collection et la pitié, pas pour le combo ni les objectifs de pêche.
func _auto_catch(helper: StringName) -> void:
	var floor_rank: StringName = CatchTable.pity_floor(GameState.pity, GameState.prestige_count)
	var rarity: StringName = Rarities.ORDER[CatchTable.draw_index(_auto_cumul[floor_rank], _auto_rng.randf())]
	var pool: Array = _auto_pools.get(rarity, [])
	if pool.is_empty():
		return
	var fish: FishData = pool[_auto_rng.randi() % pool.size()]
	var muts: Array[StringName] = Mutations.roll(_auto_rng, 2 if GameState.prestige_count >= 2 else 1)
	var cm: float = lerpf(fish.size_min_cm, fish.size_max_cm, pow(_auto_rng.randf(), SIZE_BIAS))
	if &"geant" in muts:
		cm *= Mutations.GIANT_SIZE
	var value: BigNumber = _value_with(fish, cm, muts, _auto_bonus)
	_note_catch(fish, cm)
	GameState.add_stat("auto_catches")
	if sells_alone(rarity):
		_auto_gold = _auto_gold.plus(value)
	elif not tank_full():
		GameState.tank_add(rarity, 1, value)
	EventBus.helper_caught.emit(helper, fish)


## Verse les ventes automatiques et prévient l'interface, deux fois par seconde au plus.
func _flush_automation() -> void:
	_refresh_auto_tables()
	if not _auto_gold.is_zero():
		var amount: BigNumber = _auto_gold
		_auto_gold = BigNumber.new()
		quiet_gain = true
		_earn(amount)
		quiet_gain = false
	EventBus.tank_changed.emit()
	EventBus.pity_changed.emit()
	check_objectives()


func _refresh_auto_tables() -> void:
	var zone: StringName = &"etang"
	_auto_pools.clear()
	for f: FishData in zone_species(zone):
		if not _auto_pools.has(f.rarity):
			_auto_pools[f.rarity] = []
		(_auto_pools[f.rarity] as Array).append(f)
	var w: Dictionary = CatchTable.weights(luck(false) * AUTO_LUCK, GameState.prestige_count)
	_auto_cumul.clear()
	_auto_cumul[&""] = CatchTable.cumulative(_to_present(zone, w))
	for r: StringName in CatchTable.PITY_ORDER:
		if is_rank_unlocked(r):
			_auto_cumul[r] = CatchTable.cumulative(_to_present(zone, CatchTable.restrict(w, r)))
	_auto_bonus = (1.0 + rod_value_bonus()) * collection_bonus()
	# Valeur moyenne : taille moyenne (espérance de aléa^SIZE_BIAS = 1 / (1 + SIZE_BIAS)) et mutations permanentes.
	var extra: float = 1.0
	for id: StringName in Mutations.ORDER:
		if Mutations.condition(id) == "":
			extra += Mutations.chance(id) * (Mutations.multiplier_of(id) - 1.0)
	var common: float = _auto_bonus * extra * (0.8 + 0.7 / (1.0 + SIZE_BIAS))
	var shares: Dictionary = _to_present(zone, w)
	_auto_average = 0.0
	_auto_rank_value.clear()
	for r: StringName in _auto_pools:
		var sum: float = 0.0
		for f: FishData in _auto_pools[r]:
			sum += base_worth(f)
		_auto_rank_value[r] = common * sum / float((_auto_pools[r] as Array).size())
		_auto_average += float(shares[r]) * float(_auto_rank_value[r])


# --- Absence ---------------------------------------------------------------------

## Prises faites par les aides pendant l'absence du joueur : 50 % de leur rythme, 8 h au plus, rien si l'horloge a reculé.
## Elles vont dans le vivier, quitte à le faire déborder. La pitié ne bouge pas. Renvoie le bilan (vide s'il n'y a rien) :
## { elapsed: s, counted: s, count, value: BigNumber, ranks: { rang : nombre }, found: [noms des espèces découvertes] }.
func collect_offline(now: int) -> Dictionary:
	if GameState.clock_rewound or GameState.saved_at <= 0:
		return {}
	var elapsed: int = now - GameState.saved_at
	var rate: float = 0.0
	for u: UpgradeData in fleet:
		rate += helper_rate(u.id)
	if elapsed < OFFLINE_MIN or rate <= 0.0:
		return {}
	_refresh_auto_tables()
	GameState.saved_at = now
	var counted: int = mini(elapsed, OFFLINE_MAX)
	var total: float = rate * counted * OFFLINE_SHARE
	var report: Dictionary = {"elapsed": elapsed, "counted": counted, "count": 0, "value": BigNumber.new(), "ranks": {}, "found": []}
	var cum: PackedFloat64Array = _auto_cumul[&""]
	var below: float = 0.0
	for i in cum.size():
		var n: int = _whole(total * (cum[i] - below))
		below = cum[i]
		var rarity: StringName = Rarities.ORDER[i]
		var pool: Array = _auto_pools.get(rarity, [])
		if n <= 0 or pool.is_empty():
			continue
		var value: BigNumber = BigNumber.of(float(_auto_rank_value[rarity]) * n)
		GameState.tank_add(rarity, n, value)
		report["count"] = int(report["count"]) + n
		report["value"] = (report["value"] as BigNumber).plus(value)
		report["ranks"][rarity] = n
		# Réparties également entre les espèces du rang ; le reste tombe au hasard.
		var first: int = _auto_rng.randi() % pool.size()
		for k in pool.size():
			var fish: FishData = pool[(first + k) % pool.size()]
			var share: int = floori(float(n) / pool.size()) + (1 if k < n % pool.size() else 0)
			if share <= 0:
				continue
			if int(GameState.caught.get(fish.id, 0)) <= 0:
				(report["found"] as Array).append(fish.display_name)
			GameState.caught[fish.id] = int(GameState.caught.get(fish.id, 0)) + share
			GameState.records[fish.id] = maxf(float(GameState.records.get(fish.id, 0.0)), (fish.size_min_cm + fish.size_max_cm) * 0.5)
	GameState.add_stat("auto_catches", int(report["count"]))
	_refresh_auto_tables()
	EventBus.tank_changed.emit()
	return report if int(report["count"]) > 0 else {}


## Entier dont la moyenne vaut `v` : 2,3 donne 2 sept fois sur dix et 3 trois fois sur dix.
func _whole(v: float) -> int:
	return floori(v) + (1 if _auto_rng.randf() < v - floorf(v) else 0)


# --- Or ------------------------------------------------------------------------

func _earn(amount: BigNumber) -> void:
	GameState.gold = GameState.gold.plus(amount)
	GameState.gold_earned = GameState.gold_earned.plus(amount)
	EventBus.gold_changed.emit(GameState.gold)


## Débogage : ajoute de l'or.
func debug_add_gold(amount: float) -> void:
	_earn(BigNumber.of(amount))
	check_objectives()


# --- Améliorations ---------------------------------------------------------------

func upgrade(id: StringName) -> UpgradeData:
	return _by_id.get(id)


func level(id: StringName) -> int:
	return int(GameState.upgrades.get(id, 0))


func effect(id: StringName) -> float:
	var u: UpgradeData = _by_id.get(id)
	return 0.0 if u == null else u.effect_at(level(id))


## Nombre de niveaux achetés par « x1 », « x10 », « x100 » (count > 0) ou « max » (count ≤ 0).
func purchase_count(id: StringName, count: int) -> int:
	var u: UpgradeData = _by_id[id]
	if count <= 0:
		return maxi(u.max_affordable(level(id), GameState.gold), 1)
	return mini(count, maxi(u.remaining(level(id)), 1))


func purchase_cost(id: StringName, count: int) -> BigNumber:
	var u: UpgradeData = _by_id[id]
	return u.cost_of(level(id), purchase_count(id, count))


func can_buy(id: StringName, count: int) -> bool:
	var u: UpgradeData = _by_id[id]
	if u.is_maxed(level(id)):
		return false
	return GameState.gold.ge(purchase_cost(id, count))


## Achète des niveaux ; renvoie le nombre de niveaux obtenus (0 si pas assez d'or).
func buy(id: StringName, count: int) -> int:
	if not can_buy(id, count):
		return 0
	var u: UpgradeData = _by_id[id]
	var n: int = purchase_count(id, count)
	var cost: BigNumber = purchase_cost(id, count)
	var before: int = level(id)
	GameState.gold = GameState.gold.minus(cost)
	GameState.upgrades[id] = before + n
	GameState.add_stat("upgrades_bought", n)
	var milestone: bool = false
	for m: int in UpgradeData.MILESTONES:
		if u.has_milestones and m > before and m <= before + n:
			milestone = true
	EventBus.gold_changed.emit(GameState.gold)
	EventBus.upgrade_bought.emit(id, before + n, milestone)
	if u in fleet:
		_refresh_auto_tables()
		EventBus.tank_changed.emit()
	if id == &"bourriche":
		EventBus.creel_changed.emit(GameState.creel.size(), creel_capacity())
	check_objectives()
	return n


# Effets utilisés par la pêche.

func rod_value_bonus() -> float:
	return effect(&"canne")


## Multiplicateur de l'attente (l'attente réelle ne descend jamais sous MIN_WAIT).
func wait_factor() -> float:
	return maxf(1.0 - effect(&"appat"), 0.1)


func line_bonus() -> float:
	return effect(&"ligne")


func reel_bonus() -> float:
	return effect(&"moulinet")


func hook_bonus() -> float:
	return effect(&"hamecon")


# --- Objectifs ---------------------------------------------------------------

func current_objectives() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tier: String in Objectives.TIERS:
		var o: Dictionary = Objectives.current(tier, int(GameState.objective_index.get(tier, 0)))
		o["tier"] = tier
		out.append(o)
	return out


## Valide les objectifs atteints (plusieurs d'affilée si besoin) et verse leurs récompenses.
func check_objectives() -> void:
	if not playing:
		return
	var changed: bool = false
	for tier: String in Objectives.TIERS:
		for guard in 50:
			var index: int = int(GameState.objective_index.get(tier, 0))
			var o: Dictionary = Objectives.current(tier, index)
			if Objectives.measure(o["kind"]) < float(o["target"]):
				break
			GameState.objective_index[tier] = index + 1
			var reward := BigNumber.of(o["reward"])
			if not reward.is_zero():
				_earn(reward)
			EventBus.objective_completed.emit(o["text"], reward)
			changed = true
	EventBus.objectives_changed.emit()
	if changed:
		check_objectives()


# --- Outils ------------------------------------------------------------------------

static func _list_resources(dir: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in ResourceLoader.list_directory(dir):
		var path: String = dir.path_join(name)
		if name.ends_with("/"):
			out.append_array(_list_resources(path.trim_suffix("/")))
		elif name.ends_with(".tres") or name.ends_with(".res"):
			out.append(path)
	return out
