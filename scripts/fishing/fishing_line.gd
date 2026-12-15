class_name FishingLine
extends MeshInstance3D
## Ligne fine et légèrement détendue entre le scion et le bouchon (reconstruite chaque image).

@export var segments: int = 18
@export var radius: float = 0.009
@export var sag: float = 1.3

var from_node: Node3D
var to_node: Node3D
## Tension de 0 à 1 : la ligne se tend et vire au rouge près de la casse.
var tension: float = 0.0

## Couleur du fil au repos (change avec l'amélioration Ligne).
var color: Color = Palette.get_default().panel

var _material: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = LowPolyShapes.MATTE.duplicate() as StandardMaterial3D


func _process(_delta: float) -> void:
	if from_node == null or to_node == null:
		return
	var p0: Vector3 = from_node.global_position
	var p1: Vector3 = to_node.global_position
	var slack: float = sag * (1.0 - clampf(tension, 0.0, 1.0) * 0.95)
	var ctrl: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, -slack, 0.0)
	var pts: Array[Vector3] = []
	for i in segments + 1:
		var t: float = float(i) / float(segments)
		pts.append(p0.lerp(ctrl, t).lerp(ctrl.lerp(p1, t), t))
	var b := LowPolyMesh.new()
	var pal: Palette = Palette.get_default()
	var col: Color = color.lerp(pal.accent.darkened(0.1), smoothstep(0.72, 0.98, tension))
	var sides: int = 4
	var rings: Array[PackedVector3Array] = []
	for i in pts.size():
		var tangent: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)])
		var basis: Basis = LowPolyShapes.basis_from_y(tangent)
		var ring := PackedVector3Array()
		for s in sides:
			var a: float = TAU * float(s) / float(sides)
			ring.append(pts[i] + basis * Vector3(cos(a) * radius, 0.0, sin(a) * radius))
		rings.append(ring)
	for i in pts.size() - 1:
		var axis: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		for s in sides:
			var s2: int = (s + 1) % sides
			b.quad_c(rings[i][s], rings[i][s2], rings[i + 1][s2], rings[i + 1][s], col, axis)
	mesh = b.commit(_material)
