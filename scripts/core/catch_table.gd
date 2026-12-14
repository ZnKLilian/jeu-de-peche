class_name CatchTable
extends RefCounted
## Tirage des raretés : chances de base, rangs verrouillés, Chance, triple pitié.
## Fonctions pures (sans état), testées sur 10 millions de tirages.
##
## 1. poids de base ; un rang verrouillé donne son poids au Commun ;
## 2. poids de Rare et au-dessus × (1 + chance), puis normalisation ;
## 3. pitié : si un compteur atteint son seuil, le tirage est restreint aux rangs ≥ ce seuil.

## Chances de base (en %).
const BASE := {
	&"commun": 60.0, &"peu_commun": 25.0, &"rare": 10.0, &"epique": 4.0, &"legendaire": 0.9,
	&"mythique": 0.09, &"ancestral": 0.009, &"celeste": 0.0009, &"primordial": 0.00009, &"secret": 0.00001,
}
## Prestige nécessaire pour débloquer un rang (les autres sont disponibles dès le départ).
const UNLOCK := {&"ancestral": 1, &"celeste": 3, &"primordial": 6, &"secret": 10}
## Triple pitié : rang garanti → nombre de prises sans l'obtenir.
const PITY := {&"legendaire": 150, &"mythique": 1500, &"ancestral": 15000}
## Ordre de priorité : la pitié la plus haute l'emporte.
const PITY_ORDER: Array[StringName] = [&"ancestral", &"mythique", &"legendaire"]
## Seuils de collection (Bronze, Argent, Or, Diamant) selon la rareté.
const RANK_THRESHOLDS := {
	&"commun": [1, 10, 50, 250], &"peu_commun": [1, 10, 50, 250], &"rare": [1, 10, 50, 250],
	&"epique": [1, 5, 25, 100], &"legendaire": [1, 5, 25, 100],
	&"mythique": [1, 3, 10, 30], &"ancestral": [1, 3, 10, 30],
	&"celeste": [1, 3, 5, 10], &"primordial": [1, 3, 5, 10], &"secret": [1, 3, 5, 10],
}
const RANK_NAMES: Array[String] = ["", "Bronze", "Argent", "Or", "Diamant"]
const RANK_COLORS: Array[Color] = [Color(0.6, 0.6, 0.6), Color("#C08457"), Color("#A9B2BC"), Color("#E3B23C"), Color("#8FD0E8")]


static func is_unlocked(rarity: StringName, prestige: int) -> bool:
	return prestige >= int(UNLOCK.get(rarity, 0))


## Poids normalisés (somme 1) de chaque rang, dans l'ordre de Rarities.ORDER.
static func weights(luck: float, prestige: int) -> Dictionary:
	var w: Dictionary = {}
	for r: StringName in Rarities.ORDER:
		w[r] = 0.0
	for r: StringName in Rarities.ORDER:
		var base: float = BASE[r]
		if is_unlocked(r, prestige):
			w[r] += base
		else:
			w[&"commun"] += base
	var boost: float = 1.0 + maxf(luck, 0.0)
	for r: StringName in Rarities.ORDER:
		if Rarities.rank(r) >= Rarities.rank(&"rare"):
			w[r] *= boost
	return _normalized(w)


## Rang plancher imposé par la pitié (&"" si aucun). `pity` : rang → prises depuis le dernier.
static func pity_floor(pity: Dictionary, prestige: int) -> StringName:
	for r: StringName in PITY_ORDER:
		if is_unlocked(r, prestige) and int(pity.get(r, 0)) + 1 >= int(PITY[r]):
			return r
	return &""


## Restreint le tirage aux rangs ≥ `floor_rank`, avec les mêmes proportions.
static func restrict(w: Dictionary, floor_rank: StringName) -> Dictionary:
	if floor_rank == &"":
		return w
	var out: Dictionary = {}
	for r: StringName in Rarities.ORDER:
		out[r] = w[r] if Rarities.rank(r) >= Rarities.rank(floor_rank) else 0.0
	return _normalized(out)


## Tire un rang avec un nombre uniforme `u` ∈ [0 ; 1[.
static func draw(w: Dictionary, u: float) -> StringName:
	return Rarities.ORDER[draw_index(cumulative(w), u)]


## Bornes cumulées des poids, dans l'ordre des rangs (pour de nombreux tirages avec la même table).
static func cumulative(w: Dictionary) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var acc: float = 0.0
	for r: StringName in Rarities.ORDER:
		acc += float(w.get(r, 0.0))
		out.append(acc)
	return out


## Index du rang tiré : premier rang dont la borne cumulée dépasse `u` (un rang de poids nul n'est jamais tiré).
static func draw_index(cum: PackedFloat64Array, u: float) -> int:
	var last: int = 0
	var prev: float = 0.0
	for i in cum.size():
		if cum[i] > prev:
			last = i
			if u < cum[i]:
				return i
		prev = cum[i]
	return last


## Compteurs de pitié après une prise de rang `rarity` : remis à zéro dès que le seuil est atteint.
## La jauge Ancestral ne compte qu'une fois ce rang débloqué.
static func next_pity(pity: Dictionary, rarity: StringName, prestige: int) -> Dictionary:
	var out: Dictionary = {}
	for r: StringName in PITY:
		if not is_unlocked(r, prestige):
			out[r] = 0
		elif Rarities.rank(rarity) >= Rarities.rank(r):
			out[r] = 0
		else:
			out[r] = int(pity.get(r, 0)) + 1
	return out


## Rang de collection (0 = non découvert, 1 = Bronze … 4 = Diamant).
static func collection_rank(rarity: StringName, count: int) -> int:
	var t: Array = RANK_THRESHOLDS.get(rarity, RANK_THRESHOLDS[&"commun"])
	var rank: int = 0
	for i in t.size():
		if count >= int(t[i]):
			rank = i + 1
	return rank


## Prises nécessaires pour le rang suivant (0 si Diamant).
static func next_rank_target(rarity: StringName, count: int) -> int:
	var t: Array = RANK_THRESHOLDS.get(rarity, RANK_THRESHOLDS[&"commun"])
	for v: Variant in t:
		if count < int(v):
			return int(v)
	return 0


## « 1 sur 167 » ou « 12,5 % ».
static func odds_text(p: float) -> String:
	if p <= 0.0:
		return "—"
	if p >= 0.1:
		return "%s %%" % FishingHUD.fr(p * 100.0, 1)
	var n: float = 1.0 / p
	if n < 1000.0:
		return "1 sur %d" % roundi(n)
	return "1 sur %s" % BigNumber.of(roundf(n)).format()


static func _normalized(w: Dictionary) -> Dictionary:
	var total: float = 0.0
	for r: StringName in w:
		total += w[r]
	if total <= 0.0:
		return w
	var out: Dictionary = {}
	for r: StringName in w:
		out[r] = w[r] / total
	return out
