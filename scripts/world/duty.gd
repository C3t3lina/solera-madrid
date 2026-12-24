class_name Duty
extends Node
## El turno del guardia: avisos con reloj, a veces dos a la vez, y un compañero que recuerda cómo te portas.

## {kind, at, left, mark, who, other, shop, stage, goal}
var alerts: Array[Dictionary] = []
var mate: Combatant
var _wait := 0.0
var _beat := 0.0
var _mate_wait := 6.0


func _ready() -> void:
	add_to_group("duty")
	_wait = float(rules().first_seconds)
	GameFlow.career.decided.connect(_on_decision)


static func rules() -> Dictionary:
	return GameData.roles.duty


func _town() -> Neighbors:
	return get_tree().get_first_node_in_group("neighbors") as Neighbors


func _crimes() -> Crimes:
	return get_tree().get_first_node_in_group("crimes") as Crimes


func _threat() -> Threat:
	return get_tree().get_first_node_in_group("threat") as Threat


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _say(key: String, who: String = "", shop: String = "") -> String:
	return str(rules().text[key]).replace("{uno}", who).replace("{tienda}", shop).replace("{colega}", GameFlow.career.mate_name)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	var story := GameFlow.story
	if GameFlow.career.role != "guardia" or not story.active or story.scripted() or _town() == null or not _town().map.ready:
		if not alerts.is_empty():
			clear()
		mate = null
		return
	if GameClock.frozen:
		return
	_run_mate(delta)
	for i in range(alerts.size() - 1, -1, -1):
		if i < alerts.size():
			_run(alerts[i], delta)
	if not alerts.is_empty() or story.busy():
		return
	_wait -= delta
	if _wait > 0.0 or _threat() != null and not _threat().phase in ["espera", "resuelto"]:
		return
	_wait = randf_range(float(rules().every_seconds[0]), float(rules().every_seconds[1]))
	send(2 if randf() < float(rules().double_chance) else 1)


# --- Avisos ------------------------------------------------------------------

## Reparte uno o dos avisos distintos. Con dos a la vez, no se llega a ambos.
func send(amount: int, only: String = "") -> int:
	var kinds: Array = ["pelea", "perdido", "alarma"] if only == "" else [only]
	kinds.shuffle()
	var sent := 0
	for kind: String in kinds:
		if sent < amount and _raise(kind):
			sent += 1
	if sent == 0:
		_wait = 8.0
	elif sent == 2:
		EventBus.toast_requested.emit(_say("two"))
	return sent


func _raise(kind: String) -> bool:
	var town := _town()
	var here := _player().global_position
	var free := town.residents.filter(func(one: Resident) -> bool: return town._around(one) and str(one.body.get("errand")) in ["", "plan"] and not alerts.any(func(item: Dictionary) -> bool: return item.get("who") == one or item.get("other") == one))
	# El aviso cae cerca: si hace falta, la gente está ya allí cuando te llaman.
	var at := _spot(here)
	if at == Vector3.INF:
		return false
	var item := {"kind": kind, "left": float(rules().seconds[kind]), "at": at, "stage": "aviso"}
	match kind:
		"pelea":
			if free.size() < 2 or not town.brawl.is_empty():
				return false
			free.sort_custom(func(a: Resident, b: Resident) -> bool: return a.body.global_position.distance_squared_to(at) < b.body.global_position.distance_squared_to(at))
			item.who = free[0]
			item.other = free[1]
			if (free[0] as Resident).body.global_position.distance_to(at) > 30.0:
				free[0].body.global_position = at
			free[1].body.global_position = (free[0] as Resident).body.global_position + Vector3(1.4, 0, 0)
			item.at = (free[0] as Resident).body.global_position
			if not town.start_brawl(free[0], free[1]):
				return false
			town.brawl.left = float(item.left)
		"perdido":
			if free.is_empty():
				return false
			var who: Resident = free.pick_random()
			who.plan = {}
			who.body.global_position = at
			who.body.call("engage", "perdido", at, here)
			item.who = who
			item.goal = _home_near(at)
		"alarma":
			var crimes := _crimes()
			if crimes == null or not crimes.job.is_empty():
				return false
			crimes.ready_to_steal()
			var thieves := free.filter(func(one: Resident) -> bool: return crimes.thieves.has(one.id))
			if thieves.is_empty():
				return false
			var shops: Array = Heist.rules().shops.filter(func(one: Dictionary) -> bool: return not Heist.closed(str(one.id)) and Heist.door(str(one.id)).distance_to(here) > 22.0)
			if shops.is_empty():
				return false
			item.shop = shops.pick_random()
			item.at = Heist.door(str(item.shop.id))
			item.who = thieves[0]
	var mark := Marker3D.new()
	add_child(mark)
	mark.global_position = item.at
	item.mark = mark
	get_tree().call_group("world_events", "pin", mark, float(item.left))
	alerts.append(item)
	var line := _say(kind, _name(item, "who"), str(item.get("shop", {}).get("of", ""))).replace("{otro}", _name(item, "other"))
	EventBus.toast_requested.emit(line)
	town.news(line)
	return true


static func _name(item: Dictionary, key: String) -> String:
	return (item[key] as Resident).name if item.has(key) else ""


func _spot(here: Vector3) -> Vector3:
	var town := _town()
	for _i in 14:
		var turn := randf() * TAU
		var at := town.map.snap(here + Vector3(cos(turn), 0, sin(turn)) * randf_range(28.0, 62.0))
		if at != Vector3.INF and not CityLayout.on_carriageway(GameData.city, at) and not town.in_flat(at) and not town.map.path(here, at).is_empty():
			return at
	return Vector3.INF


func _home_near(at: Vector3) -> Vector3:
	var best := Vector3.INF
	for pair: Array in GameData.neighbors.places.casa:
		var door := _town().map.snap(Vector3(float(pair[0]), 0.1, float(pair[1])))
		var gap := door.distance_to(at) if door != Vector3.INF else 0.0
		if gap > 26.0 and (best == Vector3.INF or gap < best.distance_to(at)):
			best = door
	return best if best != Vector3.INF else at


func _run(item: Dictionary, delta: float) -> void:
	# Mientras alguien te habla, el reloj del aviso espera.
	if GameFlow.story.busy():
		delta = 0.0
	item.left -= delta
	var near := _player().global_position.distance_to(item.mark.global_position)
	var who: Resident = item.get("who")
	if who != null and not is_instance_valid(who.body):
		_close(item)
		return
	match str(item.kind):
		"pelea":
			item.mark.global_position = who.body.global_position
			if _town().brawl.is_empty():
				_finish(item, near < 6.0)
				return
		"perdido":
			_guide(item)
			if not alerts.has(item):
				return
		"alarma":
			if near < 15.0:
				_burst_in(item)
				return
	if float(item.left) <= 0.0:
		_finish(item, false)


## Te sigue hasta su puerta.
func _guide(item: Dictionary) -> void:
	var who: Resident = item.who
	if str(who.body.get("errand")) != "perdido":
		# Un susto le ha hecho salir corriendo: vuelve a pedir ayuda donde esté.
		if bool(who.body.call("is_free")):
			who.body.call("engage", "perdido", who.body.global_position, _player().global_position)
		return
	if str(item.stage) == "aviso":
		item.mark.global_position = who.body.global_position
		return
	item.mark.global_position = item.goal
	var gap := who.body.global_position.distance_to(_player().global_position)
	if _beat <= 0.0 and gap > 2.6:
		_beat = 0.5
		who.body.call("engage", "perdido", _player().global_position.move_toward(who.body.global_position, 1.8), _player().global_position)
		# Si te adelantas, aprieta el paso.
		who.body.set("_pace", 3.4 if gap > 4.0 else 2.4)
	if who.body.global_position.distance_to(item.goal) < 9.0:
		_finish(item, true)


func _burst_in(item: Dictionary) -> void:
	var crimes := _crimes()
	var who: Resident = item.who
	if crimes.job.is_empty() and crimes._free_to_act(who):
		who.body.global_position = _town().map.snap(item.at)
		crimes._begin("robo", who, _player())
		crimes.job.mine = false
		crimes.job.name = str(item.shop.name)
		crimes._record(who.id, "robo")
		crimes.known[who.id] = true
		crimes._run_away(crimes.job.body)
	EventBus.toast_requested.emit(_say("caught_in", who.name))
	_finish(item, true, false)


func can_help(player: Node3D) -> Dictionary:
	for item in alerts:
		if str(item.kind) == "perdido" and str(item.stage) == "aviso" and (item.who as Resident).body.global_position.distance_to(player.global_position) < 3.4:
			return item
	return {}


func help(item: Dictionary) -> void:
	item.stage = "guia"
	item.left = maxf(float(item.left), float(rules().guide_seconds))
	item.mark.global_position = item.goal
	get_tree().call_group("world_events", "pin", item.mark, float(item.left))
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life != null:
		life.shout((item.who as Resident).body, _say("thanks_guide"), 4.0)
	EventBus.toast_requested.emit(_say("guide", (item.who as Resident).name))


func _finish(item: Dictionary, good: bool, talk: bool = true) -> void:
	var career := GameFlow.career
	var who: Resident = item.get("who")
	var shop: Dictionary = item.get("shop", {})
	var line := _say(str(item.kind) + ("_ok" if good else "_no"), _name(item, "who"), str(shop.get("name", "")))
	career.apply({"fame": rules().fame_ok if good else rules().fame_no, "merit": 1 if good and talk else 0}, null)
	if who != null and str(item.kind) != "alarma":
		who.opinion = clampf(who.opinion + (18.0 if good else -14.0), 0.0, 100.0)
	if good and int(rules().pay) > 0 and talk:
		Economy.credit(int(rules().pay), "aviso")
	if not good and not shop.is_empty():
		career.closed[shop.id] = GameFlow.story.day
	career.note(_say("went" if good else "ignored", _name(item, "who"), str(shop.get("of", ""))).replace("{aviso}", str(rules().names[item.kind])), line)
	_trust(3.0 if good else -4.0)
	if talk:
		EventBus.toast_requested.emit(line)
		_town().news(line)
	_close(item)


func _close(item: Dictionary) -> void:
	alerts.erase(item)
	var who: Resident = item.get("who")
	if who != null and is_instance_valid(who.body) and str(who.body.get("errand")) == "perdido":
		who.body.call("disengage")
	if is_instance_valid(item.mark):
		item.mark.queue_free()


func clear() -> void:
	while not alerts.is_empty():
		_close(alerts[0])


## Lo que se lee abajo: qué pasa, a cuánto está y cuánto queda.
func line() -> String:
	var parts: Array = []
	for item in alerts:
		var gap := int(_player().global_position.distance_to(item.mark.global_position))
		parts.append("%s a %d m · %d s" % [str(rules().names[item.kind] if str(item.stage) == "aviso" else rules().text.guiding), gap, maxi(0, ceili(float(item.left)))])
	return "     ".join(parts)


# --- El compañero ------------------------------------------------------------

func _run_mate(delta: float) -> void:
	_beat -= delta
	var career := GameFlow.career
	if mate != null and (not is_instance_valid(mate) or not mate.alive()):
		mate = null
		career.mate_gone = GameFlow.story.day
	if mate == null:
		_mate_wait -= delta
		if _mate_wait > 0.0 or career.mate_gone == GameFlow.story.day or _threat() == null:
			return
		_mate_wait = 4.0
		mate = _threat()._nearest_guard(_player().global_position)
		if mate == null:
			return
		if career.mate_name == "":
			career.mate_name = _fresh_name()
			career.trust = 50.0
			EventBus.toast_requested.emit(_say("mate"))
		if mate.global_position.distance_to(_player().global_position) > 40.0:
			var beside := _town().map.snap(_player().global_position + Vector3(5, 0, 3))
			if beside != Vector3.INF:
				mate.global_position = beside
		return
	if _crimes().cases.any(func(item: Dictionary) -> bool: return item.guard == mate) or mate.mode in ["lucha", "caido", "rendido"]:
		return
	var gap := mate.global_position.distance_to(_player().global_position)
	mate.post = _player().global_position
	# Si te fías de él y él de ti, corre detrás del ladrón contigo.
	var job := _crimes().job
	if career.trust >= float(rules().helps_from) and not job.is_empty() and str(job.stage) == "huida" and is_instance_valid(job.body) and gap < 40.0:
		var thief := job.body as Combatant
		var far := thief.global_position.distance_to(mate.global_position)
		if far < 2.2:
			_crimes().trip(thief)
			_shout("tripped")
		elif far < 45.0 and (mate.mode != "huye" or mate._goal.distance_to(thief.global_position) > 1.5):
			mate.walk_to(thief.global_position, "huye")
		return
	if str(_player().get("mode")) != "foot":
		return
	if gap > 5.0 and (mate._goal.distance_to(_player().global_position) > 3.2 or not mate.mode in ["ir", "huye"]):
		mate.walk_to(_player().global_position.move_toward(mate.global_position, 2.4), "huye" if gap > 10.0 else "ir")


func _fresh_name() -> String:
	var used := _town().residents.map(func(one: Resident) -> String: return one.name)
	var pool: Array = (GameData.residents.man as Array).filter(func(title: String) -> bool: return not used.has(title))
	return str(pool.pick_random()) if not pool.is_empty() else "Tu compañero"


func _shout(key: String) -> void:
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life != null and mate != null and is_instance_valid(mate):
		life.shout(mate, _say(key), 5.0)


func _on_decision(pick: Dictionary) -> void:
	if GameFlow.career.role != "guardia" or GameFlow.career.mate_name == "":
		return
	var change := float(pick.get("trust", 0)) + float(pick.get("fame", 0)) - int(pick.get("corrupt", 0)) * float(rules().trust_corrupt)
	if change == 0.0:
		return
	_shout("approves" if change > 0.0 else "dislikes")
	_trust(change)


func _trust(change: float) -> void:
	var career := GameFlow.career
	if career.mate_name == "":
		return
	career.trust = clampf(career.trust + change, 0.0, 100.0)
	if career.trust <= float(rules().betrays_at):
		var line := _say("betrays")
		career.note(_say("betrays_cause"), line)
		EventBus.toast_requested.emit(line)
		_town().news(line)
		career.mate_gone = GameFlow.story.day
		career.mate_name = ""
		mate = null
		career.add_corrupt(1)
	elif career.trust >= float(rules().covers_at) and career.corrupt > 0 and career.covered != GameFlow.story.day:
		career.covered = GameFlow.story.day
		career.corrupt -= 1
		var help_line := _say("covers")
		EventBus.toast_requested.emit(help_line)
		_town().news(help_line)
