extends Node
## Trato con personajes inventados, por id. El nombre propio no vive aquí.

var scores: Dictionary = {}
var talk_ready: Dictionary = {}
var focus_id := ""
var now := 0.0
var floor_score := 20

func _ready() -> void:
	reset()


func _process(delta: float) -> void:
	now += delta


func reset() -> void:
	scores.clear()
	talk_ready.clear()
	focus_id = ""
	now = 0.0


func score_of(id: String) -> int:
	if id == "":
		return 0
	return int(scores.get(id, 36))


func add(id: String, delta: int) -> int:
	if id == "":
		return 0
	var next := clampi(score_of(id) + delta, 0, 100)
	scores[id] = next
	focus_id = id
	return next


func refuses(id: String) -> bool:
	return score_of(id) < floor_score


func react(id: String, wanted_level: int) -> String:
	focus_id = id
	if wanted_level >= 2:
		add(id, -12)
		if refuses(id):
			return "refuse"
		return "down"
	if refuses(id):
		if wanted_level > 0:
			return "refuse"
		add(id, 4)
		return "mend"
	if float(talk_ready.get(id, 0.0)) > now:
		return "wait"
	talk_ready[id] = now + 6.0
	add(id, 6)
	return "up"


func hud_line() -> String:
	if focus_id == "":
		return ""
	return "Trato %d" % score_of(focus_id)


func export_state() -> Dictionary:
	return {"scores": scores.duplicate(), "focus_id": focus_id}


func import_state(state: Dictionary) -> void:
	scores = state.get("scores", {}).duplicate()
	focus_id = str(state.get("focus_id", ""))
