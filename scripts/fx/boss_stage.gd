class_name BossStage
extends Node
## Mise en scène du combat d'un boss, phase après phase (cahier des charges : « phases + mise en scène ») :
## phase 1, les lampes de l'étang faiblissent ; phase 2, les faisceaux de la silhouette se braquent sur le boss ;
## phase 3, l'eau rougit et ce qu'il porte s'éteint (bougies de la Vieille Mère, lanterne du Passeur).
## `drive()` à chaque image du combat ; `release()` rend tout à la normale en douceur, puis le nœud disparaît.

## Intensité visée selon la phase (1 à 3).
const LEVELS: Array[float] = [0.0, 0.35, 0.65, 1.0]
const RISE: float = 0.35         ## montée par seconde : chaque changement se voit venir
const FALL: float = 0.5          ## retour au calme par seconde, après le combat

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


## Bougies encore allumées en phase 3 : de toutes à aucune, au fil du dernier tiers du combat.
static func candles_lit(phase: int, progress: float) -> int:
	if phase < 3:
		return BossOrnament.COUNT
	var p3: float = clampf((progress - 2.0 / 3.0) * 3.0, 0.0, 1.0)
	return clampi(BossOrnament.COUNT - int(p3 * (BossOrnament.COUNT + 1)), 0, BossOrnament.COUNT)
