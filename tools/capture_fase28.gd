extends Node
## Hierba, matorral, piedras y lomas. Uso: godot --path . res://tools/capture_fase28.tscn -- <carpeta> <preset> <vista>

const VIEWS := {
	"campo": [10.5, Vector3(-150.0, 6.0, -60.0), Vector3(-190, 4.0, -260)],
	"prado": [16.6, Vector3(-212.0, 1.5, 34.0), Vector3(-260, 2.6, 70.0)],
	"giralda": [17.2, Vector3(-184.0, 1.75, 25.6), Vector3(-400, 30.0, 25.6)],
	"molinos": [9.5, Vector3(186.0, 1.7, 205.0), Vector3(215, 6.0, 180)],
	"suelo": [11.0, Vector3(-215.0, 1.1, 34.0), Vector3(-218.5, 0.1, 37.0)],
	"canto": [11.0, Vector3(0, 0, 0), Vector3(0, 0, 0)],
	"aereo": [12.0, Vector3(-150.0, 70.0, -120.0), Vector3(-330, 0.0, -20)],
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
		if id == "canto":
			view = _by_a_rock()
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


## Al lado de una piedra grande, con el sol a la espalda.
func _by_a_rock() -> Array:
	for node: Node in get_tree().get_first_node_in_group("meadow").get_children():
		var patch := node as MultiMeshInstance3D
		if patch != null and patch.material_override is StandardMaterial3D and is_equal_approx(patch.visibility_range_end, 170.0):
			var at := patch.global_transform * patch.multimesh.get_instance_transform(0).origin
			var sun := (get_tree().get_first_node_in_group("sun") as Node3D).global_basis.z
			return [11.0, at + Vector3(sun.x, 0, sun.z).normalized() * 3.4 + Vector3.UP * 1.4, at + Vector3.UP * 0.3]
	return [11.0, Vector3.UP * 5.0, Vector3.ZERO]
