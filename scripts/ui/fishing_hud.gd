class_name FishingHUD
extends Control
## Interface de pêche : invite « E » près d'un spot, jauge de lancer, « ! » de touche, jauges de combat,
## messages (Parfait !, Raté…), combo et carte du poisson pêché. Rien ne masque le bouchon.

## Jauge dessinée à la main : lancer (0), tension (1) ou progression (2).
class GaugeBar:
	extends Control
	var mode: int = 0
	var value: float = 0.0
	var zone_center: float = 0.5
	var zone_width: float = 0.3
	var danger: float = 0.0
	var pulse: float = 0.0

	func _draw() -> void:
		var pal: Palette = Palette.get_default()
		var h: float = size.y
		_round(Rect2(Vector2.ZERO, size), Color(pal.text, 0.14))
		match mode:
			0:
				_round(Rect2(Vector2(size.x * 0.9, 0.0), Vector2(size.x * 0.1, h)), Color(Rarities.color(&"legendaire"), 0.55))
				_round(Rect2(Vector2.ZERO, Vector2(maxf(h, size.x * value), h)),
					Rarities.color(&"legendaire") if value >= 0.9 else pal.accent)
			1:
				var red := Color(pal.accent.darkened(0.1), 0.45 + 0.4 * danger * (0.5 + 0.5 * sin(pulse * 20.0)))
				_round(Rect2(Vector2(size.x * 0.92, 0.0), Vector2(size.x * 0.08, h)), red)
				var z0: float = clampf(zone_center - zone_width * 0.5, 0.0, 1.0) * size.x
				var z1: float = clampf(zone_center + zone_width * 0.5, 0.0, 1.0) * size.x
				_round(Rect2(Vector2(z0, 0.0), Vector2(z1 - z0, h)), pal.grass.lightened(0.15))
				var x: float = clampf(value, 0.0, 1.0) * size.x
				draw_rect(Rect2(Vector2(x - 3.0, -6.0), Vector2(6.0, h + 12.0)), pal.text)
				draw_circle(Vector2(x, -8.0), 7.0, pal.text)
			2:
				_round(Rect2(Vector2.ZERO, Vector2(maxf(h, size.x * value), h)), pal.water_shallow.darkened(0.15))
				# Petit poisson qui avance vers la droite (vers le pêcheur).
				var c := Vector2(clampf(size.x * value, 14.0, size.x - 14.0), h * 0.5)
				draw_colored_polygon(PackedVector2Array([c + Vector2(10, 0), c + Vector2(0, -6), c + Vector2(-8, 0), c + Vector2(0, 6)]), pal.panel)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-14, -6), c + Vector2(-14, 6)]), pal.panel)

	func _round(r: Rect2, col: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(size.y * 0.5))
		sb.corner_detail = 6
		draw_style_box(sb, r)


var _pal: Palette
var _prompt: PanelContainer
var _prompt_label: Label
var _gauge_panel: PanelContainer
var _gauge_title: Label
var _power_bar: GaugeBar
var _progress_bar: GaugeBar
var _tension_bar: GaugeBar
var _bang: Label
var _combo: PanelContainer
var _combo_label: Label
var _toast: Label
var _card: PanelContainer
var _card_tween: Tween
var _feedback_layer: Control
var _bobber_screen: Vector2 = Vector2(-1000.0, -1000.0)
var _bobber_visible: bool = false
var _time: float = 0.0
## Largeur occupée à droite par d'autres panneaux (boutique) : la carte de prise se décale.
var right_inset: float = 0.0


func _ready() -> void:
	_pal = Palette.get_default()
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_prompt()
	_build_gauges()
	_build_combo()
	_build_card()
	_bang = _outlined_label("!", 84, _pal.accent)
	_bang.visible = false
	_bang.pivot_offset = Vector2(20.0, 50.0)
	add_child(_bang)
	_toast = _outlined_label("", 40, _pal.text)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.position.y = 40.0
	_toast.modulate.a = 0.0
	add_child(_toast)
	_feedback_layer = Control.new()
	_feedback_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_feedback_layer)


func _process(delta: float) -> void:
	_time += delta
	if _bang.visible:
		_bang.position = _bobber_screen + Vector2(-18.0, -105.0)
		_bang.scale = Vector2.ONE * (1.0 + 0.12 * sin(_time * 18.0))
	_tension_bar.pulse = _time
	if _tension_bar.danger > 0.0:
		_tension_bar.queue_redraw()


## Position du bouchon à l'écran (mise à jour par la scène principale).
func track_bobber(screen_pos: Vector2, on_screen: bool) -> void:
	_bobber_screen = screen_pos
	_bobber_visible = on_screen


# --- Balade -------------------------------------------------------------------

## Invite « E » (texte vide pour la masquer).
func show_prompt(text: String) -> void:
	if text.is_empty():
		if _prompt.visible:
			_prompt.visible = false
		return
	if _prompt_label.text != text:
		_prompt_label.text = text
		_prompt.reset_size()
	# À droite du pêcheur, ou à sa gauche quand la boutique occupe le côté droit.
	var view: Vector2 = get_viewport_rect().size
	var right_x: float = view.x * 0.5 + 150.0
	_prompt.position = Vector2(right_x if right_x + _prompt.size.x < view.x - right_inset - 24.0
		else view.x * 0.5 - 150.0 - _prompt.size.x, view.y * 0.5 + 60.0 - _prompt.size.y * 0.5)
	if not _prompt.visible:
		_prompt.visible = true
		_pop_in(_prompt)


func show_spot_title(text: String) -> void:
	_toast.text = text
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(1.8)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)


# --- Pêche --------------------------------------------------------------------

func set_power(power: float) -> void:
	if power < 0.0:
		_hide_gauges()
		return
	_show_gauges("Puissance du lancer")
	if not _power_bar.visible:
		_power_bar.visible = true
		_progress_bar.visible = false
		_tension_bar.visible = false
		_gauge_panel.reset_size()
	_power_bar.value = power
	_power_bar.queue_redraw()


func set_fight(tension: float, zone_center: float, zone_width: float, progress: float, danger: float) -> void:
	if progress <= 0.0 and tension <= 0.0:
		_hide_gauges()
		return
	_show_gauges("Garde la tension dans le vert")
	if _power_bar.visible or not _tension_bar.visible:
		_power_bar.visible = false
		_progress_bar.visible = true
		_tension_bar.visible = true
		_gauge_panel.reset_size()
	_tension_bar.value = tension
	_tension_bar.zone_center = zone_center
	_tension_bar.zone_width = zone_width
	_tension_bar.danger = danger
	_progress_bar.value = progress
	_tension_bar.queue_redraw()
	_progress_bar.queue_redraw()


func set_bite(open: bool) -> void:
	_bang.visible = open and _bobber_visible
	if open:
		_bang.modulate.a = 1.0


func set_combo(count: int, multiplier: float) -> void:
	if count <= 0:
		if _combo.visible:
			var tw := create_tween()
			tw.tween_property(_combo, "modulate:a", 0.0, 0.25)
			tw.tween_callback(func() -> void: _combo.visible = false)
		return
	_combo_label.text = "Combo  ×%s   ·   %d d'affilée" % [fr(multiplier, 2), count]
	_combo.visible = true
	_combo.modulate.a = 1.0
	_pop_in(_combo)


## Message bref qui monte et s'efface ; près du bouchon s'il est à l'écran, sinon au centre.
func show_feedback(text: String, kind: StringName, screen_pos: Vector2, on_screen: bool) -> void:
	var col: Color = _pal.text
	match kind:
		&"perfect":
			col = Rarities.color(&"legendaire").darkened(0.1)
		&"good":
			col = _pal.grass.darkened(0.35)
		&"bad":
			col = _pal.accent.darkened(0.2)
	# Le nouveau message remplace les précédents.
	for old: Node in _feedback_layer.get_children():
		var oc := old as Control
		oc.create_tween().tween_property(oc, "modulate:a", 0.0, 0.12).finished.connect(oc.queue_free)
	var l := _outlined_label(text, 40, col)
	_feedback_layer.add_child(l)
	var view: Vector2 = get_viewport_rect().size
	var at: Vector2 = screen_pos if on_screen else view * Vector2(0.5, 0.4)
	l.reset_size()
	at.x = clampf(at.x - l.size.x * 0.5, 24.0, view.x - l.size.x - 24.0)
	at.y = clampf(at.y - 190.0, 90.0, view.y - 260.0)
	l.position = at
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.6, 0.6)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", at.y - 40.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


## Carte du poisson pêché : rareté, nom, taille, poids, record, Parfait et combo. Non bloquante.
func show_catch(info: Dictionary) -> void:
	var fish: FishData = info["fish"]
	for c: Node in _card.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	top.add_child(_chip("%s  %s" % [Rarities.symbol(fish.rarity), Rarities.display_name(fish.rarity)],
		Rarities.color(fish.rarity), _pal.panel))
	if info["first"]:
		top.add_child(_chip("Nouvelle espèce !", _pal.accent, _pal.panel))
	elif info["record"]:
		top.add_child(_chip("Record !", Rarities.color(&"legendaire"), _pal.text))
	var muts: Array = info.get("mutations", [])
	if not muts.is_empty():
		var mrow := HBoxContainer.new()
		mrow.add_theme_constant_override("separation", 8)
		box.add_child(mrow)
		for m: Variant in muts:
			mrow.add_child(_chip("%s  ×%s" % [Mutations.display_name(m), fr(Mutations.multiplier_of(m), 0)],
				Mutations.color(m), _pal.text))
	var name_l := UITheme.make_label(fish.display_name, 46)
	box.add_child(name_l)
	box.add_child(UITheme.make_label("%s cm   ·   %s" % [fr(info["length_cm"], 1), weight_text(info["weight_kg"])], 28, 0.8))
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 8)
	box.add_child(tags)
	if info["perfect"]:
		tags.add_child(_chip("Parfait  +25 %", Color(Rarities.color(&"legendaire"), 0.3), _pal.text))
	if info["lucky"]:
		tags.add_child(_chip("Lancer parfait", Color(Rarities.color(&"legendaire"), 0.3), _pal.text))
	if int(info["combo"]) > 1:
		tags.add_child(_chip("Combo ×%s" % fr(info["combo_multiplier"], 2), Color(_pal.accent, 0.25), _pal.text))
	var rank_up: int = int(info.get("rank_up", 0))
	if rank_up > 1:
		box.add_child(_chip("Aquapédia : rang %s !" % CatchTable.RANK_NAMES[rank_up],
			CatchTable.RANK_COLORS[rank_up], _pal.text))
	if info.has("value"):
		var gold: Color = Rarities.color(&"legendaire")
		if info.get("stored", true):
			var value_row := HBoxContainer.new()
			value_row.add_theme_constant_override("separation", 10)
			box.add_child(value_row)
			var v := UITheme.make_label("+%s pièces" % (info["value"] as BigNumber).format(), 30)
			v.add_theme_color_override("font_color", gold.darkened(0.3))
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			value_row.add_child(v)
			value_row.add_child(UITheme.make_label("Bourriche %d / %d" % [info["creel"], info["capacity"]], 20, 0.6))
		else:
			box.add_child(_chip("Bourriche pleine : relâché. Va vendre au comptoir !", _pal.accent, _pal.panel, 20))
	_card.visible = true
	_card.reset_size()
	var view: Vector2 = get_viewport_rect().size
	var rest := Vector2(view.x - _card.size.x - 48.0 - right_inset, 150.0)
	_card.position = rest + Vector2(60.0, 0.0)
	_card.modulate.a = 0.0
	if _card_tween != null:
		_card_tween.kill()
	_card_tween = create_tween()
	_card_tween.tween_property(_card, "position", rest, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_card_tween.parallel().tween_property(_card, "modulate:a", 1.0, 0.2)
	_card_tween.tween_interval(3.6)
	_card_tween.tween_property(_card, "modulate:a", 0.0, 0.5)
	_card_tween.tween_callback(func() -> void: _card.visible = false)


func hide_catch() -> void:
	if not _card.visible:
		return
	if _card_tween != null:
		_card_tween.kill()
	_card_tween = create_tween()
	_card_tween.tween_property(_card, "modulate:a", 0.0, 0.2)
	_card_tween.tween_callback(func() -> void: _card.visible = false)


## Tout masquer (en quittant un spot ou en revenant au menu).
func clear_fishing() -> void:
	_hide_gauges()
	_combo.visible = false
	set_bite(false)
	hide_catch()
	for c: Node in _feedback_layer.get_children():
		c.queue_free()


# --- Construction ---------------------------------------------------------

func _build_prompt() -> void:
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", UITheme.box(_pal.panel, 22, 0.16, 14))
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_prompt.add_child(row)
	var key := _chip(InputSetup.key_label(KEY_E), _pal.text, _pal.panel, 26)
	key.custom_minimum_size = Vector2(46.0, 0.0)
	row.add_child(key)
	_prompt_label = UITheme.make_label("", 26)
	row.add_child(_prompt_label)
	add_child(_prompt)
	# À droite du pêcheur (vue à la 3e personne), sans masquer la silhouette ni le rappel des commandes.
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.position += Vector2(150.0, 60.0)
	_prompt.visible = false


func _build_gauges() -> void:
	_gauge_panel = PanelContainer.new()
	_gauge_panel.add_theme_stylebox_override("panel", UITheme.box(_pal.panel, 22, 0.16, 18))
	_gauge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_gauge_panel.add_child(box)
	_gauge_title = UITheme.make_label("", 22, 0.75)
	_gauge_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_gauge_title)
	_power_bar = _bar(0, 26.0)
	_progress_bar = _bar(2, 18.0)
	_tension_bar = _bar(1, 26.0)
	for b: GaugeBar in [_power_bar, _progress_bar, _tension_bar]:
		box.add_child(b)
	add_child(_gauge_panel)
	_gauge_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_gauge_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gauge_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_gauge_panel.position.y -= 130.0
	_gauge_panel.visible = false


func _bar(mode: int, height: float) -> GaugeBar:
	var b := GaugeBar.new()
	b.mode = mode
	b.custom_minimum_size = Vector2(520.0, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _build_combo() -> void:
	_combo = PanelContainer.new()
	_combo.add_theme_stylebox_override("panel", UITheme.box(_pal.panel, 20, 0.14, 12))
	_combo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_label = UITheme.make_label("", 24)
	_combo.add_child(_combo_label)
	add_child(_combo)
	_combo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_combo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_combo.position.y += 110.0
	_combo.visible = false


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UITheme.box(_pal.panel, 26, 0.18, 26))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(400.0, 0.0)
	_card.visible = false
	add_child(_card)


func _show_gauges(title: String) -> void:
	_gauge_title.text = title
	if not _gauge_panel.visible:
		_gauge_panel.visible = true
		_pop_in(_gauge_panel)


func _hide_gauges() -> void:
	_gauge_panel.visible = false


func _chip(text: String, bg: Color, fg: Color, font_size: int = 20) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UITheme.box(bg, 12, 0.0, 6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UITheme.make_label(text, font_size)
	l.add_theme_color_override("font_color", fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _outlined_label(text: String, font_size: int, col: Color) -> Label:
	var l := UITheme.make_label(text, font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", _pal.panel)
	l.add_theme_constant_override("outline_size", 12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _pop_in(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(0.9, 0.9)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Formats français -------------------------------------------------------

static func fr(v: float, decimals: int) -> String:
	return (("%." + str(decimals) + "f") % v).replace(".", ",")


static func weight_text(kg: float) -> String:
	if kg < 1.0:
		return "%d g" % roundi(kg * 1000.0)
	return "%s kg" % fr(kg, 2)
