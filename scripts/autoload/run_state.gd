extends Node
## Run en cours : manches, lancers, quota, marchand, objets, résultat et récapitulatif.
##
## Une manche donne un nombre de lancers. Chaque prise ajoute sa valeur à l'or en poche (GameState.gold).
## En fin de manche, chaque lancer non utilisé rapporte cast_bonus() pièces, puis le quota est prélevé
## sur l'or en poche : s'il n'y en a pas assez, la run est perdue. La dernière manche gagnée termine la run.
##
## Entre deux manches, le marchand ouvre à l'étal du comptoir (le joueur y va à pied) : améliorations,
## objets à effet (offer_count() tirés au hasard, max_items() emplacements), lancers en plus, relance.
## La manche suivante se lance depuis l'étal.
##
## Sauvegarde : l'état du début de la manche en cours, ou de l'arrivée chez le marchand (or, améliorations,
## objets, compteurs). Quitter puis « Continuer » reprend à ce moment-là. La collection, elle, est conservée.
##
## Méta (MetaManager) : le pêcheur de départ choisi à la cabane (lancers, quotas, or et objet de départ) et les
## talents (lancers, prix, emplacements, relances, bonus des lancers) s'appliquent ; la fin de la run verse
## les perles et met à jour les compteurs des défis. Seuls les objets débloqués sont proposés.
##
## Manche boss : une offrande posée depuis le spot appelle le boss de la zone (la Vieille Mère à l'étang, le Passeur à la Rivière) ; il mord
## au lancer suivant. Le prendre n'est pas obligatoire, mais il vaut la moitié du quota. Un seul combat par manche.
##
## Run : quatre manches, deux par zone. 1-A et 1-B à l'étang (boss : la Vieille Mère), puis on descend en barque
## jusqu'à la Rivière pour 2-A et 2-B (boss : le Passeur). Le courant de la Rivière fait dériver le bouchon et tire
## sur la ligne pendant le combat ; il est deux fois plus fort en manche boss.

## Nombre de manches d'une run.
const ROUNDS: int = 4
## Lancers par manche normale et par manche boss.
const CASTS: int = 10
const BOSS_CASTS: int = 8
## Quota de la manche m : QUOTA_BASE × QUOTA_GROWTH^(m − 1), × BOSS_QUOTA en manche boss.
const QUOTA_BASE: float = 60.0
const QUOTA_GROWTH: float = 1.6
const BOSS_QUOTA: float = 1.3
## Or rapporté par chaque lancer non utilisé, en fin de manche.
const CAST_BONUS: float = 3.0

## Marchand : objets proposés, emplacements, relance (5, +2 par relance de la même visite),
## lancer en plus (8, +50 % par achat dans la run), intérêts du Bas de laine plafonnés à 20 % du quota.
const OFFER_COUNT: int = 3
const MAX_ITEMS: int = 5
const REROLL_BASE: float = 5.0
const REROLL_STEP: float = 2.0
const CAST_PRICE: float = 8.0
const CAST_GROWTH: float = 1.5
const INTEREST_CAP: float = 0.2

## Vrai pendant une run (même entre deux manches) ; faux une fois la run gagnée ou perdue.
var active: bool = false
## Pêcheur de départ de la run.
var fisher: StringName = GameState.DEFAULT_FISHER
## Graine de la run (affichée ; elle fixe aussi l'offre du marchand).
var run_seed: int = 0
## Manche en cours, ou prochaine manche quand on est chez le marchand (1 à ROUNDS).
var current_round: int = 0
## Vrai quand la manche est en cours ; faux entre deux manches (le marchand est ouvert).
var round_open: bool = false
var casts_left: int = 0
var quota: BigNumber = BigNumber.new()
## &"" pendant la run, puis &"victoire" ou &"defaite".
var result: StringName = &""
## Compteurs de la run : prises, Parfaits, or pêché, manches gagnées, durée (s), meilleure prise.
var stats: Dictionary = {}

## Objets possédés (ordre d'achat) et prix payé pour chacun (la vente en rend la moitié).
var items: Array[StringName] = []
var item_paid: Dictionary = {}
## Offre du marchand pour cette visite (un objet acheté en sort).
var offers: Array[StringName] = []
## Relances de la visite en cours.
var rerolls: int = 0
## Lancers achetés dans la run (pour le prix) et en attente pour la prochaine manche.
var casts_bought: int = 0
var bonus_casts: int = 0
## Gant de cuir : vrai une fois le lancer rendu dans la manche.
var miss_refunded: bool = false
## Talent Sang-froid : vrai une fois le lancer rendu dans la run.
var run_miss_used: bool = false
## Casses, fuites et ferrages ratés de la manche en cours (une manche boss sans échec compte pour un défi).
var round_misses: int = 0

## Boss de la manche : &"" endormi, &"appelee" (offrande posée), &"partie" (combat fini, prise ou non).
var boss_state: StringName = &""

## Moment sauvegardé (début de manche ou arrivée chez le marchand).
var _saved: Dictionary = {}


func _ready() -> void:
	EventBus.fish_caught.connect(_on_fish_caught)
	clear()


func _process(delta: float) -> void:
	if active and round_open and EconomyManager.playing:
		stats["time"] = float(stats.get("time", 0.0)) + delta


## Plus de run (nouvelle partie, avant le premier départ).
func clear() -> void:
	active = false
	fisher = GameState.DEFAULT_FISHER
	run_seed = 0
	current_round = 0
	round_open = false
	casts_left = 0
	quota = BigNumber.new()
	result = &""
	stats = _empty_stats()
	items.clear()
	item_paid.clear()
	offers.clear()
	rerolls = 0
	casts_bought = 0
	bonus_casts = 0
	miss_refunded = false
	run_miss_used = false
	round_misses = 0
	boss_state = &""
	_saved = {}


## Nouvelle run avec le pêcheur choisi à la cabane : l'or, les améliorations et les objets repartent de zéro
## (or et objet de départ du pêcheur, talent Pécule), la collection et la méta sont gardées.
func start_run(wanted_seed: int = 0) -> void:
	clear()
	active = true
	var f: FisherData = MetaManager.selected_fisher()
	if f != null:
		fisher = f.id
	run_seed = wanted_seed if wanted_seed != 0 else randi_range(1, 999_999)
	GameState.gold = BigNumber.of(start_gold())
	GameState.upgrades.clear()
	GameState.add_stat("runs")
	if f != null and f.start_item != &"" and EconomyManager.item(f.start_item) != null:
		items.append(f.start_item)
		item_paid[f.start_item] = 0.0
		stats["had_item"] = true
	EventBus.gold_changed.emit(GameState.gold)
	EventBus.run_started.emit()
	_prepare_round(1)
	open_round()


# --- Règles ---------------------------------------------------------------------

static func is_boss_round(r: int) -> bool:
	return r % 2 == 0


static func casts_for(r: int) -> int:
	return BOSS_CASTS if is_boss_round(r) else CASTS


static func quota_for(r: int, factor: float = 1.0) -> BigNumber:
	var q: float = QUOTA_BASE * pow(QUOTA_GROWTH, r - 1) * (BOSS_QUOTA if is_boss_round(r) else 1.0) * factor
	return BigNumber.of(roundf(q))


## Pêcheur de départ de la run (celui par défaut si les données manquent).
func fisher_data() -> FisherData:
	var f: FisherData = MetaManager.fisher(fisher)
	return f if f != null else MetaManager.selected_fisher()


## Or en poche au départ d'une run : celui du pêcheur choisi, plus le talent Pécule.
func start_gold() -> float:
	var f: FisherData = MetaManager.selected_fisher()
	return (f.start_gold if f != null else 0.0) + MetaManager.talent(&"start_gold")


## Emplacements d'objets (talent Grande sacoche) et objets proposés par visite (talent Étal garni).
func max_items() -> int:
	return MAX_ITEMS + int(MetaManager.talent(&"item_slots"))


func offer_count() -> int:
	return OFFER_COUNT + int(MetaManager.talent(&"offer_count"))


## Or rapporté par chaque lancer non utilisé (talent Prime des lancers).
func cast_bonus() -> float:
	return CAST_BONUS + MetaManager.talent(&"cast_bonus")


## Numéro de la zone (1, 2…) et lettre de la manche (A normale, B boss), ex. « 1-B ».
## Zone de la manche `r` : deux manches par zone, dans l'ordre de EconomyManager.ZONES.
static func zone_of(r: int) -> StringName:
	var zones: Array[StringName] = EconomyManager.ZONES
	return zones[clampi(int((maxi(r, 1) - 1) / 2.0), 0, zones.size() - 1)]


## Zone où se joue la run en ce moment (l'étang hors run : c'est le village).
func current_zone() -> StringName:
	return zone_of(current_round) if active else &"etang"


## Force du courant (0 : eau dormante, 1 : courant de la Rivière, 2 : en manche boss).
func current_strength() -> float:
	if current_zone() != &"riviere":
		return 0.0
	return 2.0 if is_boss_round(current_round) else 1.0


static func round_label(r: int) -> String:
	return "%d-%s" % [ceili(r / 2.0), "B" if is_boss_round(r) else "A"]


## Lancers de la manche `current_round` une fois lancée : de base, pêcheur, talent Endurance, achetés,
## Montre à gousset.
func next_casts() -> int:
	var f: FisherData = fisher_data()
	var n: int = casts_for(current_round) + bonus_casts + int(effect(&"extra_casts")) + int(MetaManager.talent(&"extra_casts"))
	return maxi(n + (f.extra_casts if f != null else 0), 1)


## Vrai si le joueur peut lancer : manche en cours avec au moins un lancer (on ne pêche qu'en run).
func can_cast() -> bool:
	return active and round_open and casts_left > 0


## La première prise de la run ne peut pas échouer.
func first_catch_pending() -> bool:
	return active and current_round == 1 and int(stats.get("catches", 0)) == 0


## Un lancer part. Renvoie faux s'il n'en restait plus, ou hors run (le lancer n'aurait pas dû partir).
func use_cast() -> bool:
	if not active or not round_open or casts_left <= 0:
		return false
	if Cheats.infinite_casts:
		return true
	casts_left -= 1
	EventBus.casts_changed.emit(casts_left)
	return true


## Vrai quand la manche peut se terminer d'elle-même : plus aucun lancer.
func round_spent() -> bool:
	return active and round_open and casts_left <= 0


## Or encore à pêcher pour atteindre le quota (zéro si atteint).
func gold_missing() -> BigNumber:
	return quota.minus(GameState.gold)


## Fin de la manche : bonus des lancers restants, intérêts (Bas de laine), puis le quota est prélevé.
## Renvoie le bilan : { round, label, quota, bonus, interest, casts_left, gold_before, gold_after, success, last }.
func end_round() -> Dictionary:
	if not active or not round_open:
		return {}
	round_open = false
	var bonus := BigNumber.of(cast_bonus() * casts_left)
	var report: Dictionary = {
		"round": current_round, "label": round_label(current_round), "quota": quota, "bonus": bonus,
		"casts_left": casts_left, "boss": is_boss_round(current_round),
	}
	GameState.gold = GameState.gold.plus(bonus)
	var interest := BigNumber.new()
	var rate: float = effect(&"interest")
	if rate > 0.0:
		var cap: BigNumber = quota.times(INTEREST_CAP)
		interest = GameState.gold.times(rate)
		if interest.compare(cap) > 0:
			interest = cap
		interest = BigNumber.of(floorf(interest.to_float())) if interest.to_float() < 1.0e9 else interest
		GameState.gold = GameState.gold.plus(interest)
	report["interest"] = interest
	report["gold_before"] = GameState.gold
	var success: bool = GameState.gold.ge(quota)
	report["success"] = success
	report["last"] = success and current_round >= ROUNDS
	if success:
		GameState.gold = GameState.gold.minus(quota)
		stats["rounds_won"] = int(stats.get("rounds_won", 0)) + 1
		GameState.add_stat("rounds_won")
		if is_boss_round(current_round):
			stats["bosses_won"] = int(stats.get("bosses_won", 0)) + 1
			GameState.add_stat("bosses_won")
			if round_misses == 0:
				GameState.add_stat("clean_bosses")
	report["gold_after"] = GameState.gold
	casts_left = 0
	EventBus.gold_changed.emit(GameState.gold)
	if not success:
		_finish(&"defaite")
	elif current_round >= ROUNDS:
		_finish(&"victoire")
	else:
		# Le marchand ouvre ; la manche suivante commence quand le joueur la lance depuis l'étal.
		_prepare_round(current_round + 1)
		_new_visit()
		_snapshot()
		MetaManager.check_progress()
	EventBus.round_ended.emit(report)
	if not active:
		EventBus.run_ended.emit(summary())
	return report


## Lance la manche préparée (depuis l'étal du marchand, ou au début de la run).
func open_round() -> void:
	if not active or round_open:
		return
	round_open = true
	casts_left = next_casts()
	bonus_casts = 0
	miss_refunded = false
	round_misses = 0
	boss_state = &""
	offers.clear()
	rerolls = 0
	_snapshot()
	EventBus.casts_changed.emit(casts_left)
	EventBus.round_started.emit(current_round)


## Abandon depuis la pause : la run est perdue.
func abandon() -> void:
	if active:
		round_open = false
		casts_left = 0
		_finish(&"defaite")
		EventBus.run_ended.emit(summary())


## Récapitulatif de la run (terminée ou en cours).
func summary() -> Dictionary:
	return {
		"result": result, "seed": run_seed, "round": current_round, "rounds": ROUNDS, "label": round_label(maxi(current_round, 1)),
		"rounds_won": int(stats.get("rounds_won", 0)), "catches": int(stats.get("catches", 0)),
		"perfects": int(stats.get("perfects", 0)), "earned": stats.get("earned", BigNumber.new()),
		"time": float(stats.get("time", 0.0)), "best": stats.get("best", {}), "items": items.duplicate(),
		"bosses_won": int(stats.get("bosses_won", 0)), "fisher": fisher,
		"pearls": stats.get("pearls", {}), "pearls_total": MetaManager.run_pearls,
		"unlocks": MetaManager.run_unlocks.duplicate(), "challenges": MetaManager.run_challenges.duplicate(),
	}


func _prepare_round(r: int) -> void:
	current_round = r
	var f: FisherData = fisher_data()
	quota = quota_for(r, f.quota_factor if f != null else 1.0)
	casts_left = casts_for(r)


## Fin de la run : compteurs de la méta, perles, puis défis et déblocages.
func _finish(how: StringName) -> void:
	result = how
	active = false
	var won: bool = how == &"victoire"
	GameState.add_stat("victories" if won else "defeats")
	if won:
		GameState.add_stat("wins_" + String(fisher))
		if not bool(stats.get("had_item", false)):
			GameState.add_stat("wins_no_item")
	stats["pearls"] = MetaManager.award_run(int(stats.get("rounds_won", 0)), int(stats.get("bosses_won", 0)), won)
	MetaManager.check_progress()


func _on_fish_caught(fish: FishData, value: BigNumber, perfect: bool) -> void:
	if not active:
		return
	stats["catches"] = int(stats.get("catches", 0)) + 1
	if perfect:
		stats["perfects"] = int(stats.get("perfects", 0)) + 1
	stats["earned"] = (stats.get("earned", BigNumber.new()) as BigNumber).plus(value)
	# Records d'une run, pour les défis (MetaManager les vérifie juste après).
	GameState.max_stat("best_run_perfects", float(stats["perfects"]))
	GameState.max_stat("best_run_earned", (stats["earned"] as BigNumber).to_float())
	var best: Dictionary = stats.get("best", {})
	if best.is_empty() or value.compare(best["value"]) > 0:
		stats["best"] = {"id": fish.id, "name": fish.display_name, "rarity": fish.rarity, "value": value}
	# Plume de héron : une prise Rare ou mieux rend un lancer.
	if round_open and effect(&"rare_refund") > 0.0 and Rarities.rank(fish.rarity) >= Rarities.rank(&"rare"):
		_refund_cast(&"rare_refund")


static func _empty_stats() -> Dictionary:
	return {"catches": 0, "perfects": 0, "earned": BigNumber.new(), "rounds_won": 0, "bosses_won": 0, "time": 0.0,
		"best": {}, "had_item": false, "pearls": {}}


# --- Boss ------------------------------------------------------------------------

## Boss de la zone de pêche (la run provisoire se joue entièrement à l'étang).
func boss_fish() -> FishData:
	return EconomyManager.boss_of(zone_of(current_round))


## Vrai si l'offrande peut être posée : manche boss en cours, boss pas encore appelé, au moins un lancer.
func can_call_boss() -> bool:
	return active and round_open and is_boss_round(current_round) and boss_state == &"" and casts_left > 0 \
		and boss_fish() != null


## Pose l'offrande : le boss mordra au prochain lancer. Faux si ce n'est pas possible.
func call_boss() -> bool:
	if not can_call_boss():
		return false
	_set_boss(&"appelee")
	return true


## Vrai quand le prochain lancer appartient au boss.
func boss_called() -> bool:
	return active and round_open and boss_state == &"appelee"


## Le combat du boss est fini (pris, casse ou fuite) : il ne revient pas de la manche.
func boss_over() -> void:
	if boss_state == &"appelee":
		_set_boss(&"partie")


func _set_boss(state: StringName) -> void:
	boss_state = state
	EventBus.boss_changed.emit(state)


# --- Objets -----------------------------------------------------------------------

## Somme des montants des objets possédés pour un effet (0 si aucun).
func effect(kind: StringName) -> float:
	var total: float = 0.0
	for id: StringName in items:
		var it: ItemData = EconomyManager.item(id)
		if it != null and it.effect == kind:
			total += it.amount
	return total


func has_item(id: StringName) -> bool:
	return id in items


## Casse, fuite ou ferrage raté : compté pour la manche ; le Gant de cuir rend le lancer, une fois par manche,
## sinon le talent Sang-froid, une fois par run. Vrai si le lancer a été rendu.
func on_catch_failed() -> bool:
	if not active or not round_open:
		return false
	round_misses += 1
	if not miss_refunded and effect(&"miss_refund") > 0.0:
		miss_refunded = true
		_refund_cast(&"miss_refund")
		return true
	if not run_miss_used and MetaManager.talent(&"run_miss") > 0.0:
		run_miss_used = true
		casts_left += 1
		EventBus.casts_changed.emit(casts_left)
		EventBus.item_triggered.emit(&"sang_froid", "Sang-froid : +1 lancer")
		return true
	return false


## Hameçon double : vrai si cette prise compte deux fois.
func roll_double(rng: RandomNumberGenerator) -> bool:
	var p: float = effect(&"double_chance")
	return p > 0.0 and rng.randf() < p


func _refund_cast(kind: StringName) -> void:
	casts_left += 1
	EventBus.casts_changed.emit(casts_left)
	for id: StringName in items:
		var it: ItemData = EconomyManager.item(id)
		if it != null and it.effect == kind:
			EventBus.item_triggered.emit(id, "%s : +1 lancer" % it.display_name)
			return


# --- Marchand ------------------------------------------------------------------------

## Vrai entre deux manches : le marchand de l'étal est ouvert.
func shop_open() -> bool:
	return active and not round_open


## Prix d'un objet à cette visite : prix de base, puis il suit la hausse des quotas (remise Marchandage comprise).
func item_price(id: StringName) -> BigNumber:
	var it: ItemData = EconomyManager.item(id)
	if it == null:
		return BigNumber.new()
	return EconomyManager.discounted(BigNumber.of(maxf(1.0, roundf(it.price * pow(QUOTA_GROWTH, maxi(current_round - 2, 0))))))


## Ce que rend la vente d'un objet : la moitié du prix payé.
func sell_value(id: StringName) -> BigNumber:
	return BigNumber.of(floorf(float(item_paid.get(id, 0.0)) * (0.5 + MetaManager.talent(&"sell_bonus"))))


## Prix de la prochaine relance : les premières de la visite sont offertes avec le talent Relance offerte.
func reroll_cost() -> BigNumber:
	var paid: int = rerolls - int(MetaManager.talent(&"free_reroll"))
	if paid < 0:
		return BigNumber.new()
	return EconomyManager.discounted(BigNumber.of(REROLL_BASE + REROLL_STEP * paid))


func cast_price() -> BigNumber:
	var off: float = 1.0 - MetaManager.talent(&"cast_discount")  # talent Prix d'ami
	return EconomyManager.discounted(BigNumber.of(maxf(1.0, roundf(CAST_PRICE * pow(CAST_GROWTH, casts_bought) * off))))


func can_buy_item(id: StringName) -> bool:
	return shop_open() and id in offers and items.size() < max_items() and GameState.gold.ge(item_price(id))


func buy_item(id: StringName) -> bool:
	if not can_buy_item(id):
		return false
	var price: BigNumber = item_price(id)
	_pay(price)
	items.append(id)
	item_paid[id] = price.to_float()
	stats["had_item"] = true
	offers.erase(id)
	EventBus.shop_changed.emit()
	return true


func sell_item(id: StringName) -> bool:
	if not shop_open() or not id in items:
		return false
	_receive(sell_value(id))
	items.erase(id)
	item_paid.erase(id)
	EventBus.shop_changed.emit()
	return true


func reroll() -> bool:
	if not shop_open() or not GameState.gold.ge(reroll_cost()):
		return false
	_pay(reroll_cost())
	rerolls += 1
	_roll_offers()
	EventBus.shop_changed.emit()
	return true


func buy_cast() -> bool:
	if not shop_open() or not GameState.gold.ge(cast_price()):
		return false
	_pay(cast_price())
	casts_bought += 1
	bonus_casts += 1
	EventBus.shop_changed.emit()
	return true


## Arrivée chez le marchand : nouvelle offre, relances remises à zéro.
func _new_visit() -> void:
	rerolls = 0
	_roll_offers()


## Offre tirée de la graine de la run, de la manche et du nombre de relances : la même après une reprise.
## Seuls les objets débloqués (MetaManager) sont proposés.
func _roll_offers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, current_round, rerolls])
	var pool: Array[StringName] = []
	for it: ItemData in MetaManager.unlocked_items():
		if not it.id in items:
			pool.append(it.id)
	offers.clear()
	while offers.size() < offer_count() and not pool.is_empty():
		offers.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))


func _pay(amount: BigNumber) -> void:
	GameState.gold = GameState.gold.minus(amount)
	EventBus.gold_changed.emit(GameState.gold)


func _receive(amount: BigNumber) -> void:
	GameState.gold = GameState.gold.plus(amount)
	EventBus.gold_changed.emit(GameState.gold)


# --- Mod menu ---------------------------------------------------------------------

## Ajoute (ou retire) des lancers à la manche en cours.
func debug_add_casts(n: int) -> void:
	if active and round_open:
		casts_left = maxi(casts_left + n, 0)
		EventBus.casts_changed.emit(casts_left)


## Saute directement au début de la manche `r` (une run commence s'il n'y en a pas).
## Les manches d'avant comptent comme gagnées ; l'or, les améliorations et les objets restent ceux du moment.
func debug_goto(r: int) -> void:
	if not active:
		start_run()
	round_open = false
	stats["rounds_won"] = clampi(r, 1, ROUNDS) - 1
	_prepare_round(clampi(r, 1, ROUNDS))
	open_round()


## Donne un objet (sans emplacement ni prix), ou le retire s'il est déjà là.
func debug_toggle_item(id: StringName) -> void:
	if not active or EconomyManager.item(id) == null:
		return
	if id in items:
		items.erase(id)
		item_paid.erase(id)
	else:
		items.append(id)
		item_paid[id] = 0.0
		stats["had_item"] = true
		offers.erase(id)
	debug_keep()
	EventBus.shop_changed.emit()


## L'or, les améliorations et les objets du moment deviennent le point de reprise : ils restent si on quitte.
func debug_keep() -> void:
	if active:
		_snapshot()


# --- Sauvegarde --------------------------------------------------------------------

## Retient le moment présent comme point de reprise (début de manche ou arrivée chez le marchand).
func _snapshot() -> void:
	var best: Dictionary = stats.get("best", {})
	var paid: Dictionary = {}
	for id: StringName in item_paid:
		paid[String(id)] = item_paid[id]
	_saved = {
		"seed": run_seed, "fisher": String(fisher), "round": current_round, "open": round_open, "casts": casts_left,
		"gold": GameState.gold.to_save(),
		"upgrades": _string_keys(GameState.upgrades),
		"items": paid,
		"order": items.map(func(id: StringName) -> String: return String(id)),
		"casts_bought": casts_bought, "bonus_casts": bonus_casts, "miss_refunded": miss_refunded,
		"run_miss_used": run_miss_used, "boss": String(boss_state),
		"stats": {
			"catches": int(stats.get("catches", 0)), "perfects": int(stats.get("perfects", 0)),
			"earned": (stats.get("earned", BigNumber.new()) as BigNumber).to_save(),
			"rounds_won": int(stats.get("rounds_won", 0)), "bosses_won": int(stats.get("bosses_won", 0)),
			"time": float(stats.get("time", 0.0)), "had_item": bool(stats.get("had_item", false)),
			"best": {} if best.is_empty() else {"id": String(best["id"]), "value": (best["value"] as BigNumber).to_save()},
		},
	}


## Point de reprise de la run (une run terminée n'est pas sauvegardée).
func to_save() -> Dictionary:
	if not active:
		return {}
	return _saved.duplicate(true)


## Reprend une run sauvegardée au moment retenu (dictionnaire vide : pas de run).
## À appeler après GameState.from_dict : l'or et les améliorations de la run remplacent ceux du fichier.
func from_save(d: Variant) -> void:
	clear()
	if not d is Dictionary or (d as Dictionary).is_empty():
		return
	var data: Dictionary = d
	active = true
	run_seed = int(data.get("seed", 0))
	fisher = StringName(str(data.get("fisher", GameState.DEFAULT_FISHER)))
	if MetaManager.fisher(fisher) == null:
		fisher = GameState.DEFAULT_FISHER
	GameState.gold = BigNumber.from_save(data.get("gold", 0))
	GameState.upgrades.clear()
	var ups: Variant = data.get("upgrades", {})
	if ups is Dictionary:
		for k: Variant in ups:
			GameState.upgrades[StringName(str(k))] = maxi(int(ups[k]), 0)
	var paid: Variant = data.get("items", {})
	var order: Variant = data.get("order", [])
	if paid is Dictionary and order is Array:
		for k: Variant in order:
			var id := StringName(str(k))
			if EconomyManager.item(id) != null and not id in items and items.size() < max_items():
				items.append(id)
				item_paid[id] = maxf(float((paid as Dictionary).get(str(k), 0.0)), 0.0)
	casts_bought = maxi(int(data.get("casts_bought", 0)), 0)
	bonus_casts = maxi(int(data.get("bonus_casts", 0)), 0)
	miss_refunded = bool(data.get("miss_refunded", false))
	run_miss_used = bool(data.get("run_miss_used", false))
	var boss: String = str(data.get("boss", ""))
	boss_state = StringName(boss) if boss in ["appelee", "partie"] else &""
	var s: Variant = data.get("stats", {})
	if s is Dictionary:
		stats["catches"] = maxi(int(s.get("catches", 0)), 0)
		stats["perfects"] = maxi(int(s.get("perfects", 0)), 0)
		stats["earned"] = BigNumber.from_save(s.get("earned", 0))
		stats["rounds_won"] = maxi(int(s.get("rounds_won", 0)), 0)
		stats["bosses_won"] = maxi(int(s.get("bosses_won", 0)), 0)
		stats["had_item"] = bool(s.get("had_item", false))
		stats["time"] = maxf(float(s.get("time", 0.0)), 0.0)
		var b: Variant = s.get("best", {})
		var fish: FishData = EconomyManager.fish_by_id(StringName(str(b.get("id", "")))) if b is Dictionary else null
		if fish != null:
			stats["best"] = {"id": fish.id, "name": fish.display_name, "rarity": fish.rarity,
				"value": BigNumber.from_save(b.get("value", 0))}
	_prepare_round(clampi(int(data.get("round", 1)), 1, ROUNDS))
	if bool(data.get("open", true)):
		round_open = true
		casts_left = maxi(int(data.get("casts", casts_for(current_round))), 0)
		EventBus.casts_changed.emit(casts_left)
		EventBus.round_started.emit(current_round)
	else:
		_new_visit()
	_snapshot()
	EventBus.shop_changed.emit()


static func _string_keys(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in src:
		out[String(k)] = src[k]
	return out
