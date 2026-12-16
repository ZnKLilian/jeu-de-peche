class_name ModMenuPanel
extends Control
## Mod menu (option « Mod menu » cochée, touche F8 en jeu) : se donner de l'or, du matériel, des perles
## et des talents, avancer dans la run, imposer les prises, débloquer l'Aquapédia, changer l'heure et la vitesse du jeu.
## Ce qui touche aux autoloads se fait ici ; ce qui touche à la scène passe par `request` (main.gd).

signal closed
## Actions que seul main.gd sait faire : &"win_round", &"lose_round", &"catch", &"hour" (valeur : heure, -1 = cycle),
## &"gear" (matériel changé), &"new_run", &"goto" (valeur : numéro de manche).
signal request(action: StringName, value: Variant)

const GOLD_STEPS: Array[float] = [100.0, 10000.0, 1000000.0]
## Niveau de « Tout au max » pour les améliorations sans plafond.
const UNCAPPED_MAX: int = 100

## Vrai quand le pêcheur est installé et que la ligne est rentrée (la prise immédiate est possible).
var can_catch: bool = false

var _panel: PanelContainer
var _status: Label
var _catch_button: Button
## Objet choisi dans le sélecteur « Objet » (index dans EconomyManager.items).
var _item_index: int = 0
## Fonctions appelées à chaque rafraîchissement (valeurs affichées).
var _refreshers: Array[Callable] = []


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
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(26.0, 26))
	_panel.custom_minimum_size = Vector2(1260.0, 0.0)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_panel.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Triche  ·  F8 ou Échap pour fermer", UITheme.coral().darkened(0.2)))
	titles.add_child(UITheme.title("Mod menu", 38))
	var close := UITheme.icon_button(&"close", "", 52.0, &"Secondary", 20)
	close.custom_minimum_size = Vector2(52.0, 52.0)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(close_panel)
	head.add_child(close)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	box.add_child(columns)
	_build_gold(_column(columns))
	_build_run(_column(columns))
	var third := _column(columns)
	_build_world(third)
	_build_meta(third)

	_status = UITheme.make_label("", 16, 0.6, &"bold")
	box.add_child(_status)


# --- Colonnes -------------------------------------------------------------------------

func _build_gold(col: VBoxContainer) -> void:
	var gold := _section(col, "Or")
	_value_line(gold, func() -> String: return "En poche : %s" % GameState.gold.format())
	var row := _row(gold)
	for v: float in GOLD_STEPS:
		_small(row, "+" + BigNumber.of(v).format(), func() -> void:
			EconomyManager.debug_add_gold(v)
			_kept("+%s pièces" % BigNumber.of(v).format()))
	_small(row, "×10", func() -> void:
		GameState.gold = GameState.gold.times(10.0)
		EventBus.gold_changed.emit(GameState.gold)
		_kept("Or multiplié par 10"))
	row = _row(gold)
	_small(row, "Juste le quota", func() -> void:
		if RunState.active and GameState.gold.compare(RunState.quota) < 0:
			GameState.gold = RunState.quota.copy()
			EventBus.gold_changed.emit(GameState.gold)
		_kept("Or au niveau du quota"))
	_small(row, "Vider", func() -> void:
		GameState.gold = BigNumber.new()
		EventBus.gold_changed.emit(GameState.gold)
		_kept("Plus une pièce"))

	var gear := _section(col, "Améliorations")
	for u: UpgradeData in EconomyManager.upgrades:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		gear.add_child(line)
		var name_l := UITheme.make_label(u.display_name, 17, 1.0, &"bold")
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_l)
		var id: StringName = u.id
		_small(line, "−", func() -> void: _set_level(id, EconomyManager.level(id) - 1), 40.0)
		var lvl := UITheme.make_label("", 17, 0.8, &"black")
		lvl.custom_minimum_size = Vector2(44.0, 0.0)
		lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(lvl)
		_refreshers.append(func() -> void: lvl.text = str(EconomyManager.level(id)))
		_small(line, "+", func() -> void: _set_level(id, EconomyManager.level(id) + 1), 40.0)
		_small(line, "+10", func() -> void: _set_level(id, EconomyManager.level(id) + 10), 52.0)
	var all := _row(gear)
	_small(all, "Tout à 0", func() -> void:
		for u: UpgradeData in EconomyManager.upgrades:
			_set_level(u.id, 0, false)
		_gear_changed("Améliorations remises à zéro"))
	_small(all, "Tout au max", func() -> void:
		for u: UpgradeData in EconomyManager.upgrades:
			_set_level(u.id, u.max_level if u.max_level > 0 else UNCAPPED_MAX, false)
		_gear_changed("Toutes les améliorations au max"))


func _build_run(col: VBoxContainer) -> void:
	var run := _section(col, "Run")
	_value_line(run, func() -> String:
		if not RunState.active:
			return "Pas de run en cours"
		if not RunState.round_open:
			return "Manche %s : bilan en attente" % RunState.round_label(RunState.current_round)
		return "Manche %s  ·  %d lancers  ·  quota %s" % [RunState.round_label(RunState.current_round),
			RunState.casts_left, RunState.quota.format()])
	var casts := _row(run)
	_small(casts, "+1 lancer", func() -> void:
		RunState.debug_add_casts(1)
		_done("+1 lancer"))
	_small(casts, "+5 lancers", func() -> void:
		RunState.debug_add_casts(5)
		_done("+5 lancers"))
	_toggle(run, "Lancers infinis", func() -> bool: return Cheats.infinite_casts, func(on: bool) -> void:
		Cheats.infinite_casts = on
		_done("Lancers infinis" if on else "Lancers comptés"))
	var end := _row(run)
	_small(end, "Gagner la manche", func() -> void: _ask(&"win_round"))
	_small(end, "Perdre la manche", func() -> void: _ask(&"lose_round"))
	var jump := _row(run)
	jump.add_child(UITheme.make_label("Aller à", 16, 0.6, &"bold"))
	for r: int in range(1, RunState.ROUNDS + 1):
		_small(jump, RunState.round_label(r), func() -> void: _ask(&"goto", r), 60.0)
	_small(_row(run), "Nouvelle run", func() -> void: _ask(&"new_run"))
	if not EconomyManager.items.is_empty():
		var item_name := func(i: int) -> String:
			var it: ItemData = EconomyManager.items[i]
			return it.display_name + ("  (possédé)" if RunState.has_item(it.id) else "")
		_selector(run, "Objet", EconomyManager.items.size(),
			func() -> int: return _item_index, item_name, func(i: int) -> void: _item_index = i)
		_small(_row(run), "Donner / retirer l'objet", func() -> void:
			var it: ItemData = EconomyManager.items[_item_index]
			RunState.debug_toggle_item(it.id)
			_save_done("%s %s" % [it.display_name, "donné" if RunState.has_item(it.id) else "retiré"]))

	var fish := _section(col, "Prochaines prises")
	var rarities: Array[StringName] = [&""]
	rarities.append_array(Rarities.ORDER)
	_selector(fish, "Rareté", rarities.size(),
		func() -> int: return rarities.find(EconomyManager.forced_rarity),
		func(i: int) -> String: return "Hasard" if i == 0 else Rarities.display_name(rarities[i]),
		func(i: int) -> void: EconomyManager.forced_rarity = rarities[i])
	var muts: Array[StringName] = [&""]
	muts.append_array(Mutations.ORDER)
	_selector(fish, "Mutation", muts.size(),
		func() -> int: return muts.find(EconomyManager.forced_mutation),
		func(i: int) -> String: return "Hasard" if i == 0 else Mutations.display_name(muts[i]),
		func(i: int) -> void: EconomyManager.forced_mutation = muts[i])
	var act := _row(fish)
	_catch_button = _small(act, "Prise immédiate", func() -> void: _ask(&"catch"))
	_catch_button.tooltip_text = "Installé à un spot, ligne rentrée"
	_small(act, "10 prises", func() -> void:
		var rng := RandomNumberGenerator.new()
		for i in 10:
			var f: FishData = EconomyManager.draw_fish(&"etang", {}, false, rng)
			var muts_drawn: Array[StringName] = []
			if EconomyManager.forced_mutation != &"":
				muts_drawn = [EconomyManager.forced_mutation]
			EconomyManager.register_catch(f, f.size_min_cm, false, 0,
				EconomyManager.catch_value(f, f.size_min_cm, false, 1.0, muts_drawn), muts_drawn)
		_done("10 prises ajoutées (or, collection, run)"))


func _build_world(col: VBoxContainer) -> void:
	var book := _section(col, "Aquapédia")
	_value_line(book, func() -> String:
		var seen: int = 0
		for f: FishData in EconomyManager.species.values():
			if int(GameState.caught.get(f.id, 0)) > 0:
				seen += 1
		return "%d / %d espèces  ·  %d points" % [seen, EconomyManager.species.size(), EconomyManager.collection_points()])
	var r := _row(book)
	_small(r, "Tout débloquer", func() -> void:
		for f: FishData in EconomyManager.species.values():
			var top: Array = CatchTable.RANK_THRESHOLDS[f.rarity]
			GameState.caught[f.id] = maxi(int(GameState.caught.get(f.id, 0)), int(top[top.size() - 1]))
			GameState.records[f.id] = maxf(float(GameState.records.get(f.id, 0.0)), f.size_max_cm)
		_save_done("Aquapédia complète, rang Diamant partout"))
	_small(r, "Tout effacer", func() -> void:
		GameState.caught.clear()
		GameState.records.clear()
		_save_done("Aquapédia et records effacés"))

	var world := _section(col, "Monde")
	var hours: Array[float] = [-1.0, 7.4, 11.0, 18.9, 23.5]
	var hour_names: Array[String] = ["Cycle", "Matin", "Jour", "Soir", "Nuit"]
	var hour_row := _row(world)
	for i in hours.size():
		var h: float = hours[i]
		var label: String = hour_names[i]
		_small(hour_row, label, func() -> void:
			request.emit(&"hour", h)
			_done("Heure : %s" % label.to_lower()))
	_selector(world, "Vitesse", Cheats.SPEEDS.size(),
		func() -> int: return Cheats.SPEEDS.find(Cheats.speed),
		func(i: int) -> String: return "×%s" % FishingHUD.fr(Cheats.SPEEDS[i], 2),
		func(i: int) -> void: Cheats.set_speed(Cheats.SPEEDS[i]))
	_small(_row(world), "Tout redevient normal", func() -> void:
		Cheats.reset()
		request.emit(&"hour", -1.0)
		_done("Lancers, vitesse, tirages et heure remis comme avant"))


# --- Ouverture ---------------------------------------------------------------------------

## Perles et talents du village : gardés après la partie, comme l'Aquapédia.
func _build_meta(col: VBoxContainer) -> void:
	var meta := _section(col, "Perles et talents")
	_value_line(meta, func() -> String:
		var owned: int = 0
		for t: TalentData in EconomyManager.talents:
			owned += EconomyManager.talent_level(t.id)
		return "%d perles  ·  %d niveaux de talents" % [GameState.pearls, owned])
	var row := _row(meta)
	for n: int in [10, 100]:
		_small(row, "+%d perles" % n, func() -> void:
			EconomyManager.add_pearls(n)
			_save_done("+%d perles" % n))
	_small(row, "Vider", func() -> void:
		EconomyManager.add_pearls(-GameState.pearls)
		_save_done("Plus une perle"))
	row = _row(meta)
	_small(row, "Talents au max", func() -> void:
		for t: TalentData in EconomyManager.talents:
			EconomyManager.debug_set_talent(t.id, t.max_level)
		_talents_changed("Tous les talents au max"))
	_small(row, "Talents à zéro", func() -> void:
		for t: TalentData in EconomyManager.talents:
			EconomyManager.debug_set_talent(t.id, 0)
		_talents_changed("Talents remis à zéro (sans remboursement)"))


## Les talents agissent aussi sur la run en cours (lancers, emplacements, prix) : le HUD et le marchand suivent.
func _talents_changed(text: String) -> void:
	EventBus.shop_changed.emit()
	_gear_changed(text)


func open() -> void:
	_status.text = "Ce que tu te donnes reste dans la sauvegarde."
	refresh()
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.15)


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	for f: Callable in _refreshers:
		f.call()
	if _catch_button != null:
		_catch_button.disabled = not can_catch


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"mod_menu") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close_panel()


# --- Actions -----------------------------------------------------------------------------

func _set_level(id: StringName, lvl: int, notify: bool = true) -> void:
	var u: UpgradeData = EconomyManager.upgrade(id)
	var top: int = u.max_level if u.max_level > 0 else 9999
	GameState.upgrades[id] = clampi(lvl, 0, top)
	if notify:
		_gear_changed("%s niveau %d" % [u.display_name, EconomyManager.level(id)])


func _gear_changed(text: String) -> void:
	request.emit(&"gear", null)
	_kept(text)


## L'or ou le matériel a changé : il devient le point de départ de la manche (gardé si on quitte).
func _kept(text: String) -> void:
	RunState.debug_keep()
	_save_done(text)


func _save_done(text: String) -> void:
	SaveManager.save_game()
	_done(text)


func _done(text: String) -> void:
	_status.text = text
	AudioManager.play(&"clic", -6.0, 0.05, 1.1)
	refresh()


## Action faite par main.gd ; le panneau se ferme d'abord pour celles qui ouvrent un bilan ou lancent la prise.
func _ask(action: StringName, value: Variant = null) -> void:
	close_panel()
	request.emit(action, value)


# --- Construction ------------------------------------------------------------------------

func _column(parent: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	return col


func _section(parent: Control, title: String) -> VBoxContainer:
	parent.add_child(UITheme.eyebrow(title))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(12.0))
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	return box


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row


## Petit bouton ; `min_width` à 0 : il prend sa part de la ligne.
func _small(parent: Control, text: String, action: Callable, min_width: float = 0.0) -> Button:
	var b := UITheme.make_button(text, min_width, &"Light")
	b.custom_minimum_size.y = 40.0
	b.add_theme_font_size_override("font_size", 16)
	if min_width <= 0.0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Ligne de texte recalculée à chaque rafraîchissement.
func _value_line(parent: Control, text: Callable) -> void:
	var l := UITheme.make_label("", 17, 0.75, &"bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	_refreshers.append(func() -> void: l.text = text.call())


func _toggle(parent: Control, text: String, getter: Callable, setter: Callable) -> void:
	var row := _row(parent)
	var l := UITheme.make_label(text, 17, 1.0, &"bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var c := CheckButton.new()
	c.accessibility_name = text
	c.toggled.connect(setter)
	row.add_child(c)
	_refreshers.append(func() -> void: c.set_pressed_no_signal(getter.call()))


## Choix parmi `count` valeurs avec ‹ › : `current` donne l'index, `name_of` le texte, `pick` applique.
func _selector(parent: Control, caption: String, count: int, current: Callable, name_of: Callable, pick: Callable) -> void:
	var row := _row(parent)
	var l := UITheme.make_label(caption, 17, 1.0, &"bold")
	l.custom_minimum_size = Vector2(96.0, 0.0)
	row.add_child(l)
	var value := UITheme.make_label("", 17, 0.85, &"black")
	var step := func(d: int) -> void:
		var i: int = posmod(maxi(int(current.call()), 0) + d, count)
		pick.call(i)
		_done("%s : %s" % [caption, name_of.call(i)])
	_small(row, "‹", step.bind(-1), 40.0)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	_small(row, "›", step.bind(1), 40.0)
	_refreshers.append(func() -> void: value.text = name_of.call(maxi(int(current.call()), 0)))
