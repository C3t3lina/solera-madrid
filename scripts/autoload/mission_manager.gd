extends Node
## Misiones dirigidas por datos. Añadir una misión es una entrada JSON y un marcador.

var states: Dictionary = {}

func _ready() -> void:
	reset()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var ctx := _world_context()
	if ctx.is_empty():
		return
	tick(delta, ctx)


func reset() -> void:
	states.clear()
	for mission in GameData.missions:
		states[str(mission.get("id", ""))] = {"status": "available", "timer": 0.0}


func start(mission_id: String) -> bool:
	if not states.has(mission_id):
		return false
	var status := str(states[mission_id].get("status", ""))
	if status != "available" and status != "failed":
		return false
	states[mission_id] = {"status": "active", "timer": 0.0}
	EventBus.mission_started.emit(mission_id)
	return true


func offer_from_giver(character_id: String) -> String:
	if Bonds.refuses(character_id):
		return ""
	for mission in GameData.missions:
		if str(mission.get("giver", "")) != character_id:
			continue
		if not _unlocked(mission):
			continue
		var mission_id := str(mission.get("id", ""))
		var status := str(states.get(mission_id, {}).get("status", ""))
		if status == "completed":
			continue
		if start(mission_id):
			return mission_id
	return ""


func status_of(mission_id: String) -> String:
	return str(states.get(mission_id, {}).get("status", "missing"))


func tick(delta: float, ctx: Dictionary) -> void:
	for mission in GameData.missions:
		var mission_id := str(mission.get("id", ""))
		if str(states.get(mission_id, {}).get("status", "")) != "active":
			continue
		var kind := str(mission.get("type", ""))
		if kind == "deliver_vehicle":
			_tick_deliver(mission, delta, ctx)
		elif kind == "reach_point":
			_tick_reach(mission, delta, ctx)
		elif kind == "hilo":
			_tick_hilo(mission, ctx)
		elif kind == "reach_clean":
			_tick_reach_clean(mission, ctx)


func _crimes() -> Crimes:
	return get_tree().get_first_node_in_group("crimes") as Crimes if is_inside_tree() else null


func _threat() -> Threat:
	return get_tree().get_first_node_in_group("threat") as Threat if is_inside_tree() else null


func active_marker_positions() -> Array:
	var points: Array = []
	if _threat() != null and not _threat().markers().is_empty():
		return _threat().markers()
	if _crimes() != null and not _crimes().markers().is_empty():
		return _crimes().markers()
	for mission in GameData.missions:
		var mission_id := str(mission.get("id", ""))
		if status_of(mission_id) != "active":
			continue
		var marker_id := str(mission.get("marker", ""))
		if marker_id == "":
			continue
		points.append(CityLayout.marker_position(GameData.city, marker_id))
	var next := GameFlow.story.marker_point()
	if points.is_empty() and next != Vector3.INF:
		points.append(next)
	return points


func primary_objective() -> String:
	if _threat() != null and _threat().hint() != "":
		return _threat().hint()
	if _crimes() != null and _crimes().hint() != "":
		return _crimes().hint()
	var duty := get_tree().get_first_node_in_group("duty") as Duty if is_inside_tree() else null
	if duty != null and duty.line() != "":
		return duty.line()
	for mission in GameData.missions:
		var mission_id := str(mission.get("id", ""))
		if status_of(mission_id) != "active":
			continue
		var text := str(mission.get("objective", ""))
		var limit := float(mission.get("time_limit", 0))
		if limit > 0.0:
			var left := maxf(0.0, limit - float(states[mission_id].get("timer", 0.0)))
			text += "  %ds" % int(ceil(left))
		return text
	var plan := GameFlow.story.objective()
	return plan if plan != "" else GameFlow.career.goal()


func mission_vehicle_is_legal(vehicle_id: String) -> bool:
	for mission in GameData.missions:
		if str(mission.get("vehicle_id", "")) != vehicle_id:
			continue
		if status_of(str(mission.get("id", ""))) == "active":
			return true
	return false


func export_state() -> Dictionary:
	return states.duplicate(true)


func import_state(saved: Dictionary) -> void:
	reset()
	for mission_id in saved.keys():
		if not states.has(mission_id):
			continue
		var entry = saved[mission_id]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		states[mission_id] = {
			"status": str(entry.get("status", "available")),
			"timer": float(entry.get("timer", 0.0)),
		}


func _tick_deliver(mission: Dictionary, _delta: float, ctx: Dictionary) -> void:
	var mission_id := str(mission.get("id", ""))
	var vehicle_id := str(mission.get("vehicle_id", ""))
	if bool(mission.get("fail_if_destroyed", false)) and not bool(ctx.get("mission_vehicle_alive", true)):
		_fail(mission_id)
		return
	if str(ctx.get("vehicle_id", "")) != vehicle_id:
		return
	if not bool(ctx.get("player_in_vehicle", false)):
		return
	var target: Vector3 = CityLayout.marker_position(GameData.city, str(mission.get("marker", "")))
	var vehicle_pos: Vector3 = ctx.get("vehicle_position", Vector3.ZERO)
	if vehicle_pos.distance_to(target) > float(mission.get("radius", 8.0)):
		return
	if float(ctx.get("vehicle_speed", 99.0)) > float(mission.get("max_speed", 4.0)):
		return
	_complete(mission)


func _tick_reach(mission: Dictionary, delta: float, ctx: Dictionary) -> void:
	var mission_id := str(mission.get("id", ""))
	states[mission_id]["timer"] = float(states[mission_id]["timer"]) + delta
	var limit := float(mission.get("time_limit", 0.0))
	if limit > 0.0 and float(states[mission_id]["timer"]) > limit:
		_fail(mission_id)
		return
	var target: Vector3 = CityLayout.marker_position(GameData.city, str(mission.get("marker", "")))
	var player_pos: Vector3 = ctx.get("player_position", Vector3(99999, 0, 99999))
	if player_pos.distance_to(target) <= float(mission.get("radius", 6.0)):
		_complete(mission)


func _tick_hilo(mission: Dictionary, ctx: Dictionary) -> void:
	if str(ctx.get("hilo_kind", "")) != str(mission.get("hilo_kind", "")):
		return
	if str(ctx.get("hilo_kind", "")) == "":
		return
	_complete(mission)


func _tick_reach_clean(mission: Dictionary, ctx: Dictionary) -> void:
	var target: Vector3 = CityLayout.marker_position(GameData.city, str(mission.get("marker", "")))
	var player_pos: Vector3 = ctx.get("player_position", Vector3(99999, 0, 99999))
	if player_pos.distance_to(target) > float(mission.get("radius", 6.0)):
		return
	if int(ctx.get("wanted_level", 0)) > 0:
		return
	_complete(mission)


func _unlocked(mission: Dictionary) -> bool:
	var required := str(mission.get("requires", ""))
	if required != "" and status_of(required) != "completed":
		return false
	var min_bond := int(mission.get("min_bond", 0))
	if min_bond <= 0:
		return true
	var bond_id := str(mission.get("bond_id", mission.get("giver", "")))
	return Bonds.score_of(bond_id) >= min_bond


func _complete(mission: Dictionary) -> void:
	var mission_id := str(mission.get("id", ""))
	states[mission_id]["status"] = "completed"
	Economy.credit(int(mission.get("reward", 0)), "mision:%s" % mission_id)
	var bond_id := str(mission.get("bond_id", ""))
	if bond_id != "":
		Bonds.add(bond_id, int(mission.get("bond_delta", 0)))
	EventBus.mission_completed.emit(mission_id)
	EventBus.toast_requested.emit("%s %s" % [GameData.t("mission_ok"), str(mission.get("title", ""))])


func _fail(mission_id: String) -> void:
	if status_of(mission_id) != "active":
		return
	states[mission_id]["status"] = "failed"
	EventBus.mission_failed.emit(mission_id)
	EventBus.toast_requested.emit(GameData.t("mission_fail"))


func _world_context() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return {}
	var ctx := {
		"player_position": player.global_position,
		"player_in_vehicle": false,
		"vehicle_id": "",
		"vehicle_position": Vector3.ZERO,
		"vehicle_speed": 0.0,
		"mission_vehicle_alive": _mission_vehicle_alive(),
		"hilo_kind": Hilo.recent_kind(),
		"wanted_level": Wanted.level,
	}
	var car = player.get("car")
	if car != null and is_instance_valid(car) and str(player.get("mode")) == "driving":
		ctx.player_in_vehicle = true
		ctx.vehicle_id = str(car.get("model_id"))
		ctx.vehicle_position = car.global_position
		ctx.vehicle_speed = car.linear_velocity.length()
	return ctx


func _mission_vehicle_alive() -> bool:
	for node in get_tree().get_nodes_in_group("mission_vehicle"):
		if bool(node.get("wrecked")):
			return false
		return true
	return false
