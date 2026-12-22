extends Node
## Une víctimas, testigos y servicios. Las cifras están en difficulty.json (response y witness).

const CAR_SCENE := preload("res://scenes/vehicles/car.tscn")
const RESPONDER := preload("res://scripts/npcs/responder.gd")
const WITNESS_CAMERA := preload("res://scripts/world/witness_camera.gd")

var ledger := CasualtyLedger.new()
var tier_index := 0
var now := 0.0
var services: Array[Dictionary] = []
var _witness_ready_at := 0.0
var _police_extra_until := -1.0


func _ready() -> void:
	add_to_group("response")
	EventBus.casualty.connect(_on_casualty)
	EventBus.crime_committed.connect(_on_crime)
	EventBus.wanted_changed.connect(_on_wanted)
	EventBus.game_loaded.connect(calm)
	_apply_limits()


func _exit_tree() -> void:
	Wanted.ceiling = 0
	Wanted.escape_factor = 1.0


func _process(delta: float) -> void:
	now += delta
	ledger.expire(now, _rules())
	_drive_services(delta)


func current_tier() -> Dictionary:
	var tiers: Array = _rules().get("tiers", [])
	return tiers[tier_index] if tier_index < tiers.size() else {}


func is_lethal() -> bool:
	return bool(current_tier().get("lethal", false))


## Dotación que debe haber en la calle ahora mismo.
func roster() -> Dictionary:
	var special: Dictionary = current_tier().get("roster", {})
	if not special.is_empty() and Wanted.level > 0:
		return special
	var police := Wanted.police_count()
	if now < _police_extra_until:
		police = maxi(police, GameData.integer("witness.police_extra", 2))
	return {"police": police}


## Olvida la racha: detención, muerte, huida lograda o partida cargada.
func calm() -> void:
	ledger.clear()
	tier_index = 0
	_police_extra_until = -1.0
	_apply_limits()


static func is_night(hour: float) -> bool:
	return DayCycle.night_amount(hour) >= GameData.num("witness.night_threshold", 0.5)


func _on_casualty(victim: Node3D, by_player: bool) -> void:
	if not by_player:
		return
	ledger.register(now, _rules())
	# El escalón solo sube mientras dure la búsqueda.
	var next := maxi(tier_index, ledger.tier(now, _rules()))
	if next > tier_index:
		tier_index = next
		EventBus.toast_requested.emit(GameData.t("tier_" + str(current_tier().get("id", ""))))
	_apply_limits()
	Wanted.set_level(maxi(Wanted.level, int(current_tier().get("level", 0))))
	_check_grave("homicide", victim.global_position)


func _on_crime(crime_id: String, _witnessed: bool) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		_check_grave(crime_id, player.global_position)


func _on_wanted(level: int) -> void:
	if level == 0:
		calm()


func _apply_limits() -> void:
	Wanted.ceiling = int(current_tier().get("ceiling", 0))
	Wanted.escape_factor = float(current_tier().get("escape_scale", 1.0))


func _rules() -> Dictionary:
	return GameData.difficulty.get("response", {})


func _settings() -> Dictionary:
	return GameData.difficulty.get("witness", {})


# --- Testigo -----------------------------------------------------------------

func _check_grave(crime_id: String, at: Vector3) -> void:
	if now < _witness_ready_at or not crime_id in (_settings().get("grave_crimes", []) as Array):
		return
	var witness := find_witness(at)
	if witness == null:
		return
	_witness_ready_at = now + GameData.num("witness.cooldown_seconds", 30.0)
	var seconds := GameData.num("witness.scream_seconds", 2.4)
	witness.call("witness_scream", at, seconds)
	var woman := bool((witness.call("rig") as NpcRealistic).woman)
	Sound.play_scream(witness.global_position + Vector3.UP * 1.5, woman)
	EventBus.toast_requested.emit(GameData.t("witness_woman" if woman else "witness_adult"))
	get_tree().call_group("crowd_lod", "broadcast", "witness", witness.global_position + Vector3.UP * 1.5)
	_alert_crowd(witness, at)
	_look_at_witness(witness)
	_police_extra_until = now + GameData.num("witness.police_extra_seconds", 45.0)
	dispatch(at, is_night(GameClock.hour))


## Adulto con línea de visión. Si hay una mujer entre los testigos, es ella.
func find_witness(at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var radius := GameData.num("witness.radius", 24.0)
	for node in get_tree().get_nodes_in_group("witness"):
		if not node.has_method("witness_scream") or not node is Node3D:
			continue
		var person := node as Node3D
		var body := person.call("rig") as NpcRealistic
		var distance := person.global_position.distance_to(at)
		if body == null or not body.adult or distance > radius or not _sees(person, at):
			continue
		var score := distance + (0.0 if body.woman else radius)
		if score < best_score:
			best_score = score
			best = person
	return best


func _sees(person: Node3D, at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(person.global_position + Vector3.UP * 1.55, at + Vector3.UP * 0.6, Layers.WORLD)
	return person.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _alert_crowd(witness: Node3D, at: Vector3) -> void:
	var radius := GameData.num("witness.alert_radius", 34.0)
	for node in get_tree().get_nodes_in_group("npc"):
		if node == witness or node.get("brain") == null or not node.brain is PedestrianBrain:
			continue
		if (node as Node3D).global_position.distance_to(witness.global_position) <= radius:
			node.brain.flee_from(at, GameData.num("npc.flee_seconds", 5.5))
	get_tree().call_group("animal", "startle", at)


func _look_at_witness(witness: Node3D) -> void:
	var player := get_tree().get_first_node_in_group("player")
	# Al volante o con una cámara tomada por HILO, quitar la vista sería injusto.
	if player == null or str(player.get("mode")) != "foot" or Hilo.borrowed != null:
		return
	var view: Camera3D = WITNESS_CAMERA.new()
	add_child(view)
	view.call("start", player, witness)


# --- Servicios que acuden ----------------------------------------------------

func dispatch(at: Vector3, night: bool) -> void:
	var plans: Array = (_settings().get("arrivals", {}) as Dictionary).get("night" if night else "day", [])
	for plan: Dictionary in plans:
		var from := _spawn_road_point(at)
		if from == Vector3.INF:
			continue
		if str(plan.get("vehicle", "")) == "":
			_disembark(plan.get("crew", []), from, from, at)
			continue
		var route := _route(from, at)
		var car := CAR_SCENE.instantiate() as SoleraCar
		var kind := str(plan.vehicle)
		var data: Dictionary = (GameData.vehicles.get("models", {}) as Dictionary).get(kind, {})
		car.model_id = kind
		car.role = "service"
		car.paint = Color(str(data.get("paint", "#FFFFFF")))
		car.position = from + Vector3.UP * 0.5
		if route.size() > 1:
			var ahead := route[1] - from
			car.rotation.y = atan2(-ahead.x, -ahead.z)
		get_parent().add_child(car)
		car.activate_ai(route)
		services.append({"car": car, "crew": plan.get("crew", []), "at": at, "age": 0.0, "arrived": false})


func _drive_services(delta: float) -> void:
	for i in range(services.size() - 1, -1, -1):
		var service := services[i]
		if not is_instance_valid(service.car):
			services.remove_at(i)
			continue
		var car := service.car as SoleraCar
		service.age += delta
		if not service.arrived:
			var close := car.global_position.distance_to(service.at) <= GameData.num("witness.arrive_distance", 13.0)
			var late: bool = service.age >= GameData.num("witness.max_drive_seconds", 16.0)
			if car.driver != null or close or late:
				if car.driver == null:
					car.park()
				service.arrived = true
				service.age = 0.0
				_disembark(service.crew, car.global_position + car.global_basis.x * 1.9, car.global_position, service.at)
		elif service.age >= GameData.num("witness.service_stay_seconds", 26.0):
			var player := get_tree().get_first_node_in_group("player") as Node3D
			# Si el jugador se lo ha llevado o lo tiene delante, no desaparece.
			if car.driver == null and (player == null or player.global_position.distance_to(car.global_position) > 30.0):
				car.queue_free()
				services.remove_at(i)


func _disembark(crew: Array, door: Vector3, home: Vector3, at: Vector3) -> void:
	for n in crew.size():
		var person := RESPONDER.new()
		person.kind = str(crew[n])
		person.incident = at
		person.home = home
		person.slot = n
		person.position = Vector3(door.x, 0.2, door.z) + Vector3(0, 0, float(n) * 0.9)
		get_parent().add_child(person)


func _route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var graph := _graph()
	var points := graph.path(from, to) if graph != null else PackedVector3Array()
	if points.is_empty():
		points.append(to)
	return points


## Punto de calzada libre, ni encima del jugador ni demasiado lejos.
func _spawn_road_point(at: Vector3) -> Vector3:
	var graph := _graph()
	if graph == null:
		return Vector3.INF
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var near := GameData.num("witness.spawn_min_distance", 34.0)
	var far := GameData.num("witness.spawn_max_distance", 78.0)
	var options: Array[Vector3] = []
	for point in graph.nodes:
		var distance := point.distance_to(at)
		if distance < near or distance > far:
			continue
		if player != null and point.distance_to(player.global_position) < near:
			continue
		var free := true
		for vehicle in get_tree().get_nodes_in_group("vehicle"):
			free = free and (vehicle as Node3D).global_position.distance_to(point) > 7.0
		if free:
			options.append(point)
	return options.pick_random() if not options.is_empty() else Vector3.INF


func _graph() -> RoadGraph:
	var city := get_tree().get_first_node_in_group("city")
	return city.get_meta("road_graph") if city != null and city.has_meta("road_graph") else null
