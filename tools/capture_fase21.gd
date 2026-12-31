extends Node
## Rincones de Madrid. Uso: godot --path . res://tools/capture_fase21.tscn -- <carpeta> <preset> <vista>

const VIEWS := {
	"1": [17.0, Vector3(130, 1.9, 5.5), Vector3(150, 5.0, 0)],
	"2": [22.0, Vector3(126, 1.8, -5.0), Vector3(150, 5.4, 0)],
	"3": [17.3, Vector3(44, 3.4, -118), Vector3(74, 2.6, -126)],
	"4": [21.5, Vector3(49, 2.0, -128.6), Vector3(76, 3.0, -126)],
	"5": [12.0, Vector3(-9, 2.2, 36), Vector3(22, 6.6, 43)],
	"6": [0.05, Vector3(-14, 2.0, 40), Vector3(20, 17.0, 45)],
	"7": [11.0, Vector3(-1.2, 1.9, 26.4), Vector3(2, 1.3, 31)],
}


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
	GameClock.frozen = true
	Weather.force(0.0)
	for layer in find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 58.0
	add_child(camera)
	for id: String in args[2].split(","):
		var view: Array = VIEWS[id]
		GameClock.set_hour(view[0])
		camera.look_at_from_position(view[1], view[2])
		camera.make_current()
		for _i in 30:
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = true
		if id == "6":
			var clock := get_tree().get_first_node_in_group("chimes") as Chimes
			for at: Vector3 in [Vector3(26, 32, 26), Vector3(34, 40, 47), Vector3(30, 31, 66)]:
				clock.burst(at)
			for _i in 2:
				await get_tree().process_frame
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], id])
		RenderingServer.render_loop_enabled = false
		print("captura ", id)
	get_tree().quit()
