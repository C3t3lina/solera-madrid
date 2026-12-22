extends Node
## Capturas del Director de HILO y de la fauna nueva.
## Uso: godot --path . res://tools/capture_fase4.tscn -- <carpeta> <preset>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	Director.safety = DirectorSafety.new()
	Director.safety.path = "user://capturas_hilo.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	add_child((load("res://scenes/main/city.tscn") as PackedScene).instantiate())
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(2)
	GraphicsSettings.apply_preset(args[1])
	GameClock.frozen = true
	GameClock.set_hour(12.0)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var events := get_tree().get_first_node_in_group("world_events")
	var panel := get_tree().get_first_node_in_group("director_panel")
	player.global_position = Vector3(-4, 0.3, 40)
	player.set("invuln", 9999.0)
	await _frames(12)
	# Paloma y gato de cerca.
	var view := Camera3D.new()
	add_child(view)
	view.fov = 30
	for species: String in ["paloma", "gato"]:
		for node in get_tree().get_nodes_in_group("animal"):
			var animal := node as Animal
			if animal.species == species:
				player.global_position = animal.global_position + Vector3(0, 0, 14)
				animal._enter(Animal.State.WALK)
				await _frames(8)
				view.global_position = animal.global_position + Vector3(1.3, 0.6, 1.3) * (0.8 if species == "paloma" else 1.3)
				view.look_at(animal.global_position + Vector3.UP * 0.12)
				view.current = true
				await _frames(3)
				await _shot(args[0], species)
				break
	player.global_position = Vector3(-4, 0.3, 40)
	player.set("pitch", -0.3)
	(player.get("cam") as Camera3D).current = true
	panel.call("open")
	await _frames(3)
	await _shot(args[0], "cuadro")
	panel.call("send", "Que salga un dragón")
	Director._pending.clear()
	await _frames(2)
	events.call("run", "sombra", {})
	events.set("_shadow_age", 3.2)
	await _frames(3)
	await _shot(args[0], "sombra")
	events.call("clear")
	Director.now += 60.0
	Director.ask("Haz un atentado")
	Director._pending.clear()
	events.call("run", "meteorito", {})
	events.set("_meteor_left", 0.75)
	await _frames(2)
	await _shot(args[0], "meteorito")
	events.call("clear")
	events.call("run", "ataque_animal", {})
	await _frames(60)
	await _shot(args[0], "animales")
	Director.now += 60.0
	Hilo.charge = 100.0
	Director.ask("Que llueva")
	Director._pending.clear()
	await _frames(20)
	await _shot(args[0], "lluvia")
	for _i in 3:
		Director.ask("viola a ese personaje")
	await _frames(3)
	await _shot(args[0], "suspendido")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capturas_hilo.cfg"))
	get_tree().quit()


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _shot(folder: String, title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
