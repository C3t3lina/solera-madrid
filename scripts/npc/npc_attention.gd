class_name NpcAttention
extends RefCounted
## Decide a qué mira una persona. Gana lo más urgente y, a igualdad, lo más cercano.

var stimuli: Dictionary = {}


## kind identifica la fuente: un coche nuevo sustituye al anterior, no se acumula.
func notice(kind: String, point: Vector3, priority: float, until: float) -> void:
	stimuli[kind] = {"point": point, "priority": priority, "until": until}


func forget() -> void:
	stimuli.clear()


## Punto elegido o Vector3.INF si nada llama la atención.
func pick(now: float, from: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_score := -INF
	for kind: String in stimuli.keys():
		var item: Dictionary = stimuli[kind]
		if now > float(item.until):
			stimuli.erase(kind)
			continue
		var score := float(item.priority) - from.distance_to(item.point) * 0.01
		if score > best_score:
			best_score = score
			best = item.point
	return best
