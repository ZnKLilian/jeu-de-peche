class_name BossLantern
extends BossOrnament
## La lanterne du Passeur, l'esturgeon de la Rivière, pendue à la tige de fer plantée dans son museau (la tige, la
## cuirasse d'os et les oboles des noyés font partie du modèle). En phase 3 du combat elle vacille de plus en
## plus (`set_lit`) jusqu'à s'éteindre, et se rallume quand on le sort de l'eau.

## Crochet au bout de la tige, dans le repère du modèle (donné par tools/blockbench/poissons.py).
const HOOK := Vector3(0.8447, 0.1954, 0.0)
const LIGHT_ENERGY: float = 0.9
const SWING: float = 0.22          ## balancement de la lanterne (radians)

var _glow: MeshInstance3D
var _light: OmniLight3D
var _pendulum: Node3D
var _time: float = 0.0
var _blink: float = 0.0
var _rng := RandomNumberGenerator.new()


static func attach(fish_mesh: MeshInstance3D, _fish: FishData, world_scale: float) -> BossLantern:
	var l := BossLantern.new()
	l.name = "Lanterne"
	l._build(maxf(world_scale, 0.01))
	fish_mesh.add_child(l)
	return l


func _build(world_scale: float) -> void:
	var pal: Palette = Palette.get_default()
	var u: float = 1.0 / world_scale  # 1 m réel dans le repère du modèle
	# La lanterne pend au crochet et se balance (repère en mètres réels).
	_pendulum = Node3D.new()
	_pendulum.position = HOOK
	_pendulum.scale = Vector3.ONE * u
	add_child(_pendulum)
	var gb := LowPolyMesh.new()
	PondDecor.lantern(_pendulum, gb, Vector3.ZERO, pal).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
