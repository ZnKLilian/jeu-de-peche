extends Node
## Sauvegarde versionnée dans user:// : toutes les 30 s pendant une partie et à la fermeture du jeu.
## Écriture sûre : le fichier est d'abord écrit à côté puis relu, l'ancienne sauvegarde devient la copie
## de secours, et seulement alors le nouveau fichier prend sa place. Au chargement, si le fichier principal
## est illisible, la copie de secours est utilisée.

const PATH: String = "user://sauvegarde.json"
const BACKUP_PATH: String = "user://sauvegarde.bak"
const TEMP_PATH: String = "user://sauvegarde.tmp"
const AUTOSAVE_PERIOD: float = 30.0
const EXPORT_PREFIX: String = "PECHE1:"

## Vrai pendant une partie : sauvegarde automatique et à la fermeture.
var enabled: bool = false
## Dossier de sauvegarde (modifiable par les tests).
var base_dir: String = "user://"

var _timer: float = 0.0


func _process(delta: float) -> void:
	if not enabled:
		return
	_timer += delta
	if _timer >= AUTOSAVE_PERIOD:
		_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and enabled:
		save_game()


func has_save() -> bool:
	return FileAccess.file_exists(_path(PATH)) or FileAccess.file_exists(_path(BACKUP_PATH))


## Écrit l'état courant. Renvoie vrai si la sauvegarde est sur le disque.
func save_game() -> bool:
	GameState.saved_at = int(Time.get_unix_time_from_system())
	var text: String = JSON.stringify(GameState.to_dict(), "\t")
	if not _write(_path(TEMP_PATH), text):
		return false
	# Vérification : le fichier écrit se relit à l'identique avant de remplacer quoi que ce soit.
	if _read(_path(TEMP_PATH)) != text:
		push_warning("Sauvegarde : relecture incorrecte, l'ancienne sauvegarde est conservée.")
		return false
	if FileAccess.file_exists(_path(PATH)):
		DirAccess.copy_absolute(_abs(PATH), _abs(BACKUP_PATH))
	var err: Error = DirAccess.rename_absolute(_abs(TEMP_PATH), _abs(PATH))
	if err != OK:
		push_warning("Sauvegarde : impossible de remplacer le fichier (%s)." % error_string(err))
		return false
	_timer = 0.0
	EventBus.game_saved.emit()
	return true


## Charge la sauvegarde (ou sa copie de secours). Renvoie faux si aucune n'est lisible.
func load_game() -> bool:
	for path: String in [PATH, BACKUP_PATH]:
		var data: Dictionary = parse(_read(_path(path)))
		if data.is_empty():
			continue
		apply(data)
		return true
	return false


## Résumé de la sauvegarde sur le disque, sans la charger (or formaté, prises, temps de jeu) ; vide sinon.
func peek() -> Dictionary:
	for path: String in [PATH, BACKUP_PATH]:
		var data: Dictionary = parse(_read(_path(path)))
		if data.is_empty():
			continue
		var stats: Dictionary = data.get("stats", {}) if data.get("stats", {}) is Dictionary else {}
		return {
			"gold": BigNumber.from_save(data.get("gold", 0)).format(),
			"catches": float(stats.get("catches", 0)),
			"play_time": float(stats.get("play_time", 0)),
		}
	return {}


## Analyse et migre un texte de sauvegarde ; dictionnaire vide si invalide.
func parse(text: String) -> Dictionary:
	if text.is_empty():
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var parsed: Variant = json.data
	if not parsed is Dictionary:
		return {}
	var data: Dictionary = parsed
	if not data.has("version") or int(data["version"]) > GameState.VERSION:
		return {}
	return migrate(data)


## Met à niveau une sauvegarde d'une version antérieure (une étape par version).
func migrate(data: Dictionary) -> Dictionary:
	var v: int = int(data.get("version", 1))
	if v < 2:
		# Version 2 : pitié, prestiges et mutations des prises (rien de tout ça n'existait avant).
		data["pity"] = {"legendaire": 0, "mythique": 0, "ancestral": 0}
		data["prestige_count"] = 0
		for f: Variant in data.get("creel", []):
			if f is Dictionary:
				(f as Dictionary)["mut"] = []
		v = 2
	if v < 3:
		# Version 3 : vivier et aides automatiques. De nouveaux objectifs s'intercalent dans les listes :
		# l'avancement est décalé d'autant pour que l'objectif en cours reste le même.
		data["tank"] = {}
		data["auto_sell"] = {}
		var o: Variant = data.get("objectives", {})
		if o is Dictionary:
			var m: int = int((o as Dictionary).get("minutes", 0))
			o["minutes"] = m + (3 if m >= 8 else 1 if m >= 5 else 0)
			var h: int = int((o as Dictionary).get("heures", 0))
			o["heures"] = h + (2 if h >= 9 else 0)
		v = 3
	data["version"] = maxi(v, GameState.VERSION)
	return data


func apply(data: Dictionary) -> void:
	GameState.from_dict(data)
	var now: int = int(Time.get_unix_time_from_system())
	# Horloge reculée : aucun gain basé sur le temps écoulé ne sera accordé.
	GameState.clock_rewound = GameState.saved_at > 0 and now < GameState.saved_at
	EventBus.game_loaded.emit()


## Nouvelle partie : état neuf (la sauvegarde existante n'est remplacée qu'à la prochaine écriture).
func new_game() -> void:
	GameState.reset()
	EventBus.game_loaded.emit()


## Texte d'export (à copier-coller) de la partie en cours.
func export_text() -> String:
	GameState.saved_at = int(Time.get_unix_time_from_system())
	return EXPORT_PREFIX + Marshalls.utf8_to_base64(JSON.stringify(GameState.to_dict()))


## Importe un texte d'export : il devient la partie en cours et est aussitôt sauvegardé.
func import_text(text: String) -> bool:
	text = text.strip_edges()
	if not text.begins_with(EXPORT_PREFIX):
		return false
	var data: Dictionary = parse(Marshalls.base64_to_utf8(text.trim_prefix(EXPORT_PREFIX)))
	if data.is_empty():
		return false
	apply(data)
	return save_game()


func _path(name: String) -> String:
	return base_dir.path_join(name.trim_prefix("user://"))


func _abs(name: String) -> String:
	return ProjectSettings.globalize_path(_path(name))


static func _write(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Sauvegarde : écriture impossible (%s)." % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.close()
	return true


static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()
