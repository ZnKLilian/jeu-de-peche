class_name HaulTreasureData
extends Resource
## Une chose que la ligne arrache au fond pendant la remontée : une par degré de chance (HaulLadder).

## Ce qui s'en échappe quand elle cède.
enum Spill { WATER, MUD, SPLINTERS, SPARKS, SHARDS, LEAVES, PAGES, PETALS, COINS, SLIME }
## Trace qu'elle laisse à l'ombre de poisson (HaulShade). Même ordre que dans shaders/ombre_corps.gdshaderinc.
enum Trace { SCALES, PLATES, FINS, VEIL, HULL, TOLL, RIBS, LANTERN, TENDRILS, EYES, JAW, CRACK, BELLY, MANE, PEARL, RUNES, CRYSTALS, HEART,
	GHOSTS, STRINGS, GAZE, SOURCE }

## Modèle sculpté (assets/models/tresors/, produit par tools/tresors/).
@export var model: StringName
@export var display_name: String
## Petite phrase au-dessus du nom.
@export var cue: String
## Ce qu'elle fait à l'ombre de poisson, dit au moment où la trace s'ouvre.
@export var deed: String
@export var trace: Trace = Trace.SCALES
## Hauteur hors de l'eau, à peu près (m).
@export var size: float = 4.0
@export var spill: Spill = Spill.WATER
## Lueur propre : couleur, force (0 : aucune), et part qui bat comme un cœur.
@export var glow: Color = Color.WHITE
@export var power: float = 0.0
@export_range(0.0, 1.0) var beat: float = 0.0
## Son quand elle crève la surface.
@export var sound: StringName = &"grincement"
@export var pitch: float = 1.0
## Balancement au bout de la ligne, et rotation sur elle-même (tours par seconde).
@export var sway: float = 0.10
@export var spin: float = 0.0
