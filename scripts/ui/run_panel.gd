class_name RunPanel
extends Control
## Panneaux de la run, par-dessus le jeu :
## - bilan d'une manche gagnée (bonus des lancers, intérêts, quota prélevé), qui renvoie vers le marchand de l'étal ;
## - récapitulatif de fin de run, gagnée ou perdue (prises, or pêché, meilleure prise, durée), avec les perles
##   gagnées, les défis réussis et ce qui s'est débloqué ; il renvoie au village.

## « Aller au marchand » : le bilan se ferme, le joueur marche jusqu'à l'étal.
signal continue_requested
## « Retour au village » après le récapitulatif.
signal village_requested
## « Menu principal » après le récapitulatif.
signal menu_requested

var _panel: PanelContainer
var _box: VBoxContainer
## Action du bouton principal (Entrée) : &"next" ou &"village".
var _primary: StringName = &""


func _ready() -> void:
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
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(30.0, 28))
	_panel.custom_minimum_size = Vector2(620.0, 0.0)
	center.add_child(_panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_panel.add_child(_box)


## Bilan d'une manche gagnée qui n'est pas la dernière.
func show_round(report: Dictionary) -> void:
	_clear()
	_primary = &"next"
	_box.add_child(UITheme.eyebrow("Manche %s%s" % [report["label"], "  ·  boss" if report["boss"] else ""]))
	_box.add_child(UITheme.title("Quota atteint !", 40))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 8)
	_box.add_child(lines)
	var bonus: BigNumber = report["bonus"]
	var gold_before: BigNumber = report["gold_before"]
	var interest: BigNumber = report.get("interest", BigNumber.new())
	# Or en poche avant bonus et intérêts : ce qui a été pêché, plus le reste de la manche d'avant, moins les achats.
	lines.add_child(_line(&"coin", "En poche", gold_before.minus(bonus).minus(interest).format(), UITheme.ink()))
	if int(report["casts_left"]) > 0:
		lines.add_child(_line(&"rod", "Lancers non utilisés (%d)" % int(report["casts_left"]), "+%s" % bonus.format(),
			UITheme.deep(UITheme.leaf(), 0.2)))
	if not interest.is_zero():
		lines.add_child(_line(&"bag", "Bas de laine (intérêts)", "+%s" % interest.format(), UITheme.deep(UITheme.leaf(), 0.2)))
	lines.add_child(_line(&"target", "Quota", "−%s" % (report["quota"] as BigNumber).format(), UITheme.deep(UITheme.coral(), 0.2)))
	lines.add_child(UITheme.divider())
	lines.add_child(_line(&"coin", "Il te reste", (report["gold_after"] as BigNumber).format(), UITheme.gold_ink(), 24))
	var next: int = RunState.current_round
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(14.0))
	_box.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	head.add_child(UITheme.make_label("Manche suivante : %s" % RunState.round_label(next), 20, 1.0, &"bold"))
	if RunState.is_boss_round(next):
		head.add_child(UITheme.pill("BOSS", UITheme.coral(), Color.WHITE, 12, &"eyebrow"))
	col.add_child(UITheme.make_label("Quota %s  ·  %d lancers" % [RunState.quota.format(), RunState.next_casts()], 17, 0.6, &"bold"))
	var where := UITheme.make_label("Le marchand t'attend à l'étal du comptoir (E). La manche suivante se lance depuis son étal.",
		16, 0.6, &"bold")
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(where)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_box.add_child(buttons)
	var go := UITheme.icon_button(&"arrow_right", "Aller au marchand", 320.0, &"Primary", 22, 22)
	go.pressed.connect(_on_next)
	buttons.add_child(go)
	_box.add_child(_enter_hint("continuer"))
	_open()


## Récapitulatif de fin de run. `report` : bilan de la dernière manche (vide après un abandon).
func show_end(summary: Dictionary, report: Dictionary) -> void:
	_clear()
	_primary = &"village"
	var won: bool = summary["result"] == &"victoire"
	_box.add_child(UITheme.eyebrow("Run n° %d  ·  graine %d" % [int(GameState.stat("runs")), int(summary["seed"])]))
	var title: Label = UITheme.title("Run gagnée !" if won else "Run perdue", 44)
	title.add_theme_color_override("font_color", UITheme.deep(UITheme.leaf(), 0.3) if won else UITheme.deep(UITheme.coral(), 0.25))
	_box.add_child(title)
	if not won and not report.is_empty():
		var missing: BigNumber = (report["quota"] as BigNumber).minus(report["gold_before"])
		var why := UITheme.make_label("Manche %s : il manquait %s pièces pour le quota de %s." % [
			report["label"], missing.format(), (report["quota"] as BigNumber).format()], 19, 0.7, &"bold")
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(why)
	elif won:
		_box.add_child(UITheme.make_label("Toutes les manches sont passées.", 19, 0.7, &"bold"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_box.add_child(grid)
	grid.add_child(_stat(&"target", "Manches gagnées", "%d / %d" % [int(summary["rounds_won"]), int(summary["rounds"])]))
	grid.add_child(_stat(&"fish", "Prises", str(int(summary["catches"]))))
	grid.add_child(_stat(&"coin", "Or pêché", (summary["earned"] as BigNumber).format()))
	grid.add_child(_stat(&"star", "Ferrages Parfaits", str(int(summary["perfects"]))))
	grid.add_child(_stat(&"clock", "Durée", _duration(float(summary["time"]))))
	var best: Dictionary = summary["best"]
	if best.is_empty():
		grid.add_child(_stat(&"trophy", "Meilleure prise", "—"))
	else:
		grid.add_child(_stat(&"trophy", "Meilleure prise", "%s  ·  %s" % [best["name"], (best["value"] as BigNumber).format()],
			UITheme.deep(Rarities.color(best["rarity"]), 0.2)))
	_build_pearls(summary)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_box.add_child(buttons)
	var menu := UITheme.icon_button(&"exit", "Menu principal", 240.0, &"Secondary", 22, 20)
	menu.pressed.connect(_on_menu)
	buttons.add_child(menu)
	var home := UITheme.icon_button(&"home", "Retour au village", 300.0, &"Primary", 22, 22)
	home.pressed.connect(_on_village)
	buttons.add_child(home)
	_box.add_child(_enter_hint("retour au village"))
	_open()


## Perles de la run (fin de run, puis défis et Aquapédia en chemin), défis réussis et déblocages.
func _build_pearls(summary: Dictionary) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(14.0))
	_box.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var t := UITheme.make_label("Perles gagnées", 20, 1.0, &"bold")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var total: int = int(summary.get("pearls_total", 0))
	head.add_child(VillagePanel.pearl_counter(total, 26, "+"))
	var reward: Dictionary = summary.get("pearls", {})
	var end_total: int = int(reward.get("total", 0))
	var parts: Array[String] = []
	if int(reward.get("rounds", 0)) > 0:
		parts.append("manches %d" % int(reward["rounds"]))
	if int(reward.get("bosses", 0)) > 0:
		parts.append("boss %d" % int(reward["bosses"]))
	if int(reward.get("victory", 0)) > 0:
		parts.append("victoire %d" % int(reward["victory"]))
	if int(reward.get("bonus", 0)) > 0:
		parts.append("Pluie de perles %d" % int(reward["bonus"]))
	if total - end_total > 0:
		parts.append("défis et Aquapédia %d" % (total - end_total))
	var detail: String = "  ·  ".join(parts) if not parts.is_empty() else "Aucune cette fois : gagne une manche pour en rapporter."
	col.add_child(UITheme.make_label(detail, 15, 0.6, &"bold"))
	var done: Array = summary.get("challenges", [])
	if not done.is_empty():
		col.add_child(_tag_line(&"check", "Défis réussis : " + ", ".join(done), UITheme.deep(UITheme.leaf(), 0.25)))
	var unlocks: Array = summary.get("unlocks", [])
	if not unlocks.is_empty():
		col.add_child(_tag_line(&"sparkle", "Débloqué : " + ", ".join(unlocks), UITheme.deep(UITheme.teal(), 0.2)))
	col.add_child(UITheme.make_label("Au village : %d perles  ·  l'arbre des talents t'attend." % GameState.pearls, 14, 0.5))


func _tag_line(icon: StringName, text: String, col: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UIIcon.make(icon, 18, col))
	var l := UITheme.make_label(text, 15, 1.0, &"bold")
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func close_panel() -> void:
	visible = false
	_primary = &""


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"end_round"):
		get_viewport().set_input_as_handled()
		if _primary == &"next":
			_on_next()
		elif _primary == &"village":
			_on_village()


func _on_next() -> void:
	close_panel()
	AudioManager.play(&"clic", -4.0, 0.05, 1.1)
	continue_requested.emit()


func _on_village() -> void:
	close_panel()
	AudioManager.play(&"clic", -4.0, 0.05, 1.1)
	village_requested.emit()


func _on_menu() -> void:
	close_panel()
	AudioManager.play(&"clic", -4.0, 0.05, 0.9)
	menu_requested.emit()


func _open() -> void:
	visible = true
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _clear() -> void:
	for c: Node in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _line(icon: StringName, caption: String, value: String, col: Color, font_px: int = 20) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UIIcon.make(icon, 22, UITheme.ink(0.6)))
	var l := UITheme.make_label(caption, 19, 0.75, &"bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var v := UITheme.make_label(value, font_px, 1.0, &"black")
	v.add_theme_color_override("font_color", col)
	row.add_child(v)
	return row


func _stat(icon: StringName, caption: String, value: String, col: Color = UITheme.ink()) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(12.0))
	card.custom_minimum_size = Vector2(275.0, 0.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	row.add_child(UIIcon.make(icon, 26, UITheme.ink(0.6)))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -2)
	row.add_child(text)
	text.add_child(UITheme.eyebrow(caption, UITheme.ink(0.5), 11))
	var v := UITheme.make_label(value, 20, 1.0, &"black")
	v.add_theme_color_override("font_color", col)
	text.add_child(v)
	return card


func _enter_hint(what: String) -> HBoxContainer:
	var hint := HBoxContainer.new()
	hint.add_theme_constant_override("separation", 8)
	hint.alignment = BoxContainer.ALIGNMENT_END
	hint.add_child(UITheme.keycap("Entrée", 13))
	hint.add_child(UITheme.make_label(what, 15, 0.5))
	return hint


static func _duration(seconds: float) -> String:
	var s: int = roundi(seconds)
	return "%d min %02d" % [s / 60, s % 60] if s >= 60 else "%d s" % s
