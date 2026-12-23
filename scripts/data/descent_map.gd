class_name DescentMap
extends Resource
## Le dessous d'une carte (l'étang ou la Rivière) : ses zones, de la surface vers le fond, et la tanière de son boss.
## Pour ajouter une zone : une ligne ici (resources/descent/), et son décor dans le DescentSet de la carte.

@export var zone: StringName
@export var layers: Array[DescentLayer] = []
## Palier où attend le boss quand l'offrande l'a appelé.
@export var boss_lair: int = 7


## Zone où se trouve un palier (la dernière continue jusqu'au fond).
func layer_index(level: float) -> int:
	return clampi(int(level) / DescentRules.LAYER, 0, layers.size() - 1)


func layer_at(level: float) -> DescentLayer:
	return layers[layer_index(level)]


## Palier le plus bas que l'on peut atteindre : un cran après la dernière zone.
func bottom() -> int:
	return (layers.size() + 1) * DescentRules.LAYER


## Zones où vit une espèce, de la surface vers le fond.
func habitat(id: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	for l: DescentLayer in layers:
		if id in l.species:
			out.append(l.display_name)
	return out
