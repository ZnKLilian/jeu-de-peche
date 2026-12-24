extends Node
## Tests headless :  godot --headless --path . res://tests/test_runner.tscn
## Grands nombres, formules (coûts, paliers, valeur), prises et achats, aller-retour de sauvegarde,
## table des raretés (10 millions de tirages), mutations, Aquapédia, anciennes sauvegardes refusées,
## run (manches, lancers, quota, victoire, défaite, sauvegarde au début de la manche),
## méta du village (perles, talents, conditions, déblocages, défis, pêcheurs de départ).

var _failures: int = 0
var _checks: int = 0
# Autoloads, récupérés dans l'arbre (leurs noms globaux ne sont pas connus d'un script lancé avec -s).
var GS: Node
var EM: Node
var SM: Node
var RS: Node
var MM: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	GS = get_tree().root.get_node_or_null(^"GameState")
	EM = get_tree().root.get_node_or_null(^"EconomyManager")
	SM = get_tree().root.get_node_or_null(^"SaveManager")
	RS = get_tree().root.get_node_or_null(^"RunState")
	MM = get_tree().root.get_node_or_null(^"MetaManager")
	if GS == null or EM == null or SM == null or RS == null or MM == null:
		printerr("Autoloads introuvables.")
		get_tree().quit(1)
		return
	_test_big_number()
	_test_upgrade_formulas()
	_test_catch_value()
	_test_catch_and_buy()
	_test_save_roundtrip()
	_test_rarity_table()
	_test_mutations()
	_test_collection()
	_test_old_saves()
	_test_run_rules()
	_test_run_rounds()
	_test_run_save()
	_test_mod_menu()
	_test_shop()
	_test_item_effects()
	_test_meta_data()
	_test_conditions()
	_test_talents()
	_test_unlocks_and_challenges()
	_test_fishers()
	_test_meta_save()
	_test_village_hud()
	_test_run_cycle()
	_test_fisher_model()
	_test_fisher_animations()
	_test_footsteps()
	_test_sounds()
	_test_walkable_shore()
	_test_pond_life()
	_test_night()
	_test_watcher_pressure()
	_test_gear_looks()
	_test_fish_patterns()
	_test_boss()
	_test_descent_rules()
	_test_eyes()
	_test_river()
	print("\n%d vérifications, %d échec(s)." % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("ÉCHEC : ", what)


func _near(a: float, b: float, tol: float = 1e-6) -> bool:
	return absf(a - b) <= tol * maxf(1.0, absf(b))


## Aucun bras ne traverse le corps, dans aucune animation, et aucun bras ne se retourne d'un coup.
func _test_fisher_animations() -> void:
	var lab := Node3D.new()
	add_child(lab)
	for kind: String in FisherLab.KINDS:
		var m: Dictionary = FisherLab.measure(lab, kind)
		_check(m["depth"] < 0.006, "pêcheur « %s » : bras hors du corps (%.1f mm à %.2f s)" % [kind, m["depth"] * 1000.0, m["depth_at"]])
		_check(m["jerk"] < deg_to_rad(30.0), "pêcheur « %s » : bras sans à-coup (%.0f° à %.2f s)" % [kind, rad_to_deg(m["jerk"]), m["jerk_at"]])
	var seated := Fisher.new()
	lab.add_child(seated)
	seated.set_process(false)
	var closest := {"d": INF}
	FisherLab.simulate(seated, "sit_cast", 1.0, func(x: Fisher) -> void:
		closest["d"] = minf(closest["d"], x.left_arm_rod_distance()))
	_check(closest["d"] > 0.065, "pêcheur assis : avant-bras gauche à côté de la canne (%.0f mm)" % (closest["d"] * 1000.0))
	lab.queue_free()


## Le maillage souple du pêcheur suit toutes les articulations, dans un budget de triangles.
func _test_fisher_model() -> void:
	var f := Fisher.new()
	add_child(f)
	var joints: Array[Node3D] = [f._pelvis, f._upper, f._head, f._hat, f._face["jaw"], f._face["mouth"], f._face["beard"], f._lantern_hook]
	for list: Array in [f._hips, f._knees, f._ankles, f._flaps, f._shoulders, f._caps, f._elbows, f._wrists,
			f._face["lids"], f._face["eyes"], f._scarf, f._face["brows"], f._face["stache"]]:
		joints.append_array(list)
	for hand: Dictionary in f._hands:
		for finger: Array in hand["fingers"]:
			joints.append_array(finger)
		joints.append_array(hand["thumb"])
	var dressed: int = 0
	for n: Node3D in joints:
		dressed += int(f._model.is_bound(n))
	_check(joints.size() == 62 and dressed == joints.size(), "pêcheur : %d articulations suivies sur %d" % [dressed, joints.size()])
	_check(f.triangle_count < 90000, "pêcheur : budget de triangles (%d)" % f.triangle_count)
	f.set_head_visible(false)
	_check(not f._model.part(&"tete").visible and f._model.part(&"corps").visible, "pêcheur : tête cachée à la 1re personne, corps visible")
	f.queue_free()


## Course : le pied posé recule exactement à la vitesse du sol (il ne glisse pas) et il existe une phase de vol.
func _test_run_cycle() -> void:
	var f := Fisher.new()
	add_child(f)
	f.set_process(false)
	var cycle: float = 3.8
	var a: Vector3 = f._run_foot(0.05, cycle)
	var b: Vector3 = f._run_foot(0.1, cycle)
	_check(absf((a.x - b.x) - 0.05 * cycle) < 0.02, "course : pied d'appui planté au sol")
	for edge: float in [Fisher.RUN_BETA, 1.0]:
		var before: Vector3 = f._run_foot(edge - 0.0005, cycle)
		var after: Vector3 = f._run_foot(fposmod(edge + 0.0005, 1.0), cycle)
		_check(before.distance_to(after) < 0.02, "course : raccord appui-envol sans saut")
	_check(Fisher.RUN_BETA < 0.5, "course : phase de vol entre deux appuis")
	f.queue_free()


## Un bruit par appui : deux par cycle, en marche comme en course, aucun à l'arrêt.
func _test_footsteps() -> void:
	for kind: String in ["walk", "run", "idle"]:
		var f := Fisher.new()
		add_child(f)
		f.set_process(false)
		var n := {"steps": 0}
		f.footstep.connect(func(_run: float, _strength: float) -> void: n["steps"] += 1)
		var seconds := {"t": 0.0}
		FisherLab.simulate(f, kind, 1.0, func(_x: Fisher) -> void: seconds["t"] += FisherLab.DT)
		var rate: float = float(n["steps"]) / maxf(seconds["t"], 0.01)
		if kind == "idle":
			_check(n["steps"] == 0, "pas : silence à l'arrêt (%d)" % n["steps"])
		else:
			_check(rate > 1.2 and rate < 3.8, "pas « %s » : cadence naturelle (%.2f par seconde)" % [kind, rate])
		f.queue_free()


## Sons générés : audibles, sans saturation ; boucles d'ambiance sans claquement au raccord.
func _test_sounds() -> void:
	var am: Node = get_tree().root.get_node(^"AudioManager")
	var list: Dictionary = am._streams.duplicate()
	list[&"vent"] = am._wind.stream
	list[&"clapotis"] = am._water.stream
	list[&"grillons"] = am._crickets.stream
	for k in am._songs.size():
		list[StringName("oiseau_%d" % k)] = am._songs[k]
	for id: StringName in list:
		var wav: AudioStreamWAV = list[id]
		var peak: int = 0
		var biggest_jump: int = 0
		var prev: int = wav.data.decode_s16(wav.data.size() - 2)
		var seam: int = absi(wav.data.decode_s16(0) - prev)
		for i in range(0, wav.data.size(), 2):
			var v: int = wav.data.decode_s16(i)
			peak = maxi(peak, absi(v))
			biggest_jump = maxi(biggest_jump, absi(v - prev)) if i > 0 else 0
			prev = v
		_check(peak > 1200 and peak < 32767, "son « %s » : niveau correct (%d)" % [id, peak])
		if wav.loop_mode == AudioStreamWAV.LOOP_FORWARD:
			_check(seam <= biggest_jump, "boucle « %s » : raccord invisible (%d pour %d)" % [id, seam, biggest_jump])


## La mise en scène rend toujours le temps normal, même coupée en plein ralenti.
## Le décor ne coupe aucun chemin : depuis le ponton, on atteint à pied chaque lieu et tout le tour de l'étang.
func _test_walkable_shore() -> void:
	var zone := PondZone.new()
	add_child(zone)
	_check(zone.thickets >= 20, "étang : fourrés semés sur le sol nu (%d)" % zone.thickets)
	const STEP: float = 0.25
	var start: Vector3 = zone.spots[0].approach
	var origin := Vector2(start.x, start.z)
	var seen: Dictionary = {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			var p: Vector2 = origin + Vector2(n) * STEP
			if not seen.has(n) and p.distance_to(zone.pond_center) < 62.0 and zone.can_stand(p):
				seen[n] = true
				queue.append(n)
	var porch: Vector3 = zone.cabin_xform * Vector3(-0.9, 0.0, -5.2)
	var goals: Dictionary = {"comptoir": zone.stand.approach, "cabane": porch}
	for i in zone.spots.size():
		goals["poste %d" % (i + 1)] = zone.spots[i].approach
	for place: Dictionary in zone.village.places:
		goals["village : %s" % place["name"]] = place["approach"]
	for i in 48:
		var w: Vector2 = zone.walk_point(TAU * i / 48.0)
		goals["sentier %d" % i] = Vector3(w.x, 0.0, w.y)
	for id: StringName in zone.hamlet_sites:
		goals["chemin jusqu'au lieu : %s" % id] = (zone.hamlet_sites[id] as Transform3D).origin
	for goal: String in goals:
		var g: Vector3 = goals[goal]
		var cell := Vector2i(((Vector2(g.x, g.z) - origin) / STEP).round())
		var ok: bool = false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				ok = ok or seen.has(cell + Vector2i(dx, dy))
		_check(ok, "accessible à pied : " + goal)
	var inside: Vector3 = zone.cabin_xform.origin
	_check(not zone.can_stand(Vector2(inside.x, inside.z)), "on ne traverse pas la cabane")
	var board: Vector3 = (zone.village_sites[&"defis"] as Transform3D).origin
	_check(not zone.can_stand(Vector2(board.x, board.z)), "on ne traverse pas le tableau des défis")
	_check(zone.path_distance(Vector2(board.x, board.z)) > 1.5, "le tableau des défis est en retrait du sentier")
	var nave: Vector3 = zone.hamlet_sites[&"hameau"] * Vector3(0.0, 0.0, 11.0)
	_check(not zone.can_stand(Vector2(nave.x, nave.z)), "on ne traverse pas la chapelle du hameau")
	var barn: Vector3 = zone.hamlet_sites[&"ferme"] * Vector3(-1.0, 0.0, 7.0)
	_check(not zone.can_stand(Vector2(barn.x, barn.z)), "on ne traverse pas la grange")
	RS.clear()
	var places: Array[Dictionary] = zone.places()
	_check(places.size() == 6, "voyage rapide au village : six lieux")
	RS.start_run(3)
	var run_places: Array[Dictionary] = zone.places()
	_check(run_places.size() == zone.spots.size() + 1, "voyage rapide en run : les spots et l'étal")
	places.append_array(run_places)
	RS.clear()
	for place: Dictionary in places:
		var spot_at: Vector3 = place["at"]
		_check(zone.can_stand(Vector2(spot_at.x, spot_at.z)), "voyage rapide : on tient debout (%s)" % place["name"])
	for place: Dictionary in zone.village.places:
		_check(zone.village.place_near(place["approach"]) == place, "village : E devant %s ouvre ce lieu" % place["name"])
	# Folklore de la zone 1 : tout est posé (rien n'a manqué de place), et rien ne coupe le chemin (vérifié plus haut).
	var folk: FolkDecor = zone.folk
	var wanted := {"effigies": 4, "totems": 3, "autels": 2, "sechoirs": 1, "pierres": 6, "barques": 4,
		"poupees": 4, "empreintes": 4}
	for kind: String in wanted:
		_check(int(folk.counts.get(kind, 0)) >= int(wanted[kind]),
			"folklore : %s posés (%d, au moins %d)" % [kind, int(folk.counts.get(kind, 0)), int(wanted[kind])])
	_check(folk._watch_points.size() >= 8, "folklore : assez d'endroits où la silhouette peut guetter (%d)" % folk._watch_points.size())
	_check(folk._heads.size() == int(folk.counts["effigies"]), "folklore : chaque effigie a une tête qui tourne")
	_check(int(folk.counts["effigies"]) >= 12, "folklore : effigies nombreuses (%d)" % int(folk.counts["effigies"]))
	var far_effigies: int = 0
	var closest: float = INF
	for i in folk._effigy_points.size():
		var e: Vector2 = folk._effigy_points[i]
		if zone.pond_sdf(e) > 20.0:
			far_effigies += 1
		for j in range(i + 1, folk._effigy_points.size()):
			closest = minf(closest, e.distance_to(folk._effigy_points[j]))
	_check(far_effigies >= 8, "folklore : effigies éparpillées loin de l'étang (%d)" % far_effigies)
	_check(closest >= 6.0, "folklore : jamais deux effigies côte à côte (%.1f m)" % closest)
	# Hameau, ferme, cimetière et décor épars sur toute la carte.
	var hamlet: HamletDecor = zone.hamlet
	var built := {"maisons": 5, "chapelle": 1, "grange": 1, "tombes": 12, "arbres_morts": 20, "calvaires": 4, "cabanes": 1,
		"gibets": 1, "cranes": 4, "tas_de_bois": 4, "charrettes": 3, "meules": 4, "clotures": 5, "cairns": 3}
	for kind: String in built:
		_check(int(hamlet.counts.get(kind, 0)) >= int(built[kind]),
			"hameau : %s posés (%d, au moins %d)" % [kind, int(hamlet.counts.get(kind, 0)), int(built[kind])])
	_check(hamlet.perches.size() >= 30, "hameau : perchoirs pour les corbeaux (%d)" % hamlet.perches.size())
	_check(hamlet.bell_point.is_finite(), "hameau : la chapelle a sa cloche")
	_check(hamlet._windows.size() >= 3, "hameau : quelques fenêtres encore éclairées")
	_check(zone.life.owls.size() >= 3, "faune : des chouettes perchées (%d)" % zone.life.owls.size())
	# Abords : lieux du second plan posés et atteignables par leur chemin, carte garnie.
	var around: Dictionary = zone.surroundings.counts
	for kind: Array in [["maisons_pierre", 3], ["objets", 180], ["clotures", 150], ["plantes", 2500]]:
		_check(int(around[kind[0]]) >= int(kind[1]), "abords : %s (%d, au moins %d)" % [kind[0], int(around[kind[0]]), int(kind[1])])
	for id: StringName in PondZone.OUTER_SITES:
		var from: Vector2 = zone.walk_point(PondZone.OUTER_SITES[id][0])
		var heart: Vector3 = zone.outer_sites[id] * Vector3(0.0, 0.0, -float(PondZone.OUTER_SITES[id][2]) * PondZone.OUTER_DOOR)
		var shut: Array[int] = []
		for k in 101:
			if not zone.can_stand(from.lerp(Vector2(heart.x, heart.z), k / 100.0)):
				shut.append(k)
		_check(shut.is_empty(), "abords : le chemin jusqu'à « %s » est libre (bouché aux %% : %s)" % [id, shut])
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var calm: float = 0.0
	var tense: float = 0.0
	for k in 200:
		calm += FolkDecor.interval(60.0, 120.0, 0.35, r)
		tense += FolkDecor.interval(60.0, 120.0, 0.9, r)
	_check(tense < calm * 0.7, "folklore : présences et bruits plus fréquents en manche boss qu'au village")
	zone.free()


## Les animaux restent à leur place et réagissent à l'approche du joueur.
func _test_pond_life() -> void:
	var zone := PondZone.new()
	add_child(zone)
	var life: PondLife = zone.life
	var clear: int = 0
	var length: float = life.duck_path.get_baked_length()
	for i in 200:
		var p: Vector3 = life.duck_path.sample_baked(length * i / 200.0)
		if zone.is_free(Vector2(p.x, p.z), 0.3) and zone.pond_sdf(Vector2(p.x, p.z)) < -1.5:
			clear += 1
	_check(clear == 200, "canards : trajet dégagé (%d/200)" % clear)
	_check(life.heron.posts.size() == 4, "héron : quatre postes")
	for post: Vector3 in life.heron.posts:
		_check(zone.ground_height(Vector2(post.x, post.z)) < -0.1, "héron : les pieds dans l'eau")
	for i in 60 * 20:
		life.step(1.0 / 60.0)
	var old_post: int = life.heron.post
	life.walker = life.heron.position + Vector3(3.0, 0.0, 0.0)
	life.step(0.016)
	_check(life.heron.flying and life.heron.post != old_post, "héron : s'envole à l'approche")
	var frog: PondLife.Frog = life.frogs[5]
	life.walker = frog.position + Vector3(1.0, 0.0, 0.0)
	life.step(0.016)
	_check(frog.state == PondLife.Frog.JUMPING, "grenouille : saute à l'eau")
	var bird: PondLife.Songbird = life.songbirds[0]
	life.walker = bird.position + Vector3(1.5, 0.0, 0.0)
	life.step(0.016)
	_check(bird.flying, "corbeau du sentier : s'envole")
	life.walker = Vector3(0.0, 0.0, 1000.0)
	for i in 60 * 15:
		life.step(1.0 / 60.0)
	_check(not life.heron.flying and life.heron.position.distance_to(life.heron.posts[life.heron.post]) < 0.01, "héron : reposé")
	_check(frog.state == PondLife.Frog.HIDDEN, "grenouille : reste cachée un moment")
	for b: PondLife.Songbird in life.songbirds:
		var p := Vector2(b.position.x, b.position.z)
		_check(b.flying or (zone.can_stand(p) and absf(b.position.y - zone.ground_height(p)) < 0.15), "corbeau du sentier : posé au sol")
	zone.free()


## Le matériel change d'allure aux paliers, sans casser la canne ni la ligne qui y est attachée.
func _test_gear_looks() -> void:
	_check(GearLook.tier(0) == 0 and GearLook.tier(1) == 0 and GearLook.tier(2) == 1 and GearLook.tier(4) == 2
		and GearLook.tier(6) == 3 and GearLook.tier(8) == 4 and GearLook.tier(500) == 4, "allures : une tous les deux niveaux")
	var f := Fisher.new()
	add_child(f)
	var tip: Marker3D = f.rod_tip
	var parts: int = f._rod.find_children("*", "MeshInstance3D", true, false).size()
	var before: Vector3 = tip.global_position
	for t in GearLook.TIERS:
		var tiers: Dictionary = {}
		for u: UpgradeData in EM.upgrades:
			tiers[u.id] = t
		f.set_gear(tiers)
		_check(f._clover.visible == (t > 0), "allure %d : trèfle au chapeau" % t)
	_check(f.rod_tip == tip and tip.global_position.is_equal_approx(before), "allures : scion inchangé")
	_check(f._rod.find_children("*", "MeshInstance3D", true, false).size() == parts, "allures : pièces remplacées, pas ajoutées")
	f.free()
	var pal := Palette.get_default()
	for hook in GearLook.TIERS:
		for bait in GearLook.TIERS:
			_check(GearLook.tackle(pal, hook, bait).get_surface_count() == 1, "montage %d / %d" % [hook, bait])
	var creel := CreelBasket.new()
	add_child(creel)
	creel.place_at(Transform3D.IDENTITY)
	_check(creel._shown_fish == 0 and creel.visible, "bourriche vide au départ")
	for i in 4:
		creel.receive()
	_check(creel._shown_fish == 2, "bourriche : se remplit avec les prises")
	creel.free()


func _test_fish_patterns() -> void:
	for id: StringName in EM.species:
		var f: FishData = EM.species[id]
		_check(f.pattern != FishData.Pattern.NONE, "%s : un motif" % id)
		_check(ResourceLoader.exists(FishIcon.FOLDER + String(id) + ".png"), "%s : son portrait existe (tools/portraits)" % id)
		var mesh: Mesh = FishModel.mesh(f)
		_check(mesh != null and mesh.get_surface_count() == 1, "%s : son modèle existe" % id)
		_check(_triangles(mesh) < 34000, "%s : modèle raisonnable (%d triangles)" % [id, _triangles(mesh)])
		_check(FishModel.material(f).get_shader_parameter(&"albedo_texture") is Texture2D, "%s : sa peinture existe" % id)
		_check(FishModel.material(f, [&"dore"]) != FishModel.material(f) and FishModel.material(f, [&"geant"]) == FishModel.material(f),
			"%s : robe dorée, robe ordinaire du géant" % id)
		var box: AABB = mesh.get_aabb()
		_check(box.size.x > f.length and box.size.x < f.length * 1.45 and box.size.y < f.length * (f.height_ratio * 2.2 + 0.3),
			"%s : le modèle a la taille de sa fiche" % id)


## Descente : issues bien réparties, casse qui monte avec la profondeur, frénésie sans casse, effet du matériel,
## zones et espèces cohérentes, et un équilibre qui tient (un joueur prudent passe, la chance ne fait pas tout).
func _test_descent_rules() -> void:
	const BREAK: int = DescentRules.Outcome.BREAK
	var last: float = -1.0
	var ok: bool = true
	var strong := DescentRules.Mods.new()
	strong.line = 1.0
	strong.plunge = 1.0
	strong.steady = 0.9
	strong.clean = 0.9
	for lv in 25:
		for m: DescentRules.Mods in [null, strong]:
			var total: float = 0.0
			for p: float in DescentRules.chances(lv, false, m):
				total += p
				ok = ok and p >= 0.0
			ok = ok and is_equal_approx(total, 1.0)
		var c: Array[float] = DescentRules.chances(lv, false)
		ok = ok and c[BREAK] >= last
		last = c[BREAK]
	_check(ok, "descente : les chances font 100 %, la casse monte avec la profondeur")
	var wild: Array[float] = DescentRules.chances(12, true)
	_check(wild[BREAK] == 0.0 and wild[DescentRules.Outcome.UP] == 0.0, "descente : pendant la frénésie, rien ne casse")
	var bare: Array[float] = DescentRules.chances(10, false)
	var geared: Array[float] = DescentRules.chances(10, false, strong)
	_check(_near(geared[BREAK], bare[BREAK] * 0.5) and geared[DescentRules.Outcome.DOUBLE] > bare[DescentRules.Outcome.DOUBLE]
		and geared[DescentRules.Outcome.UP] < bare[DescentRules.Outcome.UP] and geared[DescentRules.Outcome.SNAG] < bare[DescentRules.Outcome.SNAG],
		"descente : le matériel agit sur les quatre issues")
	var hair := DescentRules.Mods.new()
	hair.deep = 24
	_check(DescentRules.chances(23, false, hair)[BREAK] < 0.5 and DescentRules.chances(24, false, hair)[BREAK] == DescentRules.DEEP_SNAP,
		"profondeurs : sans crin noir, la ligne casse presque à coup sûr")
	hair.hair = true
	_check(_near(DescentRules.chances(40, false, hair)[BREAK], DescentRules.HAIR_SNAP) and DescentRules.chances(40, true, hair)[BREAK] == 0.0,
		"profondeurs : avec le crin noir, elle tient")
	var safe := DescentRules.Mods.new()
	safe.safe = DescentRules.SAFE_LEVEL
	_check(DescentRules.chances(4, false, safe)[BREAK] == 0.0 and DescentRules.chances(5, false, safe)[BREAK] > 0.0,
		"descente : le premier lancer ne casse pas avant 16 m")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for zone: StringName in EM.ZONES:
		var map: DescentMap = EM.descent(zone)
		_check(map.zone == zone and map.layers.size() == 14 and map.deep_start() == 24 and map.boss_lair < map.deep_start(),
			"%s : quatorze zones sous l'eau, la tanière dans les sept premières" % zone)
		var found: Dictionary = {}
		for l: DescentLayer in map.layers:
			for id: StringName in l.species:
				found[id] = true
				_check(EM.species.has(id) and (EM.species[id] as FishData).zone == zone, "%s : %s y vit" % [l.display_name, id])
		_check(found.size() == EM.zone_species(zone).size(), "%s : chaque espèce vit quelque part" % zone)
		var inside: bool = true
		for i in 600:
			var lv: int = rng.randi_range(0, map.bottom())
			inside = inside and EM.draw_fish(zone, lv, rng.randi_range(0, 14), {}, rng).id in map.layer_at(lv).species
		for l: DescentLayer in map.layers:
			var own: Array = l.species.filter(func(id: StringName) -> bool: return map.layers.filter(func(o: DescentLayer) -> bool: return id in o.species).size() == 1)
			_check(not l.deep or own.size() == 2, "%s : deux poissons qu'on ne pêche que là" % l.display_name)
		_check(inside, "%s : on ne pêche que les poissons de la zone atteinte" % zone)
	var common: FishData = EM.draw_fish(&"etang", 1, 14, {}, rng)
	var deep_one: FishData = EM.draw_fish(&"etang", 54, 0, {}, rng)
	_check(common.rarity == &"rare" and EM.catch_rarity(common, 14) == &"guetteur" and EM.catch_rarity(deep_one, 0) == deep_one.rarity
		and Rarities.rank(deep_one.rarity) >= 12, "descente : la chance remonte un poisson plus rare, jamais moins que sa naissance")
	for zone: StringName in EM.ZONES:
		var from: int = Time.get_ticks_msec()
		var deep: DescentSet = DescentSet.for_map(EM.descent(zone))
		add_child(deep)
		deep.build()
		print("  dessous de %s construit en %d ms" % [zone, Time.get_ticks_msec() - from])
		_check(deep._zones.size() == 14 and deep.life._fish.size() > 30 and not deep.life._boss.is_empty() and deep.life._drowned.size() > 3,
			"%s : décor, poissons et boss sous l'eau" % zone)
		deep.free()
	# Des manches 1-A entières jouées à profondeur fixe : prudent, on passe souvent ; en visant le fond, rarement.
	var wins: Dictionary = {}
	var under: DescentMap = EM.descent(&"etang")
	for stop: int in [6, 24]:
		wins[stop] = 0
		for run in 300:
			var gold: float = 0.0
			for k in RS.CASTS:
				var trail := EyeRules.Trail.new(under)
				var lv: int = _simulated_dive(stop, rng, trail)
				if lv > 0:
					var eyes: Array[EyeRules.Eye] = EyeRules.roll(lv, trail, under, DescentRules.Mods.new(), rng)
					var luck: float = EyeRules.luck(eyes)
					var drawn: int = DescentRules.rank(luck, rng)
					var f: FishData = EM.draw_fish(&"etang", lv, drawn, {}, rng)
					gold += EM.base_worth(f, EM.catch_rarity(f, drawn)) * 1.06 * EyeRules.gold(eyes)
			wins[stop] += 1 if gold >= RS.quota_for(1).to_float() else 0
	print("  1-A : %d %% en s'arrêtant à 24 m, %d %% en visant le fond" % [wins[6] / 3, wins[24] / 3])
	_check(wins[6] > 200 and wins[24] < 90, "équilibre : la prudence paie en 1-A, viser le fond non")


## Joue une descente jusqu'au palier `stop` ; 0 si la ligne casse.
func _simulated_dive(stop: int, rng: RandomNumberGenerator, trail: EyeRules.Trail) -> int:
	var lv: int = DescentRules.PERFECT_LEVEL
	var streak: int = 0
	var wild: int = 0
	while lv < stop or wild > 0:
		var was: int = lv
		var mad: bool = wild > 0
		var got: DescentRules.Outcome = DescentRules.draw(lv, mad, rng)
		match got:
			DescentRules.Outcome.BREAK:
				return 0
			DescentRules.Outcome.UP:
				lv -= 1
			DescentRules.Outcome.SNAG:
				pass
			var out:
				lv = mini(lv + (2 if out == DescentRules.Outcome.DOUBLE else 1), 24)
				if wild > 0:
					wild -= 1
				else:
					streak += 1
					if streak == DescentRules.FRENZY_AT:
						wild = DescentRules.FRENZY_DIVES
						streak = 0
		trail.note(got, was, lv, mad)
		if lv >= 24:
			break
	return lv


## Yeux du Guetteur : fourchettes par zone, bonus, malus, yeux spéciaux et objets.
func _test_eyes() -> void:
	var map: DescentMap = EM.descent(&"etang")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var plain := DescentRules.Mods.new()
	var calm := EyeRules.Trail.new(map)
	_check(EyeRules.count(0, map) == 0 and EyeRules.count(3, map) == 1 and EyeRules.count(4, map) == 2 and EyeRules.count(24,
		map) == 7 and EyeRules.count(map.bottom(), map) == 14,
		"yeux : un par zone entamée")
	var abyss: Array[EyeRules.Eye] = EyeRules.roll(map.bottom(), EyeRules.Trail.new(map), map, plain, rng)
	_check(abyss.slice(7).all(func(e: EyeRules.Eye) -> bool: return e.kind == EyeRules.Kind.GOLD) and EyeRules.gold(abyss) >= 8.0,
		"yeux : dorés dans les profondeurs")
	var rough := EyeRules.Trail.new(map)
	rough.note(DescentRules.Outcome.SNAG, 4, 4, false)       # Vase : accroc
	rough.note(DescentRules.Outcome.DOUBLE, 5, 7, false)     # Barques : plongée
	rough.note(DescentRules.Outcome.DOUBLE, 9, 11, true)     # Village : pendant la frénésie, rien ne compte
	var tame := DescentRules.Mods.new()
	tame.tame = true
	var ok: bool = true
	var kinds: Dictionary = {}
	for i in 3000:
		for m: DescentRules.Mods in [plain, tame]:
			var eyes: Array[EyeRules.Eye] = EyeRules.roll(13, rough, map, m, rng)
			for k in eyes.size():
				var e: EyeRules.Eye = eyes[k]
				kinds[e.kind] = true
				ok = ok and e.value >= 1
				if e.kind == EyeRules.Kind.PLAIN:
					ok = ok and e.base >= map.layers[k].eye_min and e.base <= map.layers[k].eye_max
					var by: int = [1, 0 if m.tame else -1, 2, 0, 0][k]
					ok = ok and e.value == maxi(e.base + by, 1)
	_check(ok, "yeux : fourchette de la zone, +1 plongée, +1 sans accroc, -1 accroc (sauf Collyre), rien en frénésie")
	_check(kinds.size() == 5, "yeux : les quatre yeux spéciaux apparaissent")
	var eyes: Array[EyeRules.Eye] = EyeRules.forced("25j", map, plain)
	_check(EyeRules.luck(eyes) == 50.0 and eyes[2].source == 1, "œil jumeau : copie le plus fort")
	eyes = EyeRules.forced("35s", map, plain)
	_check(EyeRules.luck(eyes) == 50.0 and eyes[0].closed, "œil de sang : ×10, un œil fermé")
	eyes = EyeRules.forced("3dad", map, plain)
	_check(EyeRules.luck(eyes) == 3.0 and EyeRules.gold(eyes) == 3.0, "deux yeux dorés : or ×3, chance intacte")
	var needle := DescentRules.Mods.new()
	needle.needle = 15
	needle.twin = 0.15
	var blood: int = 0
	var twins: int = 0
	ok = true
	for i in 3000:
		eyes = EyeRules.roll(12, calm, map, needle, rng)
		for k in eyes.size():
			twins += 1 if eyes[k].kind == EyeRules.Kind.TWIN else 0
			if eyes[k].kind == EyeRules.Kind.BLOOD:
				blood += 1
				ok = ok and eyes[k].value == 15 and eyes[k].closes.size() <= 2
	_check(ok and blood > 800 and twins > 1500, "Aiguille et Miroir : yeux de sang et jumeaux plus fréquents")


func _triangles(mesh: Mesh) -> int:
	return (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


## Boss de l'étang (la Vieille Mère) : hors du tirage, appelé par l'offrande, la moitié du quota.
func _test_boss() -> void:
	var boss: FishData = EM.boss_of(&"etang")
	_check(boss != null and boss.boss and boss.id == &"vieille_mere", "boss de l'étang : la Vieille Mère")
	if boss == null:
		return
	_check(not EM.species.has(boss.id) and not boss in EM.zone_species(&"etang"), "boss : jamais tiré au hasard")
	_check(EM.fish_by_id(&"vieille_mere") == boss and EM.fish_by_id(&"gardon") == EM.species[&"gardon"], "boss : retrouvé par son nom")
	_check(boss.size_min_cm >= 300.0 and boss.size_max_cm <= 400.0 and boss.barbels >= 0.45, "boss : 3 à 4 m, longs barbillons")
	_check(_triangles(FishModel.mesh(boss)) < 40000, "boss : modèle raisonnable")
	var holder: MeshInstance3D = FishModel.instance(boss)
	add_child(holder)
	var candles := BossCandles.attach(holder, boss, 360.0 / 100.0 / boss.length)
	_check(candles.lit == BossOrnament.COUNT, "boss : bougies allumées au départ")
	candles.set_lit(2)
	var shown: int = 0
	for c: Node in candles.get_children():
		if c is MeshInstance3D and c.mesh == BossCandles._flame_mesh and (c as MeshInstance3D).visible:
			shown += 1
	_check(shown == 2, "boss : les bougies s'éteignent une à une (%d flammes)" % shown)
	holder.free()
	# Le Passeur, boss de la Rivière : esturgeon cuirassé, lanterne au museau.
	var passeur: FishData = EM.boss_of(&"riviere")
	_check(passeur != null and passeur.id == &"passeur" and passeur.boss and passeur.zone == &"riviere", "Passeur : boss de la Rivière")
	if passeur != null:
		_check(not EM.species.has(passeur.id) and not passeur in EM.zone_species(&"riviere"), "Passeur : jamais tiré au hasard")
		_check(passeur.size_min_cm >= 380.0 and passeur.size_max_cm <= 450.0, "Passeur : un esturgeon de 4 m")
		_check(passeur.boss_cues.size() == 4 and boss.boss_cues.size() == 4 and passeur.boss_wake != "", "boss : leurs annonces sont écrites")
		_check(_triangles(FishModel.mesh(passeur)) < 40000, "Passeur : modèle raisonnable")
		var ph: MeshInstance3D = FishModel.instance(passeur)
		add_child(ph)
		var orn: BossOrnament = BossOrnament.attach_for(ph, passeur, 410.0 / 100.0 / passeur.length)
		_check(orn is BossLantern and orn.lit == BossOrnament.COUNT, "Passeur : sa lanterne est allumée au départ")
		var glow: MeshInstance3D = (orn as BossLantern)._glow
		orn.set_lit(2)
		_check(glow.visible and orn.lit == 2, "Passeur : la lanterne vacille sans s'éteindre")
		orn.set_lit(0)
		_check(not glow.visible, "Passeur : la lanterne s'éteint")
		_check(FishModel.mesh(passeur).get_aabb().grow(0.02).has_point(BossLantern.HOOK), "Passeur : la lanterne pend au bout de sa tige")
		ph.free()
		var vh := MeshInstance3D.new()
		add_child(vh)
		_check(BossOrnament.attach_for(vh, boss, 1.0) is BossCandles, "Vieille Mère : toujours ses bougies")
		vh.free()

	# Offrande : seulement en manche boss, une fois par manche ; la valeur suit le quota.
	RS.clear()
	RS.start_run(5)
	_check(not RS.can_call_boss() and not RS.call_boss(), "offrande : pas en manche 1-A")
	RS.debug_goto(2)
	_check(RS.can_call_boss() and RS.call_boss() and RS.boss_called(), "offrande : la Vieille Mère est appelée en 1-B")
	_check(not RS.call_boss(), "offrande : une seule par manche")
	var saved: Dictionary = RS.to_save()
	RS.debug_keep()
	saved = RS.to_save()
	RS.from_save(saved)
	_check(RS.boss_called(), "offrande : retenue par la sauvegarde")
	RS.boss_over()
	_check(not RS.boss_called() and not RS.can_call_boss(), "boss : ne revient pas une fois pris ou perdu")
	var half: float = RS.quota.to_float() * EM.BOSS_SHARE
	var v_min: float = EM.boss_value(boss, boss.size_min_cm).to_float()
	var v_max: float = EM.boss_value(boss, boss.size_max_cm).to_float()
	_check(absf(v_min - half * 0.9) <= 1.0 and absf(v_max - half * 1.1) <= 1.0,
		"boss : vaut la moitié du quota (%.0f à %.0f pour %s)" % [v_min, v_max, RS.quota.format()])
	_check(v_max < RS.quota.to_float(), "boss : pas assez seule pour remplir le quota")
	RS.clear()
	GS.reset()


## La nuit ne finit jamais : couleurs fixes, la lune ne fait que glisser doucement.
## Zone 2 : la Rivière. Deux manches par zone, ses propres espèces, une carte où l'on tient debout,
## un courant (deux fois plus fort en manche boss).
func _test_river() -> void:
	_check(RS.zone_of(1) == &"etang" and RS.zone_of(2) == &"etang" and RS.zone_of(3) == &"riviere" and RS.zone_of(4) == &"riviere",
		"run : 1-A et 1-B à l'étang, 2-A et 2-B à la Rivière")
	var river_fish: Array[FishData] = EM.zone_species(&"riviere")
	_check(river_fish.size() == 28, "28 espèces dans la Rivière (%d)" % river_fish.size())
	var ranks: Dictionary = {}
	for f: FishData in river_fish:
		ranks[f.rarity] = true
		_check(EM.species.has(f.id) and EM.fish_by_id(f.id) == f, "rivière : %s retrouvé par son nom" % f.id)
	_check(ranks.size() == Rarities.ORDER.size() - 1 and not ranks.has(&"guetteur"), "rivière : des espèces de chaque rareté, sauf la dernière")
	var vandoise: FishData = EM.species.get(&"vandoise")
	var gardon: FishData = EM.species.get(&"gardon")
	_check(EM.base_worth(vandoise) > EM.base_worth(gardon) * 1.4,
		"rivière : les prises valent plus qu'à l'étang (zone)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var only_river: bool = true
	for i in 200:
		only_river = only_river and EM.debug_fish(&"riviere", rng).zone == &"riviere"
	_check(only_river, "rivière : le tirage ne sort que des poissons de la Rivière")
	RS.clear()
	_check(RS.current_strength() == 0.0 and RS.current_zone() == &"etang", "hors run : l'étang, pas de courant")
	RS.start_run(11)
	_check(RS.current_strength() == 0.0, "manche 1-A : eau dormante")
	RS.debug_goto(3)
	_check(RS.current_zone() == &"riviere" and RS.current_strength() == 1.0, "manche 2-A : à la Rivière, courant normal")
	RS.debug_goto(4)
	_check(RS.current_strength() == 2.0, "manche 2-B : courant deux fois plus fort")
	_check(RS.boss_fish() == EM.boss_of(&"riviere"), "manche 2-B : le boss est celui de la Rivière")

	# Carte : trois spots dans la zone Rivière, au-dessus de l'eau, lancers dans le courant.
	var zone := RiverZone.new()
	add_child(zone)
	_check(zone.map_id == &"riviere" and zone.spots.size() == 3, "rivière : trois spots")
	_check(zone.thickets >= 12, "rivière : fourrés semés sur le sol nu (%d)" % zone.thickets)
	for spot: FishingSpot in zone.spots:
		var bob: Vector3 = spot.seat.origin + spot.facing() * (spot.cast_min + spot.cast_max) * 0.5
		_check(spot.zone == &"riviere" and zone.pond_sdf(Vector2(bob.x, bob.z)) < -1.5,
			"rivière : %s lance dans l'eau" % spot.display_name)
		_check(zone.current_at(Vector2(bob.x, bob.z)).x > 0.3, "rivière : courant vers l'aval devant %s" % spot.display_name)
		for id: StringName in spot.weights:
			_check(EM.species.has(id) and (EM.species[id] as FishData).zone == &"riviere", "rivière : %s, affinité connue (%s)" % [spot.display_name, id])
	var land: Vector3 = zone.stand.approach
	_check(zone.current_at(Vector2(land.x, land.z)) == Vector2.ZERO, "rivière : pas de courant sur la rive")
	var arrive: Vector3 = zone.arrival["at"]
	_check(zone.is_on_dock(Vector2(arrive.x, arrive.z)), "rivière : la barque dépose au ponton")
	_check(zone.places().size() == 4, "rivière : voyage rapide vers les trois spots et le comptoir")
	var outline: Dictionary = zone.plan_outline()
	_check((outline["water"] as PackedVector2Array).size() > 40 and (outline["path"] as PackedVector2Array).size() > 20, "rivière : plan du voyage rapide")
	# À pied : depuis le débarcadère, on atteint chaque spot, le comptoir et tout le chemin de halage.
	const STEP: float = 0.5
	var origin := Vector2(arrive.x, arrive.z)
	var seen: Dictionary = {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			var p: Vector2 = origin + Vector2(n) * STEP
			if not seen.has(n) and absf(p.y - zone.center_z(p.x)) < 32.0 and zone.can_stand(p):
				seen[n] = true
				queue.append(n)
	var goals: Dictionary = {"comptoir": land}
	for spot: FishingSpot in zone.spots:
		goals[spot.display_name] = spot.approach
	for x: float in [-110.0, -80.0, -30.0, 20.0, 70.0, 110.0]:
		var w: Vector2 = zone.trail_point(x)
		goals["chemin de halage (x = %d)" % int(x)] = Vector3(w.x, 0.0, w.y)
	goals["lavoir"] = zone.lavoir_xform * Vector3(0.0, 0.0, 1.6)
	var bridge_u: Vector2 = (zone.bridge_ends[1] - zone.bridge_ends[0]).normalized()
	var shrine: Vector2 = zone.bridge_ends[0] - bridge_u * 4.2
	goals["ex-voto du pont"] = Vector3(shrine.x, 0.0, shrine.y)
	for goal: String in goals:
		var g: Vector3 = goals[goal]
		var cell := Vector2i(((Vector2(g.x, g.z) - origin) / STEP).round())
		var ok: bool = false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				ok = ok or seen.has(cell + Vector2i(dx, dy))
		_check(ok, "rivière : accessible à pied : " + goal)
	var across: Vector2 = zone.bank_point(0.0, -1.0) + zone.outward(0.0, -1.0) * 3.0
	_check(not zone.can_stand(across), "rivière : on ne traverse pas à pied jusqu'à la rive nord")
	# Folklore : lavoir, linceuls, moulin, pont rompu et ses ex-voto, lavandières.
	var folk: RiverFolk = zone.river_folk
	var c: Dictionary = folk.counts
	_check(int(c["lavoir"]) == 1 and int(c["moulin"]) == 1 and int(c["pont"]) == 1, "rivière : lavoir, moulin et pont rompu posés")
	_check(int(c["linceuls"]) >= 4, "rivière : des linceuls sèchent sur les berges (%d cordes)" % int(c["linceuls"]))
	_check(int(c["ex_voto"]) >= 8, "rivière : ex-voto des noyés sur le pont (%d)" % int(c["ex_voto"]))
	_check(int(c["lavandieres"]) == 5, "rivière : cinq lavandières (%d)" % int(c["lavandieres"]))
	var wheel: Node3D = folk._wheel
	var low_before: Vector3 = wheel.global_transform * Vector3(0.0, -2.0, 0.0)
	folk._process(0.4)
	var low_after: Vector3 = wheel.global_transform * Vector3(0.0, -2.0, 0.0)
	var flow: Vector2 = zone.downstream(RiverZone.MILL_X)
	_check(Vector2(low_after.x - low_before.x, low_after.z - low_before.z).dot(flow) < -0.05,
		"rivière : la roue du moulin tourne à contre-courant")
	# Une lavandière s'efface quand on approche, puis revient quand on s'est éloigné et qu'on ne la regarde plus.
	var cam := Camera3D.new()
	zone.add_child(cam)
	var walker := Node3D.new()
	zone.add_child(walker)
	folk.watch(cam, walker)
	folk.in_game = true
	var w0: Dictionary = folk.washers[0]
	var body: Node3D = w0["node"]
	walker.global_position = body.global_position + Vector3(3.0, 0.0, 0.0)
	cam.global_position = body.global_position + Vector3(0.0, 2.0, 6.0)
	cam.look_at(body.global_position)
	for i in 40:
		folk._process(0.1)
	_check(int(w0["state"]) == RiverFolk.Fig.GONE and not body.visible, "lavandière : elle s'efface quand on approche")
	walker.global_position = body.global_position + Vector3(0.0, 0.0, 60.0)
	cam.global_position = body.global_position + Vector3(0.0, 2.0, 40.0)
	cam.look_at(cam.global_position + Vector3(0.0, 0.0, 10.0))
	w0["wait"] = 0.05
	for i in 30:
		folk._process(0.1)
	_check(int(w0["state"]) == RiverFolk.Fig.SHOWN and body.visible and float(w0["alpha"]) > 0.0, "lavandière : elle revient quand on s'éloigne")
	var w1: Dictionary = folk.washers[1]
	_check(int(w1["state"]) != RiverFolk.Fig.SHOWN or float(w1["alpha"]) > 0.5, "lavandière : celle qu'on ne regarde pas reste")
	zone.free()

	RS.clear()


func _test_night() -> void:
	var pal := Palette.get_default()
	var worst: float = 0.0
	var prev: Dictionary = NightCycle.state_at(0.0)
	var always_night: bool = true
	for i in range(1, 3001):
		var s: Dictionary = NightCycle.state_at(i * 1.0)
		always_night = always_night and _near(s["night"], 1.0) and bool(s["moon"])
		worst = maxf(worst, maxf(absf(float(s["yaw"]) - float(prev["yaw"])), absf(float(s["height"]) - float(prev["height"]))))
		prev = s
	_check(always_night, "nuit : jamais de jour")
	_check(worst < 0.1, "nuit : la lune glisse sans à-coup (%.3f°/s)" % worst)
	var s0: Dictionary = NightCycle.state_at(0.0)
	_check((s0["sky"] as Color).is_equal_approx(pal.dread_sky) and (s0["light_color"] as Color).is_equal_approx(pal.dread_moon),
		"nuit : couleurs de la palette")
	# Lumière d'ambiance réelle (intensité × luminance de sa couleur) : sous celle de l'ancien jour (0,75 × ambiance du jour).
	var night_fill: float = float(s0["ambient"]) * (s0["ambient_color"] as Color).get_luminance()
	_check(float(s0["light"]) < 1.0 and night_fill < 0.75 * pal.ambient.get_luminance(),
		"nuit : plus sombre que l'ancien jour (ambiance %.2f)" % night_fill)
	# Le Guetteur : ses quatre morceaux et ses yeux existent ; son regard reste devant le joueur.
	for bone: StringName in [&"corps", &"tete", &"machoire", &"patte"]:
		_check(WatcherBody.mesh(bone) != null, "Guetteur : son modèle a une pièce « %s »" % bone)
	# On se tourne de 100° d'un coup : il plonge, ne change de place que caché, et remonte devant le nouveau regard.
	var w := SkyWatcher.new()
	w.dir = Vector2(0.0, -1.0)
	var jumped: bool = false
	var top: float = 0.0
	for k in 60 * 12:
		var before: Vector2 = w.dir
		var was: float = w.hidden
		w.relocate(Vector2(0.0, -1.0) if k < 60 else Vector2(0.0, -1.0).rotated(1.75), 0.75, 1.0 / 60.0)
		jumped = jumped or (absf(before.angle_to(w.dir)) > 0.01 and was < 1.0)
		top = maxf(top, w.hidden)
	_check(not jumped and top >= 1.0, "Guetteur : il ne change de place que caché derrière les montagnes")
	_check(w.hidden == 0.0 and absf(w.dir.angle_to(Vector2(0.0, -1.0).rotated(1.75))) < 0.2, "Guetteur : il se relève là où l'on regarde")
	w.free()
	_check(WatcherBody.EYES.size() >= 20, "Guetteur : plein d'yeux (%d)" % WatcherBody.EYES.size())
	var ahead_ok: bool = true
	for i in range(0, 4000):
		for b in 2:
			var sw: Vector2 = WatcherBeams.sweep(i * 0.5, b)
			ahead_ok = ahead_ok and sw.x > 20.0 and absf(sw.y) < sw.x * 1.2
	_check(ahead_ok, "faisceaux : le balayage reste devant le joueur")
	_check(WatcherBeams.SWEEP_GAIN < 0.6 and WatcherBeams.SWEEP_RADIUS < 1.0,
		"faisceaux : discrets quand ils balaient, pleine force seulement quand ils visent")


## La silhouette du ciel se dresse quand les lancers filent sans que le quota suive.
func _test_watcher_pressure() -> void:
	_check(_near(SkyWatcher.pressure(10, 10, 0.0, false), 0.0), "menace : nulle au premier lancer")
	_check(_near(SkyWatcher.pressure(0, 10, 1.0, false), 0.0), "menace : nulle quota atteint")
	_check(SkyWatcher.pressure(2, 10, 0.2, false) > SkyWatcher.pressure(6, 10, 0.2, false), "menace : monte quand les lancers filent")
	_check(SkyWatcher.pressure(4, 10, 0.1, false) > SkyWatcher.pressure(4, 10, 0.7, false), "menace : baisse quand le quota avance")
	_check(SkyWatcher.pressure(8, 8, 0.0, true) >= 0.35, "menace : jamais faible en manche boss")
	_check(SkyWatcher.pressure(0, 10, 0.0, false) <= 1.0, "menace : plafonnée à 1")


func _test_big_number() -> void:
	var a := BigNumber.of(1234.0)
	_check(_near(a.m, 1.234) and a.e == 3, "BigNumber.of normalise")
	_check(_near(a.plus(BigNumber.of(766.0)).to_float(), 2000.0), "addition")
	_check(BigNumber.of(5.0).minus(BigNumber.of(9.0)).is_zero(), "soustraction bornée à zéro")
	_check(_near(BigNumber.of(2.5e20).times(4.0).to_float(), 1.0e21), "multiplication")
	_check(BigNumber.of(1.0e30).plus(BigNumber.of(1.0)).compare(BigNumber.of(1.0e30)) == 0, "addition négligeable")
	_check(BigNumber.of(999.0).format() == "999", "format < 1000")
	_check(BigNumber.of(1250.0).format() == "1,25 K", "format K : " + BigNumber.of(1250.0).format())
	_check(BigNumber.of(3.4e6).format() == "3,40 M", "format M")
	_check(BigNumber.of(7.0e9).format() == "7,00 B", "format B (milliard)")
	_check(BigNumber.of(1.0e12).format() == "1,00 T", "format T")
	_check(BigNumber.of(1.0e15).format() == "1,00 aa", "format aa")
	_check(BigNumber.of(1.0e18).format() == "1,00 ab", "format ab")
	_check(BigNumber.suffix(5 + 26) == "ba", "suffixe ba")
	_check(BigNumber.of(19999.0).format() == "19,9 K", "arrondi vers le bas")
	_check(BigNumber.from_parts(15.0, 2).compare(BigNumber.of(1500.0)) == 0, "from_parts normalise")
	_check(BigNumber.from_save([2.5, 7]).compare(BigNumber.of(2.5e7)) == 0, "lecture de sauvegarde")
	_check(BigNumber.of(10.0).ge(BigNumber.of(10.0)) and not BigNumber.of(9.0).ge(BigNumber.of(10.0)), "comparaison")


func _test_upgrade_formulas() -> void:
	var u := UpgradeData.new()
	u.base_cost = 10.0
	u.cost_growth = 1.15
	u.effect_per_level = 0.08
	_check(_near(u.cost_at(0).to_float(), 10.0), "coût niveau 0")
	_check(_near(u.cost_at(5).to_float(), 10.0 * pow(1.15, 5)), "coût = base × 1,15^niveau")
	var manual: float = 0.0
	for l in range(3, 13):
		manual += 10.0 * pow(1.15, l)
	_check(_near(u.cost_of(3, 10).to_float(), manual, 1e-9), "somme géométrique (x10)")
	_check(_near(u.effect_at(9), 0.72), "effet sans palier")
	_check(_near(u.effect_at(10), 0.72 + 0.16), "palier 10 : le niveau 10 compte double (non rétroactif)")
	_check(_near(u.effect_at(25), 0.08 * (9 + 2 * 15 + 4 * 1)), "palier 25")
	_check(_near(u.effect_at(100), 0.08 * (9 + 2 * 15 + 4 * 25 + 8 * 50 + 16 * 1)), "palier 100")
	var cap := UpgradeData.new()
	cap.effect_per_level = 0.02
	cap.effect_cap = 0.9
	_check(_near(cap.effect_at(200), 0.9), "effet plafonné")


func _test_catch_value() -> void:
	GS.reset()
	RS.clear()
	var gardon: FishData = EM.species.get(&"gardon")
	_check(gardon != null, "espèces chargées depuis resources/fish")
	if gardon == null:
		return
	var smallest: BigNumber = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0)
	_check(_near(smallest.to_float(), 4.0), "plus petit gardon : 5 × 0,8 = 4")
	var big: BigNumber = EM.catch_value(gardon, gardon.size_max_cm, true, 2.0)
	_check(_near(big.to_float(), roundf(5.0 * 1.5 * 2.0)), "taille max, série ×2 (arrondi)")
	GS.upgrades[&"canne"] = 4
	var rod: BigNumber = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0)
	_check(_near(rod.to_float(), roundf(4.0 * (1.0 + 1.0))), "bonus de canne : +25 % par niveau")
	var brochet: FishData = EM.species.get(&"brochet")
	_check(_near(EM.catch_value(brochet, brochet.size_min_cm, false, 1.0).to_float(), roundf(5.0 * 8.0 * 0.8 * 2.0)),
		"multiplicateur de rareté (Rare ×8)")
	GS.reset()


func _test_catch_and_buy() -> void:
	GS.reset()
	EM.playing = true
	var gardon: FishData = EM.species[&"gardon"]
	var value: BigNumber = EM.catch_value(gardon, 20.0, false, 1.0)
	EM.register_catch(gardon, 20.0, false, 1, value)
	_check(GS.gold.compare(value) == 0 and GS.gold_earned.compare(value) == 0, "la prise rapporte son or")
	_check(int(GS.stat("catches")) == 1 and int(GS.caught[&"gardon"]) == 1, "prise comptée")
	GS.gold = BigNumber.of(10000.0)
	var before: BigNumber = GS.gold
	var cost: BigNumber = EM.purchase_cost(&"canne")
	_check(EM.buy(&"canne") == 1 and EM.level(&"canne") == 1, "achat d'un niveau")
	_check(GS.gold.compare(before.minus(cost)) == 0, "or débité du prix")
	GS.gold = BigNumber.of(1.0)
	_check(not EM.can_buy(&"canne") and EM.buy(&"canne") == 0, "pas assez d'or")
	_check(EM.upgrade(&"bourriche") == null, "plus d'amélioration de bourriche")
	EM.playing = false
	GS.reset()


func _test_save_roundtrip() -> void:
	var dir: String = "user://tests_sauvegarde"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	SM.base_dir = dir
	GS.reset()
	GS.gold = BigNumber.from_parts(4.2, 27)
	GS.upgrades[&"canne"] = 12
	GS.records[&"perche"] = 31.5
	GS.caught[&"gardon"] = 7
	GS.stats["catches"] = 7
	MM.check_progress(false)  # comme au chargement : les défis déjà remplis sont validés avant la comparaison
	_check(SM.save_game(), "écriture de la sauvegarde")
	_check(SM.save_game(), "deuxième écriture (copie de secours)")
	var snapshot: String = JSON.stringify(GS.to_dict())
	GS.reset()
	_check(SM.load_game(), "lecture de la sauvegarde")
	var again: String = JSON.stringify(GS.to_dict())
	_check(again == snapshot, "aller-retour identique")
	if again != snapshot:
		print(snapshot, "\n", again)
	_check(_near(float(GS.records.get(&"perche", 0.0)), 31.5), "records restaurés")
	# Fichier principal corrompu : la copie de secours prend le relais.
	var f := FileAccess.open(dir.path_join("sauvegarde.json"), FileAccess.WRITE)
	f.store_string("{ corrompu")
	f.close()
	GS.reset()
	_check(SM.load_game() and GS.upgrades.get(&"canne", 0) == 12, "secours en cas de corruption")
	# Export / import.
	var text: String = SM.export_text()
	GS.reset()
	_check(SM.import_text(text) and int(GS.caught.get(&"gardon", 0)) == 7, "export puis import")
	_check(not SM.import_text("n'importe quoi"), "import invalide refusé")
	_check(SM.parse(JSON.stringify({"version": 999})).is_empty(), "version inconnue refusée")
	for name: String in ["sauvegarde.json", "sauvegarde.bak", "sauvegarde.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	SM.base_dir = "user://"
	GS.reset()


func _test_rarity_table() -> void:
	_check(Rarities.ORDER.size() == 15 and Rarities.ORDER[-1] == &"guetteur", "quinze raretés, du Commun au Guetteur")
	var climbs: bool = true
	for k in range(1, Rarities.ORDER.size()):
		climbs = climbs and DescentRules.ODDS[k] > DescentRules.ODDS[k - 1] \
			and Rarities.value_multiplier(Rarities.ORDER[k]) > Rarities.value_multiplier(Rarities.ORDER[k - 1])
	_check(climbs, "raretés : la cote et la valeur montent à chaque degré")
	for zone: StringName in EM.ZONES:
		var ladder: HaulLadder = HaulLadder.of(zone)
		var ready: bool = ladder.zone == zone and ladder.steps.size() == Rarities.ORDER.size() - 1
		for d: HaulTreasureData in ladder.steps:
			for path: String in HaulTreasure._files(d.model):
				ready = ready and ResourceLoader.exists(path)
		_check(ready, "%s : une chose arrachée par rareté, puis la main" % zone)
		var traces: Dictionary = {}
		for d: HaulTreasureData in ladder.steps:
			if d.deed != "":
				traces[d.trace] = true
		_check(traces.size() == ladder.steps.size(), "%s : chaque chose laisse à l'ombre une trace bien à elle" % zone)
	_check(HaulTreasureData.Trace.size() == HaulShade.TRACES and HaulShade.body_mesh().get_surface_count() == 1, "ombre de poisson : une place par trace")
	var gardon: FishData = EM.species[&"gardon"]
	var none: Array[StringName] = []
	EM.register_catch(gardon, 20.0, false, 1, BigNumber.of(5.0), none, &"maudit")
	EM.register_catch(gardon, 20.0, false, 1, BigNumber.of(5.0))
	_check(GS.best_rarity[&"gardon"] == &"maudit" and EM.last_rarity == &"commun", "Aquapédia : la meilleure rareté de l'espèce est gardée")
	GS.reset()
	_check(DescentRules.ODDS.size() == Rarities.ORDER.size(), "une cote par rang")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	const N: int = 200_000
	for luck: float in [1.0, 6.0, 40.0]:
		var counts: Array[int] = []
		counts.resize(DescentRules.ODDS.size())
		for i in N:
			counts[DescentRules.rank(luck, rng)] += 1
		var ok: bool = true
		var above: int = 0
		for k in range(DescentRules.ODDS.size() - 1, 0, -1):
			above += counts[k]
			var p: float = minf(luck / DescentRules.ODDS[k], 1.0)
			ok = ok and absf(above - N * p) <= maxf(5.0 * sqrt(N * p * (1.0 - p)), 6.0)
		_check(ok, "chance ×%d : chaque rang tombe selon sa cote" % int(luck))
	var u := EM.upgrade(&"chance") as UpgradeData
	_check(u != null and _near(u.effect_at(2), 0.3) and _near(u.effect_at(100), 3.0), "Chance : +15 % par niveau, plafond +300 %")
	_check(u != null and _near(u.cost_at(2).to_float(), 30.0 * 1.5 * 1.5), "prix des améliorations : base × 1,5^niveau")
	_check(EM.zone_species(&"etang").size() == 28, "28 espèces dans l'étang")


func _test_mutations() -> void:
	_check(_near(Mutations.multiplier([]), 1.0), "sans mutation : ×1")
	_check(_near(Mutations.multiplier([&"dore", &"cristal"]), 23.0), "Doré ×3 + Cristal ×20 = ×23")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var count: Dictionary = {}
	const N: int = 200_000
	for i in N:
		for m: StringName in Mutations.roll(rng, 0.2):
			count[m] = int(count.get(m, 0)) + 1
	var total: int = 0
	for m: StringName in count:
		total += count[m]
	_check(absf(total - N * 0.2) < 5.0 * sqrt(N * 0.2), "mutations : la probabilité demandée (%d sur %d)" % [total, N])
	_check(int(count[&"dore"]) > 4 * int(count[&"albinos"]) and int(count[&"albinos"]) > int(count.get(&"cosmique", 0)),
		"le Doré bien plus courant que l'Albinos et le Cosmique")
	_check(not count.has(&"gele"), "Gelé seulement sous la neige")
	var snow: bool = false
	for i in 2000:
		snow = snow or &"gele" in Mutations.roll(rng, 1.0, ["neige"])
	_check(snow, "Gelé : possible sous la neige")
	_check(DescentRules.mutation_chance(100.0) > DescentRules.mutation_chance(4.0) and DescentRules.mutation_chance(1.0e6) <= 0.35,
		"mutations : plus probables avec la chance, plafonnées")
	GS.reset()
	var gardon: FishData = EM.species[&"gardon"]
	_check(_near(EM.catch_value(gardon, gardon.size_min_cm, false, 1.0, [&"dore"]).to_float(), 12.0), "valeur ×3 pour un Doré")
	GS.reset()


func _test_collection() -> void:
	_check(CatchTable.collection_rank(&"commun", 0) == 0 and CatchTable.collection_rank(&"commun", 1) == 1
		and CatchTable.collection_rank(&"commun", 10) == 2 and CatchTable.collection_rank(&"commun", 150) == 4,
		"rangs Commun : 1, 10, 40, 150")
	_check(CatchTable.collection_rank(&"mythique", 2) == 2 and CatchTable.collection_rank(&"mythique", 15) == 4,
		"rangs Mythique : 1, 2, 5, 15")
	_check(CatchTable.next_rank_target(&"epique", 6) == 15, "prochain rang Épique")
	GS.reset()
	EM.playing = true
	var gardon: FishData = EM.species[&"gardon"]
	for i in 10:
		EM.register_catch(gardon, 20.0, false, 0, BigNumber.of(5.0))
	_check(EM.collection_rank(gardon) == 2, "gardon : Argent après 10 prises")
	_check(_near(EM.catch_value(gardon, gardon.size_min_cm, false, 1.0).to_float(), 4.0), "l'Aquapédia ne change plus la valeur des prises")
	for f: FishData in EM.zone_species(&"etang"):
		GS.caught[f.id] = maxi(int(GS.caught.get(f.id, 0)), 1)
	_check(EM.page_complete(&"etang"), "page complète")
	_check(Conditions.discovered() == 28, "28 espèces découvertes")
	EM.playing = false
	GS.reset()


## Les sauvegardes de la version incrémentale (1 à 3) ne sont pas reprises.
func _test_old_saves() -> void:
	for v in [1, 2, 3]:
		_check(SM.parse(JSON.stringify({"version": v, "gold": 50})).is_empty(), "sauvegarde v%d ignorée" % v)
	_check(not SM.parse(JSON.stringify({"version": GS.VERSION, "gold": 50})).is_empty(), "sauvegarde actuelle lue")
	GS.reset()


func _test_run_rules() -> void:
	_check(RS.quota_for(1).compare(BigNumber.of(100.0)) == 0, "quota de la 1re manche : 100")
	_check(RS.quota_for(2).compare(BigNumber.of(204.0)) == 0, "quota de la manche boss : 100 × 1,7 × 1,2 = 204")
	_check(RS.casts_for(1) == 6 and RS.casts_for(2) == 5, "6 lancers, 5 en manche boss")
	_check(RS.round_label(1) == "1-A" and RS.round_label(2) == "1-B" and RS.round_label(3) == "2-A", "noms des manches")
	_check(not RS.is_boss_round(1) and RS.is_boss_round(2), "une manche boss sur deux")


func _test_run_rounds() -> void:
	SM.new_game()
	GS.gold = BigNumber.of(999.0)
	GS.upgrades[&"canne"] = 4
	RS.start_run(1234)
	_check(RS.active and RS.run_seed == 1234 and RS.current_round == 1 and RS.round_open, "run lancée à la manche 1")
	_check(GS.gold.is_zero() and GS.upgrades.is_empty() and RS.items.is_empty(), "or, améliorations et objets remis à zéro")
	_check(RS.casts_left == 6 and RS.first_catch_pending() and not RS.shop_open(), "6 lancers, première prise garantie, marchand fermé")
	var gardon: FishData = EM.species[&"gardon"]
	EM.register_catch(gardon, 20.0, true, 1, BigNumber.of(7.0))
	_check(int(RS.stats["catches"]) == 1 and int(RS.stats["perfects"]) == 1 and not RS.first_catch_pending(), "prise comptée dans la run")
	_check((RS.stats["earned"] as BigNumber).compare(BigNumber.of(7.0)) == 0 and RS.stats["best"]["id"] == &"gardon", "or pêché et meilleure prise")
	for i in 3:
		RS.use_cast()
	_check(RS.casts_left == 3 and RS.can_cast() and not RS.round_spent(), "trois lancers restants")
	# Manche gagnée avec 3 lancers d'avance : +24, puis le quota est prélevé.
	GS.gold = BigNumber.of(140.0)
	var r: Dictionary = RS.end_round()
	_check(bool(r["success"]) and not bool(r["last"]), "quota atteint")
	_check((r["bonus"] as BigNumber).compare(BigNumber.of(24.0)) == 0 and (r["interest"] as BigNumber).is_zero(),
		"bonus : 8 par lancer non utilisé ; pas d'intérêts sans Bas de laine")
	_check(GS.gold.compare(BigNumber.of(64.0)) == 0, "140 + 24 − 100 = 64 en poche")
	_check(RS.active and RS.current_round == 2 and not RS.round_open and not RS.can_cast(), "manche suivante prête, pas encore lancée")
	_check(RS.shop_open() and RS.offers.size() == RS.OFFER_COUNT, "entre deux manches : le marchand est ouvert, trois objets")
	_check(RS.end_round().is_empty(), "une manche ne se termine qu'une fois")
	RS.open_round()
	_check(RS.round_open and RS.casts_left == 5 and RS.quota.compare(BigNumber.of(204.0)) == 0, "manche boss : 5 lancers, quota 204")
	_check(not RS.shop_open() and RS.offers.is_empty(), "le marchand ferme quand la manche commence")
	for i in 5:
		RS.use_cast()
	_check(RS.round_spent() and not RS.can_cast() and not RS.use_cast(), "plus de lancers : la manche est finie")
	for rnd in [2, 3]:
		GS.gold = BigNumber.of(10000.0)
		r = RS.end_round()
		_check(bool(r["success"]) and not bool(r["last"]) and RS.current_round == rnd + 1, "manche %d gagnée, la suivante attend" % rnd)
		RS.open_round()
	_check(RS.current_round == 4 and RS.casts_left == 5, "manche 2-B : la quatrième, en manche boss")
	GS.gold = BigNumber.of(10000.0)
	r = RS.end_round()
	_check(bool(r["last"]) and RS.result == &"victoire" and not RS.active, "quatrième manche gagnée : victoire")
	_check(int(RS.summary()["rounds_won"]) == 4 and RS.to_save().is_empty(), "récapitulatif, run finie non sauvegardée")
	# Défaite : pas assez d'or.
	RS.start_run()
	GS.gold = BigNumber.of(10.0)
	r = RS.end_round()
	_check(not bool(r["success"]) and RS.result == &"defaite" and not RS.active, "quota manqué : défaite")
	_check(GS.gold.compare(BigNumber.of(58.0)) == 0, "l'or n'est pas prélevé en cas de défaite (10 + 48 de bonus)")
	_check(not RS.can_cast() and not RS.shop_open(), "hors run : pas de lancer, marchand fermé")
	SM.new_game()
	_check(not RS.active and RS.current_round == 0, "nouvelle partie : plus de run")


## La sauvegarde garde le début de la manche en cours, ou l'arrivée chez le marchand.
func _test_run_save() -> void:
	SM.new_game()
	RS.start_run(77)
	GS.gold = BigNumber.of(30.0)
	GS.upgrades[&"canne"] = 2
	RS.use_cast()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SM.snapshot()))
	_check(data.has("run") and int(data["run"]["round"]) == 1, "la run est dans la sauvegarde")
	SM.apply(SM.parse(JSON.stringify(data)))
	_check(RS.active and RS.run_seed == 77 and RS.current_round == 1 and RS.casts_left == RS.CASTS and RS.round_open,
		"reprise au début de la manche 1")
	_check(GS.gold.is_zero() and GS.upgrades.is_empty(), "or et améliorations du début de manche")
	GS.gold = BigNumber.of(100.0)
	RS.end_round()
	var after: BigNumber = GS.gold
	var offers: Array[StringName] = RS.offers.duplicate()
	# Achat chez le marchand, puis on quitte : la reprise revient à l'arrivée chez le marchand.
	RS.buy_cast()
	data = JSON.parse_string(JSON.stringify(SM.snapshot()))
	SM.apply(SM.parse(JSON.stringify(data)))
	_check(RS.current_round == 2 and not RS.round_open and RS.shop_open(), "entre deux manches : reprise chez le marchand")
	_check(GS.gold.compare(after) == 0 and RS.bonus_casts == 0, "achats non gardés : retour à l'arrivée chez le marchand")
	_check(RS.offers == offers, "même offre après la reprise (tirée de la graine)")
	_check(int(RS.stats["rounds_won"]) == 1, "manches gagnées conservées")
	# Objet acheté, manche lancée, puis on quitte : l'objet est gardé.
	GS.gold = BigNumber.of(1000.0)
	var it: StringName = RS.offers[0]
	RS.buy_item(it)
	RS.open_round()
	data = JSON.parse_string(JSON.stringify(SM.snapshot()))
	SM.apply(SM.parse(JSON.stringify(data)))
	_check(RS.round_open and RS.has_item(it) and RS.sell_value(it).compare(BigNumber.new()) > 0, "objet gardé avec son prix payé")
	SM.new_game()


## Leviers du mod menu dans RunState : lancers en plus, lancers infinis, saut de manche, or gardé à la reprise.
func _test_mod_menu() -> void:
	SM.new_game()
	RS.start_run(5)
	RS.debug_add_casts(5)
	_check(RS.casts_left == RS.CASTS + 5, "+5 lancers")
	Cheats.infinite_casts = true
	RS.use_cast()
	_check(RS.casts_left == RS.CASTS + 5, "lancers infinis : rien n'est décompté")
	Cheats.infinite_casts = false
	RS.use_cast()
	_check(RS.casts_left == RS.CASTS + 4, "lancers de nouveau comptés")
	RS.debug_goto(2)
	_check(RS.current_round == 2 and RS.round_open and RS.casts_left == RS.BOSS_CASTS and int(RS.stats["rounds_won"]) == 1,
		"saut à la manche 2 (la 1 compte comme gagnée)")
	GS.gold = BigNumber.of(5000.0)
	RS.debug_keep()
	var data: Dictionary = JSON.parse_string(JSON.stringify(SM.snapshot()))
	SM.apply(SM.parse(JSON.stringify(data)))
	_check(GS.gold.compare(BigNumber.of(5000.0)) == 0 and RS.current_round == 2, "or donné gardé à la reprise")
	SM.new_game()
	RS.debug_goto(1)
	_check(RS.active and RS.current_round == 1, "saut sans run : une run commence")
	Cheats.reset()
	SM.new_game()


## Marchand : offre, achat, emplacements, vente à moitié prix, relance, lancers en plus.
func _test_shop() -> void:
	_check(EM.items.size() == 14, "quatorze objets chargés depuis resources/items")
	SM.new_game()
	MM.debug_unlock_all()  # tous les objets peuvent sortir chez le marchand
	RS.start_run(42)
	_check(not RS.buy_cast() and not RS.reroll(), "rien à acheter pendant la manche")
	GS.gold = BigNumber.of(500.0)
	RS.end_round()
	var gold: BigNumber = GS.gold
	var first: Array[StringName] = RS.offers.duplicate()
	var distinct: bool = first.size() == 3 and first[0] != first[1] and first[1] != first[2] and first[0] != first[2]
	_check(distinct, "trois objets différents")
	var id: StringName = first[0]
	var price: BigNumber = RS.item_price(id)
	_check(price.compare(BigNumber.of(EM.item(id).price)) == 0, "prix de base après la manche 1")
	_check(RS.buy_item(id) and RS.has_item(id) and GS.gold.compare(gold.minus(price)) == 0, "objet acheté, or débité")
	_check(not id in RS.offers and not RS.buy_item(id), "un objet acheté sort de l'offre")
	_check(RS.sell_value(id).compare(BigNumber.of(floorf(price.to_float() * 0.5))) == 0, "vente : moitié du prix")
	var before_sell: BigNumber = GS.gold
	_check(RS.sell_item(id) and not RS.has_item(id) and GS.gold.compare(before_sell.plus(BigNumber.of(floorf(price.to_float() * 0.5)))) == 0,
		"objet vendu")
	_check(RS.reroll_cost().compare(BigNumber.of(5.0)) == 0, "relance : 5")
	RS.reroll()
	_check(RS.reroll_cost().compare(BigNumber.of(7.0)) == 0 and RS.offers.size() == 3, "relance : +2 à chaque fois, trois nouveaux objets")
	_check(RS.cast_price().compare(BigNumber.of(15.0)) == 0, "lancer en plus : 15")
	RS.buy_cast()
	_check(RS.cast_price().compare(BigNumber.of(23.0)) == 0 and RS.next_casts() == RS.BOSS_CASTS + 1, "lancer acheté : +50 % au suivant, un lancer de plus")
	RS.open_round()
	_check(RS.casts_left == RS.BOSS_CASTS + 1 and RS.bonus_casts == 0, "le lancer acheté sert à la manche suivante")
	# Emplacements : cinq au plus.
	for it: ItemData in EM.items:
		if RS.items.size() < RS.max_items():
			RS.debug_toggle_item(it.id)
	GS.gold = BigNumber.of(10000.0)
	RS.end_round()
	_check(RS.items.size() == 5 and not RS.can_buy_item(RS.offers[0]), "cinq emplacements : plus d'achat")
	_check(RS.item_price(RS.offers[0]).compare(BigNumber.of(roundf(EM.item(RS.offers[0]).price * RS.QUOTA_GROWTH))) == 0,
		"prix des objets : suivent la hausse des quotas")
	SM.new_game()


## Effets des objets, un par un.
func _test_item_effects() -> void:
	SM.new_game()
	RS.start_run(9)
	var gardon: FishData = EM.species[&"gardon"]
	var base: float = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0).to_float()
	RS.debug_toggle_item(&"ver_dore")
	_check(_near(EM.catch_value(gardon, gardon.size_min_cm, false, 1.0).to_float(), roundf(base * 1.5)), "Ver doré : Communs ×1,5")
	RS.debug_toggle_item(&"ver_dore")
	RS.debug_toggle_item(&"bouchon_fetiche")
	_check(EM.perfect_depth() == 4, "Bouchon fétiche : un lancer parfait part de 16 m")
	RS.debug_toggle_item(&"bouchon_fetiche")
	_check(EM.perfect_depth() == 2, "lancer parfait : départ à 8 m")
	RS.debug_toggle_item(&"ecaille_doree")
	var dore: float = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0, [&"dore"]).to_float()
	RS.debug_toggle_item(&"ecaille_doree")
	_check(_near(dore, roundf(EM.catch_value(gardon, gardon.size_min_cm, false, 1.0, [&"dore"]).to_float() * 2.0), 1.0),
		"Écaille dorée : mutants ×2")
	RS.debug_toggle_item(&"trefle")
	_check(_near(EM.luck(), 0.4), "Trèfle : +40 % de chance")
	RS.debug_toggle_item(&"trefle")
	RS.debug_toggle_item(&"plume_heron")
	var left: int = RS.casts_left
	EM.register_catch(EM.species[&"brochet"], 50.0, false, 0, BigNumber.of(10.0))
	_check(RS.casts_left == left + 1, "Plume de héron : une prise Rare rend un lancer")
	EM.register_catch(gardon, 20.0, false, 0, BigNumber.of(1.0))
	_check(RS.casts_left == left + 1, "Plume de héron : rien pour un Commun")
	RS.debug_toggle_item(&"gant")
	left = RS.casts_left
	_check(RS.on_catch_failed() and RS.casts_left == left + 1, "Gant de cuir : premier échec rendu")
	_check(not RS.on_catch_failed() and RS.casts_left == left + 1, "Gant de cuir : une fois par manche")
	RS.debug_toggle_item(&"montre")
	_check(RS.next_casts() == RS.CASTS + 1, "Montre à gousset : +1 lancer")
	RS.debug_toggle_item(&"bas_de_laine")
	GS.gold = BigNumber.of(100.0)
	var casts: int = RS.casts_left
	var r: Dictionary = RS.end_round()
	var after_bonus: float = 100.0 + 8.0 * casts
	_check(_near((r["interest"] as BigNumber).to_float(), minf(floorf(after_bonus * 0.1), 20.0)), "Bas de laine : 10 %, au plus 20 % du quota")
	RS.debug_toggle_item(&"hamecon_double")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var doubles: int = 0
	for i in 10000:
		if RS.roll_double(rng):
			doubles += 1
	_check(absf(doubles / 10000.0 - 0.2) < 0.02, "Hameçon double : une prise sur cinq")
	SM.new_game()


# --- Méta du village ------------------------------------------------------------------------

## Données de la méta : trois branches de cinq talents (~25 runs pour tout l'arbre), deux pêcheurs, des défis.
func _test_meta_data() -> void:
	_check(MM.talents.size() == 24, "24 talents chargés")
	var total: int = 0
	for b: StringName in TalentData.BRANCHES:
		var list: Array[TalentData] = MM.branch(b)
		var tiers: Array[int] = []
		for t: TalentData in list:
			tiers.append(t.tier)
			total += t.spent(t.max_level())
			_check(t.max_level() >= 1 and t.max_level() <= 3, "%s : 1 à 3 niveaux" % t.id)
		_check(str(tiers) == "[1, 2, 3, 4, 5, 6, 7, 8]", "branche %s : huit talents, dans l'ordre" % b)
	_check(total == 395, "arbre complet : 395 perles (%d)" % total)
	_check(MM.fishers.size() == 2 and MM.fishers[0].id == &"habitue", "deux pêcheurs, l'Habitué d'abord")
	_check(MM.challenges.size() == 13, "13 défis")
	for c: ChallengeData in MM.challenges:
		_check(c.pearls > 0 and Conditions.describe(c.condition) != c.condition, "défi %s : récompense et condition lisible" % c.id)
	for it: ItemData in EM.items:
		_check(it.unlock == "" or Conditions.describe(it.unlock) != it.unlock, "objet %s : condition lisible" % it.id)
	SM.new_game()
	_check(MM.unlocked_items().size() == 9, "neuf objets disponibles dès le début")
	var t: TalentData = MM.talent_data(&"bonne_pioche")
	_check(t.describe(0) == "+5 % de valeur des prises" or t.describe(0).begins_with("+5 %"), "texte d'un talent : " + t.describe(0))


func _test_conditions() -> void:
	SM.new_game()
	_check(Conditions.met("") and Conditions.describe("") == "Disponible dès le début", "condition vide : toujours vraie")
	_check(Conditions.describe("victoires:3") == "Gagne 3 runs" and Conditions.describe("victoires:1") == "Gagne une run",
		"textes des compteurs")
	_check(Conditions.progress("victoires:3") == Vector2(0.0, 3.0) and Conditions.progress_text("victoires:3") == "0 / 3", "avancement")
	GS.stats["victories"] = 3
	_check(Conditions.met("victoires:3") and not Conditions.met("victoires:4"), "victoires comptées")
	_check(not Conditions.met("espece:brochet"), "brochet pas encore pêché")
	GS.caught[&"brochet"] = 2
	_check(Conditions.met("espece:brochet") and not Conditions.met("espece:brochet:3"), "prises d'une espèce")
	_check(Conditions.describe("espece:brochet").begins_with("À pêcher : "), "texte d'une espèce")
	GS.mut_caught["silure:dore"] = 1
	_check(Conditions.met("mutation:silure:dore") and not Conditions.met("mutation:silure:cristal"), "mutation d'une espèce")
	GS.stats["wins_patiente"] = 1
	_check(Conditions.met("victoire_avec:patiente") and not Conditions.met("victoire_avec:habitue"), "victoire avec un pêcheur")
	_check(not Conditions.met("defi:serie_10"), "défi pas encore réussi")
	GS.challenges[&"serie_10"] = true
	_check(Conditions.met("defi:serie_10"), "défi réussi")
	SM.new_game()


func _test_talents() -> void:
	SM.new_game()
	_check(not MM.can_buy_talent(&"poignet_souple"), "pas de perles : pas de talent")
	MM.add_pearls(2)
	_check(GS.pearls == 2 and GS.pearls_earned == 2, "perles reçues")
	_check(not MM.talent_open(MM.talent_data(&"oeil_vif")), "deuxième talent fermé tant que le premier n'a pas de niveau")
	_check(MM.buy_talent(&"poignet_souple") and MM.talent_level(&"poignet_souple") == 1 and GS.pearls == 0, "talent acheté")
	_check(MM.talent_open(MM.talent_data(&"oeil_vif")) and not MM.talent_open(MM.talent_data(&"fil_tresse")), "le suivant s'ouvre")
	_check(_near(EM.perfect_cast_threshold(), 0.86), "Poignet souple : lancer parfait dès 86 %")
	GS.talents[&"pecule"] = 2
	_check(_near(RS.start_gold(), 20.0), "Pécule : +10 pièces par niveau")
	GS.talents[&"grande_sacoche"] = 1
	GS.talents[&"etal_garni"] = 1
	GS.talents[&"endurance"] = 1
	_check(RS.max_items() == RS.MAX_ITEMS + 1 and RS.offer_count() == RS.OFFER_COUNT + 1, "Grande sacoche et Étal garni")
	RS.start_run(8)
	_check(GS.gold.compare(BigNumber.of(20.0)) == 0 and RS.casts_left == RS.CASTS + 1, "départ : 20 pièces et un lancer de plus")
	MM.add_pearls(100)
	_check(not MM.can_buy_talent(&"oeil_vif"), "pas d'achat de talent pendant une run")
	RS.clear()
	_check(MM.buy_talent(&"oeil_vif"), "talent acheté au village")
	GS.talents[&"marchandage"] = 2
	_check(_near(EM.price_factor(), 0.9), "Marchandage : −5 % par niveau")
	var spent: int = MM.pearls_spent()
	var before: int = GS.pearls
	MM.debug_refund_talents()
	_check(GS.talents.is_empty() and GS.pearls == before + spent, "talents rendus")
	var reward: Dictionary = MM.award_run(3, 2, true)
	_check(int(reward["total"]) == 3 + 6 + 10, "perles de fin de run : 1 par manche, 3 par boss, 10 pour la victoire")
	# Talents des rangs 5 à 7 (repris de l'arbre à huit talents par branche).
	GS.talents[&"nacre"] = 1
	GS.talents[&"pluie_perles"] = 1
	reward = MM.award_run(3, 2, true)
	_check(int(reward["bosses"]) == 8 and int(reward["bonus"]) == 4 and int(reward["total"]) == 25,
		"Nacre : 4 perles par boss ; Pluie de perles : +20 % (21 → 25)")
	GS.talents.clear()
	GS.talents[&"patience"] = 2
	GS.talents[&"coup_parfait"] = 1
	_check(_near(EM.descent_mods().clean, 0.1) and _near(EM.perfect_bonus(), 1.05), "Patience et Coup parfait")
	GS.talents.clear()
	GS.talents[&"sang_froid"] = 1
	RS.start_run(4321)
	RS.use_cast()
	var left: int = RS.casts_left
	_check(RS.on_catch_failed() and RS.casts_left == left + 1, "Sang-froid : le premier échec rend son lancer")
	_check(not RS.on_catch_failed(), "Sang-froid : une fois par run")
	RS.clear()
	GS.talents.clear()
	SM.new_game()


func _test_unlocks_and_challenges() -> void:
	SM.new_game()
	EM.playing = true
	_check(not MM.is_unlocked(&"montre"), "Montre à gousset verrouillée au début")
	var gardon: FishData = EM.species[&"gardon"]
	EM.register_catch(gardon, 20.0, false, 1, BigNumber.of(5.0))
	_check(GS.challenges.has(&"premiere_prise"), "défi « première prise » réussi")
	_check(GS.pearls >= 2 + MM.PEARLS_BY_RANK[1], "perles du défi et de la découverte (%d)" % GS.pearls)
	_check(MM.run_challenges.size() >= 1, "défi noté pour le récapitulatif")
	GS.stats["victories"] = 1
	MM.check_progress()
	_check(MM.is_unlocked(&"montre") and MM.unlocked_items().size() == 10, "une victoire débloque la Montre à gousset")
	_check(GS.challenges.has(&"champion"), "défi « champion » réussi avec la victoire")
	var pearls: int = GS.pearls
	MM.check_progress()
	_check(GS.pearls == pearls, "un défi ne paie qu'une fois")
	GS.caught[&"brochet"] = 1
	MM.check_progress()
	_check(MM.is_unlocked(&"plume_heron"), "pêcher un brochet débloque la Plume de héron")
	_check(MM.rewards_of(MM.challenge(&"serie_10")).size() == 1, "le défi « série de 10 » débloque un objet")
	# Chargement : les déblocages se rattrapent sans bruit.
	SM.new_game()
	GS.stats["victories"] = 3
	MM.run_unlocks.clear()
	EventBus.game_loaded.emit()
	_check(MM.is_unlocked(&"hamecon_double") and MM.run_unlocks.is_empty(), "au chargement : débloqué en silence")
	EM.playing = false
	SM.new_game()


func _test_fishers() -> void:
	SM.new_game()
	_check(MM.selected_fisher().id == &"habitue", "l'Habitué par défaut")
	_check(not MM.select_fisher(&"patiente"), "la Patiente est verrouillée")
	GS.stats["victories"] = 2
	MM.check_progress()
	_check(MM.select_fisher(&"patiente") and MM.selected_fisher().id == &"patiente", "la Patiente choisie après deux victoires")
	RS.start_run(4)
	_check(RS.fisher == &"patiente" and RS.casts_left == RS.CASTS + 1, "la Patiente : un lancer de plus")
	_check(RS.quota.compare(RS.quota_for(1, 1.15)) == 0, "la Patiente : quotas +15 %")
	_check(not MM.select_fisher(&"habitue"), "pas de changement de pêcheur pendant une run")
	GS.gold = BigNumber.of(1.0e9)
	for i in RS.ROUNDS:
		GS.gold = BigNumber.of(1.0e9)
		RS.end_round()
		if RS.active:
			RS.open_round()
	_check(RS.result == &"victoire" and int(GS.stat("wins_patiente")) == 1, "victoire comptée pour la Patiente")
	_check(GS.challenges.has(&"patience"), "défi « patience » réussi")
	var summary: Dictionary = RS.summary()
	_check(int(summary["pearls"]["total"]) == RS.ROUNDS + 2 * MM.PEARLS_PER_BOSS + MM.PEARLS_VICTORY,
		"récapitulatif : perles de fin de run")
	_check(int(summary["pearls_total"]) >= int(summary["pearls"]["total"]), "récapitulatif : total de la run")
	SM.new_game()


func _test_meta_save() -> void:
	SM.new_game()
	GS.pearls = 17
	GS.pearls_earned = 40
	GS.talents[&"bonne_pioche"] = 2
	GS.unlocked[&"montre"] = true
	GS.challenges[&"premiere_prise"] = true
	GS.pages_done[&"etang"] = true
	GS.mut_caught["gardon:dore"] = 3
	GS.fisher = &"patiente"
	var snapshot: String = JSON.stringify(GS.to_dict())
	GS.from_dict(JSON.parse_string(snapshot))
	_check(JSON.stringify(GS.to_dict()) == snapshot, "méta : aller-retour identique")
	_check(GS.talents.get(&"bonne_pioche", 0) == 2 and GS.fisher == &"patiente" and GS.unlocked.has(&"montre"), "méta restaurée")
	var bare: Dictionary = GS.to_dict()
	for k: String in ["pearls", "pearls_earned", "talents", "unlocked", "challenges", "pages_done", "fisher", "mut_caught"]:
		bare.erase(k)
	GS.from_dict(bare)
	_check(GS.pearls == 0 and GS.talents.is_empty() and GS.fisher == GS.DEFAULT_FISHER, "sauvegarde sans méta : valeurs par défaut")
	SM.new_game()


## HUD au village (perles) et en run (or, quota) ; chaque page du panneau du village se construit.
func _test_village_hud() -> void:
	SM.new_game()
	var hud := EconomyHUD.new()
	add_child(hud)
	hud.set_mode("explore")
	_check(hud._pearl_box.visible and not hud._gold_box.visible and hud._village_card.visible, "HUD au village : perles")
	hud.set_covered(true)
	_check(not hud._village_card.visible, "HUD au village : la carte s'efface sous un panneau ouvert")
	hud.set_covered(false)
	_check(hud._village_card.visible, "HUD au village : la carte revient quand le panneau se ferme")
	RS.start_run(2)
	_check(hud._gold_box.visible and hud._run_box.visible and not hud._village_card.visible, "HUD en run : or et quota")
	RS.clear()
	hud.free()
	var panel := VillagePanel.new()
	add_child(panel)
	for page: StringName in [&"talents", &"cabane", &"defis", &"atelier", &"depart"]:
		panel.open(page)
		_check(panel.visible and panel._body.get_child_count() >= 3, "panneau du village : page %s" % page)
		var picked: Control = get_viewport().gui_get_focus_owner()
		_check(picked != null and panel.is_ancestor_of(picked), "panneau du village : page %s, un choix au clavier dès l'ouverture" % page)
		panel.close_panel()
	panel.free()
	SM.new_game()
