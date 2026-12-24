class_name Story
extends Node
## La vida del protagonista: de dónde viene, qué hace hoy, a quién conoce y cómo se siente.
## Los textos están en story.json. Los sistemas avisan con note() y nada más.

signal changed

var active := false
var origin := ""
## Días vividos y capítulo por el que va la historia. Se separan si una noche quedan cosas por hacer.
var day := 1
var chapter := 0
var steps: Array = []
var done: Array[bool] = []
var talked: Dictionary = {}
var talk_day: Dictionary = {}
var flags: Dictionary = {}
var diary: Array = []
var today: Array = []
var feeling := ""
var last_company := 1
var _feeling_left := 0.0
var _cool := 0.0
var _heard: Array = []


func _process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	if active and not GameClock.frozen:
		_feeling_left = maxf(0.0, _feeling_left - delta * GameClock.minutes_per_real_second)


static func text() -> Dictionary:
	return GameData.story


## {camarera_bar} pasa a ser su nombre de pila: los nombres propios solo viven en characters.json.
static func say(line: String) -> String:
	for id: String in text().get("people", {}):
		if line.contains("{"):
			line = line.replace("{%s}" % id, str(GameData.character(id).get("display_name", "")).get_slice(" ", 0))
	return line


func reset() -> void:
	active = false
	origin = ""
	day = 1
	chapter = 0
	steps = []
	done = []
	talked = {}
	talk_day = {}
	flags = {}
	diary = []
	today = []
	feeling = ""
	last_company = 1
	_feeling_left = 0.0


## Partida nueva: amanece en el piso.
func begin() -> void:
	reset()
	Economy.reset()
	Needs.reset()
	Needs.hygiene = 48.0
	Needs.hunger = 62.0
	Bonds.reset()
	MissionManager.reset()
	Wanted.reset()
	GameFlow.career.reset()
	active = true
	_new_day()
	GameClock.set_hour(float(text().wake_hour))
	_wake_up()


## Sin historia: empieza ya en la vida libre.
func begin_free() -> void:
	begin()
	chapter = (text().days as Array).size()
	_new_day()
	changed.emit()


## Para que otros sistemas apunten algo que merece recordarse esta noche.
func remember(line: String) -> void:
	if active:
		_write(line)


func choose_origin(index: int) -> void:
	var pick: Dictionary = text().origins[index]
	origin = str(pick.id)
	if int(pick.money) >= 0:
		Economy.credit(int(pick.money), "ahorros")
	else:
		Economy.debit(-int(pick.money), "viaje")
	Needs.mood = clampf(Needs.mood + float(pick.mood), 0.0, 100.0)
	feel(str(pick.feel))
	_write(str(pick.diario))
	changed.emit()


# --- Día ---------------------------------------------------------------------

func scripted() -> bool:
	return chapter < (text().days as Array).size()


func title() -> String:
	return str(text().days[chapter].title) if scripted() else str(text().free_title).replace("{n}", str(day))


func _new_day() -> void:
	today = []
	if scripted():
		steps = (text().days[chapter].steps as Array).duplicate(true)
	else:
		# Vida libre: nadie te dice qué hacer. El barrio se mueve solo y tú decides si te metes.
		steps = [{"event": "dormir", "objective": "", "marker": ""}]
	done = []
	for _step in steps:
		done.append(false)


func current() -> int:
	return done.find(false) if active else -1


func objective() -> String:
	var i := current()
	return "" if i < 0 else say(str(steps[i].objective))


## Adónde ir, o INF si el objetivo no está en un sitio fijo.
func marker_point() -> Vector3:
	var i := current()
	if i < 0 or str(steps[i].get("marker", "")) == "":
		return Vector3.INF
	var id := str(steps[i].marker)
	if id != "animal":
		var at := CityLayout.marker_position(GameData.city, id)
		return at if at != Vector3.ZERO else Vector3.INF
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var best := Vector3.INF
	for node in get_tree().get_nodes_in_group("animal"):
		var animal := node as Animal
		if player != null and animal.can_pet() and (best == Vector3.INF or animal.global_position.distance_to(player.global_position) < best.distance_to(player.global_position)):
			best = animal.global_position
	return best


## Algo ha pasado. Si estaba en los planes de hoy, queda hecho aunque no tocara todavía.
func note(event: String) -> void:
	if not active:
		return
	for i in steps.size():
		var step: Dictionary = steps[i]
		if done[i] or str(step.event) != event or (bool(step.get("strict", false)) and i != current()):
			continue
		done[i] = true
		if str(step.get("feel", "")) != "":
			feel(str(step.feel))
		if step.has("skip_to"):
			_pass_time(float(step.skip_to), str(step.skip_text))
		elif str(step.get("after", "")) != "":
			EventBus.toast_requested.emit(say(str(step.after)))
		changed.emit()
		return


func _pass_time(hour: float, line: String) -> void:
	var box := _box()
	if box == null:
		GameClock.set_hour(maxf(hour, GameClock.hour))
		return
	box.narrate([line], func() -> void: GameClock.set_hour(maxf(hour, GameClock.hour)))


## Acostarse. Falso si aún es pronto y queda día: entonces es solo una siesta.
func go_to_bed() -> bool:
	if not active:
		return false
	var late := GameClock.hour >= float(text().night_hour) or GameClock.hour < 6.0
	var left := done.count(false)
	var sleeping := current() >= 0 and str(steps[current()].event) == "dormir"
	if not late and not (sleeping and left == 1 and scripted()):
		return false
	var lines: Array = [title()]
	lines.append_array(today.slice(maxi(0, today.size() - 3)))
	if sleeping:
		var nights: Array = text().free_nights
		lines.append(say(str(text().days[chapter].night)) if scripted() else str(nights[day % nights.size()]))
		if scripted() and text().days[chapter].has("ending"):
			lines.append_array(text().days[chapter].ending)
	else:
		lines.append("No te ha dado tiempo a todo. Mañana sigues.")
	var box := _box()
	if box == null:
		_morning(sleeping)
	else:
		box.narrate(lines, _morning.bind(sleeping))
	return true


func _morning(finished: bool) -> void:
	day += 1
	if finished:
		chapter += 1
		_new_day()
	else:
		today = []
	GameClock.set_hour(float(text().wake_hour))
	_wake_up()
	SaveGame.save_to(SaveGame.auto_path)
	EventBus.toast_requested.emit(title())
	changed.emit()


func _wake_up() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	player.global_position = CityLayout.marker_position(GameData.city, "piso") + Vector3(0.5, 0.15, 0.0)
	player.set("yaw", -PI * 0.5)


# --- Sentimientos ------------------------------------------------------------

func feel(id: String) -> void:
	if (text().feelings as Dictionary).has(id):
		feeling = id
		_feeling_left = float(text().feeling_minutes)


## Lo que se siente ahora. El cuerpo manda; después, lo último que ha pasado; al final, la falta de compañía.
func mood_line() -> String:
	return str(text().feelings[mood_id()]) if active else ""


func mood_id() -> String:
	if Needs.energy < 28.0:
		return "cansancio"
	if Needs.hunger < 28.0:
		return "hambre"
	if feeling != "" and _feeling_left > 0.0:
		return feeling
	if day - last_company > int(text().lonely_days):
		return "soledad"
	return "bajon" if Needs.mood < 35.0 else "normal"


func _write(line: String) -> void:
	if line == "":
		return
	today.append(say(line))
	diary.append({"day": day, "text": say(line)})
	if diary.size() > 200:
		diary.pop_front()


# --- Conversaciones ----------------------------------------------------------

## Conversación pendiente con esa persona. Una por día, y en los días escritos solo cuando toca.
func pending_talk(id: String) -> Array:
	if not active or not (text().people as Dictionary).has(id) or int(talk_day.get(id, 0)) == day:
		return []
	var talks: Array = text().people[id].talks
	var index := int(talked.get(id, 0))
	if index >= talks.size():
		return []
	if scripted():
		var i := steps.find_custom(func(step: Dictionary) -> bool: return str(step.event) == "hablar:" + id)
		if i < 0 or done[i] or (bool(steps[i].get("strict", false)) and i != current()):
			return []
	return talks[index]


## Verdadero si la historia se hace cargo de este encuentro.
func talk_to(id: String, body: Node3D) -> bool:
	if not active or not (text().people as Dictionary).has(id):
		return false
	var box := _box()
	var beats := pending_talk(id)
	var who := str(GameData.character(id).get("display_name", ""))
	if beats.is_empty() or box == null:
		var later := str(text().people[id].get("later", ""))
		if later == "":
			return false
		EventBus.toast_requested.emit("%s: %s" % [who.get_slice(" ", 0), later])
		return true
	talked[id] = int(talked.get(id, 0)) + 1
	talk_day[id] = day
	last_company = day
	Bonds.focus_id = id
	box.converse(who, beats, body, func(option: Dictionary) -> void: _answered(option, id), func() -> void: note("hablar:" + id))
	return true


## Alguien cualquiera de la calle.
func talk_to_stranger(person: Node3D) -> bool:
	var box := _box()
	if box == null:
		return false
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	var one := town.of(person) if town != null else null
	last_company = day
	if one != null:
		var player_at := (get_tree().get_first_node_in_group("player") as Node3D).global_position
		var beats := town.beats_for(one)
		person.call("engage", "chat", person.global_position, player_at)
		box.converse(one.name, beats, person, func(option: Dictionary) -> void:
			_answered(option, "")
			town.answered(one, option), func() -> void:
			if is_instance_valid(person) and str(person.get("errand")) == "chat":
				person.call("disengage")
			town.talk_over(one)
			note("charla"))
		return true
	var pool: Array = text().strangers
	if _heard.size() >= pool.size():
		_heard.clear()
	var fresh: Array = range(pool.size()).filter(func(i: int) -> bool: return not _heard.has(i))
	var pick: int = fresh.pick_random()
	_heard.append(pick)
	last_company = day
	var player := get_tree().get_first_node_in_group("player") as Node3D
	person.call("engage", "chat", person.global_position, player.global_position)
	box.converse("Alguien que pasa", pool[pick], person, func(option: Dictionary) -> void: _answered(option, ""), func() -> void:
		if is_instance_valid(person) and str(person.get("errand")) == "chat":
			person.call("disengage")
		note("charla"))
	return true


func _answered(option: Dictionary, id: String) -> void:
	Needs.mood = clampf(Needs.mood + float(option.get("mood", 0)), 0.0, 100.0)
	if id != "":
		Bonds.add(id, int(option.get("trust", 0)))
	if active:
		feel(str(option.get("feel", "")))
		_write(str(option.get("diario", "")))
	if str(option.get("flag", "")) != "":
		flags[str(option.flag)] = true


# --- Pantalla ----------------------------------------------------------------

func _box() -> DialogBox:
	return get_tree().get_first_node_in_group("dialog_box") as DialogBox if is_inside_tree() else null


## Mientras alguien habla, el protagonista no anda. Un respiro al cerrar evita que la misma tecla abra otra cosa.
func busy() -> bool:
	var box := _box()
	if box != null and box.is_open():
		_cool = 0.25
	return _cool > 0.0


func export_state() -> Dictionary:
	return {
		"active": active, "origin": origin, "day": day, "chapter": chapter, "steps": steps.duplicate(true), "done": done.duplicate(),
		"talked": talked.duplicate(), "talk_day": talk_day.duplicate(), "flags": flags.duplicate(), "diary": diary.duplicate(true),
		"today": today.duplicate(), "feeling": feeling, "feeling_left": _feeling_left, "last_company": last_company,
	}


## Las partidas de antes de la historia entran directamente en la vida libre.
func import_state(state: Dictionary) -> void:
	reset()
	if state.is_empty():
		active = true
		chapter = (text().days as Array).size()
		_new_day()
		return
	active = bool(state.get("active", false))
	origin = str(state.get("origin", ""))
	day = maxi(1, int(state.get("day", 1)))
	chapter = maxi(0, int(state.get("chapter", 0)))
	steps = (state.get("steps", []) as Array).duplicate(true)
	for value: Variant in state.get("done", []):
		done.append(bool(value))
	if active and (steps.is_empty() or steps.size() != done.size()):
		_new_day()
	for id: String in state.get("talked", {}):
		talked[id] = int(state.talked[id])
	for id: String in state.get("talk_day", {}):
		talk_day[id] = int(state.talk_day[id])
	flags = (state.get("flags", {}) as Dictionary).duplicate()
	diary = (state.get("diary", []) as Array).duplicate(true)
	today = (state.get("today", []) as Array).duplicate()
	feeling = str(state.get("feeling", ""))
	_feeling_left = float(state.get("feeling_left", 0.0))
	last_company = int(state.get("last_company", day))
