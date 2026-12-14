class_name PauseMenu
extends Control
## Menu de pause (Échap pendant la balade).

signal resume_requested
signal main_menu_requested

var _panel: PanelContainer
var _options_center: CenterContainer
var _options: OptionsPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(Palette.get_default().text, 0.28)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)
	var title := UITheme.make_label("Pause", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume := UITheme.make_button("Reprendre")
	resume.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(resume)
	var options := UITheme.make_button("Options")
	options.pressed.connect(func() -> void:
		_options.refresh()
		_panel.visible = false
		_options_center.visible = true)
	box.add_child(options)
	var menu := UITheme.make_button("Menu principal")
	menu.pressed.connect(func() -> void: main_menu_requested.emit())
	box.add_child(menu)
	var quit := UITheme.make_button("Quitter le jeu")
	quit.pressed.connect(func() -> void:
		if SaveManager.enabled:
			SaveManager.save_game()
		get_tree().quit())
	box.add_child(quit)

	_options_center = CenterContainer.new()
	_options_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options_center.visible = false
	add_child(_options_center)
	_options = OptionsPanel.new()
	_options.closed.connect(_close_options)
	_options_center.add_child(_options)


func open() -> void:
	visible = true
	_close_options()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	(_panel.get_child(0).get_child(1) as Button).grab_focus()


func close() -> void:
	visible = false


## Échap : ferme d'abord les options, sinon reprend la partie.
func handle_back() -> void:
	if _options_center.visible:
		_close_options()
	else:
		resume_requested.emit()


func _close_options() -> void:
	_options_center.visible = false
	_panel.visible = true
