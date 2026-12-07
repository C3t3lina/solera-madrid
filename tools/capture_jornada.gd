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
	Needs.owned = ["cama", "mesa", "lampara"]
	Needs.flat_locked = false
	Needs.arrears = 0
	Needs.hunger = 64.0
	Needs.energy = 48.0
	Needs.hygiene = 55.0
	Needs.mood = 70.0
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.global_position = Vector3(-70, 0.4, 40)
	for _i in 4:
		await get_tree().process_frame
	var home := CityLayout.marker_position(GameData.city, "piso")
	await _shot("12_piso.png", home + Vector3(2.15, 1.55, 0.15), home + Vector3(-1.3, 0.75, -0.2))
	var job := CityLayout.marker_position(GameData.city, "turno")
	await _shot("13_archivo.png", job + Vector3(4.5, 2.2, 3.5), job + Vector3(0, 1.0, 0))
	await _shot("14_metro.png", Vector3(-8, -6.15, 34.4), Vector3(28, -6.4, 34.0))
	print("JORNADA SHOTS")
	get_tree().quit()


func _shot(file_name: String, at: Vector3, focus: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 48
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
