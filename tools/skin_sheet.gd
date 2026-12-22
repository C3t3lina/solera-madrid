extends Node3D
## Compara piel estándar (izquierda) y skin_realistic (derecha) bajo una farola ámbar.
## Uso: godot --path . res://tools/skin_sheet.tscn -- <archivo.png>

func _ready() -> void:
	Engine.set_meta("solera_capture", true)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = VisualStyle.color("night")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.52, 0.8)
	env.environment.ambient_light_energy = 0.12
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	for x: float in [-1.0, 1.0]:
		for i in 2:
			var body := Humanoid.build({"outfit": ["women_casual", "men_casual"][i]}, 1.75) as NpcRealistic
			body.position = Vector3(x * 0.85 + (float(i) - 0.5) * 0.62, 0, 0)
			body.rotation.y = -0.35
			add_child(body)
			body.pose_at(0.0, 0.4)
			if x < 0.0:
				body._show_skin(false)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x * 0.85 + 1.3, 2.9, 1.1)
		lamp.light_color = VisualStyle.color("lamp")
		lamp.light_energy = 3.2
		lamp.omni_range = 4.0
		add_child(lamp)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.6, 2.7)
	camera.fov = 34
	add_child(camera)
	camera.look_at(Vector3(0, 1.5, 0))
	camera.current = true
	DisplayServer.window_set_size(Vector2i(1600, 700))
	for _i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
