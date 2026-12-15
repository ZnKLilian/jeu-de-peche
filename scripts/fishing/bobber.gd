class_name Bobber
extends Node3D
## Bouchon rouge et blanc qui flotte sur les vagues.

@export var size: float = 1.0

var water: WaterSurface
## Faux pendant que la ligne est ramenée : la position est alors pilotée de l'extérieur.
var floating: bool = true
var rest_position: Vector3
var line_anchor: Marker3D
## Décalage vertical ajouté au flottement (touches, plongée, combat).
var dip: float = 0.0
## Amplitude du frémissement juste avant la plongée.
var shake: float = 0.0

var _time: float = 0.0
var _tackle: MeshInstance3D
var _tackle_look := Vector2i(-1, -1)


func _ready() -> void:
	var pal: Palette = Palette.get_default()
	var b := LowPolyMesh.new()
	LowPolyShapes.lathe(b, PackedVector2Array([
		Vector2(0.0, -0.12), Vector2(0.07, -0.1), Vector2(0.105, -0.03), Vector2(0.1, 0.02),
		Vector2(0.075, 0.07), Vector2(0.025, 0.1), Vector2(0.0, 0.1)]), 8,
		PackedColorArray([pal.panel, pal.panel, pal.panel, pal.accent, pal.accent, pal.accent]),
		Transform3D.IDENTITY, null, 0.0)
	LowPolyShapes.limb(b, Vector3(0.0, 0.09, 0.0), Vector3(0.0, 0.3, 0.0), 0.014, 0.012, 5, pal.accent.darkened(0.1))
	var mi := LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))
	mi.scale = Vector3.ONE * size
	line_anchor = Marker3D.new()
	line_anchor.position = Vector3(0.0, 0.3 * size, 0.0)
	add_child(line_anchor)
	set_tackle(0, 0)


## Hameçon et appât sous le bouchon, selon les améliorations (allures 0 à 4).
func set_tackle(hook: int, bait: int) -> void:
	if _tackle_look == Vector2i(hook, bait):
		return
	_tackle_look = Vector2i(hook, bait)
	if _tackle == null:
		_tackle = MeshInstance3D.new()
		_tackle.scale = Vector3.ONE * size
		_tackle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_tackle)
	_tackle.mesh = GearLook.tackle(Palette.get_default(), hook, bait)


func _process(delta: float) -> void:
	_time += delta
	if water == null or not floating:
		return
	var h: float = water.height_at(rest_position)
	var jitter := Vector3(sin(_time * 53.0), sin(_time * 71.0) * 0.6, cos(_time * 61.0)) * shake
	position = Vector3(rest_position.x, h + 0.01 + sin(_time * 2.1) * 0.012 + dip, rest_position.z) + jitter
	rotation = Vector3(sin(_time * 1.3) * 0.06 + jitter.x * 4.0, 0.0, sin(_time * 1.7 + 1.0) * 0.06 + jitter.z * 4.0)
