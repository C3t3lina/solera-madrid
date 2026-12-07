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
	GameClock.set_hour(11.5)
	var player := get_tree().get_first_node_in_group("player")
	var norte := CityLayout.marker_position(GameData.city, "olivar_norte")
	if player:
		player.set_physics_process(false)
		player.global_position = norte + Vector3(6, 0, 8)
	MissionManager.start("olivar_norte")
	for _i in 8:
		await get_tree().process_frame
		RenderingServer.force_draw()
	var cam := Camera3D.new()
	cam.fov = 52
	add_child(cam)
	cam.global_position = norte + Vector3(14, 7, 16)
	cam.look_at(norte + Vector3(0, 1.2, 0), Vector3.UP)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	RenderingServer.force_draw()
	var image: Image = get_viewport().get_texture().get_image()
	if image:
		var path := ProjectSettings.globalize_path(OUT).path_join("25_olivar.png")
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		image.save_png(path)
		print("SHOT ", path)
	print("OLIVAR SHOTS")
	get_tree().quit()
