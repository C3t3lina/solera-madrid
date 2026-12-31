extends RefCounted
## El rincón de Marruecos: se entra, se pasea, se toma té y hay quien te reciba.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Engine.set_meta("solera_capture", true)
	GameClock.frozen = true
	GameClock.set_hour(12.0)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	var town := city.get_node("Neighbors") as Neighbors
	for _i in 200:
		await tree.physics_frame
		if town.map.ready:
			break
	var kinds := {}
	for node in tree.get_nodes_in_group("landmark"):
		kinds[str(node.get_meta("kind"))] = node.find_children("*", "MeshInstance3D", true, false).size()
	var missing := MoroccoKit.KINDS.filter(func(kind: String) -> bool: return int(kinds.get(kind, 0)) == 0)
	_check(out, "estan_todos", missing.is_empty(), str(missing))
	var space := (city as Node3D).get_world_3d().direct_space_state
	var free := func(a: Vector3, b: Vector3) -> bool: return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Layers.WORLD)).is_empty()
	_check(out, "puerta_abierta", free.call(Vector3(-80, 1.5, 240), Vector3(-80, 1.5, 256)))
	_check(out, "calle_azul_abierta", free.call(Vector3(-80, 1.5, 277), Vector3(-80, 1.5, 308)))
	_check(out, "muralla_cierra", not free.call(Vector3(-60, 1.5, 240), Vector3(-60, 1.5, 256)))
	var way := town.map.path(Vector3(-80, 0, 188), Vector3(-80, 0, 302))
	_check(out, "se_llega_andando_desde_el_casco", not way.is_empty() and way[way.size() - 1].distance_to(Vector3(-80, 0.1, 302)) < 2.0, str(way))
	var people := town.residents.filter(func(one: Resident) -> bool: return one.hello != "")
	_check(out, "hay_quien_te_reciba", people.size() == 4, str(people.size()))
	var host: Resident = people[0]
	host.opinion = 60.0
	host.plan = {}
	_check(out, "te_saludan_a_su_manera", str(town.beats_for(host)[0].text).contains("Salam"), str(town.beats_for(host)[0].text))
	var player := tree.get_first_node_in_group("player") as Node3D
	player.global_position = CityLayout.marker_position(GameData.city, "te") + Vector3(0, 0, -1.2)
	Economy.credit(60, "prueba")
	Needs.hunger = 20.0
	_check(out, "hay_te", str(player.call("interact_hint")).contains("hierbabuena") and bool(player.call("_try_needs")) and Needs.hunger > 50.0, str(player.call("interact_hint")))
	_check(out, "petit_taxi_azul", str(VehicleModel.spec("petit_taxi", "parked", 1).body) == "compacto")
	_check(out, "zona_con_nombre", str(CityLayout.district_at(GameData.city, -80, 262).name) == "Rincón de Marruecos")
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	GameClock.set_hour(16.5)
	GameClock.frozen = false
	GameFlow.story.reset()
	Economy.reset()
	Needs.reset()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("marruecos_" + name, ok, detail))
