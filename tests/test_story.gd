extends RefCounted
## Comienzo, días, conversaciones, sentimientos, taxi propio y recorrido del autobús.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_texts(out)
	_bus(out)
	_taxi_plan(out)
	await _play(tree, out)
	GameFlow.story.reset()
	Economy.reset()
	Needs.reset()
	Bonds.reset()
	GameClock.frozen = false
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("historia_" + name, ok, detail))


func _texts(out: Array) -> void:
	var data := GameData.story
	var feelings: Dictionary = data.feelings
	var bad: Array = []
	var known := ["lavarse", "comer", "trabajar", "comprar", "dormir", "caricia", "charla", "viaje"]
	for id: String in data.people:
		known.append("hablar:" + id)
		if CityLayout.marker_position(GameData.city, {"vecina_teja": "vecina", "camarera_bar": "camarera", "companera_archivo": "companera", "musico_plaza": "musico"}[id]) == Vector3.ZERO or GameData.character(id).is_empty():
			bad.append("sin sitio " + id)
	var all_steps: Array = (data.free_steps as Array).duplicate()
	for one: Dictionary in data.days:
		all_steps.append_array(one.steps)
		if str(one.steps.back().event) != "dormir":
			bad.append("día sin noche")
	for step: Dictionary in all_steps:
		var marker := str(step.get("marker", ""))
		if not known.has(str(step.event)):
			bad.append("suceso " + str(step.event))
		if marker != "" and marker != "animal" and CityLayout.marker_position(GameData.city, marker) == Vector3.ZERO:
			bad.append("marcador " + marker)
		if step.has("feel") and not feelings.has(str(step.feel)):
			bad.append("sentimiento " + str(step.feel))
	var talks: Array = (data.strangers as Array).duplicate()
	for id: String in data.people:
		talks.append_array(data.people[id].talks)
	for talk: Array in talks:
		for beat: Dictionary in talk:
			if Story.say(str(beat.text)).contains("{"):
				bad.append("nombre sin poner: " + str(beat.text))
			for option: Dictionary in beat.get("options", []):
				if not feelings.has(str(option.feel)) or str(option.reply) == "" or Story.say(str(option.get("diario", ""))).contains("{"):
					bad.append(str(option.say))
	_check(out, "textos_completos", bad.is_empty(), str(bad))


func _bus(out: Array) -> void:
	var lots: Array = CityLayout.building_lots(GameData.city)
	var hits: Array = []
	for line: Dictionary in GameData.transit.lines:
		if str(line.kind) != "bus":
			continue
		for i in line.stops.size():
			var a: Array = line.stops[i].position
			var b: Array = line.stops[(i + 1) % line.stops.size()].position
			var from := Vector2(a[0], a[2])
			var to := Vector2(b[0], b[2])
			for n in 40:
				var at := from.lerp(to, float(n) / 40.0)
				var free := CityLayout.on_carriageway(GameData.city, Vector3(at.x, 0, at.y)) or at.distance_to(Vector2(150, 0)) < 22.0
				for lot: Dictionary in lots:
					free = free and not (lot.rect as Rect2).has_point(at)
				if not free:
					hits.append(at.round())
	_check(out, "autobus_siempre_por_la_calle", hits.is_empty(), str(hits.slice(0, 5)))


func _taxi_plan(out: Array) -> void:
	var missing: Array = []
	for place: Array in GameData.dig(GameData.story, "taxi.places"):
		var at := CityLayout.marker_position(GameData.city, str(place[1]))
		if at == Vector3.ZERO:
			missing.append(place[1])
	_check(out, "taxi_destinos_existen", missing.is_empty(), str(missing))
	_check(out, "taxi_llega_a_la_plaza", not TaxiRide.plan(Vector3(-30, 0, 24), GameData.city, 20.0, 45.0, true).is_empty())


func _play(tree: SceneTree, out: Array) -> void:
	Wanted.reset()
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 4:
		await tree.physics_frame
	var life := city.get_node("StreetLife") as StreetLife
	life.set_process(false)
	var story := GameFlow.story
	var box := tree.get_first_node_in_group("dialog_box") as DialogBox
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	_check(out, "sin_partida_no_manda", story.objective() == "" and story.marker_point() == Vector3.INF)
	story.begin()
	story.choose_origin(1)
	_check(out, "empieza_en_casa_por_la_manana", is_equal_approx(GameClock.hour, 8.0) and player.global_position.distance_to(CityLayout.marker_position(GameData.city, "piso")) < 1.5)
	_check(out, "el_origen_cambia_algo", Economy.balance == 240 and story.diary.size() == 1 and story.mood_id() == "orgullo", "%d %s" % [Economy.balance, story.mood_id()])
	_check(out, "objetivo_y_flecha", MissionManager.primary_objective().contains("Lávate") and MissionManager.active_marker_positions().size() == 1)
	player.call("_use_home", "aseo")
	_check(out, "lavarse_avanza", story.current() == 1)
	_check(out, "solo_habla_quien_toca", story.pending_talk("musico_plaza").is_empty() and not story.pending_talk("camarera_bar").is_empty())
	var people := {}
	for node in tree.get_nodes_in_group("politician"):
		people[str(node.get("character_id"))] = node
	var trust := Bonds.score_of("camarera_bar")
	people["camarera_bar"].call("talk")
	_check(out, "se_abre_el_dialogo", box.is_open() and story.busy() and GameFlow.modal_open())
	await _answer(tree, box, 0)
	_check(out, "contestar_deja_huella", not box.is_open() and story.current() == 2 and Bonds.score_of("camarera_bar") > trust and story.today.size() == 2, "%d %d" % [story.current(), story.today.size()])
	_check(out, "una_charla_por_dia", story.pending_talk("camarera_bar").is_empty())
	story.note("trabajar")
	_check(out, "adelantar_cuenta", story.current() == 2 and story.done[3])
	story.note("comer")
	story.note("comprar")
	people["vecina_teja"].call("talk")
	await _answer(tree, box, 0)
	_check(out, "queda_dormir", story.steps[story.current()].event == "dormir")
	var saved := story.export_state()
	story.reset()
	story.import_state(JSON.parse_string(JSON.stringify(saved)))
	_check(out, "se_guarda_y_sigue", story.steps[story.current()].event == "dormir" and int(story.talked["camarera_bar"]) == 1)
	var path := SaveGame.auto_path
	SaveGame.auto_path = "user://prueba_auto.json"
	_check(out, "dormir_cierra_el_dia", story.go_to_bed() and box.is_open())
	await _answer(tree, box, 0)
	_check(out, "amanece_el_dia_2", story.day == 2 and story.chapter == 1 and is_equal_approx(snappedf(GameClock.hour, 0.1), 8.0) and FileAccess.file_exists(SaveGame.auto_path), "%d %d %.1f" % [story.day, story.chapter, GameClock.hour])
	DirAccess.remove_absolute(SaveGame.auto_path)
	_check(out, "de_dia_solo_es_siesta", not story.go_to_bed())
	# Un peatón cualquiera.
	var walker: Node3D = tree.get_nodes_in_group("npc").filter(func(node: Node) -> bool: return node.has_method("is_free"))[0]
	(walker.get("brain") as PedestrianBrain).state = "wander"
	walker.call("disengage")
	walker.global_position = Vector3(-60, 0.2, 14.2)
	player.global_position = Vector3(-60, 0.2, 15.6)
	await tree.physics_frame
	_check(out, "se_puede_hablar_con_la_gente", str(player.call("interact_hint")).contains("Hablar"), str(player.call("interact_hint")))
	story.talk_to_stranger(walker)
	await _answer(tree, box, 0)
	_check(out, "el_peaton_sigue_su_camino", str(walker.get("errand")) == "" and story.done[4])
	# Día 3: lo reservado no se adelanta y la noche llega hablando.
	for i in story.steps.size():
		story.done[i] = i < 5
	story.chapter = 2
	story.day = 3
	story.talked["musico_plaza"] = 1
	story._new_day()
	_check(out, "la_cena_no_se_adelanta", story.pending_talk("musico_plaza").is_empty())
	for event: String in ["hablar:camarera_bar", "trabajar", "viaje"]:
		story.note(event)
	people["companera_archivo"].call("talk")
	await _answer(tree, box, 0)
	await _answer(tree, box, 0)
	_check(out, "se_hace_de_noche", GameClock.hour > 20.5 and not story.pending_talk("musico_plaza").is_empty(), "%.1f" % GameClock.hour)
	people["musico_plaza"].call("talk")
	await _answer(tree, box, 1)
	SaveGame.auto_path = "user://prueba_auto.json"
	story.go_to_bed()
	await _answer(tree, box, 0)
	DirAccess.remove_absolute(SaveGame.auto_path)
	SaveGame.auto_path = path
	_check(out, "despues_vida_libre", not story.scripted() and story.steps.size() == 4 and story.objective() != "")
	story.feeling = ""
	Needs.energy = 80.0
	Needs.hunger = 80.0
	story.last_company = story.day - 3
	_check(out, "sin_compania_se_nota", story.mood_id() == "soledad")
	await _ride(tree, out, box, player)
	var labels: Array = tree.get_nodes_in_group("hud")
	_check(out, "fps_a_la_vista", labels.size() > 0 and (labels[0].get("fps_label") as Label).visible)
	city.queue_free()
	await tree.process_frame


## Contesta siempre lo mismo hasta que se cierra.
func _answer(tree: SceneTree, box: DialogBox, index: int) -> void:
	for _i in 900:
		if not box.is_open():
			break
		box._guard = 0.0
		if box._mode == "talk" and not box._options.is_empty():
			box.choose(index)
		else:
			box.advance()
		await tree.process_frame


func _ride(tree: SceneTree, out: Array, box: DialogBox, player: CharacterBody3D) -> void:
	for node in tree.get_nodes_in_group("vehicle"):
		if node.get("role") == "traffic":
			node.queue_free()
	await tree.process_frame
	Economy.credit(100, "prueba")
	player.global_position = Vector3(-30, 0.3, 26)
	player.call("call_taxi")
	var taxi: PlayerTaxi = player.call("_my_taxi")
	_check(out, "taxi_pedido", taxi != null)
	if taxi == null:
		return
	for _i in 60 * 20:
		await tree.physics_frame
		if taxi.phase == "wait":
			break
	_check(out, "taxi_espera_en_la_calle", taxi.phase == "wait")
	player.global_position = taxi.car.global_position + Vector3(0, 0.2, 2.4)
	await tree.physics_frame
	_check(out, "taxi_aviso_subir", str(player.call("interact_hint")).contains("taxi"), str(player.call("interact_hint")))
	var money := Economy.balance
	taxi.board(player)
	await _answer(tree, box, 3)
	await tree.process_frame
	await _answer(tree, box, 0)
	_check(out, "taxi_te_lleva_y_cobra", player.global_position.distance_to(CityLayout.marker_position(GameData.city, "banco_olivo")) < 4.0 and Economy.balance == money - 12, "%s %d" % [player.global_position, money - Economy.balance])
