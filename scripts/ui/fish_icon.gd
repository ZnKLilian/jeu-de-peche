class_name FishIcon
extends Control
## Portrait 2D d'une espèce, dessiné à partir de sa FishData (mêmes proportions et couleurs que le modèle 3D).
## Non découverte : simple silhouette.

var data: FishData
var discovered: bool = true
var muts: Array = []


func _init(fish: FishData = null, is_discovered: bool = true) -> void:
	data = fish
	discovered = is_discovered
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(150.0, 70.0)


func _draw() -> void:
	if data == null:
		return
	var d: FishData = Mutations.looks(data, muts)
	var pal: Palette = Palette.get_default()
	var silhouette := Color(pal.text, 0.22)
	# Le poisson tient dans la boîte, queue à gauche, museau à droite.
	var tail_w: float = 0.2
	var aspect: float = clampf(d.height_ratio, 0.14, 0.5)
	# Hauteur totale en parts de H : dos + dorsale au-dessus, queue en dessous. Rien ne dépasse du cadre.
	var above: float = maxf(0.62, 0.5 + 0.42 * d.dorsal_size)
	var below: float = 0.62
	var body_len: float = minf(size.x / (1.0 + tail_w) * 0.96, size.y / (aspect * (above + below)) * 0.98)
	var H: float = body_len * aspect
	var x0: float = (size.x - body_len * (1.0 + tail_w)) * 0.5 + body_len * tail_w
	var cy: float = (size.y + (above - below) * H) * 0.5
	var n: int = 18
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in n + 1:
		var t: float = float(i) / float(n)
		var f: float = FishMeshBuilder.radius_at(t, d.head_bluntness)
		var x: float = x0 + t * body_len
		top.append(Vector2(x, cy - H * 0.5 * f))
		bottom.append(Vector2(x, cy + H * 0.5 * f * 1.06))
	# Nageoire caudale.
	var fork: float = d.tail_fork
	var tx: float = x0 + body_len * 0.02
	var tail := PackedVector2Array([
		Vector2(tx + body_len * 0.04, cy), Vector2(x0 - body_len * tail_w, cy - H * 0.62),
		Vector2(x0 - body_len * tail_w * (1.0 - fork * 0.75), cy), Vector2(x0 - body_len * tail_w, cy + H * 0.62)])
	# Nageoire dorsale.
	var dp: float = d.dorsal_position
	var ds: float = d.dorsal_size
	var dx: float = x0 + body_len * dp
	var dy: float = cy - H * 0.5 * FishMeshBuilder.radius_at(dp, d.head_bluntness)
	var dorsal := PackedVector2Array([
		Vector2(dx - body_len * 0.14 * ds, dy + 2.0), Vector2(dx - body_len * 0.04, dy - H * 0.42 * ds),
		Vector2(dx + body_len * 0.1 * ds, dy + 2.0)])
	var outline: Color = Color(pal.text, 0.35) if discovered else Color(0, 0, 0, 0)
	draw_colored_polygon(tail, d.color_fin if discovered else silhouette)
	draw_colored_polygon(dorsal, d.color_fin if discovered else silhouette)
	var body := PackedVector2Array(top)
	for i in range(bottom.size() - 1, -1, -1):
		body.append(bottom[i])
	if not discovered:
		draw_colored_polygon(body, silhouette)
		return
	draw_colored_polygon(body, d.color_side)
	# Dos et ventre en bandes, comme le modèle.
	var back := PackedVector2Array()
	var belly := PackedVector2Array()
	for i in n + 1:
		back.append(top[i])
		belly.append(bottom[i])
	for i in range(n, -1, -1):
		var mid: float = (top[i].y + bottom[i].y) * 0.5
		back.append(Vector2(top[i].x, lerpf(top[i].y, mid, 0.55)))
		belly.append(Vector2(bottom[i].x, lerpf(bottom[i].y, mid, 0.5)))
	draw_colored_polygon(back, d.color_back)
	draw_colored_polygon(belly, d.color_belly)
	# Même motif que le modèle 3D, vu de profil. Les couches basses d'abord.
	var shapes: Array[Dictionary] = FishPattern.shapes(d)
	shapes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["layer"]) < int(b["layer"]))
	for shape: Dictionary in shapes:
		var pts := PackedVector2Array()
		for q: Vector2 in (shape["points"] as PackedVector2Array):
			var f: float = FishMeshBuilder.radius_at(q.x, d.head_bluntness)
			pts.append(Vector2(x0 + q.x * body_len, cy - cos(PI * q.y / FishPattern.BELLY) * H * 0.5 * f))
		if not Geometry2D.triangulate_polygon(pts).is_empty():
			draw_colored_polygon(pts, shape["color"])
	if d.barbels > 0.0:
		var mouth := Vector2(x0 + 0.94 * body_len, cy + H * 0.1 * FishMeshBuilder.radius_at(0.94, d.head_bluntness))
		var whisker: Color = d.color_back.lerp(d.color_side, 0.4)
		draw_polyline(PackedVector2Array([mouth, mouth + Vector2(0.02 * body_len, H * 0.22),
			Vector2(mouth.x - d.barbels * 0.5 * body_len, cy + H * 0.6)]), whisker, maxf(body_len * 0.011, 1.5), true)
	draw_polyline(body + PackedVector2Array([body[0]]), outline, 1.5, true)
	# Œil.
	var et: float = 0.86
	var ef: float = FishMeshBuilder.radius_at(et, d.head_bluntness)
	var eye := Vector2(x0 + et * body_len, cy - H * 0.14 * ef)
	draw_circle(eye, maxf(body_len * 0.035, 2.5), pal.panel)
	draw_circle(eye + Vector2(body_len * 0.006, 0.0), maxf(body_len * 0.02, 1.5), pal.text)
