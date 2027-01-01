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
	_riad(city, space, town, player, out)
	_souk(tree, player, out)
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	GameClock.set_hour(16.5)
	GameClock.frozen = false
	GameFlow.story.reset()
	Economy.reset()
	Needs.reset()
	return out


## Se entra andando desde la calle azul, se sube a la azotea y Khadija invita a té.
func _riad(city: Node, space: PhysicsDirectSpaceState3D, town: Neighbors, player: Node3D, out: Array) -> void:
	var way := town.map.path(Vector3(-80, 0, 280), Vector3(-67.5, 0, 295))
	_check(out, "se_entra_al_riad", not way.is_empty() and way[way.size() - 1].distance_to(Vector3(-67.5, 0.1, 295)) < 2.0, str(way))
	var ground := func(at: Vector3) -> float:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 6.0, at + Vector3.DOWN, Layers.WORLD))
		return -9.0 if hit.is_empty() else float(hit.position.y)
	# La escalera sube sin saltos hasta la azotea.
	var last := 0.0
	var smooth := true
	for i in 60:
		var here: float = ground.call(Vector3(-61.6 + lerpf(7.3, 0.6, i / 59.0), 0, 291 - 7.05))
		smooth = smooth and here - last < 0.16
		last = here
	_check(out, "escalera_a_la_azotea", smooth and is_equal_approx(snappedf(last, 0.01), 3.9), str(last))
	_check(out, "patio_sin_hierba", not (city.get_tree().get_first_node_in_group("meadow") as Meadow).open_at(Vector2(-60, 293)))
	player.global_position = CityLayout.marker_position(GameData.city, "riad")
	var souk := city.get_tree().get_first_node_in_group("souk") as Souk
	Needs.hunger = 30.0
	_check(out, "khadija_te_sienta", str(player.call("interact_hint")).contains("Khadija"), str(player.call("interact_hint")))
	souk.serve(0)
	var once := Needs.hunger
	souk.serve(0)
	_check(out, "un_te_al_dia", once > 40.0 and is_equal_approx(Needs.hunger, once))


func _souk(tree: SceneTree, player: Node3D, out: Array) -> void:
	var stalls: Array = Souk.rules().stalls
	var rug: Dictionary = stalls[1]
	# Regatear con paciencia sale a cuenta; ofrecer siempre una miseria cansa al vendedor.
	var paid := 0
	var state := Souk.deal(rug, 1)
	for _i in 8:
		if Souk.offer(state, Souk.next_offer(state)) == "acepta":
			paid = int(state.price)
			break
	_check(out, "regatear_ahorra", paid >= int(state.floor) and paid < int(rug.ask) * 0.85, "%d de %d" % [paid, int(rug.ask)])
	var mean := Souk.deal(rug, 1)
	var answer := ""
	for _i in 8:
		answer = Souk.offer(mean, 5)
		if answer == "harto":
			break
	_check(out, "ofrecer_miserias_cansa", answer == "harto")
	var honest := range(1, 40).all(func(day: int) -> bool: return stalls.all(func(one: Dictionary) -> bool:
		var try := Souk.deal(one, day)
		Souk.offer(try, 1)
		return int(try.price) >= int(try.floor) and int(try.floor) < int(one.ask)))
	_check(out, "nunca_piden_menos_de_lo_que_aceptan", honest)
	var away := Souk.deal(rug, 1)
	Souk.offer(away, 40)
	var before := int(away.price)
	_check(out, "si_te_vas_te_llaman_una_vez", Souk.leave(away) == "llama" and int(away.price) < before and Souk.leave(away) == "adios")
	var souk := tree.get_first_node_in_group("souk") as Souk
	player.global_position = Vector3(float(rug.at[0]) + 2.0, 0.1, float(rug.at[1]))
	Economy.credit(500, "prueba")
	var cash := Economy.balance
	_check(out, "se_ofrece_la_alfombra", str(player.call("interact_hint")).contains("Alfombra"), str(player.call("interact_hint")))
	souk.use(player.global_position)
	var box := tree.get_first_node_in_group("dialog_box") as DialogBox
	_check(out, "se_abre_el_regateo", box != null and box.is_open())
	if box != null and box.is_open():
		for _i in 8:
			if not souk.owned.is_empty():
				break
			box.choose(1 if box._options.size() == 3 else 0)
		for _i in 6:
			box._finish() if box.is_open() else null
	var laid := tree.get_nodes_in_group("recuerdo").filter(func(node: Node3D) -> bool: return node.visible)
	_check(out, "la_alfombra_llega_a_casa", souk.owned == ["alfombra"] and laid.size() == 1 and Economy.balance < cash and Economy.balance > cash - int(rug.ask), "%s %d" % [str(souk.owned), cash - Economy.balance])
	var saved := souk.export_state()
	souk.import_state({})
	var empty := souk.owned.is_empty()
	souk.import_state(JSON.parse_string(JSON.stringify(saved)))
	_check(out, "las_compras_se_guardan", empty and souk.owned == ["alfombra"] and SaveGame.collect().souk.owned == ["alfombra"])


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("marruecos_" + name, ok, detail))
