class_name SellPanel
extends Control
## Vente au comptoir : les prises de la bourriche en vignettes, et à droite le marchand, le total et les
## ventes (tout, vivier des aides, par rareté, par espèce).
## Avec la vente rapide, le panneau s'ouvre aussi loin du comptoir ; la vente automatique s'y règle. Les favoris (étoile) sont protégés et ne partent jamais.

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
const REMOTE_LINES: Array[String] = [
	"Envoie-moi ça, je m'occupe du reste !",
	"Pas besoin de marcher : je note tout d'ici.",
]
const COLUMNS: int = 3

var _rng := RandomNumberGenerator.new()
var _panel: PanelContainer
var _speech: Label
var _count: Label
var _total: Label
var _grid: GridContainer
var _empty: Control
var _sell_all: IconButton
var _by_rarity: HFlowContainer
var _by_species: HFlowContainer
var _rarity_head: Control
var _species_head: Control
var _tank: Control
var _tank_count: Label
var _tank_value: Label
var _tank_button: IconButton
var _auto: Control
var _auto_chips: Dictionary = {}


func _ready() -> void:
	_rng.randomize()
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
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(26.0, 28))
	_panel.custom_minimum_size = Vector2(0.0, 820.0)  # taille fixe : le panneau ne saute pas quand la bourriche se vide
	center.add_child(_panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	_panel.add_child(columns)

	# Colonne de gauche : les prises.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	columns.add_child(left)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	left.add_child(head)
	head.add_child(UITheme.eyebrow("Comptoir de l'étang"))
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	head.add_child(title_row)
	title_row.add_child(UITheme.title("Ta bourriche", 36))
	_count = UITheme.make_label("", 20, 0.5, &"bold")
	_count.size_flags_vertical = Control.SIZE_SHRINK_END
	title_row.add_child(_count)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(COLUMNS * 236.0 + (COLUMNS - 1) * 12.0 + 14.0, 560.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	stack.add_child(_grid)
	_empty = _build_empty()
	stack.add_child(_empty)
	var note := HBoxContainer.new()
	note.add_theme_constant_override("separation", 6)
	left.add_child(note)
	note.add_child(UIIcon.make(&"star", 16, UITheme.gold()))
	note.add_child(UITheme.make_label("Les poissons marqués d'une étoile sont gardés.", 15, 0.55, &"bold"))

	# Colonne de droite : le marchand et les ventes.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	right.custom_minimum_size = Vector2(360.0, 0.0)
	columns.add_child(right)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(top)
	var close := UITheme.icon_button(&"close", "", 52.0, &"Secondary", 20)
	close.custom_minimum_size = Vector2(52.0, 52.0)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	top.add_child(close)
	right.add_child(_build_bubble())
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UITheme.card_box(18.0))
	right.add_child(summary)
	var sbox := VBoxContainer.new()
	sbox.add_theme_constant_override("separation", 8)
	summary.add_child(sbox)
	sbox.add_child(UITheme.eyebrow("Total à vendre"))
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	sbox.add_child(trow)
	trow.add_child(UIIcon.make(&"coin", 40))
	_total = UITheme.make_label("0", 42, 1.0, &"black")
	_total.add_theme_color_override("font_color", UITheme.gold_ink())
	trow.add_child(_total)
	_sell_all = UITheme.icon_button(&"bag", "Tout vendre", 0.0, &"Primary", 24, 23)
	_sell_all.custom_minimum_size = Vector2(0.0, 64.0)
	_sell_all.pressed.connect(func() -> void: _sell(GameState.creel.duplicate(), _sell_all))
	sbox.add_child(_sell_all)
	_tank = _build_tank()
	right.add_child(_tank)
	# Le détail défile : la liste s'allonge avec les espèces.
	var more := ScrollContainer.new()
	more.size_flags_vertical = Control.SIZE_EXPAND_FILL
	more.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(more)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 14)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more.add_child(detail)
	_auto = _build_auto()
	detail.add_child(_auto)
	_rarity_head = UITheme.eyebrow("Par rareté")
	detail.add_child(_rarity_head)
	_by_rarity = HFlowContainer.new()
	_by_rarity.add_theme_constant_override("h_separation", 8)
	_by_rarity.add_theme_constant_override("v_separation", 8)
	detail.add_child(_by_rarity)
	_species_head = UITheme.eyebrow("Par espèce")
	detail.add_child(_species_head)
	_by_species = HFlowContainer.new()
	_by_species.add_theme_constant_override("h_separation", 8)
	_by_species.add_theme_constant_override("v_separation", 8)
	detail.add_child(_by_species)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	foot.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(foot)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 6)
	keys.size_flags_vertical = Control.SIZE_SHRINK_END
	foot.add_child(keys)
	keys.add_child(UITheme.keycap("Échap", 13))
	keys.add_child(UITheme.make_label("fermer", 15, 0.5))
	EventBus.tank_changed.connect(_refresh_tank)


## `remote` : vente rapide, loin du comptoir.
func open(remote: bool = false) -> void:
	visible = true
	_refresh_tank()
	var lines: Array[String] = REMOTE_LINES if remote else GREETINGS
	_speech.text = lines[_rng.randi() % lines.size()] if not GameState.creel.is_empty() or GameState.tank_count() > 0 \
		else EMPTY_LINES[_rng.randi() % EMPTY_LINES.size()]
	_rebuild()
	modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.95, 0.95)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not _sell_all.disabled:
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


# --- Vivier et vente automatique ------------------------------------------------

func _build_tank() -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.card_box(14.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	text.add_child(head)
	head.add_child(UITheme.eyebrow("Vivier des aides"))
	_tank_count = UITheme.make_label("", 15, 0.55, &"bold")
	head.add_child(_tank_count)
	var worth := HBoxContainer.new()
	worth.add_theme_constant_override("separation", 6)
	text.add_child(worth)
	worth.add_child(UIIcon.make(&"coin", 24))
	_tank_value = UITheme.make_label("0", 24, 1.0, &"black")
	_tank_value.add_theme_color_override("font_color", UITheme.gold_ink())
	worth.add_child(_tank_value)
	_tank_button = UITheme.icon_button(&"fish", "Vendre", 0.0, &"Primary", 22, 19)
	_tank_button.custom_minimum_size = Vector2(130.0, 52.0)
	_tank_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tank_button.focus_mode = Control.FOCUS_NONE
	_tank_button.pressed.connect(_sell_tank)
	row.add_child(_tank_button)
	return card


## Interrupteurs de la vente automatique, un par rareté.
func _build_auto() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UITheme.eyebrow("Vente automatique"))
	var note := UITheme.make_label("Les raretés allumées se vendent dès la prise. Tes poissons mutants sont toujours gardés.", 14, 0.55)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(320.0, 0.0)
	box.add_child(note)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", UITheme.box(UITheme.paper3(), 14, 0.0, 6.0))
	box.add_child(tray)
	tray.add_child(flow)
	for r: StringName in Rarities.ORDER:
		var chip := Button.new()
		chip.theme_type_variation = &"Segment"
		chip.toggle_mode = true
		chip.text = Rarities.display_name(r)
		chip.focus_mode = Control.FOCUS_NONE
		chip.add_theme_font_size_override("font_size", 16)
		chip.toggled.connect(func(on: bool) -> void:
			EconomyManager.set_auto_sell(r, on)
			AudioManager.play(&"clic", -6.0, 0.05, 1.2 if on else 0.9))
		flow.add_child(chip)
		_auto_chips[r] = chip
	return box


func _refresh_tank() -> void:
	if not visible:
		return
	var n: int = GameState.tank_count()
	_tank.visible = n > 0 or EconomyManager.has_helpers()
	_tank_count.text = "%s / %s" % [BigNumber.of(n).format(), BigNumber.of(EconomyManager.tank_capacity()).format()]
	_tank_value.text = GameState.tank_value().format()
	_tank_button.disabled = n <= 0
	_auto.visible = EconomyManager.can_auto_sell()
	for r: StringName in _auto_chips:
		var chip: Button = _auto_chips[r]
		chip.visible = EconomyManager.is_rank_unlocked(r)
		chip.set_pressed_no_signal(bool(GameState.auto_sell.get(r, false)))


func _sell_tank() -> void:
	var amount: BigNumber = EconomyManager.sell_tank()
	if amount.is_zero():
		return
	AudioManager.play(&"caisse")
	_speech.text = THANKS[_rng.randi() % THANKS.size()]
	sold.emit(amount, _tank_button.global_position + _tank_button.size * 0.5)


# --- Contenu -----------------------------------------------------------------------

func _rebuild() -> void:
	for c: Node in _grid.get_children():
		c.queue_free()
	for flow: HFlowContainer in [_by_rarity, _by_species]:
		for c: Node in flow.get_children():
			c.queue_free()
	var creel: Array[Dictionary] = GameState.creel.duplicate()
	creel.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["value"] as BigNumber).compare(b["value"]) > 0)
	_count.text = "%d / %d" % [creel.size(), EconomyManager.creel_capacity()]
	_empty.visible = creel.is_empty()
	for f: Dictionary in creel:
		_grid.add_child(_tile(f))
	# Places encore libres (première page seulement) : on voit d'un coup d'œil ce que la bourriche peut contenir.
	if not creel.is_empty():
		for i in range(creel.size(), mini(EconomyManager.creel_capacity(), COLUMNS * 3)):
			_grid.add_child(_free_slot())
	var total: BigNumber = EconomyManager.total_value(creel)
	_total.text = total.format()
	_sell_all.disabled = total.is_zero()
	var by_rarity: Dictionary = {}
	var by_species: Dictionary = {}
	for f: Dictionary in creel:
		var fish: FishData = EconomyManager.species.get(f["id"])
		if fish == null or f["fav"]:
			continue
		by_rarity[fish.rarity] = by_rarity.get(fish.rarity, 0) + 1
		by_species[fish.id] = by_species.get(fish.id, 0) + 1
	_rarity_head.visible = by_rarity.size() > 1
	_species_head.visible = by_species.size() > 1
	if by_rarity.size() > 1:
		for r: StringName in Rarities.ORDER:
			if by_rarity.has(r):
				var entries: Array[Dictionary] = EconomyManager.creel_where(func(e: Dictionary) -> bool:
					var fd: FishData = EconomyManager.species.get(e["id"])
					return fd != null and fd.rarity == r)
				_by_rarity.add_child(_chip_button(UIIcon.rarity(r, 18), "%s ×%d" % [Rarities.display_name(r), by_rarity[r]],
					EconomyManager.total_value(entries), entries))
	if by_species.size() > 1:
		for id: StringName in by_species:
			var fish2: FishData = EconomyManager.species[id]
			var entries2: Array[Dictionary] = EconomyManager.creel_where(func(e: Dictionary) -> bool: return e["id"] == id)
			_by_species.add_child(_chip_button(UIIcon.rarity(fish2.rarity, 14), "%s ×%d" % [fish2.display_name, by_species[id]],
				EconomyManager.total_value(entries2), entries2))


## Vignette d'une prise : portrait, nom, taille, mutation, valeur et étoile.
func _tile(f: Dictionary) -> Control:
	var fish: FishData = EconomyManager.species.get(f["id"])
	var rarity: StringName = fish.rarity if fish != null else &"commun"
	var rcol: Color = Rarities.color(rarity)
	var card := PanelContainer.new()
	var sb := UITheme.card_box(10.0)
	sb.set_border_width_all(2)
	sb.border_color = Color(rcol, 0.55)
	if f["fav"]:
		sb.border_color = UITheme.gold()
		sb.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(236.0, 0.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var well := PanelContainer.new()
	well.add_theme_stylebox_override("panel", UITheme.box(Color(rcol, 0.14), 12, 0.0, 4.0))
	box.add_child(well)
	var icon := FishIcon.new(fish, true)
	icon.muts = f.get("mut", [])
	icon.custom_minimum_size = Vector2(0.0, 74.0)
	well.add_child(icon)
	# L'étoile, au bout de la ligne du nom : le portrait reste dégagé.
	var star := Button.new()
	star.toggle_mode = true
	star.button_pressed = f["fav"]
	star.focus_mode = Control.FOCUS_NONE
	star.flat = true
	star.tooltip_text = "Garder ce poisson (il ne sera pas vendu)"
	star.custom_minimum_size = Vector2(34.0, 34.0)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var star_icon := UIIcon.make(&"star" if f["fav"] else &"star_outline", 24, UITheme.gold() if f["fav"] else UITheme.ink(0.35))
	star_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	star.add_child(star_icon)
	star.toggled.connect(func(on: bool) -> void:
		EconomyManager.set_favorite(int(f["uid"]), on)
		AudioManager.play(&"clic", -6.0, 0.05, 1.2 if on else 0.9)
		_rebuild())
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	box.add_child(name_row)
	name_row.add_child(UIIcon.rarity(rarity, 14))
	var name_l := UITheme.make_label(fish.display_name if fish != null else String(f["id"]), 18, 1.0, &"bold")
	name_l.clip_text = true
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_l)
	name_row.add_child(star)
	var meta := HBoxContainer.new()
	meta.add_theme_constant_override("separation", 6)
	box.add_child(meta)
	meta.add_child(UITheme.make_label("%s cm" % FishingHUD.fr(f["cm"], 1), 14, 0.55, &"bold"))
	for m: Variant in f.get("mut", []):
		meta.add_child(UITheme.pill(Mutations.display_name(m), Mutations.color(m), UITheme.ink(), 11))
	if f["perfect"]:
		meta.add_child(UIIcon.make(&"hook", 14, UITheme.gold_ink()))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_child(spacer)
	meta.add_child(UIIcon.make(&"coin", 16))
	var value_l := UITheme.make_label((f["value"] as BigNumber).format(), 17, 1.0, &"black")
	value_l.add_theme_color_override("font_color", UITheme.gold_ink())
	meta.add_child(value_l)
	return card


func _free_slot() -> Control:
	var slot := PanelContainer.new()
	var sb := UITheme.box(Color(UITheme.paper2(), 0.5), 16, 0.0, 10.0)
	sb.set_border_width_all(2)
	sb.border_color = UITheme.ink(0.07)
	slot.add_theme_stylebox_override("panel", sb)
	slot.custom_minimum_size = Vector2(236.0, 166.0)
	var c := CenterContainer.new()
	slot.add_child(c)
	c.add_child(UIIcon.make(&"fish", 34, UITheme.ink(0.1)))
	return slot


func _chip_button(icon: UIIcon, text: String, value: BigNumber, entries: Array[Dictionary]) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", UITheme.lip_box(UITheme.paper2(), UITheme.paper().darkened(0.16), false, 14, 4))
	b.add_theme_stylebox_override("hover", UITheme.lip_box(UITheme.paper2().darkened(0.03), UITheme.paper().darkened(0.16), false, 14, 4))
	b.add_theme_stylebox_override("pressed", UITheme.lip_box(UITheme.paper2().darkened(0.05), UITheme.paper().darkened(0.16), true, 14, 4))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 4)
	b.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	row.add_child(icon)
	row.add_child(UITheme.make_label(text, 15, 1.0, &"bold"))
	row.add_child(UIIcon.make(&"coin", 14))
	var v := UITheme.make_label(value.format(), 15, 1.0, &"black")
	v.add_theme_color_override("font_color", UITheme.gold_ink())
	row.add_child(v)
	margin.minimum_size_changed.connect(func() -> void: b.custom_minimum_size = margin.get_combined_minimum_size() + Vector2(0.0, 12.0))
	b.custom_minimum_size = Vector2(0.0, 44.0)
	b.pressed.connect(func() -> void: _sell(entries, b))
	UITheme.add_press_feedback(b)
	return b


func _build_bubble() -> Control:
	var wrap := HBoxContainer.new()
	wrap.add_theme_constant_override("separation", 12)
	var face := PanelContainer.new()
	var fsb := UITheme.box(UITheme.teal(), 999, 0.0, 0.0)
	face.add_theme_stylebox_override("panel", fsb)
	face.custom_minimum_size = Vector2(58.0, 58.0)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var fc := CenterContainer.new()
	face.add_child(fc)
	fc.add_child(UIIcon.make(&"bag", 30, Color.WHITE))
	wrap.add_child(face)
	var bubble := PanelContainer.new()
	var bsb := UITheme.box(Color.WHITE, 16, 0.0, 14.0)
	bsb.corner_radius_top_left = 4
	bubble.add_theme_stylebox_override("panel", bsb)
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(bubble)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	bubble.add_child(col)
	col.add_child(UITheme.eyebrow("Le marchand", UITheme.teal(), 12))
	_speech = UITheme.make_label("", 19, 1.0, &"bold")
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.custom_minimum_size = Vector2(250.0, 0.0)
	col.add_child(_speech)
	return wrap


func _build_empty() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size = Vector2(0.0, 420.0)
	var ic := CenterContainer.new()
	box.add_child(ic)
	ic.add_child(UIIcon.make(&"creel", 72, UITheme.ink(0.18)))
	var t := UITheme.make_label("Aucune prise pour l'instant", 24, 0.55, &"bold")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var s := UITheme.make_label("Installe-toi à un spot et reviens les bras chargés.", 17, 0.45)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(s)
	return box


func _sell(entries: Array, from: Control) -> void:
	var amount: BigNumber = EconomyManager.sell(entries)
	if amount.is_zero():
		return
	AudioManager.play(&"caisse")
	_speech.text = THANKS[_rng.randi() % THANKS.size()]
	sold.emit(amount, from.global_position + from.size * 0.5)
	_rebuild()
