extends Node
## Nivel de búsqueda 0-5. Sube con delitos y baja solo fuera de la vista.

var level: int = 0
var time_since_seen: float = 0.0
var decay_accum: float = 0.0
var heat_district := ""
## Los fija la respuesta de la ciudad según las víctimas. 0 = sin tope propio.
var ceiling: int = 0
var escape_factor: float = 1.0

func _ready() -> void:
	reset()


func reset() -> void:
	level = 0
	time_since_seen = 0.0
	decay_accum = 0.0
	heat_district = ""
	ceiling = 0
	escape_factor = 1.0


func commit_crime(crime_id: String, witnessed: bool) -> void:
	var table: Dictionary = GameData.difficulty.get("wanted", {}).get("crimes", {})
	var entry: Dictionary = table.get(crime_id, {})
	var stars := int(entry.get("stars", 0))
	if not witnessed:
		stars = mini(stars, int(entry.get("unwitnessed_stars", 0)))
	if stars <= 0:
		return
	var top := _max_level() if ceiling <= 0 else mini(ceiling, _max_level())
	# El tope frena la subida, pero nunca rebaja una búsqueda que ya era mayor.
	set_level(maxi(level, mini(top, level + stars)))
	EventBus.crime_committed.emit(crime_id, witnessed)


func set_level(value: int) -> void:
	var next := clampi(value, 0, _max_level())
	if next == level:
		return
	level = next
	decay_accum = 0.0
	EventBus.wanted_changed.emit(level)


func escape_scale(district_id: String, in_transit: bool) -> float:
	if in_transit:
		return 2.6
	if heat_district != "" and district_id != "" and district_id != heat_district:
		return 1.9
	return 1.0


func note_place(district_id: String, in_transit: bool, seen: bool, delta: float) -> void:
	if seen and not in_transit:
		heat_district = district_id
		notify_seen(true, delta)
		return
	notify_seen(false, delta * escape_scale(district_id, in_transit) * escape_factor)


func notify_seen(seen: bool, delta: float) -> void:
	if seen:
		time_since_seen = 0.0
		decay_accum = 0.0
		return
	time_since_seen += delta
	var delay := GameData.num("wanted.decay_delay_seconds", 14.0)
	if time_since_seen < delay or level <= 0:
		return
	decay_accum += delta
	if decay_accum >= _interval_for_level():
		decay_accum = 0.0
		set_level(level - 1)


func police_count() -> int:
	var counts: Array = GameData.difficulty.get("wanted", {}).get("police_counts", [])
	if level < 0 or level >= counts.size():
		return 0
	if level < int(GameData.num("wanted.police_spawn_min_level", 2)):
		return 0
	return int(counts[level])


func police_cars() -> int:
	var counts: Array = GameData.difficulty.get("wanted", {}).get("police_cars", [])
	return int(counts[level]) if level >= 0 and level < counts.size() else 0


func wants_police_car() -> bool:
	return police_cars() > 0


func _max_level() -> int:
	return int(GameData.num("wanted.max_level", 5))


func _interval_for_level() -> float:
	var table: Array = GameData.difficulty.get("wanted", {}).get("decay_interval_by_level", [])
	if level >= 0 and level < table.size():
		return float(table[level])
	return 18.0
