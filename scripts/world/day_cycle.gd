class_name DayCycle
extends Node
## Cycle du jour et de la nuit : fait avancer l'heure, calcule la lumière et la donne à `LightingRig` et à l'étang.
## De 9 h 30 à 16 h 30 les couleurs sont celles de la palette de base. Décoratif : aucun effet sur la pêche.

enum Mode { CYCLE, MORNING, DAY, EVENING, NIGHT }

const MODE_NAMES: Array[String] = ["Cycle", "Matin", "Jour", "Soir", "Nuit"]
const MODE_HOURS: Array[float] = [-1.0, 7.4, 11.0, 18.9, 23.5]
const START_HOUR: float = 11.0
const DAY_SECONDS: float = 900.0      ## durée d'un cycle complet, si la nuit allait à la même vitesse
const NIGHT_SPEED: float = 1.7        ## la nuit passe plus vite
const CHANGE_SPEED: float = 3.0       ## heures par seconde quand on choisit un autre moment dans les options
const SUNRISE: float = 5.2            ## le soleil remplace la lune (toutes deux éteintes à cet instant)
const SUNSET: float = 20.4            ## la lune remplace le soleil

## Trajet du soleil et de la lune : heure, hauteur et lacet (degrés). Il se couche derrière la cabane, face au ponton.
const SUN_PATH: Array[Vector3] = [Vector3(5.2, 2.0, -115.0), Vector3(7.5, 20.0, -92.0), Vector3(11.0, 48.0, -35.0),
	Vector3(15.0, 43.0, 20.0), Vector3(18.0, 21.0, 88.0), Vector3(19.4, 11.0, 113.0), Vector3(20.4, 3.0, 125.0)]
const MOON_PATH: Array[Vector3] = [Vector3(20.4, 30.0, -80.0), Vector3(24.0, 50.0, -40.0), Vector3(29.2, 30.0, 0.0)]

var hour: float = START_HOUR
## Faux au menu et en pause : l'heure n'avance pas (un changement d'option reste visible).
var running: bool = false
## Heure imposée par les essais automatiques, ou -1.
var forced_hour: float = -1.0

var _rig: LightingRig
var _zone: PondZone
var _keys: Array[Dictionary] = []
var _wait: float = 0.0


func _init() -> void:
	_keys = _build_keys(Palette.get_default())


func setup(rig: LightingRig, zone: PondZone) -> void:
	_rig = rig
	_zone = zone
	if GameOptions.day_mode != Mode.CYCLE:
		hour = MODE_HOURS[GameOptions.day_mode]
	refresh()


func _process(delta: float) -> void:
	if _rig == null:
		return
	if forced_hour >= 0.0:
		if hour != forced_hour:
			hour = forced_hour
			refresh()
		return
	var mode: int = GameOptions.day_mode
	if mode != Mode.CYCLE:
		var left: float = fposmod(MODE_HOURS[mode] - hour, 24.0)
		if left > 0.0001:
			hour = fposmod(hour + minf(left, CHANGE_SPEED * delta), 24.0)
			refresh()
		return
	if not running:
		return
	var speed: float = 24.0 / DAY_SECONDS * (NIGHT_SPEED if is_night_hour(hour) else 1.0)
	hour = fposmod(hour + delta * speed, 24.0)
	# Le soleil avance très lentement : dix mises à jour par seconde suffisent.
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.1
		refresh()


static func is_night_hour(h: float) -> bool:
	return h < SUNRISE or h >= SUNSET


func refresh() -> void:
	var s: Dictionary = state_at(hour)
	_rig.apply_daylight(s)
	_zone.set_daylight(s["sky"], s["night"])
	AudioManager.night = s["night"]


## Lumière à l'heure `h` (0 à 24) : couleurs, énergies, hauteur et lacet de l'astre visible, part de nuit (0 à 1).
func state_at(h: float) -> Dictionary:
	h = fposmod(h, 24.0)
	var count: int = _keys.size()
	var next: int = 0
	while next < count and float(_keys[next]["hour"]) <= h:
		next += 1
	var a: Dictionary = _keys[(next - 1 + count) % count]
	var b: Dictionary = _keys[next % count]
	var span: float = fposmod(float(b["hour"]) - float(a["hour"]), 24.0)
	var u: float = smoothstep(0.0, 1.0, fposmod(h - float(a["hour"]), 24.0) / maxf(span, 0.001))
	var out: Dictionary = {}
	for k: String in a:
		if k == "hour":
			continue
		if a[k] is Color:
			out[k] = (a[k] as Color).lerp(b[k], u)
		else:
			out[k] = lerpf(a[k], b[k], u)
	var moon: bool = is_night_hour(h)
	var along: float = h if not moon or h >= SUNSET else h + 24.0
	var at: Vector2 = _along(MOON_PATH if moon else SUN_PATH, along)
	out["moon"] = moon
	out["height"] = at.x
	out["yaw"] = at.y
	# Chaque astre s'allume et s'éteint en douceur : l'échange se fait quand il n'éclaire plus.
	var rise: float = SUNSET if moon else SUNRISE
	var fall: float = SUNRISE + 24.0 if moon else SUNSET
	out["disc"] = smoothstep(rise, rise + 0.8, along) * (1.0 - smoothstep(fall - 0.7, fall, along))
	out["light"] = float(out["light"]) * float(out["disc"])
	return out


static func _along(path: Array[Vector3], h: float) -> Vector2:
	for i in path.size() - 1:
		if h <= path[i + 1].x:
			var u: float = clampf((h - path[i].x) / (path[i + 1].x - path[i].x), 0.0, 1.0)
			return Vector2(lerpf(path[i].y, path[i + 1].y, u), lerpf(path[i].z, path[i + 1].z, u))
	return Vector2(path[-1].y, path[-1].z)


## Moments clés, dans l'ordre des heures. `halo` : lueur du ciel autour de l'astre.
static func _build_keys(pal: Palette) -> Array[Dictionary]:
	var day: Dictionary = _key(0.0, pal.sun, 1.75, pal.ambient, 0.75, pal.sky_top, pal.sky, pal.sky_horizon, 0.28, 0.0)
	var night: Dictionary = _key(0.0, pal.moon, 0.72, pal.ambient.lerp(pal.moon, 0.3).lerp(pal.night_horizon, 0.35), 0.62,
		pal.night_sky, pal.night_sky.lerp(pal.night_horizon, 0.5), pal.night_horizon, 0.12, 1.0)
	var dawn: Dictionary = _key(5.9, pal.sun.lerp(pal.dusk_horizon, 0.5), 1.0, pal.ambient.lerp(pal.dusk_sky, 0.4), 0.68,
		pal.sky_top.lerp(pal.night_sky, 0.35), pal.dusk_sky.lerp(pal.sky, 0.35), pal.dusk_horizon.lerp(pal.sky_horizon, 0.4), 0.45, 0.35)
	var morning: Dictionary = _key(7.4, pal.sun.lerp(pal.dusk_horizon, 0.2), 1.6, pal.ambient, 0.74,
		pal.sky_top, pal.sky.lerp(pal.dusk_sky, 0.15), pal.sky_horizon.lerp(pal.dusk_horizon, 0.25), 0.4, 0.0)
	var golden: Dictionary = _key(18.9, pal.sun.lerp(pal.dusk_horizon, 0.6), 1.75, pal.ambient.lerp(pal.dusk_sky, 0.45), 0.74,
		pal.sky_top.lerp(pal.dusk_sky, 0.3), pal.sky.lerp(pal.dusk_sky, 0.6), pal.dusk_horizon.lerp(pal.sky_horizon, 0.25), 0.6, 0.2)
	var dusk: Dictionary = _key(20.1, pal.dusk_horizon, 1.2, pal.ambient.lerp(pal.dusk_sky, 0.6), 0.68,
		pal.night_sky.lerp(pal.sky_top, 0.35), pal.dusk_sky.lerp(pal.night_horizon, 0.35), pal.dusk_horizon, 0.5, 0.65)
	var keys: Array[Dictionary] = [_at(night, 4.4), dawn, morning, _at(day, 9.5), _at(day, 16.5), golden, dusk, _at(night, 21.6)]
	return keys


static func _key(h: float, light_color: Color, light: float, ambient_color: Color, ambient: float, top: Color, sky: Color,
		horizon: Color, halo: float, night: float) -> Dictionary:
	return {"hour": h, "light_color": light_color, "light": light, "ambient_color": ambient_color, "ambient": ambient,
		"top": top, "sky": sky, "horizon": horizon, "halo": halo, "night": night}


static func _at(key: Dictionary, h: float) -> Dictionary:
	var copy: Dictionary = key.duplicate()
	copy["hour"] = h
	return copy
