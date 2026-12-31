extends Node3D
## Estudio de retratos, con la luz de la ciudad y sin cargar la ciudad.
## Uso: godot --path . res://tools/capture_fase25.tscn -- <carpeta> <caras|cuerpos|noche|cerca>

const PEOPLE := ["rb_male_adult_05", "rb_female_adult_13", "rb_male_adult_04", "rb_female_adult_04", "valid_hispanic_m_1", "rb_business_male_04", "rb_female_adult_15", "rb_female_adult_14"]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	Engine.set_meta("solera_capture", true)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	var root := (load("res://scripts/world/city_root.gd") as GDScript)
	var stage := Node3D.new()
	add_child(stage)
	# Mismo cielo, sol y revelado que en la calle.
	var probe := Node3D.new()
	probe.set_script(root)
	probe.call("_environment")
	for child in probe.get_children():
		child.reparent(stage) if child.is_inside_tree() else _move(child, stage)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	ground.material_override = HomeKit.paint(Color(0.42, 0.4, 0.37), 0.9)
	add_child(ground)
	var wall := HomeKit.box(self, Vector3(0, 3, -4), Vector3(30, 6, 0.3), HomeKit.paint(Color(0.55, 0.46, 0.36), 0.9))
	wall.name = "Pared"
	var kind := str(args[1])
	var row: Array[NpcRealistic] = []
	for i in PEOPLE.size():
		var body := Humanoid.build({"model": PEOPLE[i]}, 1.65 if PEOPLE[i].contains("female") else 1.77) as NpcRealistic
		body.position = Vector3((i - 3.5) * (0.62 if not kind in ["cuerpos", "andando", "corriendo", "hablando", "sentados"] else 0.95), 0, 0)
		add_child(body)
		row.append(body)
	var camera := Camera3D.new()
	add_child(camera)
	match kind:
		"cuerpos", "andando", "corriendo", "hablando", "sentados":
			camera.fov = 25.0
			camera.look_at_from_position(Vector3(0, 1.45, 7.6), Vector3(0, 0.92, 0))
		"retrato":
			camera.fov = 11.0
			camera.look_at_from_position(Vector3(-0.93, 1.66, 2.9), Vector3(-0.93, 1.63, 0))
		"cerca":
			camera.fov = 22.0
			camera.look_at_from_position(Vector3(-0.62, 1.62, 2.6), Vector3(-0.62, 1.58, 0))
		_:
			camera.fov = 30.0
			camera.look_at_from_position(Vector3(0, 1.62, 4.6), Vector3(0, 1.38, 0))
	camera.make_current()
	if kind == "sentados":
		for i in row.size():
			row[i].enter("Sit" if i % 2 == 0 else "Attend")
			row[i].rotation.y = 0.5
	if kind in ["andando", "corriendo", "hablando"]:
		for i in row.size():
			row[i].pose_at({"andando": 1.35, "corriendo": 4.6}.get(kind, 0.0), 0.13 * i)
			row[i].rotation.y = 0.9 if kind != "hablando" else 0.0
			if kind == "hablando":
				row[i]._held = false
				row[i].enter("Talk")
	if kind == "noche":
		for light: DirectionalLight3D in stage.find_children("*", "DirectionalLight3D", true, false):
			light.light_energy *= 0.02
		(stage.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment.ambient_light_energy = 0.12
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(1.6, 3.6, 2.2)
		lamp.light_color = Color(1.0, 0.76, 0.48)
		lamp.omni_range = 12.0
		lamp.light_energy = 4.0
		add_child(lamp)
	for _i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], kind])
	print("captura ", kind)
	get_tree().quit()


func _move(child: Node, to: Node) -> void:
	child.get_parent().remove_child(child)
	to.add_child(child)
