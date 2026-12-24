class_name FishingHUD
extends Control
## Interface de pêche : invite « E » près d'un spot, jauge de lancer, messages, série de prises et fiche du poisson.
## La descente a son propre affichage (DescentUI).

## Jauge du lancer, tracée à l'encre : une ligne graduée, la zone du lancer parfait à la cire.
class GaugeBar:
	extends Control
	var value: float = 0.0

	func _draw() -> void:
		var mid: float = size.y * 0.5
		var perfect: float = EconomyManager.perfect_cast_threshold()
		var zone := Rect2(size.x * perfect, 0.0, size.x * (1.0 - perfect), size.y)
		draw_rect(zone, Color(UITheme.wax(), 0.22))
		for x: float in [zone.position.x, zone.end.x]:
			draw_line(Vector2(x, -2.0), Vector2(x, size.y + 2.0), Color(UITheme.wax(), 0.75), 2.0, true)
		draw_line(Vector2(0.0, mid), Vector2(size.x, mid), UITheme.ink(0.45), 1.6, true)
		for i in range(1, 10):  # repères tous les 10 %
			var tx: float = size.x * float(i) / 10.0
			draw_line(Vector2(tx, mid - 4.0), Vector2(tx, mid + 4.0), UITheme.ink(0.45), 1.4, true)
		var col: Color = UITheme.wax() if value >= perfect else UITheme.ink()
		var x1: float = size.x * value
		draw_line(Vector2(0.0, mid), Vector2(x1, mid), col, 5.0, true)
		draw_line(Vector2(x1, -7.0), Vector2(x1, size.y + 7.0), UITheme.shade(0.7), 7.0, true)
		draw_line(Vector2(x1, -6.0), Vector2(x1, size.y + 6.0), col, 3.0, true)
		var top := Vector2(x1, -11.0)
		draw_colored_polygon(PackedVector2Array([top + Vector2(0, -7), top + Vector2(6, 0), top + Vector2(0, 7), top + Vector2(-6, 0)]), col)


var _prompt: PanelContainer
var _prompt_label: Label
var _gauge_panel: PanelContainer
var _gauge_title: Label
var _gauge_right: Label
var _power_bar: GaugeBar
var _combo: PanelContainer
var _combo_label: Label
var _combo_sub: Label
var _toast: PanelContainer
var _toast_label: Label
var _card: PanelContainer
var _card_tween: Tween
var _feedback_layer: Control


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_prompt()
	_build_gauges()
	_build_combo()
	_build_card()
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", UITheme.wash_box(18.0, 2.0))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = UITheme.on_night(UITheme.title("", 40))
	_toast.add_child(_toast_label)
	_toast.modulate.a = 0.0
	add_child(_toast)
	_feedback_layer = Control.new()
	_feedback_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_feedback_layer)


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
	# À droite du pêcheur, sans masquer sa silhouette ni sortir de l'écran.
	var view: Vector2 = get_viewport_rect().size
	_prompt.position = Vector2(minf(view.x * 0.5 + 170.0, view.x - _prompt.size.x - 40.0), view.y * 0.5 + 60.0 - _prompt.size.y * 0.5)
	if not _prompt.visible:
		_prompt.visible = true
		_fade_in(_prompt)


func show_spot_title(text: String) -> void:
	UITheme.set_title(_toast_label, text)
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
	_show_gauges("Puissance du lancer")
	var perfect: bool = power >= EconomyManager.perfect_cast_threshold()
	_gauge_right.text = "Lancer parfait !" if perfect else "%d %%" % roundi(power * 100.0)
	_gauge_right.add_theme_color_override("font_color", UITheme.wax() if perfect else UITheme.ink(0.8))
	_power_bar.value = power
	_power_bar.queue_redraw()


func set_combo(count: int, multiplier: float) -> void:
	if count <= 0:
		if _combo.visible:
			var tw := create_tween()
			tw.tween_property(_combo, "modulate:a", 0.0, 0.25)
			tw.tween_callback(func() -> void: _combo.visible = false)
		return
	_combo_label.text = "×%s" % fr(multiplier, 2)
	_combo_sub.text = "%d prise%s d'affilée" % [count, "s" if count > 1 else ""]
	_combo.visible = true
	_fade_in(_combo)


## Message bref qui monte et s'efface ; près du bouchon s'il est à l'écran, sinon au centre.
func show_feedback(text: String, kind: StringName, screen_pos: Vector2, on_screen: bool) -> void:
	var col: Color = UITheme.ink()
	match kind:
		&"perfect":
			col = UITheme.wax()
		&"good":
			col = UITheme.lichen()
		&"bad":
			col = UITheme.ember()
	# Le nouveau message remplace les précédents.
	for old: Node in _feedback_layer.get_children():
		var oc := old as Control
		oc.create_tween().tween_property(oc, "modulate:a", 0.0, 0.12).finished.connect(oc.queue_free)
	var l := _outlined_label(text, 48, col)
	_feedback_layer.add_child(l)
	var view: Vector2 = get_viewport_rect().size
	var at: Vector2 = screen_pos if on_screen else view * Vector2(0.5, 0.4)
	l.reset_size()
	at.x = clampf(at.x - l.size.x * 0.5, 24.0, view.x - l.size.x - 24.0)
	# Assez bas pour ne jamais passer sous les annonces du haut (défis, déblocages : jusqu'à ~150 px).
	at.y = clampf(at.y - 190.0, 200.0, view.y - 260.0)
	l.position = at
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.86, 0.86)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", at.y - 40.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


## Fiche du poisson pêché : rareté, nom, taille, poids, ce qui a compté, valeur. Non bloquante.
func show_catch(info: Dictionary) -> void:
	var fish: FishData = info["fish"]
	for c: Node in _card.get_children():
		_card.remove_child(c)
		c.queue_free()
	var rarity: StringName = info.get("rarity", fish.rarity)
	var rcol: Color = UITheme.rarity(rarity)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	box.add_child(head)
	var rname := UITheme.mark(StringName("r_" + String(rarity)), Rarities.display_name(rarity), rcol, 20, &"bold")
	if fish.boss:
		rname = UITheme.mark(&"r_mythique", "Boss", UITheme.ember(), 20, &"bold")
	rname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(rname)
	if info["first"]:
		head.add_child(UITheme.stamp("Nouvelle espèce"))
	elif info["record"]:
		head.add_child(UITheme.stamp("Record"))
	box.add_child(UITheme.title(fish.display_name, 46))
	for m: Variant in info.get("mutations", []):
		box.add_child(UITheme.mark(&"sparkle", "%s  ×%s" % [Mutations.display_name(m), fr(Mutations.multiplier_of(m), 0)],
			UITheme.muted(Mutations.color(m)), 22, &"bold"))
	box.add_child(UITheme.make_label("%s cm   ·   %s" % [fr(info["length_cm"], 1), weight_text(info["weight_kg"])], 24, 0.9))
	box.add_child(UITheme.make_label("%s, à %d m" % [info["layer"], int(info["depth"]) * DescentRules.METRES], 20, 0.78))
	box.add_child(UITheme.divider())
	if info["perfect"]:
		box.add_child(UITheme.mark(&"hook", "Lancer parfait", UITheme.ink(0.82)))
	if info.get("doubled", false):
		box.add_child(UITheme.mark(&"star", "Hameçon double : ×2", UITheme.ink(0.82)))
	if float(info.get("gold_eyes", 1.0)) > 1.0:
		box.add_child(UITheme.mark(&"eye", "Œil doré : or ×%d" % int(info["gold_eyes"]), UITheme.wax()))
	if int(info["combo"]) > 1:
		box.add_child(UITheme.mark(&"flame", "Série ×%s" % fr(info["combo_multiplier"], 2), UITheme.ink(0.82)))
	var rank_up: int = int(info.get("rank_up", 0))
	if rank_up > 1:
		box.add_child(UITheme.mark(&"medal", "Aquapédia : %s" % CatchTable.RANK_NAMES[rank_up], UITheme.muted(CatchTable.RANK_COLORS[rank_up])))
	if info.has("value"):
		box.add_child(UITheme.mark(&"coin", "+%s" % (info["value"] as BigNumber).format(), UITheme.wax(), 36, &"black"))
	_card.visible = true
	_card.reset_size()
	var rest := Vector2(get_viewport_rect().size.x - _card.size.x - 48.0, 104.0)
	_card.position = rest + Vector2(24.0, 0.0)
	_card.modulate.a = 0.0
	if _card_tween != null:
		_card_tween.kill()
	_card_tween = create_tween()
	_card_tween.tween_property(_card, "position", rest, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_card_tween.parallel().tween_property(_card, "modulate:a", 1.0, 0.25)
	_card_tween.tween_interval(4.6)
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
	hide_catch()
	for c: Node in _feedback_layer.get_children():
		c.queue_free()


# --- Construction ---------------------------------------------------------

func _build_prompt() -> void:
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", UITheme.wash_box())
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_prompt.add_child(row)
	row.add_child(UITheme.keycap(InputSetup.key_label(KEY_E), 23))
	_prompt_label = UITheme.on_night(UITheme.make_label("", 26, 1.0, &"bold"))
	row.add_child(_prompt_label)
	add_child(_prompt)
	_prompt.visible = false


func _build_gauges() -> void:
	_gauge_panel = PanelContainer.new()
	_gauge_panel.add_theme_stylebox_override("panel", UITheme.wash_box(14.0, 8.0))
	_gauge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	_gauge_panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_gauge_title = UITheme.on_night(UITheme.make_label("", 23))
	_gauge_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_gauge_title)
	_gauge_right = UITheme.on_night(UITheme.make_label("", 23, 1.0, &"black"))
	head.add_child(_gauge_right)
	_power_bar = GaugeBar.new()
	_power_bar.custom_minimum_size = Vector2(560.0, 20.0)
	_power_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_power_bar)
	add_child(_gauge_panel)
	_gauge_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_gauge_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gauge_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_gauge_panel.position.y -= 120.0
	_gauge_panel.visible = false


## Série de prises, en haut au centre.
func _build_combo() -> void:
	_combo = PanelContainer.new()
	_combo.add_theme_stylebox_override("panel", UITheme.wash_box())
	_combo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_combo.add_child(row)
	_combo_label = UITheme.on_night(UITheme.make_label("", 36, 1.0, &"black"))
	_combo_label.add_theme_color_override("font_color", UITheme.wax())
	row.add_child(_combo_label)
	_combo_sub = UITheme.on_night(UITheme.make_label("", 22, 0.85))
	_combo_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_combo_sub)
	add_child(_combo)
	_combo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_combo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_combo.position.y += 30.0
	_combo.visible = false


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UITheme.page_box(30.0, 20.0))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(430.0, 0.0)
	_card.visible = false
	add_child(_card)


func _show_gauges(title: String) -> void:
	_gauge_title.text = title
	if not _gauge_panel.visible:
		_gauge_panel.visible = true
		_fade_in(_gauge_panel)


func _hide_gauges() -> void:
	_gauge_panel.visible = false


func _outlined_label(text: String, font_size: int, col: Color) -> Label:
	var l := UITheme.colored(text, font_size, col, UITheme.title_weight(text))
	l.add_theme_color_override("font_outline_color", UITheme.shade(0.85))
	l.add_theme_constant_override("outline_size", 9)
	return l


func _fade_in(c: Control) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.16)


# --- Formats français -------------------------------------------------------

static func fr(v: float, decimals: int) -> String:
	return (("%." + str(decimals) + "f") % v).replace(".", ",")


static func weight_text(kg: float) -> String:
	if kg < 1.0:
		return "%d g" % roundi(kg * 1000.0)
	return "%s kg" % fr(kg, 2)
