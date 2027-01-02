extends RefCounted
## Vecinos que deciden solos, se cuentan cosas y cambian con lo que haces.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Wanted.reset()
	GameClock.frozen = true
	GameClock.set_hour(11.0)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	var town := city.get_node("Neighbors") as Neighbors
	for _i in 200:
		await tree.physics_frame
		if town.map.ready:
			break
	town.set_process(false)
	(city.get_node("StreetLife") as Node).set_process(false)
	_map(out, town)
	_people(out, town)
	_choices(tree, out, town)
	_between(out, town)
	_you(tree, out, town)
	await _walk(tree, out, town)
	await _talk(tree, out, town)
	_initiative(tree, out, town)
	_help(out)
	_hilo(tree, out, town)
	await _visit(tree, out, town)
	await _car_first(tree, out, town)
	await _run(tree, out)
	_save(out, town)
	city.queue_free()
	await tree.process_frame
	GameFlow.story.reset()
	Economy.reset()
	Needs.reset()
	GameClock.frozen = false
	Wanted.reset()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("vecinos_" + name, ok, detail))


func _map(out: Array, town: Neighbors) -> void:
	_check(out, "mapa_listo", town.map.ready)
	var way := town.map.path(Vector3(-30, 0, 30), Vector3(-24.2, 0, -13.1))
	var zebra := false
	for i in way.size() - 1:
		var a := way[i]
		var b := way[i + 1]
		if a.z > 0.0 and b.z <= 0.0:
			zebra = absf(a.lerp(b, a.z / maxf(a.z - b.z, 0.01)).x + 30.0) < 3.5
	_check(out, "cruza_por_el_paso", way.size() > 2 and zebra, str(way))
	var around := town.map.path(Vector3(-36, 0, 15.2), Vector3(-36, 0, 25))
	var length := 0.0
	for i in around.size() - 1:
		length += around[i].distance_to(around[i + 1])
	_check(out, "rodea_la_casa", not around.is_empty() and length + around[0].distance_to(Vector3(-36, 0, 15.2)) > 11.0, "%.1f" % length)
	var unreachable: Array = []
	for kind: String in GameData.neighbors.places:
		for pair: Array in GameData.neighbors.places[kind]:
			var at := Vector3(pair[0], 0, pair[1])
			var spot := town.map.snap(at)
			if spot == Vector3.INF or spot.distance_to(at) > 4.0 or town.map.path(Vector3(-60, 0, 14.2) if at.z < 100.0 else Vector3(-114, 0, 153.8), at).is_empty():
				unreachable.append([kind, pair])
	_check(out, "todos_los_sitios_se_alcanzan", unreachable.is_empty(), str(unreachable))


func _people(out: Array, town: Neighbors) -> void:
	var names := {}
	for one in town.residents:
		names[one.name] = true
	_check(out, "cada_uno_con_su_nombre", town.residents.size() == int(GameData.street_life.pedestrians_per_route) * (GameData.city.ped_routes as Array).size() + (GameData.neighbors.newcomers as Array).size() and names.size() == town.residents.size(), str(names.size()))


## Deja a uno en blanco para medir una sola causa.
func _blank(one: Resident) -> void:
	one.needs = {"hambre": 10.0, "sueno": 10.0, "compania": 10.0}
	one.traits = {"sociable": 0.5, "curioso": 0.5, "generoso": 0.5, "valiente": 0.5, "nocturno": 0.0}
	one.shift = [0, 0]
	one.bonds = {}
	one.knows = []
	one.waits = {}
	one.plan = {}
	one.mood = 70.0
	one.opinion = 50.0


func _best(town: Neighbors, one: Resident) -> String:
	return str(town.options(one)[0].act)


func _choices(tree: SceneTree, out: Array, town: Neighbors) -> void:
	for animal in tree.get_nodes_in_group("animal"):
		animal.free()
	for one in town.residents:
		_blank(one)
	var one := town.residents[0]
	one.body.global_position = Vector3(-30, 0.2, 14.2)
	_check(out, "sin_nada_que_hacer_pasea", _best(town, one) == "pasear", str(town.options(one)))
	one.needs.hambre = 90.0
	_check(out, "con_hambre_va_a_comer", _best(town, one) == "comer")
	one.shift = [9, 13]
	one.needs.hambre = 40.0
	_check(out, "en_su_turno_trabaja", _best(town, one) == "trabajar")
	one.shift = [0, 0]
	GameClock.set_hour(23.0)
	_check(out, "de_noche_a_casa", _best(town, one) == "casa")
	one.traits.nocturno = 1.0
	_check(out, "el_trasnochador_no", _best(town, one) != "casa")
	GameClock.set_hour(11.0)
	var friend := town.residents[1]
	friend.body.global_position = Vector3(-24, 0.2, 14.2)
	one.bonds[friend.id] = 80.0
	one.needs.compania = 95.0
	_check(out, "a_solas_busca_a_su_amigo", _best(town, one) == "buscar" and str(town.options(one)[0].with) == friend.id)
	one.needs.compania = 10.0
	one.bonds[friend.id] = 12.0
	one.traits.generoso = 1.0
	_check(out, "generoso_se_disculpa", _best(town, one) == "disculparse")
	one.traits.generoso = 0.4
	_check(out, "orgulloso_no", _best(town, one) != "disculparse")
	var fallen := Node3D.new()
	one.body.get_parent().add_child(fallen)
	town.events.append({"at": Vector3(-20, 0, 14), "kind": "caido", "left": 30.0, "body": fallen})
	one.traits.generoso = 0.9
	one.traits.valiente = 0.9
	one.bonds = {}
	_check(out, "valiente_ayuda_al_caido", _best(town, one) == "ayudar")
	one.traits = {"sociable": 0.5, "curioso": 0.1, "generoso": 0.1, "valiente": 0.1, "nocturno": 0.0}
	_check(out, "miedoso_no_se_acerca", _best(town, one) != "ayudar")
	town.events.clear()
	fallen.free()


func _between(out: Array, town: Neighbors) -> void:
	var a := town.residents[2]
	var b := town.residents[3]
	a.bonds[b.id] = 20.0
	b.bonds[a.id] = 20.0
	_check(out, "enfadados_discuten", town.subject_for(a, b) == "discusion")
	var peace := town.residents[4]
	for one: Resident in [a, b, peace]:
		one.body.global_position = Vector3(-60 + one.id.to_int() * 3, 0.2, 14.2)
		one.traits.generoso = 0.2
	peace.traits.generoso = 0.95
	a.bonds[b.id] = 34.0
	b.bonds[a.id] = 34.0
	town.chat_done(a.body, b.body, "discusion", true)
	_check(out, "alguien_va_a_poner_paz", str(peace.plan.get("act", "")) == "mediar", str(peace.plan))
	town._mediate(peace, a)
	_check(out, "y_la_pone", a.bond(b.id) >= 42.0 and str(town.feed.back()).contains(peace.name))
	town.chat_done(a.body, b.body, "paces", true)
	_check(out, "paces_curan", a.bond(b.id) == 58.0)
	a.traits = {"sociable": 1.0, "curioso": 0.5, "generoso": 1.0, "valiente": 0.5, "nocturno": 0.0}
	b.traits = {"sociable": 0.1, "curioso": 0.5, "generoso": 0.1, "valiente": 0.5, "nocturno": 0.0}
	_check(out, "no_todos_congenian", Neighbors.affinity(a, b) < -10.0 and Neighbors.affinity(a, a) > 8.0)
	a.knows = [{"hecho": "robo", "propio": true}]
	var before := b.opinion
	town.chat_done(a.body, b.body, "rumor", true)
	_check(out, "los_rumores_corren", b.opinion < before and b.knows.size() == 1 and not b.knows[0].propio)


func _you(tree: SceneTree, out: Array, town: Neighbors) -> void:
	for one in town.residents:
		_blank(one)
	var player := tree.get_first_node_in_group("player") as Node3D
	player.global_position = Vector3(-40, 0.2, 14.2)
	var victim := town.residents[0]
	var near := town.residents[1]
	var far := town.residents[2]
	victim.body.global_position = Vector3(-41, 0.2, 14.2)
	near.body.global_position = Vector3(-50, 0.2, 14.2)
	far.body.global_position = Vector3(80, 0.2, 14.2)
	victim.body.call("hurt", 5.0, player.global_position, true)
	_check(out, "pegar_se_recuerda", victim.opinion < 5.0 and near.opinion < 40.0 and far.opinion == 50.0, "%d %d %d" % [victim.opinion, near.opinion, far.opinion])
	_check(out, "quien_te_teme_no_quiere_hablar", str(town.beats_for(victim)[0].options[0].do) == "perdon")
	(victim.body.get("brain") as PedestrianBrain).state = "wander"
	GameClock.frozen = false
	town._greet_after = 0.0
	near.opinion = 80.0
	near.body.global_position = Vector3(-46, 0.2, 14.2)
	(near.body.get("brain") as PedestrianBrain).state = "wander"
	_check(out, "quien_te_aprecia_se_acerca", _best(town, near) == "saludar", str(town.options(near)[0]))
	near.bonds[far.id] = 10.0
	near.traits.generoso = 0.2
	near.opinion = 52.0
	_check(out, "te_piden_un_favor", _best(town, near) == "pedir")
	near.plan = {"act": "pedir", "with": ""}
	town.answered(near, town.beats_for(near)[0].options[0])
	_check(out, "llevas_un_recado", town.messages.get(far.id, "") == near.id)
	far.bonds[near.id] = 10.0
	var deliver: Array = town.beats_for(far)[0].options.filter(func(option: Dictionary) -> bool: return str(option.do) == "entregar")
	town.answered(far, deliver[0])
	town.talk_over(far)
	_check(out, "el_recado_los_junta", str(far.plan.get("act", "")) == "disculparse" and town.messages.is_empty(), str(far.plan))
	GameClock.frozen = true


func _walk(tree: SceneTree, out: Array, town: Neighbors) -> void:
	for one in town.residents:
		_blank(one)
	for node in tree.get_nodes_in_group("vehicle"):
		if node.get("role") == "traffic":
			node.queue_free()
	await tree.process_frame
	var one := town.residents[5]
	one.body.global_position = Vector3(-40, 0.2, 15.0)
	town.begin(one, {"act": "comer", "score": 90.0, "at": Vector3(-24.2, 0.1, -13.1), "with": ""})
	var arrived := false
	for _i in 60 * 45:
		await tree.physics_frame
		town._carry_on(one, 1.0 / 60.0)
		if str(one.plan.get("stage", "")) == "estar":
			arrived = true
			break
	_check(out, "llega_andando_al_bar", arrived and one.body.global_position.distance_to(Vector3(-24.2, 0.1, -13.1)) < 1.5, str(one.body.global_position))
	one.shift = [9, 13]
	one.body.global_position = one.job + Vector3(2, 0.1, 0)
	town.begin(one, {"act": "trabajar", "score": 90.0, "at": one.job, "with": ""})
	for _i in 60 * 8:
		await tree.physics_frame
		town._carry_on(one, 1.0 / 60.0)
		if one.indoors:
			break
	_check(out, "entra_a_trabajar", one.indoors and not one.body.visible and town.describe(one) == "está trabajando")
	GameClock.set_hour(13.5)
	town._carry_on(one, 0.1)
	_check(out, "sale_al_acabar", not one.indoors and one.body.visible)


func _talk(tree: SceneTree, out: Array, town: Neighbors) -> void:
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var box := tree.get_first_node_in_group("dialog_box") as DialogBox
	var one := town.residents[6]
	_blank(one)
	one.opinion = 70.0
	one.body.global_position = Vector3(-20, 0.2, 14.2)
	(one.body.get("brain") as PedestrianBrain).state = "wander"
	player.global_position = Vector3(-20, 0.2, 15.8)
	await tree.physics_frame
	_check(out, "ves_como_se_llama", str(player.call("interact_hint")).contains(one.name), str(player.call("interact_hint")))
	GameFlow.story.begin_free()
	_check(out, "vida_libre_sin_ordenes", GameFlow.story.objective() == "" and not GameFlow.story.go_to_bed())
	GameFlow.story.talk_to_stranger(one.body)
	var options: Array = box._options
	var invite := options.find_custom(func(option: Dictionary) -> bool: return str(option.get("do", "")) == "quedar")
	box._guard = 0.0
	box.choose(invite)
	for _i in 600:
		if not box.is_open():
			break
		box._guard = 0.0
		box.advance()
		await tree.process_frame
	_check(out, "acepta_y_va_al_bar", str(one.plan.get("act", "")) == "contigo", str(one.plan))
	one.plan.stage = "estar"
	one.body.global_position = Vector3(-24.2, 0.2, -13.1)
	player.global_position = Vector3(-23, 0.2, -13.6)
	var before := one.opinion
	town._carry_on(one, 0.02)
	_check(out, "ir_cuenta", one.opinion > before and GameFlow.story.today.size() == 1)
	one.opinion = 40.0
	_check(out, "puede_decir_que_no", not town.accepts(one))


func _save(out: Array, town: Neighbors) -> void:
	var one := town.residents[7]
	one.opinion = 91.0
	one.learn("caricia", true)
	var state: Dictionary = JSON.parse_string(JSON.stringify(town.export_state()))
	one.opinion = 50.0
	one.knows = []
	town.import_state(state)
	_check(out, "te_recuerdan_al_cargar", one.opinion == 91.0 and one.knows.size() == 1)


## Lo que empiezan ellos, sin que nadie lo pida.
func _initiative(tree: SceneTree, out: Array, town: Neighbors) -> void:
	for one in town.residents:
		_blank(one)
		one.indoors = false
		one.body.call("disengage")
		(one.body.get("brain") as PedestrianBrain).state = "wander"
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	player.global_position = Vector3(-40, 0.2, 30)
	var a := town.residents[0]
	var b := town.residents[1]
	a.body.global_position = Vector3(-38, 0.2, 31)
	b.body.global_position = Vector3(-37, 0.2, 31)
	a.bonds[b.id] = 5.0
	b.bonds[a.id] = 5.0
	_check(out, "llegan_a_las_manos", town.start_brawl(a, b) and town.lively() and str(town.feed.back()).contains("manos"))
	_check(out, "puedes_separarlos", str(player.call("interact_hint")).contains("Separarlos"), str(player.call("interact_hint")))
	town.separate()
	_check(out, "y_se_calman", town.brawl.is_empty() and a.bond(b.id) == 40.0 and a.opinion > 55.0)
	GameClock.set_hour(18.0)
	town.start_party(a)
	b.traits.sociable = 1.0
	_check(out, "una_fiesta_atrae", _best(town, b) == "fiesta", _best(town, b))
	town.party_left = 0.0
	town.events.clear()
	GameFlow.story._cool = 0.0
	GameClock.frozen = false
	Wanted.reset()
	b.opinion = 5.0
	b.learn("agresion", true)
	_check(out, "quien_te_vio_te_denuncia", _best(town, b) == "denunciarte", _best(town, b))
	town._report_player(b)
	_check(out, "y_vienen_a_por_ti", Wanted.level == 2)
	Wanted.reset()
	b.opinion = 60.0
	b.knows = []
	town._last_pulse = ""
	var started := town.pulse()
	_check(out, "si_no_pasa_nada_empieza_algo", started != "", started)
	_check(out, "piensan_en_voz_alta", town.murmur(a).length() > 3)
	GameClock.frozen = true
	Wanted.reset()


func _help(out: Array) -> void:
	_check(out, "los_botones_a_la_vista", KeyHints.KEYS.any(func(row: Array) -> bool: return row[0] == "F") and KeyHints.alert_text(["pelea"]).contains("golpear") and KeyHints.alert_text(["usar"]) == "")
	_check(out, "baja_graficos_paso_a_paso", Smoothness.lower_than("alto") == "medio" and Smoothness.lower_than("medio") == "bajo" and Smoothness.lower_than("bajo") == "")
	var watch := Smoothness.new()
	for _i in 9:
		watch.note_second(60.0)
	_check(out, "si_va_fluido_no_toca_nada", watch.note_second(60.0) == "" and watch.average() == 60.0)
	watch.free()


## Lo que Eduardo le pidió a HILO y no hacía, y todo lo nuevo.
func _hilo(tree: SceneTree, out: Array, town: Neighbors) -> void:
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	player.global_position = Vector3(-40, 0.2, 30)
	GameFlow.story._cool = 0.0
	GameClock.set_hour(18.0)
	_check(out, "entiende_un_sol", DirectorReader.read("que haga un sol espectacular").get("id", "") == "sol")
	_check(out, "entiende_dos_cosas", DirectorReader.read_all("que llueva y que vengan perros").map(func(item: Dictionary) -> String: return str(item.id)) == ["tormenta", "animales"])
	var who := town.residents[3]
	_check(out, "entiende_nombres", DirectorReader.read("que venga %s" % who.name).get("param", "") == who.name)
	var failed: Array = []
	for phrase: String in ["que haga sol", "dame dinero", "dame de comer", "cúrame", "que corra más rápido", "dame un coche", "que venga la gente", "que haya una fiesta", "que se enamoren dos vecinos", "que se peleen dos vecinos", "que venga %s" % who.name]:
		for one in town.residents:
			_blank(one)
			one.away = false
			if one.indoors:
				town._come_out(one)
			one.body.call("disengage")
			(one.body.get("brain") as PedestrianBrain).state = "wander"
		for i in 6:
			town.residents[i].body.global_position = Vector3(-46 + i * 2.0, 0.2, 36)
		town.brawl = {}
		Hilo.charge = Hilo.charge_max
		Director._ready_at = 0.0
		var reply := Director.ask(phrase)
		if not bool(reply.get("ok", false)):
			failed.append([phrase, reply.get("text", "")])
	_check(out, "hilo_hace_lo_que_pides", failed.is_empty(), str(failed))
	_check(out, "quien_llamas_viene", str(who.plan.get("act", "")) == "saludar", str(who.plan))
	who.body.global_position = Vector3(-110, 0.2, 36)
	town.asked("vecino", who.name)
	_check(out, "quien_llamas_aparece_cerca", who.body.global_position.distance_to(player.global_position) < 31.0, str(who.body.global_position))
	_check(out, "lo_pedido_sale_en_el_mapa", (tree.get_first_node_in_group("world_events").call("pin_spots") as Array).size() >= 2)
	var panel := tree.get_first_node_in_group("director_panel")
	panel.call("open")
	Input.action_press("move_left")
	panel.call("close")
	_check(out, "escribir_no_mueve", not Input.is_action_pressed("move_left"))
	_check(out, "el_coche_es_tuyo", tree.get_nodes_in_group("vehicle").any(func(node: Node) -> bool: return node.get("role") == "gift") and not WitnessQuery.theft_is_illegal("gift", false))
	_check(out, "nombres_que_no_existen", not bool(Director.submit({"kind": "action", "id": "vecino", "param": "Nadie"}).get("ok", true)))
	town.brawl = {}
	Director.reset()


## Con hambre también se corre: antes el juego lo impedía sin decir por qué.
func _run(tree: SceneTree, out: Array) -> void:
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	player.global_position = Vector3(-60, 0.2, 40)
	player.set("boost", 0.0)
	player.set("yaw", 0.0)
	Needs.hunger = 5.0
	Needs.energy = 60.0
	Needs.hygiene = 5.0
	GameFlow.story._cool = 0.0
	player.set("stamina", player.get("max_stamina"))
	Input.action_press("run")
	Input.action_press("move_forward")
	for _i in 25:
		await tree.physics_frame
	var fast := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("run")
	for _i in 25:
		await tree.physics_frame
	var slow := Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	_check(out, "con_hambre_tambien_corres", fast > 4.8 and slow < 3.2, "%.1f %.1f" % [fast, slow])
	var start := Needs.hunger
	Needs.hunger = 62.0
	Needs.apply_minutes(180.0)
	_check(out, "el_hambre_da_tiempo_a_jugar", Needs.hunger > 35.0, "%.0f" % Needs.hunger)
	Needs.hunger = start
	await tree.physics_frame


## Llamar a alguien desde el piso: entra. Con la puerta cerrada, espera fuera.
func _visit(tree: SceneTree, out: Array, town: Neighbors) -> void:
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var home := CityLayout.marker_position(GameData.city, "piso")
	player.global_position = home + Vector3(0.5, 0.15, 0.0)
	for shut: bool in [false, true]:
		Needs.flat_locked = shut
		for one in town.residents:
			_blank(one)
			one.plan = {}
			one.body.call("disengage")
			one.body.global_position = Vector3(-120, 0.2, 60)
		var who := town.residents[4]
		who.body.global_position = home + Vector3(12.0, 0.1, 3.0)
		town.asked("vecino", who.name)
		var want := "espera" if shut else "estar"
		for _i in 900:
			await tree.physics_frame
			town._carry_on(who, 1.0 / 60.0)
			if str(who.plan.get("stage", "")) == want:
				break
		_check(out, "te_espera_en_la_puerta" if shut else "entra_en_tu_piso", str(who.plan.get("stage", "")) == want and town.in_flat(who.body.global_position) != shut, "%s %s" % [who.plan.get("stage", ""), who.body.global_position])
		if not shut:
			_check(out, "en_casa_hablas_con_la_visita", str(player.call("interact_hint")).contains(who.name), str(player.call("interact_hint")))
		if shut:
			player.global_position = who.body.global_position + Vector3(1.5, 0, 0)
			town._carry_on(who, 0.1)
			_check(out, "al_salir_te_habla", str(who.plan.get("stage", "")) == "estar", str(who.plan))
			_check(out, "cuenta_como_espera", town.waiting_for(player))
		town._drop(who, 0.0)
	Needs.flat_locked = false


## Junto a tu coche, la E sube aunque haya gente. El de otro no se roba si alguien te está hablando.
func _car_first(tree: SceneTree, out: Array, town: Neighbors) -> void:
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
	car.role = "gift"
	car.position = Vector3(-60, 0.6, 40)
	tree.get_first_node_in_group("world_events").get_parent().add_child(car)
	await tree.physics_frame
	var who := town.residents[4]
	player.global_position = car.global_position + Vector3(0, -0.4, 3.1)
	who.body.global_position = player.global_position + Vector3(1.2, 0, 0.6)
	who.plan = {"act": "saludar", "stage": "estar", "score": 130.0, "left": 9.0}
	_check(out, "tu_coche_va_primero", str(player.call("interact_hint")).contains("Subir al coche"), str(player.call("interact_hint")))
	car.role = "parked"
	_check(out, "no_robas_si_te_hablan", not str(player.call("interact_hint")).contains("coche"), str(player.call("interact_hint")))
	who.plan = {}
	_check(out, "avisa_de_que_es_robo", str(player.call("interact_hint")).contains("Robar"), str(player.call("interact_hint")))
	car.queue_free()
	await tree.physics_frame
