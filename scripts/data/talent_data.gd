class_name TalentData
extends Resource
## Talent de l'arbre du village : un bonus permanent léger, payé en perles.
## L'arbre a trois branches (Pêcheur, Fortune, Marchand) de huit talents chacune, à débloquer dans l'ordre :
## un talent s'achète dès que le précédent de sa branche a au moins un niveau.
##
## Effets (`effect`, `amount` par niveau), lus par MetaManager.talent() :
## - perfect_cast : la zone du lancer parfait commence plus tôt (−amount sur le seuil de 90 %) ;
## - line : solidité contre la casse +amount ; plunge : plongées ×2 +amount ; steady : « Remonte » −amount ;
##   clean : « Accroche » −amount ;
## - extra_casts : +amount lancers à chaque manche ;
## - value : valeur des prises +amount ; luck : chance +amount ; mutation_chance : mutations +amount ;
## - size : les grosses prises sortent plus souvent (−amount sur le biais des tailles) ;
## - combo_max : plafond du combo +amount ;
## - discount : prix du marchand −amount ; start_gold : +amount pièces au départ de la run ;
## - free_reroll : relances gratuites par visite ; offer_count : objets proposés en plus ;
## - item_slots : emplacements d'objets en plus ;
## - perfect : valeur d'une prise après un lancer parfait +amount ;
##   run_miss : une fois par run, la première casse rend son lancer ;
## - mutant_value : valeur des poissons mutés +amount ; boss_pearls : perles en plus par boss vaincu ;
##   pearl_gain : perles de fin de run +amount ;
## - cast_discount : prix des lancers en plus −amount ; sell_bonus : part du prix rendue à la vente +amount.

enum Kind { PERCENT_UP, PERCENT_DOWN, FLAT }

const BRANCHES: Array[StringName] = [&"pecheur", &"fortune", &"marchand"]
const BRANCH_NAMES := {&"pecheur": "Pêcheur", &"fortune": "Fortune", &"marchand": "Marchand"}
const BRANCH_TEXTS := {
	&"pecheur": "Lancer et descente",
	&"fortune": "Valeur, chance et mutations",
	&"marchand": "Prix, emplacements et relances",
}

@export var id: StringName
@export var branch: StringName = &"pecheur"
## Place dans la branche (1 à 8).
@export var tier: int = 1
@export var display_name: String
## Phrase d'effet, avec %s pour le montant total (ex. « %s de valeur des prises »).
@export var effect_text: String
## Nom d'icône UIIcon.
@export var icon: StringName = &"star"
@export var effect: StringName
## Montant par niveau.
@export var amount: float = 0.0
@export var kind: Kind = Kind.PERCENT_UP
## Prix en perles de chaque niveau : sa taille est le niveau maximal.
@export var costs: PackedInt32Array = PackedInt32Array([5])


func max_level() -> int:
	return costs.size()


func is_maxed(level: int) -> bool:
	return level >= max_level()


## Prix du niveau suivant (0 si le talent est au maximum).
func cost(level: int) -> int:
	return costs[level] if level < costs.size() else 0


## Perles dépensées pour atteindre `level`.
func spent(level: int) -> int:
	var total: int = 0
	for i in mini(level, costs.size()):
		total += costs[i]
	return total


## Montant seul de l'effet total au niveau donné (ex. « +10 % », « +1 »).
func amount_text(level: int) -> String:
	var v: float = amount * level
	match kind:
		Kind.PERCENT_UP:
			return "+%s %%" % _num(v * 100.0)
		Kind.PERCENT_DOWN:
			return "−%s %%" % _num(v * 100.0)
	return "+%s" % _num(v)


## Texte de l'effet total au niveau donné (au moins le niveau 1, pour présenter un talent pas encore pris).
func describe(level: int) -> String:
	return effect_text % amount_text(maxi(level, 1)) if effect_text.contains("%s") else effect_text


static func _num(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return str(roundi(v))
	return ("%.1f" % v).replace(".", ",")
