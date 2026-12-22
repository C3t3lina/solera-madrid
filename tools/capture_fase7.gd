extends Node
## Capturas de la vida en la calle.
## Uso: godot --path . res://tools/capture_fase7.tscn -- <carpeta> <preset>

var view := Camera3D.new()
var folder := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	add_child((load("res://scenes/main/city.tscn") as PackedScene).instantiate())
	await get_tree().process_frame
	GraphicsSettings.apply_preset(args[1])
	GameClock.frozen = true
	GameClock.set_hour(17.0)
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = layer.name == "PostProcess"
	add_child(view)
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	life._chat_wait = INF
	life._taxi_wait = INF
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var people: Array = get_tree().get_nodes_in_group("npc").filter(func(node: Node) -> bool: return node.has_method("is_free"))
	player.global_position = Vector3(-66, 0.3, 30)
	people[0].global_position = Vector3(-62, 0.2, 15.0)
	people[1].global_position = Vector3(-60, 0.2, 15.0)
	life.introduce(people[0], people[1])
	_look(Vector3(-61, 1.65, 18.6), Vector3(-61, 1.35, 15), 50.0)
	await _until(func() -> bool: return is_instance_valid(life.groups[0].bubble))
	await _shot("charla", 25)
	for pair: Array in [["perro_beagle", Vector3(-38, 0.3, 30)], ["gato", Vector3(-42, 0.3, 30)]]:
		var animal := Animal.new()
		animal.species = pair[0]
		animal.position = pair[1]
		player.get_parent().add_child(animal)
		player.global_position = pair[1] + Vector3(1.2, 0, 0)
		await get_tree().physics_frame
		player.call("try_pet")
		_look(pair[1] + Vector3(0.4, 0.95, 2.3), pair[1] + Vector3(0.4, 0.45, 0), 48.0)
		await _shot("caricia_" + str(pair[0]), 30)
	for node in get_tree().get_nodes_in_group("vehicle"):
		if node.get("role") == "traffic":
			node.queue_free()
	var fare: Node3D = people[2]
	fare.global_position = Vector3(-40, 0.2, 14.2)
	player.global_position = Vector3(-30, 0.3, 40)
	await get_tree().physics_frame
	var ride := TaxiRide.new()
	player.get_parent().add_child(ride)
	print("taxi ", ride.start(fare, TaxiRide.plan(fare.global_position, GameData.city, 56.0)), " ", ride.trip)
	var at := ride.spot(ride.trip.here, ride.trip.side)
	_look(at + Vector3(6.5, 1.8, 5.6), at + Vector3(-2.5, 0.9, 0.5), 55.0)
	await _until(func() -> bool: return ride._arm != null and ride.car.global_position.distance_to(fare.global_position) < 17.0)
	await _shot("taxi_parada", 1)
	await _until(func() -> bool: return ride.phase == "board")
	await _shot("taxi_llega", 1)
	await _until(func() -> bool: return ride._boarding > 0.25)
	await _shot("taxi_sube", 0)
	await _until(func() -> bool: return ride.phase == "alight")
	var end: Vector3 = ride.car.global_position
	_look(end + Vector3(6.5, 1.8, 5.6), end + Vector3(-1.0, 0.9, 0.5), 55.0)
	await _until(func() -> bool: return ride.phase == "leave")
	await _shot("taxi_baja", 3)
	get_tree().quit()


func _look(from: Vector3, to: Vector3, fov: float) -> void:
	view.position = from
	view.look_at(to)
	view.fov = fov
	view.current = true


func _until(done: Callable) -> void:
	for i in 1500:
		if done.call():
			return
		await get_tree().physics_frame
	print("no llega")


func _shot(title: String, frames: int) -> void:
	for _i in frames + 1:
		view.current = true
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
