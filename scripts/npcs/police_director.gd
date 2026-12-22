extends Node

var officers: Array = []
var patrol: SoleraCar = null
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
	_match_car(player)
	var in_transit := str(player.get("mode")) == "transit"
	var seen := _player_seen(player) and not in_transit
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


func _match_car(player: Node3D) -> void:
	if not Wanted.wants_police_car():
		if patrol != null and is_instance_valid(patrol) and patrol.driver == null:
			patrol.queue_free()
			patrol = null
		return
	if patrol != null and is_instance_valid(patrol):
		if patrol.driver == null and not patrol.wrecked:
			patrol.pursue(player.global_position)
		return
	patrol = CAR_SCENE.instantiate()
	patrol.role = "police"
	patrol.model_id = "guardia"
	patrol.paint = Color(0.9, 0.9, 0.92)
	patrol.position = _spawn_point(player) + Vector3(0, 0.8, 0)
	get_parent().add_child(patrol)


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
