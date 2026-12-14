class_name OptionsPanel
extends PanelContainer
## Panneau d'options (menu principal et pause). Chaque changement est appliqué et enregistré aussitôt.

signal closed
signal changed

var _fullscreen: CheckButton
var _first_person: CheckButton
var _invert: CheckButton
var _sensitivity: HSlider
var _save_status: Label


func _ready() -> void:
	custom_minimum_size = Vector2(640.0, 0.0)
	add_theme_stylebox_override("panel", UITheme.panel_box(30.0, 28))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var tile := PanelContainer.new()
	var tsb := UITheme.box(UITheme.ink(0.75), 16, 0.0, 0.0)
	tsb.border_width_bottom = 4
	tsb.border_color = UITheme.ink()
	tile.add_theme_stylebox_override("panel", tsb)
	tile.custom_minimum_size = Vector2(60.0, 60.0)
	var tc := CenterContainer.new()
	tile.add_child(tc)
	tc.add_child(UIIcon.make(&"gear", 30, Color.WHITE))
	head.add_child(tile)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Réglages enregistrés aussitôt"))
	titles.add_child(UITheme.title("Options", 40))
	var close := UITheme.icon_button(&"close", "", 52.0, &"Secondary", 20)
	close.custom_minimum_size = Vector2(52.0, 52.0)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func() -> void: closed.emit())
	head.add_child(close)

	var display := _section(box, "Affichage")
	_fullscreen = _check(display, "Plein écran", "")
	_fullscreen.toggled.connect(func(on: bool) -> void:
		GameOptions.fullscreen = on
		_commit())
	display.add_child(UITheme.divider())
	_first_person = _check(display, "Vue à la 1re personne", "Par défaut ; la touche V bascule en jeu")
	_first_person.toggled.connect(func(on: bool) -> void:
		GameOptions.first_person = on
		_commit())

	var controls := _section(box, "Contrôles")
	_invert = _check(controls, "Inverser l'axe vertical", "Souris : haut et bas inversés")
	_invert.toggled.connect(func(on: bool) -> void:
		GameOptions.invert_y = on
		_commit())
	controls.add_child(UITheme.divider())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	controls.add_child(row)
	row.add_child(UITheme.make_label("Sensibilité de la souris", 21, 1.0, &"bold"))
	_sensitivity = HSlider.new()
	_sensitivity.min_value = 0.3
	_sensitivity.max_value = 2.5
	_sensitivity.step = 0.05
	_sensitivity.custom_minimum_size = Vector2(200.0, 32.0)
	_sensitivity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sensitivity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_sensitivity)
	var sens_value := UITheme.make_label("", 18, 0.6, &"bold")
	sens_value.custom_minimum_size = Vector2(52.0, 0.0)
	sens_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(sens_value)
	_sensitivity.value_changed.connect(func(v: float) -> void:
		sens_value.text = "×%s" % FishingHUD.fr(v, 2)
		GameOptions.mouse_sensitivity = v
		_commit())
	_sensitivity.set_meta(&"value_label", sens_value)

	# Sauvegarde : export et import par copier-coller.
	var save := _section(box, "Sauvegarde")
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 12)
	save.add_child(save_row)
	var export_b := UITheme.icon_button(&"copy", "Exporter", 0.0, &"Secondary", 20, 19)
	export_b.custom_minimum_size.y = 54.0
	export_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_b.tooltip_text = "Copie la sauvegarde dans le presse-papiers"
	export_b.pressed.connect(_export_save)
	save_row.add_child(export_b)
	var import_b := UITheme.icon_button(&"paste", "Importer", 0.0, &"Secondary", 20, 19)
	import_b.custom_minimum_size.y = 54.0
	import_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_b.tooltip_text = "Colle une sauvegarde depuis le presse-papiers"
	import_b.pressed.connect(_import_save)
	save_row.add_child(import_b)
	_save_status = UITheme.make_label("Copier-coller : garde une copie de ta partie où tu veux.", 15, 0.55, &"bold")
	_save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save.add_child(_save_status)

	var back := UITheme.icon_button(&"check", "Terminé", 260.0, &"Primary", 20, 21)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(func() -> void: closed.emit())
	box.add_child(back)
	refresh()


func _section(parent: Control, title: String) -> VBoxContainer:
	parent.add_child(UITheme.eyebrow(title))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(16.0))
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	return box


func refresh() -> void:
	if _save_status != null:
		_save_status.text = "Copier-coller : garde une copie de ta partie où tu veux."
	_fullscreen.set_pressed_no_signal(GameOptions.fullscreen)
	_first_person.set_pressed_no_signal(GameOptions.first_person)
	_invert.set_pressed_no_signal(GameOptions.invert_y)
	_sensitivity.set_value_no_signal(GameOptions.mouse_sensitivity)
	(_sensitivity.get_meta(&"value_label") as Label).text = "×%s" % FishingHUD.fr(GameOptions.mouse_sensitivity, 2)


func _check(parent: Control, text: String, sub: String) -> CheckButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(UITheme.make_label(text, 21, 1.0, &"bold"))
	if sub != "":
		col.add_child(UITheme.make_label(sub, 15, 0.5))
	var c := CheckButton.new()
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.accessibility_name = text
	row.add_child(c)
	return c


func _commit() -> void:
	GameOptions.apply()
	GameOptions.save_options()
	changed.emit()


func _export_save() -> void:
	if not SaveManager.enabled and not SaveManager.load_game():
		_save_status.text = "Aucune partie à exporter pour l'instant."
		return
	DisplayServer.clipboard_set(SaveManager.export_text())
	_save_status.text = "Sauvegarde copiée dans le presse-papiers. Garde-la précieusement !"


func _import_save() -> void:
	if SaveManager.import_text(DisplayServer.clipboard_get()):
		_save_status.text = "Partie importée et sauvegardée."
		changed.emit()
	else:
		_save_status.text = "Le presse-papiers ne contient pas de sauvegarde valide."
