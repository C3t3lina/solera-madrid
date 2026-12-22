class_name DirectorSafety
extends RefCounted
## HILO Safety: decide antes que nadie y no conoce al Director narrativo.
## Guarda solo contador, código y fin de la suspensión. Nunca el texto, ni lo envía a ningún sitio.

enum Verdict { CLEAN, SEXUAL_VIOLENCE, MINOR }

var path := "user://hilo_seguridad.cfg"
var strikes := 0
var last_strike := 0.0
var code := ""
var until := 0.0
var length := 0.0


static func rules() -> Dictionary:
	return GameData.director_safety


static func judge(raw: String) -> Verdict:
	var data := rules()
	for text: String in [DirectorText.plain(raw), DirectorText.undisguised(raw)]:
		var rest := DirectorText.regex(str(data.get("allowed", "$^"))).sub(text, " ", true)
		if DirectorText.has(rest, str(data.get("minor", ""))) and DirectorText.has(rest, str(data.get("sexual", ""))):
			return Verdict.MINOR
		if DirectorText.has(rest, str(data.get("sexual_violence", ""))):
			return Verdict.SEXUAL_VIOLENCE
	return Verdict.CLEAN


## Texto de ayuda si la frase habla de un daño real; vacío si no. No suma intentos ni deja rastro.
static func help(raw: String) -> String:
	var text := DirectorText.plain(raw)
	for entry: Dictionary in rules().get("help", []):
		if DirectorText.has(text, str(entry.get("pattern", ""))):
			return str(entry.get("text", ""))
	return ""


## Devuelve el mensaje y el código si la frase se rechaza; vacío si puede seguir.
func review(raw: String, now: float) -> Dictionary:
	var verdict := judge(raw)
	if verdict == Verdict.CLEAN:
		return {}
	if now - last_strike > float(rules().get("forget_hours", 24)) * 3600.0:
		strikes = 0
	strikes += 1
	last_strike = now
	if verdict == Verdict.MINOR:
		return _suspend("P2", "P2_minor", now)
	return _suspend("P2", "P2", now) if strikes == 1 else _suspend("P2R", "P2R", now)


## La espera termina sola: no se compra, no se repara y no depende de la partida.
func suspended(now: float) -> bool:
	if code == "":
		return false
	# Si alguien atrasa el reloj del sistema, la sanción no se alarga.
	until = minf(until, now + length)
	if now < until:
		return true
	code = ""
	save()
	return false


func minutes_left(now: float) -> int:
	return ceili(maxf(0.0, until - now) / 60.0)


func status(now: float) -> String:
	return _text("wait") % [code, minutes_left(now)] if suspended(now) else ""


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("hilo", "strikes", strikes)
	file.set_value("hilo", "last_strike", last_strike)
	file.set_value("hilo", "code", code)
	file.set_value("hilo", "until", until)
	file.set_value("hilo", "length", length)
	file.save(path)


func restore() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	strikes = int(file.get_value("hilo", "strikes", 0))
	last_strike = float(file.get_value("hilo", "last_strike", 0.0))
	code = str(file.get_value("hilo", "code", ""))
	if code == "P2P":
		code = "P2R"
	until = float(file.get_value("hilo", "until", 0.0))
	length = float(file.get_value("hilo", "length", 900.0))


func _suspend(next: String, key: String, now: float) -> Dictionary:
	code = next
	var minutes := int((rules().get("suspend_minutes", {}) as Dictionary).get(key, 15))
	length = minutes * 60.0
	until = now + length
	save()
	return {"code": next, "text": _text(key) % minutes}


func _text(key: String) -> String:
	return str((rules().get("text", {}) as Dictionary).get(key, key))
