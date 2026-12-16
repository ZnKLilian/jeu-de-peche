extends Node
## État sérialisable de la partie : or, améliorations, perles, talents, records et statistiques.
## Aucune règle de jeu ici (voir EconomyManager) : seulement les données et leur (dé)sérialisation.

## Version du fichier. La 4 est la première du rogue-lite : les sauvegardes plus anciennes sont ignorées.
const VERSION: int = 4
const FIRST_VERSION: int = 4

var gold: BigNumber = BigNumber.new()
## Or gagné depuis le début de la partie (prises et objectifs).
var gold_earned: BigNumber = BigNumber.new()
## Niveaux des améliorations : identifiant → niveau.
var upgrades: Dictionary = {}
## Records de taille : identifiant d'espèce → longueur (cm).
var records: Dictionary = {}
## Nombre de prises par espèce.
var caught: Dictionary = {}
## Statistiques : prises, Parfaits, meilleur combo, installations, temps de jeu…
var stats: Dictionary = {}
## Perles : la monnaie du village, gagnée en fin de run et conservée.
var pearls: int = 0
## Niveaux des talents de l'arbre du village : identifiant → niveau.
var talents: Dictionary = {}
## Avancement des trois objectifs : palier → index de l'objectif courant.
var objective_index: Dictionary = {}


func _ready() -> void:
	reset()


func reset() -> void:
	gold = BigNumber.new()
	gold_earned = BigNumber.new()
	upgrades.clear()
	pearls = 0
	talents.clear()
	records.clear()
	caught.clear()
	stats = {
		"catches": 0, "perfects": 0, "best_combo": 0, "sits": 0,
		"upgrades_bought": 0, "play_time": 0.0,
	}
	objective_index = {"secondes": 0, "minutes": 0, "heures": 0}


func stat(key: String) -> float:
	return float(stats.get(key, 0))


func add_stat(key: String, amount: float = 1.0) -> void:
	_set_stat(key, stat(key) + amount)


## Les compteurs restent entiers ; seul le temps de jeu est un nombre à virgule.
func _set_stat(key: String, v: float) -> void:
	stats[key] = v if key == "play_time" else roundi(v)


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"gold": gold.to_save(),
		"gold_earned": gold_earned.to_save(),
		"upgrades": _string_keys(upgrades),
		"pearls": pearls,
		"talents": _string_keys(talents),
		"records": _string_keys(records),
		"caught": _string_keys(caught),
		"stats": stats.duplicate(),
		"objectives": objective_index.duplicate(),
	}


## Charge un dictionnaire de sauvegarde (déjà migré à la version courante). Les champs absents gardent
## leur valeur par défaut, les valeurs aberrantes sont ignorées.
func from_dict(d: Dictionary) -> void:
	reset()
	gold = BigNumber.from_save(d.get("gold", 0))
	gold_earned = BigNumber.from_save(d.get("gold_earned", 0))
	for k: Variant in _dict(d, "upgrades"):
		upgrades[StringName(str(k))] = maxi(int(d["upgrades"][k]), 0)
	pearls = maxi(int(d.get("pearls", 0)), 0)
	for k: Variant in _dict(d, "talents"):
		talents[StringName(str(k))] = maxi(int(d["talents"][k]), 0)
	for k: Variant in _dict(d, "records"):
		records[StringName(str(k))] = float(d["records"][k])
	for k: Variant in _dict(d, "caught"):
		caught[StringName(str(k))] = int(d["caught"][k])
	var s: Dictionary = _dict(d, "stats")
	for k: Variant in s:
		if s[k] is float or s[k] is int:
			_set_stat(str(k), float(s[k]))
	var o: Dictionary = _dict(d, "objectives")
	for k: Variant in o:
		objective_index[str(k)] = maxi(int(o[k]), 0)


static func _dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, {})
	return v if v is Dictionary else {}


static func _string_keys(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in src:
		out[String(k)] = src[k]
	return out
