class_name EconomyHUD
extends Control
## Affichage de la partie, écrit à même la nuit : pendant une run, la manche, l'or face au quota et les lancers
## comptés en bâtonnets, en haut à gauche ; au village, les perles et un rappel du départ au grand ponton.
## Raccourcis en haut à droite, et annonces au centre (paliers, rangs d'Aquapédia, défis réussis, déblocages).

signal aquapedia_requested
signal travel_requested

const MARGIN := Vector2(44.0, 34.0)


## Lancers restants comptés en bâtonnets, par paquets de cinq, comme dans un carnet.
class Tally:
	extends Control

	const GAP: float = 9.0
	const GROUP: float = 12.0
	const MOST: int = 25

	var count: int = 0
	var color: Color = Color.WHITE

	func set_count(n: int, col: Color) -> void:
		count = mini(n, MOST)
		color = col
		var groups: int = ceili(count / 5.0)
		custom_minimum_size = Vector2(count * GAP + maxi(groups - 1, 0) * GROUP, 26.0)
		queue_redraw()

	func _draw() -> void:
		for i in count:
			var g: int = i / 5
			var x: float = 4.0 + i * GAP + g * GROUP
			var lean: float = WornBox._noise(float(i), 3.0) * 1.6
			if i % 5 == 4:  # le cinquième barre les quatre autres
				draw_line(Vector2(x - GAP * 4.6, 21.0), Vector2(x - GAP * 0.4, 5.0), color, 2.2, true)
			else:
				draw_line(Vector2(x + lean, 3.0), Vector2(x - lean, 23.0), color, 2.4, true)


var _mode: String = "hidden"
var _top: PanelContainer
var _gold_box: HBoxContainer
var _gold_label: Label
var _pearl_box: HBoxContainer
var _pearl_label: Label
var _gold_shown: float = 0.0
var _gold_tween: Tween
var _run_box: VBoxContainer
var _round_label: Label
var _boss_pill: PanelContainer
var _quota_label: Label
var _quota_bar: InkBar
## Entre deux manches : « Marchand à l'étal · E ».
var _shop_hint: HBoxContainer
var _casts_label: Label
var _tally: Tally
var _end_hint: HBoxContainer
## Au village : rappel de ce qu'on y fait et du départ au grand ponton.
var _village_card: PanelContainer
var _covered: bool = false  ## un panneau est ouvert : plus rien ne dépasse derrière lui
var _shortcuts: PanelContainer
var _travel_chip: Button
var _toast: PanelContainer
var _toast_icon: UIIcon
var _toast_label: Label
var _toast_queue: Array[Array] = []
var _toast_busy: bool = false


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_village_card()
	_build_shortcuts()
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
	EventBus.round_ended.connect(func(_report: Dictionary) -> void: _refresh_run())
	EventBus.shop_changed.connect(_refresh_run)
	EventBus.casts_changed.connect(func(_left: int) -> void:
		_refresh_run()
		_bump(_casts_label))
	set_mode("hidden")


# --- API ---------------------------------------------------------------------------

## "hidden" (menu), "explore" ou "fishing".
func set_mode(mode: String) -> void:
	_mode = mode
	_refresh_visible()
	if mode != "hidden":
		refresh()


## Un panneau est ouvert : l'affichage s'efface derrière lui.
func set_covered(on: bool) -> void:
	if on == _covered:
		return
	_covered = on
	_refresh_visible()
	_refresh_run()


func refresh() -> void:
	_gold_shown = GameState.gold.to_float()
	_refresh_gold(false)
	_refresh_pearls(false)
	_refresh_run()


## Vrai si la souris survole un élément cliquable de cette interface.
func wants_mouse() -> bool:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	return hovered != null and is_ancestor_of(hovered)


## Montant qui s'envole vers le compteur d'or.
func fly_gold(amount: BigNumber, from: Vector2) -> void:
	var row := UITheme.mark(&"coin", "+%s" % amount.format(), UITheme.wax(), 36, &"black")
	UITheme.on_night(row.get_child(1) as Label)
	add_child(row)
	row.position = from - Vector2(60.0, 20.0)
	var target: Vector2 = _gold_label.global_position + Vector2(_gold_label.size.x + 6.0, -6.0)
	var tw := row.create_tween()
	tw.tween_property(row, "position", row.position + Vector2(0.0, -36.0), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "position", target, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(row, "scale", Vector2(0.55, 0.55), 0.55)
	tw.parallel().tween_property(row, "modulate:a", 0.0, 0.12).set_delay(0.43)
	tw.tween_callback(row.queue_free)


## Annonce en haut, au centre (mise en file s'il y en a déjà une).
func celebrate(text: String, color: Color, icon: StringName = &"sparkle") -> void:
	_toast_queue.append([text, color, icon])
	if not _toast_busy:
		_next_toast()


# --- Rafraîchissement -------------------------------------------------------------------

func _refresh_visible() -> void:
	var on: bool = _mode != "hidden" and not _covered
	_top.visible = on
	_shortcuts.visible = on
	_travel_chip.visible = _mode == "explore"
	_shortcuts.reset_size()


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


func _set_gold_text(v: float) -> void:
	_gold_shown = v
	_gold_label.text = BigNumber.of(roundf(v)).format() if v < 1e15 else GameState.gold.format()


func _refresh_pearls(animate: bool) -> void:
	_pearl_label.text = str(GameState.pearls)
	if animate and _pearl_box.visible:
		_bump(_pearl_label)


## Tampon « Boss » : rappelle la touche de l'offrande, puis l'état du boss pendant la manche.
func _refresh_boss() -> void:
	if not _boss_pill.visible:
		return
	var text: String = "Boss"
	if RunState.round_open:
		match RunState.boss_state:
			&"appelee":
				var coming: FishData = RunState.boss_fish()
				text = "Boss  ·  " + (coming.boss_cue(FishData.BOSS_CUE_COMING, "il vient") if coming != null else "il vient")
			&"partie":
				text = "Boss  ·  passé"
			_:
				if RunState.can_call_boss():
					text = "Boss  ·  %s : offrande" % InputSetup.key_label(KEY_R)
	(_boss_pill.get_child(0) as Label).text = text


## Manche en cours : numéro, or en poche face au quota, lancers restants. Au village : les perles à la place.
func _refresh_run() -> void:
	if _run_box == null:
		return
	_run_box.visible = RunState.active
	_gold_box.visible = RunState.active
	_pearl_box.visible = not RunState.active
	_village_card.visible = _mode != "hidden" and not RunState.active and not _covered
	_top.custom_minimum_size = Vector2(320.0, 150.0) if _village_card.visible else Vector2.ZERO  # le lavis couvre aussi le rappel
	_top.reset_size()
	if not RunState.active:
		return
	var label: String = RunState.round_label(RunState.current_round)
	_round_label.text = "Avant la manche %s" % label if RunState.shop_open() else "Manche %s" % label
	_boss_pill.visible = RunState.is_boss_round(RunState.current_round)
	_refresh_boss()
	var quota: BigNumber = RunState.quota
	var reached: bool = GameState.gold.ge(quota)
	_quota_label.text = "sur %s" % quota.format() + ("  ·  quota atteint" if reached else "")
	_quota_label.add_theme_color_override("font_color", UITheme.lichen() if reached else UITheme.ink(0.8))
	_quota_bar.set_bar(1.0 if quota.is_zero() else clampf(GameState.gold.ratio(quota), 0.0, 1.0),
		UITheme.lichen() if reached else UITheme.wax())
	var left: int = RunState.casts_left if RunState.round_open else RunState.next_casts()
	var low: bool = RunState.round_open and left <= 2
	var col: Color = UITheme.ember() if low else UITheme.ink()
	_tally.set_count(left, col)
	_casts_label.text = ("%d lancer%s" if RunState.round_open else "%d lancer%s à la prochaine") % [left, "s" if left > 1 else ""]
	_casts_label.add_theme_color_override("font_color", col)
	_end_hint.visible = RunState.round_open and left > 0
	_shop_hint.visible = RunState.shop_open()


# --- Événements ------------------------------------------------------------------

func _on_upgrade_bought(id: StringName, level: int, milestone: bool) -> void:
	if milestone:
		AudioManager.play(&"record", 0.0, 0.0)
		celebrate("%s niveau %d : effet doublé" % [EconomyManager.upgrade(id).display_name, level], UITheme.wax(), &"star")
	else:
		AudioManager.play(&"achat", -2.0)


func _on_challenge_completed(c: ChallengeData) -> void:
	AudioManager.play(&"objectif", -2.0, 0.0)
	celebrate("Défi réussi : %s   +%d perles" % [c.display_name, c.pearls], UITheme.lichen(), &"check")


func _on_content_unlocked(kind: StringName, _id: StringName, display_name: String) -> void:
	var what: String = "Nouveau pêcheur à la cabane" if kind == &"fisher" else "Nouvel objet chez le marchand"
	celebrate("%s : %s" % [what, display_name], UITheme.wax(), &"sparkle")


func _on_rank_up(fish: FishData, rank: int) -> void:
	if rank < 2:
		return  # le premier rang (Bronze) est annoncé par « Nouvelle espèce » sur la carte de prise
	AudioManager.play(&"collection", -3.0, 0.0)
	celebrate("Aquapédia : %s passe %s" % [fish.display_name, CatchTable.RANK_NAMES[rank]],
		UITheme.muted(CatchTable.RANK_COLORS[rank]), &"medal")


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var item: Array = _toast_queue.pop_front()
	_toast_label.text = item[0]
	_toast_label.add_theme_color_override("font_color", item[1])
	_toast_icon.set_icon(item[2], item[1])
	_toast.reset_size()
	# En pêche, l'annonce passe sous la série de prises au lieu de la recouvrir.
	var top: float = 104.0 if _mode == "fishing" else 38.0
	_toast.position = Vector2((get_viewport_rect().size.x - _toast.size.x) * 0.5, top + 10.0)
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(_toast, "position:y", top, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2 if _toast_queue.size() < 3 else 0.9)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_next_toast)


## Un nombre qui change s'éclaire et gonfle à peine.
func _bump(c: Control) -> void:
	c.pivot_offset = Vector2(0.0, c.size.y * 0.5)
	c.scale = Vector2(1.08, 1.08)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# --- Construction ----------------------------------------------------------------

func _build_top() -> void:
	_top = PanelContainer.new()
	_top.add_theme_stylebox_override("panel", UITheme.wash_box())
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.position = MARGIN
	add_child(_top)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_top.add_child(col)
	# Au village : les perles, seule monnaie qui reste d'une run à l'autre.
	_pearl_box = HBoxContainer.new()
	_pearl_box.add_theme_constant_override("separation", 12)
	_pearl_box.visible = false
	col.add_child(_pearl_box)
	_pearl_box.add_child(UIIcon.make(&"pearl", 28, UITheme.pearl()))
	_pearl_label = UITheme.on_night(UITheme.colored("0", 38, UITheme.pearl(), &"black"))
	_pearl_box.add_child(_pearl_label)
	_pearl_box.add_child(UITheme.on_night(UITheme.make_label("perles", 22, 0.8)))
	# Pendant une run : manche, or face au quota, lancers restants.
	_run_box = VBoxContainer.new()
	_run_box.add_theme_constant_override("separation", 5)
	_run_box.visible = false
	col.add_child(_run_box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_run_box.add_child(head)
	_round_label = UITheme.on_night(UITheme.make_label("Manche", 30, 1.0, &"bold"))
	head.add_child(_round_label)
	_boss_pill = UITheme.stamp("Boss")
	_boss_pill.visible = false
	head.add_child(_boss_pill)
	_gold_box = HBoxContainer.new()
	_gold_box.add_theme_constant_override("separation", 10)
	_run_box.add_child(_gold_box)
	_gold_box.add_child(UIIcon.make(&"coin", 26, UITheme.wax()))
	_gold_label = UITheme.on_night(UITheme.colored("0", 38, UITheme.wax(), &"black"))
	_gold_box.add_child(_gold_label)
	_quota_label = UITheme.on_night(UITheme.make_label("", 22, 0.8))
	_quota_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gold_box.add_child(_quota_label)
	_quota_bar = InkBar.make(Vector2(300.0, 9.0), UITheme.wax(), 4)
	_quota_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_run_box.add_child(_quota_bar)
	_run_box.add_child(UITheme.spacer(2.0))
	var casts := HBoxContainer.new()
	casts.add_theme_constant_override("separation", 14)
	_run_box.add_child(casts)
	_tally = Tally.new()
	_tally.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tally.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	casts.add_child(_tally)
	_casts_label = UITheme.on_night(UITheme.make_label("", 22, 1.0, &"bold"))
	casts.add_child(_casts_label)
	_end_hint = _hint([["Entrée", "finir la manche"]])
	_run_box.add_child(_end_hint)
	_shop_hint = _hint([["E", "marchand à l'étal"], ["T", "voyager"]])
	_shop_hint.visible = false
	_run_box.add_child(_shop_hint)


func _hint(pairs: Array) -> HBoxContainer:
	var row: HBoxContainer = Sheet.key_hints(pairs)
	for i in range(1, row.get_child_count(), 2):
		var l := UITheme.on_night(row.get_child(i) as Label)
		l.add_theme_color_override("font_color", UITheme.ink(0.8))
	return row


func _build_village_card() -> void:
	_village_card = PanelContainer.new()
	_village_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_village_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_village_card.position = MARGIN + Vector2(0.0, 60.0)
	_village_card.visible = false
	add_child(_village_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_village_card.add_child(box)
	var text: Label = UITheme.on_night(Sheet.note("Talents, pêcheur, défis : prépare-toi,\npuis pars du grand ponton.", 21, 0.92))
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(text)
	box.add_child(_hint([["E", "entrer"], ["T", "voyager"]]))


## Raccourcis en haut à droite, cliquables et rappelant leur touche.
func _build_shortcuts() -> void:
	_shortcuts = PanelContainer.new()
	_shortcuts.add_theme_stylebox_override("panel", UITheme.wash_box(0.0, 0.0))
	_shortcuts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shortcuts)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_shortcuts.add_child(row)
	_travel_chip = _shortcut("Voyager", "T")
	_travel_chip.pressed.connect(func() -> void: travel_requested.emit())
	row.add_child(_travel_chip)
	var book: Button = _shortcut("Aquapédia", "C")
	book.pressed.connect(func() -> void: aquapedia_requested.emit())
	row.add_child(book)
	_shortcuts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_shortcuts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_shortcuts.position += Vector2(-MARGIN.x + 10.0, MARGIN.y - 6.0)


func _shortcut(text: String, key: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.theme_type_variation = &"Ghost"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(UITheme.on_night(UITheme.make_label(text, 21, 0.92)))
	row.add_child(UITheme.keycap(key))
	row.position = Vector2(12.0, 5.0)
	row.minimum_size_changed.connect(func() -> void: b.custom_minimum_size = row.get_combined_minimum_size() + Vector2(24.0, 10.0))
	b.custom_minimum_size = row.get_combined_minimum_size() + Vector2(24.0, 10.0)
	return b


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", UITheme.wash_box(18.0, 4.0))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_toast.add_child(row)
	_toast_icon = UIIcon.make(&"sparkle", 24)
	row.add_child(_toast_icon)
	_toast_label = UITheme.on_night(UITheme.make_label("", 26, 1.0, &"bold"))
	row.add_child(_toast_label)
