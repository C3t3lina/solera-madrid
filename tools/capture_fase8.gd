extends Node
## Capturas de la portada, el comienzo y las conversaciones.
## Uso: godot --path . res://tools/capture_fase8.tscn -- <carpeta> <preset>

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
	var cover := TitleScreen.new()
	city.add_child(cover)
	await _shot("portada", 12)
	cover.new_game()
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	await _shot("comienzo", 30)
	while box._mode == "dark":
		box._guard = 0.0
		box.advance()
		await get_tree().process_frame
	await _shot("pregunta", 40)
	box._guard = 0.0
	box.choose(2)
	for _i in 60:
		box._guard = 0.0
		box.advance()
		await get_tree().process_frame
	await _shot("casa", 40)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	GameFlow.story.note("lavarse")
	for scene: Array in [["bar", "camarera_bar", Vector3(-21.9, 0.3, -10.9), 0.0], ["musico", "musico_plaza", Vector3(-34.5, 0.3, 46.6), 0.0]]:
		if scene[0] == "musico":
			GameFlow.story.chapter = 1
			GameFlow.story._new_day()
			GameClock.set_hour(16.9)
		player.global_position = scene[2]
		player.set("yaw", scene[3] + 0.45)
		for node in get_tree().get_nodes_in_group("politician"):
			if str(node.get("character_id")) == scene[1]:
				node.call("talk")
		await _shot(scene[0], 50)
		box._finish()
	player.global_position = Vector3(-24, 0.3, -15.0)
	player.set("yaw", 2.7)
	GameClock.set_hour(9.5)
	await _shot("calle", 40)
	get_tree().quit()


func _shot(title: String, frames: int) -> void:
	for _i in frames + 1:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
