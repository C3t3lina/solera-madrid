extends Node

var officers: Array = []
var pursuits: Array[Pursuit] = []
var _car_wait := 0.0
var _wrecks: Array = []
var _last_at := Vector3.ZERO
var _last_velocity := Vector3.ZERO
var _look := 0.0
var _car_sees := false
var _replace_wait := 0.0
const POLICE_SCENE := preload("res://scenes/npcs/police.tscn")
const CAR_SCENE := preload("res://scenes/vehicles/car.tscn")

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	_match_count(player, delta)
	var in_transit := str(player.get("mode")) == "transit"
	_look_from_cars(player, delta)
	var seen := (_car_sees or _player_seen(player)) and not in_transit
	_match_cars(player, seen, delta)
	var district := CityLayout.district_at(GameData.city, player.global_position.x, player.global_position.z)
	Wanted.note_place(str(district.get("id", "")), in_transit, seen, delta)


## Iguala las unidades vivas a la dotación que pide la respuesta actual.
func _match_count(player: Node3D, delta: float) -> void:
	var before := officers.size()
	officers = officers.filter(func(one: Variant) -> bool: return is_instance_valid(one) and float(one.health) > 0.0)
	if officers.size() < before:
		# El relevo tarda: abatir a un agente da un respiro, no un reemplazo inmediato.
		_replace_wait = GameData.num("response.officer_replace_seconds", 12.0)
	_replace_wait = maxf(0.0, _replace_wait - delta)
	var wanted_units := _roster()
	var have: Dictionary = {}
	for i in range(officers.size() - 1, -1, -1):
		var kind := str(officers[i].unit)
		have[kind] = int(have.get(kind, 0)) + 1
		if int(have[kind]) > int(wanted_units.get(kind, 0)):
			have[kind] = int(have[kind]) - 1
			officers[i].queue_free()
			officers.remove_at(i)
	if _replace_wait > 0.0:
		return
	for kind: String in wanted_units:
		for _n in int(wanted_units[kind]) - int(have.get(kind, 0)):
			var officer := POLICE_SCENE.instantiate()
			officer.unit = kind
			officer.position = _spawn_point(player) + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6))
			get_parent().add_child(officer)
			officers.append(officer)


func _roster() -> Dictionary:
	var response := get_tree().get_first_node_in_group("response")
	if response == null:
		return {"police": Wanted.police_count()}
	return response.roster()


## Tantas patrullas como pida el nivel. La primera te sigue y las demás te cortan el paso.
func _match_cars(player: Node3D, seen: bool, delta: float) -> void:
	_car_wait = maxf(0.0, _car_wait - delta)
	var graph := _graph()
	if graph == null:
		return
	if seen or _last_at == Vector3.ZERO:
		_last_at = player.global_position
		_last_velocity = _velocity_of(player)
	for one in pursuits:
		if is_instance_valid(one.car) and one.car.wrecked:
			_wrecks.append(one.car)
	_wrecks = _wrecks.filter(func(car: Variant) -> bool: return is_instance_valid(car))
	for wreck: SoleraCar in _wrecks:
		wreck.on_call = false
		if wreck.global_position.distance_to(player.global_position) > 60.0 and not _in_view(wreck.global_position):
			wreck.queue_free()
	var before := pursuits.size()
	pursuits = pursuits.filter(func(one: Pursuit) -> bool: return is_instance_valid(one.car) and not one.car.wrecked and one.car.driver == null)
	if pursuits.size() < before:
		_car_wait = GameData.num("pursuit.replace_seconds", 14.0)
	var wanted_cars := Wanted.police_cars()
	for i in range(pursuits.size() - 1, -1, -1):
		var place := pursuits[i].car.global_position
		if pursuits[i].is_lost() and (not _in_view(place) or place.distance_to(player.global_position) > GameData.num("pursuit.spawn_min", 45.0)):
			pursuits[i].car.queue_free()
			pursuits.remove_at(i)
	for i in range(pursuits.size() - 1, -1, -1):
		if i < wanted_cars:
			continue
		# Se acabó: apaga la sirena y se va cuando no la tienes delante.
		var spare := pursuits[i].car
		if spare.on_call:
			spare.on_call = false
			spare.park()
		if spare.global_position.distance_to(player.global_position) > GameData.num("pursuit.leave_distance", 45.0):
			spare.queue_free()
			pursuits.remove_at(i)
	if pursuits.size() < wanted_cars and _car_wait <= 0.0:
		_send_car(player, graph)
	var chase := {"at": _last_at, "velocity": _last_velocity, "seen": seen, "driving": str(player.get("mode")) == "driving"}
	for i in mini(wanted_cars, pursuits.size()):
		var one := pursuits[i]
		one.car.on_call = true
		one.task = "seguir" if i == 0 else "cortar"
		one.tick(delta, graph, chase, pursuits.filter(func(other: Pursuit) -> bool: return other != one and other.post != Pursuit.NONE).map(func(other: Pursuit) -> Vector3: return other.post))


func _send_car(player: Node3D, graph: RoadGraph) -> void:
	var at := _car_point(player, graph)
	if at == Vector3.INF:
		return
	var car := CAR_SCENE.instantiate() as SoleraCar
	car.role = "police"
	car.model_id = "guardia"
	car.paint = Color(0.9, 0.9, 0.92)
	car.position = at + Vector3(0, 0.5, 0)
	# Nace mirando hacia donde va: la primera, a por ti; las demás, a su cruce.
	var goal := _last_at
	if not pursuits.is_empty():
		var post := Pursuit.intercept(graph, at, _last_at, _last_velocity, [])
		goal = post if post != Pursuit.NONE else goal
	var way := Pursuit.route(graph, at, goal, Vector3.INF)
	var ahead := way[0] - at
	if Vector2(ahead.x, ahead.z).length() < 1.0 and way.size() > 1:
		ahead = way[1] - at
	car.rotation.y = atan2(-ahead.x, -ahead.z)
	get_parent().add_child(car)
	pursuits.append(Pursuit.new(car, "seguir"))
	# De una en una, para que no aparezcan todas a la vez.
	_car_wait = 2.5


## Un punto de la calzada lejos, sin coches encima y, si puede ser, tapado por algún edificio.
func _car_point(player: Node3D, graph: RoadGraph) -> Vector3:
	var best := Vector3.INF
	var best_score := -INF
	for node in graph.nodes:
		var gap := Vector2(node.x - player.global_position.x, node.z - player.global_position.z).length()
		if gap < GameData.num("pursuit.spawn_min", 45.0) or gap > GameData.num("pursuit.spawn_max", 95.0):
			continue
		if get_tree().get_nodes_in_group("vehicle").any(func(other: Node) -> bool: return (other as Node3D).global_position.distance_to(node) < 8.0):
			continue
		var score := randf() * 20.0
		if not _in_view(node):
			score += 60.0
		if score > best_score:
			best_score = score
			best = node
	return best


func _in_view(at: Vector3) -> bool:
	var view := get_viewport().get_camera_3d()
	if view == null or not view.is_position_in_frustum(at + Vector3.UP):
		return false
	return view.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(view.global_position, at + Vector3.UP, Layers.WORLD)).is_empty()


func _look_from_cars(player: Node3D, delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.2
	_car_sees = false
	if Hilo.covers_player():
		return
	var reach := GameData.num("pursuit.sight_range", 60.0) * (0.4 if Hilo.blackout_active() else 1.0)
	var chest := player.global_position + Vector3.UP * 1.1
	if str(player.get("mode")) == "driving" and is_instance_valid(player.get("car")):
		chest = player.car.global_position + Vector3.UP * 1.1
	for one in pursuits:
		if not is_instance_valid(one.car) or not one.car.on_call or one.car.global_position.distance_to(chest) > reach:
			continue
		var eyes := one.car.global_position + Vector3.UP * 1.3
		if player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, chest, Layers.WORLD)).is_empty():
			_car_sees = true
			return


func _velocity_of(player: Node3D) -> Vector3:
	if str(player.get("mode")) == "driving" and is_instance_valid(player.get("car")):
		return player.car.linear_velocity
	return player.velocity if player is CharacterBody3D else Vector3.ZERO


func _graph() -> RoadGraph:
	var city := get_tree().get_first_node_in_group("city")
	return city.get_meta("road_graph") if city != null and city.has_meta("road_graph") else null


func _spawn_point(player: Node3D) -> Vector3:
	var city := get_tree().get_first_node_in_group("city")
	var fallback := player.global_position + Vector3(36, 0.2, 8)
	if city == null or not city.has_meta("road_graph"):
		return fallback
	var graph: RoadGraph = city.get_meta("road_graph")
	var best := fallback
	var best_score := -1.0
	for point in graph.nodes:
		var dist := Vector2(point.x, point.z).distance_to(Vector2(player.global_position.x, player.global_position.z))
		if dist > 26.0 and dist < 58.0 and dist > best_score:
			best_score = dist
			best = point
	best.y = 0.2
	return best


func _player_seen(player: Node3D) -> bool:
	for officer in officers:
		if is_instance_valid(officer) and bool(officer.get("sees_player")):
			return true
	if not GameData.flag("wanted.peds_maintain_sight", true):
		return false
	var radius := GameData.num("wanted.sight_range", 46.0)
	var chest := player.global_position + Vector3(0, 1.1, 0)
	for node in get_tree().get_nodes_in_group("witness"):
		if node.is_in_group("police") or not node is Node3D:
			continue
		if node.global_position.distance_to(player.global_position) > radius:
			continue
		var space := player.get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(node.global_position + Vector3(0, 1.4, 0), chest)
		query.collision_mask = Layers.WORLD | Layers.PLAYER
		query.exclude = [node]
		var hit := space.intersect_ray(query)
		if hit.is_empty() or (hit.collider != null and hit.collider.is_in_group("player")):
			return true
	return false
