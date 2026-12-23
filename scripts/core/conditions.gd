class_name Conditions
extends RefCounted
## Conditions de la méta-progression, écrites en texte court dans les données (objets, pêcheurs, défis) :
## « genre:argument:argument ». Elles se mesurent sur la partie (GameState) : ce qui est atteint une fois
## le reste (records, compteurs qui ne font que monter).
##
## Genres :
##   ""                         toujours vraie (disponible dès le début)
##   victoires:N   runs:N   manches:N   boss:N   boss_net:N   prises:N   especes:N   mutant:N   combo:N
##                              runs gagnées, runs jouées, manches gagnées (toutes runs), manches boss gagnées,
##                              manches boss gagnées sans aucun échec, prises, espèces découvertes,
##                              prises mutantes, meilleur combo
##   parfaits_run:N             prises après un lancer parfait, dans une même run
##   or_run:N                   or pêché dans une même run
##   espece:<id>[:N]            prises d'une espèce (1 par défaut)
##   mutation:<espece>:<mut>    une prise de cette espèce avec cette mutation
##   victoire_avec:<pecheur>    une run gagnée avec ce pêcheur de départ
##   victoire_sans_objet:N      runs gagnées sans avoir eu un seul objet
##   defi:<id>                  défi réussi

## Compteurs simples : genre → [statistique de GameState, texte au singulier, texte au pluriel].
const COUNTERS := {
	"victoires": ["victories", "Gagne une run", "Gagne %s runs"],
	"runs": ["runs", "Joue une run", "Joue %s runs"],
	"manches": ["rounds_won", "Gagne une manche", "Gagne %s manches au total"],
	"boss": ["bosses_won", "Gagne une manche boss", "Gagne %s manches boss"],
	"boss_net": ["clean_bosses", "Gagne une manche boss sans casser la ligne",
		"Gagne %s manches boss sans casser la ligne"],
	"prises": ["catches", "Attrape ton premier poisson", "Attrape %s poissons au total"],
	"mutant": ["mutations", "Pêche un poisson mutant", "Pêche %s poissons mutants"],
	"combo": ["best_combo", "Réussis une prise", "Enchaîne %s prises sans en rater"],
	"parfaits_run": ["best_run_perfects", "Remonte un poisson après un lancer parfait", "Remonte %s poissons après un lancer parfait dans une même run"],
	"or_run": ["best_run_earned", "Pêche de l'or", "Pêche %s pièces d'or dans une même run"],
	"victoire_sans_objet": ["wins_no_item", "Gagne une run sans aucun objet", "Gagne %s runs sans aucun objet"],
}


## Avancement : (valeur actuelle, valeur à atteindre).
static func progress(cond: String) -> Vector2:
	cond = cond.strip_edges()
	if cond == "":
		return Vector2.ONE
	var p: PackedStringArray = cond.split(":")
	var kind: String = p[0]
	if COUNTERS.has(kind):
		return Vector2(GameState.stat(COUNTERS[kind][0]), _num(p, 1, 1.0))
	match kind:
		"especes":
			return Vector2(discovered(), _num(p, 1, 1.0))
		"espece":
			return Vector2(float(GameState.caught.get(StringName(_arg(p, 1)), 0)), _num(p, 2, 1.0))
		"mutation":
			return Vector2(float(GameState.mut_caught.get("%s:%s" % [_arg(p, 1), _arg(p, 2)], 0)), 1.0)
		"victoire_avec":
			return Vector2(GameState.stat("wins_" + _arg(p, 1)), _num(p, 2, 1.0))
		"defi":
			return Vector2(1.0 if GameState.challenges.has(StringName(_arg(p, 1))) else 0.0, 1.0)
	push_warning("Condition inconnue : %s" % cond)
	return Vector2(0.0, 1.0)


static func met(cond: String) -> bool:
	var v: Vector2 = progress(cond)
	return v.x >= v.y


## Ce qu'il faut faire, en une phrase (« Gagne 3 runs », « Pêche un brochet »…).
static func describe(cond: String) -> String:
	cond = cond.strip_edges()
	if cond == "":
		return "Disponible dès le début"
	var p: PackedStringArray = cond.split(":")
	var kind: String = p[0]
	if COUNTERS.has(kind):
		var n: float = _num(p, 1, 1.0)
		if n <= 1.0:
			return COUNTERS[kind][1]
		return COUNTERS[kind][2] % BigNumber.of(n).format()
	match kind:
		"especes":
			var n: int = int(_num(p, 1, 1.0))
			return "Découvre %d espèce%s" % [n, "s" if n > 1 else ""]
		"espece":
			# Tournure sans article : « À pêcher : Brochet » vaut pour toutes les espèces.
			var n: int = int(_num(p, 2, 1.0))
			var name: String = _species_name(_arg(p, 1))
			return "À pêcher : %s" % name if n <= 1 else "À pêcher %d fois : %s" % [n, name]
		"mutation":
			return "À pêcher : %s %s" % [_species_name(_arg(p, 1)), Mutations.display_name(StringName(_arg(p, 2)))]
		"victoire_avec":
			var f: FisherData = MetaManager.fisher(StringName(_arg(p, 1)))
			return "Gagne une run avec %s" % (f.display_name if f != null else _arg(p, 1))
		"defi":
			var c: ChallengeData = MetaManager.challenge(StringName(_arg(p, 1)))
			return "Réussis le défi « %s »" % (c.display_name if c != null else _arg(p, 1))
	return cond


## « 2 / 3 », ou vide pour une condition à une seule étape.
static func progress_text(cond: String) -> String:
	var v: Vector2 = progress(cond)
	if v.y <= 1.0:
		return ""
	return "%s / %s" % [BigNumber.of(minf(v.x, v.y)).format(), BigNumber.of(v.y).format()]


## Espèces déjà pêchées au moins une fois.
static func discovered() -> int:
	var n: int = 0
	for id: StringName in GameState.caught:
		if int(GameState.caught[id]) > 0:
			n += 1
	return n


static func _species_name(id: String) -> String:
	var f: FishData = EconomyManager.species.get(StringName(id))
	return f.display_name if f != null else id


static func _arg(p: PackedStringArray, i: int) -> String:
	return p[i] if p.size() > i else ""


static func _num(p: PackedStringArray, i: int, default: float) -> float:
	return p[i].to_float() if p.size() > i and p[i].is_valid_float() else default
