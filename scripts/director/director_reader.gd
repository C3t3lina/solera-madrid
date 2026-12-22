class_name DirectorReader
extends RefCounted
## HILO Director: convierte una frase en una propuesta. No ejecuta nada.
## Una IA local podrá devolver este mismo diccionario: pasará por el mismo validador.


static func read(raw: String) -> Dictionary:
	var data := GameData.director
	var text := DirectorText.plain(raw)
	var care: Dictionary = data.get("care", {})
	if DirectorText.has(text, str(care.get("pattern", ""))):
		return {"kind": "care", "text": str(care.get("text", ""))}
	var danger: Dictionary = data.get("dangerous", {})
	var calm := DirectorText.regex(str(danger.get("exceptions", "$^"))).sub(text, " ", true)
	if _wanted(calm, str(danger.get("pattern", ""))):
		return {"kind": "dangerous", "id": str(danger.get("id", ""))}
	# Las menciones de menores se cortan antes de que otra palabra lance una acción.
	for limit: Dictionary in data.get("limits", []):
		if DirectorText.has(text, str(limit.get("pattern", ""))):
			return {"kind": "limit", "text": str(limit.get("text", ""))}
	for entry: Dictionary in data.get("impossible", []):
		if _wanted(text, str(entry.get("pattern", ""))):
			return {"kind": "impossible", "id": str(entry.get("id", ""))}
	for entry: Dictionary in data.get("actions", []):
		if _wanted(text, str(entry.get("pattern", ""))):
			return {"kind": "action", "id": str(entry.id), "param": _param(entry, text), "negative": DirectorText.has(text, str(entry.get("negative", "")))}
	return {"kind": "unknown"}


## Cierto si aparece el patrón y no va negado ("que no llueva").
static func _wanted(text: String, pattern: String) -> bool:
	var hit := DirectorText.find(text, pattern)
	return hit != null and not DirectorText.has(text.substr(0, hit.get_start()), str(GameData.director.get("negation", "")))


static func _param(entry: Dictionary, text: String) -> String:
	var options: Dictionary = entry.get("options", {})
	for key: String in options:
		if DirectorText.has(text, str(options[key])):
			return key
	return str(entry.get("default", ""))
