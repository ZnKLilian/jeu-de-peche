class_name TalentData
extends Resource
## Talent de l'arbre du village, payé en perles et conservé d'une run à l'autre.
## Trois branches (Pêcheur, Fortune, Marchand) de huit talents chacune. Un talent se débloque quand
## le talent précédent de sa branche (rang `tier` − 1) a au moins un niveau.
##
## Effets (`effect`, montant total = `amount` × niveau), lus par EconomyManager.talent() :
## - wait : attente avant la touche, en moins ; hook : fenêtre de ferrage ; line : zone verte du combat ;
##   reel : vitesse de remontée ; lucky_cast : chance en plus sur un lancer parfait ;
##   perfect : bonus du ferrage Parfait (×1,25 + montant) ; combo : combo en plus par prise ;
##   run_miss : une fois par run, le premier échec rend son lancer ;
## - value : valeur des prises ; luck : chance sur les raretés ; cast_bonus : or par lancer non utilisé ;
##   mutation_chance : chances de mutation ; mutant_value : valeur des poissons mutés ;
##   collection : bonus de l'Aquapédia ; boss_pearls : perles par boss vaincu ; pearl_gain : perles de fin de run ;
## - start_gold : or au début de la run ; item_discount : prix des objets, en moins ;
##   upgrade_discount : prix des améliorations, en moins ; free_rerolls : relances gratuites par visite ;
##   cast_discount : prix des lancers en plus, en moins ; offer_count : objets proposés en plus ;
##   extra_casts : lancers en plus à chaque manche ; item_slots : emplacements d'objet en plus.

enum Kind { PERCENT_UP, PERCENT_DOWN, FLAT }

@export var id: StringName
## &"pecheur", &"fortune" ou &"marchand".
@export var branch: StringName
## Rang dans la branche (1 à 8) : il faut le talent du rang précédent pour l'acheter.
@export var tier: int = 1
@export var display_name: String
## Effet total, avec %s pour le montant (ex. « %s de valeur des prises ») ; sans %s, la phrase telle quelle.
@export var effect_text: String
## Nom d'icône UIIcon.
@export var icon: StringName = &"star"
@export var effect: StringName
## Montant ajouté par niveau.
@export var amount: float = 0.0
@export var kind: Kind = Kind.PERCENT_UP
@export var max_level: int = 1
## Prix en perles du premier niveau, puis + `cost_step` à chaque niveau.
@export var cost: int = 2
@export var cost_step: int = 1


func effect_at(level: int) -> float:
	return amount * float(clampi(level, 0, max_level))


## Prix du niveau suivant quand le talent est au niveau `level`.
func cost_at(level: int) -> int:
	return cost + cost_step * maxi(level, 0)


func is_maxed(level: int) -> bool:
	return level >= max_level


## Texte de l'effet total au niveau donné (ex. « +8 % de valeur des prises »).
func describe(level: int) -> String:
	if not "%s" in effect_text:
		return effect_text
	return effect_text % amount_text(level)


## Montant seul de l'effet total (ex. « +8 % »).
func amount_text(level: int) -> String:
	var v: float = effect_at(level)
	match kind:
		Kind.PERCENT_UP:
			return "+%s %%" % _num(v * 100.0)
		Kind.PERCENT_DOWN:
			return "−%s %%" % _num(v * 100.0)
	return "+%s" % _num(v)


static func _num(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return str(roundi(v))
	return ("%.1f" % v).replace(".", ",")
