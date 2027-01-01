extends RefCounted
## Ladrones, asesino, pistas, detenciones, denuncias falsas y persecución.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Wanted.reset()
	GameClock.frozen = false
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	var town := city.get_node("Neighbors") as Neighbors
	var threat := city.get_node("Threat") as Threat
	var crimes := city.get_node("Crimes") as Crimes
	for node: Node in [town, threat, crimes, city.get_node("StreetLife"), city.get_node("PoliceDirector")]:
		node.set_process(false)
	for _i in 200:
		await tree.physics_frame
		if town.map.ready:
			break
	for node in tree.get_nodes_in_group("vehicle"):
		if node.get("role") == "traffic":
			node.queue_free()
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var box := tree.get_first_node_in_group("dialog_box") as DialogBox
	GameFlow.story.begin_free()
	GameClock.set_hour(11.0)
	for _i in 30:
		threat._relief = 0.0
		threat._keep_guards(1.0)
	crimes.tick(0.01)
	_check(out, "hay_ladrones_y_un_asesino", crimes.thieves.size() == 3 and crimes.killer != "" and not crimes.thieves.has(crimes.killer))
	await _theft(tree, out, crimes, town, player)
	await _killer(tree, out, crimes, town, player)
	_reports(out, crimes, town, threat, box, player)
	await _chase(tree, out, crimes, threat, player)
	_save(out, crimes, town)
	city.queue_free()
	await tree.process_frame
	GameFlow.story.reset()
	Economy.reset()
	Needs.reset()
	Wanted.reset()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("crimen_" + name, ok, detail))


func _spread(town: Neighbors) -> void:
	for i in town.residents.size():
		var one := town.residents[i]
		one.indoors = false
		if one.body.get("riding"):
			one.body.call("ride", false)
		one.body.global_position = Vector3(-110 + i * 9, 0.2, 14.2)
		(one.body.get("brain") as PedestrianBrain).state = "wander"
		one.body.call("disengage")


func _theft(tree: SceneTree, out: Array, crimes: Crimes, town: Neighbors, player: CharacterBody3D) -> void:
	_spread(town)
	Economy.credit(200, "prueba")
	var money := Economy.balance
	var thief := town.by_id(crimes.thieves[0])
	thief.body.global_position = Vector3(-40, 0.2, 30)
	player.global_position = Vector3(-46, 0.2, 30)
	_check(out, "alguien_va_a_robarte", crimes.start_theft(true) and crimes.job.who == thief and thief.away)
	_check(out, "en_la_lista_no_se_nota", town.describe(thief) == "pasea")
	for _i in 60 * 12:
		await tree.physics_frame
		crimes._run_job(1.0 / 60.0)
		if crimes.job.is_empty() or str(crimes.job.stage) != "acecho":
			break
	_check(out, "te_roba_y_huye", Economy.balance < money and str(crimes.job.get("stage", "")) == "huida", "%d %s" % [money - Economy.balance, crimes.job.get("stage", "nada")])
	_check(out, "sabes_quien_es", crimes.hint().contains(thief.name) and MissionManager.active_marker_positions().size() == 1)
	var body: Combatant = crimes.job.body
	player.global_position = body.global_position + Vector3(1.0, 0, 0)
	_check(out, "pegarle_no_es_delito", crimes.excuses())
	for _i in 6:
		if str(crimes.job.get("stage", "")) == "aturdido":
			break
		body.hurt(14.0, player.global_position, true)
	_check(out, "lo_dejas_sin_fuerzas", str(crimes.job.stage) == "aturdido" and str(player.call("interact_hint")).contains("Detener"), str(player.call("interact_hint")))
	var name := thief.name
	crimes.detain()
	_check(out, "lo_detienes_y_recuperas", crimes.job.is_empty() and Economy.balance == money + 40 and thief.name != name and not thief.away, "%d" % (Economy.balance - money))
	_check(out, "siempre_hay_ladrones", crimes.thieves.size() == 3, str(crimes.thieves))
	# Un vecino también puede pararlo.
	crimes.stand_down()
	_spread(town)
	crimes.start_theft(false)
	crimes._snatch(crimes.job.body, crimes.job.victim)
	for _i in 40:
		if crimes.job.is_empty():
			break
		crimes.tackled(town.residents[10])
	_check(out, "un_vecino_puede_atraparlo", crimes.job.is_empty() and town.feed.any(func(line: String) -> bool: return line.contains("atrapado")))
	crimes.cases.clear()
	# A un ladrón no se le puede matar impunemente.
	Wanted.reset()
	var other := town.by_id(crimes.thieves[0])
	other.body.global_position = Vector3(-60, 0.2, 14.2)
	crimes.start_theft(false)
	crimes.known[(crimes.job.who as Resident).id] = true
	(crimes.job.body as Combatant).hurt(999.0, player.global_position, true)
	_check(out, "matarlo_si_es_delito", Wanted.level > 0 and crimes.job.is_empty(), str(Wanted.level))
	Wanted.reset()


func _killer(tree: SceneTree, out: Array, crimes: Crimes, town: Neighbors, player: CharacterBody3D) -> void:
	_spread(town)
	GameClock.set_hour(23.0)
	var who := town.by_id(crimes.killer)
	# El ladrón de la prueba anterior puede seguir en el suelo: no vale como presa.
	var prey := town.residents.filter(func(one: Resident) -> bool: return one != who and crimes._free_to_act(one))[0] as Resident
	who.body.global_position = Vector3(-120, 0.2, -14.2)
	prey.body.global_position = Vector3(-104, 0.2, -14.2)
	player.global_position = Vector3(40, 0.2, 60)
	for guard: Node3D in crimes._guards():
		guard.global_position = Vector3(80, 0.2, 14.2)
	var victim := prey.name
	_check(out, "de_noche_elige_a_quien_esta_a_solas", crimes.start_killing(false) and crimes.job.victim == prey.body)
	for _i in 60 * 25:
		await tree.physics_frame
		crimes._run_job(1.0 / 60.0)
		if crimes.job.is_empty() or str(crimes.job.stage) != "acecho":
			break
	_check(out, "deja_una_pista", crimes.evidence.size() == 1 and str(town.feed.back()).contains(victim), str(crimes.job.get("stage", "nada")))
	_check(out, "nadie_sabe_quien_es", not crimes.known.has(who.id) and crimes.hint() == "")
	crimes._vanish(crimes.job.body)
	_check(out, "vuelve_a_ser_uno_mas", not who.away and who.body.get_node_or_null("Visual") != null)
	player.global_position = crimes.evidence[0].at + Vector3(1, 0, 0)
	_check(out, "aviso_buscar_pistas", str(player.call("interact_hint")).contains("pistas"))
	crimes.take_clue(0)
	_check(out, "la_pista_es_cierta", crimes.clues.size() == 1 and crimes.fits(who))
	for fact in crimes.facts(who):
		if not crimes.clues.has(fact):
			crimes.clues.append(fact)
	var suspects := town.residents.filter(func(one: Resident) -> bool: return crimes.fits(one)).size()
	_check(out, "las_pistas_senalan_a_pocos", suspects >= 1 and suspects <= 3, str(suspects))
	# De día no actúa y con gente cerca tampoco.
	town.residents[(town.residents.find(prey) + 1) % 20].body.global_position = prey.body.global_position + Vector3(3, 0, 0)
	_check(out, "con_compania_estas_a_salvo", not crimes._alone(prey.body, who.body))


func _reports(out: Array, crimes: Crimes, town: Neighbors, threat: Threat, box: DialogBox, player: CharacterBody3D) -> void:
	crimes.stand_down()
	Wanted.reset()
	crimes.call_guard()
	_check(out, "puedes_llamar_siempre", box.is_open() and box._options.size() == 3, str(box._options.size()))
	box._finish()
	crimes._ask_who("robo", 0)
	_check(out, "puedes_denunciar_a_cualquiera", box._options.size() == 8)
	box._finish()
	var innocent := town.residents.filter(func(one: Resident) -> bool: return one.id != crimes.killer and crimes.records.get(one.id, []).is_empty())[0] as Resident
	player.global_position = innocent.body.global_position + Vector3(8, 0, 0)
	_check(out, "sale_una_patrulla", crimes.accuse(innocent, "asesinato") and crimes.cases.size() == 1)
	_check(out, "no_dos_veces", not crimes.accuse(innocent, "asesinato"))
	crimes._close_case(0)
	crimes.false_report(innocent, true)
	_check(out, "mentir_te_pone_en_busca", Wanted.level == 2 and innocent.opinion < 10.0, str(Wanted.level))
	Wanted.reset()
	crimes.false_report(innocent, false)
	_check(out, "o_paga_quien_no_debe", innocent.away and GameFlow.story.mood_id() == "culpa" and town.describe(innocent).contains("calabozo"))
	crimes._run_jail(9999.0)
	_check(out, "y_vuelve", not innocent.away and crimes.jailed.is_empty())
	var who := town.by_id(crimes.killer)
	var name := who.name
	crimes._record(who.id, "asesinato")
	var guard := threat.guards[0]
	for _i in 12:
		# Puede intentar escapar: se insiste hasta que cae.
		if crimes.killer == "":
			break
		if crimes.job.is_empty():
			crimes.cases.clear()
			crimes._send(who, who.body, "asesinato", guard, true)
			guard.global_position = who.body.global_position
			crimes._run_cases(0.01)
		else:
			crimes._caught(who, crimes.job.body, false)
	_check(out, "acertar_acaba_con_el_asesino", crimes.killer == "" and crimes.clues.is_empty() and who.name != name)


func _chase(tree: SceneTree, out: Array, crimes: Crimes, threat: Threat, player: CharacterBody3D) -> void:
	crimes.stand_down()
	Wanted.reset()
	var guard := threat.guards[0]
	player.global_position = Vector3(-50, 0.2, 30)
	guard.global_position = Vector3(-50, 0.2, 38)
	Wanted.commit_crime("theft", true)
	await tree.process_frame
	_check(out, "si_te_ve_la_patrulla_te_busca", Wanted.level >= 2, str(Wanted.level))
	crimes._chase_player(0.1)
	_check(out, "corre_detras_de_ti", guard.mode == "huye" and guard.has_meta("chasing"))
	guard.global_position = player.global_position + Vector3(1.0, 0, 0)
	player.velocity = Vector3.ZERO
	for _i in 20:
		crimes._chase_player(0.1)
	_check(out, "si_te_alcanza_te_detiene", Wanted.level == 0 and player.global_position.distance_to(CityLayout.marker_position(GameData.city, "comisaria")) < 3.0, str(player.global_position))
	crimes._chase_player(0.1)
	_check(out, "y_vuelve_a_su_ronda", guard.mode == "calma")


func _save(out: Array, crimes: Crimes, town: Neighbors) -> void:
	crimes._next_killer = 0
	crimes._choose_killer()
	var who := crimes.killer
	crimes.clues.assign(["es una mujer"])
	var state: Dictionary = JSON.parse_string(JSON.stringify(crimes.export_state()))
	crimes.killer = ""
	crimes.clues.clear()
	crimes.import_state(state)
	_check(out, "se_guarda_el_caso", crimes.killer == who and crimes.clues.size() == 1 and not town.residents.any(func(one: Resident) -> bool: return one.away))
