extends Node
## Tests headless :  godot --headless --path . res://tests/test_runner.tscn
## Grands nombres, formules (coûts, paliers, valeur), bourriche, ventes, objectifs, aller-retour de sauvegarde,
## table des raretés (10 millions de tirages), pitié, mutations, Aquapédia, migration de sauvegarde.

var _failures: int = 0
var _checks: int = 0
# Autoloads, récupérés dans l'arbre (leurs noms globaux ne sont pas connus d'un script lancé avec -s).
var GS: Node
var EM: Node
var SM: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	GS = get_tree().root.get_node_or_null(^"GameState")
	EM = get_tree().root.get_node_or_null(^"EconomyManager")
	SM = get_tree().root.get_node_or_null(^"SaveManager")
	if GS == null or EM == null or SM == null:
		printerr("Autoloads introuvables.")
		get_tree().quit(1)
		return
	_test_big_number()
	_test_upgrade_formulas()
	_test_catch_value()
	_test_creel_and_sale()
	_test_objectives()
	_test_save_roundtrip()
	_test_rarity_table()
	_test_rarity_draws()
	_test_pity()
	_test_mutations()
	_test_collection()
	_test_migration()
	_test_run_cycle()
	_test_fisher_animations()
	_test_footsteps()
	_test_sounds()
	_test_catch_show()
	_test_walkable_shore()
	_test_pond_life()
	_test_day_cycle()
	_test_gear_looks()
	_test_objectives_fold()
	_test_fish_patterns()
	_test_automation()
	_test_offline()
	_test_fleet_view()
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
func _test_catch_show() -> void:
	for how: String in ["release", "free"]:
		var show := CatchShow.spawn(self, CatchShow.MYTHIC, Color.RED, Vector3.ZERO)
		for i in 20:
			show.drive(0.2 + i * 0.01, 0.75, 4.75, Vector3.ZERO, 0.016 * Engine.time_scale)
		_check(Engine.time_scale < 0.8, "mise en scène : ralenti actif")
		if how == "release":
			show.release()
		show.free()
		_check(Engine.time_scale == 1.0, "mise en scène (%s) : temps rétabli" % how)


## Le décor ne coupe aucun chemin : depuis le ponton, on atteint à pied chaque lieu et tout le tour de l'étang.
func _test_walkable_shore() -> void:
	var zone := PondZone.new()
	add_child(zone)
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
	for i in 48:
		var w: Vector2 = zone.walk_point(TAU * i / 48.0)
		goals["sentier %d" % i] = Vector3(w.x, 0.0, w.y)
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
	var places: Array[Dictionary] = zone.places()
	_check(places.size() == 5, "voyage rapide : cinq lieux")
	for place: Dictionary in places:
		var spot_at: Vector3 = place["at"]
		_check(zone.can_stand(Vector2(spot_at.x, spot_at.z)), "voyage rapide : on tient debout (%s)" % place["name"])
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
	_check(bird.flying, "passereau : s'envole")
	life.walker = Vector3(0.0, 0.0, 1000.0)
	for i in 60 * 15:
		life.step(1.0 / 60.0)
	_check(not life.heron.flying and life.heron.position.distance_to(life.heron.posts[life.heron.post]) < 0.01, "héron : reposé")
	_check(frog.state == PondLife.Frog.HIDDEN, "grenouille : reste cachée un moment")
	for b: PondLife.Songbird in life.songbirds:
		var p := Vector2(b.position.x, b.position.z)
		_check(b.flying or (zone.can_stand(p) and absf(b.position.y - zone.ground_height(p)) < 0.15), "passereau : posé au sol")
	zone.free()


## Le matériel change d'allure aux paliers, sans casser la canne ni la ligne qui y est attachée.
func _test_gear_looks() -> void:
	_check(GearLook.tier(0) == 0 and GearLook.tier(9) == 0 and GearLook.tier(10) == 1 and GearLook.tier(25) == 2
		and GearLook.tier(50) == 3 and GearLook.tier(100) == 4 and GearLook.tier(5000) == 4, "allures : une par palier")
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
	GS.reset()
	var creel := CreelBasket.new()
	add_child(creel)
	creel.place_at(Transform3D.IDENTITY)
	_check(creel._shown_fish == 0 and creel.visible, "bourriche vide au départ")
	for lvl: int in [0, 10, 25, 50, 100]:
		GS.upgrades[&"bourriche"] = lvl
		creel.refresh()
	_check(creel._tier == 4, "bourriche : dernière allure au niveau 100")
	creel.free()
	GS.reset()


## Aides : rythme, vivier, vente, vente automatique, pause quand le vivier est plein.
func _test_automation() -> void:
	GS.reset()
	EM._reset_automation()
	EM.playing = true
	_check(EM.fleet.size() == 8, "boutique : huit achats dans l'onglet Flotte")
	_check(not EM.has_helpers() and _near(EM.auto_income(), 0.0), "aucune aide au départ")
	GS.gold = BigNumber.of(500.0)
	_check(EM.buy(&"pecheur", 1) == 1, "pêcheur engagé : 500 pièces")
	_check(_near(EM.helper_rate(&"pecheur"), 1.0 / 15.0), "pêcheur engagé : une prise toutes les 15 s")
	_check(EM.upgrade(&"pecheur").amount_text(1) == "1 / 15 s", "rythme affiché")
	for i in 151:
		EM._run_automation(1.0)
	_check(GS.tank_count() == 10, "dix prises en 151 s (%d)" % GS.tank_count())
	_check(int(GS.stat("catches")) == 0 and int(GS.stat("auto_catches")) == 10, "prises des aides comptées à part")
	_check(EM.auto_income() > 0.0, "gain par seconde")
	var worth: BigNumber = GS.tank_value()
	var before: BigNumber = GS.gold
	_check(EM.sell_tank().compare(worth) == 0 and GS.gold.ge(before.plus(worth)) and GS.tank_count() == 0, "vente du vivier")
	GS.upgrades[&"pecheur"] = 50
	for i in 60:
		EM._run_automation(1.0)
	_check(GS.tank_count() == EM.tank_capacity() and EM.helpers_blocked(), "vivier plein : les aides attendent")
	GS.upgrades[&"moulinet_auto"] = 1
	GS.tank.clear()
	EM.player_fishing = true
	_check(not EM.is_helper_working(&"moulinet_auto"), "moulinet auto : attend quand le joueur pêche")
	EM.player_fishing = false
	_check(EM.is_helper_working(&"moulinet_auto"), "moulinet auto : prend le relais")
	var gardon: FishData = EM.species[&"gardon"]
	EM.set_auto_sell(&"commun", true)
	_check(not EM.sells_alone(&"commun"), "vente automatique : il faut l'acheter")
	GS.upgrades[&"vente_auto"] = 1
	var held: int = GS.creel.size()
	_check(bool(EM.register_catch(gardon, 20.0, 0.1, false, 1, 1.0).get("auto_sold", false)), "commun vendu dès la prise")
	var golden: Array[StringName] = [&"dore"]
	EM.register_catch(gardon, 20.0, 0.1, false, 1, 1.0, golden)
	_check(GS.creel.size() == held + 1, "un mutant est toujours gardé")
	GS.tank_add(&"rare", 3, BigNumber.of(150.0))
	var copy: Dictionary = JSON.parse_string(JSON.stringify(GS.to_dict()))
	GS.from_dict(copy)
	_check(int(GS.tank[&"rare"]["n"]) >= 3 and GS.auto_sell.get(&"commun", false), "vivier et réglages sauvegardés")
	EM.playing = false
	GS.reset()
	EM._reset_automation()


## Absence : la moitié du rythme, 8 h au plus, rien si l'horloge a reculé.
func _test_offline() -> void:
	GS.reset()
	GS.upgrades[&"pecheur"] = 1
	GS.saved_at = 1000000
	var r: Dictionary = EM.collect_offline(1000000 + 3600)
	var wanted: float = 3600.0 / 15.0 * 0.5
	_check(absf(float(r["count"]) - wanted) <= 8.0, "une heure d'absence : environ %d prises (%d)" % [int(wanted), r["count"]])
	_check(GS.tank_count() == int(r["count"]) and not (r["value"] as BigNumber).is_zero(), "prises d'absence dans le vivier")
	_check(EM.collect_offline(1000000 + 3600).is_empty(), "l'absence n'est comptée qu'une fois")
	GS.tank.clear()
	r = EM.collect_offline(1000000 + 3600 + 100 * 3600)
	_check(absf(float(r["count"]) - 8.0 * wanted) <= 8.0, "absence plafonnée à 8 h")
	GS.clock_rewound = true
	_check(EM.collect_offline(99000000).is_empty(), "horloge reculée : rien")
	_check(WelcomePanel.duration_text(3 * 3600 + 300) == "3 h 05", "durée affichée")
	var data: Dictionary = SM.migrate({"version": 2, "objectives": {"minutes": 5, "heures": 2}})
	_check(int(data["objectives"]["minutes"]) == 6 and int(data["objectives"]["heures"]) == 2, "objectifs décalés à la migration")
	GS.reset()


## Les aides n'apparaissent qu'une fois achetées, sur l'eau et hors des lignes de pêche.
func _test_fleet_view() -> void:
	GS.reset()
	var zone := PondZone.new()
	add_child(zone)
	var fleet: FleetView = zone.fleet
	fleet.refresh(false)
	for id: StringName in FleetView.HELPERS:
		_check(not (fleet._helpers[id] as FleetView.Helper).root.visible, "%s caché au départ" % id)
		GS.upgrades[id] = 1
	fleet.refresh(false)
	for id: StringName in FleetView.HELPERS:
		_check((fleet._helpers[id] as FleetView.Helper).root.visible, "%s visible une fois acheté" % id)
	for id: StringName in [&"pecheur", &"nasse", &"bateau"]:
		var p: Vector3 = (fleet._helpers[id] as FleetView.Helper).root.position
		_check(zone.pond_sdf(Vector2(p.x, p.z)) < -1.0, "%s sur l'eau" % id)
	zone.free()
	GS.reset()


## Chaque espèce porte un motif collé au corps, visible aussi sur son portrait, et reste légère.
func _test_fish_patterns() -> void:
	for id: StringName in EM.species:
		var f: FishData = EM.species[id]
		_check(f.pattern != FishData.Pattern.NONE, "%s : un motif" % id)
		var shapes: Array[Dictionary] = FishPattern.shapes(f)
		_check(shapes.size() > 4, "%s : motif dessiné (%d formes)" % [id, shapes.size()])
		var inside: bool = true
		for s: Dictionary in shapes:
			for p: Vector2 in s["points"]:
				inside = inside and p.x >= 0.029 and p.x <= 0.971 and p.y >= -0.001 and p.y <= 5.001
		_check(inside, "%s : motif dans les limites du flanc" % id)
		var t0: int = Time.get_ticks_usec()
		var mesh: ArrayMesh = FishMeshBuilder.build(f, hash(f.id))
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var plain: FishData = f.duplicate()
		plain.pattern = FishData.Pattern.NONE
		var bare: PackedVector3Array = FishMeshBuilder.build(plain, hash(f.id)).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		_check(verts.size() > bare.size(), "%s : motif posé sur le modèle" % id)
		_check(verts.size() / 3.0 < 2500.0, "%s : modèle léger (%d triangles, %.1f ms)" % [id, verts.size() / 3.0, ms])
		var box: AABB = mesh.get_aabb()
		_check(box.size.x < f.length * 1.45 and box.size.y < f.length * (f.height_ratio * 2.2 + 0.3), "%s : rien ne dépasse du corps" % id)


## Les objectifs se replient seuls, et se déplient quand l'un d'eux est rempli.
func _test_objectives_fold() -> void:
	var hud := EconomyHUD.new()
	add_child(hud)
	hud.set_mode("explore")
	hud._process(0.1)
	_check(hud._more_clip.visible, "objectifs dépliés au début")
	for i in 200:
		hud._process(0.1)
	_check(not hud._more_clip.visible, "objectifs repliés après un moment")
	hud._on_objective_completed("essai", BigNumber.new())
	for i in 10:
		hud._process(0.1)
	_check(hud._more_clip.visible and is_equal_approx(hud._unfolded, 1.0), "objectifs dépliés quand l'un est rempli")
	hud.free()


## La lumière change sans à-coup sur 24 h, et la journée garde les couleurs de base.
func _test_day_cycle() -> void:
	var cycle := DayCycle.new()
	var pal := Palette.get_default()
	var day: Dictionary = cycle.state_at(DayCycle.START_HOUR)
	_check(_near(day["height"], 48.0) and _near(day["yaw"], -35.0) and _near(day["light"], 1.75) and _near(day["night"], 0.0), "jour : lumière de base")
	_check((day["sky"] as Color).is_equal_approx(pal.sky) and (day["light_color"] as Color).is_equal_approx(pal.sun), "jour : couleurs de base")
	_check(_near(cycle.state_at(0.5)["night"], 1.0) and bool(cycle.state_at(0.5)["moon"]), "minuit : nuit et lune")
	var worst_light: float = 0.0
	var worst_color: float = 0.0
	var lit_swap: float = 0.0
	var prev: Dictionary = cycle.state_at(0.0)
	for i in range(1, 2401):
		var s: Dictionary = cycle.state_at(i * 0.01)
		worst_light = maxf(worst_light, absf(float(s["light"]) - float(prev["light"])))
		for k: String in ["top", "sky", "horizon", "ambient_color", "light_color"]:
			var a: Color = s[k]
			var b: Color = prev[k]
			worst_color = maxf(worst_color, maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
		if s["moon"] != prev["moon"]:
			lit_swap = maxf(lit_swap, maxf(float(s["light"]), float(prev["light"])))
		prev = s
	_check(worst_light < 0.06, "cycle : lumière continue (%.3f)" % worst_light)
	_check(worst_color < 0.03, "cycle : couleurs continues (%.3f)" % worst_color)
	_check(lit_swap < 0.02, "cycle : soleil et lune s'échangent éteints (%.3f)" % lit_swap)
	cycle.free()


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
	var gold := BigNumber.of(1000.0)
	var n: int = u.max_affordable(4, gold)
	_check(gold.ge(u.cost_of(4, n)) and not gold.ge(u.cost_of(4, n + 1)), "achat max exact (%d niveaux)" % n)
	_check(u.max_affordable(0, BigNumber.of(9.0)) == 0, "achat max impossible")
	var cap := UpgradeData.new()
	cap.effect_per_level = 0.02
	cap.effect_cap = 0.9
	_check(_near(cap.effect_at(200), 0.9), "effet plafonné")


func _test_catch_value() -> void:
	GS.reset()
	var gardon: FishData = EM.species.get(&"gardon")
	_check(gardon != null, "espèces chargées depuis resources/fish")
	if gardon == null:
		return
	var smallest: BigNumber = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0)
	_check(_near(smallest.to_float(), 4.0), "plus petit gardon : 5 × 0,8 = 4")
	var big: BigNumber = EM.catch_value(gardon, gardon.size_max_cm, true, 2.0)
	_check(_near(big.to_float(), roundf(5.0 * 1.5 * 1.25 * 2.0)), "taille max, Parfait, combo ×2 (arrondi)")
	GS.upgrades[&"canne"] = 10
	var rod: BigNumber = EM.catch_value(gardon, gardon.size_min_cm, false, 1.0)
	_check(_near(rod.to_float(), roundf(4.0 * (1.0 + 0.88))), "bonus de canne")
	var brochet: FishData = EM.species.get(&"brochet")
	_check(_near(EM.catch_value(brochet, brochet.size_min_cm, false, 1.0).to_float(), roundf(5.0 * 10.0 * 0.8 * 1.88)),
		"multiplicateur de rareté (Rare ×10)")
	GS.reset()


func _test_creel_and_sale() -> void:
	GS.reset()
	EM.playing = true
	var gardon: FishData = EM.species[&"gardon"]
	var cap: int = EM.creel_capacity()
	_check(cap == 10, "capacité de départ")
	for i in cap:
		_check(not EM.register_catch(gardon, 20.0, 0.1, false, 1, 1.0).is_empty(), "prise gardée")
	_check(EM.register_catch(gardon, 20.0, 0.1, false, 1, 1.0).is_empty(), "bourriche pleine : prise relâchée")
	_check(int(GS.stat("released")) == 1, "relâché compté")
	EM.set_favorite(int(GS.creel[0]["uid"]), true)
	var expected: BigNumber = EM.total_value(GS.creel)
	var got: BigNumber = EM.sell(GS.creel.duplicate())
	_check(got.compare(expected) == 0, "vente = somme des valeurs hors favoris")
	_check(GS.creel.size() == 1 and GS.creel[0]["fav"], "le favori reste dans la bourriche")
	_check(GS.gold.ge(got), "or crédité")
	GS.gold = BigNumber.of(10000.0)
	var bought: int = EM.buy(&"bourriche", 1)
	_check(bought == 1 and EM.creel_capacity() == cap + 2, "amélioration de bourriche")
	var before: BigNumber = GS.gold
	var n: int = EM.buy(&"canne", 0)
	_check(n > 1 and GS.gold.compare(before) < 0, "achat max")
	_check(not EM.can_buy(&"canne", 1) or GS.gold.ge(EM.purchase_cost(&"canne", 1)), "coût cohérent")
	EM.playing = false
	GS.reset()


func _test_objectives() -> void:
	GS.reset()
	EM.playing = true
	var first: Dictionary = EM.current_objectives()[0]
	_check(first["kind"] == "sits", "premier objectif : s'installer")
	GS.add_stat("sits")
	GS.add_stat("catches")
	EM.check_objectives()
	_check(int(GS.objective_index["secondes"]) == 2, "objectifs enchaînés")
	_check(Objectives.current("secondes", 99)["target"] > 0.0, "objectifs générés à l'infini")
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
	GS.creel.append({"uid": GS.new_uid(), "id": &"perche", "cm": 22.0, "kg": 0.2,
		"value": BigNumber.of(19.5), "perfect": true, "fav": true})
	GS.stats["catches"] = 7
	_check(SM.save_game(), "écriture de la sauvegarde")
	_check(SM.save_game(), "deuxième écriture (copie de secours)")
	var snapshot: String = JSON.stringify(GS.to_dict())
	GS.reset()
	_check(SM.load_game(), "lecture de la sauvegarde")
	var again: String = JSON.stringify(GS.to_dict())
	_check(again == snapshot, "aller-retour identique")
	if again != snapshot:
		print(snapshot, "\n", again)
	_check(GS.creel[0]["id"] == &"perche" and GS.creel[0]["fav"], "bourriche restaurée")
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
	# Horloge reculée.
	var future: Dictionary = GS.to_dict()
	future["saved_at"] = int(Time.get_unix_time_from_system()) + 3600
	SM.apply(future)
	_check(GS.clock_rewound, "horloge reculée détectée")
	_check(SM.parse(JSON.stringify({"version": 999})).is_empty(), "version inconnue refusée")
	for name: String in ["sauvegarde.json", "sauvegarde.bak", "sauvegarde.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	SM.base_dir = "user://"
	GS.reset()


func _test_rarity_table() -> void:
	var w0: Dictionary = CatchTable.weights(0.0, 0)
	var sum: float = 0.0
	for r: StringName in w0:
		sum += w0[r]
	_check(_near(sum, 1.0), "poids normalisés")
	_check(_near(w0[&"commun"], (60.0 + 0.009 + 0.0009 + 0.00009 + 0.00001) / 100.0), "rangs verrouillés reversés au Commun")
	_check(w0[&"ancestral"] == 0.0 and w0[&"secret"] == 0.0, "rangs verrouillés jamais tirés")
	var all: Dictionary = CatchTable.weights(0.0, 10)
	_check(_near(all[&"rare"], 0.10) and _near(all[&"secret"], 1e-7), "table de base complète au 10e prestige")
	var lucky: Dictionary = CatchTable.weights(1.0, 10)
	_check(_near(lucky[&"rare"] / lucky[&"commun"], 2.0 * 10.0 / 60.0), "Chance +100 % : Rare et mieux ×2")
	_check(_near(lucky[&"peu_commun"] / lucky[&"commun"], 25.0 / 60.0), "Chance sans effet sous Rare")
	var u := EM.upgrade(&"chance") as UpgradeData
	_check(u != null and _near(u.effect_at(10), 0.2) and _near(u.effect_at(150), 3.0), "Chance : sans palier, plafond +300 %")
	var zone: Dictionary = EM.zone_weights(&"etang", false, false)
	var zsum: float = 0.0
	for r: StringName in zone:
		zsum += zone[r]
	_check(_near(zsum, 1.0), "poids de l'étang normalisés")
	var psum: float = 0.0
	for f: FishData in EM.zone_species(&"etang"):
		psum += EM.species_chance(f, {&"gardon": 3.0})
	_check(_near(psum, 1.0, 1e-9), "probabilités des espèces de l'étang : total 100 %")
	_check(EM.zone_species(&"etang").size() == 16, "16 espèces dans l'étang")


## 10 millions de tirages sur la table complète : chaque rang tombe dans sa marge (5 écarts-types, au moins ±6).
func _test_rarity_draws() -> void:
	const N: int = 10_000_000
	var w: Dictionary = CatchTable.weights(0.0, 10)
	var cum: PackedFloat64Array = CatchTable.cumulative(w)
	var counts := PackedInt64Array()
	counts.resize(cum.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	var start: int = Time.get_ticks_msec()
	for i in N:
		counts[CatchTable.draw_index(cum, rng.randf())] += 1
	var ok: bool = true
	for i in Rarities.ORDER.size():
		var p: float = w[Rarities.ORDER[i]]
		var expected: float = N * p
		var tol: float = maxf(5.0 * sqrt(expected * (1.0 - p)), 6.0)
		if absf(counts[i] - expected) > tol:
			ok = false
			printerr("  %s : %d tirages, %.1f attendus (±%.1f)" % [Rarities.ORDER[i], counts[i], expected, tol])
	_check(ok, "10 M de tirages conformes à la table (%d ms)" % (Time.get_ticks_msec() - start))
	_check(CatchTable.draw(w, 0.0) == &"commun" and CatchTable.draw(w, 0.9999999999) == &"secret", "bornes du tirage")


func _test_pity() -> void:
	var w: Dictionary = CatchTable.weights(0.0, 0)
	_check(CatchTable.pity_floor({&"legendaire": 148}, 0) == &"", "pas de pitié avant le seuil")
	_check(CatchTable.pity_floor({&"legendaire": 149}, 0) == &"legendaire", "150e prise : Légendaire garanti")
	_check(CatchTable.pity_floor({&"legendaire": 149, &"mythique": 1499}, 0) == &"mythique", "la pitié la plus haute l'emporte")
	_check(CatchTable.pity_floor({&"ancestral": 20000}, 0) == &"", "pitié Ancestral inactive tant que le rang est verrouillé")
	var r: Dictionary = CatchTable.restrict(w, &"legendaire")
	_check(r[&"epique"] == 0.0 and _near(r[&"legendaire"] / r[&"mythique"], 0.9 / 0.09), "pitié : mêmes proportions au-dessus du seuil")
	var p: Dictionary = CatchTable.next_pity({&"legendaire": 40, &"mythique": 40, &"ancestral": 0}, &"legendaire", 0)
	_check(p[&"legendaire"] == 0 and p[&"mythique"] == 41 and p[&"ancestral"] == 0, "remise à zéro au seuil atteint")
	# Simulation : jamais plus de 150 prises sans Légendaire, ni 1 500 sans Mythique.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pity: Dictionary = {&"legendaire": 0, &"mythique": 0, &"ancestral": 0}
	var gap_l: int = 0
	var gap_m: int = 0
	var worst_l: int = 0
	var worst_m: int = 0
	for i in 60000:
		var floor_rank: StringName = CatchTable.pity_floor(pity, 0)
		var rank: StringName = CatchTable.draw(CatchTable.restrict(w, floor_rank), rng.randf())
		gap_l = 0 if Rarities.rank(rank) >= Rarities.rank(&"legendaire") else gap_l + 1
		gap_m = 0 if Rarities.rank(rank) >= Rarities.rank(&"mythique") else gap_m + 1
		worst_l = maxi(worst_l, gap_l)
		worst_m = maxi(worst_m, gap_m)
		pity = CatchTable.next_pity(pity, rank, 0)
	_check(worst_l <= 149 and worst_m <= 1499, "pitié respectée sur 60 000 prises (%d, %d)" % [worst_l, worst_m])
	GS.reset()
	GS.pity[&"legendaire"] = 149
	var f: FishData = EM.draw_fish(&"etang", {}, false, rng)
	_check(Rarities.rank(f.rarity) >= Rarities.rank(&"legendaire"), "tirage de l'étang sous pitié")
	EM.register_catch(f, f.size_min_cm, 1.0, false, 0, 1.0)
	_check(int(GS.pity[&"legendaire"]) == 0, "pitié remise à zéro après la prise")
	GS.reset()


func _test_mutations() -> void:
	_check(_near(Mutations.multiplier([]), 1.0), "sans mutation : ×1")
	_check(_near(Mutations.multiplier([&"dore", &"cristal"]), 23.0), "Doré ×3 + Cristal ×20 = ×23")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var dore: int = 0
	var gele: int = 0
	const N: int = 1_000_000
	for i in N:
		var m: Array[StringName] = Mutations.roll(rng, 1)
		if &"dore" in m:
			dore += 1
		if &"gele" in m:
			gele += 1
	_check(absf(dore - N * 0.015) < 5.0 * sqrt(N * 0.015), "Doré : 1,5 %% (%d sur 1 M)" % dore)
	_check(gele == 0, "Gelé seulement sous la neige")
	var snow: int = 0
	for i in 200_000:
		if &"gele" in Mutations.roll(rng, 1, ["neige"]):
			snow += 1
	_check(absf(snow - 2000.0) < 5.0 * sqrt(2000.0), "Gelé : 1 % sous la neige")
	GS.reset()
	var gardon: FishData = EM.species[&"gardon"]
	_check(_near(EM.catch_value(gardon, gardon.size_min_cm, false, 1.0, [&"dore"]).to_float(), 12.0), "valeur ×3 pour un Doré")
	GS.reset()


func _test_collection() -> void:
	_check(CatchTable.collection_rank(&"commun", 0) == 0 and CatchTable.collection_rank(&"commun", 1) == 1
		and CatchTable.collection_rank(&"commun", 10) == 2 and CatchTable.collection_rank(&"commun", 250) == 4,
		"rangs Commun : 1, 10, 50, 250")
	_check(CatchTable.collection_rank(&"mythique", 3) == 2 and CatchTable.collection_rank(&"celeste", 10) == 4,
		"rangs des grandes raretés")
	_check(CatchTable.next_rank_target(&"epique", 6) == 25, "prochain rang Épique")
	GS.reset()
	EM.playing = true
	var gardon: FishData = EM.species[&"gardon"]
	for i in 10:
		EM.register_catch(gardon, 20.0, 0.1, false, 0, 1.0)
	_check(EM.collection_rank(gardon) == 2, "gardon : Argent après 10 prises")
	_check(_near(EM.collection_bonus(), 1.0 + 2.0 * EM.RANK_VALUE_BONUS), "bonus d'Aquapédia")
	for f: FishData in EM.zone_species(&"etang"):
		if EM.is_rank_unlocked(f.rarity):
			GS.caught[f.id] = maxi(int(GS.caught.get(f.id, 0)), 1)
	_check(EM.page_complete(&"etang"), "page complète sans les rangs verrouillés")
	_check(Objectives.measure("discovered") == 14.0, "14 espèces accessibles découvertes")
	EM.playing = false
	GS.reset()


func _test_migration() -> void:
	var v1: Dictionary = {"version": 1, "gold": 50, "creel": [{"uid": 3, "id": "gardon", "cm": 20.0, "kg": 0.1,
		"value": 5, "perfect": false, "fav": false}], "caught": {"gardon": 1}}
	var data: Dictionary = SM.parse(JSON.stringify(v1))
	_check(not data.is_empty() and int(data["version"]) == GS.VERSION, "sauvegarde v1 migrée")
	SM.apply(data)
	_check(GS.pity.has(&"legendaire") and int(GS.pity[&"legendaire"]) == 0, "pitié initialisée")
	_check((GS.creel[0]["mut"] as Array).is_empty(), "prises sans mutation")
	GS.reset()
