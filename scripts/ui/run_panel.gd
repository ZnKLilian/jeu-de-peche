class_name RunPanel
extends Control
## Panneaux de la run, par-dessus le jeu :
## - bilan d'une manche gagnée (bonus des lancers, intérêts, quota prélevé), qui renvoie vers le marchand de l'étal ;
## - récapitulatif de fin de run, gagnée ou perdue (perles gagnées, prises, or pêché, meilleure prise, durée),
##   qui ramène au village.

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
	dim.color = UITheme.ink(0.3)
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
			UITheme.leaf().darkened(0.2)))
	if not interest.is_zero():
		lines.add_child(_line(&"bag", "Bas de laine (intérêts)", "+%s" % interest.format(), UITheme.leaf().darkened(0.2)))
	lines.add_child(_line(&"target", "Quota", "−%s" % (report["quota"] as BigNumber).format(), UITheme.coral().darkened(0.2)))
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
	title.add_theme_color_override("font_color", UITheme.leaf().darkened(0.3) if won else UITheme.coral().darkened(0.25))
	_box.add_child(title)
	if not won and not report.is_empty():
		var missing: BigNumber = (report["quota"] as BigNumber).minus(report["gold_before"])
		var why := UITheme.make_label("Manche %s : il manquait %s pièces pour le quota de %s." % [
			report["label"], missing.format(), (report["quota"] as BigNumber).format()], 19, 0.7, &"bold")
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(why)
	elif won:
		_box.add_child(UITheme.make_label("Toutes les manches sont passées.", 19, 0.7, &"bold"))
	# Perles gagnées : la récompense de la run, à dépenser à l'arbre des talents du village.
	var gain := PanelContainer.new()
	gain.add_theme_stylebox_override("panel", UITheme.card_box(14.0))
	_box.add_child(gain)
	var gain_row := HBoxContainer.new()
	gain_row.add_theme_constant_override("separation", 12)
	gain.add_child(gain_row)
	gain_row.add_child(UIIcon.make(&"pearl", 40))
	var gain_text := VBoxContainer.new()
	gain_text.add_theme_constant_override("separation", -2)
	gain_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gain_row.add_child(gain_text)
	var won_pearls: int = int(summary.get("pearls", 0))
	var gl := UITheme.make_label("+%d perle%s" % [won_pearls, "s" if won_pearls > 1 else ""], 28, 1.0, &"black")
	gl.add_theme_color_override("font_color", UITheme.pearl_ink())
	gain_text.add_child(gl)
	var bosses: int = int(summary.get("bosses", 0))
	var detail := UITheme.make_label("%d manche%s réussie%s dont %d boss  ·  en tout : %d perles, pour l'arbre des talents" % [
		int(summary["rounds_won"]), "s" if int(summary["rounds_won"]) > 1 else "", "s" if int(summary["rounds_won"]) > 1 else "",
		bosses, GameState.pearls], 15, 0.6, &"bold")
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gain_text.add_child(detail)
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
			Rarities.color(best["rarity"]).darkened(0.2)))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_box.add_child(buttons)
	var menu := UITheme.icon_button(&"home", "Menu principal", 240.0, &"Secondary", 22, 20)
	menu.pressed.connect(_on_menu)
	buttons.add_child(menu)
	var back := UITheme.icon_button(&"home", "Retour au village", 300.0, &"Primary", 22, 22)
	back.pressed.connect(_on_village)
	buttons.add_child(back)
	_box.add_child(_enter_hint("retour au village"))
	_open()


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
