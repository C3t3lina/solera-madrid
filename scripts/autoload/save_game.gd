extends Node
## Partida versionada. Las migraciones viven en migrate() para no romper saves viejos.

const CURRENT_VERSION := 4
var path: String = "user://solera_save.json"
## Al dormir se guarda aparte: una partida nueva no pisa la que guardaste tú.
var auto_path: String = "user://solera_auto.json"

func collect() -> Dictionary:
	var player_state := {
		"position": [0, 1, 0],
		"yaw": 0.0,
		"health": GameData.num("player.max_health", 55),
		"ammo_mag": 0,
		"ammo_reserve": 0,
		"weapon": "fists",
		"stamina": GameData.num("player.stamina_seconds", 7.5),
	}
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player != null and player.has_method("export_save"):
		player_state = player.export_save()
	return {
		"save_version": CURRENT_VERSION,
		"money": Economy.balance,
		"ledger": Economy.ledger.duplicate(true),
		"wanted": Wanted.level,
		"clock_hour": GameClock.hour,
		"missions": MissionManager.export_state(),
		"player": player_state,
		"jornada": Needs.export_state(),
		"bonds": Bonds.export_state(),
		"director": Director.export_state(),
		"story": GameFlow.story.export_state(),
		"career": GameFlow.career.export_state(),
		"crimes": _crimes().export_state() if _crimes() != null else {},
		"neighbors": _town().export_state() if _town() != null else {},
		"souk": _souk().export_state() if _souk() != null else {},
		"society": _society().export_state() if _society() != null else {},
	}


func migrate(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var version := int(out.get("save_version", 0))
	if version < 1:
		if not out.has("money"):
			out["money"] = int(GameData.num("economy.start_cash", 180))
		if not out.has("wanted"):
			out["wanted"] = 0
		if not out.has("clock_hour"):
			out["clock_hour"] = 16.5
		if typeof(out.get("missions")) != TYPE_DICTIONARY:
			out["missions"] = {}
		if typeof(out.get("player")) != TYPE_DICTIONARY:
			out["player"] = {
				"position": [0, 1, 0],
				"yaw": 0.0,
				"health": GameData.num("player.max_health", 55),
				"ammo_mag": 0,
				"ammo_reserve": 0,
				"weapon": "fists",
			}
		if typeof(out.get("ledger")) != TYPE_ARRAY:
			out["ledger"] = []
		version = 1
	if version < 2:
		if typeof(out.get("jornada")) != TYPE_DICTIONARY:
			out["jornada"] = {
				"hunger": 78.0,
				"energy": 82.0,
				"hygiene": 70.0,
				"mood": 74.0,
				"owned": [],
				"arrears": 0,
				"flat_locked": false,
			}
		version = 2
	if version < 3:
		if typeof(out.get("bonds")) != TYPE_DICTIONARY:
			out["bonds"] = {"scores": {}, "focus_id": ""}
		version = 3
	if version < 4:
		if typeof(out.get("director")) != TYPE_DICTIONARY:
			out["director"] = {}
		version = 4
	out["save_version"] = CURRENT_VERSION
	return out


func _crimes() -> Crimes:
	return get_tree().get_first_node_in_group("crimes") as Crimes if is_inside_tree() else null


func _town() -> Neighbors:
	return get_tree().get_first_node_in_group("neighbors") as Neighbors if is_inside_tree() else null


func _society() -> Society:
	return get_tree().get_first_node_in_group("society") as Society if is_inside_tree() else null


func _souk() -> Souk:
	return get_tree().get_first_node_in_group("souk") as Souk if is_inside_tree() else null


## La más reciente de las dos, o vacío si no hay ninguna.
func latest() -> String:
	var best := ""
	for file_path: String in [path, auto_path]:
		if FileAccess.file_exists(file_path) and (best == "" or FileAccess.get_modified_time(file_path) > FileAccess.get_modified_time(best)):
			best = file_path
	return best


func save_to(target: String = "") -> bool:
	var file_path := target if target != "" else path
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo guardar en %s" % file_path)
		return false
	file.store_string(JSON.stringify(collect(), "\t"))
	return true


func load_from(target: String = "") -> bool:
	var file_path := target if target != "" else path
	if not FileAccess.file_exists(file_path):
		return false
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	apply_data(migrate(parsed))
	EventBus.game_loaded.emit()
	return true


func apply_data(data: Dictionary) -> void:
	Economy.import_state({"balance": int(data.get("money", 0)), "ledger": data.get("ledger", [])})
	Wanted.set_level(int(data.get("wanted", 0)))
	GameClock.set_hour(float(data.get("clock_hour", 16.5)))
	var jornada = data.get("jornada", {})
	if typeof(jornada) == TYPE_DICTIONARY:
		Needs.import_state(jornada)
	var bonds = data.get("bonds", {})
	if typeof(bonds) == TYPE_DICTIONARY:
		Bonds.import_state(bonds)
	var director = data.get("director", {})
	if typeof(director) == TYPE_DICTIONARY:
		Director.import_state(director)
	var story = data.get("story", {})
	GameFlow.story.import_state(story if typeof(story) == TYPE_DICTIONARY else {})
	var career = data.get("career", {})
	GameFlow.career.import_state(career if typeof(career) == TYPE_DICTIONARY else {})
	var town = data.get("neighbors", {})
	if _town() != null and typeof(town) == TYPE_DICTIONARY:
		_town().import_state(town)
	var souk = data.get("souk", {})
	if _souk() != null and typeof(souk) == TYPE_DICTIONARY:
		_souk().import_state(souk)
	var society = data.get("society", {})
	if _society() != null and typeof(society) == TYPE_DICTIONARY:
		_society().import_state(society)
	var crimes = data.get("crimes", {})
	if _crimes() != null and typeof(crimes) == TYPE_DICTIONARY:
		_crimes().import_state(crimes)
	var missions = data.get("missions", {})
	if typeof(missions) == TYPE_DICTIONARY:
		MissionManager.import_state(missions)
	var player_state = data.get("player", {})
	if typeof(player_state) != TYPE_DICTIONARY:
		return
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("apply_save_state"):
		player.apply_save_state(player_state)
