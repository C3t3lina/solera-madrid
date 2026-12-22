class_name DirectorText
extends RefCounted
## Normaliza lo que escribe el jugador y busca patrones. Sin estado y sin guardar nada.

const ACCENTS := {"á": "a", "à": "a", "ä": "a", "é": "e", "è": "e", "ë": "e", "í": "i", "ï": "i", "ó": "o", "ò": "o", "ö": "o", "ú": "u", "ü": "u", "ñ": "n"}
const DIGITS := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s"}

static var _cache: Dictionary = {}


static func plain(raw: String) -> String:
	var text := raw.to_lower()
	for key: String in ACCENTS:
		text = text.replace(key, ACCENTS[key])
	return regex("[^a-z0-9@$]+").sub(text, " ", true).strip_edges()


## Para la seguridad: deshace los trucos típicos (v10lar, v i o l a r, violaaar).
static func undisguised(raw: String) -> String:
	var text := plain(raw)
	# Solo se traduce la cifra pegada a letras: "17 años" debe seguir siendo un número.
	var words := PackedStringArray()
	for word in text.split(" ", false):
		if regex("[a-z]").search(word) != null:
			for key: String in DIGITS:
				word = word.replace(key, DIGITS[key])
		words.append(word)
	text = " ".join(words)
	text = regex("([a-z])\\1{2,}").sub(text, "$1", true)
	return regex("(?<=\\b[a-z]) (?=[a-z]\\b)").sub(text, "", true)


static func has(text: String, pattern: String) -> bool:
	return pattern != "" and regex(pattern).search(text) != null


static func find(text: String, pattern: String) -> RegExMatch:
	return regex(pattern).search(text) if pattern != "" else null


static func regex(pattern: String) -> RegEx:
	if not _cache.has(pattern):
		_cache[pattern] = RegEx.create_from_string(pattern)
	return _cache[pattern]
