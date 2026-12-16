class_name BossOrnament
extends Node3D
## Ce que porte un boss sur le dos, et qui s'éteint pendant la dernière phase du combat :
## les bougies de la Vieille Mère (BossCandles), la lanterne du Passeur (BossLantern).
## À poser comme enfant du modèle du poisson (repère du modèle : tête vers +X, dos vers +Y) ;
## `world_scale` est l'échelle de ce modèle, pour garder des objets de taille réelle.

## Paliers de lumière : COUNT = tout allumé, 0 = éteint.
const COUNT: int = 7

var lit: int = COUNT


## L'ornement du boss `fish`.
static func attach_for(fish_mesh: MeshInstance3D, fish: FishData, world_scale: float) -> BossOrnament:
	if fish.id == &"passeur":
		return BossLantern.attach(fish_mesh, fish, world_scale)
	return BossCandles.attach(fish_mesh, fish, world_scale)


## Palier de lumière, de COUNT (allumé) à 0 (éteint).
func set_lit(n: int) -> void:
	lit = clampi(n, 0, COUNT)
