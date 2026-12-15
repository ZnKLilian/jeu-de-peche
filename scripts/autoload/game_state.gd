extends Node
## État sérialisable de la partie : or, bourriche, améliorations, records et statistiques.
## Aucune règle de jeu ici (voir EconomyManager) : seulement les données et leur (dé)sérialisation.

const VERSION: int = 3

var gold: BigNumber = BigNumber.new()
## Or gagné depuis le début de la partie (ventes et objectifs) : servira au prestige.
var gold_earned: BigNumber = BigNumber.new()
## Prises gardées : { uid, id, cm, kg, value: BigNumber, perfect, fav, mut: Array[StringName] }.
var creel: Array[Dictionary] = []
## Niveaux des améliorations : identifiant → niveau.
var upgrades: Dictionary = {}
## Vivier des prises automatiques, regroupées par rareté : rang → { n: int, value: BigNumber }.
var tank: Dictionary = {}
## Raretés vendues toutes seules (une fois la vente automatique achetée) : rang → vrai.
var auto_sell: Dictionary = {}
## Records de taille : identifiant d'espèce → longueur (cm).
var records: Dictionary = {}
## Nombre de prises par espèce.
var caught: Dictionary = {}
## Pitié : rang garanti → prises depuis le dernier poisson de ce rang ou mieux (conservé au prestige).
var pity: Dictionary = {}
## Nombre de prestiges effectués (débloque les rangs Ancestral, Céleste…).
var prestige_count: int = 0
## Statistiques : prises, ventes, Parfaits, meilleur combo, installations, temps de jeu…
var stats: Dictionary = {}
## Avancement des trois objectifs : palier → index de l'objectif courant.
var objective_index: Dictionary = {}
## Horodatage (Unix) de la dernière sauvegarde, pour la garde contre l'horloge reculée.
var saved_at: int = 0
## Vrai si l'horloge système a reculé depuis la dernière sauvegarde (aucun gain hors ligne).
var clock_rewound: bool = false

var _next_uid: int = 1


func _ready() -> void:
	reset()


func reset() -> void:
	gold = BigNumber.new()
	gold_earned = BigNumber.new()
	creel.clear()
	tank.clear()
	auto_sell.clear()
	upgrades.clear()
	records.clear()
	caught.clear()
	pity = {&"legendaire": 0, &"mythique": 0, &"ancestral": 0}
	prestige_count = 0
	stats = {
		"catches": 0, "sold": 0, "perfects": 0, "best_combo": 0, "sits": 0,
		"upgrades_bought": 0, "released": 0, "play_time": 0.0,
	}
	objective_index = {"secondes": 0, "minutes": 0, "heures": 0}
	saved_at = 0
	clock_rewound = false
	_next_uid = 1


func stat(key: String) -> float:
	return float(stats.get(key, 0))


func add_stat(key: String, amount: float = 1.0) -> void:
	_set_stat(key, stat(key) + amount)


## Les compteurs restent entiers ; seul le temps de jeu est un nombre à virgule.
func _set_stat(key: String, v: float) -> void:
	stats[key] = v if key == "play_time" else roundi(v)


func tank_count() -> int:
	var n: int = 0
	for r: StringName in tank:
		n += int(tank[r]["n"])
	return n


func tank_value() -> BigNumber:
	var sum := BigNumber.new()
	for r: StringName in tank:
		sum = sum.plus(tank[r]["value"])
	return sum


func tank_add(rarity: StringName, count: int, value: BigNumber) -> void:
	if not tank.has(rarity):
		tank[rarity] = {"n": 0, "value": BigNumber.new()}
	var slot: Dictionary = tank[rarity]
	slot["n"] = int(slot["n"]) + count
	slot["value"] = (slot["value"] as BigNumber).plus(value)


func new_uid() -> int:
	_next_uid += 1
	return _next_uid - 1


func to_dict() -> Dictionary:
	var fish: Array = []
	for f: Dictionary in creel:
		fish.append({
			"uid": f["uid"], "id": String(f["id"]), "cm": f["cm"], "kg": f["kg"],
			"value": (f["value"] as BigNumber).to_save(), "perfect": f["perfect"], "fav": f["fav"],
			"mut": (f.get("mut", []) as Array).map(func(m: Variant) -> String: return String(m)),
		})
	var kept: Dictionary = {}
	for r: StringName in tank:
		kept[String(r)] = [int(tank[r]["n"]), (tank[r]["value"] as BigNumber).to_save()]
	return {
		"version": VERSION,
		"saved_at": saved_at,
		"gold": gold.to_save(),
		"gold_earned": gold_earned.to_save(),
		"creel": fish,
		"tank": kept,
		"auto_sell": _string_keys(auto_sell),
		"upgrades": _string_keys(upgrades),
		"records": _string_keys(records),
		"caught": _string_keys(caught),
		"pity": _string_keys(pity),
		"prestige_count": prestige_count,
		"stats": stats.duplicate(),
		"objectives": objective_index.duplicate(),
		"next_uid": _next_uid,
	}


## Charge un dictionnaire de sauvegarde (déjà migré à la version courante). Les champs absents gardent
## leur valeur par défaut, les valeurs aberrantes sont ignorées.
func from_dict(d: Dictionary) -> void:
	reset()
	saved_at = int(d.get("saved_at", 0))
	gold = BigNumber.from_save(d.get("gold", 0))
	gold_earned = BigNumber.from_save(d.get("gold_earned", 0))
	for raw: Variant in d.get("creel", []):
		if not raw is Dictionary:
			continue
		var f: Dictionary = raw
		creel.append({
			"uid": int(f.get("uid", 0)), "id": StringName(String(f.get("id", ""))),
			"cm": float(f.get("cm", 0.0)), "kg": float(f.get("kg", 0.0)),
			"value": BigNumber.from_save(f.get("value", 0)),
			"perfect": bool(f.get("perfect", false)), "fav": bool(f.get("fav", false)),
			"mut": _mutations_from(f.get("mut", [])),
		})
	var kept: Variant = d.get("tank", {})
	if kept is Dictionary:
		for k: Variant in kept:
			var slot: Variant = kept[k]
			if StringName(str(k)) in Rarities.ORDER and slot is Array and (slot as Array).size() == 2 and int(slot[0]) > 0:
				tank[StringName(str(k))] = {"n": int(slot[0]), "value": BigNumber.from_save(slot[1])}
	var wanted: Variant = d.get("auto_sell", {})
	if wanted is Dictionary:
		for k: Variant in wanted:
			if StringName(str(k)) in Rarities.ORDER:
				auto_sell[StringName(str(k))] = bool(wanted[k])
	for k: Variant in (d.get("upgrades", {}) as Dictionary):
		upgrades[StringName(str(k))] = maxi(int(d["upgrades"][k]), 0)
	for k: Variant in (d.get("records", {}) as Dictionary):
		records[StringName(str(k))] = float(d["records"][k])
	for k: Variant in (d.get("caught", {}) as Dictionary):
		caught[StringName(str(k))] = int(d["caught"][k])
	var p: Variant = d.get("pity", {})
	if p is Dictionary:
		for k: Variant in p:
			if pity.has(StringName(str(k))):
				pity[StringName(str(k))] = maxi(int(p[k]), 0)
	prestige_count = maxi(int(d.get("prestige_count", 0)), 0)
	var s: Variant = d.get("stats", {})
	if s is Dictionary:
		for k: Variant in s:
			if s[k] is float or s[k] is int:
				_set_stat(str(k), float(s[k]))
	var o: Variant = d.get("objectives", {})
	if o is Dictionary:
		for k: Variant in o:
			objective_index[str(k)] = maxi(int(o[k]), 0)
	_next_uid = maxi(int(d.get("next_uid", 1)), 1)
	for f: Dictionary in creel:
		_next_uid = maxi(_next_uid, int(f["uid"]) + 1)


static func _mutations_from(raw: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if raw is Array:
		for m: Variant in raw:
			if Mutations.TABLE.has(StringName(str(m))):
				out.append(StringName(str(m)))
	return out


static func _string_keys(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in src:
		out[String(k)] = src[k]
	return out
