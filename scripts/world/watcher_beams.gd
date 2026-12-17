class_name WatcherBeams
extends Node3D
## Deux faisceaux rouges partent des yeux de la silhouette du ciel et balaient lentement la carte,
## comme des phares qui cherchent. Ils suivent la silhouette (`SkyWatcher`) : quand elle tourne, ils
## tournent ; quand elle se dresse, ils forcissent ; quand elle plisse les yeux, ils faiblissent.
## Pendant une touche, l'un d'eux vient se poser sur le bouchon ; quand la menace est forte, il
## cherche le pêcheur. Pendant le combat d'un boss (`focus`), les deux faisceaux se braquent sur lui et forcissent.
## Un faisceau qui balaie au hasard reste discret (fin, sombre) ; il ne prend sa pleine force rouge que
## lorsqu'il vise : le bouchon, le pêcheur traqué ou le boss. Le rouge garde ainsi son sens de menace.
## Ambiance seule : aucun chiffre de la partie n'en dépend.

const ORIGIN_DISTANCE: float = 120.0  ## distance de l'œil à la caméra : devant les montagnes, toujours collé à l'œil peint
const EYE_TOP: float = 0.9            ## rayon du faisceau à l'œil (m)
const SPOT_RADIUS: float = 5.0        ## rayon de la tache au sol (m)
const BURY: float = 1.35              ## le cône continue sous le sol : son bout ne se voit jamais
const GLIDE: float = 1.1              ## vitesse à laquelle la tache rejoint sa cible (une seconde environ)
const SWEEP_SPEED: float = 2.6        ## vitesse du balayage (1 = la première version, très lente)
const SNAP_TURN: float = 0.6          ## rad/s : au-delà, la silhouette se replace hors champ, les faisceaux s'éteignent le temps qu'elle arrive
const LIGHT_ENERGY: float = 20.0
const SWEEP_GAIN: float = 0.45        ## force d'un faisceau qui balaie sans viser (1 = quand il vise)
const SWEEP_RADIUS: float = 0.7       ## largeur de la tache d'un faisceau qui balaie, rapportée à SPOT_RADIUS
## Yeux d'où partent les faisceaux, en (lacet, hauteur) par rapport au centre de la tête : les mêmes que `sky.gdshader`.
const EYES: Array[Vector2] = [Vector2(-0.031, 0.004), Vector2(0.031, 0.004)]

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
var _last_dir: Vector2 = Vector2.ZERO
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
	var cone := CylinderMesh.new()
	cone.height = 1.0
	cone.bottom_radius = 1.0
	cone.top_radius = EYE_TOP / SPOT_RADIUS
	cone.radial_segments = 20
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	for i in EYES.size():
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
		light.spot_angle_attenuation = 0.6
		light.light_specular = 0.15
		light.top_level = true
		add_child(light)
		_lights.append(light)
		_targets.append(Vector3.ZERO)
		_aims.append(0.0)
	_last_dir = watcher.dir
	_time = randf() * 100.0
	for i in EYES.size():
		_targets[i] = _wanted_target(i)


## Direction (monde) d'un point du ciel peint, en (lacet, hauteur) radians par rapport à la silhouette
## tournée vers `facing` : même convention que `sky.gdshader` (lacet positif vers la droite).
static func sky_direction(facing: Vector2, p: Vector2) -> Vector3:
	var w: Vector2 = facing.normalized()
	var right := Vector2(-w.y, w.x)
	var h: Vector2 = w * cos(p.x) + right * sin(p.x)
	return Vector3(h.x * cos(p.y), sin(p.y), h.y * cos(p.y))


## Centre de la tête (lacet, hauteur) : reprend `head_center` de `sky.gdshader`.
static func head_center(t: float, rise: float) -> Vector2:
	return Vector2(sin(t * 0.07) * 0.012, lerpf(0.09, 0.17, rise) + sin(t * 0.05 + 1.0) * 0.005)


## Où balaie le faisceau `i` au temps `t` : (en avant, sur le côté) en mètres, par rapport à la caméra
## et à la direction de la silhouette. Toujours devant : le faisceau ne passe jamais au-dessus du joueur.
static func sweep(t: float, i: int) -> Vector2:
	t *= SWEEP_SPEED
	var ph: float = float(i) * 2.4
	var ahead: float = 55.0 + 22.0 * sin(t * 0.043 + ph) + 8.0 * sin(t * 0.11 + ph * 1.7)
	# De côté : en proportion de la distance, pour que le faisceau reste dans un large cône devant soi.
	var side: float = 0.38 * sin(t * 0.027 + ph * 1.3) + 0.1 * sin(t * 0.083 + ph) + (-0.14 if i == 0 else 0.14)
	return Vector2(ahead, side * ahead)


func _process(delta: float) -> void:
	if _watcher == null or _watcher.camera == null:
		return
	_time += delta
	var cam: Camera3D = _watcher.camera
	var dir: Vector2 = _watcher.dir
	# La silhouette se replace d'un coup quand on ne la regarde pas : les faisceaux s'éteignent le temps qu'elle arrive.
	var turn: float = absf(_last_dir.angle_to(dir)) / maxf(delta, 0.0001)
	_last_dir = dir
	var want: float = 0.0 if turn > SNAP_TURN else 1.0
	_shown = move_toward(_shown, want, delta * (3.0 if want < _shown else 0.6))
	var k: float = _shown * (0.55 + 0.45 * _watcher.presence) * lerpf(0.5, 1.0, _watcher.eye_open())
	# Braqués sur un boss : faisceaux plus serrés et cône plus discret (il passe près de la caméra), tache plus vive.
	_material.set_shader_parameter("strength", 1.9 * k * (1.0 - 0.55 * focus))

	var head: Vector2 = head_center(Time.get_ticks_msec() * 0.001, _watcher.presence)
	# Ses yeux se reflètent dans l'étang, d'autant plus qu'ils sont ouverts et qu'elle est dressée.
	_zone.water.set_eyes(sky_direction(dir, head), (0.6 + 0.4 * _watcher.presence) * lerpf(0.4, 1.0, _watcher.eye_open()), _eye_color)
	for i in EYES.size():
		var aim: Vector3 = _wanted_target(i)
		_targets[i] = _targets[i].lerp(aim, 1.0 - exp(-GLIDE * delta))
		_aims[i] = move_toward(_aims[i], aim_weight(i), delta * 1.5)
		var origin: Vector3 = cam.global_position + sky_direction(dir, head + EYES[i]) * ORIGIN_DISTANCE
		_place(i, origin, _targets[i], k)


## Ce que vise le faisceau `i` : 0 quand il balaie au hasard, 1 quand il se pose sur le bouchon,
## traque le pêcheur ou se braque sur un boss.
func aim_weight(i: int) -> float:
	var w: float = focus
	if i == 0 and _watcher != null:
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
	if i == 0:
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
	var radius: float = SPOT_RADIUS * lerpf(SWEEP_RADIUS, 1.0, aimed) * lerpf(1.0, 0.5, focus)
	var light: SpotLight3D = _lights[i]
	var span: Vector3 = origin - target
	var length: float = span.length()
	beam.visible = k > 0.01
	light.visible = k > 0.01
	if not beam.visible or length < 1.0:
		return
	var y: Vector3 = span / length
	var x: Vector3 = y.cross(Vector3.UP).normalized()
	var z: Vector3 = x.cross(y)
	# Le cône est prolongé sous le sol : en lumière rasante, son bout dresserait sinon un disque au-dessus de la tache.
	var end: Vector3 = origin - span * BURY
	beam.set_instance_shader_parameter(&"gain", lerpf(SWEEP_GAIN, 1.0, aimed))
	beam.global_transform = Transform3D(Basis(x * radius * BURY, y * length * BURY, z * radius * BURY), (origin + end) * 0.5)
	light.global_position = origin
	light.look_at(target, Vector3.UP)
	light.spot_range = length * 1.15
	light.spot_angle = rad_to_deg(atan(radius * 1.1 / length))
	light.light_energy = LIGHT_ENERGY * k * lerpf(SWEEP_GAIN, 1.0, aimed) * (1.0 + 0.4 * focus)
