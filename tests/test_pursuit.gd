extends RefCounted
## Persecución: cortes por delante, rutas que rodean y patrullas que no se empotran en los edificios.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_plan(out)
	await _chase(tree, out)
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("persecucion_" + name, ok, detail))


func _plan(out: Array) -> void:
	var graph := RoadGraph.new()
	graph.build_from_city(GameData.city)
	var at := Vector3(-60, 0, 0)
	var east := Vector3(18, 0, 0)
	var first := Pursuit.intercept(graph, Vector3(-60, 0, -70), at, east, [])
	_check(out, "corta_por_delante", first != Pursuit.NONE and first.x > at.x + 20.0, str(first))
	var second := Pursuit.intercept(graph, Vector3(-60, 0, 70), at, east, [first])
	_check(out, "cada_una_a_su_cruce", second != Pursuit.NONE and second.distance_to(first) >= 20.0, str(second))
	_check(out, "parado_no_hay_corte", Pursuit.intercept(graph, Vector3.ZERO, at, Vector3.ZERO, []) == Pursuit.NONE)
	var from := Vector3(-100, 0, 0)
	var goal := Vector3(0, 0, 0)
	var straight := Pursuit.route(graph, from, goal, Vector3.INF)
	var around := Pursuit.route(graph, from, goal, at)
	var close := INF
	for i in around.size() - 1:
		close = minf(close, Geometry3D.get_closest_point_to_segment(at, around[i], around[i + 1]).distance_to(at))
	_check(out, "rodea_la_manzana", _length(from, around) > _length(from, straight) and close >= 15.0, "%d %d %s" % [straight.size(), around.size(), close])
	Wanted.reset()
	var cars: Array = []
	for level in 6:
		Wanted.set_level(level)
		cars.append(Wanted.police_cars())
	Wanted.reset()
	_check(out, "mas_nivel_mas_patrullas", cars == [0, 0, 0, 1, 2, 3], str(cars))


## La glorieta también es calzada, aunque on_carriageway() solo mira las calles rectas.
func _on_road(at: Vector3) -> bool:
	var ring: Dictionary = GameData.city.roundabout
	var gap := Vector2(at.x - float(ring.center[0]), at.z - float(ring.center[1])).length()
	return CityLayout.on_carriageway(GameData.city, at) or gap > float(ring.inner) and gap < float(ring.outer)


func _length(from: Vector3, way: PackedVector3Array) -> float:
	var total := 0.0
	for point in way:
		total += from.distance_to(point)
		from = point
	return total


func _chase(tree: SceneTree, out: Array) -> void:
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 3:
		await tree.physics_frame
	GameFlow.story.begin_free()
	for node in tree.get_nodes_in_group("vehicle"):
		if node.get("role") == "traffic":
			node.queue_free()
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
	car.position = Vector3(-60, 0.5, 5)
	car.rotation.y = -PI * 0.5
	city.add_child(car)
	player.global_position = Vector3(-60, 0.2, 7)
	player._enter_car(car)
	player.max_health = 100000.0
	player.health = 100000.0
	car.set_physics_process(false)
	car.freeze = true
	Wanted.ceiling = 0
	Wanted.set_level(5)
	var director := city.get_node("PoliceDirector")
	var loop: PackedVector3Array = CityLayout.loops(GameData.city)[0].points
	var reached := INF
	var blocked := false
	var off_road := 0
	var samples := 0
	var most := 0
	for i in 60 * 40:
		# El fugitivo da la vuelta a las manzanas del este a 40 km/h.
		var place := CityLayout.along_loop(loop, 0.02 + float(i) / 60.0 * 11.0 / 484.0)
		car.global_position = place.at + Vector3.UP * 0.4
		car.linear_velocity = place.heading * 11.0
		player.global_position = car.global_position
		player.velocity = car.linear_velocity
		await tree.physics_frame
		most = maxi(most, director.pursuits.size())
		for one: Pursuit in director.pursuits:
			if not is_instance_valid(one.car):
				continue
			reached = minf(reached, one.car.global_position.distance_to(car.global_position))
			blocked = blocked or one.task == "cortar" and one.state == "corte"
			if i % 15 == 0:
				samples += 1
				off_road += 0 if _on_road(one.car.global_position) else 1
	_check(out, "salen_tres_patrullas", most == 3, str(most))
	_check(out, "te_alcanzan", reached < 14.0, str(reached))
	_check(out, "alguna_corta_la_calle", blocked)
	_check(out, "van_por_la_calzada", samples > 0 and float(off_road) / samples < 0.28, "%d de %d" % [off_road, samples])
	Wanted.reset()
	await tree.process_frame
	await tree.process_frame
	_check(out, "al_acabar_apagan_la_sirena", director.pursuits.all(func(one: Pursuit) -> bool: return not one.car.on_call))
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	# Lo que venga después empieza de cero, sin modo libre ni búsqueda.
	GameFlow.story.reset()
	Wanted.reset()
	Economy.reset()
	Needs.reset()
	Bonds.reset()
	MissionManager.reset()
