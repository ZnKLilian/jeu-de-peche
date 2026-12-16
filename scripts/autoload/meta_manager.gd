extends Node
## Méta-progression : ce qui reste d'une run à l'autre et se gère au village.
##
## - Perles : seule monnaie permanente. Fin de run : 1 par manche gagnée, 3 de plus par manche boss gagnée,
##   10 pour une victoire. Aquapédia : 1 à la découverte d'une espèce, puis 1, 2 et 3 aux rangs Argent, Or
##   et Diamant, 5 par page complète. Défis : leur récompense.
## - Talents (arbre du village) : trois branches de cinq, pris dans l'ordre, payés en perles, hors run.
## - Pêcheurs de départ (cabane) et objets du marchand : débloqués par une condition (voir Conditions),
##   vérifiée après chaque prise, chaque fin de manche et chaque fin de run. Un déblocage est définitif.
## - Défis (tableau) : réussis une fois pour toutes, ils versent leurs perles aussitôt.
## Les données vivent dans GameState ; les changements sont annoncés par EventBus.

const TALENT_DIR: String = "res://resources/talents"
const FISHER_DIR: String = "res://resources/fishers"
const CHALLENGE_DIR: String = "res://resources/challenges"

const PEARLS_PER_ROUND: int = 1
const PEARLS_PER_BOSS: int = 3
const PEARLS_VICTORY: int = 10
## Perles de l'Aquapédia par rang atteint (1 = découverte / Bronze … 4 = Diamant), et par page complète.
const PEARLS_BY_RANK: Array[int] = [0, 1, 1, 2, 3]
const PEARLS_PAGE: int = 5

var talents: Array[TalentData] = []
var fishers: Array[FisherData] = []
var challenges: Array[ChallengeData] = []
var _talents_by_id: Dictionary = {}
var _fishers_by_id: Dictionary = {}
var _challenges_by_id: Dictionary = {}

## Ce que la run en cours a rapporté en chemin (défis, Aquapédia) et débloqué : montré au récapitulatif.
var run_pearls: int = 0
var run_unlocks: Array[String] = []
var run_challenges: Array[String] = []


func _ready() -> void:
	for path: String in EconomyManager._list_resources(TALENT_DIR):
		var t := load(path) as TalentData
		if t != null:
			talents.append(t)
			_talents_by_id[t.id] = t
	talents.sort_custom(func(a: TalentData, b: TalentData) -> bool:
		var ba: int = TalentData.BRANCHES.find(a.branch)
		var bb: int = TalentData.BRANCHES.find(b.branch)
		return a.tier < b.tier if ba == bb else ba < bb)
	for path: String in EconomyManager._list_resources(FISHER_DIR):
		var f := load(path) as FisherData
		if f != null:
			fishers.append(f)
			_fishers_by_id[f.id] = f
	fishers.sort_custom(func(a: FisherData, b: FisherData) -> bool: return a.sort_order < b.sort_order)
	for path: String in EconomyManager._list_resources(CHALLENGE_DIR):
		var c := load(path) as ChallengeData
		if c != null:
			challenges.append(c)
			_challenges_by_id[c.id] = c
	challenges.sort_custom(func(a: ChallengeData, b: ChallengeData) -> bool: return a.sort_order < b.sort_order)
	EventBus.fish_caught.connect(func(_f: FishData, _v: BigNumber, _p: bool) -> void: check_progress())
	EventBus.collection_rank_up.connect(_on_rank_up)
	EventBus.run_started.connect(_new_session)
	EventBus.game_loaded.connect(func() -> void: check_progress(false))


func _new_session() -> void:
	run_pearls = 0
	run_unlocks.clear()
	run_challenges.clear()


# --- Perles ----------------------------------------------------------------------------

func add_pearls(n: int) -> void:
	if n <= 0:
		return
	GameState.pearls += n
	GameState.pearls_earned += n
	run_pearls += n
	EventBus.pearls_changed.emit(GameState.pearls)


## Perles de fin de run : { rounds, bosses, victory, bonus, total }. Elles sont versées aussitôt.
## Talents : Nacre (+1 par boss et par niveau), Pluie de perles (+20 % du tout par niveau, dans `bonus`).
func award_run(rounds_won: int, bosses_won: int, victory: bool) -> Dictionary:
	var reward: Dictionary = {
		"rounds": rounds_won * PEARLS_PER_ROUND,
		"bosses": bosses_won * (PEARLS_PER_BOSS + int(talent(&"boss_pearls"))),
		"victory": PEARLS_VICTORY if victory else 0,
	}
	var base: int = int(reward["rounds"]) + int(reward["bosses"]) + int(reward["victory"])
	reward["bonus"] = roundi(base * talent(&"pearl_gain"))
	reward["total"] = base + int(reward["bonus"])
	add_pearls(reward["total"])
	return reward


## Aquapédia : une espèce passe un rang (la découverte compte comme le premier) ; une page se complète.
func _on_rank_up(fish: FishData, rank: int) -> void:
	add_pearls(PEARLS_BY_RANK[clampi(rank, 0, PEARLS_BY_RANK.size() - 1)])
	if not GameState.pages_done.has(fish.zone) and EconomyManager.page_complete(fish.zone):
		GameState.pages_done[fish.zone] = true
		add_pearls(PEARLS_PAGE)


# --- Talents ----------------------------------------------------------------------------

func talent_data(id: StringName) -> TalentData:
	return _talents_by_id.get(id)


func talent_level(id: StringName) -> int:
	return int(GameState.talents.get(id, 0))


## Talents d'une branche, du premier au dernier.
func branch(b: StringName) -> Array[TalentData]:
	var out: Array[TalentData] = []
	for t: TalentData in talents:
		if t.branch == b:
			out.append(t)
	return out


## Vrai si le talent peut être pris : premier de sa branche, ou le précédent a au moins un niveau.
func talent_open(t: TalentData) -> bool:
	if t.tier <= 1:
		return true
	for other: TalentData in talents:
		if other.branch == t.branch and other.tier == t.tier - 1:
			return talent_level(other.id) > 0
	return true


func can_buy_talent(id: StringName) -> bool:
	var t: TalentData = talent_data(id)
	if t == null or RunState.active or t.is_maxed(talent_level(id)) or not talent_open(t):
		return false
	return GameState.pearls >= t.cost(talent_level(id))


func buy_talent(id: StringName) -> bool:
	if not can_buy_talent(id):
		return false
	var t: TalentData = talent_data(id)
	var level: int = talent_level(id)
	GameState.pearls -= t.cost(level)
	GameState.talents[id] = level + 1
	EventBus.pearls_changed.emit(GameState.pearls)
	EventBus.talent_bought.emit(id, level + 1)
	return true


## Effet total des talents pour un genre d'effet (0 si aucun).
func talent(effect: StringName) -> float:
	var total: float = 0.0
	for t: TalentData in talents:
		if t.effect == effect:
			total += t.amount * talent_level(t.id)
	return total


## Perles placées dans l'arbre.
func pearls_spent() -> int:
	var total: int = 0
	for t: TalentData in talents:
		total += t.spent(talent_level(t.id))
	return total


# --- Pêcheurs, objets et déblocages -----------------------------------------------------

func fisher(id: StringName) -> FisherData:
	return _fishers_by_id.get(id)


func challenge(id: StringName) -> ChallengeData:
	return _challenges_by_id.get(id)


## Condition de déblocage d'un objet ou d'un pêcheur (vide : disponible dès le début).
func unlock_condition(id: StringName) -> String:
	var it: ItemData = EconomyManager.item(id)
	if it != null:
		return it.unlock
	var f: FisherData = fisher(id)
	return f.unlock if f != null else ""


func is_unlocked(id: StringName) -> bool:
	return unlock_condition(id).strip_edges() == "" or GameState.unlocked.has(id)


## Pêcheur choisi pour la prochaine run (celui par défaut si le choix n'est plus valable).
func selected_fisher() -> FisherData:
	var f: FisherData = fisher(GameState.fisher)
	if f == null or not is_unlocked(f.id):
		f = fisher(GameState.DEFAULT_FISHER)
	if f == null and not fishers.is_empty():
		f = fishers[0]
	return f


func select_fisher(id: StringName) -> bool:
	var f: FisherData = fisher(id)
	if f == null or RunState.active or not is_unlocked(id):
		return false
	GameState.fisher = id
	EventBus.fisher_changed.emit(id)
	return true


## Objets que le marchand peut proposer.
func unlocked_items() -> Array[ItemData]:
	var out: Array[ItemData] = []
	for it: ItemData in EconomyManager.items:
		if is_unlocked(it.id):
			out.append(it)
	return out


## Ce que débloque la réussite d'un défi (noms d'objets et de pêcheurs).
func rewards_of(c: ChallengeData) -> Array[String]:
	var out: Array[String] = []
	var cond: String = "defi:%s" % c.id
	for it: ItemData in EconomyManager.items:
		if it.unlock.strip_edges() == cond:
			out.append(it.display_name)
	for f: FisherData in fishers:
		if f.unlock.strip_edges() == cond:
			out.append(f.display_name)
	return out


## Défis réussis et contenu débloqué depuis la dernière vérification. `announce` faux : en silence
## (au chargement d'une partie), sans compter dans le récapitulatif de la run.
func check_progress(announce: bool = true) -> void:
	for guard in 10:
		var changed: bool = false
		for c: ChallengeData in challenges:
			if GameState.challenges.has(c.id) or not Conditions.met(c.condition):
				continue
			GameState.challenges[c.id] = true
			changed = true
			if announce:
				add_pearls(c.pearls)
				run_challenges.append(c.display_name)
				EventBus.challenge_completed.emit(c)
			else:
				GameState.pearls += c.pearls
				GameState.pearls_earned += c.pearls
		for it: ItemData in EconomyManager.items:
			changed = _try_unlock(it.id, it.unlock, it.display_name, &"item", announce) or changed
		for f: FisherData in fishers:
			changed = _try_unlock(f.id, f.unlock, f.display_name, &"fisher", announce) or changed
		if not changed:
			break


func _try_unlock(id: StringName, cond: String, display_name: String, kind: StringName, announce: bool) -> bool:
	if cond.strip_edges() == "" or GameState.unlocked.has(id) or not Conditions.met(cond):
		return false
	GameState.unlocked[id] = true
	if announce:
		run_unlocks.append(display_name)
		EventBus.content_unlocked.emit(kind, id, display_name)
	return true


# --- Mod menu ---------------------------------------------------------------------------

func debug_add_pearls(n: int) -> void:
	GameState.pearls = maxi(GameState.pearls + n, 0)
	if n > 0:
		GameState.pearls_earned += n
	EventBus.pearls_changed.emit(GameState.pearls)


## Débloque tous les objets et pêcheurs (les défis restent à faire).
func debug_unlock_all() -> void:
	for it: ItemData in EconomyManager.items:
		if it.unlock.strip_edges() != "":
			GameState.unlocked[it.id] = true
	for f: FisherData in fishers:
		if f.unlock.strip_edges() != "":
			GameState.unlocked[f.id] = true
	EventBus.shop_changed.emit()


## Talents rendus (leurs perles reviennent), déblocages et défis effacés, pêcheur par défaut.
func debug_reset_meta() -> void:
	GameState.pearls += pearls_spent()
	GameState.talents.clear()
	GameState.unlocked.clear()
	GameState.challenges.clear()
	GameState.pages_done.clear()
	GameState.fisher = GameState.DEFAULT_FISHER
	EventBus.pearls_changed.emit(GameState.pearls)
	EventBus.fisher_changed.emit(GameState.fisher)
	EventBus.shop_changed.emit()


## Rend toutes les perles placées dans l'arbre.
func debug_refund_talents() -> void:
	GameState.pearls += pearls_spent()
	GameState.talents.clear()
	EventBus.pearls_changed.emit(GameState.pearls)
	EventBus.talent_bought.emit(&"", 0)
