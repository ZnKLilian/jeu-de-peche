class_name RunPanel
extends Sheet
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

## Action du bouton principal (Entrée) : &"next" ou &"village".
var _primary: StringName = &""


func _ready() -> void:
	build_sheet(700.0)


## Bilan d'une manche gagnée qui n'est pas la dernière.
func show_round(report: Dictionary) -> void:
	clear_body()
	_primary = &"next"
	heading("Manche %s%s" % [report["label"], ", le boss" if report["boss"] else ""], "Quota atteint")
	var lines: VBoxContainer = column(_body, 1.0, 6)
	var bonus: BigNumber = report["bonus"]
	var gold_before: BigNumber = report["gold_before"]
	var interest: BigNumber = report.get("interest", BigNumber.new())
	# Or en poche avant bonus et intérêts : ce qui a été pêché, plus le reste de la manche d'avant, moins les achats.
	lines.add_child(_line("En poche", gold_before.minus(bonus).minus(interest).format(), UITheme.ink()))
	if int(report["casts_left"]) > 0:
		lines.add_child(_line("Lancers non utilisés (%d)" % int(report["casts_left"]), "+%s" % bonus.format(), UITheme.lichen()))
	if not interest.is_zero():
		lines.add_child(_line("Bas de laine (intérêts)", "+%s" % interest.format(), UITheme.lichen()))
	lines.add_child(_line("Quota versé", "−%s" % (report["quota"] as BigNumber).format(), UITheme.ember()))
	lines.add_child(UITheme.divider())
	lines.add_child(_line("Il te reste", (report["gold_after"] as BigNumber).format(), UITheme.wax(), 34))
	_body.add_child(UITheme.spacer(6.0))
	var next: int = RunState.current_round
	var after: VBoxContainer = column(_body, 1.0, 2)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	after.add_child(head)
	head.add_child(UITheme.title("Ensuite, la manche %s" % RunState.round_label(next), 30))
	if RunState.is_boss_round(next):
		head.add_child(UITheme.stamp("Boss"))
	after.add_child(UITheme.make_label("Quota %s, %d lancers." % [RunState.quota.format(), RunState.next_casts()], 21, 0.9))
	after.add_child(note("Le marchand t'attend à l'étal du comptoir ; la manche suivante se lance depuis son étal.", 20, 0.72))
	_foot([], "Aller au marchand", _on_next, "continuer")
	appear()


## Récapitulatif de fin de run. `report` : bilan de la dernière manche (vide après un abandon).
func show_end(summary: Dictionary, report: Dictionary) -> void:
	clear_body()
	_primary = &"village"
	var won: bool = summary["result"] == &"victoire"
	var title: Label = heading("Run n° %d, graine %d" % [int(GameState.stat("runs")), int(summary["seed"])],
		"Run gagnée" if won else "Run perdue", null, null, 58)
	title.add_theme_color_override("font_color", UITheme.lichen() if won else UITheme.ember())
	if not won and not report.is_empty():
		var missing: BigNumber = (report["quota"] as BigNumber).minus(report["gold_before"])
		_body.add_child(note("Manche %s : il manquait %s pièces pour le quota de %s." % [
			report["label"], missing.format(), (report["quota"] as BigNumber).format()], 22, 0.9))
	elif won:
		_body.add_child(note("Toutes les manches sont passées.", 22, 0.9))
	var lines: VBoxContainer = column(_body, 1.0, 4)
	lines.add_child(_line("Manches gagnées", "%d / %d" % [int(summary["rounds_won"]), int(summary["rounds"])]))
	lines.add_child(_line("Prises", str(int(summary["catches"]))))
	lines.add_child(_line("Après un lancer parfait", str(int(summary["perfects"]))))
	lines.add_child(_line("Or pêché", (summary["earned"] as BigNumber).format(), UITheme.wax()))
	var best: Dictionary = summary["best"]
	if best.is_empty():
		lines.add_child(_line("Meilleure prise", "aucune"))
	else:
		lines.add_child(_line("Meilleure prise", "%s  ·  %s" % [best["name"], (best["value"] as BigNumber).format()],
			UITheme.rarity(best["rarity"])))
	lines.add_child(_line("Durée", _duration(float(summary["time"]))))
	_build_pearls(summary)
	_foot([["Menu principal", _on_menu]], "Retour au village", _on_village, "retour au village")
	appear()


## Pied de page : boutons secondaires ([texte, action]), puis le bouton principal (Entrée).
func _foot(others: Array, text: String, action: Callable, hint: String) -> void:
	_body.add_child(UITheme.spacer(2.0))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	_body.add_child(foot)
	foot.add_child(key_hints([["Entrée", hint]]))
	for other: Array in others:
		var b := UITheme.make_button(other[0], 190.0)
		b.pressed.connect(other[1])
		foot.add_child(b)
	_main = UITheme.make_button(text, 250.0, &"Primary")
	(_main as Button).pressed.connect(action)
	foot.add_child(_main)


## Perles de la run (fin de run, puis défis et Aquapédia en chemin), défis réussis et déblocages.
func _build_pearls(summary: Dictionary) -> void:
	_body.add_child(UITheme.divider())
	var col: VBoxContainer = column(_body, 1.0, 2)
	var total: int = int(summary.get("pearls_total", 0))
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := UITheme.title("Perles rapportées", 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(VillagePanel.pearl_counter(total, 32, "+"))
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
	col.add_child(note(detail, 20, 0.78))
	var done: Array = summary.get("challenges", [])
	if not done.is_empty():
		col.add_child(_tag_line("Défis réussis : " + ", ".join(done), UITheme.lichen()))
	var unlocks: Array = summary.get("unlocks", [])
	if not unlocks.is_empty():
		col.add_child(_tag_line("Débloqué : " + ", ".join(unlocks), UITheme.wax()))
	col.add_child(note("Au village : %d perle%s. L'arbre des talents t'attend." % [GameState.pearls, "s" if GameState.pearls > 1 else ""], 20, 0.72))


func _tag_line(text: String, col: Color) -> Label:
	var l: Label = note(text, 20)
	l.add_theme_color_override("font_color", col)
	return l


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


## Ligne de compte : ce que c'est à gauche, le montant à droite.
func _line(caption: String, value: String, col: Color = UITheme.ink(), font_px: int = 23) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UITheme.make_label(caption, 22, 0.82)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UITheme.colored(value, font_px, col, &"bold"))
	return row


static func _duration(seconds: float) -> String:
	var s: int = roundi(seconds)
	return "%d min %02d" % [s / 60, s % 60] if s >= 60 else "%d s" % s
