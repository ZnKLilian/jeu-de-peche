class_name InkBar
extends Control
## Jauge à l'encre : un filet pâle, et par-dessus un trait plein jusqu'à la valeur. `notches` : encoches le long du filet.

var value: float = 0.0
var color: Color = Color.WHITE
var notches: int = 0


static func make(px: Vector2, col: Color, notch_count: int = 0) -> InkBar:
	var b := InkBar.new()
	b.custom_minimum_size = px
	b.color = col
	b.notches = notch_count
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func set_bar(v: float, col: Color) -> void:
	value = v
	color = col
	queue_redraw()


func _draw() -> void:
	var y: float = size.y * 0.5
	draw_line(Vector2(0.0, y), Vector2(size.x, y), UITheme.ink(0.35), 1.5, true)
	for i in range(1, notches):
		var x: float = size.x * float(i) / float(notches)
		draw_line(Vector2(x, y - 3.5), Vector2(x, y + 3.5), UITheme.ink(0.4), 1.2, true)
	var w: float = size.x * clampf(value, 0.0, 1.0)
	if w > 0.5:
		draw_line(Vector2(0.0, y), Vector2(w, y), color, maxf(size.y * 0.5, 3.0), true)
		draw_line(Vector2(w, 0.0), Vector2(w, size.y), color, 2.0, true)
