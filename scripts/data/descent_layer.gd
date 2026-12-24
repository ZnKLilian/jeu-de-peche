class_name DescentLayer
extends Resource
## Une zone sous l'eau, traversée pendant la descente : son nom, son lieu, sa lumière et les poissons qu'on y accroche.

## Façon dont une lueur vit (pulse, dans shaders/descent_eau.gdshaderinc).
enum Beat { STEADY, BREATHES, HEART, FLICKERS }

@export var display_name: String
## Couleur du nom quand on y entre.
@export var tint: Color

@export_group("Lumière")
## Couleur de l'eau (brume), et force de la lumière ambiante : elle baisse de zone en zone.
@export var water: Color
@export_range(0.0, 1.0) var light: float = 0.55
## Clarté lointaine du gouffre, et d'où elle vient (-1 : d'en bas, 1 : d'en haut).
@export var abyss: Color
@export_range(-1.0, 1.0) var abyss_from: float = 0.0
## Rais de lune et reflets mouvants (près de la surface).
@export_range(0.0, 1.0) var rays: float = 0.0

@export_group("Lieu")
## Lieu sculpté : assets/models/descente/<place>.glb et .json (tools/descente/<place>.py, voir DescentPlace).
@export var place: StringName
## Hauteur de la zone, en paliers.
@export var span: int = 3
## Matière de ce qui sort des parois (racines, bras) : assets/textures/descente/<skin>_c.png.
@export var skin: StringName = &"ecorce"
## Ce qui luit : couleur et rythme ; et de combien le sol se gonfle (m).
@export var glow: Color = Color.WHITE
@export var beat: Beat = Beat.STEADY
@export var breathe: float = 0.0

@export_group("Œil du Guetteur")
## Fourchette de l'œil de cette zone à la remontée, avant bonus et malus (voir EyeRules).
@export var eye_min: int = 1
@export var eye_max: int = 3
## Risque qu'un œil spécial (jumeau, sang, doré, aveugle) prenne sa place.
@export_range(0.0, 1.0) var eye_special: float = 0.1

@export_group("Profondeurs")
## Au-delà du fond connu : sans la Ligne de crin noir, elle casse presque à coup sûr ; et les yeux y donnent de l'or.
@export var deep: bool = false

@export_group("Poissons")
## Espèces qui y vivent. Le rang tiré à la remontée est ramené entre le plus commun et le plus rare d'entre elles.
@export var species: Array[StringName] = []
