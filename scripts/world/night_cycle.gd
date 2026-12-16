class_name NightCycle
extends Node
## Nuit sans fin : il ne fait jamais jour. La lune voilée glisse très lentement dans le ciel,
## la lumière ne change presque pas. La silhouette du ciel (`SkyWatcher`) teinte la nuit par-dessus.
## Décoratif : aucun effet sur la pêche.

const MOON_HEIGHT: float = 47.0        ## hauteur de la lune (degrés) : assez haute pour baigner toute la carte
const MOON_YAW: float = 160.0          ## lacet moyen de la lune (degrés)
const DRIFT_YAW: float = 14.0          ## la lune va et vient de part et d'autre de son lacet moyen
const DRIFT_HEIGHT: float = 5.0
const DRIFT_SECONDS: float = 1500.0    ## durée d'un aller-retour
const MOON_LIGHT: float = 0.95        ## clair de lune franc : il éclaire toute la carte, les lampes restent des îlots chauds
const AMBIENT: float = 0.66            ## moins d'ambiance qu'avant : les faces tournées vers la lune ressortent, les autres restent dans la nuit
const HALO: float = 0.3                ## halo de la lune dans le ciel

## Faux au menu et en pause : la lune s'arrête.
var running: bool = false
## Temps de nuit écoulé (secondes) ; les essais automatiques le fixent pour des captures identiques.
var time: float = 0.0

var _rig: LightingRig
var _zone: PondZone
var _wait: float = 0.0


func setup(rig: LightingRig, zone: PondZone) -> void:
	_rig = rig
	_zone = zone
	refresh()


func _process(delta: float) -> void:
	if _rig == null or not running:
		return
	time += delta
	# La lune avance très lentement : cinq mises à jour par seconde suffisent.
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.2
		refresh()


func refresh() -> void:
	var s: Dictionary = state_at(time)
	_rig.apply_daylight(s)
	_zone.set_daylight(s["sky"], 1.0)
	_zone.water.set_moon(_rig.sun.basis.z)
	AudioManager.night = 1.0


## Lumière au temps `t` (secondes) : mêmes clés qu'attend `LightingRig.apply_daylight`.
static func state_at(t: float) -> Dictionary:
	var pal: Palette = Palette.get_default()
	var u: float = sin(TAU * t / DRIFT_SECONDS)
	return {
		"light_color": pal.dread_moon, "light": MOON_LIGHT,
		"ambient_color": pal.dread_ambient, "ambient": AMBIENT,
		"top": pal.dread_top, "sky": pal.dread_sky, "horizon": pal.dread_horizon,
		"halo": HALO, "disc": 1.0, "moon": true, "night": 1.0,
		"height": MOON_HEIGHT + DRIFT_HEIGHT * u, "yaw": MOON_YAW + DRIFT_YAW * u,
	}
