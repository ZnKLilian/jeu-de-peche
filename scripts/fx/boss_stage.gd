class_name BossStage
extends Node
## Mise en scène d'un boss qu'on remonte : les lampes de la rive faiblissent, les faisceaux de la silhouette se
## braquent sur l'eau, et l'eau rougit. `drive()` pour l'installer ; `release()` rend tout à la normale en douceur,
## puis le nœud disparaît.

## Intensité visée (1 : les lampes, 2 : les faisceaux, 3 : l'eau rougit).
const LEVELS: Array[float] = [0.0, 0.35, 0.65, 1.0]
const RISE: float = 0.35         ## montée par seconde : chaque changement se voit venir
const FALL: float = 0.5          ## retour au calme par seconde, une fois le boss sorti

var level: float = 0.0
var _target: float = 0.0
var _water: WaterSurface
var _beams: WatcherBeams
var _released: bool = false


static func spawn(parent: Node, water: WaterSurface) -> BossStage:
	var s := BossStage.new()
	s.name = "MiseEnSceneBoss"
	s._water = water
	parent.add_child(s)
	s._beams = s.get_tree().get_first_node_in_group(&"faisceaux") as WatcherBeams
	return s


## `phase` : 1 à 3 ; `at` : où se trouve le boss (les faisceaux s'y posent).
func drive(phase: int, at: Vector3) -> void:
	if _released:
		return
	_target = LEVELS[clampi(phase, 0, 3)]
	if _beams != null:
		_beams.focus_point = at


func release() -> void:
	_released = true
	_target = 0.0


func _process(delta: float) -> void:
	level = move_toward(level, _target, delta * (FALL if _released else RISE))
	_apply()
	if _released and level <= 0.0:
		queue_free()


func _exit_tree() -> void:
	level = 0.0
	_apply()


func _apply() -> void:
	# Avec « Réduire les flashs », les changements restent plus doux.
	var k: float = 0.6 if GameOptions.reduce_flashes else 1.0
	PondDecor.dread = level * k
	if _beams != null and is_instance_valid(_beams):
		_beams.focus = smoothstep(0.2, 0.6, level)
	if _water != null and is_instance_valid(_water):
		_water.set_blood(smoothstep(0.45, 1.0, level) * k * 0.8)
