extends Node3D
## Coches y personas en la calle, con la luz de Ultra y sin cargar la ciudad.
## Uso: godot --path . res://tools/capture_fase31.tscn -- <carpeta> <preset> <vistas separadas por comas>

const PEOPLE := ["rb_male_adult_05", "rb_female_adult_13", "rb_male_adult_04", "rb_female_adult_04", "rb_male_adult_13", "rb_business_male_04", "rb_female_adult_15", "rb_female_adult_14"]
const CARS := [["compacto", "#7E1C17"], ["berlina", "#1B2E49"], ["utilitario", "#B9BDC2"], ["todocamino", "#2F4A3C"], ["familiar", "#15161A"], ["clasico", "#D8C9A4"], ["cupe", "#6E1014"], ["camioneta", "#5F7382"], ["furgoneta", "#F2F2EE"]]
const VIEWS := {
	"flota": [10.5, Vector3(-7.5, 1.7, 7.5), Vector3(2.5, 0.6, 0.0), 58.0],
	"coche": [10.5, Vector3(-9.9, 1.35, 4.4), Vector3(-6.0, 0.62, 0.0), 42.0],
	"faro": [10.5, Vector3(-7.6, 0.95, 4.1), Vector3(-6.4, 0.62, 1.6), 34.0],
	"calle": [12.0, Vector3(-9.5, 1.6, 5.2), Vector3(4.0, 0.5, -0.5), 40.0],
	"trasera": [17.2, Vector3(-3.4, 1.4, -5.6), Vector3(-5.6, 0.7, 0.0), 42.0],
	"noche": [22.0, Vector3(-9.9, 1.35, 5.2), Vector3(-5.0, 0.62, 0.0), 46.0],
	"gente": [15.5, Vector3(0.0, 1.55, 9.6), Vector3(0.0, 0.95, 4.6), 42.0],
	"acera": [10.5, Vector3(0.0, 1.5, -0.2), Vector3(0.0, 0.95, 4.6), 42.0],
	"charla": [10.5, Vector3(1.6, 1.55, 1.9), Vector3(1.9, 1.25, 4.6), 36.0],
	"movil": [10.5, Vector3(-0.85, 1.5, 2.7), Vector3(-0.55, 1.3, 4.6), 36.0],
	"retrato": [10.5, Vector3(0.3, 1.62, 3.5), Vector3(0.36, 1.58, 4.6), 24.0],
	"cerca": [15.5, Vector3(-1.1, 1.62, 6.7), Vector3(-1.1, 1.56, 4.6), 24.0],
	"cerca2": [15.5, Vector3(1.5, 1.62, 6.7), Vector3(1.5, 1.56, 4.6), 24.0],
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
	HomeKit.box(self, Vector3(0, -0.05, 0), Vector3(80, 0.1, 60), Surface.make("suelo", Color(0.2, 0.2, 0.21), 0.85)).visibility_range_end = 0.0
	var m := Mason.new()
	for i in 6:
		m.box(Vector3(-25 + i * 10, 0, -7.0), Vector3(9.9, 9.0 + (i % 3) * 2.0, 2.0), Surface.make(["ladrillo", "revoco", "sillar"][i % 3], [Color(0.55, 0.26, 0.17), Color(0.82, 0.7, 0.48), Color(0.62, 0.58, 0.5)][i % 3]))
	m.commit(self)
	var wanted: PackedStringArray = args[2].split(",")
	if Array(wanted).any(func(id: String) -> bool: return not id in ["gente", "cerca", "cerca2", "acera", "charla", "movil", "retrato"]):
		for i in CARS.size():
			_car(CARS[i], Vector3(-6.0 + i * 2.9, 0, 0))
	if Array(wanted).any(func(id: String) -> bool: return id in ["gente", "cerca", "cerca2"]):
		for i in PEOPLE.size():
			var body := Humanoid.build({"model": PEOPLE[i]}, 1.65 if PEOPLE[i].contains("female") else 1.77) as NpcRealistic
			body.position = Vector3((i - 3.5) * 0.72, 0, 4.6)
			add_child(body)
	if Array(wanted).any(func(id: String) -> bool: return id in ["acera", "charla", "movil", "retrato"]):
		await _sidewalk()
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	GameClock.frozen = true
	Weather.force(0.0)
	GraphicsSettings.apply_preset(args[1])
	for id: String in wanted:
		GameClock.set_hour(VIEWS[id][0])
		for node in get_tree().get_nodes_in_group("foto_skin"):
			(node.get_meta("skin") as ShaderMaterial).set_shader_parameter("headlight", 1.0 if id == "noche" else 0.0)
		camera.fov = VIEWS[id][3]
		camera.look_at_from_position(VIEWS[id][1], VIEWS[id][2])
		for _i in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], id])
		print("captura ", id)
	get_tree().quit()


## Ocho personas con solo cinco modelos: charlan, esperan, miran el móvil o toman un café.
func _sidewalk() -> void:
	# Al otro lado, para que el sol les dé de cara.
	var m := Mason.new()
	for i in 4:
		m.box(Vector3(-15 + i * 10, 0, 11.0), Vector3(9.9, 9.0, 2.0), Surface.make(["revoco", "ladrillo", "revoco", "sillar"][i], [Color(0.82, 0.7, 0.48), Color(0.55, 0.26, 0.17), Color(0.75, 0.5, 0.36), Color(0.62, 0.58, 0.5)][i]))
	m.commit(self)
	var people := [["rb_male_adult_05", -2.35, 0.7, "Talk"], ["rb_female_adult_15", -1.45, -0.7, "Listen"], ["rb_female_adult_13", -0.36, 0.1, ""], ["rb_male_adult_13", 0.3, 0.25, "Phone"], ["rb_female_adult_14", 0.95, -0.2, "Drink"], ["rb_male_adult_13", 1.7, -0.3, "GestureC"], ["rb_female_adult_15", 2.35, -0.1, "Phone"], ["rb_male_adult_05", -3.1, 0.2, "Phone"]]
	for i in people.size():
		var one: Array = people[i]
		var body := Humanoid.build({"model": one[0]}, 1.65 if str(one[0]).contains("female") else 1.77) as NpcRealistic
		body.position = Vector3(-float(one[1]), 0, 4.6)
		body.rotation.y = PI + float(one[2])
		add_child(body)
		body.vary(i * 77 + 5)
		await get_tree().process_frame
		if one[3] != "":
			body.enter(one[3])


func _car(one: Array, at: Vector3) -> void:
	var look := {"body": one[0]}
	var body := VehicleModel.body(look, Color(str(one[1])))
	body.position = at
	body.rotation.y = PI
	body.add_to_group("foto_skin")
	add_child(body)
	var skin := body.get_meta("skin") as ShaderMaterial
	var axles: Variant = skin.get_shader_parameter("axles")
	if axles == null:
		axles = Vector2(-1.38, 1.28)
	var hub: Variant = skin.get_shader_parameter("hub")
	for z: float in [axles.x, axles.y]:
		for side: float in [-1.0, 1.0]:
			var wheel := VehicleModel.wheel(side > 0.0, false, str(one[0]))
			wheel.position = Vector3(side * 0.72, 0.34 if hub == null else float(hub), z)
			body.add_child(wheel)
