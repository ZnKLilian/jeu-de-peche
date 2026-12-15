class_name UpgradeData
extends Resource
## Amélioration achetable : coût = base × croissance^niveau.
## Effet avec paliers non rétroactifs : effet(n) = effet_par_niveau × Σ_{l=1..n} 2^P(l),
## où P(l) est le nombre de paliers (10, 25, 50, 100) atteints au niveau l.

## RATE : prises automatiques (effet / `interval` = prises par seconde). UNLOCK : achat unique qui débloque une fonction.
enum Kind { PERCENT_UP, PERCENT_DOWN, FLAT, RATE, UNLOCK }

const MILESTONES: Array[int] = [10, 25, 50, 100]

@export var id: StringName
@export var display_name: String
## Phrase d'effet, avec %s pour la valeur (ex. « %s de valeur des prises »).
@export var effect_text: String
@export var icon: String = "●"
@export var base_cost: float = 10.0
@export var cost_growth: float = 1.15
@export var effect_per_level: float = 0.08
@export var kind: Kind = Kind.PERCENT_UP
## Plafond de l'effet total (0 = aucun). Les réductions de durée sont plafonnées.
@export var effect_cap: float = 0.0
@export var max_level: int = 0
## Faux pour une amélioration sans paliers (la Chance, pour ne pas écraser la table des raretés).
@export var has_milestones: bool = true
@export var sort_order: int = 0
## Aides automatiques : durée (s) d'une prise au niveau 1 (0 = ce n'est pas une aide).
@export var interval: float = 0.0
## Achat à posséder avant que celui-ci apparaisse dans la boutique (vide = aucun).
@export var requires: StringName = &""


func effect_at(level: int) -> float:
	var total: float = 0.0
	if not has_milestones:
		total = float(maxi(level, 0))
	elif level > 0:
		# Somme par tranches entre paliers, sans boucle sur chaque niveau.
		var bounds: Array[int] = [0]
		bounds.append_array(MILESTONES)
		for k in bounds.size():
			var lo: int = bounds[k] if k == 0 else bounds[k] - 1  # le niveau du palier compte double
			var hi: int = level if k == bounds.size() - 1 else mini(level, bounds[k + 1] - 1)
			if hi > lo:
				total += float(hi - lo) * pow(2.0, k)
	total *= effect_per_level
	if effect_cap > 0.0:
		total = minf(total, effect_cap)
	return total


func cost_at(level: int) -> BigNumber:
	return BigNumber.of(base_cost).times(pow(cost_growth, level))


## Coût de `count` niveaux achetés à partir de `level` (somme géométrique directe).
func cost_of(level: int, count: int) -> BigNumber:
	if count <= 0:
		return BigNumber.new()
	var g: float = cost_growth
	return cost_at(level).times((pow(g, count) - 1.0) / (g - 1.0))


## Plus grand nombre de niveaux achetables avec `gold` (≥ 0), borné par le niveau maximal.
func max_affordable(level: int, gold: BigNumber) -> int:
	var first: BigNumber = cost_at(level)
	if not gold.ge(first):
		return 0
	var g: float = cost_growth
	var r: float = gold.ratio(first)
	var n: int = floori(log(r * (g - 1.0) + 1.0) / log(g) + 1e-9)
	while n > 1 and not gold.ge(cost_of(level, n)):
		n -= 1
	return mini(n, remaining(level))


func remaining(level: int) -> int:
	return 1 << 30 if max_level <= 0 else maxi(max_level - level, 0)


func is_milestone(level: int) -> bool:
	return has_milestones and level in MILESTONES


func is_maxed(level: int) -> bool:
	return max_level > 0 and level >= max_level


## Texte de l'effet total au niveau donné (ex. « +24 % de valeur des prises »).
func describe(level: int) -> String:
	return effect_text % amount_text(level)


## Montant seul de l'effet total (ex. « +24 % »).
func amount_text(level: int) -> String:
	var v: float = effect_at(level)
	match kind:
		Kind.PERCENT_UP:
			return "+%s %%" % _num(v * 100.0)
		Kind.PERCENT_DOWN:
			return "−%s %%" % _num(v * 100.0)
		Kind.RATE:
			var rate: float = v / maxf(interval, 0.001)
			if rate <= 0.0:
				return "0"
			return "1 / %s s" % _num(1.0 / rate) if rate < 1.0 else "%s / s" % _num(rate)
		Kind.UNLOCK:
			return "Acquis" if level > 0 else "Achat unique"
	return "+%s" % _num(v)


## Ce que l'effet modifie (ex. « de valeur des prises »).
func effect_subject() -> String:
	return effect_text.replace("%s", "").strip_edges()


static func _num(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return str(roundi(v))
	return ("%.1f" % v).replace(".", ",")
