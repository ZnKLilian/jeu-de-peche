extends Node
## État sérialisable de la partie. Aucune règle de jeu ici (voir EconomyManager, RunState, MetaManager) :
## seulement les données et leur (dé)sérialisation.
##
## Deux familles de données :
## - la run en cours : or en poche et niveaux des améliorations (remis à zéro à chaque run, voir RunState) ;
## - la méta, gardée d'une run à l'autre : perles, talents, déblocages, défis, pêcheur choisi,
##   Aquapédia (prises, records, mutations obtenues) et statistiques.

## Version du fichier. La 4 est la première du rogue-lite : les sauvegardes plus anciennes sont ignorées.
## La méta (étape 4) s'y ajoute sans changer de version : ses champs absents prennent leur valeur par défaut.
const VERSION: int = 4
const FIRST_VERSION: int = 4
## Pêcheur de départ par défaut.
const DEFAULT_FISHER: StringName = &"habitue"
## Statistiques gardées à virgule (les autres restent entières).
const FLOAT_STATS: Array[String] = ["play_time", "best_run_earned"]

var gold: BigNumber = BigNumber.new()
## Or gagné depuis le début de la partie (toutes runs).
var gold_earned: BigNumber = BigNumber.new()
## Niveaux des améliorations de la run en cours : identifiant → niveau.
var upgrades: Dictionary = {}
## Records de taille : identifiant d'espèce → longueur (cm).
var records: Dictionary = {}
## Meilleure rareté obtenue par espèce : { id : rareté }.
var best_rarity: Dictionary = {}
## Nombre de prises par espèce.
var caught: Dictionary = {}
## Prises mutantes par espèce et mutation : « silure:dore » → nombre.
var mut_caught: Dictionary = {}
## Statistiques : prises, Parfaits, meilleur combo, runs, victoires, manches et boss gagnés, records de run…
var stats: Dictionary = {}

## Perles en poche (seule monnaie permanente) et perles gagnées depuis le début.
var pearls: int = 0
var pearls_earned: int = 0
## Niveaux des talents : identifiant → niveau.
var talents: Dictionary = {}
## Contenu débloqué (objets, pêcheurs) : identifiant → vrai.
var unlocked: Dictionary = {}
## Défis réussis : identifiant → vrai.
var challenges: Dictionary = {}
## Pages de l'Aquapédia complètes (leurs perles sont versées une fois) : zone → vrai.
var pages_done: Dictionary = {}
## Pêcheur de départ choisi à la cabane.
var fisher: StringName = DEFAULT_FISHER


func _ready() -> void:
	reset()


func reset() -> void:
	gold = BigNumber.new()
	gold_earned = BigNumber.new()
	upgrades.clear()
	records.clear()
	best_rarity.clear()
	caught.clear()
	mut_caught.clear()
	stats = {
		"catches": 0, "perfects": 0, "best_combo": 0, "sits": 0,
		"upgrades_bought": 0, "play_time": 0.0,
	}
	pearls = 0
	pearls_earned = 0
	talents.clear()
	unlocked.clear()
	challenges.clear()
	pages_done.clear()
	fisher = DEFAULT_FISHER


func stat(key: String) -> float:
	return float(stats.get(key, 0))


func add_stat(key: String, amount: float = 1.0) -> void:
	_set_stat(key, stat(key) + amount)


## Garde le plus grand des deux (records d'une run : Parfaits, or pêché…).
func max_stat(key: String, value: float) -> void:
	if value > stat(key):
		_set_stat(key, value)


func _set_stat(key: String, v: float) -> void:
	stats[key] = v if key in FLOAT_STATS else roundi(v)


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"gold": gold.to_save(),
		"gold_earned": gold_earned.to_save(),
		"upgrades": _string_keys(upgrades),
		"records": _string_keys(records),
		"best_rarity": _string_keys(best_rarity),
		"caught": _string_keys(caught),
		"mut_caught": mut_caught.duplicate(),
		"stats": stats.duplicate(),
		"pearls": pearls,
		"pearls_earned": pearls_earned,
		"talents": _string_keys(talents),
		"unlocked": _string_keys(unlocked),
		"challenges": _string_keys(challenges),
		"pages_done": _string_keys(pages_done),
		"fisher": String(fisher),
	}


## Charge un dictionnaire de sauvegarde (déjà migré à la version courante). Les champs absents gardent
## leur valeur par défaut, les valeurs aberrantes sont ignorées.
func from_dict(d: Dictionary) -> void:
	reset()
	gold = BigNumber.from_save(d.get("gold", 0))
	gold_earned = BigNumber.from_save(d.get("gold_earned", 0))
	for k: Variant in _dict(d, "upgrades"):
		upgrades[StringName(str(k))] = maxi(int(d["upgrades"][k]), 0)
	for k: Variant in _dict(d, "records"):
		records[StringName(str(k))] = float(d["records"][k])
	best_rarity.clear()
	for k: Variant in _dict(d, "best_rarity"):
		if Rarities.TABLE.has(StringName(str(d["best_rarity"][k]))):
			best_rarity[StringName(str(k))] = StringName(str(d["best_rarity"][k]))
	for k: Variant in _dict(d, "caught"):
		caught[StringName(str(k))] = int(d["caught"][k])
	for k: Variant in _dict(d, "mut_caught"):
		mut_caught[str(k)] = maxi(int(d["mut_caught"][k]), 0)
	var s: Dictionary = _dict(d, "stats")
	for k: Variant in s:
		if s[k] is float or s[k] is int:
			_set_stat(str(k), float(s[k]))
	pearls = maxi(int(d.get("pearls", 0)), 0)
	pearls_earned = maxi(int(d.get("pearls_earned", pearls)), pearls)
	for k: Variant in _dict(d, "talents"):
		talents[StringName(str(k))] = maxi(int(d["talents"][k]), 0)
	for key: String in ["unlocked", "challenges", "pages_done"]:
		var target: Dictionary = get(key)
		for k: Variant in _dict(d, key):
			if bool(d[key][k]):
				target[StringName(str(k))] = true
	fisher = StringName(str(d.get("fisher", DEFAULT_FISHER)))


static func _dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, {})
	return v if v is Dictionary else {}


static func _string_keys(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in src:
		out[String(k)] = src[k]
	return out
