class_name TravelPanel
extends Sheet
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
		draw_style_box(UITheme.frame_box(), Rect2(Vector2.ZERO, size))
		if shore.is_empty():
			return
		var water: PackedVector2Array = _plan_line(shore)
		draw_colored_polygon(water, Color(UITheme.water(), 0.16))
		water.append(water[0])
		draw_polyline(water, Color(UITheme.water(), 0.85), 2.0, true)
		# Le sentier en pointillés, comme sur une vieille carte.
		var way: PackedVector2Array = _plan_line(path)
		for i in range(0, way.size() - 1):
			draw_dashed_line(way[i], way[i + 1], UITheme.ink(0.5), 1.8, 7.0, true, true)
		for pier: Array in piers:
			draw_line(to_plan(pier[0]), to_plan(pier[1]), UITheme.ink(0.7), 3.5, true)
		var font: Font = UITheme.font(&"bold")
		for i in places.size():
			var at: Vector2 = to_plan(Vector2(places[i]["at"].x, places[i]["at"].z))
			var on: bool = i == hovered
			draw_circle(at, 16.0, UITheme.wax() if on else UITheme.paper(), true, -1.0, true)
			draw_circle(at, 15.0, UITheme.wax() if on else UITheme.ink(0.8), false, 1.8, true)
			draw_string(font, at + Vector2(-16.0, 6.5), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 19, UITheme.paper() if on else UITheme.ink())
		# Le joueur : une flèche rouge tournée dans le sens de son regard.
		var me: Vector2 = to_plan(player)
		var ahead := Vector2(-sin(player_yaw), -cos(player_yaw))
		var side: Vector2 = ahead.orthogonal()
		for grow: float in [4.0, 0.0]:
			draw_colored_polygon(PackedVector2Array([me + ahead * (14.0 + grow * 1.4), me - ahead * (8.0 + grow) + side * (8.0 + grow),
				me - ahead * 4.0, me - ahead * (8.0 + grow) - side * (8.0 + grow)]), UITheme.paper() if grow > 0.0 else UITheme.ember())


var _plan: PlanView
var _list: VBoxContainer
var _places: Array[Dictionary] = []
var _buttons: Array[Button] = []
## Carte dont le plan est dessiné (l'étang ou la Rivière).
var _plan_map: StringName = &""


func _ready() -> void:
	build_sheet(0.0)
	heading("Voyage rapide", "Où vas-tu ?")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	_body.add_child(row)
	_plan = PlanView.new()
	_plan.custom_minimum_size = Vector2(620.0, 480.0)
	_plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plan.resized.connect(_plan.queue_redraw)
	row.add_child(_plan)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_list.custom_minimum_size = Vector2(440.0, 0.0)
	row.add_child(_list)
	_body.add_child(key_hints([["Chiffre", "partir aussitôt"], ["Échap", "fermer"]]))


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
		_list.remove_child(c)
		c.queue_free()
	_buttons.clear()
	for i in _places.size():
		var to: Vector3 = _places[i]["at"]
		var button: Button = _place_button(i, Vector2(to.x - at.x, to.z - at.z).length())
		_list.add_child(button)
		_buttons.append(button)
	appear()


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
	b.theme_type_variation = &"Ghost"
	b.disabled = here
	b.custom_minimum_size = Vector2(0.0, 54.0)
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(UITheme.keycap(str(index + 1)))
	row.add_child(UIIcon.make(place["icon"], 22, UITheme.ink(0.42 if here else 0.8)))
	var name_l := UITheme.make_label(place["name"], 23, 0.55 if here else 1.0, &"bold")
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_l)
	var far := UITheme.make_label("tu es ici" if here else "%d m" % roundi(distance), 19, 0.7)
	far.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(far)
	b.pressed.connect(_choose.bind(index))
	b.mouse_entered.connect(_hover.bind(index))
	b.focus_entered.connect(_hover.bind(index))
	b.mouse_exited.connect(_hover.bind(-1))
	return b


func _hover(index: int) -> void:
	_plan.hovered = index
	_plan.queue_redraw()
