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
	GraphicsSettings.apply_preset("alto")
	GameClock.frozen = true
	GameClock.set_hour(12.0)
	for _i in 8:
		await get_tree().process_frame
	await _shot("22_trafico.png", Vector3(-12, 5.5, 16), Vector3(-30, 1.2, 2))
	await _shot("23_dehesa_mision.png", Vector3(55, 6, 158), Vector3(78, 1.2, 176))
	print("FLOW SHOTS")
	get_tree().quit()


func _shot(file_name: String, at: Vector3, focus: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.global_position = at
	cam.look_at(focus, Vector3.UP)
	cam.current = true
	for _i in 4:
		await get_tree().process_frame
		RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		var path := ProjectSettings.globalize_path(OUT).path_join(file_name)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		image.save_png(path)
		print("SHOT ", path)
	cam.queue_free()
