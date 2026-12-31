extends RefCounted
## Monumentos en su sitio, reloj en hora y campanadas.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 4:
		await tree.physics_frame
	var marks := {}
	for node in tree.get_nodes_in_group("landmark"):
		marks[str(node.get_meta("kind"))] = node
	_check(out, "estan_los_tres", marks.size() == 3 and marks.has("puerta") and marks.has("templo") and marks.has("reloj"), str(marks.keys()))
	var blocking: Array[String] = []
	for kind: String in marks:
		for body in (marks[kind] as Node).find_children("*", "StaticBody3D", true, false):
			var at := (body as Node3D).global_position
			if CityLayout.on_carriageway(GameData.city, at):
				blocking.append("%s %s" % [kind, at])
	_check(out, "no_cortan_calles", blocking.is_empty(), str(blocking))
	var space := (marks.puerta as Node3D).get_world_3d().direct_space_state
	var through := PhysicsRayQueryParameters3D.create(Vector3(140, 1.6, 0), Vector3(160, 1.6, 0), Layers.WORLD)
	_check(out, "se_pasa_bajo_el_arco", space.intersect_ray(through).is_empty())
	var clock := tree.get_first_node_in_group("chimes") as Chimes
	GameClock.frozen = true
	GameClock.set_hour(15.0)
	clock._process(0.01)
	_check(out, "a_las_tres_marca_las_tres", is_equal_approx(fposmod(-clock._hands[0].rotation.z, TAU), TAU * 0.25))
	GameClock.set_hour(15.99)
	clock._process(0.01)
	GameClock.set_hour(16.01)
	clock._process(0.01)
	_check(out, "da_la_hora", clock.strokes_left + clock.count == 4 and not clock.party, str(clock.strokes_left))
	for _i in 20:
		clock._ring(1.0)
	var heard: Array[int] = []
	clock.struck.connect(func(number: int) -> void: heard.append(number))
	var events := tree.get_first_node_in_group("world_events")
	_check(out, "hilo_las_pide", events.run("campanadas", {}) and clock.party and GameClock.hour < 0.1)
	for _i in 60:
		clock._ring(1.0)
	_check(out, "doce_campanadas", heard.size() == 12 and heard[11] == 12, str(heard))
	_check(out, "hay_fuegos", clock._rockets > 0)
	clock._rockets = 0
	_check(out, "cuarto_de_uvas_en_hilo", _asks("quiero las campanadas y las uvas"))
	var player := tree.get_first_node_in_group("player") as Node3D
	player.global_position = CityLayout.marker_position(GameData.city, "churros") + Vector3(0, 0, 1.2)
	Economy.credit(60, "prueba")
	Needs.hunger = 20.0
	_check(out, "churros_quitan_hambre", str(player.call("interact_hint")).contains("churros") and bool(player.call("_try_needs")) and Needs.hunger > 50.0, str(Needs.hunger))
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	GameClock.set_hour(16.5)
	GameClock.frozen = false
	GameFlow.story.reset()
	Economy.reset()
	Needs.reset()
	return out


func _asks(phrase: String) -> bool:
	for event: Dictionary in GameData.director.get("actions", []):
		if DirectorText.has(DirectorText.plain(phrase), str(event.pattern)):
			return str(event.id) == "campanadas"
	return false


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("madrid_" + name, ok, detail))
