class_name OptionsPanel
extends PanelContainer
## Panneau d'options (menu principal et pause). Chaque changement est appliqué et enregistré aussitôt.

signal closed
signal changed

var _fullscreen: CheckButton
var _first_person: CheckButton
var _invert: CheckButton
var _sensitivity: HSlider
var _fov: HSlider
var _effects: HSlider
var _ambience: HSlider
var _flashes: CheckButton
var _hints: CheckButton
var _mod_menu: CheckButton
var _quality: HSlider
var _brightness: HSlider
var _fps: CheckButton
var _save_status: Label


func _ready() -> void:
	custom_minimum_size = Vector2(1180.0, 0.0)
	add_theme_stylebox_override("panel", UITheme.panel_box(30.0, 28))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var tile := PanelContainer.new()
	var tsb := UITheme.box(UITheme.paper().lerp(UITheme.ink(), 0.22), 16, 0.0, 0.0)
	tsb.border_width_bottom = 4
	tsb.border_color = UITheme.shade()
	tile.add_theme_stylebox_override("panel", tsb)
	tile.custom_minimum_size = Vector2(60.0, 60.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	box.add_child(columns)
	var left := _column(columns)
	var right := _column(columns)

	var display := _section(left, "Affichage")
	_fullscreen = _check(display, "Plein écran", "")
	_fullscreen.toggled.connect(func(on: bool) -> void:
		GameOptions.fullscreen = on
		_commit())
	display.add_child(UITheme.divider())
	var quality_text := func(v: float) -> String:
		var i: int = roundi(v)
		return GameOptions.QUALITY_NAMES[i] if i > 0 \
			else "Auto · %s" % GameOptions.QUALITY_NAMES[GameOptions.detected_level()].to_lower()
	_quality = _slider(display, "Qualité graphique", 0.0, 3.0, 1.0, quality_text, 150.0)
	_quality.tooltip_text = "Basse : pour les petits ordinateurs (moins d'herbe, ni ombres ni occlusion, image moins fine).\n" \
		+ "Moyenne : herbe allégée, ombres moins douces, sans occlusion. Haute : tout. Auto choisit selon la carte graphique."
	_quality.value_changed.connect(func(v: float) -> void:
		GameOptions.quality = roundi(v)
		_commit())
	display.add_child(UITheme.divider())
	_brightness = _slider(display, "Luminosité", GameOptions.BRIGHTNESS_MIN, GameOptions.BRIGHTNESS_MAX, 0.05,
		func(v: float) -> String: return "%d %%" % roundi(v * 100.0), 70.0)
	_brightness.tooltip_text = "Éclaircit la nuit si ton écran est trop sombre. L'interface ne change pas."
	_brightness.value_changed.connect(func(v: float) -> void:
		GameOptions.brightness = v
		_commit())
	display.add_child(UITheme.divider())
	_first_person = _check(display, "Vue à la 1re personne", "Par défaut ; la touche V bascule en jeu")
	_first_person.toggled.connect(func(on: bool) -> void:
		GameOptions.first_person = on
		_commit())
	display.add_child(UITheme.divider())
	_fov = _slider(display, "Champ de vision", GameOptions.FOV_MIN, GameOptions.FOV_MAX, 1.0,
		func(v: float) -> String: return "%d°" % roundi(v))
	_fov.tooltip_text = "Pendant la balade, un peu plus large en 1re personne. La vue de pêche garde son cadrage."
	_fov.value_changed.connect(func(v: float) -> void:
		GameOptions.fov = v
		_commit())
	display.add_child(UITheme.divider())
	_flashes = _check(display, "Réduire les flashs", "Pas de clignotement, halos et fondus plus doux")
	_flashes.toggled.connect(func(on: bool) -> void:
		GameOptions.reduce_flashes = on
		_commit())

	var sound := _section(left, "Son")
	var percent := func(v: float) -> String: return "%d %%" % roundi(v * 100.0)
	_effects = _slider(sound, "Effets", 0.0, 1.0, 0.05, percent)
	_effects.value_changed.connect(func(v: float) -> void:
		GameOptions.volume_effects = v
		_commit()
		AudioManager.play(&"clic"))
	sound.add_child(UITheme.divider())
	_ambience = _slider(sound, "Ambiance", 0.0, 1.0, 0.05, percent)
	_ambience.tooltip_text = "Vent, clapotis, oiseaux, grenouilles et grillons"
	_ambience.value_changed.connect(func(v: float) -> void:
		GameOptions.volume_ambience = v
		_commit())

	var controls := _section(right, "Contrôles")
	_invert = _check(controls, "Inverser l'axe vertical", "Souris : haut et bas inversés")
	_invert.toggled.connect(func(on: bool) -> void:
		GameOptions.invert_y = on
		_commit())
	controls.add_child(UITheme.divider())
	_sensitivity = _slider(controls, "Sensibilité de la souris", 0.3, 2.5, 0.05,
		func(v: float) -> String: return "×%s" % FishingHUD.fr(v, 2))
	_sensitivity.value_changed.connect(func(v: float) -> void:
		GameOptions.mouse_sensitivity = v
		_commit())
	controls.add_child(UITheme.divider())
	_hints = _check(controls, "Rappel des touches", "En bas de l'écran ; la touche %s bascule en jeu" % InputSetup.key_label(KEY_H))
	_hints.toggled.connect(func(on: bool) -> void:
		GameOptions.show_hints = on
		_commit())

	# Sauvegarde : export et import par copier-coller.
	var save := _section(right, "Sauvegarde")
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 12)
	save.add_child(save_row)
	var export_b := UITheme.icon_button(&"copy", "Exporter", 0.0, &"Light", 20, 19)
	export_b.custom_minimum_size.y = 54.0
	export_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_b.tooltip_text = "Copie la sauvegarde dans le presse-papiers"
	export_b.pressed.connect(_export_save)
	save_row.add_child(export_b)
	var import_b := UITheme.icon_button(&"paste", "Importer", 0.0, &"Light", 20, 19)
	import_b.custom_minimum_size.y = 54.0
	import_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_b.tooltip_text = "Colle une sauvegarde depuis le presse-papiers"
	import_b.pressed.connect(_import_save)
	save_row.add_child(import_b)
	_save_status = UITheme.make_label("Copier-coller : garde une copie de ta partie où tu veux.", 15, 0.55, &"bold")
	_save_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save.add_child(_save_status)

	var cheat := _section(right, "Essais")
	_fps = _check(cheat, "Compteur d'images", "En bas à gauche : images par seconde, qualité, rendu")
	_fps.toggled.connect(func(on: bool) -> void:
		GameOptions.show_fps = on
		_commit())
	cheat.add_child(UITheme.divider())
	_mod_menu = _check(cheat, "Mod menu", "Touche F8 en jeu : or, améliorations, poissons, manches")
	_mod_menu.toggled.connect(func(on: bool) -> void:
		GameOptions.mod_menu = on
		if not on:
			Cheats.reset()
		_commit())

	var back := UITheme.icon_button(&"check", "Terminé", 260.0, &"Primary", 20, 21)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(func() -> void: closed.emit())
	box.add_child(back)
	refresh()


func _column(parent: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	parent.add_child(col)
	return col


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
	_flashes.set_pressed_no_signal(GameOptions.reduce_flashes)
	_hints.set_pressed_no_signal(GameOptions.show_hints)
	_mod_menu.set_pressed_no_signal(GameOptions.mod_menu)
	_fps.set_pressed_no_signal(GameOptions.show_fps)
	_set_slider(_quality, float(GameOptions.quality))
	_set_slider(_brightness, GameOptions.brightness)
	_set_slider(_sensitivity, GameOptions.mouse_sensitivity)
	_set_slider(_fov, GameOptions.fov)
	_set_slider(_effects, GameOptions.volume_effects)
	_set_slider(_ambience, GameOptions.volume_ambience)


## Curseur avec son nom à gauche et sa valeur à droite (`format` : nombre vers texte).
## `value_width` : largeur fixe du texte de la valeur, pour que le panneau ne change pas de taille.
func _slider(parent: Control, text: String, from: float, to: float, step: float, format: Callable,
		value_width: float = 52.0) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	var name_l := UITheme.make_label(text, 21, 1.0, &"bold")
	name_l.custom_minimum_size = Vector2(232.0, 0.0)  # les curseurs s'alignent entre eux
	row.add_child(name_l)
	var slider := HSlider.new()
	slider.min_value = from
	slider.max_value = to
	slider.step = step
	slider.custom_minimum_size = Vector2(200.0, 32.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.accessibility_name = text
	row.add_child(slider)
	var value := UITheme.make_label("", 18, 0.6, &"bold")
	value.custom_minimum_size = Vector2(value_width, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	slider.value_changed.connect(func(v: float) -> void: value.text = format.call(v))
	slider.set_meta(&"value_label", value)
	slider.set_meta(&"format", format)
	return slider


func _set_slider(slider: HSlider, v: float) -> void:
	slider.set_value_no_signal(v)
	(slider.get_meta(&"value_label") as Label).text = (slider.get_meta(&"format") as Callable).call(v)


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
