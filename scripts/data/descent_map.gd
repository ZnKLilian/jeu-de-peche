class_name DescentMap
extends Resource
## Le dessous d'une carte (l'étang ou la Rivière) : ses zones, de la surface vers le fond, et la tanière de son boss.
## Pour ajouter une zone : une ligne ici (resources/descent/), et son lieu sculpté (tools/descente/<lieu>.py).

@export var zone: StringName
@export var layers: Array[DescentLayer] = []
## Force du courant : ce qui flotte part vers la droite (0 à l'étang).
@export var flow: float = 0.0
## Palier où attend le boss quand l'offrande l'a appelé.
@export var boss_lair: int = 7

var _starts := PackedInt32Array()       ## premier palier de chaque zone, puis le fond


func _measure() -> void:
	var at: int = 0
	for l: DescentLayer in layers:
		_starts.append(at)
		at += l.span
	_starts.append(at)


## Premier palier de la zone `k` (au-delà de la dernière : le fond).
func start(k: int) -> int:
	if _starts.is_empty():
		_measure()
	return _starts[clampi(k, 0, _starts.size() - 1)]


## Zone où se trouve un palier (la dernière continue jusqu'au fond).
func layer_index(level: float) -> int:
	for k in range(layers.size() - 1, 0, -1):
		if level >= start(k):
			return k
	return 0


func layer_at(level: float) -> DescentLayer:
	return layers[layer_index(level)]


## Premier palier des profondeurs (0 : la carte n'en a pas).
func deep_start() -> int:
	for k in layers.size():
		if layers[k].deep:
			return start(k)
	return 0


## Palier le plus bas que l'on peut atteindre.
func bottom() -> int:
	return start(layers.size())


## Zones où vit une espèce, de la surface vers le fond.
func habitat(id: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	for l: DescentLayer in layers:
		if id in l.species:
			out.append(l.display_name)
	return out
