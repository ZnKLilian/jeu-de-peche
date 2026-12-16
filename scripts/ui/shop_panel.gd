class_name ShopPanel
extends Control
## Marchand de manche (étal du comptoir, entre deux manches) : objets à effet, améliorations,
## lancers en plus, relance de l'offre, vente des objets ; puis « Lancer la manche ».
## Les règles (prix, emplacements, offre) sont dans RunState ; ce panneau ne fait qu'afficher et demander.

signal closed
signal next_round_requested

## Icône de chaque amélioration (les ressources gardent un symbole texte de l'ancien tiroir).
const UPGRADE_ICONS := {
	&"canne": &"rod", &"appat": &"bait", &"ligne": &"line", &"moulinet": &"reel", &"hamecon": &"hook", &"chance": &"clover",
}

var _panel: PanelContainer
var _body: VBoxContainer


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
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(26.0, 26))
	_panel.custom_minimum_size = Vector2(1340.0, 0.0)
	center.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 14)
	_panel.add_child(_body)
	EventBus.shop_changed.connect(_refresh_if_open)
	EventBus.gold_changed.connect(func(_g: BigNumber) -> void: _refresh_if_open())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int, _m: bool) -> void: _refresh_if_open())


func open() -> void:
	_rebuild()
	visible = true
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close_panel()
	elif event.is_action_pressed(&"end_round"):
		get_viewport().set_input_as_handled()
		_start_round()


func _refresh_if_open() -> void:
	if visible:
		_rebuild.call_deferred()


func _start_round() -> void:
	if not RunState.shop_open():
		return
	AudioManager.play(&"clic", -4.0, 0.05, 1.1)
	visible = false
	next_round_requested.emit()


# --- Construction ----------------------------------------------------------------------

func _rebuild() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var next: int = RunState.current_round
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_body.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Entre deux manches  ·  étal du comptoir"))
	titles.add_child(UITheme.title("Marchand", 40))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(info)
	var gold := HBoxContainer.new()
	gold.add_theme_constant_override("separation", 8)
	gold.alignment = BoxContainer.ALIGNMENT_END
	info.add_child(gold)
	gold.add_child(UIIcon.make(&"coin", 30, UITheme.gold()))
	var gl := UITheme.make_label(GameState.gold.format(), 32, 1.0, &"black")
	gl.add_theme_color_override("font_color", UITheme.gold_ink())
	gold.add_child(gl)
	var next_line := HBoxContainer.new()
	next_line.add_theme_constant_override("separation", 8)
	next_line.alignment = BoxContainer.ALIGNMENT_END
	info.add_child(next_line)
	next_line.add_child(UITheme.make_label("Manche %s : quota %s  ·  %d lancers" % [RunState.round_label(next),
		RunState.quota.format(), RunState.next_casts()], 17, 0.65, &"bold"))
	if RunState.is_boss_round(next):
		next_line.add_child(UITheme.pill("BOSS", UITheme.coral(), Color.WHITE, 11, &"eyebrow"))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	_body.add_child(columns)
	var left := _column(columns, 1.25)
	var right := _column(columns, 1.0)
	_build_offers(left)
	_build_owned(left)
	_build_upgrades(right)
	_build_casts(right)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	_body.add_child(foot)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(keys)
	keys.add_child(UITheme.keycap("Échap", 12))
	keys.add_child(UITheme.make_label("fermer (l'étal reste ouvert)", 15, 0.5))
	keys.add_child(UITheme.keycap("Entrée", 12))
	keys.add_child(UITheme.make_label("lancer la manche", 15, 0.5))
	var close := UITheme.icon_button(&"close", "Fermer", 200.0, &"Secondary", 20, 20)
	close.pressed.connect(close_panel)
	foot.add_child(close)
	var go := UITheme.icon_button(&"play", "Lancer la manche %s" % RunState.round_label(next), 340.0, &"Primary", 22, 22)
	go.pressed.connect(_start_round)
	foot.add_child(go)


func _build_offers(col: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var t := UITheme.eyebrow("Objets à effet")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var cost: BigNumber = RunState.reroll_cost()
	var free: int = RunState.free_rerolls_left()
	var reroll := _buy_button("Relancer · gratuit" if free > 0 else "Relancer · %s" % cost.format(), GameState.gold.ge(cost), 0.0, &"Light")
	reroll.tooltip_text = "%d nouveaux objets ; le prix monte à chaque relance payante de la visite" % RunState.offer_count()
	reroll.pressed.connect(func() -> void: _act(RunState.reroll(), "clic"))
	head.add_child(reroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	if RunState.offers.is_empty():
		var none := UITheme.make_label("Plus rien à proposer pour cette visite.", 17, 0.55, &"bold")
		row.add_child(none)
		return
	var full: bool = RunState.items.size() >= RunState.max_items()
	for id: StringName in RunState.offers:
		var it: ItemData = EconomyManager.item(id)
		var card := _card(row)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0.0, 214.0)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		card.add_child(box)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		box.add_child(top)
		top.add_child(UIIcon.make(it.icon, 30, UITheme.teal().darkened(0.2)))
		var name_l := UITheme.make_label(it.display_name, 19, 1.0, &"black")
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_l)
		var desc := UITheme.make_label(it.description, 16, 0.7, &"bold")
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(desc)
		var price: BigNumber = RunState.item_price(id)
		var b := _buy_button("Emplacements pleins" if full else "Acheter · %s" % price.format(),
			RunState.can_buy_item(id), 0.0, &"Gold")
		b.pressed.connect(func() -> void: _act(RunState.buy_item(id), "achat"))
		box.add_child(b)


func _build_owned(col: VBoxContainer) -> void:
	col.add_child(UITheme.eyebrow("Tes objets  (%d / %d)" % [RunState.items.size(), RunState.max_items()]))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	col.add_child(list)
	for i in RunState.max_items():
		var card := _card(list, 10.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		if i >= RunState.items.size():
			card.modulate.a = 0.55
			row.add_child(UIIcon.make(&"plus", 22, UITheme.ink(0.4)))
			row.add_child(UITheme.make_label("Emplacement libre", 16, 0.5, &"bold"))
			card.custom_minimum_size.y = 52.0
			continue
		var id: StringName = RunState.items[i]
		var it: ItemData = EconomyManager.item(id)
		row.add_child(UIIcon.make(it.icon, 24, UITheme.teal().darkened(0.2)))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UITheme.make_label(it.display_name, 17, 1.0, &"black"))
		var desc := UITheme.make_label(it.description, 14, 0.6)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(desc)
		var back: BigNumber = RunState.sell_value(id)
		var sell := _buy_button("Vendre · +%s" % back.format(), true, 150.0, &"Light")
		sell.tooltip_text = "Rend la moitié du prix payé"
		sell.pressed.connect(func() -> void: _act(RunState.sell_item(id), "clic"))
		row.add_child(sell)


func _build_upgrades(col: VBoxContainer) -> void:
	col.add_child(UITheme.eyebrow("Améliorations  ·  remises à zéro à chaque run"))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	col.add_child(list)
	for u: UpgradeData in EconomyManager.upgrades:
		var card := _card(list, 10.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		row.add_child(UIIcon.make(UPGRADE_ICONS.get(u.id, &"arrow_up"), 26, UITheme.ink(0.75)))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var lvl: int = EconomyManager.level(u.id)
		text.add_child(UITheme.make_label("%s  ·  niv. %d" % [u.display_name, lvl], 17, 1.0, &"black"))
		var now: String = u.amount_text(lvl) if lvl > 0 else "rien"
		var eff := UITheme.make_label("%s → %s %s" % [now, u.amount_text(lvl + 1), u.effect_subject()], 14, 0.6)
		eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(eff)
		var maxed: bool = u.is_maxed(lvl)
		var cost: BigNumber = EconomyManager.purchase_cost(u.id)
		var id: StringName = u.id
		var b := _buy_button("Max" if maxed else cost.format(), EconomyManager.can_buy(id), 120.0, &"Gold")
		b.pressed.connect(func() -> void: _act(EconomyManager.buy(id) > 0, ""))
		row.add_child(b)


func _build_casts(col: VBoxContainer) -> void:
	col.add_child(UITheme.eyebrow("Lancers en plus"))
	var card := _card(col, 10.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	row.add_child(UIIcon.make(&"rod", 26, UITheme.ink(0.75)))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	text.add_child(UITheme.make_label("+1 lancer pour la manche %s" % RunState.round_label(RunState.current_round), 17, 1.0, &"black"))
	var sub: String = "Le prix monte de 50 % à chaque achat de la run"
	if RunState.bonus_casts > 0:
		sub = "Déjà +%d pour cette manche  ·  %s" % [RunState.bonus_casts, sub.to_lower()]
	var l := UITheme.make_label(sub, 14, 0.6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(l)
	var price: BigNumber = RunState.cast_price()
	var b := _buy_button(price.format(), GameState.gold.ge(price), 120.0, &"Gold")
	b.pressed.connect(func() -> void: _act(RunState.buy_cast(), "achat"))
	row.add_child(b)


# --- Petits outils -----------------------------------------------------------------------

func _act(ok: bool, sound: String) -> void:
	if ok and sound != "":
		AudioManager.play(StringName(sound), -3.0)
	elif not ok:
		AudioManager.play(&"clic", -8.0, 0.05, 0.7)


func _column(parent: Control, ratio: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	parent.add_child(col)
	return col


func _card(parent: Control, margin: float = 14.0) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(margin))
	parent.add_child(card)
	return card


func _buy_button(text: String, enabled: bool, min_width: float, variant: StringName) -> Button:
	var b := UITheme.make_button(text, min_width, variant)
	b.custom_minimum_size.y = 42.0
	b.add_theme_font_size_override("font_size", 16)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not enabled
	return b
