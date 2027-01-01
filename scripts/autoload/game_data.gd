extends Node
## Carga todos los JSON de diseño. El juego no hardcodea nombres, misiones ni curvas de dificultad.

var difficulty: Dictionary = {}
var economy_def: Dictionary = {}
var missions: Array = []
var characters: Dictionary = {}
## Nombres de pila para los vecinos.
var residents: Dictionary = {}
var schedules: Dictionary = {}
var city: Dictionary = {}
var graphics: Dictionary = {}
var ui: Dictionary = {}
var vehicles: Dictionary = {}
var weapons: Dictionary = {}
var crowd: Dictionary = {}
var signs: Dictionary = {}
var world: Dictionary = {}
var transit: Dictionary = {}
var visual: Dictionary = {}
var character_animations: Dictionary = {}
var character_models: Dictionary = {}
var animals: Dictionary = {}
var street_life: Dictionary = {}
var story: Dictionary = {}
var neighbors: Dictionary = {}
var society: Dictionary = {}
var threat: Dictionary = {}
var crimes: Dictionary = {}
var roles: Dictionary = {}
var director: Dictionary = {}
var buildings: Dictionary = {}
var music: Dictionary = {}
var director_safety: Dictionary = {}

func _ready() -> void:
	reload()


func reload() -> void:
	difficulty = _load("res://data/difficulty.json")
	economy_def = _load("res://data/economy.json")
	var mission_file: Dictionary = _load("res://data/missions.json")
	missions = mission_file.get("missions", [])
	var character_file: Dictionary = _load("res://data/characters.json")
	characters = character_file.get("characters", {})
	residents = character_file.get("residents", {})
	var schedule_file: Dictionary = _load("res://data/schedules.json")
	schedules = schedule_file.get("schedules", {})
	city = _load("res://data/city_layout.json")
	graphics = _load("res://data/graphics_presets.json")
	ui = _load("res://data/ui_es.json")
	vehicles = _load("res://data/vehicles.json")
	weapons = _load("res://data/weapons.json")
	crowd = _load("res://data/crowd.json")
	signs = _load("res://data/signs.json")
	world = _load("res://data/world.json")
	transit = _load("res://data/transit.json")
	visual = _load("res://data/visual_style.json")
	character_animations = _load("res://data/character_animations.json")
	character_models = _load("res://data/character_models.json")
	animals = _load("res://data/animals.json")
	street_life = _load("res://data/street_life.json")
	story = _load("res://data/story.json")
	neighbors = _load("res://data/neighbors.json")
	society = _load("res://data/society.json")
	threat = _load("res://data/threat.json")
	crimes = _load("res://data/crimes.json")
	roles = _load("res://data/roles.json")
	buildings = _load("res://data/buildings.json")
	music = _load("res://data/music.json")
	director = _load("res://data/director.json")
	director_safety = _load("res://data/director_safety.json")


func _load(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("No se pudo leer %s" % path)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("JSON inválido %s" % path)
		return {}
	return parsed


func t(key: String) -> String:
	return str(ui.get(key, key))


func num(path: String, fallback: float = 0.0) -> float:
	var value = _dig(difficulty, path)
	if value == null:
		return fallback
	return float(value)


func integer(path: String, fallback: int = 0) -> int:
	return int(num(path, float(fallback)))


func flag(path: String, fallback: bool = false) -> bool:
	var value = _dig(difficulty, path)
	if value == null:
		return fallback
	return bool(value)


## Lectura por ruta con puntos para otros diccionarios de datos (por ejemplo, la imagen).
func dig(root: Dictionary, path: String) -> Variant:
	return _dig(root, path)


func _dig(root: Dictionary, path: String):
	var node = root
	for part in path.split("."):
		if typeof(node) != TYPE_DICTIONARY or not node.has(part):
			return null
		node = node[part]
	return node


func character(id: String) -> Dictionary:
	return characters.get(id, {})


func mission(id: String) -> Dictionary:
	for entry in missions:
		if str(entry.get("id", "")) == id:
			return entry
	return {}


func schedule(id: String) -> Array:
	return schedules.get(id, [])
