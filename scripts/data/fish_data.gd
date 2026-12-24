class_name FishData
extends Resource
## Description d'une espèce : identité, économie et paramètres du modèle généré.

## Motifs du flanc (la peinture elle-même est faite par tools/poissons/). Les numéros sont écrits dans les .tres : ajouter à la fin seulement.
enum Pattern { NONE, STRIPES, SPOTS, SADDLES, PIKE, KOI, MIRROR, LATERAL, BLOTCHES, SCALES, STARS, MARBLE }

@export var id: StringName
@export var display_name: String
@export var rarity: StringName = &"commun"
@export var zone: StringName = &"etang"
@export var base_value: float = 5.0
## Boss du lieu : jamais tiré au hasard. Une fois l'offrande posée (manche boss), il attend au fond, à la profondeur
## de sa tanière (DescentMap.boss_lair). Sa valeur suit le quota de la manche (EconomyManager.boss_value).
@export var boss: bool = false

@export_group("Boss")
## Message quand l'offrande l'appelle.
@export var boss_wake: String = ""
## Annonces, dans l'ordre des BOSS_CUE_* : il mord, la ligne casse, tampon « en route », adieu après la prise.
@export var boss_cues: PackedStringArray = PackedStringArray()

@export_group("Taille")
@export var size_min_cm: float = 15.0
@export var size_max_cm: float = 30.0
## Poids en kg = facteur × (longueur en m)³.
@export var weight_factor: float = 12.0

@export_group("Forme")
@export_range(0.2, 4.0) var length: float = 0.8
@export_range(0.1, 0.8) var height_ratio: float = 0.32
@export_range(0.05, 0.5) var width_ratio: float = 0.14
@export_range(0.0, 1.0) var head_bluntness: float = 0.5
@export_range(0.0, 1.0) var tail_fork: float = 0.5
@export_range(0.0, 1.5) var dorsal_size: float = 0.6
@export_range(0.2, 0.8) var dorsal_position: float = 0.5
@export var pattern: Pattern = Pattern.NONE
## Longueur des barbillons, en parts de la longueur du corps (0 = aucun).
@export_range(0.0, 0.5) var barbels: float = 0.0

@export_group("Couleurs")
@export var color_back: Color
@export var color_side: Color
@export var color_belly: Color
@export var color_fin: Color
@export var color_pattern: Color
## Clarté moyenne du flanc peint (écrite par tools/poissons/faire.py) : les mutations relisent la peinture autour d'elle.
@export_range(0.01, 1.0) var tone: float = 0.3
## Pupilles (transparent = pupilles sombres habituelles ; la Vieille Mère a l'œil laiteux, le Passeur l'œil ambré).
@export var eye_color: Color = Color(0.0, 0.0, 0.0, 0.0)

## Indices de `boss_cues`.
const BOSS_CUE_BITE: int = 0
const BOSS_CUE_LOST: int = 1
const BOSS_CUE_COMING: int = 2
const BOSS_CUE_FAREWELL: int = 3

## Annonce `k` de `boss_cues`, ou `fallback` si elle n'est pas écrite.
func boss_cue(k: int, fallback: String) -> String:
	return boss_cues[k] if k < boss_cues.size() and boss_cues[k] != "" else fallback
