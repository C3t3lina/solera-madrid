extends Node3D
## La moto de cerca, sola y con conductor. Uso: godot --path . res://tools/capture_moto.tscn -- <carpeta>


func _ready() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.set_meta("solera_capture", true)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = Sky.new()
	world.environment.sky.sky_material = ProceduralSkyMaterial.new()
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.scale = Vector3.ONE * 20.0
	floor_body.add_child(plane)
	add_child(floor_body)
	var moto := (load("res://scenes/vehicles/moto.tscn") as PackedScene).instantiate() as SoleraMoto
	moto.position = Vector3(0, 0.2, 0)
	moto.paint = Color(0.55, 0.05, 0.04)
	add_child(moto)
	var camera := Camera3D.new()
	camera.fov = 38.0
	add_child(camera)
	for _i in 90:
		await get_tree().physics_frame
	await _shot(camera, Vector3(2.7, 1.3, -1.9), folder + "/moto_1.png")
	await _shot(camera, Vector3(-2.4, 1.0, 2.1), folder + "/moto_2.png")
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.position = Vector3(1.0, 0.1, 0)
	add_child(player)
	moto.enter(player)
	player.visible = false
	for _i in 30:
		await get_tree().process_frame
	await _shot(camera, Vector3(3.3, 1.5, -2.0), folder + "/moto_3.png")
	await _shot(camera, Vector3(-3.0, 1.6, 2.6), folder + "/moto_4.png")
	await _shot(camera, Vector3(0.2, 1.5, -4.0), folder + "/moto_5.png")
	camera.fov = 18.0
	await _shot(camera, Vector3(2.4, 1.9, -2.4), folder + "/moto_6.png")
	# Coches golpeados, con humo.
	moto.queue_free()
	player.queue_free()
	camera.fov = 40.0
	for i in 2:
		var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
		car.position = Vector3(i * 3.4 - 1.7, 0.5, 0)
		car.model_id = "taxi" if i == 0 else "oficial_regional"
		car.paint = Color(0.1, 0.2, 0.45)
		add_child(car)
		for _i in 60:
			await get_tree().physics_frame
		if i == 1:
			car.take_hit(Vector3(-0.45, 0.65, -2.1), 9.0)
			car.take_hit(Vector3(-0.95, 0.7, 0.3), 6.0)
			car.take_hit(Vector3(0.5, 0.6, -2.1), 5.0)
			car.hull = 18.0
			car._shed_smoke()
	for _i in 60:
		await get_tree().process_frame
	await _shot(camera, Vector3(-3.4, 1.9, -6.4), folder + "/golpes_1.png")
	await _shot(camera, Vector3(-1.4, 1.5, -5.0), folder + "/golpes_2.png")
	get_tree().quit()


func _shot(camera: Camera3D, from: Vector3, path: String) -> void:
	camera.look_at_from_position(from, Vector3(0, 0.75, 0))
	camera.make_current()
	for _i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
