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
		_round(Rect2(Vector2.ZERO, size), UITheme.paper3())
		match mode:
			0:
				var perfect: float = EconomyManager.perfect_cast_threshold()
				_round(Rect2(Vector2(size.x * perfect, 0.0), Vector2(size.x * (1.0 - perfect), h)), Color(UITheme.gold(), 0.45))
				_round(Rect2(Vector2.ZERO, Vector2(maxf(h, size.x * value), h)),
					UITheme.gold() if value >= perfect else UITheme.coral())
				# Repères tous les 10 %.
				for i in range(1, 10):
					var tx: float = size.x * float(i) / 10.0
					draw_line(Vector2(tx, h * 0.3), Vector2(tx, h * 0.7), Color(1, 1, 1, 0.35), 2.0)
			1:
				var red := Color(pal.accent.darkened(0.1), 0.45 + 0.4 * danger
					* (0.5 if GameOptions.reduce_flashes else 0.5 + 0.5 * sin(pulse * 20.0)))
				_round(Rect2(Vector2(size.x * 0.92, 0.0), Vector2(size.x * 0.08, h)), red)
				var z0: float = clampf(zone_center - zone_width * 0.5, 0.0, 1.0) * size.x
				var z1: float = clampf(zone_center + zone_width * 0.5, 0.0, 1.0) * size.x
				_round(Rect2(Vector2(z0, 0.0), Vector2(z1 - z0, h)), UITheme.leaf().lightened(0.25))
				var x: float = clampf(value, 0.0, 1.0) * size.x
				var in_zone: bool = x >= z0 and x <= z1
				var needle: Color = UITheme.ink() if in_zone else UITheme.deep(UITheme.coral(), 0.15)
				_round(Rect2(Vector2(x - 4.0, -7.0), Vector2(8.0, h + 14.0)), needle)
				draw_circle(Vector2(x, -9.0), 8.0, needle)
				draw_circle(Vector2(x, -9.0), 3.2, UITheme.paper())
			2:
				_round(Rect2(Vector2.ZERO, Vector2(maxf(h, size.x * value), h)), UITheme.teal())
				# Petit poisson qui avance vers la droite (vers le pêcheur).
				var c := Vector2(clampf(size.x * value, 14.0, size.x - 14.0), h * 0.5)
				draw_colored_polygon(PackedVector2Array([c + Vector2(10, 0), c + Vector2(0, -6), c + Vector2(-8, 0), c + Vector2(0, 6)]), pal.panel)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-14, -6), c + Vector2(-14, 6)]), pal.panel)

	func _round(r: Rect2, col: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(minf(r.size.x, r.size.y) * 0.5))
		sb.corner_detail = 6
		sb.anti_aliasing_size = 0.6
		draw_style_box(sb, r)


var _pal: Palette
var _prompt: PanelContainer
var _prompt_label: Label
var _gauge_panel: PanelContainer
var _gauge_title: Label
var _gauge_icon: UIIcon
var _gauge_left: Label
var _gauge_right: Label
var _fight_labels: HBoxContainer
## Annonce d'un coup de force (« Il file ! ») : remplace le titre de la jauge un court moment.
var _cue_text: String = ""
var _cue_until: float = -1.0
var _power_bar: GaugeBar
var _progress_bar: GaugeBar
var _tension_bar: GaugeBar
var _bang: Label
var _combo: PanelContainer
var _combo_label: Label
var _combo_sub: Label
var _toast: PanelContainer
var _toast_label: Label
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
	_bang = _outlined_label("!", 92, UITheme.coral())
	_bang.visible = false
	_bang.pivot_offset = Vector2(20.0, 50.0)
	add_child(_bang)
	_toast = PanelContainer.new()
	var tsb: StyleBoxFlat = UITheme.hud_box(10.0, 999)
	tsb.content_margin_left = 24
	tsb.content_margin_right = 24
	_toast.add_theme_stylebox_override("panel", tsb)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = UITheme.make_label("", 26, 1.0, &"black")
	_toast.add_child(_toast_label)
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
		_bang.scale = Vector2.ONE * (1.0 if GameOptions.reduce_flashes else 1.0 + 0.12 * sin(_time * 18.0))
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
	_toast_label.text = text
	_toast.reset_size()
	_toast.position = Vector2((get_viewport_rect().size.x - _toast.size.x) * 0.5, 164.0)  # sous le combo et les annonces
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(1.8)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)


# --- Pêche --------------------------------------------------------------------

func set_power(power: float) -> void:
	if power < 0.0:
		_hide_gauges()
		return
	_show_gauges("Puissance du lancer", &"rod")
	if not _power_bar.visible:
		_power_bar.visible = true
		_progress_bar.visible = false
		_tension_bar.visible = false
		_fight_labels.visible = false
		_gauge_panel.reset_size()
	var perfect: bool = power >= EconomyManager.perfect_cast_threshold()
	_gauge_right.text = "Lancer parfait !" if perfect else "%d %%" % roundi(power * 100.0)
	_gauge_right.add_theme_color_override("font_color", UITheme.gold_ink() if perfect else UITheme.ink(0.55))
	_power_bar.value = power
	_power_bar.queue_redraw()


func set_fight(tension: float, zone_center: float, zone_width: float, progress: float, danger: float) -> void:
	if progress <= 0.0 and tension <= 0.0:
		_hide_gauges()
		return
	var cue_on: bool = _time < _cue_until
	_show_gauges(_cue_text if cue_on else "Garde la tension dans le vert", &"fish")
	_gauge_title.add_theme_color_override("font_color", UITheme.gold_ink() if cue_on else UITheme.ink(0.8))
	if _power_bar.visible or not _tension_bar.visible:
		_power_bar.visible = false
		_progress_bar.visible = true
		_tension_bar.visible = true
		_fight_labels.visible = true
		_gauge_panel.reset_size()
	_gauge_right.text = "%d %%" % roundi(progress * 100.0)
	_gauge_right.add_theme_color_override("font_color", UITheme.deep(UITheme.teal(), 0.1))
	_tension_bar.value = tension
	_tension_bar.zone_center = zone_center
	_tension_bar.zone_width = zone_width
	_tension_bar.danger = danger
	_progress_bar.value = progress
	_tension_bar.queue_redraw()
	_progress_bar.queue_redraw()


## Annonce un coup de force dans le titre de la jauge de combat, pendant 1,8 s.
func set_fight_cue(text: String) -> void:
	if text == "":
		return
	_cue_text = text
	_cue_until = _time + 1.8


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
	_combo_label.text = "×%s" % fr(multiplier, 2)
	_combo_sub.text = "%d d'affilée" % count
	_combo.visible = true
	_combo.modulate.a = 1.0
	_pop_in(_combo)


## Message bref qui monte et s'efface ; près du bouchon s'il est à l'écran, sinon au centre.
func show_feedback(text: String, kind: StringName, screen_pos: Vector2, on_screen: bool) -> void:
	var col: Color = UITheme.ink()
	match kind:
		&"perfect":
			col = UITheme.gold_ink()
		&"good":
			col = UITheme.deep(UITheme.leaf(), 0.2)
		&"bad":
			col = UITheme.deep(UITheme.coral(), 0.2)
	# Le nouveau message remplace les précédents.
	for old: Node in _feedback_layer.get_children():
		var oc := old as Control
		oc.create_tween().tween_property(oc, "modulate:a", 0.0, 0.12).finished.connect(oc.queue_free)
	var l := _outlined_label(text, 42, col)
	_feedback_layer.add_child(l)
	var view: Vector2 = get_viewport_rect().size
	var at: Vector2 = screen_pos if on_screen else view * Vector2(0.5, 0.4)
	l.reset_size()
	at.x = clampf(at.x - l.size.x * 0.5, 24.0, view.x - l.size.x - 24.0)
	# Assez bas pour ne jamais passer sous les annonces du haut (défis, déblocages : jusqu'à ~150 px).
	at.y = clampf(at.y - 190.0, 200.0, view.y - 260.0)
	l.position = at
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.6, 0.6)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", at.y - 40.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


## Carte du poisson pêché : bandeau de rareté, nom, taille, poids, mutation, bonus, valeur. Non bloquante.
func show_catch(info: Dictionary) -> void:
	var fish: FishData = info["fish"]
	for c: Node in _card.get_children():
		c.queue_free()
	var rcol: Color = Rarities.color(fish.rarity)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	_card.add_child(outer)
	# Bandeau de rareté.
	var band := PanelContainer.new()
	var bsb := UITheme.box(rcol, 0, 0.0, 12.0)
	bsb.corner_radius_top_left = 24
	bsb.corner_radius_top_right = 24
	bsb.content_margin_left = 22
	bsb.content_margin_right = 18
	band.add_theme_stylebox_override("panel", bsb)
	outer.add_child(band)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	band.add_child(brow)
	brow.add_child(UIIcon.rarity(fish.rarity, 22, Color.WHITE))
	var rname := UITheme.eyebrow(Rarities.display_name(fish.rarity), Color.WHITE, 15)
	rname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(rname)
	if info["first"]:
		brow.add_child(UITheme.pill("NOUVELLE ESPÈCE", Color.WHITE, rcol.darkened(0.35), 12, &"eyebrow"))
	elif info["record"]:
		brow.add_child(UITheme.icon_pill(&"trophy", "Record", Color.WHITE, rcol.darkened(0.35), 13))
	# Corps.
	var body := MarginContainer.new()
	for side: String in ["margin_left", "margin_right"]:
		body.add_theme_constant_override(side, 24)
	body.add_theme_constant_override("margin_top", 14)
	body.add_theme_constant_override("margin_bottom", 20)
	outer.add_child(body)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	body.add_child(box)
	var muts: Array = info.get("mutations", [])
	if not muts.is_empty():
		var mrow := HBoxContainer.new()
		mrow.add_theme_constant_override("separation", 6)
		box.add_child(mrow)
		for m: Variant in muts:
			mrow.add_child(UITheme.icon_pill(&"sparkle", "%s  ×%s" % [Mutations.display_name(m), fr(Mutations.multiplier_of(m), 0)],
				Mutations.color(m), UITheme.ink(), 14))
	box.add_child(UITheme.title(fish.display_name, 42))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 18)
	box.add_child(stats)
	stats.add_child(_stat(&"ruler", "%s cm" % fr(info["length_cm"], 1)))
	stats.add_child(_stat(&"weight", weight_text(info["weight_kg"])))
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 6)
	tags.add_theme_constant_override("v_separation", 6)
	var gold_soft := Color(UITheme.gold(), 0.25)
	if info["perfect"]:
		var perfect: String = "Parfait +10 %" if info.get("boss", false) else "Parfait +25 %"
		tags.add_child(UITheme.icon_pill(&"hook", perfect, gold_soft, UITheme.deep(UITheme.gold_ink(), 0.2), 14))
	if info["lucky"]:
		tags.add_child(UITheme.icon_pill(&"clover", "Lancer parfait", Color(UITheme.leaf(), 0.18), UITheme.deep(UITheme.leaf(), 0.3), 14))
	if int(info["combo"]) > 1:
		tags.add_child(UITheme.icon_pill(&"flame", "Combo ×%s" % fr(info["combo_multiplier"], 2), Color(UITheme.coral(), 0.18),
			UITheme.deep(UITheme.coral(), 0.3), 14))
	var rank_up: int = int(info.get("rank_up", 0))
	if rank_up > 1:
		tags.add_child(UITheme.icon_pill(&"medal", "Aquapédia : %s" % CatchTable.RANK_NAMES[rank_up],
			Color(CatchTable.RANK_COLORS[rank_up], 0.3), UITheme.ink(), 14))
	if tags.get_child_count() > 0:
		box.add_child(tags)
	if info.has("value"):
		box.add_child(UITheme.divider())
		var value_row := HBoxContainer.new()
		value_row.add_theme_constant_override("separation", 8)
		box.add_child(value_row)
		value_row.add_child(UIIcon.make(&"coin", 30))
		var v := UITheme.make_label("+%s" % (info["value"] as BigNumber).format(), 32, 1.0, &"black")
		v.add_theme_color_override("font_color", UITheme.gold_ink())
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value_row.add_child(v)
	_card.visible = true
	_card.reset_size()
	var view: Vector2 = get_viewport_rect().size
	var rest := Vector2(view.x - _card.size.x - 32.0 - right_inset, 96.0)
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


func _stat(icon: StringName, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(UIIcon.make(icon, 22, UITheme.ink(0.45)))
	row.add_child(UITheme.make_label(text, 22, 0.8, &"bold"))
	return row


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
	var sb: StyleBoxFlat = UITheme.hud_box(10.0, 999)
	sb.content_margin_left = 12
	sb.content_margin_right = 22
	_prompt.add_theme_stylebox_override("panel", sb)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_prompt.add_child(row)
	row.add_child(UITheme.keycap(InputSetup.key_label(KEY_E), 22))
	_prompt_label = UITheme.make_label("", 24, 1.0, &"bold")
	row.add_child(_prompt_label)
	add_child(_prompt)
	# À droite du pêcheur (vue à la 3e personne), sans masquer la silhouette ni le rappel des commandes.
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.position += Vector2(150.0, 60.0)
	_prompt.visible = false


func _build_gauges() -> void:
	_gauge_panel = PanelContainer.new()
	_gauge_panel.add_theme_stylebox_override("panel", UITheme.hud_box(18.0, 22))
	_gauge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_gauge_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	_gauge_icon = UIIcon.make(&"rod", 20, UITheme.ink(0.55))
	head.add_child(_gauge_icon)
	_gauge_title = UITheme.make_label("", 19, 0.8, &"bold")
	_gauge_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_gauge_title)
	_gauge_right = UITheme.make_label("", 18, 0.55, &"black")
	head.add_child(_gauge_right)
	_power_bar = _bar(0, 24.0)
	_progress_bar = _bar(2, 16.0)
	_tension_bar = _bar(1, 24.0)
	box.add_child(_power_bar)
	box.add_child(_progress_bar)
	box.add_child(_tension_bar)
	_fight_labels = HBoxContainer.new()
	box.add_child(_fight_labels)
	var slack := UITheme.make_label("Ligne détendue", 14, 0.62, &"bold")
	slack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fight_labels.add_child(slack)
	var snap := UITheme.make_label("Casse !", 14, 1.0, &"bold")
	snap.add_theme_color_override("font_color", UITheme.deep(UITheme.coral(), 0.15))
	_fight_labels.add_child(snap)
	add_child(_gauge_panel)
	_gauge_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_gauge_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gauge_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_gauge_panel.position.y -= 120.0
	_gauge_panel.visible = false


func _bar(mode: int, height: float) -> GaugeBar:
	var b := GaugeBar.new()
	b.mode = mode
	b.custom_minimum_size = Vector2(540.0, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _build_combo() -> void:
	_combo = PanelContainer.new()
	var sb: StyleBoxFlat = UITheme.hud_box(8.0, 999)
	sb.content_margin_left = 14
	sb.content_margin_right = 20
	_combo.add_theme_stylebox_override("panel", sb)
	_combo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_combo.add_child(row)
	row.add_child(UIIcon.make(&"flame", 26, UITheme.coral()))
	row.add_child(UITheme.eyebrow("Combo", UITheme.ink(0.68), 14))
	_combo_label = UITheme.make_label("", 26, 1.0, &"black")
	_combo_label.add_theme_color_override("font_color", UITheme.deep(UITheme.coral(), 0.2))
	row.add_child(_combo_label)
	_combo_sub = UITheme.make_label("", 16, 0.55, &"bold")
	row.add_child(_combo_sub)
	add_child(_combo)
	_combo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_combo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_combo.position.y += 24.0
	_combo.visible = false


func _build_card() -> void:
	_card = PanelContainer.new()
	var sb := UITheme.panel_box(0.0, 24)
	_card.add_theme_stylebox_override("panel", sb)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(420.0, 0.0)
	_card.visible = false
	add_child(_card)


func _show_gauges(title: String, icon: StringName) -> void:
	_gauge_title.text = title
	_gauge_icon.set_icon(icon, UITheme.ink(0.55))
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
	var l := UITheme.make_label(text, font_size, 1.0, &"black")
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", UITheme.paper())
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
