extends Node
## Capturas de los bandos: elegir, uniforme, decisión y consecuencia.
## Uso: godot --path . res://tools/capture_fase15.tscn -- <carpeta> <preset>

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
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	GameFlow.story.begin_free()
	GameClock.set_hour(11.0)
	player.global_position = Vector3(-52, 0.3, 30)
	player.set("yaw", PI + 0.5)
	var order: Array = Career.rules().order
	box.ask(str(Career.rules().question), order.map(func(id: String) -> String: return str(Career.rules().roles[id].say)), func(_i: int) -> void: pass)
	await _shot("1_elegir", 40)
	box._finish()
	GameFlow.career.start("guardia")
	await _shot("2_guardia", 40)
	GameFlow.career.open(GameFlow.career.dilemma("pan"), town.residents[2])
	await _shot("3_decision", 40)
	box.choose(1)
	box._finish()
	GameFlow.career._come_due(GameFlow.career.pending.pop_front())
	await _shot("4_consecuencia", 40)
	box._finish()
	GameFlow.career.start("caco")
	var one := town.residents[4]
	one.body.global_position = player.global_position + Vector3(0.9, 0, 0.9)
	await _shot("5_caco", 6)
	get_tree().quit()


func _shot(title: String, frames: int) -> void:
	for _i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
