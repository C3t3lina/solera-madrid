extends Node
## Capturas de los árboles, un aviso del guardia y un golpe de noche.
## Uso: godot --path . res://tools/capture_fase16.tscn -- <carpeta> <preset>

var folder := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	add_child(city)
	await get_tree().process_frame
	GraphicsSettings.apply_preset(args[1])
	var town := city.get_node("Neighbors") as Neighbors
	while not town.map.ready:
		await get_tree().physics_frame
	var player := get_tree().get_first_node_in_group("player") as Node3D
	GameFlow.story.begin_free()
	GameFlow.career.start("guardia")
	GameClock.set_hour(10.5)
	player.global_position = Vector3(-66, 0.3, 13.6)
	player.set("yaw", -PI * 0.5)
	await _shot("1_avenida", 12)
	player.global_position = Vector3(-10, 0.3, -104)
	player.set("yaw", 0.4)
	await _shot("2_parque", 8)
	player.global_position = Vector3(-40, 0.3, 36)
	(city.get_node("Duty") as Duty).send(1, "perdido")
	await _shot("3_aviso", 6)
	GameFlow.career.start("caco")
	GameClock.set_hour(23.0)
	player.global_position = Heist.door("bar") + Vector3(-1.5, 0.1, 1.5)
	player.set("yaw", 0.0)
	await _shot("4_golpe", 6)
	get_tree().quit()


func _shot(title: String, frames: int) -> void:
	for _i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
