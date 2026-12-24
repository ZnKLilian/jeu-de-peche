class_name ItemData
extends Resource
## Objet à effet vendu par le marchand de manche. Il reste jusqu'à la fin de la run (ou jusqu'à sa vente).
##
## Effets (`effect`, avec `amount`), lus par RunState.effect() :
## - luck : chance à la remontée (+amount) ;
## - common_value : Communs et Peu communs ×amount ;
## - rare_refund : chaque prise Rare ou mieux rend un lancer ;
## - perfect_depth : palier de départ d'un lancer parfait (au lieu de 2) ;
## - interest : en fin de manche, +amount de l'or en poche (au plus 20 % du quota) ;
## - mutant_value : poissons mutés ×amount ;
## - combo_step : le combo monte de amount par prise (au lieu de 0,05) ;
## - extra_casts : +amount lancers à chaque manche ;
## - miss_refund : la première casse de chaque manche rend son lancer ;
## - double_chance : probabilité qu'une prise compte deux fois ;
## - eye_tame : les accrocs ne baissent plus les yeux du Guetteur (EyeRules) ;
## - eye_twin : +amount de risque, à chaque zone, d'un œil jumeau ;
## - eye_blood : l'œil de sang vient plus souvent, vaut ×amount et ferme les deux yeux les plus faibles ;
## - deep_line : la ligne tient dans les profondeurs, sous la septième zone (DescentRules.HAIR_SNAP).

@export var id: StringName
@export var display_name: String
## Effet en une phrase, tel qu'il s'affiche chez le marchand.
@export_multiline var description: String
## Nom d'icône UIIcon.
@export var icon: StringName = &"star"
## Prix après la manche 1 ; il suit ensuite la hausse des quotas.
@export var price: float = 10.0
@export var effect: StringName
@export var amount: float = 0.0
## Condition de déblocage (syntaxe de Conditions ; vide : dans les tirages dès le début).
## Un objet verrouillé n'apparaît pas chez le marchand ; l'atelier du village montre comment l'obtenir.
@export var unlock: String = ""
@export var sort_order: int = 0
