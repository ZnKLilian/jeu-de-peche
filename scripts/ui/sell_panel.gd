class_name SellPanel
extends Control
## Vente au comptoir : liste des prises de la bourriche, vente de tout, par rareté ou par espèce.
## Les favoris (étoile) sont protégés et ne partent jamais.

signal closed
## Une vente vient d'avoir lieu (montant, position à l'écran du bouton utilisé).
signal sold(amount: BigNumber, at: Vector2)

const GREETINGS: Array[String] = [
	"Alors, ça mord aujourd'hui ?",
	"Montre-moi ce que tu as pêché !",
	"Le gardon est frais ? Je prends tout.",
	"Belle journée pour la pêche, pas vrai ?",
	"Pose ça sur le comptoir, on va s'entendre.",
]
const THANKS: Array[String] = [
	"Marché conclu ! Reviens quand tu veux.",
	"Ah, du beau poisson ! Voilà ton dû.",
	"Ça, c'est de la belle pêche !",
	"Mes clients vont se régaler.",
]
const EMPTY_LINES: Array[String] = [
	"Ta bourriche est vide. Le ponton n'est pas loin !",
	"Rien à vendre ? Les gardons t'attendent.",
]

var _pal: Palette
var _rng := RandomNumberGenerator.new()
var _panel: PanelContainer
var _speech: Label
var _summary: Label
var _list: VBoxContainer
var _actions: HFlowContainer
var _sell_all: Button
var _scroll: ScrollContainer


func _ready() -> void:
	_pal = Palette.get_default()
	_rng.randomize()
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(_pal.text, 0.18)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(760.0, 0.0)
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	var title := UITheme.make_label("Comptoir de l'étang", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := UITheme.make_button("Fermer", 150.0)
	close.custom_minimum_size.y = 50.0
	close.pressed.connect(close_panel)
	head.add_child(close)

	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override("panel", UITheme.box(_pal.panel.darkened(0.05), 16, 0.0, 12))
	box.add_child(bubble)
	_speech = UITheme.make_label("", 22)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.add_child(_speech)

	_summary = UITheme.make_label("", 20, 0.65)
	box.add_child(_summary)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0.0, 330.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)

	box.add_child(UITheme.make_label("Les poissons marqués d'une étoile sont gardés.", 16, 0.5))
	_actions = HFlowContainer.new()
	_actions.add_theme_constant_override("h_separation", 10)
	_actions.add_theme_constant_override("v_separation", 10)
	box.add_child(_actions)
	_sell_all = UITheme.make_button("", 300.0)
	_sell_all.add_theme_stylebox_override("normal", UITheme.box(_pal.accent, 18, 0.12, 14))
	_sell_all.add_theme_color_override("font_color", _pal.panel)
	_sell_all.pressed.connect(func() -> void: _sell(GameState.creel.duplicate(), _sell_all))


func open() -> void:
	visible = true
	_speech.text = GREETINGS[_rng.randi() % GREETINGS.size()] if not GameState.creel.is_empty() \
		else EMPTY_LINES[_rng.randi() % EMPTY_LINES.size()]
	_rebuild()
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sell_all.grab_focus.call_deferred()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"interact")):
		close_panel()
		get_viewport().set_input_as_handled()


## Débogage : tout vendre sans clic.
func debug_sell_all() -> void:
	_sell(GameState.creel.duplicate(), _sell_all)


# --- Liste et boutons ---------------------------------------------------------------

func _rebuild() -> void:
	for c: Node in _list.get_children():
		c.queue_free()
	for c: Node in _actions.get_children():
		if c != _sell_all:
			c.queue_free()
	if _sell_all.get_parent() == null:
		_actions.add_child(_sell_all)
	var creel: Array[Dictionary] = GameState.creel.duplicate()
	creel.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["value"] as BigNumber).compare(b["value"]) > 0)
	_summary.text = "Bourriche : %d / %d     ·     Or : %s" % [creel.size(), EconomyManager.creel_capacity(), GameState.gold.format()]
	if creel.is_empty():
		var empty := UITheme.make_label("Aucune prise pour l'instant.", 22, 0.5)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(0.0, 80.0)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list.add_child(empty)
	for f: Dictionary in creel:
		_list.add_child(_fish_row(f))
	var total: BigNumber = EconomyManager.total_value(creel)
	_sell_all.text = "Tout vendre  ·  %s" % total.format()
	_sell_all.disabled = total.is_zero()
	# Par rareté, puis par espèce (seulement quand il y a de quoi choisir).
	var by_rarity: Dictionary = {}
	var by_species: Dictionary = {}
	for f: Dictionary in creel:
		var fish: FishData = EconomyManager.species.get(f["id"])
		if fish == null or f["fav"]:
			continue
		by_rarity[fish.rarity] = by_rarity.get(fish.rarity, 0) + 1
		by_species[fish.id] = by_species.get(fish.id, 0) + 1
	if by_rarity.size() > 1:
		for r: StringName in Rarities.ORDER:
			if by_rarity.has(r):
				var entries: Array[Dictionary] = EconomyManager.creel_where(func(e: Dictionary) -> bool:
					var fd: FishData = EconomyManager.species.get(e["id"])
					return fd != null and fd.rarity == r)
				_add_action("%s  %s (%d)  ·  %s" % [Rarities.symbol(r), Rarities.display_name(r), by_rarity[r],
					EconomyManager.total_value(entries).format()], entries, Rarities.color(r))
	if by_species.size() > 1:
		for id: StringName in by_species:
			var fish2: FishData = EconomyManager.species[id]
			var entries2: Array[Dictionary] = EconomyManager.creel_where(func(e: Dictionary) -> bool: return e["id"] == id)
			_add_action("%s (%d)  ·  %s" % [fish2.display_name, by_species[id], EconomyManager.total_value(entries2).format()],
				entries2, Color(_pal.text, 0.0))


func _add_action(text: String, entries: Array[Dictionary], tint: Color) -> void:
	var b := UITheme.make_button(text, 0.0)
	b.custom_minimum_size = Vector2(0.0, 50.0)
	b.add_theme_font_size_override("font_size", 19)
	if tint.a > 0.0:
		b.add_theme_stylebox_override("normal", UITheme.box(_pal.panel.lerp(tint, 0.28), 18, 0.08, 12))
	b.pressed.connect(func() -> void: _sell(entries, b))
	_actions.add_child(b)


func _fish_row(f: Dictionary) -> Control:
	var fish: FishData = EconomyManager.species.get(f["id"])
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.box(_pal.panel.darkened(0.03), 14, 0.0, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var rarity: StringName = fish.rarity if fish != null else &"commun"
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UITheme.box(Rarities.color(rarity), 10, 0.0, 4))
	chip.custom_minimum_size = Vector2(40.0, 34.0)
	var sym := UITheme.make_label(Rarities.symbol(rarity), 18)
	sym.add_theme_color_override("font_color", _pal.panel)
	sym.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(sym)
	chip.tooltip_text = Rarities.display_name(rarity)
	row.add_child(chip)
	var name_l := UITheme.make_label(fish.display_name if fish != null else String(f["id"]), 22)
	name_l.custom_minimum_size = Vector2(150.0, 0.0)
	row.add_child(name_l)
	var size_l := UITheme.make_label("%s cm" % FishingHUD.fr(f["cm"], 1), 20, 0.65)
	size_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(size_l)
	for m: Variant in f.get("mut", []):
		var mchip := PanelContainer.new()
		mchip.add_theme_stylebox_override("panel", UITheme.box(Mutations.color(m), 10, 0.0, 4))
		mchip.add_child(UITheme.make_label(Mutations.display_name(m), 15))
		row.add_child(mchip)
	if f["perfect"]:
		row.add_child(UITheme.make_label("Parfait", 16, 0.5))
	var value_l := UITheme.make_label((f["value"] as BigNumber).format(), 22)
	value_l.add_theme_color_override("font_color", Rarities.color(&"legendaire").darkened(0.3))
	value_l.custom_minimum_size = Vector2(90.0, 0.0)
	value_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_l)
	var star := Button.new()
	star.toggle_mode = true
	star.button_pressed = f["fav"]
	star.text = "★" if f["fav"] else "☆"
	star.tooltip_text = "Garder ce poisson (il ne sera pas vendu)"
	star.custom_minimum_size = Vector2(48.0, 40.0)
	star.focus_mode = Control.FOCUS_NONE
	star.add_theme_color_override("font_color", Rarities.color(&"legendaire").darkened(0.2))
	star.add_theme_color_override("font_pressed_color", Rarities.color(&"legendaire").darkened(0.2))
	star.toggled.connect(func(on: bool) -> void:
		EconomyManager.set_favorite(int(f["uid"]), on)
		_rebuild())
	row.add_child(star)
	return card


func _sell(entries: Array, from: Control) -> void:
	var amount: BigNumber = EconomyManager.sell(entries)
	if amount.is_zero():
		return
	AudioManager.play(&"caisse")
	_speech.text = THANKS[_rng.randi() % THANKS.size()]
	sold.emit(amount, from.global_position + from.size * 0.5)
	_rebuild()
