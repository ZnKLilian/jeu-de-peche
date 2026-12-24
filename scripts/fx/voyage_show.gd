class_name VoyageShow
extends Node3D
## La traversée d'un monde à l'autre : la barque du Passeur suit un canal de nuit, passe sous une voûte de pierre où
## s'allument des cierges, et ressort de l'autre côté. Un clic l'abrège. Construite à part, loin sous la carte, avec sa
## caméra et sa brume ; le lieu vient de tools/descente/passage.py, et le vrai pêcheur est assis à bord.

signal finished

const TIME: float = 11.0
const FROM_Z: float = 9.0
const TO_Z: float = -43.0
const HILL_Z: float = -19.0
const EYE: Shader = preload("res://shaders/descent_eye.gdshader")
const WATER: Shader = preload("res://shaders/voyage_eau.gdshader")

var fisher: Fisher
var back: bool = false                  ## retour : on remonte le canal vers l'étang
var cam: Camera3D

var _pal: Palette
var _env: Environment
var _boat: Node3D
var _ferryman: Node3D
var _lamp: OmniLight3D
var _twin: Node3D                       ## la barque dans l'eau, la tête en bas
var _water: ShaderMaterial
var _dome: MeshInstance3D
var _sky: ShaderMaterial
var _eyes: Array[MeshInstance3D] = []
var _t: float = 0.0
var _speed: float = 1.0
var _heard: Dictionary = {}
var _over: bool = false


## Milieu du canal (le même calcul que `way` dans passage.py).
static func way(z: float) -> float:
	return 1.5 * sin(z * 0.10 + 0.6)


func build() -> void:
	_pal = Palette.get_default()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = _pal.dread_moon.lerp(_pal.water_deep, 0.45)
	_env.ambient_light_energy = 0.42
	_env.fog_enabled = true
	_env.fog_density = 0.030
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.25
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_hdr_threshold = 0.9
	cam = Camera3D.new()
	cam.environment = _env
	cam.fov = 52.0
	cam.far = 95.0
	add_child(cam)
	var layer := DescentLayer.new()
	layer.glow = _pal.folk_flame
	layer.abyss = _pal.dread_moon.darkened(0.35)
	layer.rays = 0.0
	for flip: bool in [false, true]:      # le lieu, puis son reflet sous l'eau
		var place := DescentPlace.new()
		add_child(place)
		place.mirror = flip
		place.build("passage", layer, position.y - 2.6)
		if flip:
			place.scale.y = -1.0   # le lit du canal et ce qui y repose n'y sont pas
			for l: Node in place.find_children("*", "OmniLight3D", true, false):
				l.queue_free()
	_build_water()
	_build_boat()
	_build_sky()
	_pose(0.0)


func _build_water() -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90.0, 130.0)
	mi.mesh = plane
	mi.position = Vector3(0.0, 0.0, -19.0)
	_water = ShaderMaterial.new()
	_water.shader = WATER
	_water.set_shader_parameter(&"ripple", WaterSurface._ripple_texture())
	_water.set_shader_parameter(&"deep", _pal.murk_deep)
	_water.set_shader_parameter(&"moon_color", _pal.dread_moon.lightened(0.2))
	mi.material_override = _water
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## La barque, son fanal à la proue, le Passeur debout à l'arrière. L'avant regarde vers +z dans le modèle.
func _build_boat() -> void:
	for flip: bool in [false, true]:
		var b := Node3D.new()
		add_child(b)
		DecorModels.place(b, "barque_rouge", Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3(0.0, 0.02, 0.0)))
		DecorModels.place(b, "lanterne", Transform3D(Basis.from_scale(Vector3.ONE * 1.3), Vector3(0.0, 2.06, 2.05)))
		var spar := SmoothMesh.new()
		spar.tube(PackedVector3Array([Vector3(0.0, -0.75, 0.0), Vector3(0.006, -0.2, 0.004), Vector3(-0.005, 0.35, -0.004), Vector3(0.0, 0.75, 0.0)]),
			PackedFloat32Array([0.040, 0.034, 0.029, 0.024]), 12, _pal.folk_wood, SmoothMesh.Matter.WOOD)
		var mast := MeshInstance3D.new()
		mast.mesh = spar.commit()
		mast.position = Vector3(0.0, 1.35, 1.95)
		b.add_child(mast)
		var man := Node3D.new()
		man.position = Vector3(-0.12, 0.88, -1.45)
		b.add_child(man)
		DecorModels.place(man, "presence", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.84), Vector3.ZERO))
		var pole: MeshInstance3D = mast.duplicate()
		pole.scale = Vector3(0.8, 2.6, 0.8)
		pole.position = Vector3(0.62, 0.35, 0.25)
		pole.rotation = Vector3(-0.25, 0.0, 0.10)
		man.add_child(pole)
		if flip:
			_twin = b
		else:
			_boat = b
			_ferryman = man
	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0.0, 1.75, 2.15)
	_lamp.light_color = _pal.lamp_light
	_lamp.light_energy = 3.2
	_lamp.omni_range = 9.0
	_lamp.omni_attenuation = 1.2
	_boat.add_child(_lamp)
	LightHalo.attach(_lamp, 0.95, 0.16)


## Le ciel : une lune voilée au bout du canal, et des yeux qui s'ouvrent au-dessus de la colline.
func _build_sky() -> void:
	var dome := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 80.0
	ball.height = 160.0
	dome.mesh = ball
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://shaders/voyage_ciel.gdshader")
	_sky.set_shader_parameter(&"noise_map", HaulEyes.smoke())
	_sky.set_shader_parameter(&"night", _pal.dread_horizon.darkened(0.45))
	_sky.set_shader_parameter(&"moon_color", _pal.dread_moon.lightened(0.15))
	dome.material_override = _sky
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(dome)
	dome.top_level = true
	_dome = dome
	for k in 7:
		var eye := MeshInstance3D.new()
		var q := QuadMesh.new()
		var s: float = [2.6, 1.5, 1.7, 1.0, 1.2, 0.8, 0.9][k]
		q.size = Vector2(s * 1.7, s)
		eye.mesh = q
		var m := ShaderMaterial.new()
		m.shader = EYE
		m.set_shader_parameter(&"seed", k * 1.7)
		m.set_shader_parameter(&"open", 0.0)
		eye.material_override = m
		var far: float = HILL_Z + (-6.6 if back else 6.6)
		eye.position = Vector3(way(HILL_Z) + [0.0, -3.4, 3.3, -5.6, 5.8, -1.7, 1.9][k], [6.6, 6.1, 5.9, 4.9, 5.1, 5.2, 5.0][k], far)
		eye.rotation = Vector3(0.0, PI if back else 0.0, [0.0, 0.18, -0.16, 0.3, -0.3, 0.1, -0.1][k])
		add_child(eye)
		_eyes.append(eye)


## Lance la traversée (à attendre).
func play() -> void:
	cam.make_current()
	_t = 0.0
	await finished


## Un clic : la barque file.
func hurry() -> void:
	_speed = 5.0


func _process(delta: float) -> void:
	if cam == null or _over:
		return
	_t = minf(_t + delta * _speed, TIME)
	_pose(_t / TIME)
	if _t >= TIME:
		_over = true
		finished.emit()


func _say(key: StringName, sound: StringName, db: float, pitch: float) -> void:
	if not _heard.has(key):
		_heard[key] = true
		AudioManager.play(sound, db, 0.0, pitch)


## Tout, à l'avancée `u` (0 à 1) : la barque glisse, la caméra part de la rive, se range derrière elle, puis s'élève.
func _pose(u: float) -> void:
	var run: float = u + 0.018 * sin(u * TAU * 5.0)     # chaque poussée de perche la relance
	var along: float = lerpf(TO_Z, FROM_Z, run) if back else lerpf(FROM_Z, TO_Z, run)
	var sign_: float = 1.0 if back else -1.0
	var at := Vector3(way(along), 0.03 * sin(_t * 1.7), along)
	var next := Vector3(way(along + sign_ * 0.6), 0.0, along + sign_ * 0.6)
	var ahead: Vector3 = (next - Vector3(at.x, 0.0, at.z)).normalized()
	var yaw: float = atan2(ahead.x, ahead.z)
	var rock := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.035 * sin(_t * 1.3)) * Basis(Vector3.RIGHT, 0.02 * sin(_t * 1.9))
	_boat.transform = Transform3D(rock, at)
	_twin.transform = Transform3D(Basis.from_scale(Vector3(1.0, -1.0, 1.0)) * rock, Vector3(at.x, -at.y, at.z))
	_ferryman.rotation = Vector3(0.10 * sin(u * TAU * 5.0), 0.0, 0.0)
	_lamp.light_energy = 3.2 * (0.94 + 0.06 * sin(_t * 7.3))
	if fisher != null:
		fisher.global_transform = Transform3D(global_basis * rock * Basis(Vector3.UP, PI), to_global(at + rock * Vector3(0.0, 0.62, 0.35)))
	_water.set_shader_parameter(&"boat", to_global(at))
	_water.set_shader_parameter(&"heading", Vector2(ahead.x, ahead.z))
	# Caméra : au ras de l'eau, de côté ; puis derrière ; puis plus haut quand l'autre monde s'ouvre.
	var side: Vector3 = Vector3(-ahead.z, 0.0, ahead.x)
	var near: Vector3 = at + ahead * 5.6 + side * 3.0 + Vector3(0.0, 0.75, 0.0)
	var chase: Vector3 = at - ahead * 4.7 + side * 1.75 + Vector3(0.0, 2.05, 0.0)
	var high: Vector3 = at - ahead * 7.4 + side * 2.4 + Vector3(0.0, 3.7, 0.0)
	var a: float = smoothstep(0.08, 0.36, u)
	var b: float = smoothstep(0.66, 1.0, u)
	var mid: Vector3 = at + side * 5.2 * sin(a * PI) + Vector3(0.0, 1.3, 0.0)
	var place: Vector3 = near.lerp(mid, a).lerp(mid.lerp(chase, a), a).lerp(high, b)
	# Sous la colline, elle rentre dans l'axe et se baisse : rien ne doit lui passer devant.
	var tight: float = 1.0 - smoothstep(8.5, 12.5, absf(place.z - HILL_Z))
	var off: float = place.x - way(place.z)
	place.x = way(place.z) + lerpf(off, clampf(off, -0.9, 0.9), tight)
	place.y = lerpf(place.y, minf(place.y, 1.85), tight)
	cam.position = place + Vector3(0.04 * sin(_t * 0.9), 0.03 * sin(_t * 1.3), 0.0)
	var look: Vector3 = (at + Vector3(0.0, 1.15, 0.0)).lerp(at + ahead * 6.0 - side * 0.3 + Vector3(0.0, 1.5 + 0.5 * b, 0.0), a)
	cam.look_at_from_position(to_global(cam.position), to_global(look), Vector3.UP)
	# La nuit change de couleur en passant sous la colline : verte côté étang, bleue côté rivière.
	var over: float = smoothstep(HILL_Z + 6.0, HILL_Z - 6.0, along)
	var dark: float = exp(-pow((along - HILL_Z) / 5.5, 4.0))
	var pond: Color = _pal.dread_horizon.lerp(_pal.murk_shallow, 0.55).lerp(_pal.dread_moon, 0.16)
	var river: Color = _pal.dread_horizon.lerp(_pal.water_deep, 0.42).lerp(_pal.dread_moon, 0.24)
	var air: Color = pond.lerp(river, over).darkened(0.62 * dark)
	_env.background_color = air
	_dome.global_position = cam.global_position
	_sky.set_shader_parameter(&"air", air)
	_sky.set_shader_parameter(&"moon_dir", Vector3(-0.42, 0.36, sign_))
	_env.fog_light_color = air
	_water.set_shader_parameter(&"mist_color", air)
	_water.set_shader_parameter(&"moon_dir", Vector3(-0.42, 0.36, sign_))
	RenderingServer.global_shader_parameter_set(&"abyss_deep", DescentSet._linear(air))
	RenderingServer.global_shader_parameter_set(&"abyss_light", DescentSet._linear(_pal.dread_moon * 0.10 * (1.0 - dark)))
	RenderingServer.global_shader_parameter_set(&"abyss_height", 0.5)
	# Le Guetteur : ses yeux s'ouvrent au-dessus de la colline, et la suivent jusqu'à la voûte.
	for k in _eyes.size():
		var m: ShaderMaterial = _eyes[k].material_override
		var wake: float = smoothstep(0.10 + 0.03 * k, 0.20 + 0.03 * k, u) * smoothstep(0.50, 0.44, u)
		m.set_shader_parameter(&"open", wake * smoothstep(0.0, 0.1, fposmod(_t * 0.21 + k * 0.37, 1.0)))
		m.set_shader_parameter(&"gaze", Vector2(clampf((at.x - _eyes[k].position.x) * 0.3 * -sign_, -1.0, 1.0), -0.8))
	_say(&"depart", &"grincement", -9.0, 0.9)
	if u > 0.14:
		_say(&"yeux", &"hululement", -10.0, 0.7)
	if u > 0.34:
		_say(&"voute", &"glas", -6.0, 0.8)
	if u > 0.62:
		_say(&"sortie", &"battoir" if not back else &"coa", -8.0, 0.9)
	if u > 0.80:
		_say(&"cloche", &"cloche", -10.0, 0.8)
