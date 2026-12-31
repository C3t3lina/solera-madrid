extends Node
## Monumentos de toda España. Uso: godot --path . res://tools/capture_fase22.tscn -- <carpeta> <preset> <vista>

const VIEWS := {
	"1": [16.0, Vector3(184, 3.0, 44), Vector3(222, 10.0, -8)],
	"2": [11.0, Vector3(222, 3.0, 34), Vector3(262, 17.0, 0)],
	"3": [15.5, Vector3(-152, 2.2, 1.0), Vector3(-206, 13.0, 0)],
	"4": [10.5, Vector3(16, 4.0, -161), Vector3(-26, 5.0, -196)],
	"5": [18.0, Vector3(172, 3.0, 196), Vector3(214, 7.0, 186)],
	"6": [21.0, Vector3(-191.5, 1.9, 52.0), Vector3(-206, 3.6, 49)],
	"7": [12.0, Vector3(-176, 2.4, -92), Vector3(-193, 3.0, -104)],
	"8": [16.0, Vector3(-172, 2.6, 100), Vector3(-194, 3.0, 112)],
	"9": [12.0, Vector3(196, 4.0, -160), Vector3(226, 17.0, -186)],
	"a": [16.0, Vector3(-178, 2.0, -38), Vector3(-200, 9.0, -52)],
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
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], id])
		RenderingServer.render_loop_enabled = false
		print("captura ", id)
	get_tree().quit()
