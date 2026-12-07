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
	GraphicsSettings.apply_preset("alto")
	GameClock.frozen = true
	GameClock.set_hour(19.2)
	var show: SoleraCar = null
	for node in get_tree().get_nodes_in_group("vehicle"):
		if node is SoleraCar and str(node.role) != "traffic":
			show = node
			break
	if show:
		show.sleeping = true
		show.linear_velocity = Vector3.ZERO
		show.global_position = Vector3(-18, 0.7, 2.2)
		show.rotation = Vector3(0, 0.35, 0)
		show._set_brake_lights(true)
	for _i in 8:
		await get_tree().process_frame
		RenderingServer.force_draw()
	var cam := Camera3D.new()
	cam.fov = 42
	add_child(cam)
	cam.global_position = Vector3(-12.5, 1.7, 8.4)
	cam.look_at(Vector3(-18, 0.9, 2.2), Vector3.UP)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		var path := ProjectSettings.globalize_path(OUT).path_join("24_frenos.png")
		image.save_png(path)
		print("SHOT ", path)
	print("DRIVE SHOTS")
	get_tree().quit()
