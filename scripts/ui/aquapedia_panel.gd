class_name AquapediaPanel
extends Control
## Aquapédia (touche C) : les espèces de la zone, leurs records, rangs de collection et vraies probabilités.

signal closed

const COLUMNS: int = 4

var _pal: Palette
var _panel: PanelContainer
var _title: Label
var _chips: HBoxContainer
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
	dim.color = UITheme.shade(0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(26.0, 28))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	var tile := PanelContainer.new()
	var tsb := UITheme.box(UITheme.teal(), 16, 0.0, 0.0)
	tsb.border_width_bottom = 4
	tsb.border_color = UITheme.teal().darkened(0.25)
	tile.add_theme_stylebox_override("panel", tsb)
	tile.custom_minimum_size = Vector2(64.0, 64.0)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tc := CenterContainer.new()
	tile.add_child(tc)
	tc.add_child(UIIcon.make(&"book", 36, Color.WHITE))
	head.add_child(tile)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Aquapédia"))
	_title = UITheme.title("", 36)
	titles.add_child(_title)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 10)
	_chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_chips)
	var close := UITheme.icon_button(&"close", "", 52.0, &"Secondary", 20)
	close.custom_minimum_size = Vector2(52.0, 52.0)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1460.0, 690.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	box.add_child(foot)
	_footer = UITheme.make_label("", 15, 0.55)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_footer)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(keys)
	keys.add_child(UITheme.keycap("C", 13))
	keys.add_child(UITheme.make_label("/", 15, 0.35, &"bold"))
	keys.add_child(UITheme.keycap("Échap", 13))
	keys.add_child(UITheme.make_label("fermer", 15, 0.5))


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
	for c: Node in _chips.get_children():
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
	_title.text = EconomyManager.ZONE_NAMES.get(_zone, String(_zone)) + ("  ·  " + _spot_name if _spot_name != "" else "")
	var luck: float = EconomyManager.luck(false) * 100.0
	_chips.add_child(_chip(&"fish", "Découvertes", "%d / %d" % [found, list.size()], UITheme.teal()))
	_chips.add_child(_chip(&"pearl", "Perles", str(GameState.pearls), UITheme.pearl_ink()))
	_chips.add_child(_chip(&"clover", "Chance", "+%s %%" % FishingHUD.fr(luck, 0), UITheme.deep(UITheme.leaf(), 0.15)))
	var muts: PackedStringArray = []
	for m: StringName in Mutations.ORDER:
		if Mutations.condition(m) == "":
			muts.append("%s %s %% (×%s)" % [Mutations.display_name(m), FishingHUD.fr(Mutations.chance(m) * 100.0, 2),
				FishingHUD.fr(Mutations.multiplier_of(m), 0)])
	_footer.text = ("Perles : %d à la découverte d'une espèce, puis %d, %d et %d aux rangs Argent, Or et Diamant ; %d par page complète. " +
		"Probabilités %s.\nMutations : %s.") % [MetaManager.PEARLS_BY_RANK[1], MetaManager.PEARLS_BY_RANK[2],
		MetaManager.PEARLS_BY_RANK[3], MetaManager.PEARLS_BY_RANK[4], MetaManager.PEARLS_PAGE,
		"de ce spot" if _spot_name != "" else "moyennes de la zone", ",  ".join(muts)]


func _chip(icon: StringName, caption: String, value: String, col: Color) -> Control:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UITheme.pill_box(UITheme.paper2(), 16.0, 8.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	chip.add_child(row)
	row.add_child(UIIcon.make(icon, 26, col))
	var col_box := VBoxContainer.new()
	col_box.add_theme_constant_override("separation", -2)
	row.add_child(col_box)
	col_box.add_child(UITheme.eyebrow(caption, UITheme.ink(0.5), 11))
	var v := UITheme.make_label(value, 20, 1.0, &"black")
	v.add_theme_color_override("font_color", col)
	col_box.add_child(v)
	return chip


func _card(f: FishData) -> Control:
	var count: int = int(GameState.caught.get(f.id, 0))
	var known: bool = count > 0
	var rank: int = EconomyManager.collection_rank(f)
	var rcol: Color = Rarities.color(f.rarity)
	var card := PanelContainer.new()
	var sb := UITheme.card_box(12.0)
	if not known:
		sb.bg_color = UITheme.paper2().lerp(UITheme.ink(), 0.04)
		sb.shadow_size = 0
	if rank > 0:
		sb.border_color = CatchTable.RANK_COLORS[rank]
		sb.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(354.0, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var well := PanelContainer.new()
	well.add_theme_stylebox_override("panel", UITheme.box(Color(rcol, 0.13 if known else 0.06), 12, 0.0, 6.0))
	box.add_child(well)
	var icon := FishIcon.new(f, known)
	icon.custom_minimum_size = Vector2(0.0, 92.0)
	well.add_child(icon)
	var badges := HBoxContainer.new()
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	well.add_child(badges)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badges.add_child(spacer)
	if rank > 0:
		var medal := UIIcon.make(&"medal", 30, CatchTable.RANK_COLORS[rank])
		medal.tooltip_text = CatchTable.RANK_NAMES[rank]
		badges.add_child(medal)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	box.add_child(name_row)
	var name_l := UITheme.make_label(f.display_name if known else "???", 22, 1.0 if known else 0.45, &"black")
	name_l.clip_text = true
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_l)
	var tag: Control = UITheme.pill("BOSS", UITheme.coral(), Color.WHITE, 13, &"eyebrow") if f.boss \
		else UITheme.icon_pill(StringName("r_" + String(f.rarity)), Rarities.display_name(f.rarity), rcol, Color.WHITE, 13)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(tag)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	box.add_child(stats)
	if known:
		stats.add_child(_stat(&"fish", "%d prise%s" % [count, "s" if count > 1 else ""]))
		stats.add_child(_stat(&"trophy", "%s cm" % FishingHUD.fr(GameState.records.get(f.id, 0.0), 1)))
	else:
		stats.add_child(UITheme.make_label("Pas encore pêché", 15, 0.5, &"bold"))
	if known:
		# Façon de se battre, apprise à la première prise ; le conseil s'affiche au survol.
		var fs: Array = FishData.FIGHT_STYLES.get(f.fight_style, FishData.FIGHT_STYLES[FishData.FightStyle.STEADY])
		if f.boss:
			fs = ["trois phases", "Longues courses, puis coups de tête, puis plongée finale. Une phase gagnée reste gagnée."]
		var how := _stat(&"rod", "Combat : %s" % fs[0])
		how.tooltip_text = fs[1]
		how.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(how)
	var target: int = CatchTable.next_rank_target(f.rarity, count)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	var bar := EconomyHUD.FillBar.new()
	bar.custom_minimum_size = Vector2(0.0, 7.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value = 1.0 if target == 0 else float(count) / float(target)
	bar.color = CatchTable.RANK_COLORS[mini(rank + 1, 4)]
	bar.back = UITheme.paper3()
	line.add_child(bar)
	line.add_child(UITheme.make_label("Diamant !" if target == 0 else "%s  %d / %d" % [CatchTable.RANK_NAMES[rank + 1], count, target], 13, 0.55, &"bold"))
	var odds := HBoxContainer.new()
	odds.add_theme_constant_override("separation", 6)
	box.add_child(odds)
	odds.add_child(UIIcon.make(&"target", 14, UITheme.ink(0.4)))
	var how_to: String = "Offrande en manche boss  ·  la moitié du quota" if f.boss \
		else CatchTable.odds_text(EconomyManager.species_chance(f, _affinity))
	odds.add_child(UITheme.make_label(how_to, 14, 0.55, &"bold"))
	return card


func _stat(icon: StringName, text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.add_child(UIIcon.make(icon, 16, UITheme.ink(0.4)))
	row.add_child(UITheme.make_label(text, 15, 0.7, &"bold"))
	return row
