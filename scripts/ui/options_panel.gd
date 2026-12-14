class_name OptionsPanel
extends PanelContainer
## Panneau d'options (menu principal et pause). Chaque changement est appliqué et enregistré aussitôt.

signal closed
signal changed

var _fullscreen: CheckButton
var _first_person: CheckButton
var _invert: CheckButton
var _sensitivity: HSlider


func _ready() -> void:
	custom_minimum_size = Vector2(600.0, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	box.add_child(UITheme.make_label("Options", 40))

	_fullscreen = _check(box, "Plein écran")
	_fullscreen.toggled.connect(func(on: bool) -> void:
		GameOptions.fullscreen = on
		_commit())
	_first_person = _check(box, "Vue à la 1re personne par défaut (touche V en jeu)")
	_first_person.toggled.connect(func(on: bool) -> void:
		GameOptions.first_person = on
		_commit())
	_invert = _check(box, "Inverser l'axe vertical de la souris")
	_invert.toggled.connect(func(on: bool) -> void:
		GameOptions.invert_y = on
		_commit())

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	row.add_child(UITheme.make_label("Sensibilité de la souris", 24))
	_sensitivity = HSlider.new()
	_sensitivity.min_value = 0.3
	_sensitivity.max_value = 2.5
	_sensitivity.step = 0.05
	_sensitivity.custom_minimum_size = Vector2(220.0, 32.0)
	_sensitivity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sensitivity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sensitivity.value_changed.connect(func(v: float) -> void:
		GameOptions.mouse_sensitivity = v
		_commit())
	row.add_child(_sensitivity)

	var back := UITheme.make_button("Retour", 240.0)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: closed.emit())
	box.add_child(back)
	refresh()


func refresh() -> void:
	_fullscreen.set_pressed_no_signal(GameOptions.fullscreen)
	_first_person.set_pressed_no_signal(GameOptions.first_person)
	_invert.set_pressed_no_signal(GameOptions.invert_y)
	_sensitivity.set_value_no_signal(GameOptions.mouse_sensitivity)


func _check(parent: Control, text: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	parent.add_child(c)
	return c


func _commit() -> void:
	GameOptions.apply()
	GameOptions.save_options()
	changed.emit()
