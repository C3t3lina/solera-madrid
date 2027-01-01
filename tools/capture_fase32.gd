extends Node
## La sociedad en pantalla. Uso: godot --path . res://tools/capture_fase32.tscn -- <carpeta> <preset> <panel,juicio>


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	add_child(city)
	RenderingServer.render_loop_enabled = false
	await get_tree().process_frame
	GraphicsSettings.apply_preset(args[1])
	GameFlow.story.begin_free()
	GameClock.set_hour(11.0)
	GameClock.frozen = true
	Weather.force(0.0)
	var town := city.get_node("Neighbors") as Neighbors
	var society := city.get_node("Society") as Society
	for _i in 300:
		await get_tree().physics_frame
		if town.map.ready:
			break
	# Unos días de vida para que haya algo que contar.
	for _day in 14:
		society.advance(24)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for id: String in args[2].split(","):
		for layer in find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = layer is SocietyPanel or layer is DialogBox
		if id == "panel":
			var panel := city.find_children("*", "SocietyPanel", true, false)[0] as SocietyPanel
			panel._panel.visible = true
			panel._wait = 0.0
		else:
			(city.find_children("*", "SocietyPanel", true, false)[0] as SocietyPanel)._panel.visible = false
			society.court.charge("agresion", [society.seat[2], society.seat[5], society.seat[8]], society.seat[11])
			society.add_regard(society.seat[5], 40.0)
			society.add_regard(society.seat[2], -30.0)
			Economy.credit(300, "prueba")
			society.court.pending = true
		for _i in 40:
			await get_tree().physics_frame
		# El texto del juez se escribe letra a letra: hay que dejarle acabar.
		for _i in 400 if id == "juicio" else 0:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], id])
		RenderingServer.render_loop_enabled = false
		print("captura ", id, " ", player.global_position)
	get_tree().quit()
