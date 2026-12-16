class_name ChallengeData
extends Resource
## Défi du tableau du village : un exploit à réussir (voir Conditions), sans minuteur.
## Réussi une fois pour toutes ; il rapporte des perles et peut débloquer du contenu (un objet ou un pêcheur
## dont la condition est « defi:<id> »).

@export var id: StringName
@export var display_name: String
## Ce qu'il faut faire, en une phrase.
@export var description: String
@export var icon: StringName = &"target"
## Condition de réussite (syntaxe de Conditions).
@export var condition: String
## Perles gagnées en réussissant le défi.
@export var pearls: int = 3
@export var sort_order: int = 0
