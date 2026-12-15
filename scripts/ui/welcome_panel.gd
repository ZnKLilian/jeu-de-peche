class_name WelcomePanel
extends Control
## Écran de retour : ce que les aides ont attrapé pendant l'absence (voir `EconomyManager.collect_offline`).
## Les prises sont déjà dans le vivier ; avec la vente rapide, on peut les vendre d'ici.

signal closed
## Le vivier vient d'être vendu (montant, position à l'écran du bouton).
signal sold(amount: BigNumber, at: Vector2)

var _panel: PanelContainer
var _box: VBoxContainer


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = UITheme.ink(0.3)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(30.0, 28))
	center.add_child(_panel)


## Affiche le bilan d'absence `report`.
func open(report: Dictionary) -> void:
	if _box != null:
		_box.free()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 16)
	_box.custom_minimum_size = Vector2(520.0, 0.0)
	_panel.add_child(_box)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	_box.add_child(head)
	head.add_child(UITheme.eyebrow("Content de te revoir"))
	head.add_child(UITheme.title("Pendant ton absence", 36))
	var away: String = duration_text(int(report["elapsed"]))
	if int(report["counted"]) < int(report["elapsed"]):
		away += " (%s comptées au plus)" % duration_text(int(report["counted"]))
	var when := HBoxContainer.new()
	when.add_theme_constant_override("separation", 8)
	_box.add_child(when)
	when.add_child(UIIcon.make(&"clock", 20, UITheme.ink(0.5)))
	when.add_child(UITheme.make_label(away, 18, 0.6, &"bold"))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(18.0))
	_box.add_child(card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	card.add_child(list)
	var count: int = int(report["count"])
	list.add_child(UITheme.make_label("Tes aides ont attrapé %s poisson%s" % [BigNumber.of(count).format(), "s" if count > 1 else ""], 21, 1.0, &"bold"))
	for r: StringName in Rarities.ORDER:
		if not (report["ranks"] as Dictionary).has(r):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		list.add_child(row)
		row.add_child(UIIcon.rarity(r, 18))
		var name_l := UITheme.make_label(Rarities.display_name(r), 17, 0.8, &"bold")
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		row.add_child(UITheme.make_label("×%s" % BigNumber.of(int(report["ranks"][r])).format(), 17, 1.0, &"bold"))
	var found: Array = report["found"]
	if not found.is_empty():
		var news := UITheme.make_label("Nouveau dans l'Aquapédia : %s" % ", ".join(PackedStringArray(found)), 16, 1.0, &"bold")
		news.add_theme_color_override("font_color", UITheme.leaf().darkened(0.2))
		news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		news.custom_minimum_size = Vector2(480.0, 0.0)
		list.add_child(news)
	var value := HBoxContainer.new()
	value.add_theme_constant_override("separation", 10)
	_box.add_child(value)
	value.add_child(UIIcon.make(&"coin", 38))
	var amount := UITheme.make_label((report["value"] as BigNumber).format(), 38, 1.0, &"black")
	amount.add_theme_color_override("font_color", UITheme.gold_ink())
	value.add_child(amount)
	var where := UITheme.make_label("dans le vivier", 18, 0.55, &"bold")
	where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value.add_child(where)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_box.add_child(buttons)
	var remote: bool = EconomyManager.can_sell_anywhere()
	if remote:
		var sell := UITheme.icon_button(&"bag", "Tout vendre", 0.0, &"Primary", 24, 22)
		sell.custom_minimum_size = Vector2(0.0, 62.0)
		sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell.pressed.connect(func() -> void:
			var got: BigNumber = EconomyManager.sell_tank()
			if not got.is_zero():
				AudioManager.play(&"caisse")
				sold.emit(got, sell.global_position + sell.size * 0.5)
			close_panel())
		buttons.add_child(sell)
	var ok := UITheme.icon_button(&"check", "C'est parti", 0.0, &"Secondary" if remote else &"Primary", 24, 22)
	ok.custom_minimum_size = Vector2(0.0, 62.0)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(close_panel)
	buttons.add_child(ok)

	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	ok.grab_focus.call_deferred()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact")):
		close_panel()
		get_viewport().set_input_as_handled()


## « 45 min », « 3 h 05 », « 2 j 4 h ».
static func duration_text(seconds: int) -> String:
	var minutes: int = floori(seconds / 60.0)
	if minutes < 60:
		return "%d min" % minutes
	var hours: int = floori(minutes / 60.0)
	if hours < 24:
		return "%d h %02d" % [hours, minutes % 60] if minutes % 60 > 0 else "%d h" % hours
	return "%d j %d h" % [floori(hours / 24.0), hours % 24]
