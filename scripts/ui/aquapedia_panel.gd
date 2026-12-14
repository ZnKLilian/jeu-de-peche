class_name AquapediaPanel
extends Control
## Aquapédia (touche C) : les espèces de la zone, leurs records, rangs de collection et vraies probabilités.

signal closed

const COLUMNS: int = 4

var _pal: Palette
var _panel: PanelContainer
var _title: Label
var _summary: Label
var _grid: GridContainer
var _footer: Label
var _zone: StringName = &"etang"
var _affinity: Dictionary = {}
var _spot_name: String = ""


func _ready() -> void:
	_pal = Palette.get_default()
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(_pal.text, 0.25)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	_title = UITheme.make_label("Aquapédia", 40)
	head.add_child(_title)
	_summary = UITheme.make_label("", 20, 0.65)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_summary)
	var close := UITheme.make_button("Fermer", 150.0)
	close.custom_minimum_size.y = 50.0
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1440.0, 720.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)
	_footer = UITheme.make_label("", 16, 0.55)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer.custom_minimum_size = Vector2(1440.0, 0.0)
	box.add_child(_footer)


## `affinity` et `spot_name` : le spot où l'on pêche (probabilités de ce spot), sinon moyenne de la zone.
func open(zone: StringName = &"etang", affinity: Dictionary = {}, spot_name: String = "") -> void:
	_zone = zone
	_affinity = affinity
	_spot_name = spot_name
	_rebuild()
	visible = true
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.95, 0.95)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	for c: Node in _grid.get_children():
		c.queue_free()
	var list: Array[FishData] = EconomyManager.zone_species(_zone)
	var found: int = 0
	for f: FishData in list:
		if int(GameState.caught.get(f.id, 0)) > 0:
			found += 1
		_grid.add_child(_card(f))
	_title.text = "Aquapédia · %s" % EconomyManager.ZONE_NAMES.get(_zone, String(_zone))
	var bonus: float = (EconomyManager.collection_bonus() - 1.0) * 100.0
	var luck: float = EconomyManager.luck(false) * 100.0
	_summary.text = "Découvertes : %d / %d     ·     Bonus de valeur : +%s %%     ·     Chance : +%s %%%s" % [
		found, list.size(), FishingHUD.fr(bonus, 1), FishingHUD.fr(luck, 0),
		"     ·     %s" % _spot_name if _spot_name != "" else ""]
	var muts: PackedStringArray = []
	for m: StringName in Mutations.ORDER:
		if Mutations.condition(m) == "":
			muts.append("%s %s %% (×%s)" % [Mutations.display_name(m), FishingHUD.fr(Mutations.chance(m) * 100.0, 2),
				FishingHUD.fr(Mutations.multiplier_of(m), 0)])
	_footer.text = ("Rangs : Bronze, Argent, Or, Diamant (+0,5 %% de valeur chacun). Page complète : +5 %%. " +
		"Probabilités %s, hors pitié.\nMutations : %s.") % [
		"de ce spot" if _spot_name != "" else "moyennes de la zone", ",  ".join(muts)]


func _card(f: FishData) -> Control:
	var count: int = int(GameState.caught.get(f.id, 0))
	var unlocked: bool = EconomyManager.is_rank_unlocked(f.rarity)
	var known: bool = count > 0
	var rank: int = EconomyManager.collection_rank(f)
	var card := PanelContainer.new()
	var bg: Color = _pal.panel.darkened(0.04) if known else _pal.panel.darkened(0.08)
	var sb := UITheme.box(bg, 18, 0.0, 12)
	if rank > 0:
		sb.border_color = CatchTable.RANK_COLORS[rank]
		sb.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(345.0, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UITheme.box(Rarities.color(f.rarity), 10, 0.0, 4))
	var chip_l := UITheme.make_label("%s  %s" % [Rarities.symbol(f.rarity), Rarities.display_name(f.rarity)], 15)
	chip_l.add_theme_color_override("font_color", _pal.panel)
	chip.add_child(chip_l)
	top.add_child(chip)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	if rank > 0:
		var medal := UITheme.make_label("● %s" % CatchTable.RANK_NAMES[rank], 16)
		medal.add_theme_color_override("font_color", CatchTable.RANK_COLORS[rank].darkened(0.25))
		top.add_child(medal)
	var icon := FishIcon.new(f, known)
	icon.custom_minimum_size = Vector2(0.0, 84.0)
	box.add_child(icon)
	box.add_child(UITheme.make_label(f.display_name if known else "???", 22))
	if not unlocked:
		var need: int = int(CatchTable.UNLOCK.get(f.rarity, 0))
		box.add_child(UITheme.make_label("Rang verrouillé : se débloque au %s prestige" % ("1er" if need == 1 else "%de" % need), 15, 0.55))
		return card
	if known:
		box.add_child(UITheme.make_label("%d prise%s   ·   record %s cm" % [count, "s" if count > 1 else "",
			FishingHUD.fr(GameState.records.get(f.id, 0.0), 1)], 16, 0.7))
	else:
		box.add_child(UITheme.make_label("Pas encore pêché", 16, 0.55))
	var target: int = CatchTable.next_rank_target(f.rarity, count)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0.0, 8.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = 1.0
	bar.value = 1.0 if target == 0 else float(count) / float(target)
	var fill := UITheme.box(CatchTable.RANK_COLORS[mini(rank + 1, 4)], 4, 0.0, 0)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", UITheme.box(Color(_pal.text, 0.08), 4, 0.0, 0))
	line.add_child(bar)
	line.add_child(UITheme.make_label("Diamant !" if target == 0 else "%s %d / %d" % [CatchTable.RANK_NAMES[rank + 1], count, target], 14, 0.6))
	var p: float = EconomyManager.species_chance(f, _affinity)
	box.add_child(UITheme.make_label("Chance : %s" % CatchTable.odds_text(p), 15, 0.6))
	return card
