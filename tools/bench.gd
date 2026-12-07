extends Node
## FPS aproximados en esta VM (lavapipe). No es un Mac.

func _ready() -> void:
	_line("arranque")
	Engine.set_meta("solera_capture", true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1280, 720))
	var city = load("res://scenes/main/city.tscn").instantiate()
	add_child(city)
	await get_tree().process_frame
	await get_tree().process_frame
	_line("CIUDAD")
	GameClock.frozen = true
	GameClock.set_hour(12.5)
	for preset in ["bajo", "medio", "alto", "ultra"]:
		GraphicsSettings.apply_preset(preset)
		_line("PRESET " + preset)
		for _i in 8:
			await get_tree().process_frame
		var total := 0.0
		var frames := 12
		for _j in frames:
			var t := Time.get_ticks_msec()
			await get_tree().process_frame
			var dt := maxf(1.0, float(Time.get_ticks_msec() - t))
			total += 1000.0 / dt
			_line("FRAME %s %d" % [preset, int(dt)])
		_line("FPS %s %.2f" % [preset, total / float(frames)])
	get_tree().quit()


func _line(text: String) -> void:
	print(text)
	var file := FileAccess.open("/tmp/solera_fps_live.txt", FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open("/tmp/solera_fps_live.txt", FileAccess.WRITE)
	else:
		file.seek_end()
	file.store_line(text)
	file.flush()
