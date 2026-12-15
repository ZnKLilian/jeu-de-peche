class_name EconomyHUD
extends Control
## Interface de l'économie : barre de ressources (or, bourriche) en haut à gauche, objectifs dessous,
## raccourcis en haut à droite, boutique des améliorations en tiroir (Tab), jauges de pitié en bas à droite,
## et célébrations (objectifs, paliers, rangs d'Aquapédia).
## Les objectifs se replient seuls sur le premier ; ils se déplient quand l'un est rempli et avec la boutique.

signal shop_toggled(open: bool)
signal aquapedia_requested
signal quick_sell_requested
signal travel_requested

const SHOP_WIDTH: float = 500.0
const BUY_MODES: Array[int] = [1, 10, 100, 0]  # 0 = max
## Couleur de la tuile de chaque amélioration.
const TILE_COLORS := {
	&"canne": Color("#E07A5F"), &"bourriche": Color("#B98A5E"), &"appat": Color("#D97BA0"),
	&"ligne": Color("#3E8A9C"), &"moulinet": Color("#5B6F9A"), &"hamecon": Color("#7C8794"),
	&"chance": Color("#5E9A4C"),
	&"pecheur": Color("#C98A3C"), &"moulinet_auto": Color("#5B6F9A"), &"nasse": Color("#9A7B4F"),
	&"bateau": Color("#3E8A9C"), &"drone": Color("#7C8794"), &"vivier": Color("#4C9A8C"),
	&"vente_rapide": Color("#E07A5F"), &"vente_auto": Color("#8A6BB0"),
}
const TILE_ICONS := {
	&"canne": &"rod", &"bourriche": &"creel", &"appat": &"bait", &"ligne": &"line", &"moulinet": &"reel",
	&"hamecon": &"hook", &"chance": &"clover",
	&"pecheur": &"helper", &"moulinet_auto": &"reel", &"nasse": &"trap", &"bateau": &"boat", &"drone": &"drone",
	&"vivier": &"fish", &"vente_rapide": &"bag", &"vente_auto": &"gear",
}
## Annonce du premier achat de chaque aide.
const FIRST_LINES := {
	&"pecheur": "Le pêcheur engagé s'installe sur son radeau",
	&"moulinet_auto": "Ton moulinet auto attend au bout du ponton",
	&"nasse": "La nasse est posée près de la rive",
	&"bateau": "Le bateau part en tournée sur l'étang",
	&"drone": "Le drone décolle",
	&"vente_rapide": "Vente rapide : touche R, où que tu sois",
	&"vente_auto": "Vente automatique : choisis les raretés au comptoir",
}
## Durée (s) pendant laquelle les trois objectifs restent dépliés.
const UNFOLD_TIME: float = 9.0
const TIER_COLORS := {"secondes": Color("#E07A5F"), "minutes": Color("#3E8A9C"), "heures": Color("#7C8794")}


## Jauge arrondie (option : segmentée).
class FillBar:
	extends Control

	var value: float = 0.0
	var color: Color = Color.WHITE
	var back: Color = Color.GRAY
	var segments: int = 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r: float = size.y * 0.5
		if segments > 1 and segments <= 40:
			var gap: float = 3.0
			var w: float = (size.x - gap * (segments - 1)) / segments
			var filled: int = roundi(value * segments)
			for i in segments:
				var rect := Rect2(Vector2(i * (w + gap), 0.0), Vector2(w, size.y))
				draw_style_box(_box(color if i < filled else back, r), rect)
			return
		draw_style_box(_box(back, r), Rect2(Vector2.ZERO, size))
		var fw: float = maxf(size.x * clampf(value, 0.0, 1.0), size.y if value > 0.0 else 0.0)
		if fw > 0.0:
			draw_style_box(_box(color, r), Rect2(Vector2.ZERO, Vector2(fw, size.y)))

	static func _box(c: Color, r: float) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(int(r))
		sb.corner_detail = 6
		sb.anti_aliasing_size = 0.6
		return sb


var _pal: Palette
var _mode: String = "hidden"
var _top: PanelContainer
var _gold_label: Label
var _gold_shown: float = 0.0
var _gold_tween: Tween
var _creel_icon: UIIcon
var _creel_label: Label
var _creel_full: PanelContainer
var _creel_bar: FillBar
var _tank_box: HBoxContainer
var _tank_label: Label
var _tank_income: Label
var _tank_full: PanelContainer
var _tank_bar: FillBar
var _objectives: PanelContainer
var _objective_rows: Array[Dictionary] = []
var _more_clip: Control
var _more: VBoxContainer
var _more_hint: HBoxContainer
var _unfold_left: float = UNFOLD_TIME
var _unfolded: float = 1.0
var _shortcuts: HBoxContainer
var _shop_chip: Button
var _book_chip: Button
var _sell_chip: Button
var _travel_chip: Button
var _shop: PanelContainer
var _shop_open: bool = false
var _shop_gold: Label
var _shop_rows: Dictionary = {}
var _mode_buttons: Array[Button] = []
var _tab_buttons: Array[Button] = []
var _tab_lists: Array[VBoxContainer] = []
var _buy_mode: int = 1
var _toast: PanelContainer
var _toast_icon: UIIcon
var _toast_label: Label
var _toast_queue: Array[Array] = []
var _toast_busy: bool = false
var _pity: PanelContainer
var _pity_rows: Dictionary = {}
var _time: float = 0.0


func _ready() -> void:
	_pal = Palette.get_default()
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_objectives()
	_build_shortcuts()
	_build_shop()
	_build_pity()
	_build_toast()
	EventBus.gold_changed.connect(func(_g: BigNumber) -> void: _refresh_gold(true))
	EventBus.tank_changed.connect(_refresh_tank)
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
	_fold_objectives(delta)
	if _creel_full.visible:
		_creel_full.modulate.a = 1.0 if GameOptions.reduce_flashes else 0.85 + 0.15 * sin(_time * 3.0)
	if _tank_full.visible:
		_tank_full.modulate.a = 1.0 if GameOptions.reduce_flashes else 0.85 + 0.15 * sin(_time * 3.0)


# --- API ---------------------------------------------------------------------------

## "hidden" (menu), "explore", "fishing" ou "selling".
func set_mode(mode: String) -> void:
	var on: bool = mode != "hidden"
	if on and _mode == "hidden":
		_unfold_left = UNFOLD_TIME  # début de partie : tout est montré un moment
	_mode = mode
	_top.visible = on
	_objectives.visible = on and mode != "selling"
	if not on and _shop_open:
		set_shop_open(false)
	_refresh_shortcuts()
	if on:
		refresh()


func refresh() -> void:
	_gold_shown = GameState.gold.to_float()
	_refresh_gold(false)
	_refresh_creel(false)
	_refresh_tank()
	_refresh_objectives()
	_refresh_shop()
	_refresh_pity()
	_refresh_shortcuts()


func is_shop_open() -> bool:
	return _shop_open


func toggle_shop() -> void:
	set_shop_open(not _shop_open)


func set_shop_open(open: bool) -> void:
	if open == _shop_open:
		return
	_shop_open = open
	_refresh_shortcuts()
	if open:
		_refresh_shop()
		_shop.visible = true
		_shop.modulate.a = 0.0
		var rest: float = _shop.position.x
		_shop.position.x = rest + 80.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_shop, "modulate:a", 1.0, 0.18)
		tw.tween_property(_shop, "position:x", rest, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UIIcon.make(&"coin", 30))
	var l := UITheme.make_label("+%s" % amount.format(), 34, 1.0, &"black")
	l.add_theme_color_override("font_color", UITheme.gold_ink())
	l.add_theme_color_override("font_outline_color", UITheme.paper())
	l.add_theme_constant_override("outline_size", 10)
	row.add_child(l)
	add_child(row)
	row.position = from - Vector2(60.0, 20.0)
	var target: Vector2 = _gold_label.global_position + Vector2(_gold_label.size.x + 6.0, -6.0)
	var tw := row.create_tween()
	tw.tween_property(row, "position", row.position + Vector2(0.0, -44.0), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "position", target, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(row, "scale", Vector2(0.55, 0.55), 0.55)
	tw.tween_callback(row.queue_free)


## Message de célébration en haut, au centre (mis en file s'il y en a déjà un).
func celebrate(text: String, color: Color, icon: StringName = &"sparkle") -> void:
	_toast_queue.append([text, color, icon])
	if not _toast_busy:
		_next_toast()


## Déplie ou replie doucement les objectifs suivants, sans jamais cacher le premier.
func _fold_objectives(delta: float) -> void:
	if not _objectives.visible:
		return
	_unfold_left = maxf(_unfold_left - delta, 0.0)
	var target: float = 1.0 if _shop_open or _unfold_left > 0.0 else 0.0
	if _unfolded != target:
		_unfolded = move_toward(_unfolded, target, delta * 3.5)
		_layout_objectives()


func _layout_objectives() -> void:
	var u: float = smoothstep(0.0, 1.0, _unfolded)
	_more_clip.visible = u > 0.0
	_more_clip.modulate.a = u
	_more_clip.custom_minimum_size.y = _more.get_combined_minimum_size().y * u
	_more_hint.modulate.a = 1.0 - u
	_objectives.reset_size()


# --- Rafraîchissement -------------------------------------------------------------------

func _refresh_gold(animate: bool) -> void:
	var target: float = GameState.gold.to_float()
	if _gold_tween != null:
		_gold_tween.kill()
	if animate and absf(target - _gold_shown) > 0.5:
		# Les chiffres défilent jusqu'au nouveau montant.
		_gold_tween = create_tween()
		_gold_tween.tween_method(_set_gold_text, _gold_shown, target, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not EconomyManager.quiet_gain:
			_bump(_gold_label)
	else:
		_set_gold_text(target)
	if _shop_open:
		_refresh_shop()


func _set_gold_text(v: float) -> void:
	_gold_shown = v
	_gold_label.text = BigNumber.of(roundf(v)).format() if v < 1e15 else GameState.gold.format()
	if _shop_gold != null:
		_shop_gold.text = _gold_label.text


func _refresh_creel(animate: bool) -> void:
	var count: int = GameState.creel.size()
	var cap: int = EconomyManager.creel_capacity()
	var full: bool = count >= cap
	_creel_label.text = "%d / %d" % [count, cap]
	_creel_bar.value = float(count) / float(maxi(cap, 1))
	_creel_bar.segments = cap if cap <= 24 else 0
	_creel_bar.color = UITheme.coral() if full else UITheme.teal()
	_creel_bar.queue_redraw()
	_creel_full.visible = full
	_creel_icon.set_icon(&"creel", UITheme.coral() if full else UITheme.ink(0.8))
	if animate:
		_bump(_creel_label)


## Vivier des aides : contenu, place et gain moyen par seconde. Caché tant qu'on n'a aucune aide.
func _refresh_tank() -> void:
	var count: int = GameState.tank_count()
	var cap: int = EconomyManager.tank_capacity()
	var full: bool = EconomyManager.tank_full()
	_tank_box.visible = count > 0 or EconomyManager.has_helpers()
	_tank_label.text = "%s / %s" % [BigNumber.of(count).format(), BigNumber.of(cap).format()]
	_tank_income.text = "+%s / s" % income_text(EconomyManager.auto_income())
	_tank_income.visible = not EconomyManager.helpers_blocked()
	_tank_full.visible = full
	_tank_bar.value = clampf(float(count) / float(maxi(cap, 1)), 0.0, 1.0)
	_tank_bar.color = UITheme.coral() if full else UITheme.leaf()
	_tank_bar.queue_redraw()
	if not _tank_box.visible:
		_top.reset_size()


static func income_text(v: float) -> String:
	return FishingHUD.fr(v, 1) if v < 10.0 else BigNumber.of(v).format()


func _refresh_objectives() -> void:
	var list: Array[Dictionary] = EconomyManager.current_objectives()
	for i in mini(list.size(), _objective_rows.size()):
		var o: Dictionary = list[i]
		var row: Dictionary = _objective_rows[i]
		(row["text"] as Label).text = o["text"]
		(row["progress"] as Label).text = Objectives.progress_text(o)
		var reward: float = o["reward"]
		(row["reward_box"] as Control).visible = reward > 0.0
		(row["reward"] as Label).text = BigNumber.of(reward).format()
		var p: float = clampf(Objectives.measure(o["kind"]) / maxf(float(o["target"]), 1e-9), 0.0, 1.0)
		var bar: FillBar = row["bar"]
		bar.value = p
		bar.queue_redraw()


func _refresh_shop() -> void:
	var all: Array[UpgradeData] = []
	all.append_array(EconomyManager.upgrades)
	all.append_array(EconomyManager.fleet)
	for u: UpgradeData in all:
		if not _shop_rows.has(u.id):
			continue
		var row: Dictionary = _shop_rows[u.id]
		(row["card"] as Control).visible = u.requires == &"" or EconomyManager.level(u.requires) > 0
		var once: bool = u.kind == UpgradeData.Kind.UNLOCK
		var lvl: int = EconomyManager.level(u.id)
		var n: int = EconomyManager.purchase_count(u.id, _buy_mode)
		(row["level"] as Label).text = "Niv. %d" % lvl
		(row["level"] as Label).visible = not once
		var maxed: bool = u.is_maxed(lvl)
		(row["now"] as Label).text = u.amount_text(lvl)
		(row["arrow"] as Control).visible = not maxed and not once
		(row["next"] as Label).visible = not maxed and not once
		(row["next"] as Label).text = u.amount_text(lvl + n)
		(row["subject"] as Label).text = u.effect_subject() + (" (maximum)" if maxed and not once else "")
		# Prochain palier (effet doublé).
		var next_m: int = 0
		var prev_m: int = 0
		for m: int in UpgradeData.MILESTONES:
			if u.has_milestones and m > lvl and (u.max_level <= 0 or m <= u.max_level):
				next_m = m
				break
			prev_m = m
		var mile_box: Control = row["mile_box"]
		mile_box.visible = next_m > 0
		if next_m > 0:
			(row["mile"] as Label).text = "Effet ×2 au niveau %d" % next_m
			var mb: FillBar = row["mile_bar"]
			mb.value = float(lvl - prev_m) / float(maxi(next_m - prev_m, 1))
			mb.queue_redraw()
		var b: IconButton = row["button"]
		var cost: BigNumber = EconomyManager.purchase_cost(u.id, _buy_mode)
		b.set_label(cost.format() if not maxed else "Acquis" if once else "Max")
		b.disabled = not EconomyManager.can_buy(u.id, _buy_mode)
		(row["count"] as Label).text = "×%d" % n
		(row["count"] as Label).visible = n > 1 and not maxed  # « ×1 » n'apprend rien
		var missing: Label = row["missing"]
		missing.visible = b.disabled and not maxed
		missing.text = "Il manque %s" % cost.minus(GameState.gold).format()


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
		(row["count"] as Label).text = "dans %d" % left if left > 1 else "prochaine prise !"
		var bar: FillBar = row["bar"]
		bar.value = float(n) / float(limit)
		bar.queue_redraw()


func _refresh_shortcuts() -> void:
	if _shop_chip != null:
		_shortcuts.visible = _mode != "hidden" and not _shop_open
		_book_chip.visible = _mode in ["explore", "fishing"]
		_travel_chip.visible = _mode == "explore"
		_sell_chip.visible = _mode in ["explore", "fishing"] and EconomyManager.can_sell_anywhere()
		_pity.visible = _mode in ["explore", "fishing"] and not _shop_open


# --- Événements ------------------------------------------------------------------

func _on_upgrade_bought(id: StringName, level: int, milestone: bool) -> void:
	_refresh_shop()
	var u: UpgradeData = EconomyManager.upgrade(id)
	var row: Dictionary = _shop_rows.get(id, {})
	if not row.is_empty():
		_bump(row["tile"])
	if milestone:
		AudioManager.play(&"record", 0.0, 0.0)
		celebrate("%s niveau %d : effet doublé !" % [u.display_name, level], UITheme.gold_ink(), &"star")
	elif level == 1 and (u.interval > 0.0 or u.kind == UpgradeData.Kind.UNLOCK):
		AudioManager.play(&"objectif", -2.0, 0.0)
		celebrate(FIRST_LINES.get(id, u.display_name), UITheme.teal().darkened(0.15), TILE_ICONS.get(id, &"star"))
		_refresh_shortcuts()
	else:
		AudioManager.play(&"achat", -2.0)


func _on_objective_completed(text: String, reward: BigNumber) -> void:
	_unfold_left = UNFOLD_TIME
	AudioManager.play(&"objectif", -2.0, 0.0)
	var suffix: String = "   +%s" % reward.format() if not reward.is_zero() else ""
	celebrate("Objectif rempli : %s%s" % [text, suffix], UITheme.leaf().darkened(0.2), &"check")


func _on_rank_up(fish: FishData, rank: int) -> void:
	if rank < 2:
		return  # le premier rang (Bronze) est annoncé par « Nouvelle espèce » sur la carte de prise
	AudioManager.play(&"collection", -3.0, 0.0)
	celebrate("Aquapédia : %s passe %s" % [fish.display_name, CatchTable.RANK_NAMES[rank]],
		CatchTable.RANK_COLORS[rank].darkened(0.35), &"medal")


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var item: Array = _toast_queue.pop_front()
	_toast_label.text = item[0]
	var col: Color = item[1]
	_toast_label.add_theme_color_override("font_color", col)
	_toast_icon.set_icon(item[2], col)
	var sb: StyleBoxFlat = UITheme.hud_box(12.0, 999)
	sb.content_margin_left = 16
	sb.content_margin_right = 22
	sb.border_color = Color(col, 0.35)
	_toast.add_theme_stylebox_override("panel", sb)
	_toast.reset_size()
	var view: Vector2 = get_viewport_rect().size
	# En pêche, l'annonce passe sous la pastille de combo au lieu de la recouvrir.
	var top: float = 88.0 if _mode == "fishing" or _tank_box.visible else 22.0
	_toast.position = Vector2((view.x - _toast.size.x) * 0.5, top - 14.0)
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(_toast, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_toast, "position:y", top, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.0 if _toast_queue.size() < 3 else 0.9)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_next_toast)


func _bump(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(1.12, 1.12)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Construction ----------------------------------------------------------------

func _build_top() -> void:
	_top = PanelContainer.new()
	var sb: StyleBoxFlat = UITheme.hud_box(10.0, 999)
	sb.content_margin_left = 14
	sb.content_margin_right = 22
	_top.add_theme_stylebox_override("panel", sb)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.position = Vector2(24.0, 22.0)
	add_child(_top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_top.add_child(row)
	row.add_child(UIIcon.make(&"coin", 38))
	_gold_label = UITheme.make_label("0", 32, 1.0, &"black")
	_gold_label.custom_minimum_size = Vector2(96.0, 0.0)
	row.add_child(_gold_label)
	var sep := ColorRect.new()
	sep.color = UITheme.line()
	sep.custom_minimum_size = Vector2(2.0, 30.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sep)
	_creel_icon = UIIcon.make(&"creel", 30, UITheme.ink(0.8))
	row.add_child(_creel_icon)
	var creel := VBoxContainer.new()
	creel.add_theme_constant_override("separation", 3)
	creel.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(creel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	creel.add_child(line)
	line.add_child(UITheme.eyebrow("Bourriche", UITheme.ink(0.5), 12))
	_creel_label = UITheme.make_label("", 18, 1.0, &"bold")
	line.add_child(_creel_label)
	_creel_full = UITheme.pill("PLEINE", UITheme.coral(), Color.WHITE, 11, &"eyebrow")
	_creel_full.visible = false
	line.add_child(_creel_full)
	_creel_bar = FillBar.new()
	_creel_bar.custom_minimum_size = Vector2(190.0, 8.0)
	_creel_bar.back = UITheme.paper3()
	creel.add_child(_creel_bar)
	# Vivier des aides : apparaît avec la première d'entre elles.
	_tank_box = HBoxContainer.new()
	_tank_box.add_theme_constant_override("separation", 12)
	_tank_box.visible = false
	row.add_child(_tank_box)
	var sep2 := ColorRect.new()
	sep2.color = UITheme.line()
	sep2.custom_minimum_size = Vector2(2.0, 30.0)
	sep2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tank_box.add_child(sep2)
	_tank_box.add_child(UIIcon.make(&"fish", 30, UITheme.ink(0.8)))
	var tank := VBoxContainer.new()
	tank.add_theme_constant_override("separation", 3)
	tank.alignment = BoxContainer.ALIGNMENT_CENTER
	_tank_box.add_child(tank)
	var tank_line := HBoxContainer.new()
	tank_line.add_theme_constant_override("separation", 8)
	tank.add_child(tank_line)
	tank_line.add_child(UITheme.eyebrow("Vivier", UITheme.ink(0.5), 12))
	_tank_label = UITheme.make_label("", 18, 1.0, &"bold")
	tank_line.add_child(_tank_label)
	_tank_income = UITheme.make_label("", 15, 1.0, &"bold")
	_tank_income.add_theme_color_override("font_color", UITheme.gold_ink())
	tank_line.add_child(_tank_income)
	_tank_full = UITheme.pill("PLEIN", UITheme.coral(), Color.WHITE, 11, &"eyebrow")
	_tank_full.visible = false
	tank_line.add_child(_tank_full)
	_tank_bar = FillBar.new()
	_tank_bar.custom_minimum_size = Vector2(190.0, 8.0)
	_tank_bar.back = UITheme.paper3()
	tank.add_child(_tank_bar)


func _build_objectives() -> void:
	_objectives = PanelContainer.new()
	_objectives.add_theme_stylebox_override("panel", UITheme.hud_box(16.0, 20))
	_objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objectives.position = Vector2(24.0, 102.0)
	_objectives.custom_minimum_size = Vector2(370.0, 0.0)
	add_child(_objectives)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_objectives.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(UIIcon.make(&"target", 18, UITheme.ink(0.55)))
	var title: Label = UITheme.eyebrow("Objectifs")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_more_hint = HBoxContainer.new()
	_more_hint.add_theme_constant_override("separation", 6)
	_more_hint.modulate.a = 0.0
	head.add_child(_more_hint)
	_more_hint.add_child(UITheme.keycap("Tab", 11))
	_more_hint.add_child(UITheme.make_label("tout voir", 13, 0.55))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	box.add_child(stack)
	_more_clip = Control.new()
	_more_clip.clip_contents = true
	_more_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more = VBoxContainer.new()
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.add_theme_constant_override("separation", 10)
	_more.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_more_clip.add_child(_more)
	_more.add_child(Control.new())  # marge au-dessus du premier trait
	var first: bool = true
	for tier: String in Objectives.TIERS:
		if not first:
			_more.add_child(UITheme.divider())
		var item := VBoxContainer.new()
		item.add_theme_constant_override("separation", 5)
		(stack if first else _more).add_child(item)
		first = false
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		item.add_child(top)
		var tier_col: Color = TIER_COLORS[tier]
		top.add_child(UITheme.pill(Objectives.TIER_LABELS[tier].to_upper(), Color(tier_col, 0.16), tier_col.darkened(0.2), 11, &"eyebrow"))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(spacer)
		var reward_box := HBoxContainer.new()
		reward_box.add_theme_constant_override("separation", 4)
		top.add_child(reward_box)
		reward_box.add_child(UIIcon.make(&"coin", 16))
		var reward := UITheme.make_label("", 15, 1.0, &"bold")
		reward.add_theme_color_override("font_color", UITheme.gold_ink())
		reward_box.add_child(reward)
		var text := UITheme.make_label("", 19, 1.0, &"bold")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(338.0, 0.0)
		item.add_child(text)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		item.add_child(line)
		var bar := FillBar.new()
		bar.custom_minimum_size = Vector2(0.0, 7.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.color = tier_col
		bar.back = UITheme.paper3()
		line.add_child(bar)
		var progress := UITheme.make_label("", 14, 0.55, &"bold")
		line.add_child(progress)
		_objective_rows.append({"text": text, "progress": progress, "reward": reward, "reward_box": reward_box, "bar": bar})
	stack.add_child(_more_clip)
	# La hauteur des textes sur deux lignes n'est connue qu'après la mise en page.
	_more.minimum_size_changed.connect(_layout_objectives)
	_layout_objectives()


## Raccourcis en haut à droite : Aquapédia (C) et boutique (Tab), cliquables et rappelant leur touche.
func _build_shortcuts() -> void:
	_shortcuts = HBoxContainer.new()
	_shortcuts.add_theme_constant_override("separation", 10)
	_shortcuts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_shortcuts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_shortcuts.position += Vector2(-24.0, 22.0)
	add_child(_shortcuts)
	_travel_chip = _shortcut(&"pin", "Voyager", "T")
	_travel_chip.pressed.connect(func() -> void: travel_requested.emit())
	_shortcuts.add_child(_travel_chip)
	_sell_chip = _shortcut(&"bag", "Vendre", "R")
	_sell_chip.pressed.connect(func() -> void: quick_sell_requested.emit())
	_shortcuts.add_child(_sell_chip)
	_book_chip = _shortcut(&"book", "Aquapédia", "C")
	_book_chip.pressed.connect(func() -> void: aquapedia_requested.emit())
	_shortcuts.add_child(_book_chip)
	_shop_chip = _shortcut(&"arrow_up", "Améliorations", "Tab")
	_shop_chip.pressed.connect(toggle_shop)
	_shortcuts.add_child(_shop_chip)


func _shortcut(icon: StringName, text: String, key: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	var sb := UITheme.hud_box(8.0, 999)
	b.add_theme_stylebox_override("normal", sb)
	var hover: StyleBoxFlat = sb.duplicate()
	hover.bg_color = UITheme.paper().lightened(0.35)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("hover_pressed", hover)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 10)
	b.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	row.add_child(UIIcon.make(icon, 22, UITheme.ink(0.8)))
	row.add_child(UITheme.make_label(text, 18, 1.0, &"bold"))
	var cap := UITheme.keycap(key, 14)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	margin.minimum_size_changed.connect(func() -> void: b.custom_minimum_size = margin.get_combined_minimum_size() + Vector2(0.0, 14.0))
	b.custom_minimum_size = Vector2(0.0, 50.0)
	UITheme.add_press_feedback(b)
	return b


func _build_shop() -> void:
	_shop = PanelContainer.new()
	_shop.add_theme_stylebox_override("panel", UITheme.panel_box(22.0, 24))
	_shop.mouse_filter = Control.MOUSE_FILTER_STOP
	_shop.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_shop.offset_left = -SHOP_WIDTH - 24.0
	_shop.offset_right = -24.0
	_shop.offset_top = 22.0
	_shop.offset_bottom = -22.0
	_shop.visible = false
	add_child(_shop)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_shop.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Boutique  ·  accessible partout"))
	titles.add_child(UITheme.title("Améliorations", 32))
	var close := UITheme.icon_button(&"close", "", 52.0, &"Secondary", 20)
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(52.0, 52.0)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(set_shop_open.bind(false))
	head.add_child(close)
	# Or disponible et mode d'achat.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	box.add_child(bar)
	var wallet := PanelContainer.new()
	wallet.add_theme_stylebox_override("panel", UITheme.pill_box(UITheme.paper2(), 14.0, 8.0))
	bar.add_child(wallet)
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 8)
	wallet.add_child(wrow)
	wrow.add_child(UIIcon.make(&"coin", 26))
	_shop_gold = UITheme.make_label("0", 22, 1.0, &"black")
	wrow.add_child(_shop_gold)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var seg := PanelContainer.new()
	seg.add_theme_stylebox_override("panel", UITheme.box(UITheme.paper3(), 14, 0.0, 4.0))
	bar.add_child(seg)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 2)
	seg.add_child(modes)
	for m: int in BUY_MODES:
		var mb := Button.new()
		mb.theme_type_variation = &"Segment"
		mb.text = "×%d" % m if m > 0 else "Max"
		mb.toggle_mode = true
		mb.focus_mode = Control.FOCUS_NONE
		mb.custom_minimum_size = Vector2(62.0, 40.0)
		mb.button_pressed = m == _buy_mode
		mb.pressed.connect(_set_buy_mode.bind(m))
		modes.add_child(mb)
		_mode_buttons.append(mb)
	# Deux onglets : le matériel du pêcheur, puis ses aides et la vente.
	var tabs_box := PanelContainer.new()
	tabs_box.add_theme_stylebox_override("panel", UITheme.box(UITheme.paper3(), 14, 0.0, 4.0))
	box.add_child(tabs_box)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	tabs_box.add_child(tabs)
	for i in 2:
		var tb := Button.new()
		tb.theme_type_variation = &"Segment"
		tb.text = ["Matériel", "Flotte et vente"][i]
		tb.toggle_mode = true
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = Vector2(0.0, 40.0)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(_set_tab.bind(i))
		tabs.add_child(tb)
		_tab_buttons.append(tb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var lists := VBoxContainer.new()
	lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lists)
	for tab in 2:
		var wares: Array[UpgradeData] = EconomyManager.upgrades if tab == 0 else EconomyManager.fleet
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 10)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lists.add_child(list)
		_tab_lists.append(list)
		for u: UpgradeData in wares:
			list.add_child(_shop_row(u))
	_set_tab(0)
	var hint := HBoxContainer.new()
	hint.add_theme_constant_override("separation", 8)
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(hint)
	hint.add_child(UITheme.keycap("Tab", 13))
	hint.add_child(UITheme.make_label("ouvrir ou fermer", 15, 0.5))


func _shop_row(u: UpgradeData) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(12.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var tile_col: Color = TILE_COLORS.get(u.id, UITheme.teal())
	var tile := PanelContainer.new()
	var tsb := UITheme.box(tile_col, 14, 0.0, 0.0)
	tsb.border_width_bottom = 4
	tsb.border_color = tile_col.darkened(0.25)
	tile.add_theme_stylebox_override("panel", tsb)
	tile.custom_minimum_size = Vector2(58.0, 58.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tc := CenterContainer.new()
	tile.add_child(tc)
	tc.add_child(UIIcon.make(TILE_ICONS.get(u.id, &"star"), 32, Color.WHITE))
	row.add_child(tile)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	text.add_child(name_row)
	name_row.add_child(UITheme.make_label(u.display_name, 20, 1.0, &"bold"))
	var level := UITheme.make_label("", 14, 0.5, &"bold")
	name_row.add_child(level)
	var effect := HBoxContainer.new()
	effect.add_theme_constant_override("separation", 6)
	text.add_child(effect)
	var now := UITheme.make_label("", 17, 0.6, &"bold")
	effect.add_child(now)
	var arrow := UIIcon.make(&"arrow_right", 14, UITheme.ink(0.4))
	effect.add_child(arrow)
	var next := UITheme.make_label("", 17, 1.0, &"black")
	next.add_theme_color_override("font_color", UITheme.leaf().darkened(0.15))
	effect.add_child(next)
	var subject := UITheme.make_label("", 14, 0.55)
	subject.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subject.custom_minimum_size = Vector2(200.0, 0.0)
	text.add_child(subject)
	var mile_box := HBoxContainer.new()
	mile_box.add_theme_constant_override("separation", 6)
	text.add_child(mile_box)
	mile_box.add_child(UIIcon.make(&"star", 12, UITheme.gold()))
	var mile := UITheme.make_label("", 13, 0.6, &"bold")
	mile_box.add_child(mile)
	var mile_bar := FillBar.new()
	mile_bar.custom_minimum_size = Vector2(44.0, 5.0)
	mile_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mile_bar.color = UITheme.gold()
	mile_bar.back = UITheme.paper3()
	mile_box.add_child(mile_bar)
	var buy_col := VBoxContainer.new()
	buy_col.add_theme_constant_override("separation", 2)
	buy_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(buy_col)
	var count := UITheme.eyebrow("", UITheme.ink(0.5), 13)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_col.add_child(count)
	var buy := UITheme.icon_button(&"coin", "", 130.0, &"Primary", 20, 19)
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = Vector2(130.0, 52.0)
	buy.pressed.connect(func() -> void: EconomyManager.buy(u.id, _buy_mode))
	buy_col.add_child(buy)
	var missing := UITheme.make_label("", 13, 0.6, &"bold")
	missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_col.add_child(missing)
	_shop_rows[u.id] = {"card": card, "tile": tile, "button": buy, "level": level, "now": now, "arrow": arrow,
		"next": next, "subject": subject, "mile_box": mile_box, "mile": mile, "mile_bar": mile_bar,
		"count": count, "missing": missing}
	return card


## Jauges de pitié, en bas à droite (loin du bouchon), au-dessus du rappel des commandes.
func _build_pity() -> void:
	_pity = PanelContainer.new()
	_pity.add_theme_stylebox_override("panel", UITheme.hud_box(14.0, 18))
	_pity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pity.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_pity.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_pity.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pity.position += Vector2(-24.0, -100.0)
	add_child(_pity)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_pity.add_child(box)
	box.add_child(UITheme.eyebrow("Garanti au plus tard", UITheme.ink(0.6), 12))
	for r: StringName in [&"legendaire", &"mythique", &"ancestral"]:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		box.add_child(row)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		row.add_child(top)
		top.add_child(UIIcon.rarity(r, 16))
		var name_l := UITheme.make_label(Rarities.display_name(r), 15, 1.0, &"bold")
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_l)
		var count := UITheme.make_label("", 14, 0.55, &"bold")
		top.add_child(count)
		var bar := FillBar.new()
		bar.custom_minimum_size = Vector2(230.0, 6.0)
		bar.color = Rarities.color(r)
		bar.back = UITheme.paper3()
		row.add_child(bar)
		_pity_rows[r] = {"row": row, "count": count, "bar": bar}


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_toast.add_child(row)
	_toast_icon = UIIcon.make(&"sparkle", 26)
	row.add_child(_toast_icon)
	_toast_label = UITheme.make_label("", 22, 1.0, &"bold")
	row.add_child(_toast_label)


func _set_tab(index: int) -> void:
	for i in _tab_lists.size():
		_tab_lists[i].visible = i == index
		_tab_buttons[i].set_pressed_no_signal(i == index)


func _set_buy_mode(m: int) -> void:
	_buy_mode = m
	for i in _mode_buttons.size():
		_mode_buttons[i].set_pressed_no_signal(BUY_MODES[i] == m)
	_refresh_shop()
