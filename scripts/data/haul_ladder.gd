class_name HaulLadder
extends Resource
## Les choses arrachées au fond d'une carte, de la plus courante à la plus rare : une par rareté (Rarities.ORDER), sauf la
## dernière, toujours la main du Guetteur (WatcherHand).

@export var zone: StringName
@export var steps: Array[HaulTreasureData] = []

const DIR: String = "res://resources/tresors/%s.tres"


static func of(map_id: StringName) -> HaulLadder:
	var path: String = DIR % map_id
	return load(path if ResourceLoader.exists(path) else DIR % &"etang")
