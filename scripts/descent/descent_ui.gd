class_name DescentUI
extends Control
## Affichage de la descente et de la remontée : la jauge des zones à gauche, les cinq chances en bas, l'œil de la
## frénésie, et les grands titres. Tout est écrit à même l'eau, comme le reste de l'interface (UITheme).

var map: DescentMap
var level: int = 0
## Plus profond jamais atteint (paliers), et palier du boss quand il attend (0 : aucun).
var best: int = 0
var lair: int = 0
var streak: int = 0
## Ce qu'il reste de frénésie (0 à 1).
var frenzy: float = 0.0
var chances: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0]
var choosing: bool = false
var haul_rank: int = -1              ## rang franchi pendant la remontée (-1 : pas de remontée)

var _shown: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0]
var _depth: float = 0.0
var _time: float = 0.0
var _pop: Label
var _over: Label
var _big: Label
var _count_top: Label
var _count: Label
var _keys: HBoxContainer
var _flash: ColorRect
## Effets plein écran (shaders/screen_shock.gdshader), et leurs forces du moment, qui retombent seules.
var _post: ColorRect
var _post_mat: ShaderMaterial
var _slam: Label
var _wave: float = 1.0
var _wave_time: float = 0.6
var _push: float = 0.0
var _veil: Color = Color(0, 0, 0, 0)
var _hush: float = 0.0
## Tension : bords sombres, franges et traits de vitesse (0 à 1).
var strain: float = 0.0
var _strain: float = 0.0


## Couleur de chaque issue, dans l'ordre de DescentRules.Outcome.
static func outcome_color(k: int) -> Color:
	return [UITheme.water(), UITheme.wax(), UITheme.ink(0.62), UITheme.lichen(), UITheme.ember()][k]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ColorRect.new()
	_post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = preload("res://shaders/screen_shock.gdshader")
	_post.material = _post_mat
	_post.visible = false
	_post.show_behind_parent = true  # l'image se déforme, jamais les chiffres
	add_child(_post)
	_slam = _label(230, Control.PRESET_CENTER, Vector2.ZERO)
	_pop = _label(52, Control.PRESET_CENTER, Vector2(0.0, 66.0))
	_over = _label(24, Control.PRESET_CENTER_TOP, Vector2(0.0, 132.0))
	_big = _label(84, Control.PRESET_CENTER_TOP, Vector2(0.0, 150.0))
	_count_top = _label(24, Control.PRESET_CENTER_TOP, Vector2(0.0, 40.0))
	_count = _label(64, Control.PRESET_CENTER_TOP, Vector2(0.0, 62.0))
	_keys = Sheet.key_hints([["Clic", "descendre"], ["E", "remonter"]])
	for i in [1, 3]:
		UITheme.on_night(_keys.get_child(i) as Label).add_theme_color_override("font_color", UITheme.ink(0.85))
	add_child(_keys)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(UITheme.ink(), 0.0)
	add_child(_flash)


func _label(font_size: int, preset: Control.LayoutPreset, at: Vector2) -> Label:
	var l: Label = UITheme.make_label("", font_size, 1.0, &"title")
	l.set_anchors_preset(preset)
	l.set_meta(&"at", at)
	l.set_meta(&"low", preset == Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", int(font_size * 0.2))
	l.add_theme_color_override("font_outline_color", UITheme.shade(0.85))
	l.modulate.a = 0.0
	add_child(l)
	return l


func _show(l: Label, text: String, color: Color, from: float, hold: float, fade: float = 0.35) -> void:
	UITheme.set_title(l, text)
	l.add_theme_color_override("font_color", color)
	_place(l)
	l.scale = Vector2.ONE * from
	l.modulate.a = 1.0
	if l.has_meta(&"tween") and (l.get_meta(&"tween") as Tween).is_valid():
		(l.get_meta(&"tween") as Tween).kill()
	var tw: Tween = l.create_tween()
	l.set_meta(&"tween", tw)
	tw.tween_property(l, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if hold > 0.0:
		tw.tween_interval(hold)
		tw.tween_property(l, "modulate:a", 0.0, fade)


## Centre un titre à sa hauteur ; pendant la remontée, le nom de la force passe en bas de l'écran.
func _place(l: Label) -> void:
	l.reset_size()
	l.pivot_offset = l.size * 0.5
	var y: float = (l.get_meta(&"at") as Vector2).y
	if bool(l.get_meta(&"low")):
		y += size.y * 0.5
	elif haul_rank >= 0 and l in [_over, _big]:
		y += size.y - 330.0
	l.position = Vector2((size.x - l.size.x) * 0.5, y)


func pop(text: String, color: Color, scale_from: float = 1.7) -> void:
	_show(_pop, text, color, scale_from, 0.35, 0.25)


## Petit surtitre et grand titre coloré.
func title(over: String, text: String, color: Color, hold: float = 1.1) -> void:
	_show(_over, over, UITheme.ink(), 1.0, hold)
	_show(_big, text, color, 2.1, hold)


func count(over: String, text: String, color: Color, bump: bool) -> void:
	_count_top.text = over
	_count_top.modulate.a = 1.0
	_count_top.add_theme_color_override("font_color", UITheme.ink())
	_place(_count_top)
	if bump:
		_show(_count, text, color, 1.45, 0.0)
	else:
		UITheme.set_title(_count, text)
		_count.add_theme_color_override("font_color", color)
		_count.modulate.a = 1.0
		_place(_count)


# --- Effets plein écran ----------------------------------------------------------------------

## Onde qui déforme l'image depuis `at` (0 à 1 en largeur et hauteur), teintée de `color`.
func shock(at: Vector2, force: float, color: Color, time: float) -> void:
	if GameOptions.reduce_flashes:
		force *= 0.25
	_post_mat.set_shader_parameter(&"center", at)
	_wave = 0.0
	_wave_time = time
	_push = force
	_veil = Color(color, _veil.a)


## La brume prend la couleur d'un œil, puis s'éclaircit.
func haze(color: Color, amount: float, time: float) -> void:
	_veil = Color(color, amount * (0.5 if GameOptions.reduce_flashes else 1.0))
	create_tween().tween_method(func(a: float) -> void: _veil.a = a, _veil.a, 0.0, time)


## L'image se vide de sa couleur, comme un souffle retenu.
func hush(amount: float, time: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "_hush", amount, time * 0.35)
	tw.tween_property(self, "_hush", 0.0, time * 0.65)


## Un nombre immense tombe au milieu de l'écran, puis file rejoindre le compteur.
func slam(text: String, color: Color, big: float) -> void:
	UITheme.set_title(_slam, text)
	_slam.add_theme_font_override("font", UITheme.font(&"black"))
	_slam.add_theme_color_override("font_color", color.lightened(0.2))
	_slam.reset_size()
	_slam.pivot_offset = _slam.size * 0.5
	var middle: Vector2 = Vector2(size.x * 0.5, size.y * 0.46) - _slam.size * 0.5
	_slam.position = middle
	_slam.modulate.a = 0.0
	_slam.scale = Vector2.ONE * big * 2.6
	_slam.rotation = -0.05
	if _slam.has_meta(&"tween") and (_slam.get_meta(&"tween") as Tween).is_valid():
		(_slam.get_meta(&"tween") as Tween).kill()
	var tw: Tween = _slam.create_tween()
	_slam.set_meta(&"tween", tw)
	tw.tween_property(_slam, "scale", Vector2.ONE * big, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_slam, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(_slam, "rotation", 0.0, 0.16)
	tw.tween_property(_slam, "scale", Vector2.ONE * big * 1.06, 0.38)
	tw.tween_property(_slam, "position", Vector2(size.x * 0.5, 96.0) - _slam.size * 0.5, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_slam, "scale", Vector2.ONE * 0.22, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_slam, "modulate:a", 0.0, 0.10).set_delay(0.18)


func _drive_post(delta: float) -> void:
	_wave = minf(_wave + delta / _wave_time, 1.0)
	_strain = lerpf(_strain, strain, 1.0 - exp(-3.0 * delta))
	var calm: float = 0.35 if GameOptions.reduce_flashes else 1.0
	var on: bool = _wave < 1.0 or _veil.a > 0.004 or _hush > 0.004 or _strain > 0.01
	_post.visible = on
	if not on:
		return
	_post_mat.set_shader_parameter(&"wave", _wave)
	_post_mat.set_shader_parameter(&"push", _push)
	_post_mat.set_shader_parameter(&"fringe", (_push * (1.0 - _wave) * 0.9 + _strain * 0.10) * calm)
	_post_mat.set_shader_parameter(&"veil", _veil)
	_post_mat.set_shader_parameter(&"gray", _hush)
	_post_mat.set_shader_parameter(&"vignette", 0.18 * _hush + 0.42 * _strain)
	_post_mat.set_shader_parameter(&"streaks", clampf(_push - 0.9, 0.0, 1.0) * (1.0 - _wave) * calm)


## Fin de la descente : plus rien à l'écran.
func clear_effects() -> void:
	_wave = 1.0
	_veil.a = 0.0
	_hush = 0.0
	strain = 0.0
	_strain = 0.0


func hide_count() -> void:
	_count.modulate.a = 0.0
	_count_top.modulate.a = 0.0


func flash(color: Color, amount: float, time: float) -> void:
	amount = minf(amount, 0.42)  # un voile bref : l'image reste lisible dessous
	if GameOptions.reduce_flashes:
		amount *= 0.25
	_flash.color = Color(color, amount)
	_flash.create_tween().tween_property(_flash, "color:a", 0.0, time)


## Écran entièrement couvert (on passe de l'eau à la surface dessous), puis découvert.
func cover(color: Color, time: float) -> void:
	_flash.color = Color(color, 0.0)
	var tw: Tween = _flash.create_tween()
	tw.tween_property(_flash, "color:a", 1.0, time)
	await tw.finished


## 12345 → « 12 345 ».
static func spaced(n: int) -> String:
	var s: String = str(n)
	var out: String = ""
	for i in s.length():
		out += s[i] + (" " if (s.length() - i) % 3 == 1 and i < s.length() - 1 else "")
	return out


func _process(delta: float) -> void:
	_time += delta
	_depth = lerpf(_depth, float(level), 1.0 - exp(-8.0 * delta))
	if not visible:
		return
	_drive_post(delta)
	for k in 5:
		_shown[k] = lerpf(_shown[k], chances[k], 1.0 - exp(-10.0 * delta))
	_keys.visible = choosing
	_keys.reset_size()
	_keys.position = Vector2((size.x - _keys.size.x) * 0.5, size.y - 52.0)
	queue_redraw()


func _draw() -> void:
	if haul_rank >= 0:
		_draw_ranks()
	if choosing:
		_draw_gauge()
		_draw_odds()
		_draw_eye()
	if frenzy > 0.0:
		var a: float = 0.32 + (0.0 if GameOptions.reduce_flashes else 0.1 * sin(_time * 14.0))
		for k in 10:   # bords de l'écran rougis
			var w: float = 14.0 * (10 - k)
			draw_rect(Rect2(Vector2.ZERO, size).grow(-w * 0.5), Color(UITheme.ember(), a * 0.11), false, w)


func _panel(r: Rect2) -> void:
	draw_style_box(UITheme.wash_box(), r)


## Colonne de gauche : les zones, la profondeur, le record et la tanière du boss.
func _draw_gauge() -> void:
	var n: int = map.layers.size()
	var row: float = minf(54.0, 500.0 / n)       # beaucoup de zones : elles se serrent
	var small: int = 20 if row > 45.0 else 17
	var r := Rect2(44.0, size.y * 0.5 - 190.0 - maxf(row * n - 378.0, 0.0) * 0.5, 280.0, 100.0 + row * n)
	_panel(r)
	var font: Font = UITheme.font(&"regular")
	var bold: Font = UITheme.font(&"bold")
	draw_string(UITheme.font(&"black"), r.position + Vector2(0.0, 40.0), "%d m" % roundi(_depth * DescentRules.METRES),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 42, UITheme.ink())
	if best > 0:
		draw_string(font, r.position + Vector2(122.0, 38.0), "record %d m" % (best * DescentRules.METRES), HORIZONTAL_ALIGNMENT_LEFT, -1,
			19, UITheme.ink(0.72))
	var x: float = r.position.x + 10.0
	var y0: float = r.position.y + 72.0
	var h: float = r.end.y - y0
	var last: float = float(map.bottom())
	var y_of := func(lv: float) -> float: return y0 + h * clampf(lv / last, 0.0, 1.0)
	draw_line(Vector2(x, y0), Vector2(x, y0 + h), UITheme.ink(0.35), 1.6, true)
	draw_line(Vector2(x, y0), Vector2(x, y_of.call(_depth)), UITheme.wax(), 4.0, true)
	for k in n:
		var top: float = y_of.call(float(map.start(k)))
		var here: bool = map.layer_index(level) == k
		var seen: bool = map.start(k) <= maxi(best, level)
		draw_line(Vector2(x - 6.0, top), Vector2(x + 6.0, top), UITheme.ink(0.7 if seen else 0.35), 1.6, true)
		draw_string(bold if here else font, Vector2(x + 24.0, top + h / last * map.layers[k].span * 0.5 + 6.0), map.layers[k].display_name if seen else "…",
			HORIZONTAL_ALIGNMENT_LEFT, -1, small + 3 if here else small, map.layers[k].tint if here else UITheme.ink(0.75 if seen else 0.45))
	if lair > 0:
		var ly: float = y_of.call(float(lair))
		draw_line(Vector2(x - 9.0, ly), Vector2(x + 200.0, ly), Color(UITheme.ember(), 0.8), 1.8, true)
		draw_string(bold, Vector2(x + 206.0, ly + 6.0), "%d m" % (lair * DescentRules.METRES), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.ember())
	var c := Vector2(x, y_of.call(_depth))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(8, 0), c + Vector2(0, 10), c + Vector2(-8, 0)]), UITheme.wax())


## Bandeau du bas : la part de chaque issue, la casse toujours à droite.
func _draw_odds() -> void:
	var w: float = 780.0
	var r := Rect2((size.x - w) * 0.5, size.y - 190.0, w, 116.0)
	_panel(r.grow_individual(24.0, 8.0, 24.0, 40.0))
	_panel(r.grow_individual(0.0, -20.0, 0.0, 0.0))  # doublé sous les chiffres : lisibles même sur du linge blanc
	var y: float = r.position.y + 14.0
	var x: float = r.position.x
	for k in 5:
		var part: float = w * _shown[k]
		if part > 2.0:
			var danger: bool = k == DescentRules.Outcome.BREAK and _shown[k] > 0.2 and not GameOptions.reduce_flashes
			var beat: float = 0.5 + 0.5 * sin(_time * 6.0) if danger else 0.0
			draw_rect(Rect2(x, y, maxf(part - 4.0, 1.0), 14.0), outcome_color(k).lightened(0.25 * beat))
		x += part
	for k in 5:
		var cx: float = r.position.x + w * (k + 0.5) / 5.0
		var dim: float = 1.0 if chances[k] > 0.004 else 0.45
		draw_string(UITheme.font(&"black"), Vector2(cx - 75.0, y + 48.0), "%d %%" % roundi(_shown[k] * 100.0), HORIZONTAL_ALIGNMENT_CENTER,
			150.0, 28, Color(outcome_color(k), dim))
		draw_string(UITheme.font(&"regular"), Vector2(cx - 75.0, y + 74.0), DescentRules.NAMES[k], HORIZONTAL_ALIGNMENT_CENTER, 150.0, 20,
			UITheme.ink(0.85 * dim))


## Au-dessus du bandeau : dix descentes ouvrent l'œil ; pendant la frénésie, il se referme avec le temps.
func _draw_eye() -> void:
	var c := Vector2(size.x * 0.5, size.y - 226.0)
	var fill: float = clampf(frenzy, 0.0, 1.0) if frenzy > 0.0 else float(streak) / DescentRules.FRENZY_AT
	var red: Color = UITheme.ember().lightened(0.15) if frenzy > 0.0 else UITheme.ember()
	for k in DescentRules.FRENZY_AT:
		var side: float = -1.0 if k < 5 else 1.0
		var i: int = 4 - k if k < 5 else k - 5
		var on: bool = (k if k >= 5 else 4 - i) < roundi(fill * 10.0)
		draw_circle(c + Vector2(side * (58.0 + i * 22.0), 0.0), 6.0, red if on else UITheme.ink(0.22), true, -1.0, true)
	var open: float = 3.0 + 17.0 * fill
	var pts := PackedVector2Array()
	for k in 25:
		var u: float = k / 24.0 * 2.0 - 1.0
		pts.append(c + Vector2(u * 36.0, -open * (1.0 - u * u)))
	for k in range(23, 0, -1):
		var u: float = k / 24.0 * 2.0 - 1.0
		pts.append(c + Vector2(u * 36.0, open * (1.0 - u * u)))
	draw_colored_polygon(pts, UITheme.shade().lerp(red.darkened(0.45), fill))
	draw_circle(c, minf(open * 0.85, 13.0), red, true, -1.0, true)
	draw_rect(Rect2(c - Vector2(2.0, minf(open * 0.75, 11.0)), Vector2(4.0, minf(open * 0.75, 11.0) * 2.0)), UITheme.shade())
	pts.append(pts[0])
	draw_polyline(pts, red.lightened(0.1), 2.5, true)


## Remontée : un losange par rang, allumé au passage.
func _draw_ranks() -> void:
	var n: int = Rarities.ORDER.size()
	for k in n:
		var c := Vector2(size.x * 0.5 + (k - (n - 1) * 0.5) * 36.0, 156.0)
		var on: bool = k <= haul_rank
		if k == n - 1:
			# Le dernier degré n'est pas un losange : quatre griffures.
			var ink: Color = UITheme.rarity(Rarities.ORDER[k]) if on else UITheme.ink(0.28)
			for j in 4:
				var x: float = (j - 1.5) * 5.0
				var h: float = (13.0 if on else 9.0) - absf(j - 1.5) * 2.0
				draw_line(c + Vector2(x + 1.5, -h), c + Vector2(x - 1.5, h), ink, 2.6, true)
			continue
		var r: float = (11.0 + 2.5 * sin(_time * 7.0)) if k == haul_rank else 8.0
		var pts := PackedVector2Array([c + Vector2(0.0, -r), c + Vector2(r, 0.0), c + Vector2(0.0, r), c + Vector2(-r, 0.0)])
		draw_colored_polygon(pts, UITheme.rarity(Rarities.ORDER[k]) if on else UITheme.shade(0.75))
		pts.append(pts[0])
		draw_polyline(pts, UITheme.ink(0.8 if on else 0.35), 1.5, true)
