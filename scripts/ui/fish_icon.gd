class_name FishIcon
extends Control
## Portrait d'une espèce, tiré de son modèle 3D (assets/ui/poissons, produits par tools/portraits).
## Pas encore pêchée : seulement son ombre.

const FOLDER: String = "res://assets/ui/poissons/"
## Encres passées de la planche, plus douces que le poisson en main.
const PLATE := Color(0.88, 0.84, 0.77)

var data: FishData
var discovered: bool = true
var _texture: Texture2D


func _init(fish: FishData = null, is_discovered: bool = true) -> void:
	data = fish
	discovered = is_discovered
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(150.0, 70.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if fish != null:
		_texture = load(FOLDER + String(fish.id) + ".png")


func _draw() -> void:
	if _texture == null:
		return
	var px: Vector2 = _texture.get_size()
	var fit: Vector2 = px * minf(size.x / px.x, size.y / px.y)
	draw_texture_rect(_texture, Rect2((size - fit) * 0.5, fit), false, PLATE if discovered else UITheme.shade(0.92))
