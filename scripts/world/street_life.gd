class_name StreetLife
extends Node
## Vida de la calle: forma corrillos que conversan y, de vez en cuando, alguien para un taxi.

var groups: Array[Dictionary] = []
var taxi: TaxiRide
var _chat_wait := 2.0
var _taxi_wait := 0.0
var _rest: Dictionary = {}
var _said: Dictionary = {}
var _now := 0.0
var _traffic_wait := 2.0
var _still: Dictionary = {}


func _ready() -> void:
	add_to_group("street_life")
	_taxi_wait = TaxiRide.rule("first_seconds")


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_now += delta
	for i in range(groups.size() - 1, -1, -1):
		if not _converse(groups[i], delta):
			_break_up(groups[i])
			groups.remove_at(i)
	_chat_wait -= delta
	if _chat_wait <= 0.0:
		_chat_wait = rule("every_seconds")
		if groups.size() < int(rule("max_groups")):
			_gather()
	_traffic_wait -= delta
	if _traffic_wait <= 0.0:
		_traffic_wait = 2.0
		_free_jams(2.0)
	if is_instance_valid(taxi):
		return
	_taxi_wait -= delta
	if _taxi_wait <= 0.0:
		_taxi_wait = _span("taxi.every_seconds") if call_taxi() else 3.0


static func rule(key: String) -> float:
	return float(GameData.dig(GameData.street_life, "chat." + key))


static func _span(path: String) -> float:
	var limits: Array = GameData.dig(GameData.street_life, path)
	return randf_range(float(limits[0]), float(limits[1]))


# --- Conversaciones ----------------------------------------------------------

## De qué se habla ahora: lo que pasa en la calle manda sobre la hora.
static func topic(hour: float, wanted: int, animal_near: bool) -> String:
	if wanted >= int(rule("wanted_level")):
		return "alerta"
	if animal_near:
		return "animales"
	return "noche" if hour >= rule("night_from") or hour < rule("night_to") else "dia"


func _gather() -> void:
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	var free: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("npc"):
		if node.has_method("is_free") and node.call("is_free") and (town == null or town.idle(node)) and _now >= float(_rest.get(node.get_instance_id(), 0.0)):
			free.append(node as Node3D)
	free.shuffle()
	for i in free.size():
		for j in range(i + 1, free.size()):
			if free[i].global_position.distance_to(free[j].global_position) <= rule("radius"):
				if town != null and town.of(free[i]) != null and town.of(free[j]) != null:
					town.chat(town.of(free[i]), town.of(free[j]))
				else:
					introduce(free[i], free[j])
				return


## subject elige el tema; vacío, lo decide la calle. extra rellena los huecos de las frases.
func introduce(a: Node3D, b: Node3D, subject: String = "", extra: Dictionary = {}) -> void:
	var axis := b.global_position - a.global_position
	axis.y = 0.0
	axis = axis.normalized() if axis.length() > 0.1 else Vector3.RIGHT
	var middle := (a.global_position + b.global_position) * 0.5
	var walk := 0.0
	# Si se encuentran cruzando, se apartan a la acera: parados en la calzada cortaban el tráfico.
	if CityLayout.on_carriageway(GameData.city, middle):
		var kerb := CityLayout.beside_road(GameData.city, middle, 1.6)
		walk = middle.distance_to(kerb.at) / 1.2
		middle = kerb.at
		axis = kerb.along
	var left := middle - axis * rule("gap") * 0.5
	var right := middle + axis * rule("gap") * 0.5
	a.call("engage", "chat", left, right)
	b.call("engage", "chat", right, left)
	groups.append({"people": [a, b], "lines": _pick_talk(middle, subject, extra), "subject": subject, "turn": -1, "left": rule("gather_seconds") + walk, "bubble": null})


## Alguien dice algo al aire.
func shout(speaker: Node3D, words: String, seconds: float) -> void:
	var label := _bubble(speaker, words)
	get_tree().create_timer(seconds, false).timeout.connect(func() -> void:
		if is_instance_valid(label):
			label.queue_free())


func _pick_talk(at: Vector3, wanted: String = "", extra: Dictionary = {}) -> Array:
	if wanted != "":
		var own: Array = (GameData.neighbors.talks[wanted] as Array).pick_random()
		return own.map(func(line: String) -> String: return line.format(extra))
	var animal_near := false
	for node in get_tree().get_nodes_in_group("animal"):
		var animal := node as Animal
		if not (Animal.data_for(animal.species).get("pet", {}) as Dictionary).is_empty() and animal.global_position.distance_to(at) < 12.0:
			animal_near = true
	var subject := topic(GameClock.hour, Wanted.level, animal_near)
	var pool: Array = GameData.dig(GameData.street_life, "talks." + subject)
	# No se repite una conversación hasta agotar las demás del mismo tema.
	var heard: Array = _said.get_or_add(subject, [])
	if heard.size() >= pool.size():
		heard.clear()
	var fresh := range(pool.size()).filter(func(i: int) -> bool: return not heard.has(i))
	var pick: int = fresh.pick_random()
	heard.append(pick)
	return pool[pick]


## Falso cuando la conversación ha terminado o alguien se ha ido.
func _converse(group: Dictionary, delta: float) -> bool:
	for person: Variant in group.people:
		if not is_instance_valid(person) or str(person.get("errand")) != "chat":
			return false
	group.left -= delta
	if int(group.turn) < 0:
		if group.people.all(func(person: Node3D) -> bool: return bool(person.call("at_spot"))):
			_speak(group)
			return true
		return float(group.left) > 0.0
	var speaker := group.people[int(group.turn) % 2].call("rig") as NpcRealistic
	if speaker != null and speaker.lod == 0:
		speaker.set_expression("scream", 0.22 * absf(sin(_now * 9.0)) * absf(sin(_now * 3.7)))
	if float(group.left) > 0.0:
		return true
	return _speak(group)


func _speak(group: Dictionary) -> bool:
	_hush(group)
	group.turn += 1
	if int(group.turn) >= (group.lines as Array).size():
		return false
	group.left = rule("line_seconds")
	var speaker: Node3D = group.people[int(group.turn) % 2]
	var listener: Node3D = group.people[(int(group.turn) + 1) % 2]
	if speaker.call("rig") != null:
		(speaker.call("rig") as NpcRealistic).enter("Talk")
	if listener.call("rig") != null:
		(listener.call("rig") as NpcRealistic).attention.notice("talk", speaker.global_position + Vector3.UP * 1.6, 2.0, INF)
	group.bubble = _bubble(speaker, str(group.lines[group.turn]))
	return true


func _bubble(speaker: Node3D, words: String) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 12
	label.pixel_size = 0.0058
	label.width = 560.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.modulate = Color(1.0, 0.97, 0.9)
	label.outline_modulate = Color(0.08, 0.06, 0.05, 0.92)
	label.position = Vector3.UP * rule("bubble_height")
	label.visibility_range_end = rule("bubble_distance")
	label.offset.y = 60.0
	speaker.add_child(label)
	return label


func _hush(group: Dictionary) -> void:
	if is_instance_valid(group.bubble):
		(group.bubble as Node).queue_free()
	group.bubble = null
	for person: Variant in group.people:
		if not is_instance_valid(person):
			continue
		var body := person.call("rig") as NpcRealistic
		if body == null:
			continue
		body.attention.stimuli.erase("talk")
		body.set_expression("scream", 0.0)
		if body.state == "Talk":
			body.release()


func _break_up(group: Dictionary) -> void:
	_hush(group)
	if group.people.all(func(person: Variant) -> bool: return is_instance_valid(person)):
		get_tree().call_group("neighbors", "chat_done", group.people[0], group.people[1], str(group.get("subject", "")), int(group.turn) >= (group.lines as Array).size())
	for person: Variant in group.people:
		if not is_instance_valid(person):
			continue
		_rest[person.get_instance_id()] = _now + _span("chat.rest_seconds")
		if str(person.get("errand")) == "chat":
			person.call("disengage")


# --- Taxi --------------------------------------------------------------------

## Lo para alguien de una acera cercana al jugador, para que se pueda ver.
func call_taxi() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var people: Array = get_tree().get_nodes_in_group("npc").filter(func(node: Node) -> bool: return node.has_method("is_free") and bool(node.call("is_free")))
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	if town != null:
		people = people.filter(func(node: Node) -> bool: return town.idle(node))
	people.shuffle()
	for person: Node3D in people:
		if player != null and player.global_position.distance_to(person.global_position) > TaxiRide.rule("near_player"):
			continue
		var trip := TaxiRide.plan(person.global_position, GameData.city, _span("taxi.ride"))
		if trip.is_empty():
			continue
		taxi = TaxiRide.new()
		get_parent().add_child(taxi)
		if taxi.start(person, trip):
			return true
		taxi.free()
	return false


# --- Tráfico -----------------------------------------------------------------

## Un coche atascado mucho rato vuelve a su recorrido, siempre donde el jugador no lo ve.
func _free_jams(delta: float) -> void:
	var rules: Dictionary = GameData.street_life.traffic
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for node in get_tree().get_nodes_in_group("vehicle"):
		var car := node as SoleraCar
		if car == null or car.role != "traffic" or not car.ai_active or car.pilot == null:
			continue
		var id := car.get_instance_id()
		var note: Dictionary = _still.get(id, {"at": Vector3.INF, "time": 0.0})
		if note.at == Vector3.INF or car.global_position.distance_to(note.at) > 3.0:
			_still[id] = {"at": car.global_position, "time": 0.0}
			continue
		note.time += delta
		if float(note.time) < float(rules.stuck_seconds):
			continue
		var place := CityLayout.along_loop(car.pilot.points, randf())
		var unseen := float(rules.stuck_unseen)
		if player != null and (player.global_position.distance_to(place.at) < unseen or player.global_position.distance_to(car.global_position) < unseen):
			continue
		if get_tree().get_nodes_in_group("vehicle").any(func(other: Node) -> bool: return (other as Node3D).global_position.distance_to(place.at) < 9.0):
			continue
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-place.heading.x, -place.heading.z)), place.at + Vector3.UP * 0.4)
		car.pilot.index = int(place.next)
		_still.erase(id)
