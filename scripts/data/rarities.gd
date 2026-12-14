class_name Rarities
extends RefCounted
## Présentation des raretés (nom, couleur, symbole), telles que définies dans le cahier des charges.
## Les chances de tirage et la pitié arriveront avec l'étape « raretés et collection ».

const TABLE := {
	&"commun": ["Commun", Color("#9AA0A6"), "●"],
	&"peu_commun": ["Peu commun", Color("#7FB069"), "▲"],
	&"rare": ["Rare", Color("#5B8FD9"), "◆"],
	&"epique": ["Épique", Color("#9B72CF"), "★"],
	&"legendaire": ["Légendaire", Color("#E3B23C"), "♛"],
	&"mythique": ["Mythique", Color("#D9594C"), "✦"],
	&"ancestral": ["Ancestral", Color("#B9783F"), "⬢"],
	&"celeste": ["Céleste", Color("#8FD0E8"), "☾"],
	&"primordial": ["Primordial", Color("#2FA89A"), "◎"],
	&"secret": ["Secret", Color("#E8B4D8"), "?"],
}
## Multiplicateur de valeur de chaque rang.
const VALUE := {
	&"commun": 1.0, &"peu_commun": 3.0, &"rare": 10.0, &"epique": 40.0, &"legendaire": 200.0,
	&"mythique": 1500.0, &"ancestral": 8000.0, &"celeste": 50000.0, &"primordial": 400000.0, &"secret": 5000000.0,
}
## Ordre des rangs, du plus courant au plus rare.
const ORDER: Array[StringName] = [&"commun", &"peu_commun", &"rare", &"epique", &"legendaire",
	&"mythique", &"ancestral", &"celeste", &"primordial", &"secret"]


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
