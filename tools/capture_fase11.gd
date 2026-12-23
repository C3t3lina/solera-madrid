extends Node
## Capturas de robos, detenciones y denuncias.
## Uso: godot --path . res://tools/capture_fase11.tscn -- <carpeta> <preset>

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
	var crimes := city.get_node("Crimes") as Crimes
	var town := city.get_node("Neighbors") as Neighbors
	var player := get_tree().get_first_node_in_group("player") as Node3D
	GameFlow.story.begin_free()
	GameClock.set_hour(16.4)
	while not town.map.ready:
		await get_tree().physics_frame
	(city.get_node("Threat") as Node).set_process(false)
	crimes.settle()
	crimes.set_process(false)
	player.set("invuln", 999.0)
	player.global_position = Vector3(-52, 0.3, 30)
	player.set("yaw", PI + 0.5)
	var thief := town.by_id(crimes.thieves[0])
	thief.body.global_position = Vector3(-53.0, 0.2, 31.4)
	crimes.start_theft(true)
	crimes._snatch(crimes.job.body, player)
	crimes._fight(crimes.job.body)
	crimes.set_process(false)
	await _shot("pelea", 20)
	var body: Combatant = crimes.job.body
	while str(crimes.job.stage) != "aturdido":
		body.hurt(8.0, player.global_position, true)
	await _shot("detener", 14)
	crimes.detain()
	crimes.clues.assign(crimes.facts(town.by_id(crimes.killer)).slice(0, 3))
	GameClock.set_hour(22.5)
	crimes._ask_who("asesinato", 0)
	await _shot("denuncia", 60)
	get_tree().quit()


func _shot(title: String, frames: int) -> void:
	for _i in frames + 1:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
