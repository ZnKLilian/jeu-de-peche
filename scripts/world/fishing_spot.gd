class_name FishingSpot
extends RefCounted
## Emplacement de pêche signalé : où le pêcheur s'assoit, où l'on se tient pour s'y installer,
## portée du lancer et poids des espèces propres à ce spot.

var display_name: String = ""
## Pêcheur assis : origine au bord du siège, regard (-Z) vers l'eau.
var seat: Transform3D
## Point (au sol ou sur le ponton) où l'on se trouve pour s'installer et où l'on revient en se levant.
var approach: Vector3
## Distances de lancer (en mètres depuis le pêcheur), jauge à 0 % et à 100 %.
var cast_min: float = 5.0
var cast_max: float = 15.0
## Poids relatifs des espèces : identifiant → poids.
var weights: Dictionary = {}


func facing() -> Vector3:
	return -seat.basis.z


## Lacet qui fait regarder vers la terre (dos à l'eau), pour se relever.
func land_yaw() -> float:
	var land: Vector3 = seat.basis.z
	return atan2(-land.x, -land.z)
