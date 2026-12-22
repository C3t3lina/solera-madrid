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
	var limit := int(rules().get("strikes", 3))
	if verdict == Verdict.MINOR:
		return _suspend("P2", "P2_minor", now)
	if strikes >= limit:
		return _suspend("P2R", "P2R", now)
	save()
	return {"code": "P2", "text": _text("P2_last" if strikes == limit - 1 else "P2")}


func suspended() -> bool:
	return code != ""


func minutes_left(now: float) -> int:
	# Si alguien atrasa el reloj del sistema, la espera nunca pasa de la sanción original.
	var most := _minutes(code) * 60.0
	return int(ceilf(clampf(until - now, 0.0, most) / 60.0))


func status(now: float) -> String:
	if not suspended():
		return ""
	var left := minutes_left(now)
	return _text("wait") % [code, left] if left > 0 else _text("shop") % code


## Reactivación en la tienda del juego. Nunca deja atrapado a quien no tiene dinero.
func repair(now: float) -> String:
	if not suspended():
		return ""
	var left := minutes_left(now)
	if left > 0:
		return _text("shop_wait") % left
	var paid := Economy.debit(int(rules().get("repair_cost", 0)), "reactivar_hilo")
	code = ""
	until = 0.0
	strikes = 0
	save()
	return _text("repaired") % Economy.format_money(paid)


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("hilo", "strikes", strikes)
	file.set_value("hilo", "last_strike", last_strike)
	file.set_value("hilo", "code", code)
	file.set_value("hilo", "until", until)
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


func _suspend(next: String, key: String, now: float) -> Dictionary:
	code = next
	until = now + _minutes(next) * 60.0
	save()
	return {"code": next, "text": _text(key)}


func _minutes(id: String) -> float:
	return float((rules().get("suspend_minutes", {}) as Dictionary).get(id, 15))


func _text(key: String) -> String:
	return str((rules().get("text", {}) as Dictionary).get(key, key))
