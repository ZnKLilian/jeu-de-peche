class_name AquapediaPanel
extends Sheet
## Aquapédia (touche C) : les espèces de la zone, leurs records, rangs de collection et les zones où elles vivent.

signal closed

const COLUMNS: int = 4

var _title: Label
var _chips: HBoxContainer
var _grid: GridContainer
var _footer: Label
var _scroll: ScrollContainer
var _zone: StringName = &"etang"


func _ready() -> void:
	build_sheet(0.0)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 30)
	_title = heading("Aquapédia", "", _chips)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(1540.0, 660.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_body.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)  # place des marques de choix
	_scroll.add_child(pad)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 22)
	_grid.add_theme_constant_override("v_separation", 22)
	pad.add_child(_grid)
	_body.add_child(UITheme.divider())
	_footer = note("", 18, 0.72)
	_body.add_child(_footer)
	var foot := HBoxContainer.new()
	_body.add_child(foot)
	foot.add_child(key_hints([["C", "ou"], ["Échap", "fermer"]]))
	var close := UITheme.make_button("Fermer", 180.0)
	close.pressed.connect(close_panel)
	foot.add_child(close)


func open(zone: StringName = &"etang") -> void:
	_zone = zone
	_rebuild()
	_scroll.scroll_vertical = 0
	appear()
	AudioManager.play(&"clic", -6.0, 0.05, 0.8)


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"collection")):
		close_panel()
		get_viewport().set_input_as_handled()


func _rebuild() -> void:
	for box: Control in [_grid, _chips]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var list: Array[FishData] = EconomyManager.zone_species(_zone)
	var found: int = 0
	for f: FishData in list:
		if int(GameState.caught.get(f.id, 0)) > 0:
			found += 1
		_grid.add_child(_card(f))
	# Le boss de la zone ferme la page : il ne compte pas dans les découvertes, il se gagne en manche boss.
	var boss: FishData = EconomyManager.boss_of(_zone)
	if boss != null:
		_grid.add_child(_card(boss))
	_title.text = EconomyManager.ZONE_NAMES.get(_zone, String(_zone))
	var luck: float = EconomyManager.luck() * 100.0
	_chips.add_child(UITheme.mark(&"fish", "%d / %d espèces" % [found, list.size()], UITheme.ink(0.92), 23))
	_chips.add_child(UITheme.mark(&"clover", "Chance +%s %%" % FishingHUD.fr(luck, 0), UITheme.lichen(), 23))
	_chips.add_child(VillagePanel.pearl_counter(GameState.pearls, 28))
	var muts: PackedStringArray = []
	for m: StringName in Mutations.ORDER:
		if Mutations.condition(m) == "":
			muts.append("%s ×%s" % [Mutations.display_name(m), FishingHUD.fr(Mutations.multiplier_of(m), 0)])
	_footer.text = ("Perles : %d à la découverte d'une espèce, puis %d, %d et %d aux rangs Argent, Or et Diamant ; %d par page complète. " +
		"Plus on descend, plus les rangs rares et les mutations sont probables.\nMutations : %s.") % [MetaManager.PEARLS_BY_RANK[1],
		MetaManager.PEARLS_BY_RANK[2], MetaManager.PEARLS_BY_RANK[3], MetaManager.PEARLS_BY_RANK[4], MetaManager.PEARLS_PAGE, ",  ".join(muts)]


## Fiche d'une espèce : son portrait (ou son ombre), son nom, ses records, son rang.
func _card(f: FishData) -> Control:
	var count: int = int(GameState.caught.get(f.id, 0))
	var known: bool = count > 0
	var rank: int = EconomyManager.collection_rank(f)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.frame_box(Color(UITheme.muted(CatchTable.RANK_COLORS[rank]), 0.8) if rank > 0 else UITheme.ink(0.18), 16.0))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(350.0, 0.0)
	# Choisissable au clavier ou à la manette, pour parcourir la page.
	card.focus_mode = Control.FOCUS_ALL
	card.draw.connect(func() -> void:
		if card.has_focus():
			card.draw_style_box(UITheme.focus_box(), Rect2(Vector2.ZERO, card.size)))
	card.focus_entered.connect(card.queue_redraw)
	card.focus_exited.connect(card.queue_redraw)
	var box: VBoxContainer = column(card, 1.0, 2)
	var rcol: Color = UITheme.ember() if f.boss else UITheme.rarity(f.rarity)
	var rarity := UITheme.mark(StringName("r_" + String(f.rarity)), "Boss" if f.boss else Rarities.display_name(f.rarity),
		rcol if known else Color(rcol, 0.7), 18, &"bold")
	box.add_child(rarity)
	var icon := FishIcon.new(f, known)
	icon.custom_minimum_size = Vector2(0.0, 128.0)
	box.add_child(icon)
	var name_l := UITheme.title(f.display_name if known else "Inconnu", 30)
	name_l.clip_text = true
	if not known:
		name_l.add_theme_color_override("font_color", UITheme.ink(0.6))
	box.add_child(name_l)
	if known:
		box.add_child(UITheme.make_label("%d prise%s  ·  record %s cm" % [count, "s" if count > 1 else "",
			FishingHUD.fr(GameState.records.get(f.id, 0.0), 1)], 19, 0.88))
		var top: StringName = GameState.best_rarity.get(f.id, f.rarity)
		if not f.boss and Rarities.rank(top) > Rarities.rank(f.rarity):
			box.add_child(UITheme.mark(StringName("r_" + String(top)), "Déjà remonté %s" % Rarities.display_name(top), UITheme.rarity(top), 18))
	# Où le trouver, même s'il est encore inconnu : de quoi savoir jusqu'où descendre.
	var where: String = "Tanière à %d m, après l'offrande" % (EconomyManager.descent(f.zone).boss_lair * DescentRules.METRES) if f.boss \
		else _range(EconomyManager.descent(f.zone).habitat(f.id))
	box.add_child(note(where, 18, 0.78))
	if known:
		var target: int = CatchTable.next_rank_target(f.rarity, count)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		box.add_child(line)
		var bar := InkBar.make(Vector2(0.0, 8.0), UITheme.muted(CatchTable.RANK_COLORS[mini(rank + 1, 4)]))
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.value = 1.0 if target == 0 else float(count) / float(target)
		line.add_child(bar)
		line.add_child(UITheme.make_label("rang Diamant" if target == 0 else "%s à %d" % [CatchTable.RANK_NAMES[rank + 1], target], 18, 0.76))
	return card


## Zones où vit une espèce ; une longue liste se résume à la première et à la dernière.
static func _range(zones: PackedStringArray) -> String:
	return ", ".join(zones) if zones.size() <= 3 else "%s… jusqu'à : %s" % [zones[0], zones[-1]]
