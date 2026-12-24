class_name EyeRules
extends RefCounted
## Règles des yeux du Guetteur : à la remontée, un œil par zone entamée. Sa valeur
## vient de la zone (DescentLayer, « Œil du Guetteur »), puis de ce qui s'est passé dedans : +1 pour une plongée ×2, +1
## pour une zone traversée sans accroc, -1 si la ligne a accroché ou est remontée, jamais sous ×1. La frénésie ne
## compte pas. Plus on est profond, plus un œil spécial risque de prendre la place. Dans les profondeurs
## (DescentLayer.deep), l'œil s'ouvre toujours doré : la chance y est déjà au plus haut. Fonctions pures, sans état.

enum Kind { PLAIN, TWIN, BLOOD, GOLD, BLIND }

const BLOOD: int = 10
## Aiguille rouillée : risque en plus, à chaque zone, d'un œil de sang.
const NEEDLE_RATE: float = 0.08
## Parts des yeux spéciaux, dans l'ordre jumeau, sang, doré, aveugle.
const SHARES: Array[float] = [0.3, 0.2, 0.3, 0.2]


## Ce qui s'est passé pendant la descente, zone par zone.
class Trail:
	extends RefCounted
	enum { PLUNGED = 1, SNAGGED = 2, WILD = 4 }
	var marks: PackedInt32Array
	var _map: DescentMap

	func _init(map: DescentMap) -> void:
		_map = map
		marks.resize(map.layers.size())

	## Une issue tirée : palier avant et après ; `wild` : pendant la frénésie.
	func note(out: DescentRules.Outcome, before: int, after: int, wild: bool) -> void:
		if wild:
			marks[slot(before)] |= WILD
		elif out == DescentRules.Outcome.DOUBLE:
			marks[slot(after)] |= PLUNGED
		elif before > 0 and (out == DescentRules.Outcome.SNAG or out == DescentRules.Outcome.UP):
			marks[slot(before)] |= SNAGGED

	func slot(level: int) -> int:
		return _map.layer_index(level)

	func has(k: int, mark: int) -> bool:
		return marks[k] & mark != 0


class Eye:
	extends RefCounted
	var kind: Kind = Kind.PLAIN
	var layer: DescentLayer
	var base: int = 1                       ## valeur à l'ouverture
	var value: int = 1                      ## valeur finale
	var steps: Array[Dictionary] = []       ## ce qui la fait bouger : { text, value }
	var closes: Array[int] = []             ## yeux que celui-ci ferme (œil de sang)
	var source: int = -1                    ## œil copié (œil jumeau)
	var closed: bool = false                ## fermé par un œil de sang : ne compte plus

	func shift(text: String, by: int) -> void:
		var next: int = maxi(value + by, 1)
		if next != value:
			value = next
			steps.append({"text": text, "value": value})


## Nombre d'yeux au palier `level`.
static func count(level: int, map: DescentMap) -> int:
	return map.layer_index(level - 1) + 1 if level > 0 else 0


static func roll(level: int, trail: Trail, map: DescentMap, mods: DescentRules.Mods, rng: RandomNumberGenerator) -> Array[Eye]:
	var out: Array[Eye] = []
	for k in count(level, map):
		var eye := Eye.new()
		eye.layer = map.layers[k]
		var u: float = rng.randf()
		var blood: float = NEEDLE_RATE if mods.needle > 0 else 0.0
		if eye.layer.deep:
			eye.kind = Kind.GOLD
		elif u < mods.twin:
			eye.kind = Kind.TWIN
		elif u < mods.twin + blood:
			eye.kind = Kind.BLOOD
		elif u < mods.twin + blood + eye.layer.eye_special:
			eye.kind = _special(rng)
		match eye.kind:
			Kind.PLAIN:
				eye.base = rng.randi_range(eye.layer.eye_min, eye.layer.eye_max)
				eye.value = eye.base
				if trail.has(k, Trail.PLUNGED):
					eye.shift("plongée", 1)
				if trail.has(k, Trail.SNAGGED):
					if not mods.tame:
						eye.shift("accroc", -1)
				elif not trail.has(k, Trail.WILD) and (level >= map.bottom() if k == map.layers.size() - 1 else level > map.start(k + 1)):
					eye.shift("sans accroc", 1)
			Kind.TWIN:
				eye.base = 2
				for i in out.size():
					if not out[i].closed and out[i].value >= eye.base:
						eye.base = out[i].value
						eye.source = i
				eye.value = eye.base
			Kind.BLOOD:
				eye.base = maxi(BLOOD, mods.needle)
				eye.value = eye.base
				var open: Array[int] = []
				for i in out.size():
					if not out[i].closed and (out[i].value > 1 or out[i].kind == Kind.GOLD):
						open.append(i)
				# Au hasard ; avec l'Aiguille, les deux plus faibles (à égalité, le plus ancien).
				if mods.needle > 0:
					open.sort_custom(func(a: int, b: int) -> bool: return out[a].value < out[b].value if out[a].value != out[b].value else a < b)
				for n in mini(2 if mods.needle > 0 else 1, open.size()):
					var i: int = open.pop_at(0 if mods.needle > 0 else rng.randi_range(0, open.size() - 1))
					out[i].closed = true
					eye.closes.append(i)
		out.append(eye)
	return out


static func _special(rng: RandomNumberGenerator) -> Kind:
	var u: float = rng.randf()
	for k in SHARES.size():
		u -= SHARES[k]
		if u < 0.0:
			return (k + 1) as Kind
	return Kind.BLIND


## Chance de la remontée : le produit des yeux restés ouverts.
static func luck(eyes: Array[Eye]) -> float:
	var out: float = 1.0
	for e: Eye in eyes:
		if not e.closed:
			out *= e.value
	return out


## Ce que les yeux dorés font à l'or de la prise : ×2 pour un, ×3 pour deux.
static func gold(eyes: Array[Eye]) -> float:
	var out: float = 1.0
	for e: Eye in eyes:
		if e.kind == Kind.GOLD and not e.closed:
			out += 1.0
	return out


## Yeux imposés (essais) : un chiffre par œil ordinaire, ou une lettre : j(umeau), s(ang), d(oré), a(veugle).
static func forced(code: String, map: DescentMap, mods: DescentRules.Mods) -> Array[Eye]:
	var out: Array[Eye] = []
	for c: String in code.split(""):
		var eye := Eye.new()
		eye.layer = map.layers[mini(out.size(), map.layers.size() - 1)]
		match c:
			"j":
				eye.kind = Kind.TWIN
				eye.base = 2
				for i in out.size():
					if not out[i].closed and out[i].value >= eye.base:
						eye.base = out[i].value
						eye.source = i
			"s":
				eye.kind = Kind.BLOOD
				eye.base = maxi(BLOOD, mods.needle)
				for i in mini(2 if mods.needle > 0 else 1, out.size()):
					out[i].closed = true
					eye.closes.append(i)
			"d":
				eye.kind = Kind.GOLD
			"a":
				eye.kind = Kind.BLIND
			_:
				eye.base = maxi(int(c) - 1, 1)
		eye.value = eye.base
		if c.is_valid_int():
			eye.shift("sans accroc", int(c) - eye.base)
		out.append(eye)
	return out
