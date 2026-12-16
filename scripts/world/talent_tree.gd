class_name TalentTree
extends Node3D
## Arbre des talents du village : un vieux chêne trapu au feuillage rond, une perle suspendue sous les
## feuilles pour chaque talent acheté (vingt-quatre en tout), une planche gravée et une lanterne au pied.
## Repère local : -Z est le devant (côté chemin), là où le joueur se tient pour ouvrir l'arbre.

@export var display_name: String = "Arbre des talents"

## Point (global) où le joueur se tient pour ouvrir l'arbre.
var approach: Vector3:
	get:
		return global_transform * Vector3(0.0, 0.0, -2.3)

var _pal: Palette
var _rng := RandomNumberGenerator.new()
## Une perle par talent (même ordre que EconomyManager.talents), cachée tant que le talent n'a pas de niveau.
var _pearls: Array[Node3D] = []
var _time: float = 0.0


func _ready() -> void:
	_pal = Palette.get_default()
	_rng.seed = 2424
	_build_tree()
	_build_pearls()
	EventBus.talent_bought.connect(func(_id: StringName, _lvl: int) -> void: refresh())
	EventBus.game_loaded.connect(refresh)
	refresh()


## Les perles suivent les talents achetés.
func refresh() -> void:
	var list: Array[TalentData] = EconomyManager.talents
	for i in _pearls.size():
		_pearls[i].visible = i < list.size() and EconomyManager.talent_level(list[i].id) > 0


func _process(delta: float) -> void:
	_time += delta
	# Les perles se balancent doucement au bout de leur fil.
	for i in _pearls.size():
		var p: Node3D = _pearls[i]
		if p.visible:
			p.rotation = Vector3(sin(_time * 1.3 + i) * 0.06, 0.0, cos(_time * 1.1 + i * 1.7) * 0.06)


func _build_tree() -> void:
	var b := LowPolyMesh.new()
	var bark: Color = _pal.wood.darkened(0.25)
	var leaf: Color = _pal.grass.darkened(0.18)
	# Racines qui plongent dans le sol, tronc trapu un peu tordu, trois grosses branches.
	for k in 5:
		var a: float = TAU * k / 5.0 + 0.3
		var out := Vector3(cos(a), 0.0, sin(a))
		LowPolyShapes.limb(b, out * 0.25 + Vector3(0.0, 0.45, 0.0), out * 1.05 + Vector3(0.0, -0.15, 0.0), 0.2, 0.08, 6, bark, _rng)
	var mid := Vector3(0.12, 1.7, 0.05)
	var top := Vector3(-0.05, 3.0, 0.0)
	LowPolyShapes.limb(b, Vector3(0.0, -0.2, 0.0), mid, 0.5, 0.4, 8, bark, _rng)
	LowPolyShapes.limb(b, mid, top, 0.4, 0.3, 8, bark, _rng)
	var arms: Array[Vector3] = [Vector3(1.5, 3.7, 0.4), Vector3(-1.4, 3.8, -0.3), Vector3(0.2, 4.2, 1.2)]
	for tip: Vector3 in arms:
		LowPolyShapes.limb(b, top - Vector3(0.0, 0.3, 0.0), tip, 0.24, 0.12, 6, bark, _rng)
	# Feuillage : grosses touffes rondes, plus claires sur le dessus.
	var crowns: Array[Vector4] = [
		Vector4(0.0, 4.6, 0.0, 1.9), Vector4(1.6, 4.1, 0.5, 1.35), Vector4(-1.5, 4.2, -0.3, 1.4),
		Vector4(0.3, 4.3, 1.4, 1.25), Vector4(-0.4, 4.0, -1.4, 1.2), Vector4(0.2, 5.5, -0.2, 1.2),
	]
	for c: Vector4 in crowns:
		var tone: Color = leaf.lightened(clampf((c.y - 4.0) * 0.12, 0.0, 0.15))
		LowPolyShapes.blob(b, Vector3(c.x, c.y, c.z), Vector3(c.w, c.w * 0.82, c.w), 1, tone, _rng, 0.12, 0.04)
	# Planche gravée au pied, tournée vers le chemin, et une lanterne posée sur une souche.
	var sign_at := Transform3D(Basis(Vector3.UP, 0.12), Vector3(-0.9, 0.0, -1.25))
	LowPolyShapes.limb(b, sign_at * Vector3(0.0, -0.1, 0.0), sign_at * Vector3(0.0, 1.0, 0.0), 0.06, 0.05, 6, _pal.wood, _rng)
	LowPolyShapes.beveled_box(b, Transform3D(sign_at.basis, sign_at * Vector3(0.0, 1.05, -0.04)), Vector3(0.9, 0.36, 0.05), 0.02,
		_pal.wood.lightened(0.3), _rng)
	for k in 3:
		var x: float = -0.25 + k * 0.25
		LowPolyShapes.blob(b, sign_at * Vector3(x, 1.05, -0.075), Vector3(0.06, 0.06, 0.015), 0, _pal.pearl.darkened(0.1), null, 0.0, 0.0,
			sign_at.basis)
	var stump := Vector3(0.95, 0.0, -1.15)
	LowPolyShapes.lathe(b, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.3, 0.0), Vector2(0.27, 0.42), Vector2(0.0, 0.42)]), 8,
		PackedColorArray([bark, _pal.wood.lightened(0.2)]), Transform3D(Basis.IDENTITY, stump), _rng)
	var glow := LowPolyMesh.new()
	var lamp := stump + Vector3(0.0, 0.42, 0.0)
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, lamp + Vector3(0.0, 0.03, 0.0)), Vector3(0.24, 0.05, 0.24), 0.01,
		_pal.rock.darkened(0.3), _rng)
	LowPolyShapes.beveled_box(glow, Transform3D(Basis.IDENTITY, lamp + Vector3(0.0, 0.2, 0.0)), Vector3(0.18, 0.28, 0.18), 0.01,
		_pal.flower_yellow, null)
	LowPolyShapes.beveled_box(b, Transform3D(Basis.IDENTITY, lamp + Vector3(0.0, 0.38, 0.0)), Vector3(0.26, 0.06, 0.26), 0.01,
		_pal.rock.darkened(0.3), _rng)
	LowPolyShapes.make_instance(self, b.commit(LowPolyShapes.MATTE))
	LowPolyShapes.make_instance(self, glow.commit(PondDecor.glow_material(_pal)), Transform3D.IDENTITY, false)
	var light := OmniLight3D.new()
	light.position = lamp + Vector3(0.0, 0.3, 0.0)
	light.light_color = _pal.sun.lerp(_pal.flower_yellow, 0.5)
	light.light_energy = 0.8
	light.omni_range = 3.0
	add_child(light)


## Vingt-quatre perles sous le feuillage, chacune au bout d'un fil.
func _build_pearls() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = _pal.pearl
	mat.emission_energy_multiplier = 0.15
	var mesh_b := LowPolyMesh.new()
	LowPolyShapes.blob(mesh_b, Vector3(0.0, -0.42, 0.0), Vector3(0.09, 0.09, 0.09), 1, _pal.pearl, null, 0.0, 0.02)
	LowPolyShapes.limb(mesh_b, Vector3.ZERO, Vector3(0.0, -0.34, 0.0), 0.008, 0.008, 4, _pal.text.lightened(0.4), null, 0.0, 0.0)
	var mesh: ArrayMesh = mesh_b.commit(mat)
	var count: int = maxi(EconomyManager.talents.size(), 24)
	for i in count:
		# Spirale dorée sous la couronne : les perles se répartissent sans se toucher.
		var a: float = float(i) * 2.39996
		var r: float = 0.7 + 1.6 * sqrt((float(i) + 0.5) / float(count))
		var at := Vector3(cos(a) * r, 3.35 - 0.25 * sin(float(i) * 1.7), sin(a) * r)
		var holder := Node3D.new()
		holder.position = at
		add_child(holder)
		LowPolyShapes.make_instance(holder, mesh, Transform3D.IDENTITY, false)
		holder.visible = false
		_pearls.append(holder)
