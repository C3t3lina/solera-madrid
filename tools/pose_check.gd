extends Node

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.72, 0.75)
	e.ambient_light_energy = 1.1
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.4
	add_child(sun)
	var ground := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(8, 0.1, 8)
	ground.mesh = box
	ground.position = Vector3(0, -0.05, 0)
	add_child(ground)
	var visual := Humanoid.build({"outfit": "men_casual2"}, 1.76)
	if visual == null:
		print("NO VISUAL")
		get_tree().quit()
		return
	add_child(visual)
	visual.position = Vector3(0, 0, 0)
	await get_tree().process_frame
	visual.set_meta("phase", 0.05)
	visual.set_meta("last_ms", Time.get_ticks_msec())
	Humanoid.play_locomotion(visual, 0.0, false)
	await get_tree().process_frame
	await _shot("/tmp/pose_idle.png", Vector3(2.4, 1.15, 1.6), Vector3(0, 1.0, 0))
	visual.set_meta("phase", 0.42)
	visual.set_meta("last_ms", Time.get_ticks_msec())
	Humanoid.play_locomotion(visual, 2.2, false)
	await get_tree().process_frame
	await _shot("/tmp/pose_walk.png", Vector3(2.4, 1.15, 1.6), Vector3(0, 1.0, 0))
	visual.set_meta("phase", 0.2)
	Humanoid.play_locomotion(visual, 6.5, true)
	await get_tree().process_frame
	await _shot("/tmp/pose_sprint.png", Vector3(2.4, 1.15, 1.6), Vector3(0, 1.0, 0))
	print("POSE OK")
	get_tree().quit()


func _shot(path: String, at: Vector3, look: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 38
	add_child(cam)
	cam.global_position = at
	cam.look_at(look, Vector3.UP)
	cam.current = true
	await get_tree().process_frame
	RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		image.save_png(path)
		print("SAVED ", path)
	cam.queue_free()
