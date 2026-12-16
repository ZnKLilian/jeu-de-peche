class_name Bobber
extends Node3D
## Bouchon rouge et blanc qui flotte sur les vagues, avec une antenne lumineuse pour la nuit :
## halo vert pâle qui respire doucement, doré et battant vite quand ça mord (`alert`).

const GLOW_SHADER: Shader = preload("res://shaders/bobber_glow.gdshader")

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
## Alerte de touche, de 0 (attente) à 1 (le poisson mord) : l'antenne s'emballe et vire au doré.
var alert: float = 0.0

var _time: float = 0.0
var _tackle: MeshInstance3D
var _tackle_look := Vector2i(-1, -1)
var _glow_mat: ShaderMaterial
var _tip_mat: StandardMaterial3D
var _light: OmniLight3D
var _alert_shown: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	var pal: Palette = Palette.get_default()
	var b := LowPolyMesh.new()
	LowPolyShapes.lathe(b, PackedVector2Array([
		Vector2(0.0, -0.12), Vector2(0.07, -0.1), Vector2(0.105, -0.03), Vector2(0.1, 0.02),
		Vector2(0.075, 0.07), Vector2(0.025, 0.1), Vector2(0.0, 0.1)]), 8,
		PackedColorArray([pal.panel, pal.panel, pal.panel, pal.accent, pal.accent, pal.accent]),
		Transform3D.IDENTITY, null, 0.0)
	LowPolyShapes.limb(b, Vector3(0.0, 0.09, 0.0), Vector3(0.0, 0.21, 0.0), 0.014, 0.013, 5, pal.accent.darkened(0.1))
	var mi := LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))
	mi.scale = Vector3.ONE * size
	_build_glow(pal)
	line_anchor = Marker3D.new()
	line_anchor.position = Vector3(0.0, 0.3 * size, 0.0)
	add_child(line_anchor)
	set_tackle(0, 0)


## Antenne lumineuse (sans ombre, sans éclairage), halo qui perce le brouillard et petite lumière sur l'eau.
func _build_glow(pal: Palette) -> void:
	_tip_mat = StandardMaterial3D.new()
	_tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tip_mat.vertex_color_use_as_albedo = true
	_tip_mat.albedo_color = pal.bobber_glow
	var t := LowPolyMesh.new()
	LowPolyShapes.limb(t, Vector3(0.0, 0.21, 0.0), Vector3(0.0, 0.31, 0.0), 0.017, 0.015, 6, Color.WHITE)
	var tip := LowPolyShapes.make_instance(self, t.commit(_tip_mat), Transform3D.IDENTITY, false)
	tip.scale = Vector3.ONE * size
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_glow_mat.set_shader_parameter("glow_color", pal.bobber_glow)
	_glow_mat.set_shader_parameter("alert_color", pal.bobber_alert)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.7) * size
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.material_override = _glow_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position = Vector3(0.0, 0.28 * size, 0.0)
	add_child(halo)
	_light = OmniLight3D.new()
	_light.light_color = pal.bobber_glow
	_light.light_energy = 0.4
	_light.omni_range = 1.4 * size
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 0.3 * size, 0.0)
	add_child(_light)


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
	_update_glow(delta)
	if water == null or not floating:
		return
	var h: float = water.height_at(rest_position)
	var jitter := Vector3(sin(_time * 53.0), sin(_time * 71.0) * 0.6, cos(_time * 61.0)) * shake
	position = Vector3(rest_position.x, h + 0.01 + sin(_time * 2.1) * 0.012 + dip, rest_position.z) + jitter
	rotation = Vector3(sin(_time * 1.3) * 0.06 + jitter.x * 4.0, 0.0, sin(_time * 1.7 + 1.0) * 0.06 + jitter.z * 4.0)


## Respiration lente en attente ; battement rapide et doré quand ça mord (adouci avec « Réduire les flashs »).
func _update_glow(delta: float) -> void:
	_alert_shown = move_toward(_alert_shown, alert, delta * (8.0 if alert > _alert_shown else 2.5))
	var calm: bool = GameOptions.reduce_flashes
	_phase += delta * lerpf(2.2, 2.6 if calm else 15.0, _alert_shown)
	var depth: float = lerpf(0.12, 0.08 if calm else 0.45, _alert_shown)
	var pulse: float = 1.0 - depth + depth * sin(_phase)
	var energy: float = lerpf(1.0, 1.9, _alert_shown)
	_glow_mat.set_shader_parameter("alert", _alert_shown)
	_glow_mat.set_shader_parameter("energy", energy)
	_glow_mat.set_shader_parameter("pulse", pulse)
	var pal: Palette = Palette.get_default()
	var col: Color = pal.bobber_glow.lerp(pal.bobber_alert, _alert_shown)
	_tip_mat.albedo_color = col
	_light.light_color = col
	_light.light_energy = 0.4 * energy * pulse

