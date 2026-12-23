class_name WatcherBeams
extends Node3D
## Le regard du Guetteur : deux lumières rouges partent de ses grands yeux et se posent au même endroit de la
## carte, comme un œil qui fixe un point, puis un autre. On ne voit pas de faisceau dans l'air, seulement ce que la
## brume en renvoie (`watcher_beam.gdshader`), dense au ras de l'eau, et une tache aux bords fondus au sol.
## Plus il se dresse, plus le regard est fort ; il se pose sur le bouchon pendant une touche, traque le pêcheur
## quand la menace monte, et se braque sur un boss pendant son combat (`focus`).
## Quand il cherche au hasard il reste discret : le rouge vif garde son sens de menace.
## Ambiance seule : aucun chiffre de la partie n'en dépend.

const LIGHT_DISTANCE: float = 70.0    ## recul du projecteur qui éclaire la tache (m)
const SPOT_RADIUS: float = 5.0        ## rayon de la tache au sol (m)
const GLIDE: float = 1.1              ## vitesse à laquelle la tache rejoint sa cible (une seconde environ)
const GAZE_HOLD: float = 4.2          ## durée d'un regard, glissement vers le suivant compris (s)
const LIGHT_ENERGY: float = 6.0
const SWEEP_GAIN: float = 0.45        ## force d'un faisceau qui balaie sans viser (1 = quand il vise)
const SWEEP_RADIUS: float = 0.7       ## largeur de la tache d'un faisceau qui balaie, rapportée à SPOT_RADIUS
const COUNT: int = 2                  ## ses deux grands yeux

var _watcher: SkyWatcher
var _zone: PondZone
var _fisher: Node3D
var _beams: Array[MeshInstance3D] = []
var _lights: Array[SpotLight3D] = []
var _targets: Array[Vector3] = []
var _aims: Array[float] = []          ## 0 = balaie, 1 = vise ; lissé pour que la montée en force se voie
var _material: ShaderMaterial
var _time: float = 0.0
var _shown: float = 0.0
var _eye_color: Color
## Combat d'un boss : 0 = balayage normal, 1 = les deux faisceaux braqués sur `focus_point`, plus forts.
var focus: float = 0.0
var focus_point: Vector3 = Vector3.ZERO


## Carte survolée (l'étang ou la Rivière).
func set_zone(zone: PondZone) -> void:
	_zone = zone


func setup(watcher: SkyWatcher, zone: PondZone, fisher: Node3D) -> void:
	_watcher = watcher
	_zone = zone
	_fisher = fisher
	add_to_group(&"faisceaux")
	var pal: Palette = Palette.get_default()
	_eye_color = pal.watcher_eye
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/watcher_beam.gdshader")
	_material.set_shader_parameter("beam_color", pal.watcher_beam)
	_material.set_shader_parameter("lattice", _lattice())
	var cone := CylinderMesh.new()
	cone.height = 1.0
	cone.bottom_radius = 1.0
	cone.top_radius = 1.0
	cone.radial_segments = 14
	cone.rings = 1
	for i in COUNT:
		var beam := MeshInstance3D.new()
		beam.name = "Faisceau%d" % i
		beam.mesh = cone
		beam.material_override = _material
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.top_level = true
		add_child(beam)
		_beams.append(beam)
		var light := SpotLight3D.new()
		light.name = "Phare%d" % i
		light.light_color = pal.watcher_beam
		light.shadow_enabled = false
		light.spot_attenuation = 0.0        # pas d'affaiblissement avec la distance : la tache garde sa force au sol
		light.spot_angle_attenuation = 2.2
		light.light_specular = 0.15
		light.top_level = true
		add_child(light)
		_lights.append(light)
		_targets.append(Vector3.ZERO)
		_aims.append(0.0)
	_time = randf() * 100.0
	for i in COUNT:
		_targets[i] = _wanted_target(i)


## Valeurs au hasard sur une grille de 32 × 32 × 32 : le bruit des volutes, lu par le shader au lieu d'y être calculé.
static func _lattice() -> Texture3D:
	var r := RandomNumberGenerator.new()
	r.seed = 191
	var layers: Array[Image] = []
	for z in 32:
		var data := PackedByteArray()
		data.resize(32 * 32)
		for i in data.size():
			data[i] = r.randi() & 255
		layers.append(Image.create_from_data(32, 32, false, Image.FORMAT_R8, data))
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_R8, 32, 32, 32, false, layers)
	return tex


## Où se pose le regard au temps `t` : (en avant, sur le côté) en mètres, par rapport à la caméra et à la direction
## du Guetteur. Il fixe un point quelques secondes, puis glisse vers un autre, comme un œil qui cherche.
## Les deux regards (`i`) se posent presque au même endroit. Toujours devant : jamais au-dessus du joueur.
static func sweep(t: float, i: int) -> Vector2:
	var n: float = floorf(t / GAZE_HOLD)
	var u: float = smoothstep(0.62, 1.0, t / GAZE_HOLD - n)
	var at: Vector2 = _fixation(n).lerp(_fixation(n + 1.0), u)
	at += Vector2(sin(t * 0.7) * 1.1, sin(t * 0.53 + 1.0) * 0.9)
	return at + Vector2(0.0, -1.6 if i == 0 else 1.6)


static func _fixation(n: float) -> Vector2:
	var a: float = fposmod(sin(n * 12.9898) * 43758.5453, 1.0)
	var c: float = fposmod(sin(n * 78.233 + 4.1) * 12543.531, 1.0)
	var ahead: float = lerpf(30.0, 86.0, a)
	return Vector2(ahead, (c - 0.5) * 1.1 * ahead)


func _process(delta: float) -> void:
	if _watcher == null or _watcher.camera == null:
		return
	_time += delta
	var cam: Camera3D = _watcher.camera
	var dir: Vector2 = _watcher.dir
	# Quand il s'enfonce derrière la crête, son regard s'éteint avec lui.
	_shown = 1.0 - smoothstep(0.15, 0.6, _watcher.sunk())
	var k: float = _shown * (0.55 + 0.45 * _watcher.presence) * lerpf(0.5, 1.0, _watcher.eye_open())
	# Braqués sur un boss : faisceaux plus serrés et cône plus discret (il passe près de la caméra), tache plus vive.
	_material.set_shader_parameter("strength", k * (1.0 - 0.4 * focus))

	# Ses yeux se reflètent dans l'étang, d'autant plus qu'ils sont ouverts et qu'elle est dressée.
	var gaze_from: Vector3 = _watcher.body.eye_world(0).lerp(_watcher.body.eye_world(1), 0.5)
	_zone.water.set_eyes((gaze_from - cam.global_position).normalized(),
		(0.6 + 0.4 * _watcher.presence) * lerpf(0.4, 1.0, _watcher.eye_open()) * _shown, _eye_color)
	for i in COUNT:
		var aim: Vector3 = _wanted_target(i)
		_targets[i] = _targets[i].lerp(aim, 1.0 - exp(-GLIDE * delta))
		_aims[i] = move_toward(_aims[i], aim_weight(i), delta * 1.5)
		_place(i, _watcher.body.eye_world(i), _targets[i], k)


## Ce que visent les regards : 0 quand ils cherchent au hasard, 1 quand ils se posent sur le bouchon,
## traquent le pêcheur ou se braquent sur un boss.
func aim_weight(_i: int) -> float:
	var w: float = focus
	if _watcher != null:
		if _watcher.is_staring_at_bobber() and _watcher.bobber != null:
			w = 1.0
		elif _fisher != null:
			w = maxf(w, smoothstep(0.55, 0.95, _watcher.presence))
	return clampf(w, 0.0, 1.0)


## Cible au sol du faisceau `i` : son balayage, ou le bouchon pendant une touche, ou le pêcheur quand la menace monte.
func _wanted_target(i: int) -> Vector3:
	var cam: Vector3 = _watcher.camera.global_position
	var w: Vector2 = _watcher.dir.normalized()
	var right := Vector2(-w.y, w.x)
	var s: Vector2 = sweep(_time, i)
	var flat: Vector2 = Vector2(cam.x, cam.z) + w * s.x + right * s.y
	if _watcher.is_staring_at_bobber() and _watcher.bobber != null:
		var b: Vector3 = _watcher.bobber.global_position
		flat = Vector2(b.x, b.z)
	elif _fisher != null:
		var hunt: float = smoothstep(0.55, 0.95, _watcher.presence) * 0.85
		flat = flat.lerp(Vector2(_fisher.global_position.x, _fisher.global_position.z), hunt)
	if focus > 0.0:
		# Les deux taches se rejoignent sur le boss, l'une un peu devant l'autre.
		var aim := Vector2(focus_point.x, focus_point.z) + w * (1.2 if i == 0 else -1.2)
		flat = flat.lerp(aim, focus)
	return Vector3(flat.x, _zone.floor_height(flat), flat.y)


func _place(i: int, origin: Vector3, target: Vector3, k: float) -> void:
	var beam: MeshInstance3D = _beams[i]
	var aimed: float = _aims[i]
	var radius: float = SPOT_RADIUS * lerpf(SWEEP_RADIUS, 1.0, aimed) * lerpf(1.0, 0.6, focus)
	var light: SpotLight3D = _lights[i]
	var length: float = origin.distance_to(target)
	beam.visible = k > 0.01
	light.visible = k > 0.01
	if not beam.visible or length < 1.0:
		return
	var y: Vector3 = (origin - target) / length
	# L'enveloppe ne sert qu'à savoir quels pixels calculer : large, et prolongée sous le sol.
	var end: Vector3 = target - y * radius * 6.0
	var x: Vector3 = y.cross(Vector3.UP).normalized()
	var hull: float = radius * 2.6
	beam.global_transform = Transform3D(Basis(x * hull, end - origin, x.cross(y) * hull) * Basis.from_scale(Vector3(1.0, -1.0, 1.0)), (origin + end) * 0.5)
	beam.set_instance_shader_parameter(&"gain", lerpf(SWEEP_GAIN, 1.0, aimed))
	beam.set_instance_shader_parameter(&"from_eye", origin)
	beam.set_instance_shader_parameter(&"to_spot", target)
	beam.set_instance_shader_parameter(&"spot_radius", radius)
	# La tache au sol : un projecteur proche, dans l'axe du regard, aux bords très fondus.
	light.global_position = target + y * LIGHT_DISTANCE
	light.look_at(target, Vector3.UP)
	light.spot_range = LIGHT_DISTANCE * 1.3
	light.spot_angle = rad_to_deg(atan(radius * 1.9 / LIGHT_DISTANCE))
	light.light_energy = LIGHT_ENERGY * k * lerpf(SWEEP_GAIN, 1.0, aimed) * (1.0 + 0.4 * focus)
