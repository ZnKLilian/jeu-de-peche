class_name Sheet
extends Control
## Feuillet posé par-dessus le jeu : voile de nuit, page au centre, en-tête, touches en pied.
## Base commune des panneaux (village, marchand, bilan, Aquapédia, voyage, pause, essais).
## S'occupe aussi du choix au clavier et à la manette : un élément est choisi à l'ouverture, et le choix
## survit quand la page se reconstruit après un achat.

var _panel: PanelContainer
var _body: VBoxContainer
## Élément choisi à l'ouverture, et repris après un clic de souris (Entrée garde ainsi son rôle principal).
var _main: Control
var _by_mouse: bool = false


func build_sheet(width: float, separation: int = 16) -> void:
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = UITheme.shade(0.68)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.page_box())
	_panel.custom_minimum_size = Vector2(width, 0.0)
	center.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", separation)
	_panel.add_child(_body)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_by_mouse = true
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_by_mouse = false


## En-tête : petit surtitre, grand titre, puis un filet. `right` : ce qui s'aligne à droite (monnaie, compteurs).
func heading(over: String, text: String, right: Control = null, parent: Control = null, px: int = 50) -> Label:
	var box: Control = parent if parent != null else _body
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(UITheme.eyebrow(over))
	var title: Label = UITheme.title(text, px)
	col.add_child(title)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(right)
	box.add_child(UITheme.divider())
	return title


## Touches rappelées en pied de page : [["Échap", "fermer"], …].
static func key_hints(pairs: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for pair: Array in pairs:
		row.add_child(UITheme.keycap(pair[0]))
		var l := UITheme.make_label(pair[1] + "   ", 18, 0.66)
		row.add_child(l)
	return row


## Texte courant, sur plusieurs lignes.
static func note(text: String, px: int = 19, alpha: float = 0.72) -> Label:
	var l := UITheme.make_label(text, px, alpha)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func column(parent: Control, ratio: float = 1.0, separation: int = 10) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", separation)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	if parent != null:
		parent.add_child(col)
	return col


## Ligne de registre : un contenu, puis un filet dessous.
static func entry(parent: Control, margin_y: float = 9.0) -> HBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.entry_box(margin_y))
	if parent != null:
		parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	return row


## Bouton d'achat ou de choix, plus petit que ceux du pied de page.
static func small_button(text: String, enabled: bool, min_width: float = 0.0, variant: StringName = &"Secondary") -> Button:
	var b := UITheme.make_button(text, min_width, variant)
	b.custom_minimum_size.y = 42.0
	b.add_theme_font_size_override("font_size", 19)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not enabled
	return b


func clear_body() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


# --- Ouverture et choix ------------------------------------------------------------

## La page monte de quelques pixels en apparaissant : sobre, sans rebond.
func appear() -> void:
	visible = true
	_by_mouse = false
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.tween_method(func(v: float) -> void: _panel.position.y = _rest_y() + v, 14.0, 0.0, 0.26) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	focus_main()


func _rest_y() -> float:
	return (size.y - _panel.size.y) * 0.5


func focusables() -> Array[Control]:
	var out: Array[Control] = []
	for n: Node in _panel.find_children("*", "Control", true, false):
		var c := n as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled):
			out.append(c)
	return out


func focus_main() -> void:
	var list: Array[Control] = focusables()
	if _main != null and is_instance_valid(_main) and _main in list:
		_main.grab_focus()
	elif not list.is_empty():
		list[0].grab_focus()


## Reconstruit la page en gardant le choix à la même place.
func rebuild_keeping_focus(build: Callable) -> void:
	var at: int = focusables().find(get_viewport().gui_get_focus_owner())
	build.call()
	var list: Array[Control] = focusables()
	if at < 0 or _by_mouse or list.is_empty():
		focus_main()
	else:
		list[mini(at, list.size() - 1)].grab_focus()


## La souris prend le choix seulement quand elle bouge : à l'ouverture d'un menu, elle se retrouve au milieu
## de l'écran, et l'entrée qui passe dessous ne doit pas devenir celle qu'Entrée déclenche.
static func focus_on_move(b: BaseButton) -> void:
	b.gui_input.connect(func(event: InputEvent) -> void:
		var move := event as InputEventMouseMotion
		if move != null and move.relative.length_squared() > 1.0 and not b.disabled and not b.has_focus():
			b.grab_focus())
	# Une seule entrée à la cire : celle qui est choisie, même sous la souris.
	b.focus_entered.connect(func() -> void: b.add_theme_color_override("font_hover_color", UITheme.wax()))
	b.focus_exited.connect(func() -> void: b.remove_theme_color_override("font_hover_color"))


## Son d'un achat ou d'un choix, selon qu'il a réussi.
static func act(ok: bool, sound: String) -> void:
	if ok and sound != "":
		AudioManager.play(StringName(sound), -3.0)
	elif not ok:
		AudioManager.play(&"clic", -8.0, 0.05, 0.7)
