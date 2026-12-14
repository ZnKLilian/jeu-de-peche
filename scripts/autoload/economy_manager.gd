extends Node
## Règles de l'économie : valeur des prises, bourriche, ventes, améliorations et objectifs.
## Les données vivent dans GameState ; les changements sont annoncés par EventBus.
##
## Valeur d'une prise (étape actuelle) :
##   espèce × zone × rareté × mutation × taille (0,8 à 1,5) × (1 + canne) × Aquapédia × (1,25 si Parfait) × combo

const UPGRADE_DIR: String = "res://resources/upgrades"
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
## Zones et leur nom de page dans l'Aquapédia.
const ZONE_NAMES := {&"etang": "Étang"}

## Améliorations, triées pour l'affichage.
var upgrades: Array[UpgradeData] = []
## Espèces connues : identifiant → FishData.
var species: Dictionary = {}
## Vrai pendant une partie (le temps de jeu et les objectifs avancent).
var playing: bool = false
## Débogage : rang ou mutation imposés au prochain tirage (&"" = tirage normal).
var forced_rarity: StringName = &""
var forced_mutation: StringName = &""

var _by_id: Dictionary = {}


func _ready() -> void:
	for path: String in _list_resources(UPGRADE_DIR):
		var u := load(path) as UpgradeData
		if u != null:
			upgrades.append(u)
			_by_id[u.id] = u
	upgrades.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.sort_order < b.sort_order)
	for path: String in _list_resources(FISH_DIR):
		var f := load(path) as FishData
		if f != null:
			species[f.id] = f


func _process(delta: float) -> void:
	if playing:
		GameState.add_stat("play_time", delta)


# --- Valeur des prises -----------------------------------------------------------

## Facteur de taille : 0,8 pour la plus petite longueur de l'espèce, 1,5 pour la plus grande.
static func size_factor(fish: FishData, cm: float) -> float:
	var span: float = maxf(fish.size_max_cm - fish.size_min_cm, 0.001)
	return 0.8 + 0.7 * clampf((cm - fish.size_min_cm) / span, 0.0, 1.0)


func catch_value(fish: FishData, cm: float, perfect: bool, combo_multiplier: float, muts: Array = []) -> BigNumber:
	var v: float = fish.base_value * float(ZONE_VALUE.get(fish.zone, 1.0)) * Rarities.value_multiplier(fish.rarity)
	v *= Mutations.multiplier(muts)
	v *= size_factor(fish, cm) * (1.0 + rod_value_bonus()) * collection_bonus()
	if perfect:
		v *= PERFECT_BONUS
	v *= combo_multiplier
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
	if cm > float(GameState.records.get(fish.id, 0.0)):
		GameState.records[fish.id] = cm
	var before: int = CatchTable.collection_rank(fish.rarity, int(GameState.caught.get(fish.id, 0)))
	GameState.caught[fish.id] = int(GameState.caught.get(fish.id, 0)) + 1
	var after: int = CatchTable.collection_rank(fish.rarity, int(GameState.caught[fish.id]))
	if after > before:
		EventBus.collection_rank_up.emit(fish, after)
	GameState.pity = CatchTable.next_pity(GameState.pity, fish.rarity, GameState.prestige_count)
	EventBus.pity_changed.emit()
	if not muts.is_empty():
		GameState.add_stat("mutations")
	if Rarities.rank(fish.rarity) >= Rarities.rank(&"epique"):
		GameState.add_stat("epics")
	if perfect:
		GameState.add_stat("perfects")
	GameState.add_stat("best_combo", maxf(0.0, combo_count - GameState.stat("best_combo")))
	var entry: Dictionary = {}
	if creel_full():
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


# --- Tirage des prises ------------------------------------------------------------

## Chance totale : améliorations (+ lancer parfait). Divisée par 2 pour les prises automatiques (plus tard).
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
