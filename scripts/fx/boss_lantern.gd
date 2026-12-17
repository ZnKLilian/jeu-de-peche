class_name BossLantern
extends BossOrnament
## Ce que porte le Passeur, l'esturgeon de la Rivière : une cuirasse de plaques osseuses (rangée du dos et
## rangées des flancs), des pièces de cuivre incrustées entre les plaques (les oboles des noyés), et une
## lanterne de passeur pendue à une tige de fer plantée dans son museau. En phase 3 du combat la lanterne
## vacille de plus en plus (`set_lit`) jusqu'à s'éteindre, et se rallume quand on le sort de l'eau.

const LIGHT_ENERGY: float = 0.9
const SWING: float = 0.22          ## balancement de la lanterne (radians)

var _glow: MeshInstance3D
var _light: OmniLight3D
var _pendulum: Node3D
var _time: float = 0.0
var _blink: float = 0.0
var _rng := RandomNumberGenerator.new()


static func attach(fish_mesh: MeshInstance3D, fish: FishData, world_scale: float) -> BossLantern:
	var l := BossLantern.new()
	l.name = "Lanterne"
	l._build(fish, maxf(world_scale, 0.01))
	fish_mesh.add_child(l)
	return l


func _build(fish: FishData, world_scale: float) -> void:
	var pal: Palette = Palette.get_default()
	_rng.seed = 5113
	var L: float = fish.length
	var H: float = L * fish.height_ratio
	var W: float = L * fish.width_ratio
	var u: float = 1.0 / world_scale  # 1 m réel dans le repère du modèle
	var b := LowPolyMesh.new()
	var bone: Color = pal.folk_bone.darkened(0.42)
	# Plaques osseuses : une rangée sur le dos, une sur chaque flanc.
	for row: float in [0.0, -1.4, 1.4]:
		var n: int = 13 if row == 0.0 else 17
		for i in n:
			var t: float = lerpf(0.17, 0.87, i / float(n - 1))
			var p: Dictionary = _surface(t, row, fish.head_bluntness, L, H, W)
			var size: float = (0.045 if row == 0.0 else 0.032) * (0.75 + 0.5 * sin(PI * t))
			var basis: Basis = LowPolyShapes.basis_from_y(p["normal"])
			LowPolyShapes.blob(b, p["at"], Vector3(size * 1.3, size * 0.75, size) * u, 0, bone.lightened(_rng.randf_range(0.0, 0.12)),
				_rng, 0.12, 0.03, basis)
	# Pièces de cuivre incrustées entre les plaques, quelques-unes vert-de-grisées.
	var copper: Color = pal.fisher_brass.lerp(pal.folk_paint, 0.35)
	for k in 11:
		var t: float = lerpf(0.24, 0.8, k / 10.0) + _rng.randf_range(-0.02, 0.02)
		var side: float = (0.7 if k % 2 == 0 else -0.7) + _rng.randf_range(-0.12, 0.12)
		var p: Dictionary = _surface(t, side, fish.head_bluntness, L, H, W)
		var tone: Color = copper.lerp(pal.grass, 0.35) if k % 4 == 3 else copper.lightened(_rng.randf_range(0.0, 0.15))
		var basis: Basis = LowPolyShapes.basis_from_y(p["normal"]) * Basis(Vector3.UP, _rng.randf() * TAU)
		LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05 * u, 0.0), Vector2(0.05 * u, 0.012 * u),
			Vector2(0.0, 0.014 * u)]), 7, PackedColorArray([tone]), Transform3D(basis, p["at"]), _rng, 0.03)
	# Tige de fer plantée dans le museau, recourbée vers l'avant.
	var iron: Color = pal.cloth_dark.darkened(0.15)
	var snout := Vector3(0.47 * L, H * 0.08, 0.0)
	var bend: Vector3 = snout + Vector3(0.12, 0.42, 0.0) * u
	var hook: Vector3 = bend + Vector3(0.22, 0.08, 0.0) * u
	LowPolyShapes.limb(b, snout - Vector3(0.04, 0.0, 0.0) * u, bend, 0.016 * u, 0.013 * u, 5, iron)
	LowPolyShapes.limb(b, bend, hook, 0.013 * u, 0.011 * u, 5, iron)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
	# La lanterne pend au crochet et se balance (repère en mètres réels).
	_pendulum = Node3D.new()
	_pendulum.position = hook
	_pendulum.scale = Vector3.ONE * u
	add_child(_pendulum)
	var lb := LowPolyMesh.new()
	var gb := LowPolyMesh.new()
	PondDecor.lantern(lb, gb, Vector3.ZERO, pal)
	LowPolyShapes.make_instance(_pendulum, lb.commit(LowPolyShapes.MATTE), Transform3D.IDENTITY, false)
	# Verre ambre et lueur retenue : vue de près pendant le combat, la lanterne commune virait au blanc.
	var glass: StandardMaterial3D = PondDecor.glow_material(pal).duplicate()
	glass.emission = pal.lamp_light
	glass.emission_energy_multiplier = 0.22
	_glow = LowPolyShapes.make_instance(_pendulum, gb.commit(glass), Transform3D.IDENTITY, false)
	_light = OmniLight3D.new()
	_light.light_color = pal.lamp_light
	_light.omni_range = 3.5
	_light.omni_attenuation = 1.4
	_light.light_specular = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, -0.3, 0.0)
	_pendulum.add_child(_light)
	set_lit(COUNT)


## Point de la peau à `t` (0 = queue, 1 = museau) et à l'angle `around` depuis le dos (radians), avec sa normale.
static func _surface(t: float, around: float, bluntness: float, L: float, H: float, W: float) -> Dictionary:
	var r: float = FishMeshBuilder.radius_at(t, bluntness)
	var at := Vector3((t - 0.5) * L, H * 0.5 * r * cos(around), W * 0.5 * r * sin(around))
	var normal := Vector3(0.0, cos(around) / maxf(H, 0.001), sin(around) / maxf(W, 0.001)).normalized()
	return {"at": at, "normal": normal}


func set_lit(n: int) -> void:
	super(n)
	_glow.visible = lit > 0
	_light.visible = lit > 0
	_light.light_energy = LIGHT_ENERGY * _strength()


## Part de lumière qui reste : la lanterne faiblit à mesure qu'elle vacille.
func _strength() -> float:
	return 0.35 + 0.65 * float(lit) / float(COUNT)


func _process(delta: float) -> void:
	_time += delta
	_pendulum.rotation = Vector3(0.05 * sin(_time * 1.3), 0.0, SWING * sin(_time * 1.7) + 0.06 * sin(_time * 4.1))
	if lit <= 0:
		return
	var shaky: float = 1.0 - float(lit) / float(COUNT)  # 0 : flamme franche ; près de 1 : elle va s'éteindre
	if GameOptions.reduce_flashes:
		_light.light_energy = LIGHT_ENERGY * _strength()
		_glow.visible = true
		return
	# Vacillement : petites baisses, et de plus en plus de trous noirs quand elle meurt.
	_blink = maxf(0.0, _blink - delta)
	if _blink <= 0.0 and _rng.randf() < shaky * shaky * delta * 6.0:
		_blink = _rng.randf_range(0.05, 0.12 + 0.2 * shaky)
	var wobble: float = 0.92 + 0.08 * sin(_time * 11.0) - shaky * 0.35 * absf(sin(_time * 23.0 + sin(_time * 7.0) * 3.0))
	_glow.visible = _blink <= 0.0
	_light.light_energy = 0.0 if _blink > 0.0 else LIGHT_ENERGY * _strength() * wobble
