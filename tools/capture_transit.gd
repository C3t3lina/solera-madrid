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
	GameClock.set_hour(12.5)
	for _i in 6:
		await get_tree().process_frame
	await _shot("08_tren", "train", Vector3(16, 7, 12))
	await _shot("09_bus", "bus", Vector3(14, 6, 12))
	await _shot("10_metro", "metro", Vector3(14, 5, 8))
	print("TRANSIT SHOTS")
	get_tree().quit()


func _shot(file_name: String, kind: String, offset: Vector3) -> void:
	var focus := Vector3.ZERO
	for node in get_tree().get_nodes_in_group("transit"):
		if str(node.kind) != kind or node.stops.is_empty():
			continue
		node.global_position = node.stops[0]
		node.state = "dwell"
		node.doors_open = true
		node.dwell_left = 30.0
		node._doors_visual()
		focus = node.global_position + Vector3(0, 1.3, 0)
	var cam := Camera3D.new()
	cam.fov = 46
	add_child(cam)
	cam.global_position = focus + offset
	cam.look_at(focus, Vector3.UP)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		var path := ProjectSettings.globalize_path(OUT).path_join(file_name + ".png")
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		image.save_png(path)
		print("SHOT ", path)
	cam.queue_free()
