class_name UIIcon
extends Control
## Icônes à l'encre, comme de petites gravures sur bois : une seule couleur, les détails taillés en creux
## (grille de 24 × 24). Aucune image externe : chaque icône est tracée ici et prend la couleur demandée.

var icon: StringName = &"coin"
var color: Color = Color.WHITE

var _k: float = 1.0
var _o: Vector2 = Vector2.ZERO


static func make(name: StringName, px: int = 24, col: Color = Color.WHITE) -> UIIcon:
	var i := UIIcon.new()
	i.icon = name
	i.color = col
	i.custom_minimum_size = Vector2(px, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


## Icône du symbole d'un rang de rareté (cercle, triangle, losange, étoile, couronne…).
static func rarity(id: StringName, px: int = 20, col: Color = Color(0, 0, 0, 0)) -> UIIcon:
	return make(StringName("r_" + String(id)), px, col if col.a > 0.0 else UITheme.rarity(id))


func set_icon(name: StringName, col: Color) -> void:
	icon = name
	color = col
	queue_redraw()


func _p(x: float, y: float) -> Vector2:
	return _o + Vector2(x, y) * _k


func _poly(pts: Array, col: Color) -> void:
	var arr := PackedVector2Array()
	for v: Vector2 in pts:
		arr.append(_p(v.x, v.y))
	draw_colored_polygon(arr, col)


func _line(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	draw_line(_p(a.x, a.y), _p(b.x, b.y), col, w * _k, true)
	draw_circle(_p(a.x, a.y), w * 0.5 * _k, col)
	draw_circle(_p(b.x, b.y), w * 0.5 * _k, col)


func _circle(c: Vector2, r: float, col: Color) -> void:
	draw_circle(_p(c.x, c.y), r * _k, col)


func _ring(c: Vector2, r: float, w: float, col: Color, from: float = 0.0, to: float = TAU) -> void:
	draw_arc(_p(c.x, c.y), r * _k, from, to, 32, col, w * _k, true)


func _rect(a: Vector2, b: Vector2, col: Color, radius: float = 0.0) -> void:
	if radius <= 0.0:
		draw_rect(Rect2(_p(a.x, a.y), (b - a) * _k), col)
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius * _k))
	sb.corner_detail = 6
	sb.anti_aliasing_size = 0.6
	draw_style_box(sb, Rect2(_p(a.x, a.y), (b - a) * _k))


func _star(c: Vector2, r_out: float, r_in: float, points: int, col: Color, rot: float = -PI * 0.5) -> void:
	var pts: Array = []
	for i in points * 2:
		var r: float = r_out if i % 2 == 0 else r_in
		var a: float = rot + PI * float(i) / float(points)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	_poly(pts, col)


func _draw() -> void:
	_k = minf(size.x, size.y) / 24.0
	_o = (size - Vector2(24.0, 24.0) * _k) * 0.5
	var c: Color = color
	var dark: Color = c.darkened(0.28)
	var light: Color = UITheme.paper()  # le creux de la gravure
	match icon:
		&"coin":
			_circle(Vector2(12, 12), 9.6, c)
			_ring(Vector2(12, 12), 7.2, 1.2, light)
			_line(Vector2(12, 8.4), Vector2(12, 15.6), 1.8, light)
		&"creel":
			_ring(Vector2(12, 9.5), 5.5, 2.0, dark, PI, TAU)
			_poly([Vector2(4, 10), Vector2(20, 10), Vector2(18, 21), Vector2(6, 21)], c)
			_rect(Vector2(3, 8.6), Vector2(21, 11.2), dark, 1.2)
			for y: float in [14.0, 17.5]:
				_line(Vector2(5.2, y), Vector2(18.8, y), 1.0, Color(dark, 0.6))
		&"rod":
			_line(Vector2(4, 21), Vector2(18, 3.5), 2.2, c)
			_circle(Vector2(8.2, 15.8), 3.0, dark)
			_circle(Vector2(8.2, 15.8), 1.2, c)
			draw_polyline(PackedVector2Array([_p(18, 3.5), _p(19.5, 7), _p(20, 11), _p(20, 13.5)]), Color(c, 0.75), 1.0 * _k, true)
			_circle(Vector2(20, 15), 1.9, c)
		&"bait":
			var pts := PackedVector2Array()
			for i in 13:
				var t: float = float(i) / 12.0
				pts.append(_p(4.0 + 16.0 * t, 13.0 + sin(t * TAU * 1.1) * 4.0 - t * 2.0))
			draw_polyline(pts, c, 3.6 * _k, true)
			draw_circle(pts[0], 1.8 * _k, c)
			draw_circle(pts[pts.size() - 1], 1.8 * _k, c)
			_circle(Vector2(19.2, 10.2), 0.7, dark)
		&"line":
			_rect(Vector2(5, 3.5), Vector2(19, 6.5), dark, 1.2)
			_rect(Vector2(5, 17.5), Vector2(19, 20.5), dark, 1.2)
			_rect(Vector2(7.5, 6.5), Vector2(16.5, 17.5), c)
			for y: float in [9.0, 12.0, 15.0]:
				_line(Vector2(8, y), Vector2(16, y - 1.0), 0.9, light)
		&"reel":
			_rect(Vector2(9.5, 2.5), Vector2(13.5, 7), dark, 1.0)
			_circle(Vector2(11.5, 13.5), 7.5, c)
			_circle(Vector2(11.5, 13.5), 3.0, light)
			_line(Vector2(11.5, 13.5), Vector2(19.5, 8), 2.0, dark)
			_circle(Vector2(19.5, 8), 2.4, dark)
		&"hook":
			_ring(Vector2(11, 14), 5.0, 2.3, c, 0.0, PI)
			_line(Vector2(16, 14), Vector2(16, 5), 2.3, c)
			_ring(Vector2(16, 3.6), 1.7, 1.4, c)
			_line(Vector2(6, 14), Vector2(6, 10.5), 2.3, c)
			_poly([Vector2(6, 8.2), Vector2(8.8, 12.2), Vector2(5.2, 11.6)], c)
		&"clover":
			_line(Vector2(12, 12), Vector2(15.5, 21.5), 1.8, dark)
			for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				_circle(Vector2(12, 11) + d * 3.3, 3.7, c)
			_circle(Vector2(12, 11), 1.6, light)
		&"eye":
			var lid: Array = []
			for i in 24:
				var t: float = TAU * float(i) / 24.0
				lid.append(Vector2(12.0 + cos(t) * 10.0, 12.0 + sin(t) * 6.4 * (1.0 - 0.35 * absf(cos(t)))))
			_poly(lid, c)
			_circle(Vector2(12, 12), 4.0, light)
			_circle(Vector2(12, 12), 2.1, dark)
		&"mirror":  # face-à-main terni
			_line(Vector2(12, 15), Vector2(12, 22), 2.6, dark)
			_circle(Vector2(12, 9), 7.2, c)
			_circle(Vector2(12, 9), 5.2, light)
			_line(Vector2(9.2, 10.6), Vector2(13.4, 6.0), 1.5, c)
			_line(Vector2(11.6, 12.0), Vector2(14.6, 8.6), 1.1, c)
		&"needle":
			_line(Vector2(5, 20), Vector2(17.5, 6.5), 2.0, c)
			_ring(Vector2(18.6, 5.3), 2.0, 1.5, c)
			_ring(Vector2(12.5, 5.5), 6.2, 1.1, dark, -0.1, PI * 0.75)
			_circle(Vector2(6.4, 21.2), 1.3, dark)
		&"hair":  # mèche de crin nouée
			for i in 4:
				_ring(Vector2(12, 10.5), 4.4 + 1.5 * i, 1.0, c if i % 2 == 0 else dark, 0.3 * i, TAU - 0.5)
			_line(Vector2(9.0, 17.5), Vector2(6.0, 22.5), 1.3, c)
			_line(Vector2(12.0, 18.5), Vector2(12.6, 23.0), 1.3, dark)
			_line(Vector2(15.0, 17.5), Vector2(18.6, 21.8), 1.3, c)
		&"book":
			_poly([Vector2(2.5, 6), Vector2(11.4, 7.6), Vector2(11.4, 20.5), Vector2(2.5, 18.8)], c)
			_poly([Vector2(21.5, 6), Vector2(12.6, 7.6), Vector2(12.6, 20.5), Vector2(21.5, 18.8)], c.darkened(0.12))
			for y: float in [10.5, 13.5, 16.5]:
				_line(Vector2(4.8, y - 0.6), Vector2(9.4, y + 0.2), 1.0, light)
				_line(Vector2(14.6, y + 0.2), Vector2(19.2, y - 0.6), 1.0, light)
		&"target":
			_ring(Vector2(12, 12), 8.5, 2.2, c)
			_ring(Vector2(12, 12), 4.5, 2.2, c)
			_circle(Vector2(12, 12), 1.6, c)
		&"star":
			_star(Vector2(12, 12.8), 10.0, 4.4, 5, c)
		&"star_outline":
			var pts2 := PackedVector2Array()
			for i in 11:
				var r: float = 9.4 if i % 2 == 0 else 4.2
				var a: float = -PI * 0.5 + PI * float(i) / 5.0
				pts2.append(_p(12.0 + cos(a) * r, 12.8 + sin(a) * r))
			draw_polyline(pts2, c, 1.8 * _k, true)
		&"check":
			_line(Vector2(5, 12.5), Vector2(10, 17.5), 3.0, c)
			_line(Vector2(10, 17.5), Vector2(19, 7), 3.0, c)
		&"close":
			_line(Vector2(6.5, 6.5), Vector2(17.5, 17.5), 2.6, c)
			_line(Vector2(17.5, 6.5), Vector2(6.5, 17.5), 2.6, c)
		&"lock":
			_ring(Vector2(12, 10.5), 4.6, 2.3, c, PI, TAU)
			_line(Vector2(7.4, 10.5), Vector2(7.4, 12), 2.3, c)
			_line(Vector2(16.6, 10.5), Vector2(16.6, 12), 2.3, c)
			_rect(Vector2(5, 11.5), Vector2(19, 21), c, 2.5)
			_circle(Vector2(12, 15.4), 1.6, light)
		&"arrow_right":
			_line(Vector2(5, 12), Vector2(18, 12), 2.4, c)
			_line(Vector2(13, 7), Vector2(18, 12), 2.4, c)
			_line(Vector2(13, 17), Vector2(18, 12), 2.4, c)
		&"arrow_up":
			_line(Vector2(12, 19), Vector2(12, 6), 2.6, c)
			_line(Vector2(7, 11), Vector2(12, 6), 2.6, c)
			_line(Vector2(17, 11), Vector2(12, 6), 2.6, c)
		&"plus":
			_line(Vector2(12, 5), Vector2(12, 19), 3.0, c)
			_line(Vector2(5, 12), Vector2(19, 12), 3.0, c)
		&"play":
			_poly([Vector2(8, 4.5), Vector2(19.5, 12), Vector2(8, 19.5)], c)
		&"pause":
			_rect(Vector2(6.5, 5), Vector2(10.5, 19), c, 1.5)
			_rect(Vector2(13.5, 5), Vector2(17.5, 19), c, 1.5)
		&"gear":
			for i in 8:
				var a: float = TAU * float(i) / 8.0
				var d := Vector2(cos(a), sin(a))
				_line(Vector2(12, 12) + d * 6.5, Vector2(12, 12) + d * 9.2, 4.4, c)
			_circle(Vector2(12, 12), 7.6, c)
			_circle(Vector2(12, 12), 3.0, light)
		&"home":
			_poly([Vector2(12, 3.5), Vector2(21, 11.5), Vector2(3, 11.5)], c)
			_rect(Vector2(5.5, 11), Vector2(18.5, 20.5), c, 1.5)
			_rect(Vector2(10, 14), Vector2(14, 20.5), light, 1.0)
		&"exit":
			_rect(Vector2(4, 3.5), Vector2(13, 20.5), c, 1.5)
			_circle(Vector2(10.5, 12.5), 0.9, light)
			_line(Vector2(12, 12), Vector2(20.5, 12), 2.2, c)
			_line(Vector2(17.5, 8.8), Vector2(20.5, 12), 2.2, c)
			_line(Vector2(17.5, 15.2), Vector2(20.5, 12), 2.2, c)
		&"copy":
			_rect(Vector2(8, 3), Vector2(20, 16), Color(c, 0.55), 2.0)
			_rect(Vector2(4, 8), Vector2(16, 21), c, 2.0)
		&"paste":
			_rect(Vector2(4.5, 5), Vector2(19.5, 21.5), c, 2.0)
			_rect(Vector2(8.5, 3), Vector2(15.5, 7.5), dark, 1.2)
			for y: float in [11.0, 14.5, 18.0]:
				_line(Vector2(8, y), Vector2(16, y), 1.2, light)
		&"fish":
			_poly([Vector2(3, 7), Vector2(7.5, 12), Vector2(3, 17)], dark)
			var body: Array = []
			for i in 16:
				var a: float = TAU * float(i) / 16.0
				body.append(Vector2(13.5 + cos(a) * 8.0, 12.0 + sin(a) * 5.4))
			_poly(body, c)
			_circle(Vector2(17.6, 10.6), 1.2, light)
		&"ruler":
			_poly([Vector2(2, 15), Vector2(15, 2), Vector2(22, 9), Vector2(9, 22)], c)
			for i in 5:
				var t: float = 4.6 + float(i) * 2.6
				var a := Vector2(t, 17.0 - t + 2.0)
				var d: float = 3.0 if i % 2 == 0 else 1.8
				_line(a, a + Vector2(d, d), 1.1, light)
		&"weight":
			_ring(Vector2(12, 7.5), 3.6, 2.2, c, PI, TAU)
			_line(Vector2(8.4, 7.5), Vector2(8.4, 10), 2.2, c)
			_line(Vector2(15.6, 7.5), Vector2(15.6, 10), 2.2, c)
			_poly([Vector2(6.5, 9.5), Vector2(17.5, 9.5), Vector2(20.5, 21), Vector2(3.5, 21)], c)
		&"trophy":
			_ring(Vector2(5.8, 9), 3.2, 1.8, c, PI * 0.5, PI * 1.5)
			_ring(Vector2(18.2, 9), 3.2, 1.8, c, -PI * 0.5, PI * 0.5)
			_poly([Vector2(5.5, 4), Vector2(18.5, 4), Vector2(17, 11), Vector2(12, 14.5), Vector2(7, 11)], c)
			_rect(Vector2(10.8, 14), Vector2(13.2, 18), c)
			_rect(Vector2(7, 18), Vector2(17, 21), dark, 1.2)
		&"sparkle", &"r_mythique":
			_star(Vector2(12, 12), 10.5, 2.8, 4, c)
			if icon == &"sparkle":
				_star(Vector2(19, 5), 3.6, 1.1, 4, Color(c, 0.75))
		&"medal":
			_poly([Vector2(7, 2.5), Vector2(11.5, 2.5), Vector2(13.5, 9), Vector2(10, 10)], dark)
			_poly([Vector2(17, 2.5), Vector2(12.5, 2.5), Vector2(10.5, 9), Vector2(14, 10)], dark)
			_circle(Vector2(12, 15), 6.5, dark)
			_circle(Vector2(12, 14.4), 6.2, c)
			_star(Vector2(12, 14.6), 3.4, 1.5, 5, light)
		&"flame":
			var fl: Array = []
			for i in 24:
				var t: float = TAU * float(i) / 24.0
				var r: float = 7.0
				var x: float = 12.0 + sin(t) * r * 0.85
				var y: float = 14.0 - cos(t) * r
				if cos(t) > 0.0:
					x = 12.0 + sin(t) * r * 0.85 * (1.0 - cos(t) * 0.75)
					y = 14.0 - cos(t) * (r + 5.0)
				fl.append(Vector2(x, y))
			_poly(fl, c)
			_circle(Vector2(12, 16.4), 3.2, light)
		&"bag":
			_poly([Vector2(8, 3.5), Vector2(16, 3.5), Vector2(14, 7.5), Vector2(10, 7.5)], dark)
			var bag: Array = []
			for i in 20:
				var a: float = TAU * float(i) / 20.0
				bag.append(Vector2(12 + cos(a) * 8.0, 14.5 + sin(a) * 7.0))
			_poly(bag, c)
			_rect(Vector2(9, 7), Vector2(15, 9), dark, 1.0)
			_circle(Vector2(12, 14.5), 3.2, light)
		&"helper":  # pêcheur au chapeau de paille
			_circle(Vector2(12, 10.5), 4.4, light)
			_poly([Vector2(5, 21.5), Vector2(6.5, 16.5), Vector2(9.5, 15), Vector2(14.5, 15), Vector2(17.5, 16.5), Vector2(19, 21.5)], c)
			_rect(Vector2(3.5, 7.2), Vector2(20.5, 9.4), dark, 1.1)
			_poly([Vector2(7.5, 7.4), Vector2(9, 2.8), Vector2(15, 2.8), Vector2(16.5, 7.4)], c)
		&"trap":  # nasse : panier cerclé et son flotteur
			_rect(Vector2(3, 9), Vector2(21, 19), Color(c, 0.35), 4.0)
			for x: float in [4.5, 9.5, 14.5, 19.5]:
				_line(Vector2(x, 9.5), Vector2(x, 18.5), 1.9, c)
			for y: float in [9.5, 14.0, 18.5]:
				_line(Vector2(4.5, y), Vector2(19.5, y), 1.3, c)
			_line(Vector2(12, 9), Vector2(12, 5), 1.2, dark)
			_circle(Vector2(12, 4), 2.3, c)
		&"boat":
			_poly([Vector2(2.5, 14), Vector2(21.5, 14), Vector2(18, 20), Vector2(6, 20)], c)
			_rect(Vector2(6.5, 8), Vector2(12, 14), light, 1.0)
			_rect(Vector2(5.8, 6.6), Vector2(12.7, 8.6), dark, 0.8)
			_line(Vector2(15.5, 14), Vector2(15.5, 3.5), 1.4, c)
			_line(Vector2(15.5, 4), Vector2(20, 11), 1.1, dark)
		&"drone":
			_line(Vector2(5, 7.5), Vector2(19, 7.5), 1.8, dark)
			for x: float in [5.0, 19.0]:
				_rect(Vector2(x - 4.0, 4.2), Vector2(x + 4.0, 5.8), light, 0.8)
				_line(Vector2(x, 5), Vector2(x, 8.5), 1.4, dark)
			_rect(Vector2(8, 6), Vector2(16, 12), c, 2.4)
			_line(Vector2(12, 12), Vector2(12, 18), 1.1, c)
			_circle(Vector2(12, 19.5), 2.0, c)
		&"pin":  # repère de carte
			_poly([Vector2(5.6, 12), Vector2(18.4, 12), Vector2(12, 22)], c)
			_circle(Vector2(12, 9), 7.0, c)
			_circle(Vector2(12, 9), 2.8, light)
		&"clock":
			_circle(Vector2(12, 12), 9.5, c)
			_line(Vector2(12, 12), Vector2(12, 6.5), 2.0, light)
			_line(Vector2(12, 12), Vector2(15.5, 14), 2.0, light)
		&"pearl":  # perle nacrée et son reflet
			_circle(Vector2(12, 12), 8.8, dark)
			_circle(Vector2(11.4, 11.4), 7.8, c)
			_ring(Vector2(12, 12), 5.6, 1.5, light, PI * 0.95, PI * 1.5)
		&"tree":  # arbre des talents : tronc et trois touffes
			_rect(Vector2(10.5, 13), Vector2(13.5, 21.5), dark, 1.0)
			_line(Vector2(12, 15), Vector2(7, 11), 1.8, dark)
			_line(Vector2(12, 14), Vector2(17, 10), 1.8, dark)
			_circle(Vector2(6.5, 10), 4.2, c)
			_circle(Vector2(17.5, 9.5), 4.2, c)
			_circle(Vector2(12, 6.5), 5.0, c)
			_circle(Vector2(12, 6.5), 1.6, light)
		&"board":  # tableau des défis : panneau sur deux pieds, fiches épinglées
			_line(Vector2(5, 6), Vector2(5, 22), 2.0, dark)
			_line(Vector2(19, 6), Vector2(19, 22), 2.0, dark)
			_rect(Vector2(3, 4), Vector2(21, 16), c, 2.0)
			_rect(Vector2(5.5, 6.5), Vector2(11, 11.5), light, 0.8)
			_rect(Vector2(13, 7.5), Vector2(18.5, 13.5), light, 0.8)
			_circle(Vector2(8.2, 6.8), 1.1, dark)
			_circle(Vector2(15.8, 7.8), 1.1, dark)
		&"hammer":
			_line(Vector2(6, 20), Vector2(15, 9), 2.6, dark)
			_poly([Vector2(10.5, 6), Vector2(16, 2.5), Vector2(21.5, 9), Vector2(16, 12.5)], c)
			_poly([Vector2(16, 2.5), Vector2(18, 1.5), Vector2(22.5, 7), Vector2(21.5, 9)], light)
		&"bell":
			_poly([Vector2(5, 17), Vector2(7, 9), Vector2(10, 5.5), Vector2(14, 5.5), Vector2(17, 9), Vector2(19, 17)], c)
			_rect(Vector2(3.5, 16.2), Vector2(20.5, 18.6), dark, 1.2)
			_circle(Vector2(12, 20.2), 1.9, dark)
			_ring(Vector2(12, 4.6), 1.6, 1.4, dark)
			_line(Vector2(8.6, 9), Vector2(7.6, 14), 1.2, light)
		&"flag":  # départ de la run
			_line(Vector2(5.5, 3), Vector2(5.5, 22), 2.0, dark)
			_poly([Vector2(6, 3.5), Vector2(19.5, 6.5), Vector2(6, 12.5)], c)
		&"r_commun":
			_circle(Vector2(12, 12), 7.5, c)
		&"r_peu_commun":
			_poly([Vector2(12, 3.5), Vector2(21, 19.5), Vector2(3, 19.5)], c)
		&"r_rare":
			_poly([Vector2(12, 2.5), Vector2(20.5, 12), Vector2(12, 21.5), Vector2(3.5, 12)], c)
		&"r_epique":
			_star(Vector2(12, 12.8), 10.5, 4.6, 5, c)
		&"r_legendaire":
			_poly([Vector2(3, 7), Vector2(8, 12), Vector2(12, 4), Vector2(16, 12), Vector2(21, 7), Vector2(19, 19),
				Vector2(5, 19)], c)
			_rect(Vector2(5, 17.5), Vector2(19, 20.5), dark, 1.0)
		&"r_precieux":
			_poly([Vector2(7, 4), Vector2(17, 4), Vector2(21.5, 10), Vector2(12, 21), Vector2(2.5, 10)], c)
			_line(Vector2(3.5, 10), Vector2(20.5, 10), 1.3, dark)
		&"r_fabuleux":
			_star(Vector2(12, 12), 10.5, 5.2, 8, c)
		&"r_englouti":
			for i in 3:
				var y: float = 6.5 + 5.5 * float(i)
				for j in 4:
					_line(Vector2(3.0 + 4.5 * j, y + (1.6 if j % 2 == 0 else -1.6)), Vector2(7.5 + 4.5 * j, y + (-1.6 if j % 2 == 0 else 1.6)), 2.6, c)
		&"r_maudit":
			_poly([Vector2(12, 21), Vector2(2.5, 4.5), Vector2(21.5, 4.5)], c)
			_circle(Vector2(12, 9.6), 2.7, dark)
		&"r_guetteur":
			for i in 4:
				var x: float = 4.5 + 5.0 * float(i)
				_poly([Vector2(x - 1.7, 3.0 + absf(i - 1.5)), Vector2(x + 1.7, 3.0 + absf(i - 1.5)), Vector2(x + 0.9 - 1.6 * (i - 1.5) * 0.4,
					21.0 - absf(i - 1.5) * 1.4)], c)
		&"r_ancestral":
			var hx: Array = []
			for i in 6:
				var a: float = PI / 6.0 + TAU * float(i) / 6.0
				hx.append(Vector2(12, 12) + Vector2(cos(a), sin(a)) * 10.0)
			_poly(hx, c)
		&"r_spectral":
			var moon: Array = []
			for i in 19:
				var a: float = PI * 0.5 + PI * float(i) / 18.0
				moon.append(Vector2(13, 12) + Vector2(cos(a), sin(a)) * 9.0)
			for i in 19:
				var a: float = PI * 1.5 - PI * float(i) / 18.0
				moon.append(Vector2(15.5, 12) + Vector2(cos(a) * 5.0, sin(a) * 9.0))
			_poly(moon, c)
		&"r_abyssal":
			_ring(Vector2(12, 12), 7.5, 3.4, c)
			_circle(Vector2(12, 12), 2.6, c)
		&"r_innommable":
			_ring(Vector2(12, 9), 4.6, 2.8, c, PI, TAU * 1.05)
			_line(Vector2(16.4, 10.2), Vector2(12, 14), 2.8, c)
			_line(Vector2(12, 14), Vector2(12, 15.2), 2.8, c)
			_circle(Vector2(12, 20), 1.8, c)
		_:
			_circle(Vector2(12, 12), 6.0, c)
