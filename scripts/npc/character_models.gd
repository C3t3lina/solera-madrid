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
