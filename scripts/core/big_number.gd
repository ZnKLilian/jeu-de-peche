class_name BigNumber
extends RefCounted
## Grand nombre positif : mantisse dans [1 ; 10[ et exposant entier (0 s'écrit m = 0).
## Toutes les opérations renvoient un nouveau nombre ; aucun ne devient négatif.
## Affichage : sous 1 000 en entier, puis K, M, B (milliard), T, puis aa, ab, … az, ba, …

const PRECISION: int = 15  ## au-delà de cet écart d'exposants, le plus petit nombre est négligeable

var m: float = 0.0
var e: int = 0


static func of(v: float) -> BigNumber:
	var b := BigNumber.new()
	if v > 0.0 and is_finite(v):
		b.e = floori(log(v) / log(10.0))
		b.m = v / pow(10.0, b.e)
		b._normalize()
	return b


static func from_parts(mantissa: float, exponent: int) -> BigNumber:
	var b := BigNumber.new()
	b.m = maxf(mantissa, 0.0)
	b.e = exponent
	b._normalize()
	return b


## Lecture tolérante depuis une sauvegarde : [mantisse, exposant] ou un nombre.
static func from_save(v: Variant) -> BigNumber:
	if v is Array and (v as Array).size() == 2:
		return from_parts(float(v[0]), int(v[1]))
	if v is float or v is int:
		return of(float(v))
	return BigNumber.new()


func to_save() -> Array:
	return [m, e]


func copy() -> BigNumber:
	return from_parts(m, e)


func is_zero() -> bool:
	return m <= 0.0


func to_float() -> float:
	if is_zero():
		return 0.0
	if e > 300:
		return INF
	return m * pow(10.0, e)


func plus(o: BigNumber) -> BigNumber:
	if o.is_zero():
		return copy()
	if is_zero():
		return o.copy()
	var hi: BigNumber = self if e >= o.e else o
	var lo: BigNumber = o if e >= o.e else self
	var d: int = hi.e - lo.e
	if d > PRECISION:
		return hi.copy()
	return from_parts(hi.m + lo.m / pow(10.0, d), hi.e)


## Soustraction bornée à zéro.
func minus(o: BigNumber) -> BigNumber:
	if compare(o) <= 0:
		return BigNumber.new()
	var d: int = e - o.e
	if d > PRECISION:
		return copy()
	return from_parts(m - o.m / pow(10.0, d), e)


func times(f: float) -> BigNumber:
	if f <= 0.0 or is_zero():
		return BigNumber.new()
	var r := from_parts(m, e)
	var fe: int = floori(log(f) / log(10.0))
	r.m *= f / pow(10.0, fe)
	r.e += fe
	r._normalize()
	return r


func times_big(o: BigNumber) -> BigNumber:
	if is_zero() or o.is_zero():
		return BigNumber.new()
	return from_parts(m * o.m, e + o.e)


## -1, 0 ou 1.
func compare(o: BigNumber) -> int:
	if is_zero() and o.is_zero():
		return 0
	if is_zero():
		return -1
	if o.is_zero():
		return 1
	if e != o.e:
		return 1 if e > o.e else -1
	if is_equal_approx(m, o.m):
		return 0
	return 1 if m > o.m else -1


func ge(o: BigNumber) -> bool:
	return compare(o) >= 0


## Rapport self / o en flottant (utile pour les jauges et les logarithmes).
func ratio(o: BigNumber) -> float:
	if o.is_zero():
		return INF
	if is_zero():
		return 0.0
	return (m / o.m) * pow(10.0, clampi(e - o.e, -300, 300))


func format() -> String:
	if is_zero():
		return "0"
	if e < 3:
		return str(floori(m * pow(10.0, e) + 1e-6))
	var tier: int = e / 3
	var scaled: float = m * pow(10.0, e % 3)
	var digits: int = 2 if scaled < 10.0 else (1 if scaled < 100.0 else 0)
	# Arrondi vers le bas pour ne jamais afficher plus que ce qu'on possède.
	var p: float = pow(10.0, digits)
	scaled = floorf(scaled * p + 1e-6) / p
	var text: String = ("%." + str(digits) + "f") % scaled
	return "%s %s" % [text.replace(".", ","), suffix(tier)]


## Suffixe d'un palier de 10^3 : 1 → K, 2 → M, 3 → B, 4 → T, 5 → aa, 6 → ab…
static func suffix(tier: int) -> String:
	match tier:
		0:
			return ""
		1:
			return "K"
		2:
			return "M"
		3:
			return "B"
		4:
			return "T"
	var i: int = tier - 5
	return char(97 + (i / 26) % 26) + char(97 + i % 26)


func _normalize() -> void:
	if not is_finite(m) or m <= 0.0:
		m = 0.0
		e = 0
		return
	while m >= 10.0:
		m /= 10.0
		e += 1
	while m < 1.0:
		m *= 10.0
		e -= 1
	if e < -PRECISION:  # poussière : on la considère comme nulle
		m = 0.0
		e = 0
