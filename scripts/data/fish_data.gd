class_name FishData
extends Resource
## Description d'une espèce : identité, économie et paramètres du modèle généré.

## Motifs dessinés par FishPattern. Les numéros sont écrits dans les .tres : ajouter à la fin seulement.
enum Pattern { NONE, STRIPES, SPOTS, SADDLES, PIKE, KOI, MIRROR, LATERAL, BLOTCHES, SCALES, STARS, MARBLE }
## Façons de se battre (voir FightModel). Les numéros sont écrits dans les .tres : ajouter à la fin seulement.
enum FightStyle { STEADY, FRETFUL, HEAVY, RUNNER, SHAKER, DIVER, SULKER, LEAPER, DRIFTER }

## Nom court et conseil de chaque façon de se battre (Aquapédia).
const FIGHT_STYLES: Dictionary = {
	FightStyle.STEADY: ["Régulier", "Des à-coups au hasard, sans surprise."],
	FightStyle.FRETFUL: ["Frétillant", "Petits à-coups très rapprochés : de petites pressions."],
	FightStyle.HEAVY: ["Poids mort", "La ligne se tend vite : mouline par petites touches."],
	FightStyle.RUNNER: ["Coureur", "Il file sans prévenir : lâche le moulinet et laisse-le tirer."],
	FightStyle.SHAKER: ["Coups de tête", "Rafales d'à-coups dans les deux sens, puis un répit."],
	FightStyle.DIVER: ["Plongeur", "Longues plongées : la zone descend, donne du fil."],
	FightStyle.SULKER: ["Se terre", "Il colle au fond : tiens la ligne plus tendue pour l'en décoller."],
	FightStyle.LEAPER: ["Sauteur", "Il jaillit hors de l'eau et la ligne mollit : mouline vite."],
	FightStyle.DRIFTER: ["Dérive", "La zone verte glisse loin d'un bord à l'autre."],
}

@export var id: StringName
@export var display_name: String
@export var rarity: StringName = &"commun"
@export var zone: StringName = &"etang"
@export var base_value: float = 5.0
## Boss de la zone : jamais tiré au hasard, il mord au lancer qui suit l'offrande (manche boss).
## Sa valeur suit le quota de la manche (EconomyManager.boss_value) et il se bat en trois phases (FightModel).
@export var boss: bool = false

@export_group("Boss")
## Message quand l'offrande l'appelle.
@export var boss_wake: String = ""
## Annonces, dans l'ordre : départ du combat, phase 2, phase 3, ligne perdue, pastille « en route », adieu après la prise (BOSS_CUE_*).
@export var boss_cues: PackedStringArray = PackedStringArray()
## Dernière phase : « plonge » vers le fond (la Vieille Mère) ou « remonte » le courant (le Passeur).
@export var boss_finale: StringName = &"plonge"

@export_group("Combat et taille")
## Durée du combat (en secondes) quand la tension reste dans la zone verte.
@export_range(1.0, 15.0) var fight_duration: float = 3.0
## Force et fréquence des à-coups (0 = docile, 1 = très nerveux).
@export_range(0.0, 1.0) var fight_jerkiness: float = 0.3
## Façon de se battre, propre à l'espèce.
@export var fight_style: FightStyle = FightStyle.STEADY
## Poids ressenti au bout de la ligne (0 = léger, 1 = énorme) : la tension monte plus vite et redescend moins.
@export_range(0.0, 1.0) var fight_weight: float = 0.0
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
## Pupilles (transparent = pupilles sombres habituelles ; la Vieille Mère a l'œil laiteux, le Passeur l'œil ambré).
@export var eye_color: Color = Color(0.0, 0.0, 0.0, 0.0)

## Indices de `boss_cues`.
const BOSS_CUE_START: int = 0
const BOSS_CUE_PHASE2: int = 1
const BOSS_CUE_PHASE3: int = 2
const BOSS_CUE_LOST: int = 3
const BOSS_CUE_COMING: int = 4
const BOSS_CUE_FAREWELL: int = 5


## Annonce `k` de `boss_cues`, ou `fallback` si elle n'est pas écrite.
func boss_cue(k: int, fallback: String) -> String:
	return boss_cues[k] if k < boss_cues.size() and boss_cues[k] != "" else fallback
