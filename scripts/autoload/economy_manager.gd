extends Node
## Règles de l'économie : valeur des prises, bourriche, ventes, améliorations et objectifs.
## Les données vivent dans GameState ; les changements sont annoncés par EventBus.
##
## Valeur d'une prise (étape actuelle) :
##   espèce × zone × rareté × taille (0,8 à 1,5) × (1 + canne) × (1,25 si Parfait) × combo

const UPGRADE_DIR: String = "res://resources/upgrades"
const FISH_DIR: String = "res://resources/fish"
const ZONE_VALUE := {&"etang": 1.0}
const PERFECT_BONUS: float = 1.25
const BASE_CREEL: int = 10
## Plancher de l'attente, quelles que soient les améliorations (s).
const MIN_WAIT: float = 0.5

## Améliorations, triées pour l'affichage.
var upgrades: Array[UpgradeData] = []
## Espèces connues : identifiant → FishData.
var species: Dictionary = {}
## Vrai pendant une partie (le temps de jeu et les objectifs avancent).
var playing: bool = false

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


func catch_value(fish: FishData, cm: float, perfect: bool, combo_multiplier: float) -> BigNumber:
	var v: float = fish.base_value * float(ZONE_VALUE.get(fish.zone, 1.0)) * Rarities.value_multiplier(fish.rarity)
	v *= size_factor(fish, cm) * (1.0 + rod_value_bonus())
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
func register_catch(fish: FishData, cm: float, kg: float, perfect: bool, combo_count: int, combo_multiplier: float) -> Dictionary:
	GameState.add_stat("catches")
	GameState.caught[fish.id] = int(GameState.caught.get(fish.id, 0)) + 1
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
			"value": catch_value(fish, cm, perfect, combo_multiplier), "perfect": perfect, "fav": false,
		}
		GameState.creel.append(entry)
		EventBus.fish_stored.emit(entry)
		EventBus.creel_changed.emit(GameState.creel.size(), creel_capacity())
	check_objectives()
	return entry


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
	var n: int = purchase_count(id, count)
	var cost: BigNumber = purchase_cost(id, count)
	var before: int = level(id)
	GameState.gold = GameState.gold.minus(cost)
	GameState.upgrades[id] = before + n
	GameState.add_stat("upgrades_bought", n)
	var milestone: bool = false
	for m: int in UpgradeData.MILESTONES:
		if m > before and m <= before + n:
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
