class_name UITheme
extends RefCounted
## Thème d'interface unique, construit à partir de la palette : panneaux crème mats,
## coins arrondis, ombre douce, police ronde et lisible.

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var pal: Palette = Palette.get_default()
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Nunito", "Quicksand", "Segoe UI Rounded", "Arial Rounded MT Bold", "Segoe UI", "Sans-Serif"])
	font.font_weight = 600
	t.default_font = font
	t.default_font_size = 26

	t.set_stylebox("panel", "PanelContainer", box(pal.panel, 26, 0.16, 28))
	t.set_stylebox("normal", "Button", box(pal.panel.darkened(0.04), 18, 0.1, 14))
	t.set_stylebox("hover", "Button", box(pal.panel.lerp(pal.accent, 0.28), 18, 0.14, 14))
	t.set_stylebox("pressed", "Button", box(pal.accent, 18, 0.06, 14))
	t.set_stylebox("hover_pressed", "Button", box(pal.accent, 18, 0.06, 14))
	t.set_stylebox("disabled", "Button", box(pal.panel.darkened(0.07), 18, 0.0, 14))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(18)
	focus.set_border_width_all(3)
	focus.border_color = pal.accent
	t.set_stylebox("focus", "Button", focus)
	for c: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", pal.text)
	t.set_color("font_pressed_color", "Button", pal.panel)
	t.set_color("font_disabled_color", "Button", Color(pal.text, 0.38))
	t.set_color("font_color", "Label", pal.text)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "CheckButton", pal.text)
	t.set_stylebox("normal", "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("hover", "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("pressed", "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("hover_pressed", "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("focus", "CheckButton", StyleBoxEmpty.new())
	t.set_color("font_color", "TooltipLabel", pal.text)
	t.set_stylebox("panel", "TooltipPanel", box(pal.panel, 12, 0.14, 10))
	_theme = t
	return t


static func box(bg: Color, radius: int, shadow_alpha: float, margin: float) -> StyleBoxFlat:
	var pal: Palette = Palette.get_default()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 6
	sb.set_content_margin_all(margin)
	if shadow_alpha > 0.0:
		sb.shadow_color = Color(pal.text, shadow_alpha)
		sb.shadow_size = 12
		sb.shadow_offset = Vector2(0.0, 5.0)
	return sb


## Bouton qui s'écrase puis rebondit quand on clique.
static func add_press_feedback(button: BaseButton) -> void:
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.button_down.connect(func() -> void:
		button.create_tween().tween_property(button, "scale", Vector2(0.95, 0.92), 0.08))
	button.button_up.connect(func() -> void:
		button.create_tween().tween_property(button, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


static func make_button(text: String, min_width: float = 380.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 64.0)
	b.focus_mode = Control.FOCUS_ALL
	add_press_feedback(b)
	return b


static func make_label(text: String, size: int, alpha: float = 1.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if alpha < 1.0:
		l.add_theme_color_override("font_color", Color(Palette.get_default().text, alpha))
	return l
