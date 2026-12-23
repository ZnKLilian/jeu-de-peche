class_name VillagePanel
extends Sheet
## Panneaux des lieux du village (entre deux runs), un seul feuillet à plusieurs pages :
## - &"talents" : l'arbre des talents, trois branches de huit, payés en perles ;
## - &"cabane" : choix du pêcheur de départ ;
## - &"defis" : le tableau des défis, leur avancement et leurs récompenses ;
## - &"atelier" : le catalogue de ce qui se débloque (objets, pêcheurs) et comment ;
## - &"depart" : le grand ponton, résumé de la prochaine run et « Partir ».
## Les règles sont dans MetaManager et Conditions ; ce panneau ne fait qu'afficher et demander.

signal closed
## « Partir » au grand ponton.
signal depart_requested

## Page → [lieu, titre, largeur].
const PAGES := {
	&"talents": ["Le vieux chêne", "Arbre des talents", 1560.0],
	&"cabane": ["La cabane du pêcheur", "Qui part pêcher ?", 1080.0],
	&"defis": ["À l'entrée du ponton", "Tableau des défis", 1480.0],
	&"atelier": ["L'atelier", "Ce qui se débloque", 1480.0],
	&"depart": ["Le grand ponton", "Partir en run", 860.0],
}

var page: StringName = &""


func _ready() -> void:
	build_sheet(0.0)
	EventBus.pearls_changed.connect(func(_p: int) -> void: _refresh_if_open())
	EventBus.talent_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_if_open())
	EventBus.fisher_changed.connect(func(_id: StringName) -> void: _refresh_if_open())


func open(which: StringName) -> void:
	page = which
	_rebuild()
	appear()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	page = &""
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close_panel()
	elif event.is_action_pressed(&"end_round") and page == &"depart":
		get_viewport().set_input_as_handled()
		_depart()


func _refresh_if_open() -> void:
	if visible:
		rebuild_keeping_focus.call_deferred(_rebuild)


func _depart() -> void:
	if RunState.active:
		return
	AudioManager.play(&"clic", -4.0, 0.05, 1.1)
	visible = false
	page = &""
	depart_requested.emit()


# --- Construction ----------------------------------------------------------------------

func _rebuild() -> void:
	if not PAGES.has(page):
		return
	clear_body()
	_main = null
	var about: Array = PAGES[page]
	_panel.custom_minimum_size = Vector2(about[2], 0.0)
	_panel.reset_size()
	heading(about[0], about[1], pearl_counter(GameState.pearls, 34))
	match page:
		&"talents":
			_build_talents()
		&"cabane":
			_build_fishers()
		&"defis":
			_build_challenges()
		&"atelier":
			_build_workshop()
		&"depart":
			_build_depart()
	_build_foot()


## Compteur de perles (icône et montant), aussi utilisé par le récapitulatif de fin de run.
static func pearl_counter(amount: int, px: int = 24, prefix: String = "") -> HBoxContainer:
	var row := UITheme.mark(&"pearl", "%s%d" % [prefix, amount], UITheme.pearl(), px, &"black")
	row.alignment = BoxContainer.ALIGNMENT_END
	return row


func _build_foot() -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	_body.add_child(foot)
	var leaving: bool = page == &"depart"
	foot.add_child(key_hints([["Échap", "fermer"], ["Entrée", "partir"]] if leaving else [["Échap", "fermer"]]))
	var close := UITheme.make_button("Fermer", 180.0)
	close.pressed.connect(close_panel)
	foot.add_child(close)
	if leaving:
		var go := UITheme.make_button("Partir", 240.0, &"Primary")
		go.pressed.connect(_depart)
		go.disabled = RunState.active
		foot.add_child(go)
		_main = go


# --- Arbre des talents -------------------------------------------------------------------

func _build_talents() -> void:
	_body.add_child(note("Bonus permanents, payés en perles. Dans chaque branche, un talent s'ouvre dès que le précédent a un niveau."
		+ "  Perles déjà placées : %d." % MetaManager.pearls_spent()))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	_body.add_child(columns)
	for b: StringName in TalentData.BRANCHES:
		var col: VBoxContainer = column(columns, 1.0, 0)
		col.add_child(UITheme.colored(TalentData.BRANCH_NAMES[b], 32, UITheme.wax(), &"title"))
		col.add_child(UITheme.make_label(TalentData.BRANCH_TEXTS[b], 18, 0.66))
		col.add_child(UITheme.spacer(8.0))
		col.add_child(UITheme.divider())
		for t: TalentData in MetaManager.branch(b):
			_talent_line(col, t)


func _talent_line(col: VBoxContainer, t: TalentData) -> void:
	var lvl: int = MetaManager.talent_level(t.id)
	var opened: bool = MetaManager.talent_open(t)
	var maxed: bool = t.is_maxed(lvl)
	var row: HBoxContainer = entry(col, 6.0)
	row.custom_minimum_size.y = 50.0
	row.add_child(UIIcon.make(t.icon if opened else &"lock", 26, UITheme.wax() if lvl > 0 else UITheme.ink(0.75 if opened else 0.4)))
	var text: VBoxContainer = column(row, 1.0, -5)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	text.add_child(name_row)
	name_row.add_child(UITheme.make_label(t.display_name, 21, 1.0 if opened else 0.6, &"bold"))
	if opened:
		name_row.add_child(UITheme.make_label("%d / %d" % [lvl, t.max_level()], 18, 0.7))
	var eff: String
	if lvl == 0:
		eff = t.describe(1)
	elif maxed:
		eff = t.describe(lvl)
	else:
		eff = "%s  →  %s" % [t.describe(lvl), t.amount_text(lvl + 1)]
	text.add_child(note(eff, 18, 0.75 if opened else 0.55))
	if maxed:
		row.add_child(UITheme.colored("complet", 19, UITheme.lichen()))
	elif opened:
		var cost: int = t.cost(lvl)
		var b := small_button("%d perle%s" % [cost, "s" if cost > 1 else ""], MetaManager.can_buy_talent(t.id), 112.0, &"Gold")
		var id: StringName = t.id
		b.pressed.connect(func() -> void: act(MetaManager.buy_talent(id), "achat"))
		row.add_child(b)


# --- Cabane : pêcheur de départ -----------------------------------------------------------

func _build_fishers() -> void:
	_body.add_child(note("Le pêcheur choisi part à la prochaine run. D'autres se débloquent au fil des parties."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	_body.add_child(row)
	var chosen: FisherData = MetaManager.selected_fisher()
	for f: FisherData in MetaManager.fishers:
		var unlocked: bool = MetaManager.is_unlocked(f.id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.frame_box(UITheme.wax() if f == chosen else UITheme.line(), 24.0))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0.0, 290.0)
		row.add_child(card)
		var box: VBoxContainer = column(card, 1.0, 8)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 16)
		box.add_child(top)
		top.add_child(UIIcon.make(f.icon if unlocked else &"lock", 44, UITheme.muted(f.color) if unlocked else UITheme.ink(0.45)))
		var names: VBoxContainer = column(top, 1.0, -6)
		names.add_child(UITheme.title(f.display_name, 34))
		names.add_child(UITheme.eyebrow(f.title))
		var desc: Label = note(f.description, 21, 0.85)
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(desc)
		var it: ItemData = EconomyManager.item(f.start_item) if f.start_item != &"" else null
		if it != null:
			box.add_child(UITheme.mark(it.icon, "Part avec : %s" % it.display_name, UITheme.ink(0.85)))
		if not unlocked:
			box.add_child(_condition_line(f.unlock))
		elif f == chosen:
			box.add_child(UITheme.mark(&"check", "Il part à la prochaine run", UITheme.wax(), 20, &"bold"))
		else:
			var id: StringName = f.id
			var b := small_button("Choisir", not RunState.active, 0.0, &"Gold")
			b.pressed.connect(func() -> void: act(MetaManager.select_fisher(id), "clic"))
			box.add_child(b)


# --- Tableau des défis -----------------------------------------------------------------

func _build_challenges() -> void:
	var done: int = 0
	for c: ChallengeData in MetaManager.challenges:
		if GameState.challenges.has(c.id):
			done += 1
	_body.add_child(note("Réussis une fois pour toutes, pendant n'importe quelle run. Défis réussis : %d / %d." % [
		done, MetaManager.challenges.size()]))
	var grid: GridContainer = _grid()
	for c: ChallengeData in MetaManager.challenges:
		var ok: bool = GameState.challenges.has(c.id)
		var row: HBoxContainer = _grid_line(grid, &"check" if ok else c.icon, UITheme.lichen() if ok else UITheme.ink(0.7))
		var text: VBoxContainer = column(row, 1.0, -4)
		text.add_child(UITheme.make_label(c.display_name, 21, 0.7 if ok else 1.0, &"bold"))
		text.add_child(note(c.description, 18, 0.75))
		var extra: Array[String] = []
		if not ok:
			var p: String = Conditions.progress_text(c.condition)
			if p != "":
				extra.append(p)
		var rewards: Array[String] = MetaManager.rewards_of(c)
		if not rewards.is_empty():
			extra.append("débloque : " + ", ".join(rewards))
		if not extra.is_empty():
			var l: Label = note("  ·  ".join(extra), 18)
			l.add_theme_color_override("font_color", Color(UITheme.wax(), 0.9))
			text.add_child(l)
		var reward := pearl_counter(c.pearls, 21, "+")
		reward.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		reward.modulate.a = 0.5 if ok else 1.0
		row.add_child(reward)


# --- Atelier : catalogue des déblocages ------------------------------------------------------

func _build_workshop() -> void:
	_body.add_child(note(("Les objets du marchand et les pêcheurs se débloquent en gagnant des runs, en réussissant des défis "
		+ "et en pêchant certaines espèces. Objets disponibles : %d / %d.") % [
		MetaManager.unlocked_items().size(), EconomyManager.items.size()]))
	var grid: GridContainer = _grid()
	# D'abord ce qui reste à débloquer, puis ce qui l'est déjà ; les objets de départ ferment la liste.
	var entries: Array[Dictionary] = []
	for it: ItemData in EconomyManager.items:
		entries.append({"name": it.display_name, "desc": it.description, "icon": it.icon, "cond": it.unlock, "id": it.id})
	for f: FisherData in MetaManager.fishers:
		entries.append({"name": "%s, pêcheur" % f.display_name, "desc": f.description, "icon": f.icon, "cond": f.unlock, "id": f.id})
	var rank := func(e: Dictionary) -> int:
		if String(e["cond"]).strip_edges() == "":
			return 2
		return 1 if MetaManager.is_unlocked(e["id"]) else 0
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank.call(a) < rank.call(b))
	for e: Dictionary in entries:
		var unlocked: bool = MetaManager.is_unlocked(e["id"])
		var row: HBoxContainer = _grid_line(grid, e["icon"] if unlocked else &"lock", UITheme.wax() if unlocked else UITheme.ink(0.5))
		var text: VBoxContainer = column(row, 1.0, -4)
		text.add_child(UITheme.make_label(e["name"], 21, 1.0, &"bold"))
		text.add_child(note(e["desc"], 18, 0.75))
		if unlocked:
			var start: bool = String(e["cond"]).strip_edges() == ""
			text.add_child(note("Dès le début" if start else "Débloqué  ·  %s" % Conditions.describe(e["cond"]), 18, 0.6))
		else:
			text.add_child(_condition_line(e["cond"]))


# --- Grand ponton : départ ----------------------------------------------------------------

func _build_depart() -> void:
	var f: FisherData = MetaManager.selected_fisher()
	if f != null:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		_body.add_child(row)
		row.add_child(UIIcon.make(f.icon, 56, UITheme.muted(f.color)))
		var text: VBoxContainer = column(row, 1.0, -4)
		text.add_child(UITheme.title("%s, %s" % [f.display_name, f.title.to_lower()], 34))
		text.add_child(note(f.description, 20, 0.82))
		text.add_child(note("On change de pêcheur à la cabane.", 18, 0.62))
	_body.add_child(UITheme.divider())
	var lines: VBoxContainer = column(_body, 1.0, 8)
	lines.add_child(_info(&"target", "%d manches, la dernière contre un boss : atteins le quota de chacune." % RunState.ROUNDS))
	var gold: float = RunState.start_gold()
	if gold > 0.0:
		lines.add_child(_info(&"coin", "%s pièces en poche au départ." % BigNumber.of(gold).format()))
	var talents: int = 0
	for t: TalentData in MetaManager.talents:
		talents += MetaManager.talent_level(t.id)
	if talents > 0:
		lines.add_child(_info(&"tree", "Tes talents t'accompagnent (%d niveau%s pris)." % [talents, "x" if talents > 1 else ""]))
	lines.add_child(_info(&"bag", "%d / %d objets peuvent sortir chez le marchand." % [MetaManager.unlocked_items().size(),
		EconomyManager.items.size()]))
	lines.add_child(_info(&"pearl", "Perles à la fin : %d par manche gagnée, %d de plus par boss, %d pour la victoire." % [
		MetaManager.PEARLS_PER_ROUND, MetaManager.PEARLS_PER_BOSS, MetaManager.PEARLS_VICTORY]))
	if RunState.active:
		lines.add_child(_info(&"lock", "Une run est déjà en cours."))
	_body.add_child(UITheme.spacer(4.0))


# --- Petits outils -----------------------------------------------------------------------

func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 0)
	_body.add_child(grid)
	return grid


## Case du tableau, choisissable au clavier pour parcourir la page.
func _grid_line(grid: GridContainer, icon: StringName, color: Color) -> HBoxContainer:
	var row: HBoxContainer = entry(grid, 8.0)
	(row.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.x = 400.0
	var mark: UIIcon = UIIcon.make(icon, 28, color)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(mark)
	return row


func _info(icon: StringName, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(UIIcon.make(icon, 24, UITheme.pearl() if icon == &"pearl" else UITheme.ink(0.7)))
	row.add_child(note(text, 21, 0.88))
	return row


## « Gagne 2 runs  ·  1 / 2 », à la cire : ce qu'il reste à faire.
func _condition_line(cond: String) -> Label:
	var text: String = Conditions.describe(cond)
	var p: String = Conditions.progress_text(cond)
	if p != "":
		text += "  ·  " + p
	var l: Label = note(text, 18)
	l.add_theme_color_override("font_color", UITheme.wax())
	return l
