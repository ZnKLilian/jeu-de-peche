class_name ControlsHint
extends PanelContainer
## Rappel des commandes en bas de l'écran : touches dessinées suivies de leur action.
## Affiché au début de la balade (ou en s'installant) puis estompé.
## Format du texte : « Touche : action    Touche / Autre : action » (4 espaces entre deux commandes).

const MAX_WIDTH: float = 1240.0

var _rows: VBoxContainer
var _tween: Tween


func _ready() -> void:
	theme = UITheme.get_theme()
	var sb: StyleBoxFlat = UITheme.hud_box(12.0, 20)
	sb.content_margin_left = 16
	sb.content_margin_right = 18
	add_theme_stylebox_override("panel", sb)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	position += Vector2(24.0, -24.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rows)
	visible = false


func show_hint(duration: float = 10.0) -> void:
	show_custom(("%s : se déplacer    Maj : courir    %s : voyager    Souris : regarder    V : vue    %s : pêcher, vendre    " +
		"%s : inspecter la canne    Échap : pause    %s : masquer") \
		% [InputSetup.movement_label(), InputSetup.key_label(KEY_T), InputSetup.key_label(KEY_E), InputSetup.key_label(KEY_F), InputSetup.key_label(KEY_H)], duration)


## Sans effet si le joueur a masqué le rappel (touche H ou options).
func show_custom(text: String, duration: float = 10.0) -> void:
	if not GameOptions.show_hints:
		return
	for c: Node in _rows.get_children():
		c.free()
	var line: HBoxContainer = _new_line()
	for part: String in text.split("    ", false):
		var bits: PackedStringArray = part.strip_edges().split(" : ", false, 1)
		if bits.size() < 2:
			continue
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 6)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var keys: PackedStringArray = bits[0].split(" / ")
		for k in keys.size():
			if k > 0:
				item.add_child(UITheme.make_label("/", 15, 0.35, &"bold"))
			var cap := UITheme.keycap(keys[k].strip_edges(), 14)
			cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			item.add_child(cap)
		item.add_child(UITheme.make_label(bits[1], 17, 0.75, &"bold"))
		line.add_child(item)
		# Retour à la ligne quand la rangée devient trop large.
		if line.get_child_count() > 1 and line.get_combined_minimum_size().x > MAX_WIDTH:
			line.remove_child(item)
			line = _new_line()
			line.add_child(item)
	size = Vector2.ZERO
	reset_size()
	position.y = get_viewport_rect().size.y - 24.0 - get_combined_minimum_size().y
	visible = true
	modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.3)
	_tween.tween_interval(duration)
	_tween.tween_property(self, "modulate:a", 0.0, 0.8)
	_tween.tween_callback(func() -> void: visible = false)


func _new_line() -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 22)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(line)
	return line


func hide_hint() -> void:
	if _tween != null:
		_tween.kill()
	visible = false
