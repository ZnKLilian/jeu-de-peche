class_name PauseMenu
extends Control
## Menu de pause (Échap pendant la balade) : reprise, options, menu, et un petit bilan de la partie.
## Pendant une run : « Abandonner la run », qui demande confirmation (la run est alors perdue).

signal resume_requested
signal main_menu_requested
## Bouton « Mod menu » (visible seulement si l'option est cochée).
signal mod_menu_requested
## Abandon de la run confirmé.
signal abandon_requested

var _panel: PanelContainer
var _resume: IconButton
var _stats: HBoxContainer
var _options_center: CenterContainer
var _options: OptionsPanel
var _mod_button: IconButton
var _abandon: IconButton
## Le bouton d'abandon attend une seconde pression pour confirmer.
var _abandon_armed: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()
	visible = false
	var dim := ColorRect.new()
	dim.color = UITheme.shade(0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(30.0, 28))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var tile := PanelContainer.new()
	var tsb := UITheme.box(UITheme.teal(), 16, 0.0, 0.0)
	tsb.border_width_bottom = 4
	tsb.border_color = UITheme.teal().darkened(0.25)
	tile.add_theme_stylebox_override("panel", tsb)
	tile.custom_minimum_size = Vector2(60.0, 60.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tc := CenterContainer.new()
	tile.add_child(tc)
	tc.add_child(UIIcon.make(&"pause", 28, Color.WHITE))
	head.add_child(tile)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Le temps s'arrête"))
	titles.add_child(UITheme.title("Pause", 44))
	_stats = HBoxContainer.new()
	_stats.add_theme_constant_override("separation", 10)
	box.add_child(_stats)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 4.0)
	box.add_child(spacer)
	_resume = UITheme.icon_button(&"play", "Reprendre", 460.0, &"Primary", 22, 24)
	_resume.custom_minimum_size.y = 70.0
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(_resume)
	var options := UITheme.icon_button(&"gear", "Options", 460.0, &"Secondary", 22, 22)
	options.pressed.connect(func() -> void:
		_options.refresh()
		_panel.visible = false
		_options_center.visible = true)
	box.add_child(options)
	_mod_button = UITheme.icon_button(&"sparkle", "Mod menu", 460.0, &"Secondary", 22, 22)
	_mod_button.tooltip_text = "Touche F8 en jeu"
	_mod_button.pressed.connect(func() -> void: mod_menu_requested.emit())
	box.add_child(_mod_button)
	_abandon = UITheme.icon_button(&"flag", "Abandonner la run", 460.0, &"Secondary", 22, 22)
	_abandon.pressed.connect(_on_abandon)
	box.add_child(_abandon)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var menu := UITheme.icon_button(&"home", "Menu", 224.0, &"Secondary", 22, 22)
	menu.pressed.connect(func() -> void: main_menu_requested.emit())
	row.add_child(menu)
	var quit := UITheme.icon_button(&"exit", "Quitter", 224.0, &"Ghost", 22, 22)
	quit.pressed.connect(func() -> void:
		if SaveManager.enabled:
			SaveManager.save_game()
		get_tree().quit())
	row.add_child(quit)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(foot)
	foot.add_child(UITheme.keycap("Échap", 13))
	foot.add_child(UITheme.make_label("reprendre  ·  partie sauvegardée en quittant", 15, 0.5))

	_options_center = CenterContainer.new()
	_options_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options_center.visible = false
	add_child(_options_center)
	_options = OptionsPanel.new()
	_options.closed.connect(_close_options)
	_options_center.add_child(_options)


func open() -> void:
	visible = true
	_mod_button.visible = Cheats.enabled()
	_abandon.visible = RunState.active
	_disarm()
	_close_options()
	_refresh_stats()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.96, 0.96)
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_resume.grab_focus()


func close() -> void:
	visible = false
	_disarm()


## Première pression : le bouton demande confirmation ; seconde pression : la run est abandonnée.
func _on_abandon() -> void:
	if not _abandon_armed:
		_abandon_armed = true
		_abandon.set_label("Confirmer : la run sera perdue")
		_abandon.theme_type_variation = &"Primary"
		AudioManager.play(&"clic", -6.0, 0.05, 0.8)
		return
	_disarm()
	abandon_requested.emit()


func _disarm() -> void:
	_abandon_armed = false
	if _abandon != null:
		_abandon.set_label("Abandonner la run")
		_abandon.theme_type_variation = &"Secondary"


## Échap : ferme d'abord les options, sinon reprend la partie.
func handle_back() -> void:
	if _options_center.visible:
		_close_options()
	else:
		resume_requested.emit()


func _refresh_stats() -> void:
	for c: Node in _stats.get_children():
		c.free()
	_stats.add_child(_stat(&"clock", "Temps de jeu", MainMenu.play_time_text(GameState.stat("play_time")), UITheme.teal()))
	_stats.add_child(_stat(&"fish", "Prises", "%d" % int(GameState.stat("catches")), UITheme.deep(UITheme.coral(), 0.1)))
	_stats.add_child(_stat(&"coin", "Or gagné", GameState.gold_earned.format(), UITheme.gold_ink()))


func _stat(icon: StringName, caption: String, value: String, col: Color) -> Control:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UITheme.box(UITheme.paper2(), 16, 0.0, 10.0))
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	chip.add_child(row)
	row.add_child(UIIcon.make(icon, 24, col))
	var col_box := VBoxContainer.new()
	col_box.add_theme_constant_override("separation", -2)
	row.add_child(col_box)
	col_box.add_child(UITheme.eyebrow(caption, UITheme.ink(0.5), 11))
	var v := UITheme.make_label(value, 20, 1.0, &"black")
	col_box.add_child(v)
	return chip


func _close_options() -> void:
	_options_center.visible = false
	if _mod_button != null:
		_mod_button.visible = Cheats.enabled()
	_panel.visible = true
