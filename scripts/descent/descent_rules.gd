class_name DescentRules
extends RefCounted
## Règles de la descente : chaque pression tire une issue ; le risque de casse monte avec la profondeur ; après
## FRENZY_AT descentes dans le même lancer, une frénésie sans casse. À la remontée, les yeux
## du Guetteur (EyeRules) donnent la chance, et la chance donne le rang du poisson. Fonctions pures, sans état.

enum Outcome { DOWN, DOUBLE, SNAG, UP, BREAK }

const NAMES: Array[String] = ["Descend", "Plonge ×2", "Accroche", "Remonte", "Casse"]
const METRES: int = 4          ## profondeur d'un palier
const FRENZY_AT: int = 10
## La frénésie s'arrête au bout de ce temps (s) ou de ce nombre de plongées : sans cette limite, elle menait au fond.
const FRENZY_TIME: float = 6.0
const FRENZY_DIVES: int = 6
## Départ d'un lancer parfait (paliers), et paliers sans casse du premier lancer de la run.
const PERFECT_LEVEL: int = 2
const SAFE_LEVEL: int = 4
## Casse : SNAP × palier ^ SNAP_POWER, plafonnée.
const SNAP: float = 0.012
const SNAP_POWER: float = 1.35
const SNAP_MAX: float = 0.42
## Les profondeurs (DescentLayer.deep) : casse à chaque tirage, sans puis avec la Ligne de crin noir.
const DEEP_SNAP: float = 0.8
const HAIR_SNAP: float = 0.28
## Risque de casse multiplié tant que le boss rôde.
const BOSS_RISK: float = 1.25
## Cote de chaque rang : « 1 sur N ».
const ODDS: Array[float] = [1.0, 4.0, 15.0, 35.0, 80.0, 270.0, 900.0, 2800.0, 9000.0, 20000.0, 45000.0, 100000.0, 220000.0,
	500000.0, 1000000.0]


## Ce que le matériel, les objets, les talents et le moment changent aux chances.
class Mods:
	extends RefCounted
	var line: float = 0.0       ## solidité : la casse est divisée par (1 + line)
	var plunge: float = 0.0     ## « Plonge ×2 » × (1 + plunge)
	var steady: float = 0.0     ## part de « Remonte » retirée
	var clean: float = 0.0      ## part de « Accroche » retirée
	var risk: float = 1.0       ## boss dans les parages
	var safe: int = 0           ## aucun risque de casse jusqu'à ce palier
	var deep: int = 0           ## premier palier des profondeurs (0 : aucune)
	var hair: bool = false      ## Ligne de crin noir : elle tient dans les profondeurs
	# Yeux du Guetteur (objets du marchand) :
	var tame: bool = false      ## Collyre : les accrocs ne baissent plus les yeux
	var twin: float = 0.0       ## Miroir : risque en plus, à chaque zone, d'un œil jumeau
	var needle: int = 0         ## Aiguille : valeur de l'œil de sang, qui en ferme alors deux


## Chances de chaque issue (somme 1), dans l'ordre d'Outcome. Ce qui est retiré à une issue va à « Descend ».
static func chances(level: int, frenzy: bool, mods: Mods = null) -> Array[float]:
	if frenzy:
		return [0.7, 0.3, 0.0, 0.0, 0.0]
	if mods == null:
		mods = Mods.new()
	var snap: float = 0.0
	if level > mods.safe:
		snap = minf(SNAP * pow(level, SNAP_POWER), SNAP_MAX) * mods.risk / (1.0 + mods.line)
	if mods.deep > 0 and level >= mods.deep:
		snap = HAIR_SNAP * mods.risk / (1.0 + mods.line) if mods.hair else DEEP_SNAP
	var rest: float = 1.0 - snap
	var twice: float = minf(0.13 * (1.0 + mods.plunge), 0.45)
	var up: float = 0.11 * (1.0 - mods.steady) if level > 0 else 0.0
	var snag: float = (0.12 if level > 0 else 0.23) * (1.0 - mods.clean)
	return [(1.0 - twice - up - snag) * rest, twice * rest, snag * rest, up * rest, snap]


static func draw(level: int, frenzy: bool, rng: RandomNumberGenerator, mods: Mods = null) -> Outcome:
	var r: float = rng.randf()
	var c: Array[float] = chances(level, frenzy, mods)
	for k in c.size():
		r -= c[k]
		if r < 0.0:
			return k as Outcome
	return Outcome.DOWN


## Rang (0 à 14, voir Rarities.ORDER) obtenu avec une chance `luck`.
static func rank(luck: float, rng: RandomNumberGenerator) -> int:
	var r: float = rng.randf()
	var best: int = 0
	for k in ODDS.size():
		if r < luck / ODDS[k]:
			best = k
	return best


## Chance d'une mutation : elle monte avec la chance de la remontée, donc avec la profondeur.
static func mutation_chance(luck: float) -> float:
	return minf(0.03 + 0.0015 * luck, 0.35)
