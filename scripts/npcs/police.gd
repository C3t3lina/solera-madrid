extends CharacterBody3D

var brain := PoliceBrain.new()
var health := 70.0
var sees_player := false
var arrest_timer := 0.0
var shot_cd := 0.0
var repath := 0.0
var path := PackedVector3Array()
var path_index := 0
var last_seen := Vector3.ZERO
var has_seen := false
var search_wander := Vector3.ZERO
var unit := "police"
var _corpse_left := 0.0

func _ready() -> void:
	set_process(false)
	health = _stat("health", health)
	add_to_group("police")
	add_to_group("character")
	add_to_group("witness")
	add_to_group("npc")
	collision_layer = Layers.CHARACTER
	collision_mask = Layers.WORLD | Layers.WALKWAY | Layers.VEHICLE | Layers.CHARACTER
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	# De los pies a la cabeza: antes acababa a 37 cm del suelo y el cuerpo se hundía.
	capsule.height = 1.72
	shape.shape = capsule
	shape.position = Vector3(0, 0.86, 0)
	add_child(shape)
	var palette := {"suit": "#1d3558", "shirt": "#d9e2ea", "pants": "#121820", "skin": "#c48a6a", "hair": "#1a1a1a"}
	var look := _unit_data()
	if look.has("outfit"):
		palette["outfit"] = str(look.outfit)
	var visual := Humanoid.build(CharacterModels.dress(palette, unit), 1.8)
	if visual is NpcRealistic and look.has("torso"):
		(visual as NpcRealistic).tint_clothes(Color(str(look.torso)), Color(str(look.legs)))
	add_child(visual)
	Humanoid.play_locomotion(visual, 0.0, false)
	if visual.has_meta("outfit"):
		set_meta("solera_ready", true)
		return
	var cap := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.28, 0.08, 0.28)
	cap.mesh = box
	cap.position = Vector3(0, 1.9, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.18, 0.38)
	cap.material_override = mat
	add_child(cap)
	set_meta("solera_ready", true)


func hurt(amount: float, _from: Vector3, by_player: bool = true) -> void:
	if health <= 0.0:
		return
	health -= amount
	var rig := get_node_or_null("Visual") as NpcRealistic
	if health > 0.0:
		if rig != null:
			rig.play_once("Hit", 0.4)
		return
	collision_layer = 0
	sees_player = false
	for title: String in ["witness", "character", "npc"]:
		remove_from_group(title)
	set_physics_process(false)
	if rig != null:
		rig.enter("Death")
	else:
		rotation.z = 1.2
	_corpse_left = GameData.num("response.corpse_seconds", 40.0)
	set_process(true)
	EventBus.casualty.emit(self, by_player)


func _process(delta: float) -> void:
	_corpse_left -= delta
	if _corpse_left <= 0.0:
		queue_free()


func _unit_data() -> Dictionary:
	var data: Variant = GameData.dig(GameData.difficulty, "response.units." + unit)
	return data if typeof(data) == TYPE_DICTIONARY else {}


## Cifra propia de la unidad o, si no la tiene, la general de la Guardia.
func _stat(key: String, fallback: float) -> float:
	return float(_unit_data().get(key, fallback))


func _physics_process(delta: float) -> void:
	shot_cd = maxf(0.0, shot_cd - delta)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var eyes := global_position + Vector3(0, 1.5, 0)
	var chest := player.global_position + Vector3(0, 1.1, 0)
	sees_player = _sees(eyes, chest)
	if sees_player:
		has_seen = true
		last_seen = player.global_position
		search_wander = Vector3.ZERO
	elif not has_seen:
		last_seen = global_position
	var chase := brain.pursuit_point(player.global_position, last_seen, sees_player)
	if not sees_player and has_seen and global_position.distance_to(last_seen) < 4.5:
		if search_wander == Vector3.ZERO:
			search_wander = last_seen + Vector3(9.0, 0.0, -7.0)
		chase = search_wander
	repath -= delta
	if repath <= 0.0:
		repath = 0.75
		var graph := _graph()
		if graph != null:
			path = graph.path(global_position, chase)
			path_index = 0
	var wanted := Wanted.level
	var distance := global_position.distance_to(player.global_position)
	var accuracy := _stat("accuracy", GameData.num("wanted.police_accuracy", 0.62)) + float(wanted) * GameData.num("wanted.police_accuracy_per_level", 0.06)
	var decision: Dictionary = brain.decide({
		"wanted": wanted,
		"lethal": _lethal(),
		"distance": distance,
		"sees": sees_player,
		"player_in_vehicle": str(player.get("mode")) == "driving",
		"player_speed": player.velocity.length() if player is CharacterBody3D else 0.0,
		"shoot_min_level": GameData.integer("wanted.shoot_min_level", 3),
		"shoot_range": GameData.num("wanted.shoot_range", 26.0) + float(wanted) * GameData.num("wanted.shoot_range_per_level", 3.5),
		"arrest_range": GameData.num("wanted.arrest_range", 1.85),
		"arrest_speed": GameData.num("wanted.arrest_speed", 2.1),
	})
	var target := chase
	if path_index < path.size():
		target = path[path_index]
		if global_position.distance_to(target) < 1.7:
			path_index += 1
	var wish := target - global_position
	wish.y = 0.0
	if str(decision.get("mode")) == "arrest":
		wish = Vector3.ZERO
	elif wish.length() > 0.2:
		wish = wish.normalized() * _stat("run_speed", GameData.num("wanted.police_run_speed", 7.15))
	velocity.x = wish.x
	velocity.z = wish.z
	if not is_on_floor():
		velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	var visual := get_node_or_null("Visual")
	Humanoid.play_locomotion(visual, wish.length(), true)
	if wish.length() > 0.2 and visual:
		visual.rotation.y = atan2(wish.x, wish.z)
	if bool(decision.get("arrest")):
		arrest_timer += delta
		if arrest_timer >= GameData.num("wanted.arrest_seconds", 1.35):
			arrest_timer = 0.0
			GameFlow.arrest()
	else:
		arrest_timer = maxf(0.0, arrest_timer - delta)
	if bool(decision.get("shoot")) and shot_cd <= 0.0 and player.has_method("apply_damage"):
		shot_cd = _stat("fire_interval", GameData.num("wanted.police_fire_interval", 0.72))
		var miss := (1.0 - clampf(accuracy, 0.05, 0.95)) * 3.2
		if randf() <= accuracy:
			player.apply_damage(_stat("damage", GameData.num("wanted.police_damage", 10.0)))
		else:
			# Fallo deliberado: la precisión sale de difficulty.json (miss no se usa como daño).
			var _unused_spread := miss


func _sees(from: Vector3, to: Vector3) -> bool:
	if Hilo.covers_player():
		return false
	var reach := GameData.num("wanted.sight_range", 46.0)
	if Hilo.blackout_active():
		reach *= 0.4
	if from.distance_to(to) > reach:
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = Layers.WORLD | Layers.PLAYER
	query.exclude = [self]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var body = hit.collider
	return body != null and body.is_in_group("player")


func _lethal() -> bool:
	var response := get_tree().get_first_node_in_group("response")
	return response != null and bool(response.is_lethal())


func _graph() -> RoadGraph:
	var city := get_tree().get_first_node_in_group("city")
	if city == null or not city.has_meta("road_graph"):
		return null
	return city.get_meta("road_graph")
