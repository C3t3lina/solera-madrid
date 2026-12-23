extends Node
## Capturas del peligro en la vida libre.
## Uso: godot --path . res://tools/capture_fase10.tscn -- <carpeta> <preset>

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
	var threat := city.get_node("Threat") as Threat
	var town := city.get_node("Neighbors") as Neighbors
	var player := get_tree().get_first_node_in_group("player") as Node3D
	GameFlow.story.begin_free()
	GameClock.set_hour(16.6)
	while not town.map.ready:
		await get_tree().physics_frame
	threat.set_process(false)
	player.global_position = Vector3(-52, 0.3, 30)
	player.set("yaw", PI)
	for _i in 6:
		threat._relief = 0.0
		threat._keep_guards(1.0)
	threat.start()
	for i in 2:
		threat.plotters[i].global_position = Vector3(-54.6 + i * 1.3, 0.2, 35.5)
		threat.plotters[i].walk_to(threat.plotters[i].global_position)
	threat._left = 0.0
	threat._meeting()
	threat._left = 0.0
	threat._meeting()
	await _shot("conversacion", 20)
	while threat.phase == "reunion":
		threat._left = 0.0
		threat._meeting()
	threat.call_guard()
	await _shot("aviso", 40)
	(get_tree().get_first_node_in_group("dialog_box") as DialogBox)._finish()
	for i in threat.guards.size():
		threat.guards[i].global_position = Vector3(-62 + i * 2.4, 0.2, 47.0 + (i % 2) * 2.0)
	threat._attack("")
	threat._battle()
	player.set("invuln", 999.0)
	await _shot("ataque", 26)
	get_tree().quit()


func _shot(title: String, frames: int) -> void:
	for _i in frames + 1:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
