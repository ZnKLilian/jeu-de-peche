extends Node
## Règles de l'économie : valeur des prises, tirage et améliorations.
## Chaque prise rapporte directement son or (plus de bourriche ni de vente).
## Les données vivent dans GameState ; les changements sont annoncés par EventBus.
## Les talents de l'arbre (MetaManager.talent) s'ajoutent aux améliorations de la run.
##
## Valeur d'une prise :
##   espèce × zone × rareté × mutation × taille (0,8 à 1,5) × (1 + canne) × objets × (1 + talents)
##   × (1,25 si Parfait) × combo

const UPGRADE_DIR: String = "res://resources/upgrades"
const ITEM_DIR: String = "res://resources/items"
const FISH_DIR: String = "res://resources/fish"
## Valeur de base des prises selon la zone : la Rivière (manches 2-A et 2-B) suit la hausse des quotas.
const ZONE_VALUE := {&"etang": 1.0, &"riviere": 1.8}
const PERFECT_BONUS: float = 1.25
## Plancher de l'attente, quelles que soient les améliorations (s).
const MIN_WAIT: float = 0.5
## Bonus du lancer parfait (de 90 à 100 % de la jauge, plus tôt avec le talent Poignet souple) sur la Chance.
const LUCKY_CAST_BONUS: float = 0.10
const PERFECT_CAST: float = 0.9
## Les remises du marchand (talent Marchandage) ne descendent jamais sous la moitié du prix.
const MIN_PRICE_FACTOR: float = 0.5
## Les petites tailles sont plus courantes : taille = min + (max − min) × aléa^SIZE_BIAS.
const SIZE_BIAS: float = 1.7
## Zones et leur nom de page dans l'Aquapédia.
const ZONE_NAMES := {&"etang": "Étang", &"riviere": "Rivière"}
## Zones dans l'ordre de la run.
const ZONES: Array[StringName] = [&"etang", &"riviere"]

## Améliorations du matériel, triées pour l'affichage.
var upgrades: Array[UpgradeData] = []
## Objets à effet du marchand, dans l'ordre d'affichage.
var items: Array[ItemData] = []
var _items_by_id: Dictionary = {}
## Espèces connues : identifiant → FishData.
var species: Dictionary = {}
## Boss de chaque zone (FishData avec `boss`), hors du tirage : zone → FishData.
var bosses: Dictionary = {}
## Vrai pendant une partie (le temps de jeu avance).
var playing: bool = false
## Débogage : rang ou mutation imposés au prochain tirage (&"" = tirage normal).
var forced_rarity: StringName = &""
var forced_mutation: StringName = &""

var _by_id: Dictionary = {}


func _ready() -> void:
	_load_upgrades(UPGRADE_DIR, upgrades)
	for path: String in _list_resources(ITEM_DIR):
		var it := load(path) as ItemData
		if it != null:
			items.append(it)
			_items_by_id[it.id] = it
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool: return a.sort_order < b.sort_order)
	for path: String in _list_resources(FISH_DIR):
		var f := load(path) as FishData
		if f != null and f.boss:
			bosses[f.zone] = f
		elif f != null:
			species[f.id] = f


func _process(delta: float) -> void:
	if playing:
		GameState.add_stat("play_time", delta)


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
	var bonus: float = (1.0 + rod_value_bonus()) * (1.0 + MetaManager.talent(&"value")) * combo_multiplier \
		* item_value_multiplier(fish, muts)
	return _value_with(fish, cm, muts, bonus * (perfect_bonus() if perfect else 1.0))


## Multiplicateur des objets de la run sur une prise (Communs, mutants).
func item_value_multiplier(fish: FishData, muts: Array) -> float:
	var m: float = 1.0
	if Rarities.rank(fish.rarity) <= Rarities.rank(&"peu_commun"):
		m *= maxf(RunState.effect(&"common_value"), 1.0)
	if not muts.is_empty():
		m *= maxf(RunState.effect(&"mutant_value"), 1.0) * (1.0 + MetaManager.talent(&"mutant_value"))  # Reflets rares
	return m


## Bonus d'un ferrage Parfait : ×1,25, ou plus avec le Bouchon fétiche.
func perfect_bonus() -> float:
	return maxf(PERFECT_BONUS, RunState.effect(&"perfect_bonus")) + MetaManager.talent(&"perfect")  # Coup parfait


## Part du quota de la manche que vaut le boss : il pèse lourd sans être obligatoire.
const BOSS_SHARE: float = 0.5


## Valeur du boss : la moitié du quota de la manche en cours, de 0,9 à 1,1 selon sa taille, +10 % au ferrage Parfait.
## Ni combo, ni mutation, ni Hameçon double : elle reste lisible (« la moitié du quota »).
func boss_value(fish: FishData, cm: float, perfect: bool) -> BigNumber:
	var quota: float = RunState.quota.to_float() if RunState.active else 100.0
	var span: float = maxf(fish.size_max_cm - fish.size_min_cm, 0.001)
	var size: float = lerpf(0.9, 1.1, clampf((cm - fish.size_min_cm) / span, 0.0, 1.0))
	return BigNumber.of(maxf(1.0, roundf(quota * BOSS_SHARE * size * (1.1 if perfect else 1.0))))


## Boss d'une zone (null s'il n'y en a pas).
func boss_of(zone: StringName) -> FishData:
	return bosses.get(zone)


## Espèce ou boss d'après son identifiant.
func fish_by_id(id: StringName) -> FishData:
	if species.has(id):
		return species[id]
	for f: FishData in bosses.values():
		if f.id == id:
			return f
	return null


func item(id: StringName) -> ItemData:
	return _items_by_id.get(id)


## Valeur d'une espèce avant taille, mutation et bonus.
static func base_worth(fish: FishData) -> float:
	return fish.base_value * float(ZONE_VALUE.get(fish.zone, 1.0)) * Rarities.value_multiplier(fish.rarity)


static func _value_with(fish: FishData, cm: float, muts: Array, bonus: float) -> BigNumber:
	var v: float = base_worth(fish) * Mutations.multiplier(muts) * size_factor(fish, cm) * bonus
	# Des pièces entières tant que les montants restent lisibles.
	if v < 1.0e9:
		v = maxf(1.0, roundf(v))
	return BigNumber.of(v)


# --- Prises ----------------------------------------------------------------------

## Compte une prise (statistiques, collection, mutations obtenues) et verse sa valeur `value`.
func register_catch(fish: FishData, cm: float, perfect: bool, combo_count: int, value: BigNumber,
		muts: Array[StringName] = []) -> void:
	GameState.add_stat("catches")
	_note_catch(fish, cm)
	if not muts.is_empty():
		GameState.add_stat("mutations")
		for m: StringName in muts:
			var key: String = "%s:%s" % [fish.id, m]
			GameState.mut_caught[key] = int(GameState.mut_caught.get(key, 0)) + 1
	if Rarities.rank(fish.rarity) >= Rarities.rank(&"epique"):
		GameState.add_stat("epics")
	if perfect:
		GameState.add_stat("perfects")
	GameState.add_stat("best_combo", maxf(0.0, combo_count - GameState.stat("best_combo")))
	_earn(value)
	EventBus.fish_caught.emit(fish, value, perfect)


## Record et collection.
func _note_catch(fish: FishData, cm: float) -> void:
	if cm > float(GameState.records.get(fish.id, 0.0)):
		GameState.records[fish.id] = cm
	var before: int = CatchTable.collection_rank(fish.rarity, int(GameState.caught.get(fish.id, 0)))
	GameState.caught[fish.id] = int(GameState.caught.get(fish.id, 0)) + 1
	var after: int = CatchTable.collection_rank(fish.rarity, int(GameState.caught[fish.id]))
	if after > before:
		EventBus.collection_rank_up.emit(fish, after)


# --- Tirage des prises ------------------------------------------------------------

## Chance totale du joueur : améliorations, objets, talents (+ lancer parfait).
func luck(lucky_cast: bool) -> float:
	return effect(&"chance") + RunState.effect(&"luck") + MetaManager.talent(&"luck") + (LUCKY_CAST_BONUS if lucky_cast else 0.0)


## Début de la zone du lancer parfait sur la jauge (0,9 ; plus tôt avec le talent Poignet souple).
func perfect_cast_threshold() -> float:
	return clampf(PERFECT_CAST - MetaManager.talent(&"perfect_cast"), 0.5, PERFECT_CAST)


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
func zone_weights(zone: StringName, lucky_cast: bool) -> Dictionary:
	return _to_present(zone, CatchTable.weights(luck(lucky_cast)))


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


## Tire le prochain poisson d'un spot : rang (Chance), puis espèce de ce rang selon les affinités du spot.
func draw_fish(zone: StringName, affinity: Dictionary, lucky_cast: bool, rng: RandomNumberGenerator) -> FishData:
	var rarity: StringName = forced_rarity
	if rarity == &"":
		rarity = CatchTable.draw(zone_weights(zone, lucky_cast), rng.randf())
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


## Probabilité réelle d'une espèce à un tirage, pour l'Aquapédia.
func species_chance(fish: FishData, affinity: Dictionary = {}, lucky_cast: bool = false) -> float:
	var w: Dictionary = zone_weights(fish.zone, lucky_cast)
	var total: float = 0.0
	for f: FishData in zone_species(fish.zone):
		if f.rarity == fish.rarity:
			total += float(affinity.get(f.id, 1.0))
	return float(w[fish.rarity]) * float(affinity.get(fish.id, 1.0)) / maxf(total, 1e-9)


func roll_mutations(rng: RandomNumberGenerator) -> Array[StringName]:
	if forced_mutation != &"":
		return [forced_mutation]
	return Mutations.roll(rng, 1, [], 1.0 + MetaManager.talent(&"mutation_chance"))


# --- Aquapédia -------------------------------------------------------------------

func collection_rank(fish: FishData) -> int:
	return CatchTable.collection_rank(fish.rarity, int(GameState.caught.get(fish.id, 0)))


## Toutes les espèces accessibles de la page (zone) sont découvertes.
func page_complete(zone: StringName) -> bool:
	var any: bool = false
	for f: FishData in zone_species(zone):
		any = true
		if int(GameState.caught.get(f.id, 0)) <= 0:
			return false
	return any


func collection_points() -> int:
	var pts: int = 0
	for f: FishData in species.values():
		pts += collection_rank(f)
	return pts


# --- Or ------------------------------------------------------------------------

func _earn(amount: BigNumber) -> void:
	GameState.gold = GameState.gold.plus(amount)
	GameState.gold_earned = GameState.gold_earned.plus(amount)
	EventBus.gold_changed.emit(GameState.gold)


## Débogage : ajoute de l'or.
func debug_add_gold(amount: float) -> void:
	_earn(BigNumber.of(amount))


# --- Améliorations ---------------------------------------------------------------

func upgrade(id: StringName) -> UpgradeData:
	return _by_id.get(id)


func level(id: StringName) -> int:
	return int(GameState.upgrades.get(id, 0))


func effect(id: StringName) -> float:
	var u: UpgradeData = _by_id.get(id)
	return 0.0 if u == null else u.effect_at(level(id))


## Prix du prochain niveau (remise du talent Marchandage comprise).
func purchase_cost(id: StringName) -> BigNumber:
	var u: UpgradeData = _by_id[id]
	return discounted(u.cost_of(level(id), 1))


## Multiplicateur des prix du marchand (1 sans talent Marchandage).
func price_factor() -> float:
	return maxf(1.0 - MetaManager.talent(&"discount"), MIN_PRICE_FACTOR)


## Prix après la remise, arrondi à la pièce (au moins 1) tant que les montants restent lisibles.
func discounted(price: BigNumber) -> BigNumber:
	var f: float = price_factor()
	if is_equal_approx(f, 1.0):
		return price
	var p: BigNumber = price.times(f)
	return BigNumber.of(maxf(1.0, roundf(p.to_float()))) if p.to_float() < 1.0e9 else p


func can_buy(id: StringName) -> bool:
	var u: UpgradeData = _by_id[id]
	if u.is_maxed(level(id)):
		return false
	return GameState.gold.ge(purchase_cost(id))


## Achète un niveau ; renvoie 1, ou 0 si pas assez d'or.
func buy(id: StringName) -> int:
	if not can_buy(id):
		return 0
	var u: UpgradeData = _by_id[id]
	var n: int = 1
	var cost: BigNumber = purchase_cost(id)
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
	return n


# Effets utilisés par la pêche.

func rod_value_bonus() -> float:
	return effect(&"canne")


## Multiplicateur de l'attente (l'attente réelle ne descend jamais sous MIN_WAIT).
func wait_factor() -> float:
	return maxf(1.0 - effect(&"appat") - MetaManager.talent(&"wait"), 0.1)  # talent Patience


func line_bonus() -> float:
	return effect(&"ligne") + MetaManager.talent(&"line")


func reel_bonus() -> float:
	return effect(&"moulinet") + MetaManager.talent(&"reel")


func hook_bonus() -> float:
	return effect(&"hamecon") + MetaManager.talent(&"hook")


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
