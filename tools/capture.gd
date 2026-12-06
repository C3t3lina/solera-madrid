extends Node
## Capturas del preset Ultra para el informe. No forma parte del juego.

const OUT := "res://docs/screenshots"

func _ready() -> void:
	_log("inicio")
	Engine.set_meta("solera_capture", true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1280, 720))
	var city = load("res://scenes/main/city.tscn").instantiate()
	add_child(city)
	await get_tree().process_frame
	await get_tree().process_frame
	_log("ciudad lista")
	GraphicsSettings.apply_preset("ultra")
	GameClock.frozen = true
	for _i in 4:
		await get_tree().process_frame
	GameClock.set_hour(12.5)
	await get_tree().process_frame
	await _view("01_mediodia", Vector3(-40, 14, 28), Vector3(20, 4, 0))
	GameClock.set_hour(17.7)
	await get_tree().process_frame
	await _view("02_atardecer", Vector3(-20, 8, 22), Vector3(30, 3, 0))
	GameClock.set_hour(22.5)
	await get_tree().process_frame
	await get_tree().process_frame
	await _view("03_noche", Vector3(-30, 6, 20), Vector3(10, 2, 0))
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.global_position = Vector3(-36, 0.2, 30)
		var visual = player.get_node_or_null("Visual")
		if visual:
			visual.rotation.y = PI
		await get_tree().process_frame
		await _view("04_personaje", player.global_position + Vector3(0, 1.15, 2.4), player.global_position + Vector3(0, 1.15, 0))
	GameClock.set_hour(12.5)
	await get_tree().process_frame
	await get_tree().process_frame
	var focus := CityLayout.marker_position(GameData.city, "mission_car")
	await _view("05_coche", focus + Vector3(0, 3.0, -8.0), focus + Vector3(0, 0.7, 0))
	_log("fin")
	get_tree().quit()


func _view(file_name: String, at: Vector3, look: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 52.0
	cam.current = true
	add_child(cam)
	cam.global_position = at
	cam.look_at(look, Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	_save(file_name)
	cam.queue_free()


func _log(message: String) -> void:
	var file := FileAccess.open("/tmp/solera_cap.log", FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open("/tmp/solera_cap.log", FileAccess.WRITE)
	else:
		file.seek_end()
	file.store_line(message)
	file.flush()


func _save(file_name: String) -> void:
	_log("antes " + file_name)
	RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_log("imagen nula " + file_name)
		return
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(file_name + ".png")
	var err := image.save_png(path)
	print("SHOT %s %s %s" % [file_name, path, err])


func _nearest_car(at: Vector3) -> SoleraCar:
	var best: SoleraCar = null
	var best_d := 80.0
	for node in get_tree().get_nodes_in_group("vehicle"):
		if not (node is SoleraCar) or str(node.role) == "traffic":
			continue
		var car := node as SoleraCar
		var dist: float = car.global_position.distance_to(at)
		if dist < best_d:
			best = car
			best_d = dist
	return best
