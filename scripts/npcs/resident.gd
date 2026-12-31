class_name Resident
extends RefCounted
## Una vecina o un vecino: quién es, qué necesita, a quién quiere y qué recuerda de ti.

## Hasta cuándo sigue viniendo porque lo has llamado tú.
var called_until := 0.0
var id := ""
var name := ""
var woman := false
var body: Node3D
var home := Vector3.ZERO
var job := Vector3.ZERO
var shift: Array = [0, 0]
## Carácter, de 0 a 1. Cambia lo que elige, no lo que puede hacer.
var traits := {"sociable": 0.5, "curioso": 0.5, "generoso": 0.5, "valiente": 0.5, "nocturno": 0.0}
var needs := {"hambre": 30.0, "sueno": 20.0, "compania": 30.0}
var mood := 60.0
var opinion := 50.0
## Cuánto aprecia a los demás, por id. Por debajo de 25, están enfadados.
var bonds: Dictionary = {}
## Lo que sabe de ti: {hecho, propio}. El último pesa más.
var knows: Array = []
var plan: Dictionary = {}
var waits: Dictionary = {}
var indoors := false
## Fuera del barrio: su cuerpo lo lleva otro sistema.
var away := false
## Lo que parece que hace mientras tanto.
var cover := ""
var gift_day := 0
## A qué se dedica y qué cuenta de sí. Vacío en quien no tiene historia propia.
var trade := ""
var about := ""
var hello := ""


func bond(other: String) -> float:
	return float(bonds.get(other, 45.0))


func adjust(other: String, amount: float) -> void:
	bonds[other] = clampf(bond(other) + amount, 0.0, 100.0)


func rival() -> String:
	var worst := ""
	for other: String in bonds:
		if float(bonds[other]) < 25.0 and (worst == "" or bond(other) < bond(worst)):
			worst = other
	return worst


func best_friend() -> String:
	var best := ""
	for other: String in bonds:
		if best == "" or bond(other) > bond(best):
			best = other
	return best


func learn(deed: String, first_hand: bool) -> void:
	for memory: Dictionary in knows:
		if memory.hecho == deed:
			memory.propio = memory.propio or first_hand
			return
	knows.append({"hecho": deed, "propio": first_hand})
	if knows.size() > 6:
		knows.pop_front()


## Estado de ánimo dominante, para saber qué contesta.
func state() -> String:
	if opinion < 35.0 and not knows.is_empty():
		return "recelo"
	if rival() != "":
		return "enfado"
	if needs.hambre > 72.0:
		return "hambre"
	if needs.sueno > 78.0:
		return "sueno"
	if needs.compania > 70.0:
		return "solo"
	return "alegre" if mood > 68.0 else "normal"


func export_state() -> Dictionary:
	return {"traits": traits.duplicate(), "needs": needs.duplicate(), "mood": mood, "opinion": opinion, "bonds": bonds.duplicate(), "knows": knows.duplicate(true), "gift_day": gift_day}


func import_state(state_in: Dictionary) -> void:
	for key: String in ["traits", "needs", "bonds"]:
		var saved: Dictionary = state_in.get(key, {})
		var mine: Dictionary = get(key)
		for entry: String in saved:
			mine[entry] = float(saved[entry])
	mood = float(state_in.get("mood", mood))
	opinion = float(state_in.get("opinion", opinion))
	knows = (state_in.get("knows", []) as Array).duplicate(true)
	gift_day = int(state_in.get("gift_day", 0))
