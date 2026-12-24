class_name HaulFx
extends RefCounted
## Effets de la remontée : couronnes d'eau, débris, gouffre sous la ligne. Tout est calculé, rien n'est importé.

## Allure des grains : flocon mat, braise vive, goutte étirée par sa vitesse.
enum Look { FLAKE, EMBER, DROP }

const CROWN: Shader = preload("res://shaders/couronne.gdshader")
const PIT: Shader = preload("res://shaders/gouffre.gdshader")

static var _crown: ArrayMesh


## Une couronne d'eau de rayon `radius` et de hauteur `high`, qui retombe en `time` secondes.
static func crown(parent: Node, at: Vector3, radius: float, high: float, time: float = 1.5) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _crown_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pal: Palette = Palette.get_default()
	var m := ShaderMaterial.new()
	m.shader = CROWN
	m.set_shader_parameter(&"smoke", HaulEyes.smoke())
	m.set_shader_parameter(&"tint", pal.deep_glow_pale.darkened(0.12))
	m.set_shader_parameter(&"deep", pal.dread_fog)
	m.set_shader_parameter(&"seed", randf() * 9.0)
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = at
	mi.scale = Vector3(radius, high, radius)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(x: float) -> void: m.set_shader_parameter(&"grow", x), 0.0, 1.0, time)
	tw.tween_callback(mi.queue_free)


## Gerbe d'eau : des gouttes étirées par leur vitesse.
static func spray(parent: Node, at: Vector3, count: int, grain: float, radius: float, speed: float) -> void:
	burst(parent, at, Palette.get_default().deep_glow_pale, count, grain, radius, speed, 1.0, Look.DROP)


## Gerbe d'une seule poussée : `count` grains de taille `grain`, projetés de `radius`.
static func burst(parent: Node, at: Vector3, color: Color, count: int, grain: float, radius: float, speed: float,
		weight: float = 1.0, look: Look = Look.FLAKE, life: float = 2.0) -> void:
	var p := GPUParticles3D.new()
	p.amount = maxi(count, 1)
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.visibility_aabb = AABB(Vector3.ONE * -(radius + speed * 4.0), Vector3.ONE * (radius + speed * 4.0) * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = radius * 0.3
	pm.emission_ring_radius = radius
	pm.emission_ring_inner_radius = radius * 0.35
	pm.direction = Vector3.UP
	pm.spread = 38.0
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0.0, -9.8 * weight, 0.0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -240.0
	pm.angular_velocity_max = 240.0
	pm.scale_min = 0.35
	pm.scale_max = 1.5
	pm.color_ramp = DescentSet._fade_ramp()
	p.process_material = pm
	if look == Look.EMBER:
		p.draw_pass_1 = HaulEyes.ember_quad(grain * 0.7, color)
	elif look == Look.DROP:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		p.draw_pass_1 = _drop(grain, color)
	else:
		p.draw_pass_1 = _flake(grain, color)
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.restart()


## Ce qui s'échappe d'une chose qui cède.
static func spill(parent: Node, at: Vector3, kind: HaulTreasureData.Spill, size: float, glow: Color) -> void:
	var pal: Palette = Palette.get_default()
	var speed: float = 2.6 * sqrt(size)
	var grain: float = 0.05 + size * 0.016
	spray(parent, at, 110 + int(size * 22.0), grain * 0.7, size * 0.32, speed * 1.15)
	match kind:
		HaulTreasureData.Spill.MUD:
			burst(parent, at, pal.hamlet_soil.darkened(0.25), 70, grain * 1.8, size * 0.30, speed, 1.3)
		HaulTreasureData.Spill.SPLINTERS:
			burst(parent, at, pal.folk_wood, 70, grain * 1.5, size * 0.30, speed * 1.2, 1.0)
		HaulTreasureData.Spill.SPARKS:
			burst(parent, at, glow, 110, grain * 0.8, size * 0.25, speed * 1.2, 0.25, Look.EMBER, 2.8)
		HaulTreasureData.Spill.SHARDS:
			burst(parent, at, glow, 130, grain * 1.2, size * 0.30, speed * 1.4, 0.8, Look.EMBER, 2.4)
		HaulTreasureData.Spill.LEAVES:
			burst(parent, at, pal.ground_moss, 160, grain * 1.5, size * 0.42, speed * 0.9, 0.12, Look.FLAKE, 4.5)
		HaulTreasureData.Spill.PAGES:
			burst(parent, at, pal.folk_bone, 90, grain * 3.0, size * 0.30, speed * 0.9, 0.10, Look.FLAKE, 4.5)
		HaulTreasureData.Spill.PETALS:
			burst(parent, at, pal.deep_glow_ember.darkened(0.35), 170, grain * 1.4, size * 0.34, speed * 0.8, 0.10, Look.FLAKE, 4.5)
		HaulTreasureData.Spill.COINS:
			burst(parent, at, pal.folk_flame, 90, grain * 0.9, size * 0.26, speed * 1.2, 1.2, Look.EMBER, 2.2)
		HaulTreasureData.Spill.SLIME:
			burst(parent, at, pal.deep_glow_ember.darkened(0.55), 100, grain * 1.7, size * 0.30, speed, 1.4)
			burst(parent, at, glow, 50, grain * 0.7, size * 0.25, speed, 0.5, Look.EMBER, 2.2)


## Le gouffre sous la ligne. Renvoie sa matière : `power` (0 à 1), `tint`, `eyes`.
## `toward` : direction du pêcheur, pour que les yeux lui fassent face.
static func pit(parent: Node, at: Vector3, radius: float, toward: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = PIT
	m.render_priority = 20   # par-dessus l'eau, dont il prend la place
	m.set_shader_parameter(&"smoke", HaulEyes.smoke())
	m.set_shader_parameter(&"power", 0.0)
	m.set_shader_parameter(&"eye_tint", Palette.get_default().watcher_beam)
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = at
	mi.rotation.y = atan2(toward.x, toward.z)
	mi.scale = Vector3.ONE * radius
	return mi


## Goutte : un trait fin, posé dans le sens de sa course.
static func _drop(size: float, color: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.42, size * 3.2)
	var d := StandardMaterial3D.new()
	d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d.vertex_color_use_as_albedo = true
	d.cull_mode = BaseMaterial3D.CULL_DISABLED
	d.albedo_texture = Atmosphere._dot_texture(32, 0.0)
	d.albedo_color = Color(color.darkened(0.25), 0.55)
	q.material = d
	return q


static func _flake(size: float, color: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 0.72)
	var d := StandardMaterial3D.new()
	d.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d.vertex_color_use_as_albedo = true
	d.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	d.billboard_keep_scale = true
	d.albedo_texture = Atmosphere._dot_texture(32, 0.6)
	d.albedo_color = color
	q.material = d
	return q


static func _crown_mesh() -> ArrayMesh:
	if _crown == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SIDES: int = 48
		const ROWS: int = 7
		for j in ROWS + 1:
			for i in SIDES + 1:
				var a: float = TAU * i / float(SIDES)
				st.set_uv(Vector2(i / float(SIDES), j / float(ROWS)))
				st.add_vertex(Vector3(cos(a), j / float(ROWS), sin(a)))
		for j in ROWS:
			for i in SIDES:
				var k: int = j * (SIDES + 1) + i
				for v: int in [k, k + 1, k + SIDES + 2, k, k + SIDES + 2, k + SIDES + 1]:
					st.add_index(v)
		_crown = st.commit()
	return _crown
