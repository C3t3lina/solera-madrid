extends RefCounted
## Guardia, caco o vecino: elegir bando, decidir, y que cada decisión traiga algo.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Wanted.reset()
	GameClock.frozen = false
	_data(out)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	var town := city.get_node("Neighbors") as Neighbors
	var threat := city.get_node("Threat") as Threat
	var crimes := city.get_node("Crimes") as Crimes
	var career := GameFlow.career
	career.set_process(false)
	for node: Node in [town, threat, crimes, city.get_node("StreetLife"), city.get_node("PoliceDirector")]:
		node.set_process(false)
	for _i in 200:
		await tree.physics_frame
		if town.map.ready:
			break
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var box := tree.get_first_node_in_group("dialog_box") as DialogBox
	_quiet(out, career)
	await _title(tree, out, career, box, player)
	await _guard(tree, out, career, crimes, town, player, box)
	await _thief(tree, out, career, crimes, town, player, box)
	_consequences(out, career, town, box)
	_sides(out, career)
	_save(out, career)
	_smooth(out)
	box.set("_mode", "")
	career.set_process(true)
	city.queue_free()
	await tree.process_frame
	GameFlow.story.reset()
	career.reset()
	Economy.reset()
	Needs.reset()
	Wanted.reset()
	return out


func _check(out: Array, title: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("bandos_" + title, ok, detail))


## Todas las opciones: algo que pasa ahora, casi siempre algo que pasa después, y efectos que el juego entiende.
func _data(out: Array) -> void:
	var valid := ["say", "now", "later", "p", "hours", "text", "money", "fame", "mood", "hunger", "feel", "opinion", "town", "wanted", "flag", "thief", "role", "merit", "corrupt", "do"]
	var bad: Array = []
	var bare: Array = []
	var cards: Array = (GameData.roles.special as Dictionary).values()
	for role: String in GameData.roles.dilemmas:
		cards.append_array(GameData.roles.dilemmas[role])
	for card: Dictionary in cards:
		for option: Dictionary in card.options:
			if not option.has("later") and not option.has("wanted") and not option.has("role") and not str(card.id) in ["placa", "retirada"]:
				bare.append(card.id)
			for effect: Dictionary in [option] + (option.get("later", []) as Array):
				for key: String in effect:
					if not key in valid:
						bad.append([card.id, key])
				if effect.has("feel") and not GameData.story.feelings.has(effect.feel):
					bad.append([card.id, effect.feel])
				if effect.has("role") and not GameData.roles.roles.has(effect.role):
					bad.append([card.id, effect.role])
	_check(out, "textos_y_efectos_validos", bad.is_empty(), str(bad))
	_check(out, "cada_decision_trae_consecuencia", bare.is_empty(), str(bare))
	_check(out, "siete_decisiones_por_ladron_y_guardia", GameData.roles.dilemmas.guardia.size() >= 7 and GameData.roles.dilemmas.caco.size() >= 7)


func _quiet(out: Array, career: Career) -> void:
	GameFlow.story.begin_free()
	_check(out, "sin_papel_no_molesta", career.role == "" and career.goal() == "" and career.mark() == null)


func _title(tree: SceneTree, out: Array, career: Career, box: DialogBox, player: Node) -> void:
	TitleScreen.start_as("guardia")
	await tree.process_frame
	_check(out, "empiezas_de_guardia", career.role == "guardia" and box.is_open() and not GameFlow.story.scripted())
	_check(out, "llevas_uniforme", str(player.get("_wearing")) == "police" and player.get_node_or_null("Visual") != null)
	box._lines.clear()
	box._finish()
	GameFlow.story._cool = 0.0
	GameClock.frozen = false
	_check(out, "ves_tu_meta", MissionManager.primary_objective().contains("Aspirante"), MissionManager.primary_objective())


func _guard(tree: SceneTree, out: Array, career: Career, crimes: Crimes, town: Neighbors, player: CharacterBody3D, box: DialogBox) -> void:
	GameClock.set_hour(11.0)
	crimes.settle()
	for pick in 2:
		career.start("guardia")
		crimes.job = {}
		var who := town.by_id(crimes.thieves[0])
		var name := who.name
		var other := town.residents.filter(func(one: Resident) -> bool: return one != who and not crimes.thieves.has(one.id))[0] as Resident
		for one: Resident in [who, other]:
			one.away = false
			if one.indoors:
				town._come_out(one)
			one.plan = {}
			one.body.call("disengage")
		who.body.global_position = Vector3(-30, 0.2, 40)
		other.body.global_position = Vector3(-28.8, 0.2, 40)
		player.global_position = Vector3(-90, 0.2, 40)
		await tree.physics_frame
		crimes._begin("robo", who, other.body)
		crimes._snatch(crimes.job.body, other.body)
		if pick == 0:
			_check(out, "la_radio_avisa", crimes.known.has(who.id) and crimes.hint() != "")
		player.global_position = (crimes.job.body as Node3D).global_position + Vector3(1, 0, 0)
		crimes.job.stage = "aturdido"
		GameFlow.story._cool = 0.0
		crimes.detain()
		_check(out, "decides_al_detener_%d" % pick, box.is_open() and box._options.size() == 3)
		var before := career.merit
		box.choose(pick)
		box._reply = ""
		box._finish()
		if pick == 0:
			_check(out, "al_calabozo_da_merito", career.merit == before + 1 and crimes.job.is_empty() and career.pending.size() == 1)
		else:
			_check(out, "soltarlo_lo_devuelve_a_la_calle", crimes.job.is_empty() and who.name == name and not who.away and who.opinion > 60.0, "%s %s" % [who.away, who.opinion])
	career.start("guardia")
	for _i in 3:
		career._on_crime("assault", true)
	_check(out, "corrupto_pierdes_la_placa", career.queue.any(func(item: Dictionary) -> bool: return item.id == "sin_placa") and career.fame < 40.0)
	career.queue.clear()
	career.start("guardia")
	career.add_merit(3)
	_check(out, "asciendes", str(career.rank().name) == "Guardia" and int(career.rank().pay) > 25)


func _thief(tree: SceneTree, out: Array, career: Career, crimes: Crimes, town: Neighbors, player: CharacterBody3D, box: DialogBox) -> void:
	career.start("caco")
	_check(out, "de_caco_sin_uniforme", str(player.get("_wearing")) == "player")
	_check(out, "entre_cacos_no_se_roban", career.spared())
	var who := town.residents[6]
	who.away = false
	if who.indoors:
		town._come_out(who)
	who.plan = {}
	who.body.call("disengage")
	(who.body.get("brain") as PedestrianBrain).state = "wander"
	who.body.global_position = Vector3(-60, 0.2, 44)
	for one in town.residents:
		if one != who:
			one.body.global_position = Vector3(-120, 0.2, 60)
	player.global_position = Vector3(-60, 0.2, 45.2)
	GameFlow.story._cool = 0.0
	_check(out, "sabes_a_quien_robar", career.mark() == who)
	var visual := who.body.get_node("Visual") as Node3D
	visual.rotation.y = 0.0
	var facing := career.steal_chance(who)
	visual.rotation.y = PI
	var behind := career.steal_chance(who)
	_check(out, "por_la_espalda_es_mas_facil", behind > facing + 0.2, "%.2f %.2f" % [facing, behind])
	var money := Economy.balance
	_check(out, "robas", career.steal(0.0) == "hecho" and Economy.balance > money and career.merit == 1)
	await tree.process_frame
	if box.is_open():
		box._finish()
	_check(out, "no_dos_veces_seguidas", career.steal(0.0) == "alerta")
	who.set_meta("robbed_until", 0)
	who.opinion = 60.0
	GameFlow.story._cool = 0.0
	_check(out, "si_te_pillan_lo_pagas", career.steal(1.0) == "pillado" and Wanted.level >= 1 and who.opinion < 40.0, "%s %s" % [Wanted.level, who.opinion])
	Wanted.reset()
	who.set_meta("robbed_until", 0)
	career.queue.clear()
	EventBus.player_arrested.emit()
	_check(out, "detenido_te_interrogan", career.queue.size() == 1)
	var friend := town.by_id(crimes.thieves[0])
	career.apply({"flag": "chivato"}, friend)
	_check(out, "si_delatas_te_roban", not career.spared())


func _consequences(out: Array, career: Career, town: Neighbors, box: DialogBox) -> void:
	box._mode = ""
	career.start("caco")
	var who := town.residents[8]
	who.away = false
	who.opinion = 50.0
	var card := career.dilemma("cartera_c")
	career.decide(card, 0, who)
	_check(out, "queda_apuntada", career.pending.size() == 1 and career.log_book.size() == 1 and career.summary().contains("Aún no"))
	_check(out, "la_consecuencia_tarda", float(career.pending[0].left) >= 25.0)
	career.pending[0].left = 0.0
	Wanted.reset()
	GameFlow.story._cool = 0.0
	var player := career._player()
	player.set("mode", "foot")
	(career._crimes()).job = {}
	career._gap = 0.0
	career.queue.clear()
	var fame := career.fame
	career.tick(0.01)
	_check(out, "llega_y_se_explica", box.is_open() and str(box._words.text if box._words.text != "" else box._beats[0].text).contains("Por lo que decidiste"), str(career.calm()))
	box.choose(0)
	box._finish()
	_check(out, "y_te_cambia_la_fama", career.fame < fame and str(career.log_book[0].result) != "")


func _sides(out: Array, career: Career) -> void:
	career.switch_to("vecino")
	career.fame = 60.0
	career.flags = {}
	career.queue.clear()
	career.apply({"fame": 10}, null)
	_check(out, "buen_vecino_recibe_oferta", career.queue.any(func(item: Dictionary) -> bool: return item.id == "placa"))
	career.switch_to("caco")
	var had := Economy.balance
	career.decide(GameData.roles.special.retirada, 0, null)
	_check(out, "puedes_dejarlo", Economy.balance <= had and career.fame > 80.0)


func _save(out: Array, career: Career) -> void:
	career.switch_to("caco")
	career.merit = 5
	career.pending = []
	career.decide(career.dilemma("perista"), 0, null)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(career.export_state()))
	career.reset()
	career.import_state(saved)
	_check(out, "se_guarda", career.role == "caco" and career.merit == 5 and career.pending.size() == 1 and career.log_book.size() > 0)
	career.pending[0].entry.result = "x"
	_check(out, "la_consecuencia_sigue_en_su_sitio", career.log_book[-1].result == "x")
	career.import_state({})
	_check(out, "partidas_antiguas_sin_papel", career.role == "")


## Con el juego de fondo no se bajan los gráficos.
func _smooth(out: Array) -> void:
	var watch := Smoothness.new()
	GameClock.frozen = false
	watch._idle = 0.0
	var here := watch.playing()
	watch._idle = 60.0
	_check(out, "de_fondo_no_baja_graficos", here and not watch.playing())
	watch.free()
