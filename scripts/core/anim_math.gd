class_name AnimMath
extends RefCounted
## Outils d'animation procédurale : ressorts amortis stables et cinématique inverse à deux os.


## Lissage exponentiel indépendant de la cadence d'images.
static func damp(current: float, target: float, rate: float, dt: float) -> float:
	return lerpf(current, target, 1.0 - exp(-rate * dt))


static func damp_v(current: Vector3, target: Vector3, rate: float, dt: float) -> Vector3:
	return current.lerp(target, 1.0 - exp(-rate * dt))


## Ressort amorti (Euler implicite, stable quel que soit le pas de temps).
## `state` = (position, vitesse) ; renvoie le nouvel état. `freq` en Hz, `zeta` < 1 : léger rebond.
static func spring(state: Vector2, target: float, freq: float, zeta: float, dt: float) -> Vector2:
	var w: float = TAU * freq
	var f: float = 1.0 + 2.0 * dt * zeta * w
	var hoo: float = dt * w * w
	var hhoo: float = dt * hoo
	var inv: float = 1.0 / (f + hhoo)
	return Vector2((f * state.x + dt * state.y + hhoo * target) * inv, (state.y + hoo * (target - state.x)) * inv)


## Progression adoucie de 0 à 1 entre les instants a et b.
static func ramp(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## Bosse : 0 → 1 → 0 entre a et b.
static func bump(t: float, a: float, b: float) -> float:
	if t <= a or t >= b:
		return 0.0
	return sin(PI * (t - a) / (b - a))


## Enveloppe d'un geste de durée `dur` : montée en `fade_in`, descente en `fade_out`.
## Un vrai geste part vite et se pose lentement : la montée est plus vive au début qu'à la fin.
static func envelope(t: float, dur: float, fade_in: float, fade_out: float) -> float:
	var rise: float = pow(clampf(t / fade_in, 0.0, 1.0), 0.8)
	return smoothstep(0.0, 1.0, rise) * (1.0 - smoothstep(dur - fade_out, dur, t))


## Courbe passant par des clés (instant, x, y), sans cassure ; `t_in` et `t_out` sont les vitesses aux extrémités.
static func keyed(keys: Array[Vector3], t: float, t_in: Vector2, t_out: Vector2) -> Vector2:
	var n: int = keys.size()
	var k: int = 0
	while k < n - 2 and t > keys[k + 1].x:
		k += 1
	var a: Vector3 = keys[k]
	var b: Vector3 = keys[k + 1]
	var h: float = maxf(b.x - a.x, 0.0001)
	var ma: Vector2 = t_in if k == 0 else _key_slope(keys[k - 1], b)
	var mb: Vector2 = t_out if k == n - 2 else _key_slope(a, keys[k + 2])
	var u: float = clampf((t - a.x) / h, 0.0, 1.0)
	var u2: float = u * u
	var u3: float = u2 * u
	return Vector2(a.y, a.z) * (2.0 * u3 - 3.0 * u2 + 1.0) + ma * h * (u3 - 2.0 * u2 + u) \
		+ Vector2(b.y, b.z) * (3.0 * u2 - 2.0 * u3) + mb * h * (u3 - u2)


static func _key_slope(a: Vector3, b: Vector3) -> Vector2:
	return Vector2(b.y - a.y, b.z - a.z) / maxf(b.x - a.x, 0.0001)


## IK à deux os dans l'espace du parent de la chaîne.
## Renvoie [base du segment haut, base du segment bas] : chaque os pointe vers -Y local et plie autour de +X local.
## L'articulation du milieu (genou, coude) part vers `pole`. `axis_sign` choisit le sens de l'axe X des os,
## `twist` tourne le segment bas sur lui-même (poignet).
static func two_bone(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3,
		axis_sign: float, twist: float = 0.0) -> Array[Basis]:
	var d: Vector3 = target - root
	var dn: Vector3 = d.normalized() if d.length_squared() > 1e-8 else Vector3.DOWN
	var dist: float = clampf(d.length(), absf(l1 - l2) + 0.002, (l1 + l2) * 0.999)
	var k: Vector3 = dn.cross(pole)
	if k.length_squared() < 1e-6:
		k = dn.cross(Vector3.FORWARD if absf(dn.z) < 0.9 else Vector3.RIGHT)
	k = k.normalized()
	var a: float = acos(clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0))
	var upper_dir: Vector3 = dn.rotated(k, a)
	var joint: Vector3 = root + upper_dir * l1
	var lower_dir: Vector3 = (root + dn * dist - joint).normalized()
	var x: Vector3 = k * axis_sign
	var lower: Basis = bone_basis(lower_dir, x)
	if twist != 0.0:
		lower = lower * Basis(Vector3.UP, twist)
	return [bone_basis(upper_dir, x), lower]


## Base d'un os orienté selon `dir` (le long de -Y local), axe X proche de `x`.
static func bone_basis(dir: Vector3, x: Vector3) -> Basis:
	var y: Vector3 = -dir.normalized()
	var xx: Vector3 = x - y * x.dot(y)
	xx = xx.normalized() if xx.length_squared() > 1e-8 else y.cross(Vector3.BACK).normalized()
	return Basis(xx, y, xx.cross(y))


## Base dont l'axe +Y suit `dir` et dont l'axe -Z regarde au plus près de `minus_z`.
static func aim_y(dir: Vector3, minus_z: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var z: Vector3 = -(minus_z - y * minus_z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)
