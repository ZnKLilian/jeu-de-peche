class_name ControlsHint
extends PanelContainer
## Rappel des commandes en bas à gauche, affiché au début de la balade puis estompé.

var _label: Label
var _tween: Tween


func _ready() -> void:
	theme = UITheme.get_theme()
	add_theme_stylebox_override("panel", UITheme.box(Palette.get_default().panel, 18, 0.14, 16))
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	position += Vector2(32.0, -32.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UITheme.make_label("", 22)
	add_child(_label)
	visible = false


func show_hint(duration: float = 10.0) -> void:
	show_custom("%s : se déplacer    Maj : courir    Souris : regarder    V : vue 1re / 3e personne    %s : pêcher    %s : inspecter la canne    Tab : améliorations    C : Aquapédia    Échap : pause" \
		% [InputSetup.movement_label(), InputSetup.key_label(KEY_E), InputSetup.key_label(KEY_F)], duration)


func show_custom(text: String, duration: float = 10.0) -> void:
	_label.text = text
	visible = true
	modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.3)
	_tween.tween_interval(duration)
	_tween.tween_property(self, "modulate:a", 0.0, 0.8)
	_tween.tween_callback(func() -> void: visible = false)


func hide_hint() -> void:
	if _tween != null:
		_tween.kill()
	visible = false
