extends Node
## Vecinos y coches nuevos. Uso: godot --path . res://tools/capture_fase23.tscn -- <carpeta> <preset> <vista>

## p y v colocan a la gente y los coches en fila; las demás dejan correr la calle cuarenta segundos.
const VIEWS := {
	"p": [12.5, Vector3(-184.0, 1.75, 25.6), Vector3(-184.0, 1.0, 18.0)],
	"q": [12.5, Vector3(-186.7, 1.72, 21.2), Vector3(-186.7, 1.4, 18.0)],
	"r": [12.5, Vector3(-181.3, 1.72, 21.2), Vector3(-181.3, 1.4, 18.0)],
	"v": [11.0, Vector3(-183.0, 2.6, 33.5), Vector3(-184.4, 0.5, 20.0)],
	"o": [12.0, Vector3(-163.5, 3.2, 24.0), Vector3(-186, 4.5, -8)],
	"e": [16.5, Vector3(180.5, 3.0, 34.0), Vector3(196, 4.0, -8)],
	"k": [12.0, Vector3(-183.0, 2.2, -21.0), Vector3(-194, 0.6, -27)],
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
		if id in ["p", "q", "r"]:
			_line_up()
		elif id == "v":
			_park()
		elif id in ["o", "e"]:
			(get_tree().get_first_node_in_group("player") as Node3D).global_position = view[1] + Vector3(0, 0, 6)
			Engine.time_scale = 4.0
			for _i in 600:
				await get_tree().physics_frame
			Engine.time_scale = 1.0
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


func _line_up() -> void:
	var town := get_tree().get_first_node_in_group("neighbors") as Neighbors
	town.set_process(false)
	var row := town.residents.filter(func(one: Resident) -> bool: return one.about != "")
	for i in row.size():
		var body: Node3D = row[i].body
		body.set_physics_process(false)
		body.global_position = Vector3(-188.95 + i * 0.9, 0.03, 18.0)
		body.call("rig").rotation.y = 0.0
		body.call("rig").pose_at(0.0, i * 0.31)


func _park() -> void:
	var kinds := ["clasico", "cupe", "camioneta", "reparto", "autoescuela"]
	var paints := VehicleModel.paints()
	for i in kinds.size():
		var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
		car.model_id = kinds[i]
		car.role = "parked"
		car.paint = paints[[6, 7, 8, 0, 0][i]]
		car.position = Vector3(-191.0 + i * 3.3, 0.6, 21.0)
		car.rotation.y = PI - 0.5
		add_child(car)
