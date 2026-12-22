extends Node3D
## Lámina del reparto y de la fauna. Uso: godot --path . res://tools/cast_sheet.tscn -- <carpeta>

func _ready() -> void:
	Engine.set_meta("solera_capture", true)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.4, 0.43, 0.48)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 25, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	add_child(ground)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var models: Array = GameData.character_models.models
	for i in models.size():
		var body := Humanoid.build({"model": str(models[i].id)}, 1.65 if str(models[i].presents) == "woman" else 1.77) as NpcRealistic
		body.position = Vector3(float(i % 10) * 0.95 - 4.3, 0, -3.2 if i < 10 else 0.0)
		body.scale = Vector3.ONE
		add_child(body)
		body.pose_at(0.0, float(i) * 0.31)
	await _shot("reparto", Vector3(0, 2.5, 7.4), Vector3(0, 0.95, -1.4), 50.0)
	await _shot("caras", Vector3(-1.9, 1.75, 2.6), Vector3(-1.9, 1.35, 0), 58.0)
	var faces := ["rb_female_adult_07", "rb_male_adult_05", "valid_hispanic_f_1", "valid_hispanic_m_1"]
	for i in faces.size():
		for k in 4:
			var head := Humanoid.build({"model": str(faces[i])}, 1.7) as NpcRealistic
			head.position = Vector3(40.0 + float(i) * 2.4 + float(k) * 0.55, 0, 0)
			add_child(head)
			head.pose_at(0.0, 0.2)
			if k > 0:
				head.set_expression(["", "scream", "kiss", "blink"][k], 1.0)
	await _shot("expresiones", Vector3(44.4, 1.62, 5.4), Vector3(44.4, 1.56, 0), 52.0)
	for species: String in ["gorrion", "perro_beagle", "perro_pastor"]:
		for state: int in [Animal.State.IDLE, Animal.State.FORAGE, Animal.State.WALK, Animal.State.FLEE]:
			var animal := Animal.new()
			animal.species = species
			animal.position = Vector3(20, 0, 0)
			add_child(animal)
			animal.set_physics_process(false)
			animal._enter(state)
			# El reproductor necesita un fotograma para montar sus pistas.
			animal._player_anim.play(str(animal._data.clips[Animal.State.keys()[state]]), 0.0)
			await get_tree().process_frame
			await get_tree().process_frame
			animal._player_anim.seek(fposmod(0.3 if state != Animal.State.FORAGE else 0.6, animal._player_anim.current_animation_length), true)
			animal._player_anim.pause()
			var column := float(state)
			if species == "gorrion":
				animal.position = Vector3(19.4 + column * 0.32, 0, 8.4)
				animal.rotation.y = 0.9
			else:
				animal.position = Vector3(18.0 + column * 1.25, 0, -0.4 if species == "perro_beagle" else -2.0)
				animal.rotation.y = 1.2
	await _shot("fauna", Vector3(19.9, 1.1, 2.6), Vector3(19.9, 0.25, -1.0), 62.0)
	await _shot("gorrion", Vector3(19.9, 0.3, 9.1), Vector3(19.9, 0.08, 8.4), 62.0)
	get_tree().quit()


func _shot(title: String, at: Vector3, look: Vector3, fov: float) -> void:
	var camera := Camera3D.new()
	camera.fov = fov
	add_child(camera)
	camera.position = at
	camera.look_at(look)
	camera.current = true
	for _i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(title + ".png"))
