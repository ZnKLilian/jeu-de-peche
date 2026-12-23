class_name Mutations
extends RefCounted
## Mutations des poissons : nom, chance, multiplicateur de valeur et apparence.
## Permanentes : possibles à chaque prise, d'autant plus que la chance de la remontée est forte (DescentRules).
## De circonstance : seulement quand leur condition est active (météo et zones, plus tard).

## id → [nom, poids au tirage, multiplicateur, couleur d'étiquette, condition ("" = permanente)]
const TABLE := {
	&"dore": ["Doré", 0.015, 3.0, Color("#E3B23C"), ""],
	&"geant": ["Géant", 0.01, 2.0, Color("#B98A5E"), ""],
	&"albinos": ["Albinos", 0.003, 5.0, Color("#E9A7B4"), ""],
	&"phospho": ["Phosphorescent", 0.0015, 8.0, Color("#7FD9A8"), ""],
	&"cristal": ["Cristal", 0.0004, 20.0, Color("#8FC9E8"), ""],
	&"cosmique": ["Cosmique", 0.0001, 50.0, Color("#7A5FC0"), ""],
	&"gele": ["Gelé", 0.01, 4.0, Color("#A9D8EE"), "neige"],
	&"electrique": ["Électrique", 0.01, 6.0, Color("#E8D25A"), "orage"],
	&"volcanique": ["Volcanique", 0.01, 10.0, Color("#D9704C"), "volcan"],
	&"fantome": ["Fantôme", 0.01, 15.0, Color("#B8B8D0"), "brume"],
	&"prisme": ["Prisme", 0.01, 30.0, Color("#D49BD9"), "arc_en_ciel"],
}
## Les plus rares d'abord : c'est l'ordre de l'affichage.
const ORDER: Array[StringName] = [&"cosmique", &"cristal", &"phospho", &"albinos", &"dore", &"geant",
	&"prisme", &"fantome", &"volcanique", &"electrique", &"gele"]
## Mutations qui changent la robe du poisson.
const TINTED: Array[StringName] = [&"dore", &"albinos", &"phospho", &"cristal", &"cosmique"]
## Agrandissement des poissons géants (longueur réelle).
const GIANT_SIZE: float = 1.35


static func display_name(id: StringName) -> String:
	return TABLE[id][0] if TABLE.has(id) else String(id)


static func chance(id: StringName) -> float:
	return TABLE[id][1] if TABLE.has(id) else 0.0


static func multiplier_of(id: StringName) -> float:
	return TABLE[id][2] if TABLE.has(id) else 1.0


static func color(id: StringName) -> Color:
	return TABLE[id][3] if TABLE.has(id) else Color.WHITE


static func condition(id: StringName) -> String:
	return TABLE[id][4] if TABLE.has(id) else ""


## Multiplicateur de valeur : somme des mutations obtenues (Doré ×3 + Cristal ×20 = ×23), ×1 sans mutation.
static func multiplier(muts: Array) -> float:
	if muts.is_empty():
		return 1.0
	var sum: float = 0.0
	for m: Variant in muts:
		sum += multiplier_of(StringName(m))
	return sum


## Tire une mutation avec la probabilité `p` ; laquelle, selon leurs chances relatives (le Doré bien avant le
## Cosmique). `active_conditions` liste les circonstances en cours.
static func roll(rng: RandomNumberGenerator, p: float, active_conditions: Array = []) -> Array[StringName]:
	if rng.randf() >= p:
		return []
	var open: Array[StringName] = ORDER.filter(func(id: StringName) -> bool: return condition(id) == "" or condition(id) in active_conditions)
	var total: float = 0.0
	for id: StringName in open:
		total += chance(id)
	var r: float = rng.randf() * total
	for id: StringName in open:
		r -= chance(id)
		if r < 0.0:
			return [id]
	return [open[-1]]


static func label(muts: Array) -> String:
	var names: PackedStringArray = []
	for m: Variant in muts:
		names.append(display_name(StringName(m)))
	return " + ".join(names)


## Copie de l'espèce aux couleurs de la mutation (portrait 2D, et tons de la robe du modèle 3D).
static func looks(data: FishData, muts: Array) -> FishData:
	if muts.is_empty():
		return data
	var d: FishData = data.duplicate()
	for m: Variant in muts:
		match StringName(m):
			&"dore":
				d.color_back = Color("#C9922E")
				d.color_side = Color("#E8BE55")
				d.color_belly = Color("#F6E3A6")
				d.color_fin = Color("#D9A23A")
				d.color_pattern = Color("#B67E22")
			&"albinos":
				d.color_back = Color("#F3E6E4")
				d.color_side = Color("#FAF1EE")
				d.color_belly = Color("#FFF8F4")
				d.color_fin = Color("#F2B8BE")
				d.color_pattern = Color("#EBD3D0")
			&"phospho":
				d.color_back = Color("#3E8F74")
				d.color_side = Color("#8EE3B6")
				d.color_belly = Color("#D8FBE6")
				d.color_fin = Color("#B6F5D2")
				d.color_pattern = Color("#E6FFF0")
			&"cristal":
				d.color_back = Color("#9CCFE6")
				d.color_side = Color("#D2EEF8")
				d.color_belly = Color("#F2FBFF")
				d.color_fin = Color("#BFE4F4")
				d.color_pattern = Color("#FFFFFF")
			&"cosmique":
				d.color_back = Color("#1E1A3E")
				d.color_side = Color("#3A2F6E")
				d.color_belly = Color("#6E5FB0")
				d.color_fin = Color("#8E7AD9")
				d.color_pattern = Color("#F2ECFF")
				d.pattern = FishData.Pattern.STARS
	return d


## Matière des mutations : satinée, lumineuse, étoilée… (réglages de shaders/fish.gdshader).
static func finish(mat: ShaderMaterial, id: StringName) -> void:
	var looks_of: Dictionary = {
		&"dore": {&"metallic": 0.55, &"roughness": 0.34},
		&"albinos": {&"roughness": 0.5},
		&"phospho": {&"roughness": 0.7, &"glow_color": Color("#7FE8B0"), &"glow_energy": 0.6},
		&"cristal": {&"roughness": 0.14, &"metallic": 0.25, &"rim": 0.6, &"glow_color": Color("#BFE8FF"), &"glow_energy": 0.22},
		&"cosmique": {&"roughness": 0.5, &"glow_color": Color("#6B4FD0"), &"glow_energy": 0.35, &"stars": 1.0},
	}
	var values: Dictionary = looks_of.get(id, {})
	for k: StringName in values:
		mat.set_shader_parameter(k, values[k])
