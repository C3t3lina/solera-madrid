extends Node

const OUT := "res://docs/screenshots"

func _ready() -> void:
	Engine.set_meta("solera_capture", true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1280, 720))
	var city = load("res://scenes/main/city.tscn").instantiate()
	add_child(city)
	await get_tree().process_frame
	await get_tree().process_frame
	GraphicsSettings.apply_preset("ultra")
	GameClock.frozen = true
	GameClock.set_hour(11.0)
	for node in get_tree().get_nodes_in_group("npc"):
		var places = node.get("places")
		if typeof(places) == TYPE_DICTIONARY and places.has("work"):
			node.global_position = places["work"]
	await get_tree().process_frame
	await _shot("15_rutina.png", Vector3(-68, 2.8, 46), Vector3(-82, 1.15, 57))
	GameClock.set_hour(12.5)
	var neighbor: Node3D = null
	for node in get_tree().get_nodes_in_group("politician"):
		if str(node.get("character_id")) == "vecina_teja":
			neighbor = node
	var player := get_tree().get_first_node_in_group("player")
	if neighbor != null and player != null:
		player.set_physics_process(false)
		player.global_position = neighbor.global_position + Vector3(1.7, 0, 0.2)
		var visual = player.get_node_or_null("Visual")
		Humanoid.play_locomotion(visual, 0.0, false)
		var hers = neighbor.get_node_or_null("Visual")
		Humanoid.play_locomotion(hers, 0.0, false)
		Bonds.focus_id = "vecina_teja"
		MissionManager.start("nudo_manzana")
		await get_tree().process_frame
		await get_tree().process_frame
		await _shot("16_trato.png", neighbor.global_position + Vector3(3.2, 1.7, 2.6), neighbor.global_position + Vector3(0, 1.15, 0))
	MissionManager.reset()
	var avenue_at := Vector3(-40, 12, 28)
	var avenue_focus := Vector3(20, 5, 0)
	await _hour_shot("17_mediodia.png", 12.5, avenue_at, avenue_focus)
	await _hour_shot("18_atardecer.png", 17.7, avenue_at, avenue_focus)
	await _hour_shot("19_noche.png", 22.5, avenue_at, avenue_focus)
	print("SOCIAL SHOTS")
	get_tree().quit()


func _hour_shot(file_name: String, hour: float, at: Vector3, focus: Vector3) -> void:
	GameClock.set_hour(hour)
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.global_position = at
	cam.look_at(focus, Vector3.UP)
	cam.current = true
	for _i in 16:
		await get_tree().process_frame
		RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		var path := ProjectSettings.globalize_path(OUT).path_join(file_name)
		image.save_png(path)
		print("SHOT ", path)
	cam.queue_free()


func _shot(file_name: String, at: Vector3, focus: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 46
	add_child(cam)
	cam.global_position = at
	cam.look_at(focus, Vector3.UP)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		var path := ProjectSettings.globalize_path(OUT).path_join(file_name)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		image.save_png(path)
		print("SHOT ", path)
	cam.queue_free()
