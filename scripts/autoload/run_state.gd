extends Node
## Run en cours : manches, lancers, quota, résultat et récapitulatif.
##
## Une manche donne un nombre de lancers. Chaque prise ajoute sa valeur à l'or en poche (GameState.gold).
## En fin de manche, chaque lancer non utilisé rapporte CAST_BONUS pièces, puis le quota est prélevé
## sur l'or en poche : s'il n'y en a pas assez, la run est perdue. La dernière manche gagnée termine la run.
##
## Sauvegarde : seul l'état du début de la manche en cours est gardé (or, améliorations, compteurs).
## Quitter puis « Continuer » reprend donc au début de cette manche. La collection, elle, est conservée.
##
## Run minimale : deux manches à l'étang (une normale, puis une « manche boss » sans boss ni règle spéciale).

## Nombre de manches d'une run.
const ROUNDS: int = 2
## Lancers par manche normale et par manche boss.
const CASTS: int = 10
const BOSS_CASTS: int = 8
## Quota de la manche m : QUOTA_BASE × QUOTA_GROWTH^(m − 1), × BOSS_QUOTA en manche boss.
const QUOTA_BASE: float = 60.0
const QUOTA_GROWTH: float = 1.6
const BOSS_QUOTA: float = 1.3
## Or rapporté par chaque lancer non utilisé, en fin de manche.
const CAST_BONUS: float = 3.0

## Vrai pendant une run (même entre deux manches) ; faux une fois la run gagnée ou perdue.
var active: bool = false
## Graine de la run (affichée, et reprise plus tard pour les tirages de zones et de boutiques).
var run_seed: int = 0
## Manche en cours (1 à ROUNDS).
var current_round: int = 0
## Vrai quand la manche est en cours ; faux entre deux manches (le joueur n'a pas encore relancé).
var round_open: bool = false
var casts_left: int = 0
var quota: BigNumber = BigNumber.new()
## &"" pendant la run, puis &"victoire" ou &"defaite".
var result: StringName = &""
## Compteurs de la run : prises, Parfaits, or pêché, manches gagnées, durée (s), meilleure prise.
var stats: Dictionary = {}

## Début de la manche en cours, pour la sauvegarde : or, améliorations et compteurs de la run.
var _start_gold: BigNumber = BigNumber.new()
var _start_upgrades: Dictionary = {}
var _start_stats: Dictionary = {}


func _ready() -> void:
	EventBus.fish_caught.connect(_on_fish_caught)
	clear()


func _process(delta: float) -> void:
	if active and round_open and EconomyManager.playing:
		stats["time"] = float(stats.get("time", 0.0)) + delta


## Plus de run (nouvelle partie, avant le premier départ).
func clear() -> void:
	active = false
	run_seed = 0
	current_round = 0
	round_open = false
	casts_left = 0
	quota = BigNumber.new()
	result = &""
	stats = _empty_stats()
	_start_gold = BigNumber.new()
	_start_upgrades = {}
	_start_stats = stats.duplicate(true)


## Nouvelle run : l'or et les améliorations repartent de zéro, la collection est gardée.
func start_run(wanted_seed: int = 0) -> void:
	clear()
	active = true
	run_seed = wanted_seed if wanted_seed != 0 else randi_range(1, 999_999)
	GameState.gold = BigNumber.new()
	GameState.upgrades.clear()
	GameState.add_stat("runs")
	EventBus.gold_changed.emit(GameState.gold)
	EventBus.run_started.emit()
	_prepare_round(1)
	open_round()


# --- Règles ---------------------------------------------------------------------

static func is_boss_round(r: int) -> bool:
	return r % 2 == 0


static func casts_for(r: int) -> int:
	return BOSS_CASTS if is_boss_round(r) else CASTS


static func quota_for(r: int) -> BigNumber:
	var q: float = QUOTA_BASE * pow(QUOTA_GROWTH, r - 1) * (BOSS_QUOTA if is_boss_round(r) else 1.0)
	return BigNumber.of(roundf(q))


## Numéro de la zone (1, 2…) et lettre de la manche (A normale, B boss), ex. « 1-B ».
static func round_label(r: int) -> String:
	return "%d-%s" % [ceili(r / 2.0), "B" if is_boss_round(r) else "A"]


## Vrai si le joueur peut lancer : hors run, ou manche en cours avec au moins un lancer.
func can_cast() -> bool:
	return not active or (round_open and casts_left > 0)


## La première prise de la run ne peut pas échouer.
func first_catch_pending() -> bool:
	return active and current_round == 1 and int(stats.get("catches", 0)) == 0


## Un lancer part. Renvoie faux s'il n'en restait plus (le lancer n'aurait pas dû partir).
func use_cast() -> bool:
	if not active:
		return true
	if not round_open or casts_left <= 0:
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


## Fin de la manche : bonus des lancers restants, puis le quota est prélevé.
## Renvoie le bilan : { round, label, quota, bonus, casts_left, gold_before, gold_after, success, last }.
func end_round() -> Dictionary:
	if not active or not round_open:
		return {}
	round_open = false
	var bonus := BigNumber.of(CAST_BONUS * casts_left)
	var report: Dictionary = {
		"round": current_round, "label": round_label(current_round), "quota": quota, "bonus": bonus,
		"casts_left": casts_left, "boss": is_boss_round(current_round),
	}
	GameState.gold = GameState.gold.plus(bonus)
	report["gold_before"] = GameState.gold
	var success: bool = GameState.gold.ge(quota)
	report["success"] = success
	report["last"] = success and current_round >= ROUNDS
	if success:
		GameState.gold = GameState.gold.minus(quota)
		stats["rounds_won"] = int(stats.get("rounds_won", 0)) + 1
	report["gold_after"] = GameState.gold
	casts_left = 0
	EventBus.gold_changed.emit(GameState.gold)
	if not success:
		_finish(&"defaite")
	elif current_round >= ROUNDS:
		_finish(&"victoire")
	else:
		# La manche suivante est prête (et sauvegardée) : elle commence quand le joueur relance.
		_prepare_round(current_round + 1)
	EventBus.round_ended.emit(report)
	if not active:
		EventBus.run_ended.emit(summary())
	return report


## Lance la manche préparée (après le bilan de la précédente).
func open_round() -> void:
	if not active or round_open:
		return
	round_open = true
	casts_left = casts_for(current_round)
	EventBus.casts_changed.emit(casts_left)
	EventBus.round_started.emit(current_round)


# --- Mod menu ---------------------------------------------------------------------

## Ajoute (ou retire) des lancers à la manche en cours.
func debug_add_casts(n: int) -> void:
	if active and round_open:
		casts_left = maxi(casts_left + n, 0)
		EventBus.casts_changed.emit(casts_left)


## Saute directement au début de la manche `r` (une run commence s'il n'y en a pas).
## Les manches d'avant comptent comme gagnées ; l'or et les améliorations restent ceux du moment.
func debug_goto(r: int) -> void:
	if not active:
		start_run()
	round_open = false
	stats["rounds_won"] = clampi(r, 1, ROUNDS) - 1
	_prepare_round(clampi(r, 1, ROUNDS))
	open_round()


## L'or et les améliorations du moment deviennent le départ de la manche : ils restent si on quitte et reprend.
func debug_keep() -> void:
	if active:
		_start_gold = GameState.gold
		_start_upgrades = GameState.upgrades.duplicate()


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
		"time": float(stats.get("time", 0.0)), "best": stats.get("best", {}),
	}


func _prepare_round(r: int) -> void:
	current_round = r
	quota = quota_for(r)
	casts_left = casts_for(r)
	_start_gold = GameState.gold
	_start_upgrades = GameState.upgrades.duplicate()
	_start_stats = stats.duplicate(true)


func _finish(how: StringName) -> void:
	result = how
	active = false
	GameState.add_stat("victories" if how == &"victoire" else "defeats")


func _on_fish_caught(fish: FishData, value: BigNumber, perfect: bool) -> void:
	if not active:
		return
	stats["catches"] = int(stats.get("catches", 0)) + 1
	if perfect:
		stats["perfects"] = int(stats.get("perfects", 0)) + 1
	stats["earned"] = (stats.get("earned", BigNumber.new()) as BigNumber).plus(value)
	var best: Dictionary = stats.get("best", {})
	if best.is_empty() or value.compare(best["value"]) > 0:
		stats["best"] = {"id": fish.id, "name": fish.display_name, "rarity": fish.rarity, "value": value}


static func _empty_stats() -> Dictionary:
	return {"catches": 0, "perfects": 0, "earned": BigNumber.new(), "rounds_won": 0, "time": 0.0, "best": {}}


# --- Sauvegarde --------------------------------------------------------------------

## Début de la manche en cours (une run terminée n'est pas sauvegardée).
func to_save() -> Dictionary:
	if not active:
		return {}
	var best: Dictionary = _start_stats.get("best", {})
	return {
		"seed": run_seed, "round": current_round,
		"gold": _start_gold.to_save(),
		"upgrades": _string_keys(_start_upgrades),
		"stats": {
			"catches": int(_start_stats.get("catches", 0)), "perfects": int(_start_stats.get("perfects", 0)),
			"earned": (_start_stats.get("earned", BigNumber.new()) as BigNumber).to_save(),
			"rounds_won": int(_start_stats.get("rounds_won", 0)), "time": float(_start_stats.get("time", 0.0)),
			"best": {} if best.is_empty() else {"id": String(best["id"]), "value": (best["value"] as BigNumber).to_save()},
		},
	}


## Reprend une run sauvegardée au début de sa manche (dictionnaire vide : pas de run).
## À appeler après GameState.from_dict : l'or et les améliorations de la manche remplacent ceux du fichier.
func from_save(d: Variant) -> void:
	clear()
	if not d is Dictionary or (d as Dictionary).is_empty():
		return
	var data: Dictionary = d
	var r: int = clampi(int(data.get("round", 1)), 1, ROUNDS)
	active = true
	run_seed = int(data.get("seed", 0))
	GameState.gold = BigNumber.from_save(data.get("gold", 0))
	GameState.upgrades.clear()
	var ups: Variant = data.get("upgrades", {})
	if ups is Dictionary:
		for k: Variant in ups:
			GameState.upgrades[StringName(str(k))] = maxi(int(ups[k]), 0)
	var s: Variant = data.get("stats", {})
	if s is Dictionary:
		stats["catches"] = maxi(int(s.get("catches", 0)), 0)
		stats["perfects"] = maxi(int(s.get("perfects", 0)), 0)
		stats["earned"] = BigNumber.from_save(s.get("earned", 0))
		stats["rounds_won"] = maxi(int(s.get("rounds_won", 0)), 0)
		stats["time"] = maxf(float(s.get("time", 0.0)), 0.0)
		var b: Variant = s.get("best", {})
		if b is Dictionary and EconomyManager.species.has(StringName(str(b.get("id", "")))):
			var fish: FishData = EconomyManager.species[StringName(str(b["id"]))]
			stats["best"] = {"id": fish.id, "name": fish.display_name, "rarity": fish.rarity,
				"value": BigNumber.from_save(b.get("value", 0))}
	_prepare_round(r)
	open_round()


static func _string_keys(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in src:
		out[String(k)] = src[k]
	return out
