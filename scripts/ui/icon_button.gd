class_name IconButton
extends Button
## Bouton du thème avec une icône dessinée devant son texte ; tous deux prennent la couleur de l'état du bouton.

var icon_node: UIIcon
var label: Label
var _content: HBoxContainer


func setup(icon_name: StringName, text_value: String, icon_size: int = 24, font_size: int = 22) -> void:
	text = ""
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_content = HBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_content)
	if icon_name != &"":
		icon_node = UIIcon.make(icon_name, icon_size, Color.WHITE)
		_content.add_child(icon_node)
	label = UITheme.make_label(text_value, font_size, 1.0, &"bold")
	label.visible = text_value != ""
	_content.add_child(label)
	_sync()


func set_label(text_value: String) -> void:
	label.text = text_value
	label.visible = text_value != ""


func set_icon_name(icon_name: StringName) -> void:
	if icon_node != null:
		icon_node.icon = icon_name
		icon_node.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW or what == NOTIFICATION_THEME_CHANGED:
		_sync()


func _sync() -> void:
	if _content == null:
		return
	var col: Color = get_theme_color(&"font_disabled_color" if disabled else &"font_color")
	label.add_theme_color_override("font_color", col)
	if icon_node != null and icon_node.color != col:
		icon_node.color = col
		icon_node.queue_redraw()
