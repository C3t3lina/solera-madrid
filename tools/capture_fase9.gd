extends Node
## Capturas de los vecinos con iniciativa.
## Uso: godot --path . res://tools/capture_fase9.tscn -- <carpeta> <preset>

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
	var player := get_tree().get_first_node_in_group("player") as Node3D
	GameFlow.story.begin_free()
	GameClock.set_hour(16.8)
	for _i in 45:
		await get_tree().physics_frame
		if town.map.ready:
			break
	town._greet_after = 999.0
	var spots := [Vector3(-33.2, 0.2, 33.5), Vector3(-30.6, 0.2, 32.0), Vector3(-35.5, 0.2, 31.6), Vector3(-28.8, 0.2, 34.6)]
	var acts := [["musica", Vector3(-33.4, 0.1, 47.0)], ["buscar", Vector3(-24, 0, 14)], ["comer", Vector3(-24.2, 0.1, -13.1)], ["fuente", Vector3(-30, 0.1, 34.6)]]
	for i in 4:
		var one := town.residents[i]
		one.body.global_position = spots[i]
		town.begin(one, {"act": acts[i][0], "score": 200.0, "at": acts[i][1], "with": town.residents[9].id})
	town.tell("discusion", town.residents[4], town.residents[5])
	town.tell("mediacion", town.residents[2], town.residents[4], town.residents[5])
	town.tell("rumor", town.residents[6], town.residents[7])
	town.tell("musica", town.residents[0])
	town.residents[3].opinion = 82.0
	town.residents[2].opinion = 20.0
	player.global_position = Vector3(-32.0, 0.3, 28.5)
	player.set("yaw", PI)
	await _shot("calle", 14)
	var panel := get_tree().get_nodes_in_group("hud").filter(func(node: Node) -> bool: return node is NeighborsPanel)[0] as NeighborsPanel
	panel._panel.visible = true
	await _shot("panel", 10)
	panel._panel.visible = false
	var asker := town.residents[8]
	asker.bonds[town.residents[9].id] = 8.0
	asker.body.global_position = player.global_position + Vector3(0.4, 0, 1.7)
	asker.plan = {"act": "pedir", "with": "", "stage": "estar", "left": 99.0, "age": 0.0, "score": 99.0}
	GameFlow.story.talk_to_stranger(asker.body)
	await _shot("favor", 60)
	get_tree().quit()


func _shot(title: String, frames: int) -> void:
	for _i in frames + 1:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
