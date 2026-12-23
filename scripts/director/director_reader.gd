class_name DirectorReader
extends RefCounted
## HILO Director: convierte una frase en una propuesta. No ejecuta nada.
## La IA local devuelve este mismo diccionario y pasa por el mismo validador.


static func read(raw: String) -> Dictionary:
	var data := GameData.director
	var text := DirectorText.plain(raw)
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
	var name := _named(text)
	if name != "":
		return {"kind": "action", "id": "vecino", "param": name, "negative": false}
	for entry: Dictionary in data.get("actions", []):
		if _wanted(text, str(entry.get("pattern", ""))):
			return {"kind": "action", "id": str(entry.id), "param": _param(entry, text), "negative": DirectorText.has(text, str(entry.get("negative", "")))}
	return {"kind": "unknown"}


## Una frase puede pedir varias cosas: "que llueva y vengan perros". Como mucho tres, y ninguna repetida.
static func read_all(raw: String) -> Array[Dictionary]:
	var whole := read(raw)
	var out: Array[Dictionary] = []
	if str(whole.kind) != "action":
		out.append(whole)
		return out
	var ids := {}
	for piece in raw.replace(" y ", ",").replace(" e ", ",").replace(";", ",").replace(".", ",").split(",", false):
		var part := read(piece)
		if str(part.kind) == "action" and not ids.has(part.id) and out.size() < 3:
			ids[part.id] = true
			out.append(part)
	if out.is_empty():
		out.append(whole)
	return out


## "Que venga Inés": el nombre de un vecino junto a un verbo de llamar o traer.
static func _named(text: String) -> String:
	if not DirectorText.has(text, "\\b(ven\\w*|veng\\w*|tra\\w*|llam\\w*|acerq\\w*|acerc\\w*|busc\\w*|busq\\w*|quiero (hablar|ver))\\b"):
		return ""
	for list: Array in GameData.residents.values():
		for name: String in list:
			if DirectorText.has(text, "\\b%s\\b" % DirectorText.plain(name)):
				return name
	return ""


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
