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
	for _j in 10:
		await get_tree().process_frame
	await _view("01_mediodia", Vector3(-40, 14, 28), Vector3(20, 4, 0))
	GameClock.set_hour(17.7)
	await get_tree().process_frame
	await _view("02_atardecer", Vector3(-20, 8, 22), Vector3(30, 3, 0))
	GameClock.set_hour(22.5)
	await get_tree().process_frame
	await get_tree().process_frame
	await _view("03_noche", Vector3(-30, 6, 20), Vector3(10, 2, 0))
	GameClock.set_hour(12.5)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.global_position = Vector3(-36, 0.2, 14.6)
		var visual = player.get_node_or_null("Visual")
		if visual:
			visual.rotation.y = PI
			visual.set_meta("phase", 0.48)
			visual.set_meta("last_ms", Time.get_ticks_msec())
			Humanoid.play_locomotion(visual, 2.4, false)
		await get_tree().process_frame
		await get_tree().process_frame
		await _view("04_personaje", player.global_position + Vector3(0, 1.35, 2.8), player.global_position + Vector3(0, 1.15, 0), 38.0)
	await _view("06_calle", Vector3(-18, 1.7, 14.8), Vector3(24, 2.2, 8.0), 58.0)
	await get_tree().process_frame
	var show := _parked_car()
	if show != null:
		show.sleeping = true
		show.linear_velocity = Vector3.ZERO
		show.angular_velocity = Vector3.ZERO
		show.global_position = Vector3(-20, 0.75, 0)
		show.rotation = Vector3(0, -PI * 0.5, 0)
		await get_tree().physics_frame
		await get_tree().process_frame
		_log("coche %s" % show.global_position)
		await _view("05_coche", Vector3(-13.5, 1.65, -6.4), Vector3(-20, 0.85, 0), 34.0)
	Hilo.open = true
	Hilo.charge = 72.0
	Hilo.aim_kind = "cruce"
	Hilo.aim_label = "Cruce"
	Hilo.status_line = "Cruce forzado"
	await get_tree().process_frame
	await _view("07_hilo", Vector3(-22, 1.7, 6.4), Vector3(-30, 2.4, 10.8), 46.0)
	_log("fin")
	get_tree().quit()


func _parked_car() -> SoleraCar:
	var fallback: SoleraCar = null
	for node in get_tree().get_nodes_in_group("vehicle"):
		if not (node is SoleraCar):
			continue
		var car := node as SoleraCar
		if str(car.role) == "traffic":
			continue
		if fallback == null:
			fallback = car
		if str(car.role) == "parked":
			return car
	return fallback


func _view(file_name: String, at: Vector3, look: Vector3, fov: float = 52.0) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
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
