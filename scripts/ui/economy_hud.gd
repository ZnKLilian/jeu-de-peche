class_name EconomyHUD
extends Control
## Interface de l'économie : or et bourriche en haut à gauche, trois objectifs dessous,
## boutique des améliorations repliable à droite (touche Tab), célébrations (objectifs, paliers ×2).

signal shop_toggled(open: bool)

const SHOP_WIDTH: float = 470.0
const BUY_MODES: Array[int] = [1, 10, 100, 0]  # 0 = max


## Petite pièce d'or dessinée.
class CoinIcon:
	extends Control

	func _ready() -> void:
		custom_minimum_size = Vector2(30.0, 30.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var gold: Color = Rarities.color(&"legendaire")
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(c + Vector2(0.0, 2.0), r, gold.darkened(0.35))
		draw_circle(c, r, gold)
		draw_circle(c, r * 0.68, gold.lightened(0.18))
		draw_arc(c, r * 0.68, -2.4, -0.9, 8, Color(1.0, 1.0, 1.0, 0.7), 2.0)


## Jauge de remplissage arrondie.
class FillBar:
	extends Control

	var value: float = 0.0
	var color: Color = Color.WHITE
	var back: Color = Color.GRAY

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r: float = size.y * 0.5
		draw_style_box(_box(back, r), Rect2(Vector2.ZERO, size))
		var w: float = maxf(size.x * clampf(value, 0.0, 1.0), size.y if value > 0.0 else 0.0)
		if w > 0.0:
			draw_style_box(_box(color, r), Rect2(Vector2.ZERO, Vector2(w, size.y)))

	static func _box(c: Color, r: float) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(int(r))
		return sb


var _pal: Palette
var _mode: String = "hidden"
var _top: PanelContainer
var _gold_label: Label
var _creel_label: Label
var _creel_bar: FillBar
var _objectives: PanelContainer
var _objective_rows: Array[Dictionary] = []
var _shop_tab: Button
var _shop: PanelContainer
var _shop_open: bool = false
var _shop_rows: Dictionary = {}  # id → { button, name, effect, next }
var _mode_buttons: Array[Button] = []
var _buy_mode: int = 1
var _toast: Label
var _pity: PanelContainer
var _pity_rows: Dictionary = {}  # rang → { row, label, bar }
var _toast_panel: PanelContainer
var _toast_queue: Array[Array] = []
var _toast_busy: bool = false
var _time: float = 0.0


func _ready() -> void:
	_pal = Palette.get_default()
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_objectives()
	_build_shop()
	_build_pity()
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", UITheme.box(_pal.panel, 20, 0.18, 14))
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate.a = 0.0
	add_child(_toast_panel)
	_toast = UITheme.make_label("", 26)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast)
	EventBus.gold_changed.connect(func(_g: BigNumber) -> void: _refresh_gold(true))
	EventBus.creel_changed.connect(func(_c: int, _cap: int) -> void: _refresh_creel(true))
	EventBus.upgrade_bought.connect(_on_upgrade_bought)
	EventBus.objectives_changed.connect(_refresh_objectives)
	EventBus.objective_completed.connect(_on_objective_completed)
	EventBus.fish_released.connect(func(_f: FishData) -> void: _refresh_creel(true))
	EventBus.game_loaded.connect(refresh)
	EventBus.pity_changed.connect(_refresh_pity)
	EventBus.collection_rank_up.connect(_on_rank_up)
	set_mode("hidden")


func _process(delta: float) -> void:
	_time += delta
	if EconomyManager.creel_full() and _top.visible:
		_creel_bar.modulate.a = 0.75 + 0.25 * sin(_time * 5.0)
	else:
		_creel_bar.modulate.a = 1.0


# --- API ---------------------------------------------------------------------------

## "hidden" (menu), "explore", "fishing" ou "selling".
func set_mode(mode: String) -> void:
	_mode = mode
	var on: bool = mode != "hidden"
	_top.visible = on
	_objectives.visible = on
	_pity.visible = on and mode != "selling"
	_shop_tab.visible = on and not _shop_open
	if not on and _shop_open:
		set_shop_open(false)
	if on:
		refresh()


func refresh() -> void:
	_refresh_gold(false)
	_refresh_creel(false)
	_refresh_objectives()
	_refresh_shop()
	_refresh_pity()


func is_shop_open() -> bool:
	return _shop_open


func toggle_shop() -> void:
	set_shop_open(not _shop_open)


func set_shop_open(open: bool) -> void:
	if open == _shop_open:
		return
	_shop_open = open
	_shop_tab.visible = not open and _mode != "hidden"
	if open:
		_refresh_shop()
		_shop.visible = true
		_shop.modulate.a = 0.0
		var rest: float = _shop.position.x
		_shop.position.x = rest + 60.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_shop, "modulate:a", 1.0, 0.2)
		tw.tween_property(_shop, "position:x", rest, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		AudioManager.play(&"clic", -6.0, 0.05, 0.8)
	else:
		_shop.visible = false
	shop_toggled.emit(open)


## Vrai si la souris survole un élément cliquable de cette interface.
func wants_mouse() -> bool:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	return hovered != null and is_ancestor_of(hovered)


## Largeur occupée à droite de l'écran (pour décaler les autres cartes).
func right_inset() -> float:
	return SHOP_WIDTH + 24.0 if _shop_open else 0.0


## Montant qui s'envole vers le compteur d'or (après une vente).
func fly_gold(amount: BigNumber, from: Vector2) -> void:
	var l := UITheme.make_label("+%s" % amount.format(), 34)
	l.add_theme_color_override("font_color", Rarities.color(&"legendaire").darkened(0.25))
	l.add_theme_color_override("font_outline_color", _pal.panel)
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.position = from
	var target: Vector2 = _gold_label.global_position + Vector2(_gold_label.size.x + 10.0, -4.0)
	var tw := l.create_tween()
	tw.tween_property(l, "position", from + Vector2(0.0, -40.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position", target, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "scale", Vector2(0.6, 0.6), 0.55)
	tw.tween_callback(l.queue_free)


## Message de célébration au centre, en haut (mis en file s'il y en a déjà un).
func celebrate(text: String, color: Color) -> void:
	_toast_queue.append([text, color])
	if not _toast_busy:
		_next_toast()


# --- Rafraîchissement -------------------------------------------------------------------

func _refresh_gold(animate: bool) -> void:
	_gold_label.text = GameState.gold.format()
	if animate:
		_bump(_gold_label)
	if _shop_open:
		_refresh_shop()


func _refresh_creel(animate: bool) -> void:
	var count: int = GameState.creel.size()
	var cap: int = EconomyManager.creel_capacity()
	var full: bool = count >= cap
	_creel_label.text = "Bourriche  %d / %d%s" % [count, cap, "  ·  pleine !" if full else ""]
	_creel_bar.value = float(count) / float(maxi(cap, 1))
	_creel_bar.color = _pal.accent if full else _pal.water_shallow.darkened(0.1)
	_creel_bar.queue_redraw()
	if animate:
		_bump(_creel_label)


func _refresh_objectives() -> void:
	var list: Array[Dictionary] = EconomyManager.current_objectives()
	for i in mini(list.size(), _objective_rows.size()):
		var o: Dictionary = list[i]
		var row: Dictionary = _objective_rows[i]
		(row["text"] as Label).text = o["text"]
		(row["progress"] as Label).text = Objectives.progress_text(o)
		var reward: float = o["reward"]
		(row["reward"] as Label).text = "+%s" % BigNumber.of(reward).format() if reward > 0.0 else ""
		var p: float = clampf(Objectives.measure(o["kind"]) / maxf(float(o["target"]), 1e-9), 0.0, 1.0)
		var bar: FillBar = row["bar"]
		bar.value = p
		bar.queue_redraw()


func _refresh_shop() -> void:
	for u: UpgradeData in EconomyManager.upgrades:
		var row: Dictionary = _shop_rows[u.id]
		var lvl: int = EconomyManager.level(u.id)
		var n: int = EconomyManager.purchase_count(u.id, _buy_mode)
		(row["name"] as Label).text = "%s   ·   niv. %d" % [u.display_name, lvl]
		var effect_l: Label = row["effect"]
		if u.is_maxed(lvl):
			effect_l.text = u.describe(lvl)
		elif lvl > 0:
			effect_l.text = "%s  →  %s %s" % [u.amount_text(lvl), u.amount_text(lvl + n), u.effect_subject()]
		else:
			effect_l.text = u.describe(lvl + n)
		var next_m: int = 0
		for m: int in UpgradeData.MILESTONES:
			if u.has_milestones and m > lvl:
				next_m = m
				break
		(row["next"] as Label).text = "Effet doublé au niveau %d" % next_m if next_m > 0 else ""
		var b: Button = row["button"]
		var cost: BigNumber = EconomyManager.purchase_cost(u.id, _buy_mode)
		var label: String = "×%d" % n if _buy_mode > 0 else "Max ×%d" % n
		b.text = "%s   %s" % [label, cost.format()]
		b.disabled = not EconomyManager.can_buy(u.id, _buy_mode)
		b.tooltip_text = "Il te manque %s pièces." % cost.minus(GameState.gold).format() if b.disabled else ""


# --- Événements ------------------------------------------------------------------

func _on_upgrade_bought(id: StringName, level: int, milestone: bool) -> void:
	_refresh_shop()
	var u: UpgradeData = EconomyManager.upgrade(id)
	var row: Dictionary = _shop_rows.get(id, {})
	if not row.is_empty():
		_bump(row["name"])
	if milestone:
		AudioManager.play(&"record", 0.0, 0.0)
		celebrate("%s niveau %d : effet doublé !" % [u.display_name, level], Rarities.color(&"legendaire").darkened(0.2))
	else:
		AudioManager.play(&"achat", -2.0)


func _on_rank_up(fish: FishData, rank: int) -> void:
	if rank < 2:
		return  # le premier rang (Bronze) est annoncé par « Nouvelle espèce » sur la carte de prise
	AudioManager.play(&"collection", -3.0, 0.0)
	celebrate("Aquapédia : %s passe %s" % [fish.display_name, CatchTable.RANK_NAMES[rank]],
		CatchTable.RANK_COLORS[rank].darkened(0.35))


func _refresh_pity() -> void:
	for r: StringName in _pity_rows:
		var row: Dictionary = _pity_rows[r]
		var unlocked: bool = EconomyManager.is_rank_unlocked(r)
		(row["row"] as Control).visible = unlocked
		if not unlocked:
			continue
		var n: int = int(GameState.pity.get(r, 0))
		var limit: int = int(CatchTable.PITY[r])
		var left: int = maxi(limit - n, 1)
		(row["label"] as Label).text = "%s %s garanti dans %s" % [Rarities.symbol(r), Rarities.display_name(r),
			"%d prise%s" % [left, "s" if left > 1 else ""] if left > 1 else "la prochaine prise !"]
		var bar: FillBar = row["bar"]
		bar.value = float(n) / float(limit)
		bar.queue_redraw()


func _on_objective_completed(text: String, reward: BigNumber) -> void:
	AudioManager.play(&"objectif", -2.0, 0.0)
	var suffix: String = "   +%s" % reward.format() if not reward.is_zero() else ""
	celebrate("Objectif rempli : %s%s" % [text, suffix], _pal.grass.darkened(0.4))
	for row: Dictionary in _objective_rows:
		_bump(row["text"])


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var item: Array = _toast_queue.pop_front()
	_toast.text = item[0]
	_toast.add_theme_color_override("font_color", item[1])
	_toast_panel.reset_size()
	var view: Vector2 = get_viewport_rect().size
	_toast_panel.position = Vector2((view.x - _toast_panel.size.x) * 0.5, 24.0)
	_toast_panel.pivot_offset = _toast_panel.size * 0.5
	_toast_panel.scale = Vector2(0.8, 0.8)
	var tw := create_tween()
	tw.tween_property(_toast_panel, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(_toast_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2)
	tw.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_next_toast)


func _bump(c: Control) -> void:
	c.pivot_offset = c.size * Vector2(0.0, 0.5)
	c.scale = Vector2(1.12, 1.12)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Construction ----------------------------------------------------------------

func _build_top() -> void:
	_top = PanelContainer.new()
	_top.add_theme_stylebox_override("panel", UITheme.box(_pal.panel, 22, 0.16, 14))
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.position = Vector2(28.0, 24.0)
	add_child(_top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_top.add_child(row)
	row.add_child(CoinIcon.new())
	_gold_label = UITheme.make_label("0", 32)
	_gold_label.custom_minimum_size = Vector2(110.0, 0.0)
	row.add_child(_gold_label)
	var sep := ColorRect.new()
	sep.color = Color(_pal.text, 0.15)
	sep.custom_minimum_size = Vector2(2.0, 34.0)
	row.add_child(sep)
	var creel := VBoxContainer.new()
	creel.add_theme_constant_override("separation", 4)
	creel.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(creel)
	_creel_label = UITheme.make_label("", 20)
	creel.add_child(_creel_label)
	_creel_bar = FillBar.new()
	_creel_bar.custom_minimum_size = Vector2(220.0, 10.0)
	_creel_bar.back = Color(_pal.text, 0.1)
	creel.add_child(_creel_bar)


func _build_objectives() -> void:
	_objectives = PanelContainer.new()
	_objectives.add_theme_stylebox_override("panel", UITheme.box(Color(_pal.panel, 0.94), 20, 0.12, 14))
	_objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objectives.position = Vector2(28.0, 112.0)
	_objectives.custom_minimum_size = Vector2(380.0, 0.0)
	add_child(_objectives)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_objectives.add_child(box)
	box.add_child(UITheme.make_label("Objectifs", 20, 0.55))
	for tier: String in Objectives.TIERS:
		var item := VBoxContainer.new()
		item.add_theme_constant_override("separation", 3)
		box.add_child(item)
		var head := HBoxContainer.new()
		item.add_child(head)
		var tier_l := UITheme.make_label(Objectives.TIER_LABELS[tier].to_upper(), 14, 0.45)
		tier_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(tier_l)
		var reward := UITheme.make_label("", 16)
		reward.add_theme_color_override("font_color", Rarities.color(&"legendaire").darkened(0.3))
		head.add_child(reward)
		var text := UITheme.make_label("", 20)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(352.0, 0.0)
		item.add_child(text)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		item.add_child(line)
		var bar := FillBar.new()
		bar.custom_minimum_size = Vector2(0.0, 8.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.color = _pal.grass.darkened(0.15)
		bar.back = Color(_pal.text, 0.08)
		line.add_child(bar)
		var progress := UITheme.make_label("", 15, 0.6)
		line.add_child(progress)
		_objective_rows.append({"text": text, "progress": progress, "reward": reward, "bar": bar})


## Jauges de pitié, en bas à droite (loin du bouchon).
func _build_pity() -> void:
	_pity = PanelContainer.new()
	_pity.add_theme_stylebox_override("panel", UITheme.box(Color(_pal.panel, 0.92), 18, 0.12, 12))
	_pity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pity.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_pity.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_pity.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Au-dessus du rappel des commandes, dans le coin inférieur droit.
	_pity.position += Vector2(-28.0, -104.0)
	add_child(_pity)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_pity.add_child(box)
	for r: StringName in [&"legendaire", &"mythique", &"ancestral"]:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		box.add_child(row)
		var l := UITheme.make_label("", 16, 0.75)
		row.add_child(l)
		var bar := FillBar.new()
		bar.custom_minimum_size = Vector2(250.0, 7.0)
		bar.color = Rarities.color(r)
		bar.back = Color(_pal.text, 0.08)
		row.add_child(bar)
		_pity_rows[r] = {"row": row, "label": l, "bar": bar}


func _build_shop() -> void:
	_shop_tab = Button.new()
	_shop_tab.text = "Améliorations  ·  Tab"
	_shop_tab.focus_mode = Control.FOCUS_NONE
	_shop_tab.add_theme_font_size_override("font_size", 20)
	_shop_tab.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_shop_tab.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_shop_tab.position += Vector2(-28.0, 24.0)
	_shop_tab.pressed.connect(toggle_shop)
	UITheme.add_press_feedback(_shop_tab)
	add_child(_shop_tab)

	_shop = PanelContainer.new()
	_shop.add_theme_stylebox_override("panel", UITheme.box(_pal.panel, 24, 0.18, 18))
	_shop.mouse_filter = Control.MOUSE_FILTER_STOP
	_shop.custom_minimum_size = Vector2(SHOP_WIDTH, 0.0)
	_shop.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_shop.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_shop.position += Vector2(-28.0, 24.0)
	_shop.visible = false
	add_child(_shop)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_shop.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := UITheme.make_label("Améliorations", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(44.0, 44.0)
	close.pressed.connect(set_shop_open.bind(false))
	head.add_child(close)
	box.add_child(UITheme.make_label("Accessibles partout. Tab pour ouvrir ou fermer.", 16, 0.55))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	box.add_child(modes)
	for m: int in BUY_MODES:
		var mb := Button.new()
		mb.text = "×%d" % m if m > 0 else "Max"
		mb.toggle_mode = true
		mb.focus_mode = Control.FOCUS_NONE
		mb.custom_minimum_size = Vector2(80.0, 40.0)
		mb.add_theme_font_size_override("font_size", 18)
		mb.button_pressed = m == _buy_mode
		mb.pressed.connect(_set_buy_mode.bind(m))
		modes.add_child(mb)
		_mode_buttons.append(mb)
	for u: UpgradeData in EconomyManager.upgrades:
		box.add_child(_shop_row(u))


func _shop_row(u: UpgradeData) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.box(_pal.panel.darkened(0.035), 16, 0.0, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var icon := UITheme.make_label(u.icon, 26)
	icon.custom_minimum_size = Vector2(40.0, 0.0)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_color_override("font_color", _pal.accent.darkened(0.15))
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var name_l := UITheme.make_label("", 21)
	text.add_child(name_l)
	var effect := UITheme.make_label("", 16, 0.75)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.custom_minimum_size = Vector2(220.0, 0.0)
	text.add_child(effect)
	var next := UITheme.make_label("", 14, 0.45)
	text.add_child(next)
	var buy := Button.new()
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = Vector2(150.0, 52.0)
	buy.add_theme_font_size_override("font_size", 18)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(func() -> void: EconomyManager.buy(u.id, _buy_mode))
	UITheme.add_press_feedback(buy)
	row.add_child(buy)
	_shop_rows[u.id] = {"button": buy, "name": name_l, "effect": effect, "next": next}
	return card


func _set_buy_mode(m: int) -> void:
	_buy_mode = m
	for i in _mode_buttons.size():
		_mode_buttons[i].set_pressed_no_signal(BUY_MODES[i] == m)
	_refresh_shop()
