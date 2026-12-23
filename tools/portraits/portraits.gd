extends Node
## Tire le portrait de chaque espèce depuis son vrai modèle 3D : profil, tête à droite, fond transparent,
## lumière chaude de lanterne d'un côté et lune froide de l'autre. L'interface s'en sert (FishIcon).
## À relancer quand un poisson change (il faut un écran, le mode sans affichage ne dessine rien) :
##   godot --path . res://tools/portraits/portraits.tscn

const OUT: String = "res://assets/ui/poissons/"
const PX := Vector2i(640, 300)


func _ready() -> void:
	var view := SubViewport.new()
	view.size = PX
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.68, 0.8)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	view.add_child(env)
	_light(view, Vector3(-42.0, 38.0, 0.0), Color(1.0, 0.86, 0.66), 1.5)
	_light(view, Vector3(-30.0, -140.0, 0.0), Color(0.6, 0.74, 1.0), 0.7)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0.0, 0.0, 6.0)
	view.add_child(cam)
	var all: Array = EconomyManager.species.values() + EconomyManager.bosses.values()
	for f: FishData in all:
		var fish: MeshInstance3D = FishModel.instance(f, [], 0.0)
		FishModel.set_shown(fish)
		var box: AABB = fish.mesh.get_aabb()
		# Même cadre pour tous : la longueur remplit l'image, sauf les poissons très hauts.
		cam.size = maxf(box.size.y * 1.12, box.size.x * 1.05 * PX.y / PX.x)
		cam.position = Vector3(box.get_center().x, box.get_center().y, 6.0)
		view.add_child(fish)
		for i in 4:
			await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(OUT + String(f.id) + ".png")
		fish.free()
	print("%d portraits" % all.size())
	get_tree().quit()


func _light(parent: Node, angles: Vector3, color: Color, energy: float) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = angles
	l.light_color = color
	l.light_energy = energy
	parent.add_child(l)
