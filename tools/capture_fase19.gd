extends Node
## Motos en la ciudad y patrullas. Uso: godot --path . res://tools/capture_fase19.tscn -- <carpeta> <preset> [vista]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	add_child(city)
	await get_tree().process_frame
	GraphicsSettings.apply_preset(args[1])
	GameFlow.story.begin_free()
	GameClock.frozen = true
	for layer in find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 52.0
	add_child(camera)
	RenderingServer.render_loop_enabled = false
	for _i in 60:
		await get_tree().physics_frame
	var only := args[2] if args.size() > 2 else ""
	if only in ["", "1"]:
		GameClock.set_hour(18.0)
		await _shot(camera, Vector3(-36.2, 1.7, 9.0), Vector3(-41, 0.7, 12.4), args[0] + "/1_aparcadas.png")
	var moto := (load("res://scenes/vehicles/moto.tscn") as PackedScene).instantiate() as SoleraMoto
	moto.position = Vector3(-62, 0.4, 3)
	moto.rotation.y = -PI * 0.5
	moto.paint = Color(0.5, 0.05, 0.04)
	city.add_child(moto)
	var player := get_tree().get_first_node_in_group("player")
	player.global_position = moto.position
	player._enter_car(moto)
	Input.action_press("move_forward")
	for _i in 100:
		await get_tree().physics_frame
	Input.action_press("move_right")
	for _i in 22:
		await get_tree().physics_frame
	get_tree().paused = true
	if only in ["", "2"]:
		GameClock.set_hour(18.0)
		var at := moto.global_position
		await _shot(camera, at + moto.global_basis * Vector3(2.6, 1.1, -4.2), at + Vector3.UP * 0.8, args[0] + "/2_en_marcha.png")
	if only in ["", "3"]:
		GameClock.set_hour(22.0)
		Weather.force(1.0)
		for i in 2:
			var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
			car.role = "police"
			car.model_id = "guardia"
			car.on_call = true
			city.add_child(car)
			car.global_transform = Transform3D(Basis(Vector3.UP, moto.rotation.y), moto.global_position + moto.global_basis * Vector3(-1.5 + i * 3.4, 0.05, 9.0 + i * 4.5))
			car.skin.set_shader_parameter("headlight", 1.0)
		var at := moto.global_position
		await _shot(camera, at + moto.global_basis * Vector3(-2.4, 1.2, -4.6), at + moto.global_basis * Vector3(0.6, 0.8, 2.0), args[0] + "/3_persecucion.png")
	get_tree().quit()


func _shot(camera: Camera3D, from: Vector3, to: Vector3, path: String) -> void:
	camera.look_at_from_position(from, to)
	camera.make_current()
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = true
	for _i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
	print("captura ", path)
