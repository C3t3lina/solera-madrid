extends Node
## Riad y zoco. Uso: godot --path . res://tools/capture_fase29.tscn -- <carpeta> <preset> <vista>

const VIEWS := {
	"entrada": [11.0, Vector3(-82.2, 1.7, 294.0), Vector3(-75, 2.0, 290.4)],
	"patio": [12.5, Vector3(-68.6, 1.75, 292.8), Vector3(-57, 1.7, 289.6)],
	"salon": [21.0, Vector3(-60.6, 1.6, 294.4), Vector3(-55.0, 1.0, 290.2)],
	"azotea": [17.3, Vector3(-54.6, 5.7, 284.6), Vector3(-66.0, 4.4, 299.0)],
	"zoco": [11.0, Vector3(-86.0, 1.65, 266.0), Vector3(-91.4, 1.3, 262.4)],
	"piso": [11.0, Vector3(-33.6, 1.7, 18.4), Vector3(-36.6, 0.7, 21.0)],
	"aereo": [12.0, Vector3(-40.0, 24.0, 270.0), Vector3(-64, 0.0, 292)],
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
	GraphicsSettings.current["cloud_steps"] = 30 # Las nubes, siempre con todo el detalle.
	GraphicsSettings.current["meadow"] = 1.0
	(get_tree().get_first_node_in_group("souk") as Souk).import_state({"owned": ["alfombra", "farol", "tajin", "especias", "babuchas"]})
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
		Weather.force(1.0 if id == "lluvia" else 0.0)
		camera.look_at_from_position(view[1], view[2])
		camera.make_current()
		(get_tree().get_first_node_in_group("player") as Node3D).global_position = view[1] - (view[2] - view[1]).normalized() * 5.0
		for _i in 60:
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = true
		for _i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], id])
		RenderingServer.render_loop_enabled = false
		print("captura ", id)
	get_tree().quit()

