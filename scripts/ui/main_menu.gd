class_name MainMenu
extends Control
## Menu principal, posé sur le diorama vivant de l'étang.

signal new_game_requested
signal continue_requested

var _panel: PanelContainer
var _options_center: CenterContainer
var _options: OptionsPanel
var _continue: Button
var _new_game: Button
var _confirm_center: CenterContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 120)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)
	box.add_child(UITheme.make_label("Jeu de pêche", 68))
	box.add_child(UITheme.make_label("Un étang, une canne, et tout le temps du monde.", 22, 0.6))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 12.0)
	box.add_child(spacer)

	_continue = UITheme.make_button("Continuer")
	_continue.pressed.connect(func() -> void: continue_requested.emit())
	box.add_child(_continue)
	_new_game = UITheme.make_button("Nouvelle partie")
	_new_game.pressed.connect(_on_new_game)
	box.add_child(_new_game)
	var options := UITheme.make_button("Options")
	options.pressed.connect(_open_options)
	box.add_child(options)
	var quit := UITheme.make_button("Quitter")
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)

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


func _refresh_continue() -> void:
	var has_save: bool = SaveManager.has_save()
	_continue.disabled = not has_save
	_continue.tooltip_text = "" if has_save else "Aucune partie sauvegardée pour l'instant."


func show_menu(animated: bool = true) -> void:
	visible = true
	_refresh_continue()
	_options_center.visible = false
	_confirm_center.visible = false
	_panel.visible = true
	if animated:
		modulate.a = 0.0
		_panel.position.x -= 60.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "modulate:a", 1.0, 0.35)
		tw.tween_property(_panel, "position:x", _panel.position.x + 60.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	_options_center.visible = true


func _close_options() -> void:
	_options_center.visible = false
	_panel.visible = true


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
	_confirm_center.visible = true
	(_confirm_center.get_node(^"Panel/Box/Buttons/Annuler") as Button).grab_focus()


func _close_confirm() -> void:
	_confirm_center.visible = false
	_panel.visible = true
	_new_game.grab_focus()


func _build_confirm() -> void:
	_confirm_center = CenterContainer.new()
	_confirm_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_center.visible = false
	add_child(_confirm_center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	_confirm_center.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	box.add_child(UITheme.make_label("Commencer une nouvelle partie ?", 36))
	var info := UITheme.make_label("Ta partie en cours sera remplacée : or, bourriche et améliorations repartent de zéro.", 22, 0.7)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(560.0, 0.0)
	box.add_child(info)
	var row := HBoxContainer.new()
	row.name = "Buttons"
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	var cancel := UITheme.make_button("Annuler", 260.0)
	cancel.name = "Annuler"
	cancel.pressed.connect(_close_confirm)
	row.add_child(cancel)
	var replace := UITheme.make_button("Nouvelle partie", 260.0)
	replace.pressed.connect(func() -> void:
		_confirm_center.visible = false
		new_game_requested.emit())
	row.add_child(replace)
