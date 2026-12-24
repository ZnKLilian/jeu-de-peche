extends Node
## Règles de l'économie : valeur des prises, tirage et améliorations.
## Chaque prise rapporte directement son or (plus de bourriche ni de vente).
## Les données vivent dans GameState ; les changements sont annoncés par EventBus.
## Les talents de l'arbre (MetaManager.talent) s'ajoutent aux améliorations de la run.
##
## Valeur d'une prise :
##   espèce × zone × rareté × mutation × taille (0,8 à 1,5) × (1 + canne) × objets × (1 + talents)
##   × (1 + Coup parfait, après un lancer parfait) × combo

const UPGRADE_DIR: String = "res://resources/upgrades"
const ITEM_DIR: String = "res://resources/items"
const FISH_DIR: String = "res://resources/fish"
const DESCENT_DIR: String = "res://resources/descent"
## Valeur de base des prises selon la zone : la Rivière (manches 2-A et 2-B) suit la hausse des quotas.
const ZONE_VALUE := {&"etang": 1.0, &"riviere": 1.8}
## Zone du lancer parfait : de 90 à 100 % de la jauge (plus tôt avec le talent Poignet souple).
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
## Le dessous de chaque carte : zones traversées par la ligne et leurs poissons : carte → DescentMap.
var descents: Dictionary = {}
## Vrai pendant une partie (le temps de jeu avance).
var playing: bool = false
## Débogage : rang ou mutation imposés au prochain tirage (&"" = tirage normal).
var forced_rarity: StringName = &""
## Rareté de la dernière prise comptée (celle de l'espèce, ou mieux).
var last_rarity: StringName = &"commun"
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
	for path: String in _list_resources(DESCENT_DIR):
		var m := load(path) as DescentMap
		if m != null:
			descents[m.zone] = m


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


## `rarity` : rareté de la prise (celle de l'espèce si rien n'est dit).
func catch_value(fish: FishData, cm: float, perfect: bool, combo_multiplier: float, muts: Array = [],
		rarity: StringName = &"") -> BigNumber:
	var bonus: float = (1.0 + rod_value_bonus()) * (1.0 + MetaManager.talent(&"value")) * combo_multiplier \
		* item_value_multiplier(fish, muts, rarity)
	return _value_with(fish, cm, muts, bonus * (perfect_bonus() if perfect else 1.0), rarity)


## Multiplicateur des objets de la run sur une prise (Communs, mutants).
func item_value_multiplier(fish: FishData, muts: Array, rarity: StringName = &"") -> float:
	var m: float = 1.0
	if Rarities.rank(Rarities.best(fish.rarity, rarity)) <= Rarities.rank(&"peu_commun"):
		m *= maxf(RunState.effect(&"common_value"), 1.0)
	if not muts.is_empty():
		m *= maxf(RunState.effect(&"mutant_value"), 1.0) * (1.0 + MetaManager.talent(&"mutant_value"))  # Reflets rares
	return m


## Bonus de valeur d'une prise faite après un lancer parfait (talent Coup parfait).
func perfect_bonus() -> float:
	return 1.0 + MetaManager.talent(&"perfect")


## Palier de départ d'un lancer parfait (8 m, 16 m avec le Bouchon fétiche).
func perfect_depth() -> int:
	return maxi(DescentRules.PERFECT_LEVEL, int(RunState.effect(&"perfect_depth")))


## Part du quota de la manche que vaut le boss : il pèse lourd sans être obligatoire.
const BOSS_SHARE: float = 0.5


## Valeur du boss : la moitié du quota de la manche en cours, de 0,9 à 1,1 selon sa taille.
## Ni combo, ni mutation, ni Hameçon double : elle reste lisible (« la moitié du quota »).
func boss_value(fish: FishData, cm: float) -> BigNumber:
	var quota: float = RunState.quota.to_float() if RunState.active else 100.0
	var span: float = maxf(fish.size_max_cm - fish.size_min_cm, 0.001)
	var size: float = lerpf(0.9, 1.1, clampf((cm - fish.size_min_cm) / span, 0.0, 1.0))
	return BigNumber.of(maxf(1.0, roundf(quota * BOSS_SHARE * size)))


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


## Valeur d'une prise avant taille, mutation et bonus.
static func base_worth(fish: FishData, rarity: StringName = &"") -> float:
	return fish.base_value * float(ZONE_VALUE.get(fish.zone, 1.0)) * Rarities.value_multiplier(Rarities.best(fish.rarity, rarity))


static func _value_with(fish: FishData, cm: float, muts: Array, bonus: float, rarity: StringName = &"") -> BigNumber:
	var v: float = base_worth(fish, rarity) * Mutations.multiplier(muts) * size_factor(fish, cm) * bonus
	# Des pièces entières tant que les montants restent lisibles.
	if v < 1.0e9:
		v = maxf(1.0, roundf(v))
	return BigNumber.of(v)


# --- Prises ----------------------------------------------------------------------

## Compte une prise (statistiques, collection, mutations obtenues) et verse sa valeur `value`.
func register_catch(fish: FishData, cm: float, perfect: bool, combo_count: int, value: BigNumber,
		muts: Array[StringName] = [], rarity: StringName = &"") -> void:
	GameState.add_stat("catches")
	_note_catch(fish, cm)
	last_rarity = Rarities.best(fish.rarity, rarity)
	GameState.best_rarity[fish.id] = Rarities.best(GameState.best_rarity.get(fish.id, last_rarity), last_rarity)
	if not muts.is_empty():
		GameState.add_stat("mutations")
		for m: StringName in muts:
			var key: String = "%s:%s" % [fish.id, m]
			GameState.mut_caught[key] = int(GameState.mut_caught.get(key, 0)) + 1
	if Rarities.rank(last_rarity) >= Rarities.rank(&"epique"):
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

## Chance du matériel, des objets et des talents : elle multiplie celle des yeux du Guetteur à la remontée (0,4 = +40 %).
func luck() -> float:
	return effect(&"chance") + RunState.effect(&"luck") + MetaManager.talent(&"luck")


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


func descent(zone: StringName) -> DescentMap:
	return descents.get(zone, descents[&"etang"])


## Le poisson accroché au palier `level` : parmi les espèces de la zone traversée, celles dont la rareté de naissance est
## la plus haute sans dépasser le rang tiré à la remontée (à défaut, les plus communes), puis selon les affinités du spot.
func draw_fish(zone: StringName, level: int, rank: int, affinity: Dictionary, rng: RandomNumberGenerator) -> FishData:
	var here: Array[FishData] = []
	if forced_rarity != &"":
		rank = Rarities.rank(forced_rarity)
		here = zone_species(zone)
	else:
		for id: StringName in descent(zone).layer_at(level).species:
			here.append(species[id])
	var best: int = -1
	for f: FishData in here:
		var r: int = Rarities.rank(f.rarity)
		if best < 0 or (r <= rank and r > best) or (best > rank and r < best):
			best = r
	var pool: Array[FishData] = here.filter(func(f: FishData) -> bool: return Rarities.rank(f.rarity) == best)
	var total: float = 0.0
	for f: FishData in pool:
		total += float(affinity.get(f.id, 1.0))
	var u: float = rng.randf() * total
	for f: FishData in pool:
		u -= float(affinity.get(f.id, 1.0))
		if u < 0.0:
			return f
	return pool[-1]


## Rareté d'une prise : le rang tiré à la remontée, jamais sous celui de l'espèce.
func catch_rarity(fish: FishData, rank: int) -> StringName:
	if forced_rarity != &"":
		rank = Rarities.rank(forced_rarity)
	return Rarities.ORDER[maxi(rank, Rarities.rank(fish.rarity))]


## Débogage : une prise au hasard, comme si l'on était descendu quelque part entre la surface et 72 m.
func debug_fish(zone: StringName, rng: RandomNumberGenerator) -> FishData:
	var level: int = rng.randi_range(1, 18)
	var found: float = 1.0 + luck()
	var map: DescentMap = descent(zone)
	found *= EyeRules.luck(EyeRules.roll(level, EyeRules.Trail.new(map), map, descent_mods(), rng))
	return draw_fish(zone, level, DescentRules.rank(found, rng), {}, rng)


## `found` : chance de la remontée. Au plus une mutation.
func roll_mutations(found: float, rng: RandomNumberGenerator) -> Array[StringName]:
	if forced_mutation != &"":
		return [forced_mutation]
	return Mutations.roll(rng, DescentRules.mutation_chance(found) * (1.0 + MetaManager.talent(&"mutation_chance")))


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


## Ce que le matériel (améliorations) et les talents changent aux chances de la descente.
func descent_mods() -> DescentRules.Mods:
	var m := DescentRules.Mods.new()
	m.line = effect(&"ligne") + MetaManager.talent(&"line")
	m.plunge = effect(&"hamecon") + MetaManager.talent(&"plunge")
	m.steady = minf(effect(&"moulinet") + MetaManager.talent(&"steady"), 1.0)
	m.clean = minf(effect(&"appat") + MetaManager.talent(&"clean"), 1.0)
	m.tame = RunState.effect(&"eye_tame") > 0.0
	m.twin = RunState.effect(&"eye_twin")
	m.needle = int(RunState.effect(&"eye_blood"))
	m.hair = RunState.effect(&"deep_line") > 0.0
	return m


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
