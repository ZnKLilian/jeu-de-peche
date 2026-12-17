class_name UITheme
extends RefCounted
## Système visuel de l'interface : couleurs, typographie, panneaux, boutons à relief, touches dessinées.
## Style « carnet de pêche nocturne » : panneaux couleur encre, texte couleur d'os, ombres presque noires,
## corail pour l'action principale, or pour l'argent, eau pour les informations.
## Tout est construit ici, à partir de la palette (`ui_paper`, `ui_ink`, `ui_shade`).
## Les couleurs vives écrites sur les panneaux passent par `deep` : éclaircies pour rester lisibles sur le fond sombre.

static var _theme: Theme
static var _fonts: Dictionary = {}

const RADIUS: int = 18
## Police embarquée, prioritaire si elle est présente (sinon polices du système).
const BUNDLED_FONT: String = "res://assets/fonts/Nunito.ttf"


# --- Couleurs -----------------------------------------------------------------

static func ink(alpha: float = 1.0) -> Color:
	return Color(Palette.get_default().ui_ink, alpha)


static func paper() -> Color:
	return Palette.get_default().ui_paper


## Panneau un peu plus clair : cartes posées sur un panneau.
static func paper2() -> Color:
	return paper().lerp(ink(), 0.05)


## Creux : puits, pistes de jauges, fonds de segments (plus clairs que le panneau, pour qu'on les voie).
static func paper3() -> Color:
	return paper().lerp(ink(), 0.1)


## Ombres portées et texte posé sur les boutons clairs (or) : presque noir.
static func shade(alpha: float = 1.0) -> Color:
	return Color(Palette.get_default().ui_shade, alpha)


## Couleur vive écrite sur un panneau (titres, montants, icônes) : éclaircie de `amount` pour ressortir sur l'encre.
static func deep(c: Color, amount: float = 0.2) -> Color:
	return c.lightened(amount * 0.8)


static func line() -> Color:
	return ink(0.11)


static func coral() -> Color:
	return Palette.get_default().accent


static func teal() -> Color:
	return Color("#3E8A9C")


static func gold() -> Color:
	return Color("#E3B23C")


## Or lisible sur les panneaux (montants, récompenses).
static func gold_ink() -> Color:
	return gold().lightened(0.08)


static func leaf() -> Color:
	return Color("#5E9A4C")


## Nacre des perles (monnaie du village) ; `pearl_ink` pour les montants écrits sur le papier.
static func pearl() -> Color:
	var pal: Palette = Palette.get_default()
	return pal.panel.lerp(pal.flower_violet, 0.35).darkened(0.04)


static func pearl_ink() -> Color:
	return Palette.get_default().flower_violet.lightened(0.25)


# --- Typographie -----------------------------------------------------------------

## « regular » (texte), « bold » (titres de cartes, valeurs), « black » (grands titres, montants).
static func font(weight: StringName = &"regular") -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var w: int = {&"regular": 560, &"bold": 720, &"black": 860, &"eyebrow": 800}.get(weight, 560)
	var f: Font
	if ResourceLoader.exists(BUNDLED_FONT):
		# Police variable : une seule variation par graisse (les variations imbriquées perdent l'axe « wght »).
		var v := FontVariation.new()
		v.base_font = load(BUNDLED_FONT)
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
		if weight == &"eyebrow":
			v.spacing_glyph = 2
		_fonts[weight] = v
		return v
	else:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Nunito", "Segoe UI Variable Display", "Segoe UI Variable", "Segoe UI",
			"Sans-Serif"])
		sf.font_weight = w
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.hinting = TextServer.HINTING_LIGHT
		f = sf
	if weight == &"eyebrow":
		var e := FontVariation.new()
		e.base_font = font(&"bold")
		e.spacing_glyph = 2
		f = e
	_fonts[weight] = f
	return f


static func make_label(text: String, size: int, alpha: float = 1.0, weight: StringName = &"regular") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if weight != &"regular":
		l.add_theme_font_override("font", font(weight))
	if alpha < 1.0:
		l.add_theme_color_override("font_color", ink(alpha))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Petit titre en capitales espacées, au-dessus d'un bloc (« OBJECTIFS », « PAR RARETÉ »…).
static func eyebrow(text: String, color: Color = Color(0, 0, 0, 0), size: int = 14) -> Label:
	var l := make_label(text.to_upper(), size, 1.0, &"eyebrow")
	l.add_theme_color_override("font_color", color if color.a > 0.0 else ink(0.64))  # lisible sur les fonds sombres
	return l


static func title(text: String, size: int = 40) -> Label:
	return make_label(text, size, 1.0, &"black")


# --- Boîtes ------------------------------------------------------------------

static func box(bg: Color, radius: int, shadow_alpha: float, margin: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 8
	sb.anti_aliasing_size = 0.8
	sb.set_content_margin_all(margin)
	if shadow_alpha > 0.0:
		sb.shadow_color = shade(shadow_alpha)
		sb.shadow_size = 16
		sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


## Panneau principal : papier, liseré discret, ombre douce.
static func panel_box(margin: float = 28.0, radius: int = 26) -> StyleBoxFlat:
	var sb := box(paper(), radius, 0.0, margin)
	sb.set_border_width_all(2)
	sb.border_color = paper().lerp(ink(), 0.12)
	sb.shadow_color = shade(0.55)
	sb.shadow_size = 26
	sb.shadow_offset = Vector2(0.0, 10.0)
	return sb


## Pastille de HUD posée sur le décor : plus légère qu'un panneau.
static func hud_box(margin: float = 14.0, radius: int = 22) -> StyleBoxFlat:
	var sb := box(Color(paper(), 0.96), radius, 0.0, margin)
	sb.set_border_width_all(2)
	sb.border_color = ink(0.1)
	sb.shadow_color = shade(0.45)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0.0, 5.0)
	return sb


## Carte posée dans un panneau.
static func card_box(margin: float = 14.0, bg: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	return box(bg if bg.a > 0.0 else paper2(), 16, 0.0, margin)


## Pastille (étiquette) aux bords entièrement arrondis.
static func pill_box(bg: Color, h_margin: float = 12.0, v_margin: float = 4.0) -> StyleBoxFlat:
	var sb := box(bg, 999, 0.0, v_margin)
	sb.content_margin_left = h_margin
	sb.content_margin_right = h_margin
	return sb


## Bouton à relief : une lèvre plus sombre en bas, qui disparaît quand on appuie (le bouton s'enfonce).
static func lip_box(face: Color, lip: Color, pressed: bool, radius: int = RADIUS, depth: int = 5) -> StyleBoxFlat:
	var sb := box(face, radius, 0.0, 12.0)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.border_color = lip
	if pressed:
		sb.border_width_bottom = 1
		sb.expand_margin_top = -float(depth - 1)
		sb.content_margin_top = 12.0 + depth - 1
		sb.content_margin_bottom = 11.0
	else:
		sb.border_width_bottom = depth
		sb.content_margin_bottom = 12.0 + depth
	return sb


static func pill(text: String, bg: Color, fg: Color, size: int = 15, weight: StringName = &"bold") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pill_box(bg))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := make_label(text, size, 1.0, weight)
	l.add_theme_color_override("font_color", fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Pastille avec icône dessinée devant le texte.
static func icon_pill(icon: StringName, text: String, bg: Color, fg: Color, size: int = 15) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pill_box(bg, 10.0, 4.0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	row.add_child(UIIcon.make(icon, size + 3, fg))
	var l := make_label(text, size, 1.0, &"bold")
	l.add_theme_color_override("font_color", fg)
	row.add_child(l)
	return p


## Touche de clavier dessinée (« E », « Tab », « Échap »…).
static func keycap(text: String, size: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(paper(), 8, 0.0, 3.0)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_bottom = 6
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.border_color = ink(0.75)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(size * 1.7, 0.0)
	var l := make_label(text, size, 1.0, &"black")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Séparateur horizontal fin.
static func divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = line()
	r.custom_minimum_size = Vector2(0.0, 2.0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# --- Boutons ---------------------------------------------------------------------

## Bouton qui s'écrase puis rebondit quand on clique.
static func add_press_feedback(button: BaseButton) -> void:
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.button_down.connect(func() -> void:
		button.create_tween().tween_property(button, "scale", Vector2(0.97, 0.95), 0.07))
	button.button_up.connect(func() -> void:
		button.create_tween().tween_property(button, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## Variantes : &"Secondary" (par défaut), &"Primary" (corail), &"Ghost" (discret), &"Gold".
static func make_button(text: String, min_width: float = 380.0, variant: StringName = &"Secondary") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variant
	b.custom_minimum_size = Vector2(min_width, 60.0)
	b.focus_mode = Control.FOCUS_ALL
	add_press_feedback(b)
	return b


## Bouton avec icône dessinée (et texte facultatif). Le contenu suit l'état du bouton.
static func icon_button(icon: StringName, text: String, min_width: float = 0.0, variant: StringName = &"Secondary",
		icon_size: int = 24, font_size: int = 22) -> IconButton:
	var b := IconButton.new()
	b.theme_type_variation = variant
	b.custom_minimum_size = Vector2(min_width, 58.0)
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
	t.default_font_size = 24

	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_color("font_color", "Label", ink())

	# Boutons : secondaire (papier), principal (corail), discret, doré.
	_button_styles(t, "Button", paper2(), paper().darkened(0.5), ink())
	t.set_type_variation("Secondary", "Button")
	_button_styles(t, "Secondary", paper2(), paper().darkened(0.5), ink())
	# Même bouton, plus clair : pour ressortir sur une carte, qui a déjà la teinte du bouton secondaire.
	t.set_type_variation("Light", "Button")
	_button_styles(t, "Light", paper().lerp(ink(), 0.16), paper().darkened(0.5), ink())
	t.set_type_variation("Primary", "Button")
	_button_styles(t, "Primary", coral(), coral().darkened(0.25), Color.WHITE)
	t.set_type_variation("Gold", "Button")
	_button_styles(t, "Gold", gold(), gold().darkened(0.3), shade())
	t.set_type_variation("Ghost", "Button")
	var ghost := box(Color(0, 0, 0, 0), RADIUS, 0.0, 12.0)
	ghost.content_margin_left = 18
	ghost.content_margin_right = 18
	var ghost_hover := box(ink(0.06), RADIUS, 0.0, 12.0)
	ghost_hover.content_margin_left = 18
	ghost_hover.content_margin_right = 18
	for s: String in ["normal", "disabled"]:
		t.set_stylebox(s, "Ghost", ghost)
	for s: String in ["hover", "pressed", "hover_pressed"]:
		t.set_stylebox(s, "Ghost", ghost_hover)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Ghost", ink(0.75))
	t.set_color("font_disabled_color", "Ghost", ink(0.3))
	# Segments (choix exclusifs : ×1, ×10…) : creux, le segment choisi ressort.
	t.set_type_variation("Segment", "Button")
	var seg := box(Color(0, 0, 0, 0), 12, 0.0, 8.0)
	var seg_hover := box(ink(0.05), 12, 0.0, 8.0)
	var seg_on := box(paper().lerp(ink(), 0.16), 12, 0.0, 8.0)
	seg_on.shadow_color = shade(0.4)
	seg_on.shadow_size = 6
	seg_on.shadow_offset = Vector2(0.0, 2.0)
	t.set_stylebox("normal", "Segment", seg)
	t.set_stylebox("hover", "Segment", seg_hover)
	t.set_stylebox("pressed", "Segment", seg_on)
	t.set_stylebox("hover_pressed", "Segment", seg_on)
	t.set_stylebox("disabled", "Segment", seg)
	t.set_stylebox("focus", "Segment", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(c, "Segment", ink(0.55))
	t.set_color("font_pressed_color", "Segment", ink())
	t.set_color("font_hover_pressed_color", "Segment", ink())
	t.set_font("font", "Segment", font(&"bold"))
	t.set_font_size("font_size", "Segment", 18)
	for v: String in ["Button", "Secondary", "Light", "Primary", "Gold"]:
		t.set_font("font", v, font(&"bold"))
	# Focus clavier : halo eau autour du bouton, distinct d'un état d'erreur.
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(RADIUS + 4)
	focus.set_border_width_all(3)
	focus.border_color = Color(teal(), 0.85)
	focus.set_expand_margin_all(5.0)
	for v: String in ["Button", "Secondary", "Light", "Primary", "Gold", "Ghost"]:
		t.set_stylebox("focus", v, focus)

	# Interrupteurs (options).
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "CheckButton", ink())
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		t.set_stylebox(s, "CheckButton", StyleBoxEmpty.new())
	t.set_icon("checked", "CheckButton", _switch_texture(true))
	t.set_icon("unchecked", "CheckButton", _switch_texture(false))
	t.set_icon("checked_mirrored", "CheckButton", _switch_texture(true))
	t.set_icon("unchecked_mirrored", "CheckButton", _switch_texture(false))

	# Curseur (sensibilité).
	var track := box(paper3(), 999, 0.0, 0.0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", track)
	var fill := box(teal(), 999, 0.0, 0.0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _knob_texture()
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", knob)

	# Barres de progression.
	t.set_stylebox("background", "ProgressBar", box(paper3(), 999, 0.0, 0.0))
	t.set_stylebox("fill", "ProgressBar", box(teal(), 999, 0.0, 0.0))

	# Barres de défilement fines.
	var sb_track := StyleBoxEmpty.new()
	sb_track.content_margin_left = 4
	sb_track.content_margin_right = 4
	t.set_stylebox("scroll", "VScrollBar", sb_track)
	t.set_stylebox("grabber", "VScrollBar", box(ink(0.18), 999, 0.0, 4.0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(ink(0.3), 999, 0.0, 4.0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ink(0.4), 999, 0.0, 4.0))

	t.set_color("font_color", "TooltipLabel", paper())
	t.set_stylebox("panel", "TooltipPanel", box(ink(0.94), 10, 0.0, 10.0))
	t.set_font_size("font_size", "TooltipLabel", 18)
	_theme = t
	return t


static func _button_styles(t: Theme, type: String, face: Color, lip: Color, text: Color) -> void:
	t.set_stylebox("normal", type, lip_box(face, lip, false))
	t.set_stylebox("hover", type, lip_box(face.lightened(0.06) if face.get_luminance() < 0.8 else face.darkened(0.03), lip, false))
	t.set_stylebox("pressed", type, lip_box(face.darkened(0.04), lip, true))
	t.set_stylebox("hover_pressed", type, lip_box(face.darkened(0.04), lip, true))
	var dis := lip_box(paper3(), paper().darkened(0.45), false)
	t.set_stylebox("disabled", type, dis)
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, type, text)
	t.set_color("font_disabled_color", type, ink(0.35))
	t.set_font_size("font_size", type, 22)


# --- Textures générées ---------------------------------------------------------

## Interrupteur arrondi (anticrénelé) : 64 × 36 px.
static func _switch_texture(on: bool) -> ImageTexture:
	var w: int = 64
	var h: int = 36
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg: Color = teal() if on else paper().lerp(ink(), 0.22)
	var knob_x: float = w - h * 0.5 if on else h * 0.5
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var d_track: float = _sd_capsule(p, Vector2(h * 0.5, h * 0.5), Vector2(w - h * 0.5, h * 0.5), h * 0.5 - 1.0)
			var d_knob: float = p.distance_to(Vector2(knob_x, h * 0.5)) - (h * 0.5 - 4.5)
			var c := Color(bg, clampf(0.5 - d_track, 0.0, 1.0))
			var k: float = clampf(0.5 - d_knob, 0.0, 1.0)
			c = c.blend(Color(1, 1, 1, k))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _knob_texture() -> ImageTexture:
	var s: int = 30
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(s * 0.5, s * 0.5))
			var outer := Color(teal(), clampf(s * 0.5 - 1.0 - d + 0.5, 0.0, 1.0))
			var inner: float = clampf(s * 0.5 - 6.0 - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, outer.blend(Color(1, 1, 1, inner)))
	return ImageTexture.create_from_image(img)


static func _sd_capsule(p: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	var pa: Vector2 = p - a
	var ba: Vector2 = b - a
	var hh: float = clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * hh).length() - r
