class_name TalentPanel
extends Control
## Arbre des talents (au village, hors run) : trois branches de huit talents, payés en perles.
## Chaque talent se débloque quand le précédent de sa branche a au moins un niveau.
## Les règles (prix, déblocage, effets) sont dans EconomyManager ; ce panneau ne fait qu'afficher et demander.

signal closed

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
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(24.0, 26))
	_panel.custom_minimum_size = Vector2(1500.0, 0.0)
	center.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_panel.add_child(_body)
	EventBus.talent_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_if_open())
	EventBus.pearls_changed.connect(func(_p: int) -> void: _refresh_if_open())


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
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact")):
		get_viewport().set_input_as_handled()
		close_panel()


func _refresh_if_open() -> void:
	if visible:
		_rebuild.call_deferred()


# --- Construction ----------------------------------------------------------------------

func _rebuild() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_body.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Village  ·  bonus permanents, gardés d'une run à l'autre"))
	titles.add_child(UITheme.title("Arbre des talents", 40))
	var purse := HBoxContainer.new()
	purse.add_theme_constant_override("separation", 8)
	purse.alignment = BoxContainer.ALIGNMENT_END
	head.add_child(purse)
	purse.add_child(UIIcon.make(&"pearl", 32))
	var pl := UITheme.make_label("%d perle%s" % [GameState.pearls, "s" if GameState.pearls > 1 else ""], 30, 1.0, &"black")
	pl.add_theme_color_override("font_color", UITheme.pearl_ink())
	purse.add_child(pl)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	_body.add_child(columns)
	for branch: StringName in EconomyManager.TALENT_BRANCHES:
		_build_branch(columns, branch)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	_body.add_child(foot)
	var info := UITheme.make_label("Les perles se gagnent à la fin de chaque run : 1 par manche réussie, 3 par boss vaincu, 10 pour une victoire.",
		15, 0.55, &"bold")
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(info)
	foot.add_child(UITheme.keycap("Échap", 12))
	var close := UITheme.icon_button(&"close", "Fermer", 200.0, &"Secondary", 20, 20)
	close.pressed.connect(close_panel)
	foot.add_child(close)


func _build_branch(parent: Control, branch: StringName) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	var list: Array[TalentData] = EconomyManager.branch_talents(branch)
	var owned: int = 0
	for t: TalentData in list:
		owned += 1 if EconomyManager.talent_level(t.id) > 0 else 0
	var head := HBoxContainer.new()
	col.add_child(head)
	var name_l := UITheme.eyebrow(str(EconomyManager.BRANCH_NAMES.get(branch, branch)), UITheme.ink(0.7), 16)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	head.add_child(UITheme.make_label("%d / %d" % [owned, list.size()], 15, 0.5, &"bold"))
	var prev: TalentData = null
	for t: TalentData in list:
		_build_card(col, t, prev)
		prev = t


func _build_card(col: VBoxContainer, t: TalentData, prev: TalentData) -> void:
	var lvl: int = EconomyManager.talent_level(t.id)
	var unlocked: bool = EconomyManager.talent_unlocked(t.id)
	var maxed: bool = t.is_maxed(lvl)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(9.0))
	col.add_child(card)
	if not unlocked:
		card.modulate.a = 0.5
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var tint: Color = UITheme.teal().darkened(0.2) if lvl > 0 else UITheme.ink(0.55)
	row.add_child(UIIcon.make(t.icon if unlocked else &"lock", 26, tint))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 6)
	text.add_child(title)
	title.add_child(UITheme.make_label(t.display_name, 17, 1.0, &"black"))
	title.add_child(UITheme.make_label("niv. %d / %d" % [lvl, t.max_level], 14, 0.55, &"bold"))
	var sub: String
	if not unlocked and prev != null:
		sub = "Après « %s »" % prev.display_name
	elif lvl == 0 or maxed or not "%s" in t.effect_text:
		sub = t.describe(maxi(lvl, 1))
	else:
		sub = "%s → %s" % [t.describe(lvl), t.amount_text(lvl + 1)]
	var eff := UITheme.make_label(sub, 14, 0.6)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(eff)
	var b := UITheme.icon_button(&"check" if maxed else &"pearl", "" if maxed else str(EconomyManager.talent_cost(t.id)),
		96.0, &"Gold", 18, 16)
	b.custom_minimum_size.y = 40.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not EconomyManager.can_buy_talent(t.id)
	b.tooltip_text = "Au maximum" if maxed else ("%d perles" % EconomyManager.talent_cost(t.id))
	var id: StringName = t.id
	b.pressed.connect(func() -> void:
		if EconomyManager.buy_talent(id):
			AudioManager.play(&"achat", -3.0)
			SaveManager.save_game()
		else:
			AudioManager.play(&"clic", -8.0, 0.05, 0.7))
	row.add_child(b)
