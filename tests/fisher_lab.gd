class_name FisherLab
extends Node3D
## Banc d'essai du pêcheur : planches d'images (un instant par colonne, profil puis trois quarts face) et mesures.
## Planches : godot --path . res://tests/fisher_lab.tscn -- --sheet=run,walk,fidget0  (→ captures/lab_*.png)
## Mesures  : … -- --measure

const COLS: int = 8
const DT: float = 1.0 / 60.0
const KINDS: Array[String] = ["run", "walk", "ninja", "idle", "fidget0", "fidget1", "fidget2", "fidget3", "fidget4", "fidget5",
	"inspect", "brandir", "epaules", "hourra", "turn", "startstop", "zigzag", "sit", "sit_brandir", "sit_epaules", "sit_hourra", "sit_cast"]

var _cam: Camera3D
var _cells: Array[Node3D] = []


func _ready() -> void:
	add_child(LightingRig.new())
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 4.5
	_cam.position = Vector3(0.0, -0.25, 20.0)
	add_child(_cam)
	_cam.make_current()
	var sheets: PackedStringArray = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--sheet="):
			sheets = a.trim_prefix("--sheet=").split(",")
		elif a == "--measure":
			for kind: String in KINDS:
				var m: Dictionary = measure(self, kind)
				print("mesure %-12s bras dans le corps %5.1f mm (à %.2f s) | saut du bras %5.1f°/image (à %.2f s)" % [kind,
					m["depth"] * 1000.0, m["depth_at"], rad_to_deg(m["jerk"]), m["jerk_at"]])
	for s: String in sheets:
		await _sheet(s)
	get_tree().quit()


func _sheet(kind: String) -> void:
	for c: Node3D in _cells:
		c.free()
	_cells.clear()
	for k in COLS:
		for row in 2:
			var f := Fisher.new()
			add_child(f)
			_cells.append(f)
			f.set_process(false)
			simulate(f, kind, float(k) / float(COLS))
			var seat: float = 0.6 if kind.begins_with("sit") else 0.0
			f.global_position = Vector3(-3.5 + float(k) * 1.0, (0.1 if row == 0 else -2.15) + seat, 0.0)
			f.rotation.y += (PI * 0.5 if row == 0 else PI - 0.6)
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/lab_%s.png" % kind))


## Pire traversée bras-corps (mètres) et pire rotation d'un bras en une image, sur toute l'animation.
static func measure(parent: Node, kind: String) -> Dictionary:
	var f := Fisher.new()
	parent.add_child(f)
	f.set_process(false)
	var out := {"depth": 0.0, "depth_at": 0.0, "jerk": 0.0, "jerk_at": 0.0}
	var state := {"n": 0, "prev": []}
	simulate(f, kind, 1.0, func(x: Fisher) -> void:
		var t: float = float(state["n"]) * DT
		state["n"] += 1
		var d: float = x.arm_penetration()
		if d > out["depth"]:
			out["depth"] = d
			out["depth_at"] = t
		var prev: Array = state["prev"]
		for i in 2:
			if prev.size() == 2:
				var a: float = (prev[i] as Quaternion).angle_to(x._shoulders[i].quaternion)
				if a > out["jerk"]:
					out["jerk"] = a
					out["jerk_at"] = t
		state["prev"] = [x._shoulders[0].quaternion, x._shoulders[1].quaternion])
	f.free()
	return out


## Avance un pêcheur pas à pas jusqu'à l'instant voulu (k de 0 à 1 dans le cycle ou le geste).
static func simulate(f: Fisher, kind: String, k: float, each: Callable = Callable()) -> void:
	f._rng.seed = 7
	var sit: bool = kind.begins_with("sit")
	f.pose = 0.0 if sit else 1.0
	f.rod_stow = 0.0 if sit else 1.0
	if kind in ["run", "walk", "ninja"]:
		var speed: float = Fisher.RUN_REF if kind == "run" else 14.0 if kind == "ninja" else Fisher.WALK_REF
		f.ninja = 1.0 if kind == "ninja" else 0.0
		var prev: float = 0.0
		for i in 600:
			_step(f, speed, 0.0, each)
			# Après la mise en route, s'arrêter à la bonne phase.
			if i > 200 and ((prev <= k and f._phase >= k) or (f._phase < prev and k < f._phase)):
				break
			prev = f._phase
		return
	for i in 60:
		_step(f, 0.0, 0.0)
	var name_: String = kind.trim_prefix("sit_")
	var length: float = 3.0
	if kind.begins_with("fidget"):
		f.fidgets_enabled = true
		f.play_fidget(int(kind.trim_prefix("fidget")))
		length = Fisher.FIDGET_LENGTHS[int(kind.trim_prefix("fidget"))] + 0.4
	elif kind == "inspect":
		f.start_inspect()
		length = Fisher.INSPECT_DURATION + 0.4
	elif Fisher.REACTION_LENGTHS.has(StringName(name_)):
		f.react(StringName(name_))
		length = float(Fisher.REACTION_LENGTHS[StringName(name_)]) + 0.4
	for i in int(length * k / DT):
		var t: float = float(i) * DT
		var v: float = 0.0
		var w: float = 0.0
		match kind:
			"turn":  # demi-tour sur place
				w = 7.0 * sin(PI * clampf(t / 0.7, 0.0, 1.0)) if t < 0.7 else 0.0
			"startstop":  # départ en course, arrêt, départ en marche
				v = Fisher.RUN_REF * smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(1.2, 1.6, t)) \
					+ Fisher.WALK_REF * smoothstep(2.0, 2.3, t)
			"zigzag":
				v = Fisher.RUN_REF
				w = 5.0 * signf(sin(t * 4.0))
			"sit_cast":
				f.rod_swing = -0.6 * smoothstep(0.0, 0.35, t) + 1.1 * smoothstep(0.6, 0.75, t) - 0.5 * smoothstep(1.2, 1.8, t)
				f.reel_speed = 2.0 if t > 1.5 else 0.0
		_step(f, v, w, each)


static func _step(f: Fisher, speed: float, turn: float, each: Callable = Callable()) -> void:
	f.rotation.y += turn * DT
	f.global_position += -f.global_basis.z.normalized() * speed * DT
	f._process(DT)
	if each.is_valid():
		each.call(f)
