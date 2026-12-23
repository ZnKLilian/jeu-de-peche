class_name PauseMenu
extends Sheet
## Menu de pause (Échap pendant la balade) : reprise, options, menu, et un petit bilan de la partie.
## Pendant une run : « Abandonner la run », qui demande confirmation (la run est alors perdue).

signal resume_requested
signal main_menu_requested
## Entrée « Mod menu » (visible seulement si l'option est cochée).
signal mod_menu_requested
## Abandon de la run confirmé.
signal abandon_requested

var _resume: Button
var _stats: VBoxContainer
var _options_center: CenterContainer
var _options: OptionsPanel
var _mod_button: Button
var _abandon: Button
## L'abandon attend une seconde pression pour confirmer.
var _abandon_armed: bool = false


func _ready() -> void:
	build_sheet(560.0, 6)
	_body.add_child(UITheme.title("Pause", 58))
	_body.add_child(UITheme.divider())
	_body.add_child(UITheme.spacer(8.0))
	_resume = _entry("Reprendre", func() -> void: resume_requested.emit())
	_main = _resume
	_entry("Options", _open_options)
	_mod_button = _entry("Mod menu", func() -> void: mod_menu_requested.emit())
	_mod_button.tooltip_text = "Touche F8 en jeu"
	_abandon = _entry("Abandonner la run", _on_abandon)
	_entry("Menu principal", func() -> void: main_menu_requested.emit())
	_entry("Quitter le jeu", func() -> void:
		if SaveManager.enabled:
			SaveManager.save_game()
		get_tree().quit())
	_body.add_child(UITheme.spacer(8.0))
	_body.add_child(UITheme.divider())
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 2)
	_body.add_child(_stats)
	_body.add_child(UITheme.spacer(6.0))
	_body.add_child(key_hints([["Échap", "reprendre  ·  la partie est sauvegardée en quittant"]]))

	_options_center = CenterContainer.new()
	_options_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options_center.visible = false
	add_child(_options_center)
	_options = OptionsPanel.new()
	_options.closed.connect(_close_options)
	_options_center.add_child(_options)


func _entry(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = &"Entry"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 32)
	b.custom_minimum_size.y = 48.0
	b.pressed.connect(action)
	focus_on_move(b)
	_body.add_child(b)
	return b


func open() -> void:
	_mod_button.visible = Cheats.enabled()
	_abandon.visible = RunState.active
	_disarm()
	_options_center.visible = false
	_panel.visible = true
	_refresh_stats()
	appear()


func close() -> void:
	visible = false
	_disarm()


## Première pression : l'entrée demande confirmation ; seconde pression : la run est abandonnée.
func _on_abandon() -> void:
	if not _abandon_armed:
		_abandon_armed = true
		_abandon.text = "Encore une fois : la run est perdue"
		for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
			_abandon.add_theme_color_override(c, UITheme.ember())
		AudioManager.play(&"clic", -6.0, 0.05, 0.8)
		return
	_disarm()
	abandon_requested.emit()


func _disarm() -> void:
	_abandon_armed = false
	_abandon.text = "Abandonner la run"
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		_abandon.remove_theme_color_override(c)


## Échap : ferme d'abord les options, sinon reprend la partie.
func handle_back() -> void:
	if _options_center.visible:
		_close_options()
	else:
		resume_requested.emit()


func _refresh_stats() -> void:
	for c: Node in _stats.get_children():
		c.free()
	for pair: Array in [["Temps de jeu", MainMenu.play_time_text(GameState.stat("play_time"))],
			["Prises", "%d" % int(GameState.stat("catches"))], ["Or gagné", GameState.gold_earned.format()]]:
		var row := HBoxContainer.new()
		_stats.add_child(row)
		var name_l := UITheme.make_label(pair[0], 20, 0.72)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		row.add_child(UITheme.make_label(pair[1], 20, 1.0, &"bold"))


func _open_options() -> void:
	_options.refresh()
	_panel.visible = false
	_options_center.visible = true
	_options.focus_first()


func _close_options() -> void:
	_options_center.visible = false
	_mod_button.visible = Cheats.enabled()
	_panel.visible = true
	focus_main()
