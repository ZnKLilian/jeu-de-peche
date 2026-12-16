class_name Mutations
extends RefCounted
## Mutations des poissons : nom, chance, multiplicateur de valeur et apparence.
## Permanentes : tirées à chaque prise. De circonstance : seulement quand leur condition est active
## (météo et zones, plus tard) : 1 % chacune.

## id → [nom, chance (0 à 1), multiplicateur, couleur d'étiquette, condition ("" = permanente)]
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
## Les plus rares d'abord : c'est l'ordre du tirage et de l'affichage.
const ORDER: Array[StringName] = [&"cosmique", &"cristal", &"phospho", &"albinos", &"dore", &"geant",
	&"prisme", &"fantome", &"volcanique", &"electrique", &"gele"]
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


## Tire jusqu'à `count` mutations différentes. `active_conditions` liste les circonstances en cours.
## Un seul nombre aléatoire par tentative : les chances s'empilent (3 % de mutation permanente au total).
## `boost` multiplie toutes les chances (talent Œil pour les écailles : 1,2 ou 1,4).
static func roll(rng: RandomNumberGenerator, count: int, active_conditions: Array = [], boost: float = 1.0) -> Array[StringName]:
	var out: Array[StringName] = []
	for attempt in count:
		var r: float = rng.randf() / maxf(boost, 0.01)
		for id: StringName in ORDER:
			var cond: String = condition(id)
			if cond != "" and not cond in active_conditions:
				continue
			r -= chance(id)
			if r < 0.0:
				if not id in out:
					out.append(id)
				break
	return out


static func label(muts: Array) -> String:
	var names: PackedStringArray = []
	for m: Variant in muts:
		names.append(display_name(StringName(m)))
	return " + ".join(names)


## Copie de l'espèce aux couleurs de la mutation (le modèle est généré à partir de ces couleurs).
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


## Matériau qui remplace le mat habituel (satiné, lumineux…), ou null.
static func material(muts: Array) -> Material:
	var mat: StandardMaterial3D = null
	for m: Variant in muts:
		var id := StringName(m)
		if not id in [&"dore", &"phospho", &"cristal", &"cosmique"]:
			continue
		mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		match id:
			&"dore":
				mat.metallic = 0.55
				mat.roughness = 0.42
			&"phospho":
				mat.roughness = 0.8
				mat.emission_enabled = true
				mat.emission = Color("#7FE8B0")
				mat.emission_energy_multiplier = 0.55
			&"cristal":
				mat.roughness = 0.18
				mat.metallic = 0.25
				mat.rim_enabled = true
				mat.rim = 0.6
				mat.emission_enabled = true
				mat.emission = Color("#BFE8FF")
				mat.emission_energy_multiplier = 0.2
			&"cosmique":
				mat.roughness = 0.6
				mat.emission_enabled = true
				mat.emission = Color("#6B4FD0")
				mat.emission_energy_multiplier = 0.35
	return mat
