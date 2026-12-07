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
	GameClock.set_hour(12.2)
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.set_physics_process(false)
		player.global_position = Vector3(-112, 0.4, 154)
	for _i in 6:
		await get_tree().process_frame
	await _shot("20_casco.png", Vector3(-128, 8, 168), Vector3(-112, 2, 150))
	if player:
		player.global_position = Vector3(70, 0.4, 165)
	await get_tree().process_frame
	await _shot("21_dehesa.png", Vector3(30, 10, 150), Vector3(80, 2, 170))
	print("BARRIO SHOTS")
	get_tree().quit()


func _shot(file_name: String, at: Vector3, focus: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 52
	add_child(cam)
	cam.global_position = at
	cam.look_at(focus, Vector3.UP)
	cam.current = true
	for _i in 6:
		await get_tree().process_frame
		RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		var path := ProjectSettings.globalize_path(OUT).path_join(file_name)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		image.save_png(path)
		print("SHOT ", path)
	cam.queue_free()
