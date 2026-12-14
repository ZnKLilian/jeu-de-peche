class_name IconButton
extends Button
## Bouton du thème avec une icône dessinée devant son texte. Icône et texte suivent l'état du bouton
## (désactivé, appuyé), et le contenu descend avec la face quand le bouton s'enfonce.

var icon_node: UIIcon
var label: Label
var _content: HBoxContainer
var _center: CenterContainer


func setup(icon_name: StringName, text_value: String, icon_size: int = 24, font_size: int = 22) -> void:
	text = ""
	_center = CenterContainer.new()
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)
	_content = HBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(_content)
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
	# Le contenu suit la face du bouton (marges de la boîte de l'état courant).
	var state: StringName = &"normal"
	match get_draw_mode():
		DRAW_DISABLED:
			state = &"disabled"
		DRAW_PRESSED, DRAW_HOVER_PRESSED:
			state = &"pressed"
		DRAW_HOVER:
			state = &"hover"
	var sb: StyleBox = get_theme_stylebox(state)
	if sb != null:
		_center.offset_top = sb.get_margin(SIDE_TOP) - 12.0
		_center.offset_bottom = 12.0 - sb.get_margin(SIDE_BOTTOM)
