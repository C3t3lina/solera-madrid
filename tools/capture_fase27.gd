extends Node
## Cielo, nubes y sierra. Uso: godot --path . res://tools/capture_fase27.tscn -- <carpeta> <preset> <vista>

const VIEWS := {
	"dia": [12.5, Vector3(-60.0, 1.9, 34.0), Vector3(-20, 9.0, -14)],
	"sierra": [10.5, Vector3(-150.0, 6.0, -60.0), Vector3(-190, 22.0, -260)],
	"tarde": [17.35, Vector3(-60.0, 1.9, 34.0), Vector3(-100, 9.0, 20)],
	"sol": [17.2, Vector3(-184.0, 1.75, 25.6), Vector3(-400, 60.0, 25.6)],
	"noche": [22.0, Vector3(-60.0, 1.9, 34.0), Vector3(-20, 14.0, -14)],
	"lluvia": [13.0, Vector3(-60.0, 1.9, 34.0), Vector3(-20, 9.0, -14)],
	"arriba": [12.5, Vector3(-60.0, 1.9, 34.0), Vector3(20, 60.0, 60)],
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
	GraphicsSettings.current["cloud_steps"] = 44 # Las nubes, siempre con todo el detalle.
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
