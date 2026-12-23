class_name ShopPanel
extends Sheet
## Marchand de manche (étal du comptoir, entre deux manches) : objets à effet, améliorations,
## lancers en plus, relance de l'offre, vente des objets ; puis « Lancer la manche ».
## Les règles (prix, emplacements, offre) sont dans RunState ; ce panneau ne fait qu'afficher et demander.

signal closed
signal next_round_requested

## Icône de chaque amélioration (les ressources gardent un symbole texte de l'ancien tiroir).
const UPGRADE_ICONS := {
	&"canne": &"rod", &"appat": &"bait", &"ligne": &"line", &"moulinet": &"reel", &"hamecon": &"hook", &"chance": &"clover",
}


func _ready() -> void:
	build_sheet(1500.0)
	EventBus.shop_changed.connect(_refresh_if_open)
	EventBus.gold_changed.connect(func(_g: BigNumber) -> void: _refresh_if_open())
	EventBus.upgrade_bought.connect(func(_id: StringName, _l: int, _m: bool) -> void: _refresh_if_open())


func open() -> void:
	_rebuild()
	appear()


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
		rebuild_keeping_focus.call_deferred(_rebuild)


func _start_round() -> void:
	if not RunState.shop_open():
		return
	AudioManager.play(&"clic", -4.0, 0.05, 1.1)
	visible = false
	next_round_requested.emit()


# --- Construction ----------------------------------------------------------------------

func _rebuild() -> void:
	clear_body()
	var next: int = RunState.current_round
	var info: VBoxContainer = VBoxContainer.new()
	info.add_theme_constant_override("separation", -2)
	var gold := UITheme.mark(&"coin", GameState.gold.format(), UITheme.wax(), 38, &"black")
	gold.alignment = BoxContainer.ALIGNMENT_END
	info.add_child(gold)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	line.alignment = BoxContainer.ALIGNMENT_END
	info.add_child(line)
	if RunState.is_boss_round(next):
		line.add_child(UITheme.stamp("Boss"))
	line.add_child(UITheme.make_label("Manche %s : quota %s, %d lancers" % [RunState.round_label(next),
		RunState.quota.format(), RunState.next_casts()], 20, 0.85))
	heading("À l'étal du comptoir, entre deux manches", "Le marchand", info)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 52)
	_body.add_child(columns)
	var left: VBoxContainer = column(columns, 1.25)
	var right: VBoxContainer = column(columns, 1.0)
	_build_offers(left)
	_build_owned(left)
	_build_upgrades(right)
	_build_casts(right)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	_body.add_child(foot)
	foot.add_child(key_hints([["Échap", "fermer, l'étal reste ouvert"], ["Entrée", "lancer la manche"]]))
	var close := UITheme.make_button("Fermer", 180.0)
	close.pressed.connect(close_panel)
	foot.add_child(close)
	var go := UITheme.make_button("Lancer la manche %s" % RunState.round_label(next), 320.0, &"Primary")
	go.pressed.connect(_start_round)
	foot.add_child(go)
	_main = go


func _section(col: VBoxContainer, text: String, over: String = "") -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	head.add_child(UITheme.colored(text, 28, UITheme.wax(), &"title"))
	var side := UITheme.make_label(over, 18, 0.66)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(side)
	return head


func _build_offers(col: VBoxContainer) -> void:
	var head: HBoxContainer = _section(col, "Objets à effet")
	var cost: BigNumber = RunState.reroll_cost()
	var reroll := small_button("Relancer  ·  %s" % cost.format(), GameState.gold.ge(cost))
	reroll.tooltip_text = "Trois nouveaux objets ; le prix monte à chaque relance de la visite"
	reroll.pressed.connect(func() -> void: act(RunState.reroll(), "clic"))
	head.add_child(reroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	if RunState.offers.is_empty():
		row.add_child(note("Plus rien à proposer pour cette visite."))
		return
	var full: bool = RunState.items.size() >= RunState.max_items()
	for id: StringName in RunState.offers:
		var it: ItemData = EconomyManager.item(id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.frame_box())
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0.0, 228.0)
		row.add_child(card)
		var box: VBoxContainer = column(card, 1.0, 6)
		box.add_child(UIIcon.make(it.icon, 34, UITheme.ink(0.85)))
		(box.get_child(0) as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var name_l: Label = note(it.display_name, 25, 1.0)
		name_l.add_theme_font_override("font", UITheme.font(&"title"))
		box.add_child(name_l)
		var desc: Label = note(it.description, 19, 0.82)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(desc)
		var b := small_button("Sacoche pleine" if full else "Prendre  ·  %s" % RunState.item_price(id).format(),
			RunState.can_buy_item(id), 0.0, &"Gold")
		b.pressed.connect(func() -> void: act(RunState.buy_item(id), "achat"))
		box.add_child(b)


func _build_owned(col: VBoxContainer) -> void:
	col.add_child(UITheme.spacer(2.0))
	var free: int = RunState.max_items() - RunState.items.size()
	_section(col, "Ta sacoche", "%d objet%s, %d place%s libre%s" % [RunState.items.size(), "s" if RunState.items.size() > 1 else "",
		free, "s" if free > 1 else "", "s" if free > 1 else ""])
	var list: VBoxContainer = column(col, 1.0, 0)
	for id: StringName in RunState.items:
		var it: ItemData = EconomyManager.item(id)
		var row: HBoxContainer = entry(list, 6.0)
		row.add_child(UIIcon.make(it.icon, 26, UITheme.ink(0.85)))
		var text: VBoxContainer = column(row, 1.0, -5)
		text.add_child(UITheme.make_label(it.display_name, 21, 1.0, &"bold"))
		text.add_child(note(it.description, 18, 0.75))
		var sell := small_button("Vendre  ·  +%s" % RunState.sell_value(id).format(), true, 150.0)
		sell.tooltip_text = "Rend %d %% du prix payé" % roundi((0.5 + MetaManager.talent(&"sell_bonus")) * 100.0)
		sell.pressed.connect(func() -> void: act(RunState.sell_item(id), "clic"))
		row.add_child(sell)
	if RunState.items.is_empty():
		list.add_child(note("Vide pour l'instant.", 19, 0.62))


func _build_upgrades(col: VBoxContainer) -> void:
	_section(col, "Améliorations", "le temps de la run")
	var list: VBoxContainer = column(col, 1.0, 0)
	for u: UpgradeData in EconomyManager.upgrades:
		var lvl: int = EconomyManager.level(u.id)
		var now: String = u.amount_text(lvl) if lvl > 0 else "rien"
		var text: String = "%s  →  %s %s" % [now, u.amount_text(lvl + 1), u.effect_subject()]
		var id: StringName = u.id
		var label: String = "Complet" if u.is_maxed(lvl) else EconomyManager.purchase_cost(id).format()
		var b := _buy_line(list, UPGRADE_ICONS.get(id, &"arrow_up"), "%s, niveau %d" % [u.display_name, lvl], text, label,
			EconomyManager.can_buy(id))
		b.pressed.connect(func() -> void: act(EconomyManager.buy(id) > 0, ""))


func _build_casts(col: VBoxContainer) -> void:
	col.add_child(UITheme.spacer(2.0))
	_section(col, "Lancers en plus")
	var sub: String = "Le prix monte de 50 % à chaque achat de la run"
	if RunState.bonus_casts > 0:
		sub = "Déjà +%d pour cette manche  ·  le prix monte de 50 %%" % RunState.bonus_casts
	var price: BigNumber = RunState.cast_price()
	var b := _buy_line(column(col, 1.0, 0), &"rod", "+1 lancer pour la manche %s" % RunState.round_label(RunState.current_round), sub,
		price.format(), GameState.gold.ge(price))
	b.pressed.connect(func() -> void: act(RunState.buy_cast(), "achat"))


func _buy_line(list: VBoxContainer, icon: StringName, title: String, sub: String, price: String, enabled: bool) -> Button:
	var row: HBoxContainer = entry(list, 6.0)
	row.add_child(UIIcon.make(icon, 26, UITheme.ink(0.85)))
	var text: VBoxContainer = column(row, 1.0, -5)
	text.add_child(UITheme.make_label(title, 21, 1.0, &"bold"))
	text.add_child(note(sub, 18, 0.75))
	var b := small_button(price, enabled, 120.0, &"Gold")
	row.add_child(b)
	return b
