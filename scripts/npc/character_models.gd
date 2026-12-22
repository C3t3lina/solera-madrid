class_name CharacterModels
extends RefCounted
## Registro de modelos realistas. Un modelo sin licencia, autoría o mayoría de edad no se carga.

static func problem(entry: Dictionary) -> String:
	if not bool(entry.get("adult", false)):
		return "falta adult: true"
	if not str(entry.get("license", "")) in (GameData.character_models.get("allowed_licenses", []) as Array):
		return "licencia no admitida"
	if str(entry.get("author", "")) == "" or str(entry.get("source", "")) == "":
		return "falta autor o fuente"
	if not ResourceLoader.exists(str(entry.get("path", ""))):
		return "no existe el archivo"
	return ""


static func entry_for(palette: Dictionary) -> Dictionary:
	var id := str(palette.get("model", ""))
	if id == "":
		return {}
	for entry: Dictionary in GameData.character_models.get("models", []):
		if str(entry.get("id", "")) != id:
			continue
		var reason := problem(entry)
		if reason == "":
			return entry
		push_warning("Modelo %s descartado: %s" % [id, reason])
	return {}


static var _turns: Dictionary = {}


## Modelo para un papel. Rota por la lista para que no se repita la misma cara seguida.
static func cast(role: String) -> String:
	var roles: Dictionary = GameData.character_models.get("cast", {})
	var key := role
	if OS.has_feature("mobile") and roles.has(role + "_mobile"):
		key = role + "_mobile"
	var options: Array = roles.get(key, [])
	if options.is_empty():
		return ""
	var turn := int(_turns.get(key, 0))
	_turns[key] = turn + 1
	return str(options[turn % options.size()])


## Copia de la paleta con el modelo de su papel. Si ya pedía uno, se respeta.
static func dress(palette: Dictionary, role: String) -> Dictionary:
	var out := palette.duplicate()
	if not out.has("model"):
		out["model"] = cast(role)
	return out


static var _pending: PackedStringArray = []
static var _kept: Array[Resource] = []


## Empieza a cargar en segundo plano a quienes aún no están en la calle (Guardia, sanitarios...).
static func warm_up() -> void:
	if not _pending.is_empty() or not _kept.is_empty():
		return
	for entry: Dictionary in GameData.character_models.get("models", []):
		for path: String in [str(entry.get("path", "")), AnimationBaker.baked_path(str(entry.get("id", "")))]:
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				_pending.append(path)


## Recoge lo ya cargado y lo retiene. Barato: se puede llamar varias veces por segundo.
static func collect_warm() -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var status := ResourceLoader.load_threaded_get_status(_pending[i])
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(_pending[i]))
			_pending.remove_at(i)
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending.remove_at(i)


static func warming() -> bool:
	return not _pending.is_empty()


static func forget_warm() -> void:
	_kept.clear()
