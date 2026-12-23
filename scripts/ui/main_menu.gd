class_name MainMenu
extends Control
## Menu principal, posé sur le diorama vivant de l'étang : la nuit s'épaissit à gauche, un grand titre d'imprimerie
## ancienne, et les entrées écrites en dessous, sans cadre.

signal new_game_requested
signal continue_requested

const LEFT: float = 130.0

var _panel: VBoxContainer
var _scrim: TextureRect
var _options_center: CenterContainer
var _options: OptionsPanel
var _continue: Button
var _continue_info: Label
var _new_game: Button
var _confirm_center: CenterContainer
var _cancel: Button
var _foot: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()

	# Voile dégradé : presque noir à gauche, le diorama reste visible à droite. Assez opaque derrière
	# le titre pour que les rayons rouges du ciel ne passent pas à travers le texte.
	_scrim = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, UITheme.shade(0.95))
	grad.set_color(1, UITheme.shade(0.0))
	grad.add_point(0.45, UITheme.shade(0.78))
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC  # pas de cassure visible au milieu du voile
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 4
	_scrim.texture = tex
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_scrim.offset_right = 1100.0
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(LEFT))
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 2)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_panel)
	_panel.add_child(UITheme.title("Jeu de pêche", 118))
	_panel.add_child(UITheme.make_label("L'étang, la rivière, et ce qui regarde d'en haut.", 26, 0.82))
	_panel.add_child(UITheme.spacer(20.0))
	var rule: Control = UITheme.divider()
	rule.custom_minimum_size.x = 560.0
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_panel.add_child(rule)
	_panel.add_child(UITheme.spacer(22.0))

	_continue = _entry("Continuer", func() -> void: continue_requested.emit())
	_continue_info = UITheme.make_label("", 20, 0.72)
	var info_box := MarginContainer.new()
	info_box.add_theme_constant_override("margin_left", 22)
	info_box.add_theme_constant_override("margin_bottom", 8)
	info_box.add_child(_continue_info)
	_panel.add_child(info_box)
	_new_game = _entry("Nouvelle partie", _on_new_game)
	_entry("Options", _open_options)
	_entry("Quitter", func() -> void: get_tree().quit())

	_foot = Sheet.key_hints([["Échap", "pause en jeu  ·  sauvegarde automatique"]])
	_foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_foot.position += Vector2(LEFT, -44.0)
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_foot)

	_options_center = CenterContainer.new()
	_options_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options_center.visible = false
	add_child(_options_center)
	_options = OptionsPanel.new()
	_options.closed.connect(_close_options)
	_options.changed.connect(_refresh_continue)
	_options_center.add_child(_options)
	_build_confirm()
	_refresh_continue()


func _entry(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = &"Entry"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size = Vector2(420.0, 56.0)
	b.pressed.connect(action)
	# Une seule entrée marquée à la fois : la souris déplace le choix du clavier.
	Sheet.focus_on_move(b)
	_panel.add_child(b)
	return b


func _refresh_continue() -> void:
	var has_save: bool = SaveManager.has_save()
	_continue.disabled = not has_save
	_continue.focus_mode = Control.FOCUS_ALL if has_save else Control.FOCUS_NONE
	_continue.tooltip_text = "" if has_save else "Aucune partie sauvegardée pour l'instant."
	_continue_info.text = ""
	if has_save:
		var info: Dictionary = SaveManager.peek()
		if not info.is_empty():
			var run: String = info.get("run", "")
			_continue_info.text = "%s  ·  %s  ·  %s  ·  %s de jeu" % [
				"Manche %s en cours" % run if run != "" else "Au village", _counted(int(info.get("pearls", 0)), "perle"),
				_counted(int(info.get("catches", 0)), "prise"), play_time_text(float(info.get("play_time", 0.0)))]
	(_continue_info.get_parent() as Control).visible = _continue_info.text != ""


static func _counted(n: int, what: String) -> String:
	return "%d %s%s" % [n, what, "s" if n > 1 else ""]


static func play_time_text(seconds: float) -> String:
	var minutes: int = int(seconds / 60.0)
	if minutes < 60:
		return "%d min" % maxi(minutes, 1)
	return "%d h %02d" % [minutes / 60, minutes % 60]


func show_menu(animated: bool = true) -> void:
	visible = true
	_refresh_continue()
	_options_center.visible = false
	_confirm_center.visible = false
	_panel.visible = true
	_foot.visible = true
	_scrim.visible = true
	if animated:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.6)
	else:
		modulate.a = 1.0
	(_new_game if _continue.disabled else _continue).grab_focus()


func hide_menu() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: visible = false)


func is_options_open() -> bool:
	return _options_center.visible


func _open_options() -> void:
	_options.refresh()
	_panel.visible = false
	_foot.visible = false
	_options_center.visible = true
	_options.focus_first()


func _close_options() -> void:
	_options_center.visible = false
	_panel.visible = true
	_foot.visible = true
	(_new_game if _continue.disabled else _continue).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"pause"):
		return
	if is_options_open():
		_close_options()
		get_viewport().set_input_as_handled()
	elif _confirm_center.visible:
		_close_confirm()
		get_viewport().set_input_as_handled()


## Nouvelle partie : si une sauvegarde existe, on demande confirmation avant de la remplacer.
func _on_new_game() -> void:
	if not SaveManager.has_save():
		new_game_requested.emit()
		return
	_panel.visible = false
	_foot.visible = false
	_confirm_center.visible = true
	_cancel.grab_focus()


func _close_confirm() -> void:
	_confirm_center.visible = false
	_panel.visible = true
	_foot.visible = true
	_new_game.grab_focus()


func _build_confirm() -> void:
	_confirm_center = CenterContainer.new()
	_confirm_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_center.visible = false
	add_child(_confirm_center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.page_box())
	_confirm_center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	box.add_child(UITheme.title("Repartir de zéro ?", 46))
	box.add_child(UITheme.divider())
	var info: Label = Sheet.note("Ta partie en cours sera remplacée : run en cours, perles, talents, déblocages, défis, "
		+ "Aquapédia et records repartent de zéro.", 22, 0.85)
	info.custom_minimum_size = Vector2(620.0, 0.0)
	box.add_child(info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	_cancel = UITheme.make_button("Garder ma partie", 270.0)
	_cancel.pressed.connect(_close_confirm)
	row.add_child(_cancel)
	var replace := UITheme.make_button("Tout recommencer", 270.0, &"Primary")
	replace.pressed.connect(func() -> void:
		_confirm_center.visible = false
		new_game_requested.emit())
	row.add_child(replace)
