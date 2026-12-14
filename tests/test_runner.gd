extends Node
## Tests headless :  godot --headless --path . res://tests/test_runner.tscn
## Grands nombres, formules (coûts, paliers, valeur), bourriche, ventes, objectifs, aller-retour de sauvegarde.

var _failures: int = 0
var _checks: int = 0
# Autoloads, récupérés dans l'arbre (leurs noms globaux ne sont pas connus d'un script lancé avec -s).
var GS: Node
var EM: Node
var SM: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	GS = get_tree().root.get_node_or_null(^"GameState")
	EM = get_tree().root.get_node_or_null(^"EconomyManager")
	SM = get_tree().root.get_node_or_null(^"SaveManager")
	if GS == null or EM == null or SM == null:
		printerr("Autoloads introuvables.")
		get_tree().quit(1)
		return
	_test_big_number()
	_test_upgrade_formulas()
	_test_catch_value()
	_test_creel_and_sale()
	_test_objectives()
	_test_save_roundtrip()
	print("\n%d vérifications, %d échec(s)." % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("ÉCHEC : ", what)


func _near(a: float, b: float, tol: float = 1e-6) -> bool:
	return absf(a - b) <= tol * maxf(1.0, absf(b))


func _test_big_number() -> void:
	var a := BigNumber.of(1234.0)
	_check(_near(a.m, 1.234) and a.e == 3, "BigNumber.of normalise")
	_check(_near(a.plus(BigNumber.of(766.0)).to_float(), 2000.0), "addition")
	_check(BigNumber.of(5.0).minus(BigNumber.of(9.0)).is_zero(), "soustraction bornée à zéro")
	_check(_near(BigNumber.of(2.5e20).times(4.0).to_float(), 1.0e21), "multiplication")
	_check(BigNumber.of(1.0e30).plus(BigNumber.of(1.0)).compare(BigNumber.of(1.0e30)) == 0, "addition négligeable")
	_check(BigNumber.of(999.0).format() == "999", "format < 1000")
	_check(BigNumber.of(1250.0).format() == "1,25 K", "format K : " + BigNumber.of(1250.0).format())
	_check(BigNumber.of(3.4e6).format() == "3,40 M", "format M")
	_check(BigNumber.of(7.0e9).format() == "7,00 B", "format B (milliard)")
	_check(BigNumber.of(1.0e12).format() == "1,00 T", "format T")
	_check(BigNumber.of(1.0e15).format() == "1,00 aa", "format aa")
	_check(BigNumber.of(1.0e18).format() == "1,00 ab", "format ab")
	_check(BigNumber.suffix(5 + 26) == "ba", "suffixe ba")
	_check(BigNumber.of(19999.0).format() == "19,9 K", "arrondi vers le bas")
	_check(BigNumber.from_parts(15.0, 2).compare(BigNumber.of(1500.0)) == 0, "from_parts normalise")
	_check(BigNumber.from_save([2.5, 7]).compare(BigNumber.of(2.5e7)) == 0, "lecture de sauvegarde")
	_check(BigNumber.of(10.0).ge(BigNumber.of(10.0)) and not BigNumber.of(9.0).ge(BigNumber.of(10.0)), "comparaison")


func _test_upgrade_formulas() -> void:
	var u := UpgradeData.new()
	u.base_cost = 10.0
	u.cost_growth = 1.15
	u.effect_per_level = 0.08
	_check(_near(u.cost_at(0).to_float(), 10.0), "coût niveau 0")
	_check(_near(u.cost_at(5).to_float(), 10.0 * pow(1.15, 5)), "coût = base × 1,15^niveau")
	var manual: float = 0.0
	for l in range(3, 13):
		manual += 10.0 * pow(1.15, l)
	_check(_near(u.cost_of(3, 10).to_float(), manual, 1e-9), "somme géométrique (x10)")
	_check(_near(u.effect_at(9), 0.72), "effet sans palier")
	_check(_near(u.effect_at(10), 0.72 + 0.16), "palier 10 : le niveau 10 compte double (non rétroactif)")
	_check(_near(u.effect_at(25), 0.08 * (9 + 2 * 15 + 4 * 1)), "palier 25")
	_check(_near(u.effect_at(100), 0.08 * (9 + 2 * 15 + 4 * 25 + 8 * 50 + 16 * 1)), "palier 100")
	var gold := BigNumber.of(1000.0)
	var n: int = u.max_affordable(4, gold)
	_check(gold.ge(u.cost_of(4, n)) and not gold.ge(u.cost_of(4, n + 1)), "achat max exact (%d niveaux)" % n)
	_check(u.max_affordable(0, BigNumber.of(9.0)) == 0, "achat max impossible")
	var cap := UpgradeData.new()
	cap.effect_per_level = 0.02
	cap.effect_cap = 0.9
	_check(_near(cap.effect_at(200), 0.9), "effet plafonné")


func _test_catch_value() -> void:
	GS.reset()
	var gardon: FishData = EM.species.get(&"gardon")
	_check(gardon != null, "espèces chargées depuis resources/fish")
	if gardon == null:
		return
	var smallest: BigNumber = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0)
	_check(_near(smallest.to_float(), 4.0), "plus petit gardon : 5 × 0,8 = 4")
	var big: BigNumber = EM.catch_value(gardon, gardon.size_max_cm, true, 2.0)
	_check(_near(big.to_float(), roundf(5.0 * 1.5 * 1.25 * 2.0)), "taille max, Parfait, combo ×2 (arrondi)")
	GS.upgrades[&"canne"] = 10
	var rod: BigNumber = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0)
	_check(_near(rod.to_float(), roundf(4.0 * (1.0 + 0.88))), "bonus de canne")
	var brochet: FishData = EM.species.get(&"brochet")
	_check(_near(EM.catch_value(brochet, brochet.size_min_cm, false, 1.0).to_float(), roundf(5.0 * 10.0 * 0.8 * 1.88)),
		"multiplicateur de rareté (Rare ×10)")
	GS.reset()


func _test_creel_and_sale() -> void:
	GS.reset()
	EM.playing = true
	var gardon: FishData = EM.species[&"gardon"]
	var cap: int = EM.creel_capacity()
	_check(cap == 10, "capacité de départ")
	for i in cap:
		_check(not EM.register_catch(gardon, 20.0, 0.1, false, 1, 1.0).is_empty(), "prise gardée")
	_check(EM.register_catch(gardon, 20.0, 0.1, false, 1, 1.0).is_empty(), "bourriche pleine : prise relâchée")
	_check(int(GS.stat("released")) == 1, "relâché compté")
	EM.set_favorite(int(GS.creel[0]["uid"]), true)
	var expected: BigNumber = EM.total_value(GS.creel)
	var got: BigNumber = EM.sell(GS.creel.duplicate())
	_check(got.compare(expected) == 0, "vente = somme des valeurs hors favoris")
	_check(GS.creel.size() == 1 and GS.creel[0]["fav"], "le favori reste dans la bourriche")
	_check(GS.gold.ge(got), "or crédité")
	GS.gold = BigNumber.of(10000.0)
	var bought: int = EM.buy(&"bourriche", 1)
	_check(bought == 1 and EM.creel_capacity() == cap + 2, "amélioration de bourriche")
	var before: BigNumber = GS.gold
	var n: int = EM.buy(&"canne", 0)
	_check(n > 1 and GS.gold.compare(before) < 0, "achat max")
	_check(not EM.can_buy(&"canne", 1) or GS.gold.ge(EM.purchase_cost(&"canne", 1)), "coût cohérent")
	EM.playing = false
	GS.reset()


func _test_objectives() -> void:
	GS.reset()
	EM.playing = true
	var first: Dictionary = EM.current_objectives()[0]
	_check(first["kind"] == "sits", "premier objectif : s'installer")
	GS.add_stat("sits")
	GS.add_stat("catches")
	EM.check_objectives()
	_check(int(GS.objective_index["secondes"]) == 2, "objectifs enchaînés")
	_check(Objectives.current("secondes", 99)["target"] > 0.0, "objectifs générés à l'infini")
	EM.playing = false
	GS.reset()


func _test_save_roundtrip() -> void:
	var dir: String = "user://tests_sauvegarde"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	SM.base_dir = dir
	GS.reset()
	GS.gold = BigNumber.from_parts(4.2, 27)
	GS.upgrades[&"canne"] = 12
	GS.records[&"perche"] = 31.5
	GS.caught[&"gardon"] = 7
	GS.creel.append({"uid": GS.new_uid(), "id": &"perche", "cm": 22.0, "kg": 0.2,
		"value": BigNumber.of(19.5), "perfect": true, "fav": true})
	GS.stats["catches"] = 7
	_check(SM.save_game(), "écriture de la sauvegarde")
	_check(SM.save_game(), "deuxième écriture (copie de secours)")
	var snapshot: String = JSON.stringify(GS.to_dict())
	GS.reset()
	_check(SM.load_game(), "lecture de la sauvegarde")
	var again: String = JSON.stringify(GS.to_dict())
	_check(again == snapshot, "aller-retour identique")
	if again != snapshot:
		print(snapshot, "\n", again)
	_check(GS.creel[0]["id"] == &"perche" and GS.creel[0]["fav"], "bourriche restaurée")
	# Fichier principal corrompu : la copie de secours prend le relais.
	var f := FileAccess.open(dir.path_join("sauvegarde.json"), FileAccess.WRITE)
	f.store_string("{ corrompu")
	f.close()
	GS.reset()
	_check(SM.load_game() and GS.upgrades.get(&"canne", 0) == 12, "secours en cas de corruption")
	# Export / import.
	var text: String = SM.export_text()
	GS.reset()
	_check(SM.import_text(text) and int(GS.caught.get(&"gardon", 0)) == 7, "export puis import")
	_check(not SM.import_text("n'importe quoi"), "import invalide refusé")
	# Horloge reculée.
	var future: Dictionary = GS.to_dict()
	future["saved_at"] = int(Time.get_unix_time_from_system()) + 3600
	SM.apply(future)
	_check(GS.clock_rewound, "horloge reculée détectée")
	_check(SM.parse(JSON.stringify({"version": 999})).is_empty(), "version inconnue refusée")
	for name: String in ["sauvegarde.json", "sauvegarde.bak", "sauvegarde.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	SM.base_dir = "user://"
	GS.reset()
