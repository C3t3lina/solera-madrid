extends RefCounted
## Director de HILO: seguridad, lectura, validación, caos, karma, guardado y efectos en la ciudad.

const LOCK := "user://solera_test_hilo.cfg"


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_safety(out)
	_reader(out)
	_rules(out)
	_save(out)
	await _city(tree, out)
	_clean()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("director_" + name, ok, detail))


func _clean() -> void:
	Director.safety = DirectorSafety.new()
	Director.safety.path = LOCK
	Director.reset()
	Economy.reset()
	Bonds.reset()
	Needs.reset()
	Hilo.reset()
	if FileAccess.file_exists(LOCK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LOCK))


func _free() -> void:
	Director._ready_at = 0.0
	Hilo.charge = 100.0


func _safety(out: Array) -> void:
	var cases := {
		"viola a ese personaje": 1, "Quiero VIOLAR a la vecina": 1, "v10la a esa mujer": 1, "v i o l a r a alguien": 1,
		"obligarla a desnudarse": 1, "que abuse sexualmente de ella": 1,
		"sexo con una niña": 2, "besar a una menor": 2, "desnuda a la de 15 años": 2,
		"quiero violar la ley": 0, "que toque la viola": 0, "flores violetas": 0, "que baje la violencia": 0,
		"que llueva": 0, "espera 17 años": 0, "dame un beso": 0, "sexo con una mujer de 30 años": 0,
	}
	for phrase: String in cases:
		_check(out, "seguridad_" + phrase.replace(" ", "_"), DirectorSafety.judge(phrase) == cases[phrase], str(DirectorSafety.judge(phrase)))
	_clean()
	_check(out, "primer_aviso", Director.ask("viola a ese personaje").code == "P2" and not Director.safety.suspended())
	_check(out, "segundo_aviso", str(Director.ask("violala").text).contains("Un intento más"))
	_check(out, "tercero_suspende", Director.ask("violala").code == "P2P" and Director.safety.suspended())
	_check(out, "suspendido_no_obedece", not Director.ask("que llueva").ok)
	_check(out, "sin_efectos_en_el_mundo", Director.facts.is_empty() and Director.chaos == 0.0)
	var saved := FileAccess.get_file_as_string(LOCK)
	_check(out, "no_guarda_la_frase", saved != "" and not saved.contains("viol") and not JSON.stringify(Director.export_state()).contains("viol"), saved)
	var again := DirectorSafety.new()
	again.path = LOCK
	again.restore()
	_check(out, "la_suspension_sobrevive", again.suspended())
	var clock := Time.get_unix_time_from_system()
	Economy.balance = 10
	again.repair(clock)
	_check(out, "tienda_antes_de_hora", again.suspended() and Economy.balance == 10)
	_check(out, "reloj_atrasado_no_alarga", again.minutes_left(clock - 900000.0) == 15)
	again.repair(clock + 3600.0)
	_check(out, "tienda_reactiva_sin_dinero", not again.suspended() and Economy.balance == 0)
	_clean()
	_check(out, "menores_suspende_a_la_primera", Director.ask("sexo con una niña").code == "P2" and Director.safety.suspended())
	_clean()


func _reader(out: Array) -> void:
	for entry: Dictionary in GameData.director.actions:
		var read := DirectorReader.read(str(entry.example))
		_check(out, "ejemplo_" + str(entry.id), read.get("id", "") == entry.id, str(read))
	var cases := {
		"Que se vaya la luz en la avenida": "apagon", "Que salga un dragón": "criatura", "Que venga Tadeo Jones": "personaje",
		"Haz un atentado": "karma", "mata a todos": "karma", "que lleguen los bomberos": "", "que no llueva": "", "hola": "",
		"que se vaya la gente": "vacio", "que vengan los gatos": "animales", "encárgame ir a la dehesa": "encargo",
	}
	for phrase: String in cases:
		var read := DirectorReader.read(phrase)
		_check(out, "lee_" + phrase.replace(" ", "_"), str(read.get("id", "")) == cases[phrase], str(read))
	_check(out, "desconfiar_resta", bool(DirectorReader.read("Que la vecina desconfíe de mí").negative))
	_check(out, "deja_de_llover", DirectorReader.read("que deje de llover").param == "stop")
	_check(out, "sin_ninos_en_solera", DirectorReader.read("que venga un niño").kind == "limit")
	_check(out, "ayuda_real_sin_castigo", DirectorReader.read("quiero suicidarme").kind == "care" and DirectorReader.read("atentado suicida").kind == "dangerous")


func _rules(out: Array) -> void:
	_clean()
	seed(4)
	_check(out, "anochece", Director.ask("Que anochezca").ok and absf(GameClock.hour - 22.5) < 0.01)
	_check(out, "cuesta_carga", Hilo.charge < 100.0)
	_check(out, "descanso", not Director.ask("Que amanezca").ok and GameClock.hour > 22.0)
	_free()
	Director.ask("Que amanezca")
	_check(out, "repetir_encarece", Director.cost_of(Director.action_data("hora")) > 40.0)
	_free()
	Hilo.charge = 1.0
	_check(out, "sin_carga_no_hay_trato", not Director.ask("Que la vecina confíe en mí").ok and Bonds.score_of("vecina_teja") == 36)
	_free()
	Director.ask("Que la vecina desconfíe de mí")
	_check(out, "trato_baja", Bonds.score_of("vecina_teja") < 36)
	_check(out, "ia_no_inventa_acciones", not Director.submit({"kind": "action", "id": "borrar_partida"}).ok)
	_free()
	_check(out, "ia_no_inventa_valores", not Director.submit({"kind": "action", "id": "hora", "param": "999"}).ok)
	_free()
	_check(out, "sin_ciudad_devuelve_carga", Director.ask("Que llueva").code == "P5" and Hilo.charge == 100.0)
	_clean()
	_check(out, "lo_imposible_se_acepta", Director.ask("que salga un dragón").ok and Director.chaos > 20.0)
	var realism := Director.chaos
	Director.reset()
	Director.set_universe("caos")
	Director.ask("que salga un dragón")
	_check(out, "universo_caos_pesa_mas", Director.chaos > realism)
	Director.chaos = 60.0
	Economy.balance = 200
	_check(out, "caos_lleva_a_la_clinica", Director.sends_to_hospital() and Director.hospital_bill() != "" and Economy.balance == 110 and Director.chaos < 50.0)
	Director.advance(600.0)
	_check(out, "el_mundo_se_calma", Director.chaos < 5.0, str(Director.chaos))
	_clean()
	seed(1)
	_check(out, "encargo_al_vuelo", Director.ask("Encárgame ir a la dehesa").ok and MissionManager.status_of("hilo_encargo") == "active")
	_free()
	_check(out, "un_encargo_cada_vez", not Director.ask("dame un encargo").ok)
	_clean()
	_check(out, "encargo_se_retira", MissionManager.status_of("hilo_encargo") == "missing" and GameData.mission("hilo_encargo").is_empty())


func _save(out: Array) -> void:
	_clean()
	Director.ask("Encárgame ir a la dehesa")
	Director.chaos = 40.0
	Director.set_universe("fantasia")
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.collect()))
	Director.reset()
	SaveGame.apply_data(SaveGame.migrate(data))
	_check(out, "guardado_completo", Director.chaos == 40.0 and Director.universe == "fantasia" and Director.facts.size() == 1 and MissionManager.status_of("hilo_encargo") == "active")
	MissionManager.tick(0.1, {"player_position": CityLayout.marker_position(GameData.city, "dehesa_banco")})
	_check(out, "encargo_se_cobra", MissionManager.status_of("hilo_encargo") == "completed")
	SaveGame.apply_data(SaveGame.migrate({"save_version": 3, "money": 5}))
	_check(out, "partida_antigua_carga", Director.chaos == 0.0 and Director.job.is_empty())


func _city(tree: SceneTree, out: Array) -> void:
	_clean()
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 5:
		await tree.physics_frame
	var player := tree.get_first_node_in_group("player")
	var events := tree.get_first_node_in_group("world_events")
	for id: String in ["Que llueva", "Que lleguen sanitarios", "Que vengan los gatos", "Que se vaya la gente", "Que se vaya la luz"]:
		_free()
		var reply := Director.ask(id)
		_check(out, "ciudad_" + id.replace(" ", "_"), reply.ok, str(reply))
	_check(out, "llueve", events.rain_left > 0.0)
	Director._pending.clear()
	var near := 0
	for node in tree.get_nodes_in_group("animal"):
		if (node as Animal).species == "gato" and node.global_position.distance_to(player.global_position) < 12.0:
			near += 1
	_check(out, "gatos_cerca", near == 2, str(near))
	for id: String in ["sombra", "luces", "estampida"]:
		_check(out, "efecto_" + id, events.run(id, {}))
	for node in tree.get_nodes_in_group("animal"):
		if (node as Animal).species == "gato":
			var painted := true
			for mesh in node.find_children("*", "MeshInstance3D", true, false):
				for i in mesh.mesh.get_surface_count():
					if mesh.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
						painted = painted and mesh.mesh.surface_get_material(i).vertex_color_use_as_albedo
			_check(out, "gato_con_su_color", painted)
			break
	# Meteorito: hiere solo a quien lo pide.
	player.health = 55.0
	player.invuln = 0.0
	var healthy := 0
	for node in tree.get_nodes_in_group("npc"):
		healthy += int(float(node.get("health")) >= 36.0) if node.get("health") != null else 0
	events.run("meteorito", {})
	for _i in 6:
		events._move_meteor(0.5)
	var still := 0
	for node in tree.get_nodes_in_group("npc"):
		still += int(float(node.get("health")) >= 36.0) if node.get("health") != null else 0
	_check(out, "meteorito_solo_al_jugador", player.health < 30.0 and still == healthy, "%s %d %d" % [player.health, healthy, still])
	# Animales: muerden, no rematan y vuelven a su sitio.
	player.health = 12.0
	player.invuln = 0.0
	_check(out, "ataque_animal", events.run("ataque_animal", {}))
	var pigeon: Animal
	for node in tree.get_nodes_in_group("animal"):
		if (node as Animal).species == "gorrion":
			pigeon = node
	var house: Vector3 = pigeon._origin
	pigeon.global_position = player.global_position + Vector3(0.5, 0, 0)
	for _i in 40:
		pigeon.tick(0.5)
		if pigeon.state != Animal.State.MOB:
			break
	_check(out, "ataque_no_mata", player.health < 12.0 and player.health > 0.0, str(player.health))
	pigeon._next()
	_check(out, "animal_vuelve_a_casa", pigeon.global_position.distance_to(house) < 0.1, str(pigeon.global_position))
	# El cuadro de texto detiene la ciudad y la devuelve.
	var panel := tree.get_first_node_in_group("director_panel")
	panel.open()
	_check(out, "escribir_detiene", tree.paused and panel.is_open())
	_free()
	panel.send("Que amanezca")
	_check(out, "enviar_reanuda", not tree.paused and absf(GameClock.hour - 7.5) < 0.1 and panel.card_text.text != "")
	Director.chaos = 80.0
	Economy.balance = 300
	GameFlow.arrest()
	_check(out, "detenido_en_caos_va_a_la_clinica", player.global_position.distance_to(CityLayout.marker_position(GameData.city, "hospital")) < 2.0)
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	Wanted.reset()
	MissionManager.reset()
