extends Node
## Capturas de la fase de personajes: testigo de noche y servicios atendiendo.
## Uso: godot --path . res://tools/capture_fase2.tscn -- <carpeta> <preset>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	add_child((load("res://scenes/main/city.tscn") as PackedScene).instantiate())
	await _frames(2)
	GraphicsSettings.apply_preset(args[1])
	GameClock.frozen = true
	GameClock.set_hour(22.5)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var response := get_tree().get_first_node_in_group("response")
	var victim: Node3D
	var woman: Node3D
	for node in get_tree().get_nodes_in_group("npc"):
		if node.has_method("witness_scream"):
			if (node.call("rig") as NpcRealistic).woman and woman == null:
				woman = node
			elif victim == null:
				victim = node
	player.global_position = Vector3(-24, 0.2, 14.4)
	victim.global_position = Vector3(-21.5, 0.2, 14.6)
	woman.global_position = Vector3(-17.5, 0.2, 14.2)
	await get_tree().physics_frame
	victim.call("hurt", 500.0, player.global_position)
	await _frames(45)
	await _shot(args[0], "testigo")
	response.call("_disembark", ["medic", "medic"], victim.global_position + Vector3(1.2, 0, 1), Vector3(20, 0, 14), victim.global_position)
	response.call("_disembark", ["driver"], victim.global_position + Vector3(3, 0, -1), Vector3(20, 0, 14), victim.global_position)
	var view := Camera3D.new()
	view.fov = 46
	add_child(view)
	view.global_position = victim.global_position + Vector3(-3.6, 1.9, 2.6)
	view.look_at(victim.global_position + Vector3(0.6, 0.6, 0))
	await _frames(110)
	view.make_current()
	await _shot(args[0], "servicios")
	get_tree().quit()


func _shot(out: String, title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(title + ".png"))


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame
