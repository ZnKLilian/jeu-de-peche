class_name WornBox
extends StyleBox
## Boîte tracée à la main : fond mat au grain de papier et filets d'encre un peu usés, qui se croisent aux coins.
## Toute l'interface en est faite (feuillets, boutons, touches, cadres), avec ou sans fond, d'un à quatre filets.

const TOP: int = 1
const RIGHT: int = 2
const BOTTOM: int = 4
const LEFT: int = 8
const ALL: int = 15
## Écart entre deux points d'un bord (px) : assez pour un trait vivant, sans le faire trembler.
const STEP: float = 26.0

var fill: Color = Color(0, 0, 0, 0)
var line: Color = Color(0, 0, 0, 0)
var width: float = 1.5
var sides: int = ALL
var wobble: float = 0.9
## Dépassement des filets aux coins (px), comme des traits tirés à la règle.
var cross: float = 0.0
## Force du grain de papier sur le fond.
var grain: float = 0.0
## Ombre portée diffuse (0 : aucune).
var shadow: float = 0.0
## Marques d'angle (choix au clavier ou à la manette), et trait à gauche (entrée de menu).
var corners: Color = Color(0, 0, 0, 0)
var tick: Color = Color(0, 0, 0, 0)

static var _grain_texture: ImageTexture


static func make(fill_color: Color, line_color: Color, margin_x: float, margin_y: float, line_sides: int = ALL) -> WornBox:
	var b := WornBox.new()
	b.fill = fill_color
	b.line = line_color
	b.sides = line_sides
	b.content_margin_left = margin_x
	b.content_margin_right = margin_x
	b.content_margin_top = margin_y
	b.content_margin_bottom = margin_y
	return b


func _draw(item: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	if shadow > 0.0:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UITheme.shade(shadow)
		sb.shadow_color = UITheme.shade(shadow)
		sb.shadow_size = 34
		sb.shadow_offset = Vector2(0.0, 10.0)
		sb.draw(item, rect)
	var a: Vector2 = rect.position
	var c: Vector2 = rect.end
	var b := Vector2(c.x, a.y)
	var d := Vector2(a.x, c.y)
	var key: float = rect.size.x * 0.37 + rect.size.y * 0.11
	# Haut, droite, bas, gauche ; bas et gauche sont retournés pour faire le tour du fond.
	var edges: Array[PackedVector2Array] = [_edge(a, b, key + 1.0), _edge(b, c, key + 2.0), _edge(d, c, key + 3.0), _edge(a, d, key + 4.0)]
	if fill.a > 0.0:
		var outline := PackedVector2Array()
		for i in 4:
			var part: PackedVector2Array = edges[i].duplicate()
			if i >= 2:
				part.reverse()
			part.remove_at(part.size() - 1)  # le coin suivant commence le bord d'après
			outline.append_array(part)
		RenderingServer.canvas_item_add_polygon(item, outline, PackedColorArray([fill]))
	if grain > 0.0:
		RenderingServer.canvas_item_add_texture_rect(item, rect.grow(-1.0), grain_texture().get_rid(), true, UITheme.ink(grain))
	if line.a > 0.0:
		for i in 4:
			if sides & (1 << i):
				_stroke(item, edges[i], key + i)
	if tick.a > 0.0:
		var y: float = rect.get_center().y
		var arm_y: float = rect.size.y * 0.26
		RenderingServer.canvas_item_add_line(item, Vector2(a.x, y - arm_y), Vector2(a.x, y + arm_y), tick, 3.0, true)
	if corners.a > 0.0:
		_corner_marks(item, rect)


func _corner_marks(item: RID, rect: Rect2) -> void:
	var arm: float = minf(12.0, minf(rect.size.x, rect.size.y) * 0.4)
	var out: Rect2 = rect.grow(5.0)
	for i in 4:
		var right: bool = i == 1 or i == 2
		var low: bool = i >= 2
		var at := Vector2(out.end.x if right else out.position.x, out.end.y if low else out.position.y)
		var pts := PackedVector2Array([at + Vector2(-arm if right else arm, 0.0), at, at + Vector2(0.0, -arm if low else arm)])
		RenderingServer.canvas_item_add_polyline(item, pts, PackedColorArray([corners, corners, corners]), 2.4, true)


## Bord un peu irrégulier de `a` à `b`, toujours le même pour une même taille.
func _edge(a: Vector2, b: Vector2, key: float) -> PackedVector2Array:
	var n: int = maxi(int(a.distance_to(b) / STEP), 1)
	var side: Vector2 = (b - a).normalized().orthogonal()
	var pts := PackedVector2Array()
	for i in n + 1:
		var off: float = 0.0 if i == 0 or i == n else _noise(float(i), key) * wobble
		pts.append(a.lerp(b, float(i) / float(n)) + side * off)
	return pts


## Filet : l'encre pâlit par endroits.
func _stroke(item: RID, edge: PackedVector2Array, key: float) -> void:
	var pts: PackedVector2Array = edge.duplicate()
	if cross > 0.0:
		var dir: Vector2 = (pts[-1] - pts[0]).normalized() * cross
		pts[0] -= dir
		pts[-1] += dir
	var cols := PackedColorArray()
	for i in pts.size():
		cols.append(Color(line, line.a * (0.78 + 0.22 * _noise(float(i) * 1.7, key + 9.0))))
	RenderingServer.canvas_item_add_polyline(item, pts, cols, width, true)


static func _noise(i: float, key: float) -> float:
	return fposmod(sin(i * 12.9898 + key * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0


## Grain de papier : fibres et taches douces, en transparence, qui se répète sans couture.
static func grain_texture() -> ImageTexture:
	if _grain_texture == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.02
		n.fractal_octaves = 5
		n.fractal_gain = 0.62
		var src: Image = n.get_seamless_image(192, 192)
		var img := Image.create(192, 192, false, Image.FORMAT_RGBA8)
		for y in 192:
			for x in 192:
				img.set_pixel(x, y, Color(1, 1, 1, pow(src.get_pixel(x, y).r, 1.6)))
		_grain_texture = ImageTexture.create_from_image(img)
	return _grain_texture
