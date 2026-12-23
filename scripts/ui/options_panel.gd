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
	custom_minimum_size = Vector2(1260.0, 0.0)
	add_theme_stylebox_override("panel", UITheme.page_box())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	box.add_child(UITheme.title("Options", 50))
	box.add_child(UITheme.divider())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 56)
	box.add_child(columns)
	var left: VBoxContainer = Sheet.column(columns, 1.0, 8)
	var right: VBoxContainer = Sheet.column(columns, 1.0, 8)

	var display := _section(left, "Affichage")
	_fullscreen = _check(display, "Plein écran", "")
	_fullscreen.toggled.connect(func(on: bool) -> void:
		GameOptions.fullscreen = on
		_commit())
	var quality_text := func(v: float) -> String:
		var i: int = roundi(v)
		return GameOptions.QUALITY_NAMES[i] if i > 0 \
			else "Auto · %s" % GameOptions.QUALITY_NAMES[GameOptions.detected_level()].to_lower()
	_quality = _slider(display, "Qualité graphique", 0.0, 3.0, 1.0, quality_text)
	_quality.tooltip_text = "Basse : pour les petits ordinateurs (moins d'herbe, ni ombres ni occlusion, image moins fine).\n" \
		+ "Moyenne : herbe allégée, ombres moins douces, sans occlusion. Haute : tout. Auto choisit selon la carte graphique."
	_quality.value_changed.connect(func(v: float) -> void:
		GameOptions.quality = roundi(v)
		_commit())
	_brightness = _slider(display, "Luminosité", GameOptions.BRIGHTNESS_MIN, GameOptions.BRIGHTNESS_MAX, 0.05,
		func(v: float) -> String: return "%d %%" % roundi(v * 100.0))
	_brightness.tooltip_text = "Éclaircit la nuit si ton écran est trop sombre. L'interface ne change pas."
	_brightness.value_changed.connect(func(v: float) -> void:
		GameOptions.brightness = v
		_commit())
	_first_person = _check(display, "Vue à la 1re personne", "Par défaut ; la touche V bascule en jeu")
	_first_person.toggled.connect(func(on: bool) -> void:
		GameOptions.first_person = on
		_commit())
	_fov = _slider(display, "Champ de vision", GameOptions.FOV_MIN, GameOptions.FOV_MAX, 1.0,
		func(v: float) -> String: return "%d°" % roundi(v))
	_fov.tooltip_text = "Pendant la balade, un peu plus large en 1re personne. La vue de pêche garde son cadrage."
	_fov.value_changed.connect(func(v: float) -> void:
		GameOptions.fov = v
		_commit())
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
	_sensitivity = _slider(controls, "Sensibilité de la souris", 0.3, 2.5, 0.05,
		func(v: float) -> String: return "×%s" % FishingHUD.fr(v, 2))
	_sensitivity.value_changed.connect(func(v: float) -> void:
		GameOptions.mouse_sensitivity = v
		_commit())
	_hints = _check(controls, "Rappel des touches", "En bas de l'écran ; la touche %s bascule en jeu" % InputSetup.key_label(KEY_H))
	_hints.toggled.connect(func(on: bool) -> void:
		GameOptions.show_hints = on
		_commit())

	# Sauvegarde : export et import par copier-coller.
	var save := _section(right, "Sauvegarde")
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 12)
	save.add_child(save_row)
	var export_b := UITheme.make_button("Exporter", 0.0)
	export_b.custom_minimum_size.y = 46.0
	export_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_b.tooltip_text = "Copie la sauvegarde dans le presse-papiers"
	export_b.pressed.connect(_export_save)
	save_row.add_child(export_b)
	var import_b := UITheme.make_button("Importer", 0.0)
	import_b.custom_minimum_size.y = 46.0
	import_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_b.tooltip_text = "Colle une sauvegarde depuis le presse-papiers"
	import_b.pressed.connect(_import_save)
	save_row.add_child(import_b)
	_save_status = Sheet.note("Copier-coller : garde une copie de ta partie où tu veux.", 18, 0.7)
	save.add_child(_save_status)

	var cheat := _section(right, "Essais")
	_fps = _check(cheat, "Compteur d'images", "En bas à gauche : images par seconde, qualité, rendu")
	_fps.toggled.connect(func(on: bool) -> void:
		GameOptions.show_fps = on
		_commit())
	_mod_menu = _check(cheat, "Mod menu", "Touche F8 en jeu : or, améliorations, poissons, manches")
	_mod_menu.toggled.connect(func(on: bool) -> void:
		GameOptions.mod_menu = on
		if not on:
			Cheats.reset()
		_commit())

	var foot := HBoxContainer.new()
	box.add_child(foot)
	foot.add_child(Sheet.key_hints([["Échap", "fermer  ·  les réglages sont enregistrés aussitôt"]]))
	var back := UITheme.make_button("Terminé", 240.0, &"Primary")
	back.pressed.connect(func() -> void: closed.emit())
	foot.add_child(back)
	refresh()


func _section(parent: Control, title: String) -> VBoxContainer:
	parent.add_child(UITheme.colored(title, 28, UITheme.wax(), &"title"))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	parent.add_child(UITheme.spacer(6.0))
	return box


## Choix du clavier ou de la manette à l'ouverture.
func focus_first() -> void:
	_fullscreen.grab_focus()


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
func _slider(parent: Control, text: String, from: float, to: float, step: float, format: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	parent.add_child(row)
	var name_l := UITheme.make_label(text, 22)
	name_l.custom_minimum_size = Vector2(232.0, 0.0)  # les curseurs s'alignent entre eux
	row.add_child(name_l)
	var slider := HSlider.new()
	slider.min_value = from
	slider.max_value = to
	slider.step = step
	slider.custom_minimum_size = Vector2(180.0, 32.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.accessibility_name = text
	row.add_child(slider)
	var value := UITheme.make_label("", 20, 0.85, &"bold")
	value.custom_minimum_size = Vector2(124.0, 0.0)  # tous les curseurs ont la même longueur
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
	col.add_theme_constant_override("separation", -4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(UITheme.make_label(text, 22))
	if sub != "":
		col.add_child(UITheme.make_label(sub, 18, 0.66))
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
