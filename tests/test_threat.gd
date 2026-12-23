extends RefCounted
## Los dos atacantes: se les oye, se les denuncia, el juego decide el resto y morir acaba la partida.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Wanted.reset()
	GameClock.set_hour(11.0)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	var town := city.get_node("Neighbors") as Neighbors
	var threat := city.get_node("Threat") as Threat
	threat.set_process(false)
	town.set_process(false)
	(city.get_node("StreetLife") as Node).set_process(false)
	for _i in 200:
		await tree.physics_frame
		if town.map.ready:
			break
	for node in tree.get_nodes_in_group("vehicle"):
		if node.get("role") == "traffic":
			node.queue_free()
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var box := tree.get_first_node_in_group("dialog_box") as DialogBox
	GameFlow.story.begin()
	threat.tick(1.0)
	_check(out, "la_historia_se_respeta", threat.plotters.is_empty() and threat.phase == "espera")
	GameFlow.story.begin_free()
	GameClock.frozen = false
	GameClock.set_hour(11.0)
	player.global_position = Vector3(-50, 0.2, 30)
	for _i in 30:
		threat.tick(0.25)
	_check(out, "hay_guardia_en_la_calle", threat.guards.size() == 5, str(threat.guards.size()))
	threat.call_guard()
	_check(out, "llamar_sin_motivo_no_hace_nada", not box.is_open())
	await _overhear(tree, out, threat, town, player)
	await _report(tree, out, threat, town, box)
	_fates(tree, out, threat, town, player)
	_targets(tree, out, threat, player)
	_ending(out, threat, player)
	await tree.process_frame
	_check(out, "morir_acaba_la_partida", box.is_open() and box._mode == "dark" and str(box._story.text).contains("matado"), box._story.text)
	city.queue_free()
	await tree.process_frame
	GameFlow.story.reset()
	Economy.reset()
	Needs.reset()
	Wanted.reset()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("amenaza_" + name, ok, detail))


func _clean(threat: Threat) -> void:
	threat.stand_down()
	threat.guards.map(func(one: Combatant) -> void: one.health = 70.0)


func _overhear(tree: SceneTree, out: Array, threat: Threat, town: Neighbors, player: Node3D) -> void:
	_check(out, "dos_personas", threat.start() and threat.plotters.size() == 2 and town.residents.filter(func(one: Resident) -> bool: return one.away).size() == 2)
	for i in 2:
		threat.plotters[i].global_position = player.global_position + Vector3(8.0 + i, 0.1, 0)
		threat.plotters[i].walk_to(threat.plotters[i].global_position)
	for _i in 60 * 20:
		await tree.physics_frame
		threat.tick(1.0 / 60.0)
		if threat.phase == "mecha":
			break
	_check(out, "se_les_oye_de_cerca", threat.heard and threat.phase == "mecha", threat.phase)
	_check(out, "aviso_y_flechas", MissionManager.primary_objective().contains("Guardia") and MissionManager.active_marker_positions().size() == 2)
	_check(out, "pararlos_no_es_delito", threat.excuses())


func _report(tree: SceneTree, out: Array, threat: Threat, _town: Neighbors, box: DialogBox) -> void:
	threat.call_guard()
	_check(out, "puedes_denunciar", box.is_open() and box._options.size() == 4, str(box._options.size()))
	box._guard = 0.0
	box.choose(0)
	await tree.process_frame
	_check(out, "van_a_por_el_primero", threat._hunted.size() == 1 and threat.guards.filter(func(one: Combatant) -> bool: return one.foe == threat.plotters[0]).size() == 2)
	var first := threat.plotters[0]
	for _i in 60 * 60:
		await tree.physics_frame
		threat._chase_suspects()
		if threat.phase != "mecha" or not first.alive():
			break
	_check(out, "lo_alcanzan", not first.alive() or threat.phase == "guardia", "%s %s" % [first.mode, threat.phase])
	if not first.alive() and threat.phase != "resuelto":
		_check(out, "el_juego_decide_el_segundo", (Threat.rules().fates as Dictionary).has(threat.fate), threat.fate)
	_clean(threat)


func _fates(tree: SceneTree, out: Array, threat: Threat, town: Neighbors, player: Node3D) -> void:
	var seen := {}
	threat.helped = true
	for _i in 400:
		seen[threat._pick_fate()] = true
	_check(out, "cinco_destinos_posibles", seen.size() == 5, str(seen.keys()))
	threat.helped = false
	var revenge := false
	for _i in 300:
		revenge = revenge or threat._pick_fate() == "venganza"
	_check(out, "sin_tu_ayuda_no_hay_venganza", not revenge)
	for id: String in Threat.rules().fates:
		player.global_position = Vector3(-50, 0.2, 30)
		if not threat.start():
			_check(out, "destino_" + id, false, "no arranca")
			continue
		threat.heard = true
		threat.phase = "mecha"
		threat.helped = true
		threat.fate = "x"
		threat.plotters[0].hurt(999.0, Vector3.ZERO, true)
		threat.choose_fate(id)
		var other := threat.plotters[1]
		var ok := false
		match id:
			"adelanta":
				ok = threat.phase == "guardia" and other.mode == "lucha"
			"venganza":
				ok = threat.target_for(other, threat.guards) == player
			"huye":
				ok = other.mode == "huye"
			_:
				ok = other.mode == "rendido" and threat.phase == "resuelto"
		_check(out, "destino_" + id, ok, "%s %s" % [other.mode, threat.phase])
		if id == "huye":
			threat._escape(other)
			_check(out, "quien_escapa_sigue_vivo", threat.phase == "resuelto" and town.residents.any(func(one: Resident) -> bool: return one.name == other.display))
		if id == "entrega":
			_check(out, "el_barrio_te_lo_agradece", town.residents[12].opinion > 50.0 or town.residents[13].opinion > 50.0)
		_clean(threat)
	_check(out, "nadie_se_queda_perdido", not town.residents.any(func(one: Resident) -> bool: return one.away) and tree.get_nodes_in_group("npc").size() >= 20)


func _targets(tree: SceneTree, out: Array, threat: Threat, player: Node3D) -> void:
	player.global_position = Vector3(-50, 0.2, 30)
	threat.start()
	threat._attack("")
	var one := threat.plotters[0]
	one.global_position = Vector3(60, 0.2, 14.2)
	threat._battle()
	_check(out, "primero_la_guardia", one.foe is Combatant and (one.foe as Combatant).side == "guard")
	for guard in threat.guards:
		guard.health = 0.0
	threat._battle()
	_check(out, "sin_guardia_van_a_por_la_gente", threat.phase == "civiles" and one.foe != null and one.foe.has_method("follow"))
	for node in tree.get_nodes_in_group("npc"):
		if node.has_method("follow"):
			node.set("health", 0.0)
	_check(out, "al_final_solo_quedas_tu", threat.target_for(one, []) == player)


func _ending(out: Array, threat: Threat, player: Node3D) -> void:
	player.set("invuln", 0.0)
	player.call("apply_damage", 9999.0)
	_check(out, "no_hay_hospital", player.global_position.distance_to(CityLayout.marker_position(GameData.city, "hospital")) > 20.0 and threat._over)
