class_name FisherData
extends Resource
## Pêcheur de départ, choisi à la cabane du village avant une run : un trait (bonus et contrepartie),
## un objet de départ facultatif, et une condition de déblocage (voir Conditions).

@export var id: StringName
@export var display_name: String
## Surnom court affiché sous le nom (ex. « Équilibré »).
@export var title: String
## Trait en une ou deux phrases, tel qu'il s'affiche à la cabane.
@export_multiline var description: String
## Nom d'icône UIIcon et couleur du médaillon.
@export var icon: StringName = &"helper"
@export var color: Color = Color("#3E8A9C")
## Objet offert au départ de la run (&"" : aucun). Il occupe un emplacement et se revend 0.
@export var start_item: StringName = &""
## Lancers en plus (ou en moins) à chaque manche.
@export var extra_casts: int = 0
## Multiplicateur des quotas (1,15 = quotas +15 %).
@export var quota_factor: float = 1.0
## Or en poche au départ de la run.
@export var start_gold: float = 0.0
## Condition de déblocage (vide : disponible dès le début).
@export var unlock: String = ""
@export var sort_order: int = 0
