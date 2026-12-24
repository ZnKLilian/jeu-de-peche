class_name CatchTable
extends RefCounted
## Rangs de collection de l'Aquapédia. Fonctions pures (sans état).

## Seuils de collection (Bronze, Argent, Or, Diamant) selon la rareté.
const RANK_THRESHOLDS := {
	&"commun": [1, 10, 40, 150], &"peu_commun": [1, 10, 40, 150], &"rare": [1, 10, 40, 150],
	&"precieux": [1, 10, 40, 150], &"epique": [1, 4, 15, 50], &"fabuleux": [1, 4, 15, 50], &"legendaire": [1, 4, 15, 50],
	&"ancestral": [1, 3, 10, 30], &"mythique": [1, 2, 5, 15], &"englouti": [1, 2, 5, 15], &"maudit": [1, 2, 5, 15],
	&"spectral": [1, 2, 4, 10], &"abyssal": [1, 2, 4, 10], &"innommable": [1, 2, 3, 6],
}
const RANK_NAMES: Array[String] = ["", "Bronze", "Argent", "Or", "Diamant"]
const RANK_COLORS: Array[Color] = [Color(0.6, 0.6, 0.6), Color("#C08457"), Color("#A9B2BC"), Color("#E3B23C"), Color("#8FD0E8")]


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
