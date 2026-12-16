extends Node
## Règles de l'économie : valeur des prises, tirage, améliorations, talents du village et objectifs.
## Chaque prise rapporte directement son or (plus de bourriche ni de vente).
## Les données vivent dans GameState ; les changements sont annoncés par EventBus.
##
## Valeur d'une prise (étape actuelle) :
##   espèce × zone × rareté × mutation × taille (0,8 à 1,5) × (1 + canne) × Aquapédia × objets × talents
##   × (1,25 si Parfait) × combo

const UPGRADE_DIR: String = "res://resources/upgrades"
const ITEM_DIR: String = "res://resources/items"
const TALENT_DIR: String = "res://resources/talents"
## Branches de l'arbre des talents, dans l'ordre d'affichage, et leur nom.
const TALENT_BRANCHES: Array[StringName] = [&"pecheur", &"fortune", &"marchand"]
const BRANCH_NAMES := {&"pecheur": "Pêcheur", &"fortune": "Fortune", &"marchand": "Marchand"}
const FISH_DIR: String = "res://resources/fish"
const ZONE_VALUE := {&"etang": 1.0}
const PERFECT_BONUS: float = 1.25
## Plancher de l'attente, quelles que soient les améliorations (s).
const MIN_WAIT: float = 0.5
## Bonus du lancer parfait (90 à 100 %) sur la Chance.
const LUCKY_CAST_BONUS: float = 0.10
## Aquapédia : +0,5 % de valeur par rang de collection (Bronze = 1 … Diamant = 4),
## +5 % par page dont toutes les espèces accessibles sont découvertes.
const RANK_VALUE_BONUS: float = 0.005
const PAGE_VALUE_BONUS: float = 0.05
## Les petites tailles sont plus courantes : taille = min + (max − min) × aléa^SIZE_BIAS.
const SIZE_BIAS: float = 1.7
## Zones et leur nom de page dans l'Aquapédia.
const ZONE_NAMES := {&"etang": "Étang"}

## Améliorations du matériel, triées pour l'affichage.
var upgrades: Array[UpgradeData] = []
## Objets à effet du marchand, dans l'ordre d'affichage.
var items: Array[ItemData] = []
var _items_by_id: Dictionary = {}
## Talents de l'arbre du village, par branche puis par rang.
var talents: Array[TalentData] = []
var _talents_by_id: Dictionary = {}
## Espèces connues : identifiant → FishData.
var species: Dictionary = {}
## Vrai pendant une partie (le temps de jeu et les objectifs avancent).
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
	for path: String in _list_resources(TALENT_DIR):
		var t := load(path) as TalentData
		if t != null:
			talents.append(t)
			_talents_by_id[t.id] = t
	talents.sort_custom(func(a: TalentData, b: TalentData) -> bool:
		if a.branch != b.branch:
			return TALENT_BRANCHES.find(a.branch) < TALENT_BRANCHES.find(b.branch)
		return a.tier < b.tier)
	for path: String in _list_resources(FISH_DIR):
		var f := load(path) as FishData
		if f != null:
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
	var bonus: float = (1.0 + rod_value_bonus()) * collection_bonus() * combo_multiplier * item_value_multiplier(fish, muts) \
		* (1.0 + talent(&"value"))
	return _value_with(fish, cm, muts, bonus * (perfect_bonus() if perfect else 1.0))


## Multiplicateur des objets de la run (et du talent Reflets rares) sur une prise (Communs, mutants).
func item_value_multiplier(fish: FishData, muts: Array) -> float:
	var m: float = 1.0
	if Rarities.rank(fish.rarity) <= Rarities.rank(&"peu_commun"):
		m *= maxf(RunState.effect(&"common_value"), 1.0)
	if not muts.is_empty():
		m *= maxf(RunState.effect(&"mutant_value"), 1.0) * (1.0 + talent(&"mutant_value"))
	return m


## Bonus d'un ferrage Parfait : ×1,25, ou plus avec le Bouchon fétiche, puis le talent Coup parfait.
func perfect_bonus() -> float:
	return maxf(PERFECT_BONUS, RunState.effect(&"perfect_bonus")) + talent(&"perfect")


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

## Compte une prise (statistiques, collection, objectifs) et verse sa valeur `value`.
func register_catch(fish: FishData, cm: float, perfect: bool, combo_count: int, value: BigNumber,
		muts: Array[StringName] = []) -> void:
	GameState.add_stat("catches")
	_note_catch(fish, cm)
	if not muts.is_empty():
		GameState.add_stat("mutations")
	if Rarities.rank(fish.rarity) >= Rarities.rank(&"epique"):
		GameState.add_stat("epics")
	if perfect:
		GameState.add_stat("perfects")
	GameState.add_stat("best_combo", maxf(0.0, combo_count - GameState.stat("best_combo")))
	_earn(value)
	EventBus.fish_caught.emit(fish, value, perfect)
	check_objectives()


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
	return effect(&"chance") + RunState.effect(&"luck") + talent(&"luck") + (lucky_cast_bonus() if lucky_cast else 0.0)


## Chance en plus sur un lancer parfait (talent Lancer d'expert compris).
func lucky_cast_bonus() -> float:
	return LUCKY_CAST_BONUS + talent(&"lucky_cast")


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
	return Mutations.roll(rng, 1, [], 1.0 + talent(&"mutation_chance"))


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


## Multiplicateur de valeur apporté par l'Aquapédia (renforcé par le talent Collectionneur).
func collection_bonus() -> float:
	var b: float = RANK_VALUE_BONUS * collection_points()
	for zone: StringName in ZONE_NAMES:
		if page_complete(zone):
			b += PAGE_VALUE_BONUS
	return 1.0 + b * (1.0 + talent(&"collection"))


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


## Prix du prochain niveau (talent Matériel d'occasion déduit).
func purchase_cost(id: StringName) -> BigNumber:
	var u: UpgradeData = _by_id[id]
	var cost: BigNumber = u.cost_of(level(id), 1)
	var off: float = talent(&"upgrade_discount")
	return cost if off <= 0.0 else cost.times(maxf(1.0 - off, 0.1))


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
	check_objectives()
	return n


# Effets utilisés par la pêche.

func rod_value_bonus() -> float:
	return effect(&"canne")


## Multiplicateur de l'attente (l'attente réelle ne descend jamais sous MIN_WAIT).
func wait_factor() -> float:
	return maxf(1.0 - effect(&"appat") - talent(&"wait"), 0.1)


func line_bonus() -> float:
	return effect(&"ligne") + talent(&"line")


func reel_bonus() -> float:
	return effect(&"moulinet") + talent(&"reel")


func hook_bonus() -> float:
	return effect(&"hamecon") + talent(&"hook")


# --- Talents du village (payés en perles, conservés d'une run à l'autre) ---------------

func talent_data(id: StringName) -> TalentData:
	return _talents_by_id.get(id)


func talent_level(id: StringName) -> int:
	return int(GameState.talents.get(id, 0))


## Somme des effets des talents achetés pour un effet (0 si aucun).
func talent(kind: StringName) -> float:
	var total: float = 0.0
	for t: TalentData in talents:
		if t.effect == kind:
			total += t.effect_at(talent_level(t.id))
	return total


## Talents d'une branche, du rang 1 au rang 8.
func branch_talents(branch: StringName) -> Array[TalentData]:
	var out: Array[TalentData] = []
	for t: TalentData in talents:
		if t.branch == branch:
			out.append(t)
	return out


## Vrai si le talent peut être acheté : premier de sa branche, ou le précédent a au moins un niveau.
func talent_unlocked(id: StringName) -> bool:
	var t: TalentData = talent_data(id)
	if t == null:
		return false
	for other: TalentData in talents:
		if other.branch == t.branch and other.tier == t.tier - 1:
			return talent_level(other.id) > 0
	return true


## Prix en perles du prochain niveau.
func talent_cost(id: StringName) -> int:
	var t: TalentData = talent_data(id)
	return 0 if t == null else t.cost_at(talent_level(id))


## Les talents s'achètent au village, hors run.
func can_buy_talent(id: StringName) -> bool:
	var t: TalentData = talent_data(id)
	if t == null or RunState.active or t.is_maxed(talent_level(id)) or not talent_unlocked(id):
		return false
	return GameState.pearls >= talent_cost(id)


func buy_talent(id: StringName) -> bool:
	if not can_buy_talent(id):
		return false
	GameState.pearls -= talent_cost(id)
	GameState.talents[id] = talent_level(id) + 1
	GameState.add_stat("talents_bought")
	EventBus.pearls_changed.emit(GameState.pearls)
	EventBus.talent_bought.emit(id, int(GameState.talents[id]))
	return true


## Perles gagnées (ou retirées) hors fin de run : mod menu, et plus tard Aquapédia et défis.
func add_pearls(n: int) -> void:
	GameState.pearls = maxi(GameState.pearls + n, 0)
	if n > 0:
		GameState.add_stat("pearls_earned", n)
	EventBus.pearls_changed.emit(GameState.pearls)


## Mod menu : fixe le niveau d'un talent (sans perles ni ordre imposé).
func debug_set_talent(id: StringName, lvl: int) -> void:
	var t: TalentData = talent_data(id)
	if t == null:
		return
	GameState.talents[id] = clampi(lvl, 0, t.max_level)
	if GameState.talents[id] == 0:
		GameState.talents.erase(id)
	EventBus.talent_bought.emit(id, talent_level(id))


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
