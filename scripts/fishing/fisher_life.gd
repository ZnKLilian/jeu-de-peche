class_name FisherLife
extends RefCounted
## Petite vie du pêcheur, ajoutée par-dessus sa pose : regard qui se pose puis se déplace, poids porté d'une jambe sur
## l'autre, et tout ce qui pend sur lui (écharpe, barbe, lanterne), qui suit ses mouvements en retard.

## Débattement des yeux dans la tête (lacet, tangage), en radians.
const EYE_RANGE := Vector2(0.42, 0.24)
## Place des pièces qui pendent (mêmes cotes que tools/pecheur/atelier.py) : barbe dans la mâchoire, le reste dans le buste.
const BEARD := Vector3(0.0, 0.04, -0.07)
const LANTERN_HOOK := Vector3(-0.085, 0.015, 0.205)
const SCARF_TOP := Vector3(-0.034, 0.545, -0.202)
const SCARF_MIDDLE := Vector3(-0.04, 0.406, -0.222)

## Regard au repos (tangage, lacet) : la part portée par la tête.
var head_look: Vector2 = Vector2.ZERO
## Un grand déplacement du regard : le pêcheur en profite pour cligner.
var wants_blink: bool = false
## Jambe d'appui au repos : -1 à gauche, 1 à droite.
var stance: float = 0.0

var _rng := RandomNumberGenerator.new()
var _time: float = 0.0
var _look: Vector2 = Vector2.ZERO
var _look_left: float = 0.5
var _head_x: Vector2 = Vector2.ZERO
var _head_y: Vector2 = Vector2.ZERO
var _eyes_now: Vector2 = Vector2.ZERO
var _dart: Vector2 = Vector2.ZERO
var _dart_left: float = 0.0
var _side: float = 1.0
var _side_left: float = 3.0
var _stance_sp: Vector2 = Vector2.ZERO
var _lantern_x: Vector2 = Vector2.ZERO
var _lantern_z: Vector2 = Vector2.ZERO
var _scarf_x: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _scarf_z: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _beard_x: Vector2 = Vector2.ZERO
var _beard_z: Vector2 = Vector2.ZERO
var _head_before: Vector3 = Vector3.ZERO


func _init(rng_seed: int) -> void:
	_rng.seed = rng_seed


## `calm` : 1 au repos, 0 en mouvement ou pendant un geste ; le regard revient alors devant.
func update(delta: float, calm: float) -> void:
	_time += delta
	wants_blink = false
	_look_left -= delta
	if _look_left <= 0.0:
		var next := Vector2(_rng.randfn(-0.05, 0.07), clampf(_rng.randfn(0.0, 0.34), -0.62, 0.62))
		if _rng.randf() < 0.35:  # souvent, il ne fait que corriger un peu son regard
			next = _look + Vector2(_rng.randfn(0.0, 0.03), _rng.randfn(0.0, 0.08))
		wants_blink = next.distance_to(_look) > 0.28 and _rng.randf() < 0.7
		_look = next
		_look_left = _rng.randf_range(1.4, 5.0)
	# La tête part doucement et se pose sans rebond ; les yeux, eux, y sont déjà (voir eyes).
	_head_x = AnimMath.spring(_head_x, _look.x * 0.7 * calm, 0.75, 1.0, delta)
	_head_y = AnimMath.spring(_head_y, _look.y * 0.8 * calm, 0.75, 1.0, delta)
	head_look = Vector2(_head_x.x, _head_y.x)
	_side_left -= delta
	if _side_left <= 0.0:
		_side = -_side if _rng.randf() < 0.8 else _side * 0.3
		_side = signf(_side) * _rng.randf_range(0.65, 1.0)
		_side_left = _rng.randf_range(4.5, 10.0)
	_stance_sp = AnimMath.spring(_stance_sp, _side, 0.42, 0.9, delta)
	stance = _stance_sp.x


## Rotation des yeux dans la tête : ils devancent la tête vers `goal`, puis se recentrent quand elle arrive.
func eyes(delta: float, head_rot: Vector3, goal: Vector3, calm: float) -> Vector3:
	_dart_left -= delta
	if _dart_left <= 0.0:
		_dart = Vector2(_rng.randfn(0.0, 0.018), _rng.randfn(0.0, 0.035))
		_dart_left = _rng.randf_range(0.35, 1.6)
	var ahead := Vector2(goal.x - head_rot.x, goal.y - head_rot.y) + (_look - head_look) * calm + _dart
	ahead = Vector2(clampf(ahead.x, -EYE_RANGE.y, EYE_RANGE.y), clampf(ahead.y, -EYE_RANGE.x, EYE_RANGE.x))
	_eyes_now = _eyes_now.lerp(ahead, 1.0 - exp(-32.0 * delta))
	return Vector3(_eyes_now.x, _eyes_now.y, 0.0)


## Lanterne pendue au crochet du dos : elle reste d'aplomb, balance, et bute contre lui.
## `body` : base du buste dans le repère du pêcheur ; `thigh_back` : de combien la cuisse gauche part en arrière (0 à 1).
func lantern(delta: float, body: Basis, push: Vector3, thigh_back: float) -> Basis:
	_lantern_x = AnimMath.spring(_lantern_x, clampf(push.z * 0.055 - push.y * 0.05, -0.7, 0.5), 1.35, 0.10, delta)
	_lantern_z = AnimMath.spring(_lantern_z, clampf(-push.x * 0.05, -0.5, 0.5), 1.25, 0.10, delta)
	var plumb: Vector3 = body.inverse() * Vector3.DOWN
	var pitch: float = atan2(-plumb.z, -plumb.y) + _lantern_x.x
	var stop: float = 0.03 - 0.75 * thigh_back
	if pitch > stop:
		_lantern_x = Vector2(_lantern_x.x - (pitch - stop), minf(0.0, -_lantern_x.y * 0.25))
		pitch = stop
	return Basis.from_euler(Vector3(pitch, 0.0, clampf(atan2(plumb.x, -plumb.y) + _lantern_z.x, -0.6, 0.6)))


## Pans de l'écharpe : le haut suit le buste, le bas suit le haut avec du retard. [base du haut, base du bas].
func scarf(delta: float, body: Basis, push: Vector3, wind: float) -> Array[Basis]:
	var plumb: Vector3 = body.inverse() * Vector3.DOWN
	var flutter: float = sin(_time * 5.3) * 0.6 + sin(_time * 8.9 + 1.1) * 0.4
	var x: float = atan2(-plumb.z, -plumb.y) * 0.8 + push.z * 0.035 - push.y * 0.045 + absf(flutter) * 0.05 * wind
	var z: float = atan2(plumb.x, -plumb.y) * 0.8 - push.x * 0.05 + flutter * (0.012 + 0.07 * wind)
	_scarf_x[0] = _stop(AnimMath.spring(_scarf_x[0], clampf(x, -0.3, 0.8), 2.1, 0.32, delta), -0.015)
	_scarf_z[0] = AnimMath.spring(_scarf_z[0], clampf(z, -0.45, 0.45), 1.8, 0.28, delta)
	_scarf_x[1] = _stop(AnimMath.spring(_scarf_x[1], _scarf_x[0].x * 0.35 - _scarf_x[0].y * 0.10, 2.6, 0.30, delta), -0.03 - _scarf_x[0].x)
	_scarf_z[1] = AnimMath.spring(_scarf_z[1], _scarf_z[0].x * 0.3 - _scarf_z[0].y * 0.10, 2.3, 0.28, delta)
	return [Basis.from_euler(Vector3(_scarf_x[0].x, 0.0, _scarf_z[0].x)), Basis.from_euler(Vector3(_scarf_x[1].x, 0.0, _scarf_z[1].x))]


## Pointe de la barbe : elle traîne derrière les mouvements de la tête.
func beard(delta: float, head_rot: Vector3, push: Vector3) -> Basis:
	var turn: Vector3 = (head_rot - _head_before) / maxf(delta, 0.0001) if delta > 0.0 else Vector3.ZERO
	_head_before = head_rot
	_beard_x = AnimMath.spring(_beard_x, clampf(-turn.x * 0.07 - push.y * 0.05, -0.16, 0.2), 3.0, 0.35, delta)
	_beard_z = AnimMath.spring(_beard_z, clampf(turn.y * 0.05 - turn.z * 0.07, -0.2, 0.2), 2.8, 0.35, delta)
	return Basis.from_euler(Vector3(_beard_x.x, 0.0, _beard_z.x))


## Butée : l'étoffe rencontre le corps et perd son élan.
static func _stop(state: Vector2, low: float) -> Vector2:
	return Vector2(low, maxf(0.0, -state.y * 0.15)) if state.x < low else state
