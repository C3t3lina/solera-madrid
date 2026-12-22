extends Node3D
## Lámina de poses para revisar animaciones de un vistazo. No forma parte del juego.
## Uso: godot --path . res://tools/pose_sheet.tscn -- <archivo.png>

const ROW := [["Move", 0.0], ["Move", 1.35], ["Move", 4.6], ["Move", 6.2], ["Scream", 0.0], ["Attend", 0.0], ["Sit", 0.0], ["Death", 0.0]]


func _ready() -> void:
	Engine.set_meta("solera_capture", true)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.35, 0.4)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(40, 20)
	add_child(floor_mesh)
	var rigs: Array[NpcRealistic] = []
	for i in ROW.size():
		for line in 2:
			var rig := Humanoid.build({"outfit": ["men_casual", "women_casual"][line]}, 1.75) as NpcRealistic
			rig.position = Vector3(float(i) * 1.55 - 6.4, 0, float(line) * -2.6)
			rig.rotation.y = 0.6
			add_child(rig)
			rig.set_process(false)
			rigs.append(rig)
			if ROW[i][0] == "Move":
				rig.pose_at(float(ROW[i][1]), 0.32)
			else:
				rig.enter(str(ROW[i][0]))
	for kind in 2:
		var a := Humanoid.build({"outfit": "men_suit"}, 1.78) as NpcRealistic
		var b := Humanoid.build({"outfit": "women_suit"}, 1.68) as NpcRealistic
		add_child(a)
		add_child(b)
		a.position = Vector3(6.2 + float(kind) * 1.7, 0, 0)
		a.rotation.y = PI * 0.5
		b.global_transform = a.pair_marker.global_transform
		a.enter(["PairA", "KissA"][kind])
		b.enter(["PairB", "KissB"][kind])
		rigs.append_array([a, b])
	for rig in rigs:
		if not rig._held:
			rig.tree.advance(0.0)
			for _i in 30:
				rig.tree.advance(0.1)
	var camera := Camera3D.new()
	camera.position = Vector3(0.9, 2.3, 9.2)
	camera.fov = 52
	add_child(camera)
	camera.look_at(Vector3(0.9, 0.7, -0.8))
	camera.current = true
	DisplayServer.window_set_size(Vector2i(1600, 700))
	for _i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	camera.position = Vector3(6.6, 1.5, 3.6)
	camera.look_at(Vector3(7.3, 1.05, 0))
	for _i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].replace(".png", "_pareja.png"))
	get_tree().quit()
