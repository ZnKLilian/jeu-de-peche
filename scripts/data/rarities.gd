class_name Rarities
extends RefCounted
## Les quinze raretés d'une prise, du Commun au Guetteur : nom, couleur, symbole, valeur. À la remontée, chacune a sa cote
## (DescentRules.ODDS) et sa chose arrachée au fond (HaulTreasures). Une espèce a une rareté de naissance ; la chance peut
## la remonter plus rare, jamais moins.

const TABLE := {
	&"commun": ["Commun", Color("#9AA0A6"), "●"],
	&"peu_commun": ["Peu commun", Color("#7FB069"), "▲"],
	&"rare": ["Rare", Color("#5B8FD9"), "◆"],
	&"precieux": ["Précieux", Color("#4FB8B0"), "◈"],
	&"epique": ["Épique", Color("#9B72CF"), "★"],
	&"fabuleux": ["Fabuleux", Color("#D877B4"), "✶"],
	&"legendaire": ["Légendaire", Color("#E3B23C"), "♛"],
	&"ancestral": ["Ancestral", Color("#D07F3E"), "⬢"],
	&"mythique": ["Mythique", Color("#D9594C"), "✦"],
	&"englouti": ["Englouti", Color("#3F9FD8"), "≈"],
	&"maudit": ["Maudit", Color("#A8C93A"), "▼"],
	&"spectral": ["Spectral", Color("#BFE8E4"), "☾"],
	&"abyssal": ["Abyssal", Color("#5A5FE0"), "◎"],
	&"innommable": ["Innommable", Color("#EFE6D2"), "?"],
	&"guetteur": ["Du Guetteur", Color("#FF2E1F"), "✹"],
}
## Multiplicateur de valeur de chaque rang.
const VALUE := {
	&"commun": 1.0, &"peu_commun": 3.0, &"rare": 8.0, &"precieux": 14.0, &"epique": 25.0, &"fabuleux": 38.0,
	&"legendaire": 60.0, &"ancestral": 100.0, &"mythique": 180.0, &"englouti": 300.0, &"maudit": 500.0,
	&"spectral": 850.0, &"abyssal": 1500.0, &"innommable": 2800.0, &"guetteur": 12000.0,
}
## Ordre des rangs, du plus courant au plus rare.
const ORDER: Array[StringName] = [&"commun", &"peu_commun", &"rare", &"precieux", &"epique", &"fabuleux", &"legendaire",
	&"ancestral", &"mythique", &"englouti", &"maudit", &"spectral", &"abyssal", &"innommable", &"guetteur"]


static func display_name(id: StringName) -> String:
	return TABLE.get(id, TABLE[&"commun"])[0]


static func color(id: StringName) -> Color:
	return TABLE.get(id, TABLE[&"commun"])[1]


static func symbol(id: StringName) -> String:
	return TABLE.get(id, TABLE[&"commun"])[2]


static func rank(id: StringName) -> int:
	return maxi(ORDER.find(id), 0)


static func value_multiplier(id: StringName) -> float:
	return VALUE.get(id, 1.0)


## La plus rare des deux.
static func best(a: StringName, b: StringName) -> StringName:
	return a if rank(a) >= rank(b) else b
