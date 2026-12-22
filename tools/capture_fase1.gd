extends Node
## Capturas de la fase visual: día, tarde larga, noche e HILO. No forma parte del juego.
## Uso: godot --path . res://tools/capture_fase1.tscn -- <carpeta> <preset> [plano]

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://capturas"
	var preset: String = args[1] if args.size() > 1 else "alto"
	var only: String = args[2] if args.size() > 2 else ""
	DirAccess.make_dir_recursive_absolute(out)
	Engine.set_meta("solera_capture", true)
	# Sin esto la captura pisaría los ajustes gráficos del jugador.
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	add_child((load("res://scenes/main/city.tscn") as PackedScene).instantiate())
	await _frames(2)
	GraphicsSettings.apply_preset(preset)
	GameClock.frozen = true
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(-24.0, 0.2, 14.4)
	player.set("yaw", -PI * 0.5 + 0.25)
	player.set("pitch", -0.12)
	player.call("_update_camera")
	if only == "" or only == "dia":
		await _shot(out, "dia", 13.0)
	if only == "" or only == "tarde":
		await _shot(out, "tarde", 17.0)
	if only == "" or only == "noche":
		await _shot(out, "noche", 22.5)
	if only == "" or only == "hilo":
		player.global_position = Vector3(-41.0, 0.2, 14.2)
		player.set("yaw", PI * 0.5 - 0.25)
		player.call("_update_camera")
		Wanted.set_level(2)
		Hilo.open = true
		Hilo.refresh_aim(player)
		await _shot(out, "hilo", 22.5)
	print("CAPTURAS ", out, " apunta=", Hilo.aim_kind)
	get_tree().quit()


func _shot(out: String, title: String, hour: float) -> void:
	GameClock.set_hour(hour)
	await _frames(14)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(title + ".png"))


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame
