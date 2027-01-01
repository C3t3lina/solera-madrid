extends Node3D
## El rincón de Marruecos solo, con la luz de Ultra: la ciudad entera con Ultra no cabe en la máquina de las fotos.
## Uso: godot --path . res://tools/capture_fase30.tscn -- <carpeta> <preset> <vistas separadas por comas>

const VIEWS := {
	"calle": [10.5, Vector3(-80.4, 1.65, 281.0), Vector3(-79.4, 1.9, 300.0)],
	"entrada": [14.0, Vector3(-81.6, 1.65, 293.6), Vector3(-75, 1.9, 290.2)],
	"patio": [12.5, Vector3(-65.9, 1.65, 291.0), Vector3(-57, 1.5, 290.4)],
	"detalle": [12.5, Vector3(-58.0, 1.45, 293.4), Vector3(-58.4, 0.6, 296.0)],
	"salon": [21.0, Vector3(-60.0, 1.6, 293.6), Vector3(-55.0, 1.0, 290.4)],
	"giralda": [10.0, Vector3(-178.0, 1.7, 32.0), Vector3(-200.0, 11.0, 8.0), "giralda"],
	"muralla": [16.0, Vector3(0, 0, 0), Vector3(0, 0, 0), "muralla"],
	"alcala": [10.5, Vector3(0, 0, 0), Vector3(0, 0, 0), "puerta"],
	"avenida": [10.5, Vector3(-60.0, 1.7, 14.6), Vector3(-10, 4.0, 2), "*"],
	"portal": [10.5, Vector3(-44.0, 1.7, -9.0), Vector3(-34, 3.0, -20), "*"],
	"zoco": [11.0, Vector3(-86.0, 1.65, 266.0), Vector3(-91.4, 1.3, 262.4)],
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Engine.set_meta("solera_capture", true)
	GraphicsSettings.settings_path = "user://capturas_graficos.cfg"
	var probe := Node3D.new()
	probe.set_script(load("res://scripts/world/city_root.gd"))
	probe.call("_environment")
	for child in probe.get_children():
		probe.remove_child(child)
		add_child(child)
	add_child((load("res://scripts/world/day_night.gd") as GDScript).new())
	var mats := MaterialLibrary.new()
	mats.setup()
	HomeKit.box(self, Vector3(-80, -0.06, 280), Vector3(160, 0.1, 160), mats.field).visibility_range_end = 0.0
	# Las vistas con nombre de monumento lo retratan solo; las demás, el rincón de Marruecos.
	var wanted: Array = Array(args[2].split(",")).filter(func(id: String) -> bool: return VIEWS[id].size() > 3).map(func(id: String) -> String: return VIEWS[id][3])
	var spots: Array = GameData.city.landmarks.filter(func(one: Dictionary) -> bool: return str(one.kind) in (wanted if not wanted.is_empty() else ["zoco", "chauen", "riad", "bab"]))
	if "*" in wanted:
		CityBuilder.new().build(self)
	for one: Dictionary in spots:
		if str(one.kind) in wanted:
			HomeKit.box(self, Vector3(one.position[0], -0.07, one.position[2]), Vector3(160, 0.1, 160), mats.field).visibility_range_end = 0.0
	MadridKit.new(mats).build(self, {"landmarks": spots})
	if "zoco" in args[2]:
		add_child(Souk.new())
	var camera := Camera3D.new()
	camera.fov = 62.0
	add_child(camera)
	camera.make_current()
	GameClock.frozen = true
	Weather.force(0.0)
	GraphicsSettings.apply_preset(args[1])
	for id: String in args[2].split(","):
		GameClock.set_hour(VIEWS[id][0])
		camera.look_at_from_position(VIEWS[id][1], VIEWS[id][2] if VIEWS[id][1] != VIEWS[id][2] else Vector3.ONE)
		if VIEWS[id].size() > 3 and VIEWS[id][3] != "*":
			var root := get_tree().get_nodes_in_group("landmark").filter(func(node: Node) -> bool: return node.get_meta("kind") == VIEWS[id][3])[0] as Node3D
			camera.look_at_from_position(root.to_global(Vector3(9.0, 1.7, 17.0)), root.to_global(Vector3(-1.0, 5.5, 0)))
		for _i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], id])
		print("captura ", id)
	get_tree().quit()
