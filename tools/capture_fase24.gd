extends Node
## El rincón de Marruecos. Uso: godot --path . res://tools/capture_fase24.tscn -- <carpeta> <preset> <vista>

const VIEWS := {
	"1": [10.5, Vector3(-83, 2.4, 225), Vector3(-80, 5.4, 248)],
	"2": [11.5, Vector3(-80.6, 1.75, 278.5), Vector3(-79.6, 2.7, 300)],
	"3": [12.5, Vector3(-86.5, 2.6, 255.5), Vector3(-72, 1.2, 267)],
	"4": [21.0, Vector3(-85.5, 2.0, 254), Vector3(-72, 1.6, 268)],
	"5": [18.2, Vector3(-86, 2.0, 255), Vector3(-106, 11.5, 267.4)],
	"6": [12.0, Vector3(-83.6, 1.9, 258), Vector3(-93, 1.0, 264)],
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
		(get_tree().get_first_node_in_group("player") as Node3D).global_position = view[1] - (view[2] - view[1]).normalized() * 5.0
		for _i in 420:
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = true
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], id])
		RenderingServer.render_loop_enabled = false
		print("captura ", id)
	get_tree().quit()
