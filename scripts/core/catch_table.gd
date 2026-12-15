class_name CatchTable
extends RefCounted
## Tirage des raretés : chances de base et Chance. Fonctions pures (sans état), testées sur 10 millions de tirages.
##
## 1. poids de base ;
## 2. poids de Rare et au-dessus × (1 + chance), puis normalisation.

## Chances de base (en %).
const BASE := {
	&"commun": 60.0, &"peu_commun": 25.0, &"rare": 10.0, &"epique": 4.0, &"legendaire": 0.9, &"mythique": 0.1,
}
## Seuils de collection (Bronze, Argent, Or, Diamant) selon la rareté.
const RANK_THRESHOLDS := {
	&"commun": [1, 10, 40, 150], &"peu_commun": [1, 10, 40, 150], &"rare": [1, 10, 40, 150],
	&"epique": [1, 4, 15, 50], &"legendaire": [1, 4, 15, 50],
	&"mythique": [1, 2, 5, 15],
}
const RANK_NAMES: Array[String] = ["", "Bronze", "Argent", "Or", "Diamant"]
const RANK_COLORS: Array[Color] = [Color(0.6, 0.6, 0.6), Color("#C08457"), Color("#A9B2BC"), Color("#E3B23C"), Color("#8FD0E8")]


## Poids normalisés (somme 1) de chaque rang, dans l'ordre de Rarities.ORDER.
static func weights(luck: float) -> Dictionary:
	var w: Dictionary = {}
	var boost: float = 1.0 + maxf(luck, 0.0)
	for r: StringName in Rarities.ORDER:
		w[r] = float(BASE[r]) * (boost if Rarities.rank(r) >= Rarities.rank(&"rare") else 1.0)
	return _normalized(w)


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
