extends RefCounted
## Vida de la calle: corrillos, taxi y caricias.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_words(out)
	_plans(out)
	await _street(tree, out)
	Needs.mood = 74.0
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("vida_" + name, ok, detail))


func _words(out: Array) -> void:
	var short := true
	var talks: Dictionary = GameData.street_life.talks
	for subject: String in talks:
		for talk: Array in talks[subject]:
			short = short and talk.size() >= 2
			for line: String in talk:
				short = short and line.length() > 2 and line.length() < 70
	_check(out, "frases_cortas_y_de_dos", short)
	_check(out, "temas_segun_la_calle", StreetLife.topic(12.0, 0, false) == "dia" and StreetLife.topic(23.0, 0, false) == "noche" and StreetLife.topic(12.0, 3, true) == "alerta" and StreetLife.topic(12.0, 0, true) == "animales")


func _plans(out: Array) -> void:
	var south := TaxiRide.plan(Vector3(-20, 0, 14.2), GameData.city, 60.0)
	var north := TaxiRide.plan(Vector3(-20, 0, -14.2), GameData.city, 60.0)
	_check(out, "taxi_con_la_acera_a_su_derecha", (south.heading as Vector3).cross(Vector3.UP).z > 0.9 and (north.heading as Vector3).cross(Vector3.UP).z < -0.9)
	_check(out, "sin_calzada_no_hay_taxi", TaxiRide.plan(Vector3(-30, 0, 40), GameData.city, 60.0).is_empty())
	var beside := TrafficRules.person_ahead(Vector3.ZERO, Vector3.FORWARD, [Vector3(2.6, 0, -6)])
	_check(out, "no_frena_por_quien_espera_en_la_acera", not beside)


func _street(tree: SceneTree, out: Array) -> void:
	Wanted.reset()
	GameClock.set_hour(17.0)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 4:
		await tree.physics_frame
	var life := city.get_node("StreetLife") as StreetLife
	life.set_process(false)
	var people: Array = tree.get_nodes_in_group("npc").filter(func(node: Node) -> bool: return node.has_method("is_free"))
	_check(out, "mas_gente_en_la_calle", people.size() == int(GameData.street_life.pedestrians_per_route) * (GameData.city.ped_routes as Array).size() + (GameData.neighbors.newcomers as Array).size(), str(people.size()))
	await _chat(tree, out, life, people)
	await _pets(tree, out)
	await _traffic(tree, out)
	_kerb(out, life, people)
	await _taxi(tree, out, life, people)
	city.queue_free()
	await tree.process_frame


func _chat(tree: SceneTree, out: Array, life: StreetLife, people: Array) -> void:
	var a: Node3D = people[0]
	var b: Node3D = people[1]
	a.global_position = Vector3(-60, 0.2, 14.2)
	b.global_position = Vector3(-57, 0.2, 14.2)
	life.introduce(a, b)
	var group := life.groups[0]
	var spoken := {}
	for _i in 400:
		await tree.physics_frame
		life._now += 1.0 / 60.0
		if not life._converse(group, 1.0 / 60.0):
			break
		if is_instance_valid(group.bubble):
			spoken[(group.bubble as Label3D).get_parent()] = (a.call("rig") as NpcRealistic).state
			if spoken.size() == 2:
				break
	var facing := (a.call("rig") as NpcRealistic).global_basis.z.dot((b.global_position - a.global_position).normalized())
	_check(out, "hablan_los_dos_por_turnos", spoken.size() == 2, str(spoken.size()))
	_check(out, "se_miran_al_hablar", facing > 0.9, str(facing))
	_check(out, "a_distancia_de_charla", a.global_position.distance_to(b.global_position) < 1.7)
	_check(out, "ocupados_no_cogen_otro_plan", not a.call("is_free"))
	(a.get("brain") as PedestrianBrain).flee_from(b.global_position, 3.0)
	for _i in 3:
		await tree.physics_frame
	_check(out, "un_susto_rompe_el_corrillo", not life._converse(group, 0.01) and str(a.get("errand")) == "")
	life._break_up(group)
	life.groups.clear()
	await tree.process_frame
	var left := a.find_children("*", "Label3D", true, false).size() + b.find_children("*", "Label3D", true, false).size()
	_check(out, "sin_bocadillos_colgados", left == 0 and str(b.get("errand")) == "", str(left))


func _pets(tree: SceneTree, out: Array) -> void:
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var spot := Vector3(-34, 0.3, 26)
	for id: String in ["perro_beagle", "gato"]:
		var animal := Animal.new()
		animal.species = id
		animal.position = spot
		player.get_parent().add_child(animal)
		player.global_position = spot + Vector3(1.5, 0.1, 0)
		await tree.physics_frame
		player.velocity = Vector3(3.0, 0, 0)
		animal.tick(0.01)
		_check(out, "se_llega_andando_" + id, animal.state != Animal.State.FLEE)
		_check(out, "aviso_acariciar_" + id, str(player.call("interact_hint")).contains("Acariciar"), str(player.call("interact_hint")))
		Needs.mood = 50.0
		_check(out, "acariciar_" + id, bool(player.call("try_pet")) and animal.state == Animal.State.PET and Needs.mood > 55.0, str(Needs.mood))
		for _i in 75:
			await tree.physics_frame
		var body := player.get_node("Visual") as NpcRealistic
		var gap := player.global_position.distance_to(animal.global_position)
		_check(out, "se_agacha_a_su_lado_" + id, body.state == "Attend" and gap < 1.05, "%s %.2f" % [body.state, gap])
		for _i in 170:
			await tree.physics_frame
		_check(out, "se_levanta_" + id, (body.state == "Move" or body.state.begins_with("Gesture")) and float(player.get("_pet_left")) <= 0.0, body.state)
		var before := Needs.mood
		animal.pet(player)
		_check(out, "el_mimo_seguido_no_suma_" + id, animal.pet(player) == 0.0 and Needs.mood <= before + 0.01)
		animal._enter(Animal.State.IDLE)
		animal._calm = 0.0
		player.velocity = Vector3(6.2, 0, 0)
		player.global_position = animal.global_position + Vector3(1.4, 0, 0)
		if id == "gato":
			_check(out, "el_gato_huye_si_corres", not animal._trusts(player))
		animal.free()
	var pigeon := Animal.new()
	pigeon.species = "paloma"
	player.get_parent().add_child(pigeon)
	_check(out, "la_paloma_no_se_acaricia", not pigeon.can_pet())
	pigeon.free()


## Antes todos los coches acababan estrellados en el primer minuto.
func _traffic(tree: SceneTree, out: Array) -> void:
	(tree.get_first_node_in_group("player") as Node3D).global_position = Vector3(-30, 0.3, 24)
	var cars: Array = tree.get_nodes_in_group("vehicle").filter(func(node: Node) -> bool: return node.get("role") == "traffic" and not node is SoleraMoto)
	var before := {}
	for car: Node3D in cars:
		before[car] = car.global_position
	for _i in 60 * 14:
		await tree.physics_frame
	var moving := 0
	var lost := 0
	for car: SoleraCar in cars:
		var near := INF
		for i in car.pilot.points.size():
			var a := car.pilot.points[i]
			var b := car.pilot.points[(i + 1) % car.pilot.points.size()]
			near = minf(near, Geometry3D.get_closest_point_to_segment(car.global_position, a, b).distance_to(car.global_position))
		lost += 1 if near > 4.0 else 0
		moving += 1 if car.global_position.distance_to(before[car]) > 25.0 else 0
	_check(out, "el_trafico_circula", cars.size() == 15 and moving >= 12, "%d de %d" % [moving, cars.size()])
	_check(out, "nadie_se_sale_de_la_calzada", lost == 0, str(lost))
	var blocked: Array = []
	for line: Dictionary in GameData.transit.lines:
		if str(line.kind) != "bus":
			continue
		for stop: Dictionary in line.stops:
			var at := Vector3(float(stop.position[0]), 0.2, float(stop.position[2]))
			var pad: Vector3 = CityLayout.beside_road(GameData.city, at, 1.3).at
			if CityLayout.on_carriageway(GameData.city, pad) or pad.distance_to(at) > 16.0:
				blocked.append(stop.name)
	_check(out, "paradas_fuera_del_carril", blocked.is_empty(), str(blocked))


## Dos que se cruzan en mitad de la avenida hablan en la acera, no delante de los coches.
func _kerb(out: Array, life: StreetLife, people: Array) -> void:
	var a: Node3D = people[0]
	var b: Node3D = people[1]
	a.global_position = Vector3(-30, 0.2, 5)
	b.global_position = Vector3(-28.8, 0.2, 5)
	life.introduce(a, b)
	var spots := [a.get("_spot"), b.get("_spot")]
	_check(out, "no_charlan_en_la_calzada", spots.all(func(at: Vector3) -> bool: return not CityLayout.on_carriageway(GameData.city, at)), str(spots))
	life._break_up(life.groups.pop_back())


func _taxi(tree: SceneTree, out: Array, life: StreetLife, people: Array) -> void:
	var player := tree.get_first_node_in_group("player") as Node3D
	player.global_position = Vector3(-30, 0.3, 24)
	for node in tree.get_nodes_in_group("vehicle"):
		if node.get("role") == "traffic":
			node.queue_free()
	await tree.process_frame
	var fare: Node3D = people[0]
	var ride := await _hail(tree, fare, life)
	_check(out, "taxi_acude", ride != null)
	if ride == null:
		return
	var seen := {}
	var from := fare.global_position
	var hidden := false
	var stop_gap := INF
	for _i in 60 * 75:
		await tree.physics_frame
		if not is_instance_valid(ride):
			break
		seen[ride.phase] = true
		if ride.phase == "board" and stop_gap == INF:
			stop_gap = ride.car.global_position.distance_to(fare.global_position)
		if ride.phase == "ride":
			hidden = hidden or not fare.visible
		if ride.phase == "leave":
			break
	_check(out, "taxi_fases_completas", seen.has("call") and seen.has("board") and seen.has("ride") and seen.has("alight") and seen.has("leave"), str(seen.keys()))
	_check(out, "taxi_para_a_su_lado", stop_gap < 6.0, str(stop_gap))
	_check(out, "pasajero_dentro_no_se_ve", hidden)
	_check(out, "baja_lejos_y_en_la_acera", fare.visible and fare.global_position.distance_to(from) > 25.0 and absf(fare.global_position.z) > 11.0 and fare.is_in_group("npc") and not bool(fare.get("riding")), str(fare.global_position))
	if is_instance_valid(ride):
		ride.car.free()
		ride.free()
	var bus := preload("res://scripts/transit/carrier.gd").new()
	life.get_parent().add_child(bus)
	bus.setup({"kind": "bus", "name": "L9", "stops": [{"position": [0, 0.5, 8.4]}, {"position": [90, 0.5, 8.4]}]})
	bus.global_position = Vector3(8.0, 0.5, 8.4)
	bus.index = 1
	var stopped := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
	stopped.position = Vector3(20, 0.5, 8.4)
	stopped.rotation.y = -PI * 0.5
	life.get_parent().add_child(stopped)
	for _i in 60:
		bus.tick(0.05)
	_check(out, "autobus_no_atraviesa_un_coche", bus.global_position.x < 13.0, str(bus.global_position.x))
	stopped.free()
	for _i in 60:
		bus.tick(0.05)
	_check(out, "autobus_sigue_al_despejarse", bus.global_position.x > 20.0, str(bus.global_position.x))
	bus.free()
	# Si te llevas el taxi con alguien dentro, sale y huye.
	fare = people[2]
	ride = await _hail(tree, fare, life)
	if ride == null:
		_check(out, "taxi_robado_suelta_al_pasajero", false, "sin taxi")
		return
	fare.call("ride", true)
	ride.phase = "ride"
	ride.car.driver = player
	ride.tick(0.02)
	_check(out, "taxi_robado_suelta_al_pasajero", fare.visible and not bool(fare.get("riding")) and (fare.get("brain") as PedestrianBrain).state == "flee")
	ride.car.driver = null
	ride.car.free()
	ride.free()


func _hail(tree: SceneTree, fare: Node3D, life: StreetLife) -> TaxiRide:
	(fare.get("brain") as PedestrianBrain).state = "wander"
	fare.call("disengage")
	fare.global_position = Vector3(-40, 0.2, 14.2)
	await tree.physics_frame
	var ride := TaxiRide.new()
	life.get_parent().add_child(ride)
	if ride.start(fare, TaxiRide.plan(fare.global_position, GameData.city, 56.0)):
		return ride
	ride.free()
	return null
