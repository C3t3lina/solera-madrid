extends Node
## Capturas de la lluvia, el suelo mojado, los neones y la gente de cerca.
## Uso: godot --path . res://tools/capture_fase18.tscn -- <carpeta> <preset>

const VIEWS := [
	["1_noche_avenida", 22.0, 1.0, Vector3(-62, 1.9, 12.6), Vector3(-20, 3.4, 4.0)],
	["2_noche_cebra", 22.0, 1.0, Vector3(-42, 1.5, 3.0), Vector3(-20, 2.6, -13)],
	["3_noche_alta", 22.0, 1.0, Vector3(-70, 9.0, 4.0), Vector3(-10, 1.0, -2)],
	["4_dia_lluvia", 12.0, 1.0, Vector3(-62, 1.9, 12.6), Vector3(-20, 3.4, 4.0)],
	["5_dia_seco", 12.0, 0.0, Vector3(-62, 1.9, 12.6), Vector3(-20, 3.4, 4.0)],
	["6_noche_seca", 22.0, 0.0, Vector3(-62, 1.9, 12.6), Vector3(-20, 3.4, 4.0)],
	["8_banderola", 22.0, 1.0, Vector3.ZERO, Vector3.ZERO],
	["7_escaparates", 22.0, 1.0, Vector3(-44, 1.7, -8.5), Vector3(-26, 4.2, -17)],
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	add_child(city)
	await get_tree().process_frame
	GraphicsSettings.apply_preset(args[1])
	GameFlow.story.begin_free()
	GameClock.frozen = true
	for layer in find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 62.0
	add_child(camera)
	for view: Array in VIEWS:
		if args.size() > 2 and not str(view[0]).begins_with(args[2]):
			continue
		GameClock.set_hour(view[1])
		var weather := get_node_or_null("/root/Weather")
		if weather != null:
			weather.force(view[2])
		var from: Vector3 = view[3]
		var to: Vector3 = view[4]
		if from == Vector3.ZERO:
			# La banderola más cercana a la avenida, vista desde la acera.
			var blades := find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node.has_meta("banderola"))
			blades.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.length() < b.global_position.length())
			to = (blades[0] as Node3D).global_position + Vector3.UP
			from = to + (blades[0] as Node3D).global_basis * Vector3(4.5, -3.0, 2.2)
		camera.look_at_from_position(from, to)
		camera.make_current()
		var start := Time.get_ticks_msec()
		for _i in 4:
			start = Time.get_ticks_msec()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], view[0]])
		print("captura %s, último fotograma %d ms" % [view[0], Time.get_ticks_msec() - start])
	get_tree().quit()
