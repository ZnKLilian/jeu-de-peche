class_name MainMenu
extends Control
## Menu principal, posé sur le diorama vivant de l'étang : voile dégradé à gauche, grand titre, boutons à icône.

signal new_game_requested
signal continue_requested

var _panel: VBoxContainer
var _scrim: TextureRect
var _options_center: CenterContainer
var _options: OptionsPanel
var _continue: IconButton
var _continue_info: Label
var _new_game: IconButton
var _confirm_center: CenterContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()

	# Voile dégradé : le fond du thème à gauche, le diorama reste visible à droite. Assez opaque derrière
	# le titre pour que les rayons rouges du ciel ne passent pas à travers le texte.
	_scrim = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(UITheme.paper(), 0.97))
	grad.set_color(1, Color(UITheme.paper(), 0.0))
	grad.add_point(0.45, Color(UITheme.paper(), 0.86))
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC  # pas de cassure visible au milieu du voile
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 4
	_scrim.texture = tex
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_scrim.offset_right = 1050.0
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 130)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 14)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_panel)
	var badge := HBoxContainer.new()
	badge.add_theme_constant_override("separation", 10)
	_panel.add_child(badge)
	badge.add_child(UIIcon.make(&"hook", 22, UITheme.coral()))
	badge.add_child(UITheme.eyebrow("Rogue-lite de pêche", UITheme.deep(UITheme.coral(), 0.1), 15))
	var title := UITheme.title("Jeu de pêche", 92)
	title.add_theme_constant_override("line_spacing", -12)
	_panel.add_child(title)
	_panel.add_child(UITheme.make_label("L'étang, la rivière, des runs à quota… et ce qui regarde d'en haut.", 24, 0.8, &"bold"))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 22.0)
	_panel.add_child(spacer)

	_continue = UITheme.icon_button(&"play", "Continuer", 420.0, &"Primary", 22, 24)
	_continue.custom_minimum_size.y = 72.0
	_continue.pressed.connect(func() -> void: continue_requested.emit())
	_panel.add_child(_continue)
	_continue_info = UITheme.make_label("", 17, 0.75, &"bold")
	_panel.add_child(_continue_info)
	_new_game = UITheme.icon_button(&"plus", "Nouvelle partie", 420.0, &"Secondary", 22, 22)
	_new_game.pressed.connect(_on_new_game)
	_panel.add_child(_new_game)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_panel.add_child(row)
	var options := UITheme.icon_button(&"gear", "Options", 204.0, &"Secondary", 22, 22)
	options.pressed.connect(_open_options)
	row.add_child(options)
	var quit := UITheme.icon_button(&"exit", "Quitter", 204.0, &"Ghost", 22, 22)
	quit.pressed.connect(func() -> void: get_tree().quit())
	row.add_child(quit)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.position += Vector2(130.0, -40.0)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	foot.add_child(UITheme.keycap("Échap", 13))
	foot.add_child(UITheme.make_label("pause en jeu", 16, 0.72))
	var dot := UITheme.make_label("·", 16, 0.5)
	foot.add_child(dot)
	foot.add_child(UITheme.make_label("Sauvegarde automatique", 16, 0.72))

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
	_continue_info.visible = has_save
	_continue_info.text = ""
	if has_save:
		var info: Dictionary = SaveManager.peek()
		if not info.is_empty():
			var run: String = info.get("run", "")
			_continue_info.text = "%s  ·  %d perles  ·  %d prises  ·  %s de jeu" % [
				"Manche %s en cours" % run if run != "" else "Au village", int(info.get("pearls", 0)),
				int(info.get("catches", 0)), play_time_text(float(info.get("play_time", 0.0)))]
		_continue_info.visible = _continue_info.text != ""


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
	_scrim.visible = true
	if animated:
		modulate.a = 0.0
		_panel.position.x -= 60.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "modulate:a", 1.0, 0.35)
		tw.tween_property(_panel, "position:x", _panel.position.x + 60.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	panel.add_theme_stylebox_override("panel", UITheme.panel_box(32.0, 28))
	_confirm_center.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.coral(), 0.16), 16, 0.0, 0.0))
	tile.custom_minimum_size = Vector2(60.0, 60.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tc := CenterContainer.new()
	tile.add_child(tc)
	tc.add_child(UIIcon.make(&"plus", 30, UITheme.coral()))
	head.add_child(tile)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Nouvelle partie", UITheme.deep(UITheme.coral(), 0.1)))
	titles.add_child(UITheme.title("Repartir de zéro ?", 34))
	var info := UITheme.make_label("Ta partie en cours sera remplacée : run en cours, perles, talents, déblocages, défis, "
		+ "Aquapédia et records repartent de zéro.", 20, 0.7)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(560.0, 0.0)
	box.add_child(info)
	var row := HBoxContainer.new()
	row.name = "Buttons"
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	var cancel := UITheme.icon_button(&"arrow_right", "Garder ma partie", 270.0, &"Secondary", 18, 20)
	cancel.name = "Annuler"
	cancel.set_icon_name(&"")
	cancel.pressed.connect(_close_confirm)
	row.add_child(cancel)
	var replace := UITheme.icon_button(&"plus", "Nouvelle partie", 270.0, &"Primary", 20, 20)
	replace.pressed.connect(func() -> void:
		_confirm_center.visible = false
		new_game_requested.emit())
	row.add_child(replace)
