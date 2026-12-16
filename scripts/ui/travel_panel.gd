class_name TravelPanel
extends Control
## Voyage rapide (T) : plan de la carte (étang ou Rivière) vu de haut et liste des lieux. Un clic, ou la touche du numéro, y emmène aussitôt.
## Les lieux viennent de la zone (`PondZone.places`).

signal closed
## Le joueur a choisi un lieu : { name, icon, at: Vector3, yaw }.
signal chosen(place: Dictionary)

## Plus près que ça (m), on y est déjà.
const HERE: float = 3.0


## Plan dessiné : étang, sentier, pontons, lieux numérotés et joueur (flèche).
class PlanView:
	extends Control

	const MARGIN: float = 34.0

	var shore := PackedVector2Array()
	var path := PackedVector2Array()
	var piers: Array = []
	var places: Array[Dictionary] = []
	var player: Vector2
	var player_yaw: float = 0.0
	var hovered: int = -1
	var _rect: Rect2

	func setup(zone: PondZone) -> void:
		var outline: Dictionary = zone.plan_outline()
		shore = outline["water"]
		path = outline["path"]
		piers = zone.pier_segments()

	func frame() -> void:
		_rect = Rect2(player, Vector2.ZERO)
		for p: Vector2 in path:
			_rect = _rect.expand(p)
		for place: Dictionary in places:
			_rect = _rect.expand(Vector2(place["at"].x, place["at"].z))
		queue_redraw()

	func to_plan(p: Vector2) -> Vector2:
		var room: Vector2 = size - Vector2.ONE * MARGIN * 2.0
		var k: float = minf(room.x / maxf(_rect.size.x, 1.0), room.y / maxf(_rect.size.y, 1.0))
		return size * 0.5 + (p - _rect.get_center()) * k

	func _plan_line(points: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p: Vector2 in points:
			out.append(to_plan(p))
		return out

	func _draw() -> void:
		var pal: Palette = Palette.get_default()
		draw_style_box(UITheme.box(pal.grass.lerp(UITheme.paper(), 0.35), 18, 0.0, 0.0), Rect2(Vector2.ZERO, size))
		if shore.is_empty():
			return
		var water: PackedVector2Array = _plan_line(shore)
		draw_colored_polygon(water, pal.water_shallow)
		water.append(water[0])
		draw_polyline(water, pal.sand, 5.0, true)
		draw_polyline(_plan_line(path), Color(pal.sand.lightened(0.2), 0.9), 4.0, true)
		for pier: Array in piers:
			draw_line(to_plan(pier[0]), to_plan(pier[1]), pal.wood, 6.0, true)
		var font: Font = UITheme.font(&"black")
		for i in places.size():
			var at: Vector2 = to_plan(Vector2(places[i]["at"].x, places[i]["at"].z))
			var r: float = 17.0 if i == hovered else 14.0
			draw_circle(at, r + 3.0, UITheme.paper())
			draw_circle(at, r, UITheme.coral() if i == hovered else UITheme.teal())
			draw_string(font, at + Vector2(-r, 6.0), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 17, Color.WHITE)
		# Le joueur : une flèche tournée dans le sens de son regard.
		var me: Vector2 = to_plan(player)
		var ahead := Vector2(-sin(player_yaw), -cos(player_yaw))
		var side: Vector2 = ahead.orthogonal()
		draw_colored_polygon(PackedVector2Array([me + ahead * 17.0, me - ahead * 10.0 + side * 11.0, me - ahead * 10.0 - side * 11.0]), UITheme.paper())
		draw_colored_polygon(PackedVector2Array([me + ahead * 12.0, me - ahead * 7.0 + side * 7.0, me - ahead * 7.0 - side * 7.0]), UITheme.ink())


var _panel: PanelContainer
var _plan: PlanView
var _list: VBoxContainer
var _places: Array[Dictionary] = []
var _buttons: Array[Button] = []
## Carte dont le plan est dessiné (l'étang ou la Rivière).
var _plan_map: StringName = &""


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = UITheme.shade(0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UITheme.panel_box(26.0, 28))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UITheme.eyebrow("Voyage rapide"))
	titles.add_child(UITheme.title("Où vas-tu ?", 36))
	var close := UITheme.icon_button(&"close", "", 52.0, &"Secondary", 20)
	close.custom_minimum_size = Vector2(52.0, 52.0)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_panel)
	head.add_child(close)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)
	_plan = PlanView.new()
	_plan.custom_minimum_size = Vector2(560.0, 440.0)
	_plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan.resized.connect(_plan.queue_redraw)
	row.add_child(_plan)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	_list.custom_minimum_size = Vector2(390.0, 0.0)
	row.add_child(_list)


## `at` et `yaw` : position et regard du joueur.
func open(zone: PondZone, at: Vector3, yaw: float) -> void:
	if _plan.shore.is_empty() or _plan_map != zone.map_id:
		_plan.setup(zone)
		_plan_map = zone.map_id
	_places = zone.places()
	_plan.places = _places
	_plan.player = Vector2(at.x, at.z)
	_plan.player_yaw = yaw
	_plan.hovered = -1
	_plan.frame()
	for c: Node in _list.get_children():
		c.queue_free()
	_buttons.clear()
	for i in _places.size():
		var to: Vector3 = _places[i]["at"]
		var button: Button = _place_button(i, Vector2(to.x - at.x, to.z - at.z).length())
		_list.add_child(button)
		_buttons.append(button)
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"travel"):
		close_panel()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var index: int = key.physical_keycode - KEY_1
		if index >= 0 and index < _buttons.size() and not _buttons[index].disabled:
			_choose(index)
			get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	var place: Dictionary = _places[index]
	visible = false
	AudioManager.play(&"clic", -4.0, 0.05, 1.1)
	chosen.emit(place)


func _place_button(index: int, distance: float) -> Button:
	var place: Dictionary = _places[index]
	var here: bool = distance < HERE
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = here
	b.custom_minimum_size = Vector2(0.0, 68.0)
	b.add_theme_stylebox_override("normal", UITheme.lip_box(UITheme.paper2(), UITheme.paper().darkened(0.5), false, 16, 4))
	b.add_theme_stylebox_override("hover", UITheme.lip_box(UITheme.paper2().lerp(UITheme.ink(), 0.1), UITheme.paper().darkened(0.5), false, 16, 4))
	b.add_theme_stylebox_override("pressed", UITheme.lip_box(UITheme.paper2().darkened(0.05), UITheme.paper().darkened(0.5), true, 16, 4))
	b.add_theme_stylebox_override("disabled", UITheme.box(Color(UITheme.paper2(), 0.5), 16, 0.0, 10.0))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 4)
	b.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var cap := UITheme.keycap(str(index + 1), 16)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cap)
	row.add_child(UIIcon.make(place["icon"], 26, UITheme.ink(0.75)))
	var name_l := UITheme.make_label(place["name"], 20, 0.5 if here else 1.0, &"bold")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_l)
	var far := UITheme.make_label("Tu es ici" if here else "%d m" % roundi(distance), 16, 0.55, &"bold")
	far.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(far)
	b.pressed.connect(_choose.bind(index))
	b.mouse_entered.connect(_hover.bind(index))
	b.mouse_exited.connect(_hover.bind(-1))
	UITheme.add_press_feedback(b)
	return b


func _hover(index: int) -> void:
	_plan.hovered = index
	_plan.queue_redraw()
