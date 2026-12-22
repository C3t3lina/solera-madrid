extends Node
## Capturas de edificios a pie de calle, de día y de noche.
## Uso: godot --path . res://tools/capture_fase6.tscn -- <carpeta> <preset> [vista,vista]

const VIEWS := {
	"plaza": [Vector3(-26, 1.9, 40), Vector3(-34, 7, -18), 12.0, 60.0],
	"avenida": [Vector3(-66, 1.8, -12.5), Vector3(20, 9, -19), 10.5, 62.0],
	"escaparate": [Vector3(-63, 1.7, -11.8), Vector3(-55, 3.4, -18), 11.0, 70.0],
	"ronda": [Vector3(-20, 1.8, 73), Vector3(-52, 7, 84), 15.5, 62.0],
	"casco": [Vector3(-116, 1.8, 146), Vector3(-101, 3.6, 128), 11.0, 66.0],
	"tejados": [Vector3(-104, 36, 62), Vector3(-60, 6, -40), 16.5, 55.0],
	"casco_alto": [Vector3(-86, 17, 172), Vector3(-130, 2, 138), 16.5, 55.0],
	"coches": [Vector3(-15.5, 1.9, 10.5), Vector3(-18.6, 0.8, 2.0), 12.5, 56.0],
	"autobus": [Vector3(-14.5, 1.9, -3.5), Vector3(-23, 1.5, 5.2), 12.5, 60.0],
	"noche": [Vector3(-66, 1.8, -12.5), Vector3(20, 9, -19), 22.0, 62.0],
}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var start := Time.get_ticks_msec()
	add_child((load("res://scenes/main/city.tscn") as PackedScene).instantiate())
	print("ciudad en ", Time.get_ticks_msec() - start, " ms")
	await get_tree().process_frame
	GraphicsSettings.apply_preset(args[1])
	GameClock.frozen = true
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = layer.name == "PostProcess"
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.set_physics_process(false)
	var view := Camera3D.new()
	add_child(view)
	var wanted: PackedStringArray = args[2].split(",") if args.size() > 2 else PackedStringArray(VIEWS.keys())
	for title in wanted:
		var data: Array = VIEWS[title]
		GameClock.set_hour(float(data[2]))
		view.position = data[0]
		view.look_at(data[1])
		view.fov = data[3]
		view.current = true
		player.global_position = Vector3(data[0].x, 0.3, data[0].z + 3.0)
		player.visible = false
		if title == "autobus":
			for node in get_tree().get_nodes_in_group("transit"):
				if node.get("kind") == "bus":
					(node as Node3D).global_position = Vector3(-24, 0.5, 5.2)
					(node as Node3D).rotation.y = -PI * 0.5
					node.set_physics_process(false)
		if title == "coches":
			var kinds := ["taxi", "sanitarios", "berlina", "guardia"]
			for i in 4:
				var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate()
				car.model_id = kinds[i]
				car.role = "police" if i == 3 else "parked"
				car.paint = Color("#8c2f2a")
				car.position = Vector3(-14.0 - i * 3.0, 0.5, 2.0)
				car.rotation.y = PI + 0.5
				add_child(car)
			for _i in 25:
				await get_tree().physics_frame
		for _i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], title])
		print("captura ", title, " primitivas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " llamadas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
