class_name UITheme
extends RefCounted
## Système visuel de l'interface : « le registre du passeur ».
## De l'écriture couleur d'os posée sur la nuit, des filets d'encre un peu usés (WornBox), presque pas de boîtes.
## Peu de couleurs, toutes éteintes et tirées de la palette : la peinture rouge pour l'action principale et le danger,
## la cire de bougie pour l'or et ce qu'on choisit, le lichen pour ce qui est réussi, l'eau pour ce qui avance.
## Deux polices libres (OFL) : IM Fell English pour les titres, Alegreya pour tout le reste.

const TITLE_FONT: String = "res://assets/fonts/IMFellEnglish.ttf"
const TEXT_FONT: String = "res://assets/fonts/Alegreya.ttf"
## Plus petit texte de l'interface (px, en 1920 × 1080).
const SMALLEST: int = 18

static var _theme: Theme
static var _fonts: Dictionary = {}
static var _wash: ImageTexture


# --- Couleurs -----------------------------------------------------------------

static func ink(alpha: float = 1.0) -> Color:
	return Color(Palette.get_default().ui_ink, alpha)


## Fond des feuillets.
static func paper() -> Color:
	return Palette.get_default().ui_paper


## Ombres et voiles : presque noir.
static func shade(alpha: float = 1.0) -> Color:
	return Color(Palette.get_default().ui_shade, alpha)


static func line() -> Color:
	return ink(0.24)


## Peinture rouge écrite (danger, manque, boss) ; `ember_fill` : la même, posée en aplat sous un texte clair.
static func ember() -> Color:
	return Palette.get_default().ui_ember


static func ember_fill() -> Color:
	return Palette.get_default().ui_ember_fill


static func wax() -> Color:
	return Palette.get_default().ui_wax


static func lichen() -> Color:
	return Palette.get_default().ui_lichen


static func water() -> Color:
	return Palette.get_default().ui_water


static func pearl() -> Color:
	return Palette.get_default().ui_pearl


## Couleur de données (rareté, mutation, rang, pêcheur) ramenée au ton du registre : passée, mais encore lisible.
static func muted(c: Color) -> Color:
	var gray: float = c.get_luminance()
	var soft: Color = c.lerp(Color(gray, gray, gray), 0.3).lerp(ink(), 0.22)
	return Color(soft, 1.0)


static func rarity(id: StringName) -> Color:
	return muted(Rarities.color(id))


# --- Typographie -----------------------------------------------------------------

## « regular » (texte), « bold » (noms), « black » (montants), « eyebrow » (surtitres), « title » (IM Fell English).
static func font(weight: StringName = &"regular") -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var ts: TextServer = TextServerManager.get_primary_interface()
	var v := FontVariation.new()
	if weight == &"title":
		v.base_font = load(TITLE_FONT)
		v.fallbacks = [load(TEXT_FONT)]  # flèches et signe moins
	else:
		var w: int = {&"regular": 440, &"bold": 620, &"black": 760, &"eyebrow": 500}.get(weight, 440)
		v.base_font = load(TEXT_FONT)
		v.variation_opentype = {ts.name_to_tag("wght"): w}
		v.opentype_features = {ts.name_to_tag("lnum"): 1}  # chiffres de même hauteur : les montants se lisent d'un coup d'œil
		v.spacing_space = 1
		if weight == &"eyebrow":
			v.spacing_glyph = 1
	_fonts[weight] = v
	return v


static func make_label(text: String, size: int, alpha: float = 1.0, weight: StringName = &"regular") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", maxi(size, SMALLEST))
	if weight != &"regular":
		l.add_theme_font_override("font", font(weight))
	if alpha < 1.0:
		l.add_theme_color_override("font_color", ink(alpha))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Même chose, dans une couleur.
static func colored(text: String, size: int, color: Color, weight: StringName = &"regular") -> Label:
	var l := make_label(text, size, 1.0, weight)
	l.add_theme_color_override("font_color", color)
	return l


## Surtitre discret, au-dessus d'un titre ou d'un bloc.
static func eyebrow(text: String, color: Color = Color(0, 0, 0, 0), size: int = 19) -> Label:
	return colored(text, size, color if color.a > 0.0 else ink(0.66), &"eyebrow")


static func title(text: String, size: int = 46) -> Label:
	return make_label(text, size, 1.0, title_weight(text))


## Les chiffres d'IM Fell English se lisent mal (le 1 ressemble à un I) : un titre chiffré passe en Alegreya.
static func title_weight(text: String) -> StringName:
	for i in text.length():
		if text[i] >= "0" and text[i] <= "9":
			return &"bold"
	return &"title"


static func set_title(l: Label, text: String) -> void:
	l.text = text
	l.add_theme_font_override("font", font(title_weight(text)))


## Texte écrit directement sur le jeu : ombre épaisse et douce pour rester lisible sur la brume ou une lanterne.
static func on_night(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", shade(0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 7)
	return l


# --- Boîtes ------------------------------------------------------------------

## Feuillet : papier de nuit, grain, filets qui se croisent aux coins.
static func page_box(margin_x: float = 46.0, margin_y: float = 34.0) -> WornBox:
	var b := WornBox.make(Color(paper(), 0.975), ink(0.34), margin_x, margin_y)
	b.grain = 0.045
	b.shadow = 0.7
	b.cross = 7.0
	b.wobble = 1.3
	return b


## Lavis sombre sous un texte posé sur le jeu : pas de contour, les bords se perdent dans la nuit.
static func wash_box(margin_x: float = 4.0, margin_y: float = 2.0) -> StyleBoxTexture:
	var b := StyleBoxTexture.new()
	b.texture = _wash_texture()
	b.set_expand_margin_all(96.0)
	b.modulate_color = shade(0.6)
	b.content_margin_left = margin_x
	b.content_margin_right = margin_x
	b.content_margin_top = margin_y
	b.content_margin_bottom = margin_y
	return b


## Ligne de registre : un filet dessous, rien d'autre.
static func entry_box(margin_y: float = 9.0) -> WornBox:
	return WornBox.make(Color(0, 0, 0, 0), ink(0.16), 2.0, margin_y, WornBox.BOTTOM)


## Cadre fin : une chose à prendre ou à choisir.
static func frame_box(color: Color = Color(0, 0, 0, 0), margin: float = 18.0) -> WornBox:
	var b := WornBox.make(ink(0.03), color if color.a > 0.0 else ink(0.24), margin, margin)
	b.cross = 4.0
	return b


## Tampon à la peinture (« Boss », « Nouvelle espèce »).
static func stamp(text: String, color: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var col: Color = color if color.a > 0.0 else ember()
	var p := PanelContainer.new()
	var b := WornBox.make(Color(col, 0.08), Color(col, 0.85), 10.0, 0.0)
	b.width = 1.8
	b.cross = 2.0
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(colored(text, 18, col, &"bold"))
	return p


## Icône suivie d'un texte, sans fond.
static func mark(icon: StringName, text: String, color: Color, size: int = 19, weight: StringName = &"regular") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UIIcon.make(icon, size, color))
	row.add_child(colored(text, size, color, weight))
	return row


## Touche de clavier dessinée (« E », « Tab », « Échap »…).
static func keycap(text: String, size: int = 17) -> PanelContainer:
	var p := PanelContainer.new()
	var b := WornBox.make(shade(0.45), ink(0.62), 8.0, 0.0)
	b.wobble = 0.5
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = Vector2(size * 1.65, 0.0)
	var l := make_label(text, size, 1.0, &"bold")
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Filet horizontal.
static func divider() -> Control:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", WornBox.make(Color(0, 0, 0, 0), line(), 0.0, 0.0, WornBox.TOP))
	p.custom_minimum_size = Vector2(0.0, 3.0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func spacer(height: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0.0, height)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


# --- Boutons ---------------------------------------------------------------------

## Le bouton cède un peu sous le doigt, sans rebondir.
static func add_press_feedback(button: BaseButton) -> void:
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.button_down.connect(func() -> void:
		button.create_tween().tween_property(button, "scale", Vector2(0.985, 0.97), 0.06))
	button.button_up.connect(func() -> void:
		button.create_tween().tween_property(button, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE))


## Variantes : &"Secondary" (filet), &"Primary" (peinture rouge), &"Gold" (cire : ce qui s'achète),
## &"Ghost" (sans cadre), &"Entry" (ligne de menu, en grand et alignée à gauche).
static func make_button(text: String, min_width: float = 380.0, variant: StringName = &"Secondary") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variant
	b.custom_minimum_size = Vector2(min_width, 54.0)
	b.focus_mode = Control.FOCUS_ALL
	add_press_feedback(b)
	return b


## Bouton avec icône dessinée (et texte facultatif). Le contenu suit l'état du bouton.
static func icon_button(icon: StringName, text: String, min_width: float = 0.0, variant: StringName = &"Secondary",
		icon_size: int = 20, font_size: int = 22) -> IconButton:
	var b := IconButton.new()
	b.theme_type_variation = variant
	b.custom_minimum_size = Vector2(min_width, 54.0)
	b.focus_mode = Control.FOCUS_ALL
	b.setup(icon, text, icon_size, font_size)
	add_press_feedback(b)
	return b


# --- Thème ------------------------------------------------------------------------

static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font(&"regular")
	t.default_font_size = 21
	t.set_stylebox("panel", "PanelContainer", page_box())
	t.set_color("font_color", "Label", ink())

	var none := Color(0, 0, 0, 0)
	_button_styles(t, "Button", [ink(0.035), ink(0.11), ink(0.17)], [ink(0.38), ink(0.75), ink(0.75)], ink())
	for v: String in ["Secondary", "Primary", "Gold", "Ghost", "Entry"]:
		t.set_type_variation(v, "Button")
	_button_styles(t, "Secondary", [ink(0.035), ink(0.11), ink(0.17)], [ink(0.38), ink(0.75), ink(0.75)], ink())
	var red: Color = ember_fill()
	_button_styles(t, "Primary", [red, red.lightened(0.09), red.darkened(0.15)], [Color(ember(), 0.7), ember(), ember()], ink())
	_button_styles(t, "Gold", [Color(wax(), 0.09), Color(wax(), 0.22), Color(wax(), 0.3)], [Color(wax(), 0.65), wax(), wax()], wax())
	_button_styles(t, "Ghost", [none, ink(0.07), ink(0.12)], [none, none, none], ink(0.8))
	_entry_styles(t)

	# Cases à cocher (options) : une croix à la peinture dans un carré.
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "CheckButton", ink())
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(s, "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("focus", "CheckButton", _focus_box())
	for s: String in ["checked", "checked_mirrored"]:
		t.set_icon(s, "CheckButton", _check_texture(true))
	for s: String in ["unchecked", "unchecked_mirrored"]:
		t.set_icon(s, "CheckButton", _check_texture(false))

	# Curseurs : un filet, un trait de cire, un petit losange à saisir.
	t.set_stylebox("slider", "HSlider", _thin_box(ink(0.35), 1.0))
	t.set_stylebox("grabber_area", "HSlider", _thin_box(Color(wax(), 0.85), 1.5))
	t.set_stylebox("grabber_area_highlight", "HSlider", _thin_box(wax(), 1.5))
	t.set_icon("grabber", "HSlider", _knob_texture(ink()))
	t.set_icon("grabber_highlight", "HSlider", _knob_texture(wax()))
	t.set_stylebox("focus", "HSlider", _focus_box())

	# Barres de défilement fines.
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 3
	track.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", _thin_box(ink(0.3), 3.0))
	t.set_stylebox("grabber_highlight", "VScrollBar", _thin_box(ink(0.55), 3.0))
	t.set_stylebox("grabber_pressed", "VScrollBar", _thin_box(wax(), 3.0))

	t.set_color("font_color", "TooltipLabel", ink())
	t.set_stylebox("panel", "TooltipPanel", WornBox.make(paper(), ink(0.45), 14.0, 8.0))
	t.set_font_size("font_size", "TooltipLabel", 19)
	_theme = t
	return t


## `fills` et `lines` : repos, survol, appui.
static func _button_styles(t: Theme, type: String, fills: Array, lines: Array, text: Color) -> void:
	var states: Array = [["normal"], ["hover"], ["pressed", "hover_pressed"]]
	for i in 3:
		var b := WornBox.make(fills[i], lines[i], 20.0, 8.0)
		b.cross = 3.0
		for s: String in states[i]:
			t.set_stylebox(s, type, b)
	t.set_stylebox("disabled", type, WornBox.make(Color(0, 0, 0, 0), ink(0.14), 20.0, 8.0))
	t.set_stylebox("focus", type, _focus_box())
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, type, text)
	t.set_color("font_disabled_color", type, ink(0.42))
	t.set_font("font", type, font(&"bold"))
	t.set_font_size("font_size", type, 22)


## Entrée de menu : le texte seul ; un trait rouge à gauche et la cire quand elle est choisie.
static func _entry_styles(t: Theme) -> void:
	var rest := WornBox.make(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 22.0, 2.0)
	var on := WornBox.make(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 22.0, 2.0)
	on.tick = ember()
	for s: String in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		t.set_stylebox(s, "Entry", rest)
	t.set_stylebox("focus", "Entry", on)
	t.set_color("font_color", "Entry", ink(0.88))
	t.set_color("font_hover_color", "Entry", ink())
	for c: String in ["font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Entry", wax())
	t.set_color("font_disabled_color", "Entry", ink(0.36))
	t.set_font("font", "Entry", font(&"title"))
	t.set_font_size("font_size", "Entry", 38)


## Choix au clavier ou à la manette : quatre marques d'angle à la cire, distinctes du survol.
static func _focus_box() -> WornBox:
	var b := WornBox.new()
	b.corners = wax()
	return b


static func focus_box() -> WornBox:
	return _focus_box()


static func _thin_box(color: Color, half: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_content_margin_all(half)
	return b


# --- Textures générées ---------------------------------------------------------

## Tache sombre et ovale aux bords fondus, étirée sous les textes du jeu.
static func _wash_texture() -> ImageTexture:
	if _wash == null:
		var s: int = 64
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in s:
			for x in s:
				var p := Vector2(absf(x + 0.5 - s * 0.5), absf(y + 0.5 - s * 0.5))
				var d: float = p.length() / (s * 0.5)
				img.set_pixel(x, y, Color(1, 1, 1, pow(maxf(1.0 - d * d, 0.0), 2.0)))
		_wash = ImageTexture.create_from_image(img)
	return _wash


## Case de 36 px : carré à l'encre, croix à la peinture si elle est cochée.
static func _check_texture(on: bool) -> ImageTexture:
	var s: int = 36
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var p := Vector2(x + 0.5, y + 0.5)
			var q: Vector2 = (p - Vector2.ONE * s * 0.5).abs()
			var edge: float = absf(maxf(q.x, q.y) - 12.0)
			var c := Color(ink(), 0.7 * clampf(1.4 - edge, 0.0, 1.0))
			if maxf(q.x, q.y) < 12.0:
				c = c.blend(Color(shade(), 0.35 * (1.0 - c.a)))
			if on:
				var d: float = minf(_sd_segment(p, Vector2(9.5, 10.5), Vector2(27.0, 26.0)), _sd_segment(p, Vector2(27.5, 8.5), Vector2(10.0, 27.5)))
				c = c.blend(Color(ember(), clampf(2.6 - d, 0.0, 1.0)))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _knob_texture(col: Color) -> ImageTexture:
	var s: int = 24
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d: float = absf(x + 0.5 - s * 0.5) + absf(y + 0.5 - s * 0.5)
			var c := Color(paper(), clampf(11.5 - d, 0.0, 1.0))
			img.set_pixel(x, y, c.blend(Color(col, clampf(9.0 - d, 0.0, 1.0))))
	return ImageTexture.create_from_image(img)


static func _sd_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
