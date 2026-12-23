extends Node
## Capturas de HILO, los textos con fondo y el coche pedido.
## Uso: godot --path . res://tools/capture_fase13.tscn -- <carpeta> <preset>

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
	GameClock.set_hour(10.5)
	while not town.map.ready:
		await get_tree().physics_frame
	player.global_position = Vector3(-52, 0.3, 30)
	player.set("yaw", PI + 0.5)
	Needs.hunger = 20.0
	print(Director.ask("que haya una fiesta y dame un coche"))
	await _shot("fiesta", 70)
	for node in get_tree().get_nodes_in_group("vehicle"):
		if node.get("role") == "gift":
			var car := node as Node3D
			player.global_position = car.global_position + car.global_basis.z * 5.0 + car.global_basis.x * 2.0
			player.set("yaw", car.rotation.y)
	await _shot("coche", 30)
	for node in city.find_children("*", "", true, false):
		if node.get_script() != null and str(node.get_script().resource_path).ends_with("director_panel.gd"):
			node.call("open")
	await _shot("panel", 6)
	get_tree().quit()


func _shot(title: String, frames: int) -> void:
	for _i in frames + 1:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, title])
	print("captura ", title)
