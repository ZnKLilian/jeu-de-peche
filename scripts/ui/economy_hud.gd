class_name EconomyHUD
extends Control
## Interface de l'économie : en run, or et manche en cours (quota, lancers) en haut à gauche ; au village,
## les perles et un rappel du départ au grand ponton. Raccourcis en haut à droite,
## boutique des améliorations en tiroir (Tab, inutilisé depuis le marchand de manche), et célébrations
## (paliers, rangs d'Aquapédia, défis réussis, déblocages).

signal shop_toggled(open: bool)
signal aquapedia_requested
signal travel_requested

const SHOP_WIDTH: float = 500.0
## Couleur de la tuile de chaque amélioration.
const TILE_COLORS := {
	&"canne": Color("#E07A5F"), &"appat": Color("#D97BA0"),
	&"ligne": Color("#3E8A9C"), &"moulinet": Color("#5B6F9A"), &"hamecon": Color("#7C8794"),
	&"chance": Color("#5E9A4C"),
}
const TILE_ICONS := {
	&"canne": &"rod", &"appat": &"bait", &"ligne": &"line", &"moulinet": &"reel",
	&"hamecon": &"hook", &"chance": &"clover",
}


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
var _gold_box: HBoxContainer
var _gold_label: Label
var _pearl_box: HBoxContainer
var _pearl_label: Label
var _gold_shown: float = 0.0
var _gold_tween: Tween
var _run_box: HBoxContainer
var _round_label: Label
var _boss_pill: PanelContainer
var _quota_label: Label
var _quota_bar: FillBar
## Entre deux manches : « Marchand à l'étal · E ».
var _shop_hint: HBoxContainer
var _casts_label: Label
var _casts_icon: UIIcon
var _end_hint: HBoxContainer
## Au village : rappel de ce qu'on y fait et du départ au grand ponton.
var _village_card: PanelContainer
var _covered: bool = false  ## un panneau (talents, défis, Aquapédia…) est ouvert : la carte du village s'efface
var _shortcuts: HBoxContainer
var _shop_chip: Button
var _book_chip: Button
var _travel_chip: Button
var _shop: PanelContainer
var _shop_open: bool = false
var _shop_gold: Label
var _shop_rows: Dictionary = {}
var _toast: PanelContainer
var _toast_icon: UIIcon
var _toast_label: Label
var _toast_queue: Array[Array] = []
var _toast_busy: bool = false
var _time: float = 0.0


func _ready() -> void:
	_pal = Palette.get_default()
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_village_card()
	_build_shortcuts()
	_build_shop()
	_build_toast()
	EventBus.gold_changed.connect(func(_g: BigNumber) -> void: _refresh_gold(true))
	EventBus.upgrade_bought.connect(_on_upgrade_bought)
	EventBus.pearls_changed.connect(func(_p: int) -> void: _refresh_pearls(true))
	EventBus.challenge_completed.connect(_on_challenge_completed)
	EventBus.content_unlocked.connect(_on_content_unlocked)
	EventBus.run_ended.connect(func(_s: Dictionary) -> void: _refresh_run())
	EventBus.game_loaded.connect(refresh)
	EventBus.collection_rank_up.connect(_on_rank_up)
	EventBus.run_started.connect(_refresh_run)
	EventBus.round_started.connect(func(_r: int) -> void: _refresh_run())
	EventBus.boss_changed.connect(func(_s: StringName) -> void: _refresh_run())
	EventBus.casts_changed.connect(func(_n: int) -> void: _refresh_boss())
	EventBus.round_ended.connect(func(_report: Dictionary) -> void: _refresh_run())
	EventBus.shop_changed.connect(_refresh_run)
	EventBus.casts_changed.connect(func(_left: int) -> void:
		_refresh_run()
		_bump(_casts_label))
	set_mode("hidden")


func _process(delta: float) -> void:
	_time += delta


# --- API ---------------------------------------------------------------------------

## "hidden" (menu), "explore" ou "fishing".
func set_mode(mode: String) -> void:
	var on: bool = mode != "hidden"
	_mode = mode
	_top.visible = on
	if not on and _shop_open:
		set_shop_open(false)
	_refresh_shortcuts()
	if on:
		refresh()


## Un panneau plein écran est ouvert : la carte du village ne doit pas dépasser derrière lui.
func set_covered(on: bool) -> void:
	if on == _covered:
		return
	_covered = on
	_refresh_run()


func refresh() -> void:
	_gold_shown = GameState.gold.to_float()
	_refresh_gold(false)
	_refresh_pearls(false)
	_refresh_run()
	_refresh_shop()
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


## Montant qui s'envole vers le compteur d'or.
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


# --- Rafraîchissement -------------------------------------------------------------------

func _refresh_gold(animate: bool) -> void:
	var target: float = GameState.gold.to_float()
	if _gold_tween != null:
		_gold_tween.kill()
	if animate and absf(target - _gold_shown) > 0.5:
		# Les chiffres défilent jusqu'au nouveau montant.
		_gold_tween = create_tween()
		_gold_tween.tween_method(_set_gold_text, _gold_shown, target, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_bump(_gold_label)
	else:
		_set_gold_text(target)
	_refresh_run()
	if _shop_open:
		_refresh_shop()


func _set_gold_text(v: float) -> void:
	_gold_shown = v
	_gold_label.text = BigNumber.of(roundf(v)).format() if v < 1e15 else GameState.gold.format()
	if _shop_gold != null:
		_shop_gold.text = _gold_label.text


func _refresh_pearls(animate: bool) -> void:
	if _pearl_label == null:
		return
	_pearl_label.text = str(GameState.pearls)
	if animate and _pearl_box.visible:
		_bump(_pearl_label)


## Pastille BOSS : rappelle la touche de l'offrande, puis l'état du boss pendant la manche.
func _refresh_boss() -> void:
	if _boss_pill == null or not _boss_pill.visible:
		return
	var text: String = "BOSS"
	if RunState.round_open:
		match RunState.boss_state:
			&"appelee":
				var coming: FishData = RunState.boss_fish()
				text = "BOSS  ·  " + (coming.boss_cue(FishData.BOSS_CUE_COMING, "il vient") if coming != null else "il vient")
			&"partie":
				text = "BOSS  ·  passé"
			_:
				if RunState.can_call_boss():
					text = "BOSS  ·  %s : offrande" % InputSetup.key_label(KEY_R)
	(_boss_pill.get_child(0) as Label).text = text


## Manche en cours : numéro, quota (or en poche / quota), lancers restants. Au village : les perles à la place.
func _refresh_run() -> void:
	if _run_box == null:
		return
	_run_box.visible = RunState.active
	_gold_box.visible = RunState.active
	_pearl_box.visible = not RunState.active
	_village_card.visible = _mode != "hidden" and not RunState.active and not _covered
	if not RunState.active:
		_top.reset_size()
		return
	_round_label.text = "Manche %s" % RunState.round_label(RunState.current_round)
	_boss_pill.visible = RunState.is_boss_round(RunState.current_round)
	_refresh_boss()
	var quota: BigNumber = RunState.quota
	_quota_label.text = "%s / %s" % [GameState.gold.format(), quota.format()]
	var reached: bool = GameState.gold.ge(quota)
	_quota_bar.value = 1.0 if quota.is_zero() else clampf(GameState.gold.ratio(quota), 0.0, 1.0)
	_quota_bar.color = UITheme.leaf() if reached else UITheme.gold()
	_quota_bar.queue_redraw()
	var left: int = RunState.casts_left if RunState.round_open else RunState.next_casts()
	_casts_label.text = ("%d lancer%s" if RunState.round_open else "Prochaine : %d lancer%s") % [left, "s" if left > 1 else ""]
	var low: bool = RunState.round_open and left <= 2
	_casts_label.add_theme_color_override("font_color", UITheme.deep(UITheme.coral(), 0.2) if low else UITheme.ink())
	_casts_icon.set_icon(&"rod", UITheme.coral() if low else UITheme.ink(0.8))
	_end_hint.visible = RunState.round_open and left > 0
	_shop_hint.visible = RunState.shop_open()
	if RunState.shop_open():
		_quota_label.text = "%s / %s" % [GameState.gold.format(), quota.format()]
		_round_label.text = "Avant la manche %s" % RunState.round_label(RunState.current_round)


func _refresh_shop() -> void:
	for u: UpgradeData in EconomyManager.upgrades:
		if not _shop_rows.has(u.id):
			continue
		var row: Dictionary = _shop_rows[u.id]
		var lvl: int = EconomyManager.level(u.id)
		(row["level"] as Label).text = "Niv. %d" % lvl
		var maxed: bool = u.is_maxed(lvl)
		(row["now"] as Label).text = u.amount_text(lvl)
		(row["arrow"] as Control).visible = not maxed
		(row["next"] as Label).visible = not maxed
		(row["next"] as Label).text = u.amount_text(lvl + 1)
		(row["subject"] as Label).text = u.effect_subject() + (" (maximum)" if maxed else "")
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
		var cost: BigNumber = EconomyManager.purchase_cost(u.id)
		b.set_label(cost.format() if not maxed else "Max")
		b.disabled = not EconomyManager.can_buy(u.id)
		var missing: Label = row["missing"]
		missing.visible = b.disabled and not maxed
		missing.text = "Il manque %s" % cost.minus(GameState.gold).format()


func _refresh_shortcuts() -> void:
	if _shop_chip != null:
		_shortcuts.visible = _mode != "hidden" and not _shop_open
		_book_chip.visible = _mode in ["explore", "fishing"]
		_travel_chip.visible = _mode == "explore"
		# Les améliorations s'achètent chez le marchand, entre deux manches (plus de tiroir Tab).
		_shop_chip.visible = false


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
	else:
		AudioManager.play(&"achat", -2.0)


func _on_challenge_completed(c: ChallengeData) -> void:
	AudioManager.play(&"objectif", -2.0, 0.0)
	celebrate("Défi réussi : %s   +%d perles" % [c.display_name, c.pearls], UITheme.deep(UITheme.leaf(), 0.2), &"check")


func _on_content_unlocked(kind: StringName, _id: StringName, display_name: String) -> void:
	var what: String = "Nouveau pêcheur à la cabane" if kind == &"fisher" else "Nouvel objet chez le marchand"
	celebrate("%s : %s" % [what, display_name], UITheme.deep(UITheme.teal(), 0.2), &"sparkle")


func _on_rank_up(fish: FishData, rank: int) -> void:
	if rank < 2:
		return  # le premier rang (Bronze) est annoncé par « Nouvelle espèce » sur la carte de prise
	AudioManager.play(&"collection", -3.0, 0.0)
	celebrate("Aquapédia : %s passe %s" % [fish.display_name, CatchTable.RANK_NAMES[rank]],
		UITheme.deep(CatchTable.RANK_COLORS[rank], 0.35), &"medal")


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
	var top: float = 88.0 if _mode == "fishing" else 22.0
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
	_gold_box = HBoxContainer.new()
	_gold_box.add_theme_constant_override("separation", 12)
	row.add_child(_gold_box)
	_gold_box.add_child(UIIcon.make(&"coin", 38))
	_gold_label = UITheme.make_label("0", 32, 1.0, &"black")
	_gold_label.custom_minimum_size = Vector2(96.0, 0.0)
	_gold_box.add_child(_gold_label)
	# Au village : les perles, seule monnaie qui reste d'une run à l'autre.
	_pearl_box = HBoxContainer.new()
	_pearl_box.add_theme_constant_override("separation", 10)
	_pearl_box.visible = false
	row.add_child(_pearl_box)
	_pearl_box.add_child(UIIcon.make(&"pearl", 36, UITheme.pearl()))
	_pearl_label = UITheme.make_label("0", 32, 1.0, &"black")
	_pearl_label.add_theme_color_override("font_color", UITheme.pearl_ink())
	_pearl_label.custom_minimum_size = Vector2(56.0, 0.0)
	_pearl_box.add_child(_pearl_label)
	_pearl_box.add_child(UITheme.eyebrow("perles", UITheme.ink(0.7), 14))
	# Manche en cours : quota à atteindre avec l'or en poche, lancers restants.
	_run_box = HBoxContainer.new()
	_run_box.add_theme_constant_override("separation", 12)
	_run_box.visible = false
	row.add_child(_run_box)
	var sep := ColorRect.new()
	sep.color = UITheme.line()
	sep.custom_minimum_size = Vector2(2.0, 30.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_run_box.add_child(sep)
	_run_box.add_child(UIIcon.make(&"target", 28, UITheme.ink(0.8)))
	var quota := VBoxContainer.new()
	quota.add_theme_constant_override("separation", 3)
	quota.alignment = BoxContainer.ALIGNMENT_CENTER
	_run_box.add_child(quota)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	quota.add_child(line)
	_round_label = UITheme.eyebrow("Manche", UITheme.ink(0.7), 14)
	line.add_child(_round_label)
	_boss_pill = UITheme.pill("BOSS", UITheme.coral(), Color.WHITE, 11, &"eyebrow")
	_boss_pill.visible = false
	line.add_child(_boss_pill)
	_quota_label = UITheme.make_label("", 18, 1.0, &"bold")
	line.add_child(_quota_label)
	_quota_bar = FillBar.new()
	_quota_bar.custom_minimum_size = Vector2(190.0, 8.0)
	_quota_bar.back = UITheme.paper3()
	quota.add_child(_quota_bar)
	var sep2 := ColorRect.new()
	sep2.color = UITheme.line()
	sep2.custom_minimum_size = Vector2(2.0, 30.0)
	sep2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_run_box.add_child(sep2)
	_casts_icon = UIIcon.make(&"rod", 28, UITheme.ink(0.8))
	_run_box.add_child(_casts_icon)
	var casts := VBoxContainer.new()
	casts.add_theme_constant_override("separation", 2)
	casts.alignment = BoxContainer.ALIGNMENT_CENTER
	_run_box.add_child(casts)
	_casts_label = UITheme.make_label("", 18, 1.0, &"bold")
	casts.add_child(_casts_label)
	_end_hint = HBoxContainer.new()
	_end_hint.add_theme_constant_override("separation", 6)
	casts.add_child(_end_hint)
	_end_hint.add_child(UITheme.keycap("Entrée", 13))
	_end_hint.add_child(UITheme.make_label("finir la manche", 14, 0.72))
	_shop_hint = HBoxContainer.new()
	_shop_hint.add_theme_constant_override("separation", 6)
	_shop_hint.visible = false
	casts.add_child(_shop_hint)
	_shop_hint.add_child(UITheme.keycap("E", 13))
	_shop_hint.add_child(UITheme.make_label("marchand à l'étal (T : voyager)", 14, 0.72))


func _build_village_card() -> void:
	_village_card = PanelContainer.new()
	_village_card.add_theme_stylebox_override("panel", UITheme.hud_box(16.0, 20))
	_village_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_village_card.position = Vector2(24.0, 102.0)
	_village_card.custom_minimum_size = Vector2(370.0, 0.0)
	_village_card.visible = false
	add_child(_village_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_village_card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(UIIcon.make(&"home", 18, UITheme.ink(0.55)))
	head.add_child(UITheme.eyebrow("Village  ·  entre deux runs", UITheme.ink(0.7)))
	var text := UITheme.make_label("Talents, pêcheur, défis : prépare-toi, puis pars du grand ponton.", 17, 1.0, &"bold")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(338.0, 0.0)
	box.add_child(text)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	box.add_child(keys)
	keys.add_child(UITheme.keycap("E", 13))
	keys.add_child(UITheme.make_label("entrer  ·", 14, 0.72))
	keys.add_child(UITheme.keycap("T", 13))
	keys.add_child(UITheme.make_label("voyager jusqu'à un lieu", 14, 0.72))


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
	hover.bg_color = UITheme.paper().lerp(UITheme.ink(), 0.12)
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
	# Or disponible.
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
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for u: UpgradeData in EconomyManager.upgrades:
		list.add_child(_shop_row(u))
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
	next.add_theme_color_override("font_color", UITheme.deep(UITheme.leaf(), 0.15))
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
	var buy := UITheme.icon_button(&"coin", "", 130.0, &"Primary", 20, 19)
	buy.focus_mode = Control.FOCUS_NONE
	buy.custom_minimum_size = Vector2(130.0, 52.0)
	buy.pressed.connect(func() -> void: EconomyManager.buy(u.id))
	buy_col.add_child(buy)
	var missing := UITheme.make_label("", 13, 0.6, &"bold")
	missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_col.add_child(missing)
	_shop_rows[u.id] = {"card": card, "tile": tile, "button": buy, "level": level, "now": now, "arrow": arrow,
		"next": next, "subject": subject, "mile_box": mile_box, "mile": mile, "mile_bar": mile_bar,
		"missing": missing}
	return card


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

