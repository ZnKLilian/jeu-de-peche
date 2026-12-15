class_name Objectives
extends RefCounted
## Trois objectifs toujours visibles : un de quelques secondes, un de quelques minutes, un de quelques heures.
## Les premiers objectifs « secondes » servent de tutoriel (s'installer, pêcher, aller vendre, améliorer).
## Une fois une liste épuisée, des objectifs sont générés à l'infini, de plus en plus grands.
##
## Types : "sits", "catches", "sold", "upgrades_bought", "perfects", "best_combo" (statistiques),
## "species:<id>" (prises d'une espèce), "earned" (or gagné), "level:<id>" (niveau d'une amélioration),
## "tank_sold" (poissons du vivier vendus), "all_levels" (plus petit niveau parmi les améliorations de matériel), "discovered" (espèces découvertes),
## "epics" (prises Épiques ou mieux), "mutations" (prises mutantes), "collection" (rangs d'Aquapédia cumulés).

const TIERS: Array[String] = ["secondes", "minutes", "heures"]
const TIER_LABELS := {"secondes": "Maintenant", "minutes": "Bientôt", "heures": "Plus tard"}

const LISTS := {
	"secondes": [
		["Installe-toi au bout du ponton", "sits", 1, 0],
		["Attrape ton premier poisson", "catches", 1, 0],
		["Vends ta prise au comptoir", "sold", 1, 5],
		["Achète une amélioration", "upgrades_bought", 1, 10],
		["Réussis un ferrage Parfait", "perfects", 1, 15],
		["Pêche une perche", "species:perche", 1, 20],
		["Enchaîne 5 prises sans en rater", "best_combo", 5, 30],
	],
	"minutes": [
		["Gagne 100 pièces d'or", "earned", 100, 25],
		["Canne au niveau 5", "level:canne", 5, 50],
		["Découvre 5 espèces (touche C : Aquapédia)", "discovered", 5, 60],
		["Pêche un brochet", "species:brochet", 1, 75],
		["Bourriche au niveau 3", "level:bourriche", 3, 100],
		["Engage un pêcheur (boutique, onglet Flotte)", "level:pecheur", 1, 150],
		["Gagne 1 500 pièces d'or", "earned", 1500, 200],
		["Pêche un poisson Épique ou mieux", "epics", 1, 300],
		["Enchaîne 10 prises sans en rater", "best_combo", 10, 250],
		["Vends 40 poissons du vivier", "tank_sold", 40, 1500],
		["Pose une nasse dans l'étang", "level:nasse", 1, 10000],
	],
	"heures": [
		["Canne au niveau 10 (effet doublé)", "level:canne", 10, 500],
		["Gagne 25 000 pièces d'or", "earned", 25000, 2500],
		["Découvre 10 espèces de l'étang", "discovered", 10, 3000],
		["Pêche un poisson mutant", "mutations", 1, 4000],
		["Tout le matériel au niveau 10", "all_levels", 10, 5000],
		["Cumule 30 rangs dans l'Aquapédia", "collection", 30, 15000],
		["Combo maximal : 20 prises d'affilée", "best_combo", 20, 7500],
		["Gagne 250 000 pièces d'or", "earned", 250000, 25000],
		["Canne au niveau 25", "level:canne", 25, 50000],
		["Mets un bateau à l'eau", "level:bateau", 1, 500000],
		["Fais voler un drone au-dessus de l'étang", "level:drone", 1, 25000000],
	],
}


## Objectif courant d'un palier : { text, kind, target, reward }.
static func current(tier: String, index: int) -> Dictionary:
	var list: Array = LISTS[tier]
	if index < list.size():
		var o: Array = list[index]
		return {"text": o[0], "kind": o[1], "target": float(o[2]), "reward": float(o[3])}
	var k: int = index - list.size()
	match tier:
		"secondes":
			var n: int = 15 + 15 * k
			if k % 2 == 0:
				return {"text": "Attrape %d poissons au total" % n, "kind": "catches", "target": float(n), "reward": 25.0 + 15.0 * k}
			return {"text": "Vends %d poissons au total" % n, "kind": "sold", "target": float(n), "reward": 25.0 + 15.0 * k}
		"minutes":
			var g: float = 5000.0 * pow(3.0, k)
			return {"text": "Gagne %s pièces d'or" % BigNumber.of(g).format(), "kind": "earned", "target": g, "reward": g * 0.1}
		_:
			var h: float = 1.0e6 * pow(5.0, k)
			return {"text": "Gagne %s pièces d'or" % BigNumber.of(h).format(), "kind": "earned", "target": h, "reward": h * 0.1}


## Valeur actuelle mesurée pour un type d'objectif.
static func measure(kind: String) -> float:
	if kind.begins_with("species:"):
		return float(GameState.caught.get(StringName(kind.trim_prefix("species:")), 0))
	if kind.begins_with("level:"):
		return float(GameState.upgrades.get(StringName(kind.trim_prefix("level:")), 0))
	match kind:
		"discovered":
			var n: int = 0
			for id: StringName in GameState.caught:
				if int(GameState.caught[id]) > 0:
					n += 1
			return float(n)
		"collection":
			return float(EconomyManager.collection_points())
		"earned":
			return GameState.gold_earned.to_float()
		"all_levels":
			var lowest: int = 1 << 30
			for u: UpgradeData in EconomyManager.upgrades:
				lowest = mini(lowest, int(GameState.upgrades.get(u.id, 0)))
			return float(lowest) if not EconomyManager.upgrades.is_empty() else 0.0
	return GameState.stat(kind)


static func progress_text(o: Dictionary) -> String:
	var cur: float = minf(measure(o["kind"]), o["target"])
	if o["kind"] == "earned":
		return "%s / %s" % [BigNumber.of(cur).format(), BigNumber.of(o["target"]).format()]
	return "%d / %d" % [int(cur), int(o["target"])]
