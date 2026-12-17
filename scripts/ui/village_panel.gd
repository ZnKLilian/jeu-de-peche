class_name VillagePanel
extends Control
## Panneaux des lieux du village (entre deux runs), un seul panneau à plusieurs pages :
## - &"talents" : l'arbre des talents, trois branches de huit, payés en perles ;
## - &"cabane" : choix du pêcheur de départ ;
## - &"defis" : le tableau des défis, leur avancement et leurs récompenses ;
## - &"atelier" : le catalogue de ce qui se débloque (objets, pêcheurs) et comment ;
## - &"depart" : le grand ponton, résumé de la prochaine run et « Partir ».
## Les règles sont dans MetaManager et Conditions ; ce panneau ne fait qu'afficher et demander.

signal closed
## « Partir » au grand ponton.
signal depart_requested

const TITLES := {
	&"talents": ["Village  ·  vieux chêne", "Arbre des talents"],
	&"cabane": ["Village  ·  cabane du pêcheur", "Qui part pêcher ?"],
	&"defis": ["Village  ·  entrée du ponton", "Tableau des défis"],
	&"atelier": ["Village  ·  atelier", "Ce qui se débloque"],
	&"depart": ["Village  ·  grand ponton", "Partir en run"],
}

var page: StringName = &""
var _panel: PanelContainer
var _body: VBoxContainer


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
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(26.0, 26))
	center.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 14)
	_panel.add_child(_body)
	EventBus.pearls_changed.connect(func(_p: int) -> void: _refresh_if_open())
	EventBus.talent_bought.connect(func(_id: StringName, _l: int) -> void: _refresh_if_open())
	EventBus.fisher_changed.connect(func(_id: StringName) -> void: _refresh_if_open())


func open(which: StringName) -> void:
	page = which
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
		_rebuild.call_deferred()


func _depart() -> void:
	if RunState.active:
		return
	AudioManager.play(&"clic", -4.0, 0.05, 1.1)
	visible = false
	page = &""
	depart_requested.emit()


# --- Construction ----------------------------------------------------------------------

func _rebuild() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var titles: Array = TITLES.get(page, ["Village", "Village"])
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_body.add_child(head)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(col)
	col.add_child(UITheme.eyebrow(titles[0]))
	col.add_child(UITheme.title(titles[1], 40))
	head.add_child(pearl_counter(GameState.pearls, 30))
	match page:
		&"talents":
			_panel.custom_minimum_size = Vector2(1360.0, 0.0)
			_build_talents()
		&"cabane":
			_panel.custom_minimum_size = Vector2(1000.0, 0.0)
			_build_fishers()
		&"defis":
			_panel.custom_minimum_size = Vector2(1240.0, 0.0)
			_build_challenges()
		&"atelier":
			_panel.custom_minimum_size = Vector2(1240.0, 0.0)
			_build_workshop()
		&"depart":
			_panel.custom_minimum_size = Vector2(760.0, 0.0)
			_build_depart()
	_build_foot()


## Compteur de perles (icône nacrée et montant), aussi utilisé par le HUD et le récapitulatif.
static func pearl_counter(amount: int, px: int = 24, prefix: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(UIIcon.make(&"pearl", px, UITheme.pearl()))
	var l := UITheme.make_label("%s%d" % [prefix, amount], px, 1.0, &"black")
	l.add_theme_color_override("font_color", UITheme.pearl_ink())
	row.add_child(l)
	return row


func _build_foot() -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	_body.add_child(foot)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(keys)
	keys.add_child(UITheme.keycap("Échap", 12))
	keys.add_child(UITheme.make_label("fermer", 15, 0.5))
	if page == &"depart":
		keys.add_child(UITheme.keycap("Entrée", 12))
		keys.add_child(UITheme.make_label("partir", 15, 0.5))
	var close := UITheme.icon_button(&"close", "Fermer", 200.0, &"Secondary", 20, 20)
	close.pressed.connect(close_panel)
	foot.add_child(close)
	if page == &"depart":
		var go := UITheme.icon_button(&"flag", "Partir", 260.0, &"Primary", 22, 22)
		go.pressed.connect(_depart)
		go.disabled = RunState.active
		foot.add_child(go)


# --- Arbre des talents -------------------------------------------------------------------

func _build_talents() -> void:
	var sub := UITheme.make_label("Bonus permanents, payés en perles. Dans chaque branche, un talent s'ouvre dès que le précédent a un niveau.",
		16, 0.6, &"bold")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(sub)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	_body.add_child(columns)
	var tints: Array[Color] = [UITheme.teal(), UITheme.gold_ink(), UITheme.coral()]
	for bi in TalentData.BRANCHES.size():
		var b: StringName = TalentData.BRANCHES[bi]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(col)
		var title := UITheme.make_label(TalentData.BRANCH_NAMES[b], 24, 1.0, &"black")
		title.add_theme_color_override("font_color", UITheme.deep(tints[bi], 0.15))
		col.add_child(title)
		col.add_child(UITheme.make_label(TalentData.BRANCH_TEXTS[b], 15, 0.55, &"bold"))
		for t: TalentData in MetaManager.branch(b):
			col.add_child(_talent_card(t, tints[bi]))
	var spent := UITheme.make_label("Perles placées dans l'arbre : %d" % MetaManager.pearls_spent(), 15, 0.5, &"bold")
	_body.add_child(spent)


func _talent_card(t: TalentData, tint: Color) -> PanelContainer:
	var lvl: int = MetaManager.talent_level(t.id)
	var open: bool = MetaManager.talent_open(t)
	var card := _card(null, 10.0)
	if not open:
		card.modulate.a = 0.6
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	row.add_child(UIIcon.make(t.icon if open else &"lock", 28, tint if lvl > 0 else UITheme.ink(0.45)))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	text.add_child(name_row)
	name_row.add_child(UITheme.make_label(t.display_name, 17, 1.0, &"black"))
	name_row.add_child(UITheme.make_label("%d / %d" % [lvl, t.max_level()], 14, 0.5, &"bold"))
	var eff: String
	if lvl == 0:
		eff = t.describe(1)
	elif t.is_maxed(lvl):
		eff = t.describe(lvl)
	else:
		eff = "%s  →  %s" % [t.describe(lvl), t.amount_text(lvl + 1)]
	var l := UITheme.make_label(eff, 14, 0.65)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(l)
	var label: String
	if t.is_maxed(lvl):
		label = "Max"
	elif not open:
		label = "Fermé"
	else:
		label = "%d perle%s" % [t.cost(lvl), "s" if t.cost(lvl) > 1 else ""]
	var b := _buy_button(label, MetaManager.can_buy_talent(t.id), 112.0, &"Light" if t.is_maxed(lvl) else &"Gold")
	if not open:
		b.tooltip_text = "Prends d'abord un niveau du talent précédent de la branche"
	var id: StringName = t.id
	b.pressed.connect(func() -> void: _act(MetaManager.buy_talent(id), "achat"))
	row.add_child(b)
	return card


# --- Cabane : pêcheur de départ -----------------------------------------------------------

func _build_fishers() -> void:
	var sub := UITheme.make_label("Le pêcheur choisi part à la prochaine run. D'autres se débloquent au fil des parties.", 16, 0.6, &"bold")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_body.add_child(row)
	var chosen: FisherData = MetaManager.selected_fisher()
	for f: FisherData in MetaManager.fishers:
		var unlocked: bool = MetaManager.is_unlocked(f.id)
		var card := _card(row, 16.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0.0, 250.0)
		if not unlocked:
			card.modulate.a = 0.75
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		card.add_child(box)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		box.add_child(top)
		top.add_child(UIIcon.make(f.icon if unlocked else &"lock", 40, f.color if unlocked else UITheme.ink(0.4)))
		var names := VBoxContainer.new()
		names.add_theme_constant_override("separation", -2)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(names)
		names.add_child(UITheme.make_label(f.display_name, 22, 1.0, &"black"))
		names.add_child(UITheme.eyebrow(f.title, UITheme.deep(f.color, 0.2), 12))
		var desc := UITheme.make_label(f.description, 16, 0.7, &"bold")
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(desc)
		if f.start_item != &"":
			var it: ItemData = EconomyManager.item(f.start_item)
			if it != null:
				box.add_child(UITheme.icon_pill(it.icon, "Part avec : %s" % it.display_name, UITheme.paper3(), UITheme.ink(), 13))
		if not unlocked:
			box.add_child(_condition_line(f.unlock))
			continue
		if f == chosen:
			var pick := UITheme.icon_pill(&"check", "Choisi pour la prochaine run", UITheme.leaf(), Color.WHITE, 14)
			box.add_child(pick)
		else:
			var id: StringName = f.id
			var b := _buy_button("Choisir", not RunState.active, 0.0, &"Primary")
			b.pressed.connect(func() -> void: _act(MetaManager.select_fisher(id), "clic"))
			box.add_child(b)


# --- Tableau des défis -----------------------------------------------------------------

func _build_challenges() -> void:
	var done: int = 0
	for c: ChallengeData in MetaManager.challenges:
		if GameState.challenges.has(c.id):
			done += 1
	var sub := UITheme.make_label("Réussis une fois pour toutes, pendant n'importe quelle run. Défis réussis : %d / %d." % [
		done, MetaManager.challenges.size()], 16, 0.6, &"bold")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_body.add_child(grid)
	for c: ChallengeData in MetaManager.challenges:
		var ok: bool = GameState.challenges.has(c.id)
		var card := _card(grid, 10.0)
		card.custom_minimum_size = Vector2(390.0, 0.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		row.add_child(UIIcon.make(&"check" if ok else c.icon, 28, UITheme.leaf() if ok else UITheme.ink(0.65)))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UITheme.make_label(c.display_name, 17, 1.0, &"black"))
		var desc := UITheme.make_label(c.description, 14, 0.65)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(desc)
		var extra: Array[String] = []
		if not ok:
			var p: String = Conditions.progress_text(c.condition)
			if p != "":
				extra.append(p)
		var rewards: Array[String] = MetaManager.rewards_of(c)
		if not rewards.is_empty():
			extra.append("débloque : " + ", ".join(rewards))
		if not extra.is_empty():
			text.add_child(UITheme.make_label("  ·  ".join(extra), 13, 0.5, &"bold"))
		var reward := pearl_counter(c.pearls, 18, "+")
		if ok:
			reward.modulate.a = 0.45
		row.add_child(reward)


# --- Atelier : catalogue des déblocages ------------------------------------------------------

func _build_workshop() -> void:
	var items_open: int = MetaManager.unlocked_items().size()
	var sub := UITheme.make_label(("Les objets du marchand et les pêcheurs se débloquent en gagnant des runs, en réussissant des défis "
		+ "et en pêchant certaines espèces. Objets disponibles : %d / %d.") % [
		items_open, EconomyManager.items.size()], 16, 0.6, &"bold")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_body.add_child(grid)
	# D'abord ce qui reste à débloquer, puis ce qui l'est déjà ; les objets de départ ferment la liste.
	var entries: Array[Dictionary] = []
	for it: ItemData in EconomyManager.items:
		entries.append({"name": it.display_name, "desc": it.description, "icon": it.icon, "cond": it.unlock, "id": it.id, "kind": "Objet"})
	for f: FisherData in MetaManager.fishers:
		entries.append({"name": f.display_name, "desc": f.description, "icon": f.icon, "cond": f.unlock, "id": f.id, "kind": "Pêcheur"})
	var rank := func(e: Dictionary) -> int:
		if String(e["cond"]).strip_edges() == "":
			return 2
		return 1 if MetaManager.is_unlocked(e["id"]) else 0
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank.call(a) < rank.call(b))
	for e: Dictionary in entries:
		var unlocked: bool = MetaManager.is_unlocked(e["id"])
		var card := _card(grid, 10.0)
		card.custom_minimum_size = Vector2(390.0, 0.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		row.add_child(UIIcon.make(e["icon"] if unlocked else &"lock", 28, UITheme.deep(UITheme.teal(), 0.2) if unlocked else UITheme.ink(0.45)))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 6)
		text.add_child(name_row)
		name_row.add_child(UITheme.make_label(e["name"], 17, 1.0, &"black"))
		name_row.add_child(UITheme.eyebrow(e["kind"], UITheme.ink(0.4), 11))
		var desc := UITheme.make_label(e["desc"], 14, 0.65)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(desc)
		if unlocked:
			var how: String = "Disponible dès le début" if String(e["cond"]).strip_edges() == "" else "Débloqué  ·  %s" % Conditions.describe(e["cond"])
			text.add_child(UITheme.make_label(how, 13, 0.5, &"bold"))
		else:
			text.add_child(_condition_line(e["cond"]))


# --- Grand ponton : départ ----------------------------------------------------------------

func _build_depart() -> void:
	var f: FisherData = MetaManager.selected_fisher()
	var card := _card(_body, 16.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	if f != null:
		row.add_child(UIIcon.make(f.icon, 44, f.color))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		text.add_child(UITheme.eyebrow("Pêcheur de départ  ·  à changer à la cabane", UITheme.ink(0.45), 11))
		text.add_child(UITheme.make_label("%s  ·  %s" % [f.display_name, f.title], 22, 1.0, &"black"))
		var d := UITheme.make_label(f.description, 15, 0.65)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(d)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	_body.add_child(lines)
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


# --- Petits outils -----------------------------------------------------------------------

func _info(icon: StringName, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(UIIcon.make(icon, 22, UITheme.pearl_ink() if icon == &"pearl" else UITheme.ink(0.6)))
	var l := UITheme.make_label(text, 17, 0.8, &"bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


## « Gagne 2 runs  ·  1 / 2 », avec un cadenas.
func _condition_line(cond: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(UIIcon.make(&"lock", 16, UITheme.deep(UITheme.coral(), 0.15)))
	var text: String = Conditions.describe(cond)
	var p: String = Conditions.progress_text(cond)
	if p != "":
		text += "  ·  " + p
	var l := UITheme.make_label(text, 14, 0.75, &"bold")
	l.add_theme_color_override("font_color", UITheme.deep(UITheme.coral(), 0.3))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return row


func _act(ok: bool, sound: String) -> void:
	if ok and sound != "":
		AudioManager.play(StringName(sound), -3.0)
	elif not ok:
		AudioManager.play(&"clic", -8.0, 0.05, 0.7)


func _card(parent: Control, margin: float = 14.0) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(margin))
	if parent != null:
		parent.add_child(card)
	return card


func _buy_button(text: String, enabled: bool, min_width: float, variant: StringName) -> Button:
	var b := UITheme.make_button(text, min_width, variant)
	b.custom_minimum_size.y = 42.0
	b.add_theme_font_size_override("font_size", 16)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not enabled
	return b
