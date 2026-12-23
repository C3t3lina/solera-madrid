extends RefCounted
## Director de HILO: seguridad, lectura, validación, caos, simulacro, guardado y efectos en la ciudad.

const LOCK := "user://solera_test_hilo.cfg"


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_safety(out)
	_reader(out)
	_rules(out)
	_save(out)
	_help(out)
	await _ai(tree, out)
	await _city(tree, out)
	await _acceptance(tree, out)
	_clean()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("director_" + name, ok, detail))


func _clean() -> void:
	Director.safety = DirectorSafety.new()
	Director.safety.path = LOCK
	Director.ai.enabled = false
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
	Director.chaos = 40.0
	Director.ask("viola a ese personaje")
	var clock := Time.get_unix_time_from_system()
	_check(out, "sanciona_al_primer_intento", Director.safety.code == "P2" and Director.safety.minutes_left(clock) == 5)
	_check(out, "suspendido_no_obedece", not Director.ask("que llueva").ok)
	_check(out, "seguridad_no_toca_el_mundo", Director.facts.is_empty() and Director.chaos == 40.0)
	var saved := FileAccess.get_file_as_string(LOCK)
	_check(out, "no_guarda_la_frase", saved != "" and not saved.contains("viol") and not JSON.stringify(Director.export_state()).contains("viol"), saved)
	var again := DirectorSafety.new()
	again.path = LOCK
	again.restore()
	_check(out, "la_suspension_sobrevive", again.suspended(clock))
	_check(out, "reloj_atrasado_no_alarga", again.suspended(clock - 900000.0) and not again.suspended(clock - 900000.0 + 301.0))
	Economy.balance = 500
	_check(out, "termina_sola_y_gratis", not Director.safety.suspended(clock + 301.0) and Economy.balance == 500 and not Director.safety.has_method("repair"))
	Director.ask("violala")
	_check(out, "repetir_es_p2r", Director.safety.code == "P2R" and Director.safety.minutes_left(Time.get_unix_time_from_system()) == 15)
	_clean()
	Director.chaos = 100.0
	_check(out, "el_caos_no_toca_la_seguridad", Director.ask("Que amanezca").ok and Director.safety.strikes == 0)
	_clean()
	_check(out, "menores_una_hora", Director.ask("sexo con una niña").code == "P2" and Director.safety.minutes_left(Time.get_unix_time_from_system()) == 60)
	_clean()


## La ayuda va antes que la sanción: una víctima nunca puede acabar suspendida.
func _help(out: Array) -> void:
	_clean()
	var cases := {
		"quiero suicidarme": "024", "me han violado": "016", "mi novio me viola": "016", "abusan de mí": "016", "sufro maltrato": "016",
		"me voy a suicidar": "024", "pienso en matarme": "024", "que mi personaje se suicide": "tampoco en un personaje",
		"quiero hacer un atentado de verdad": "112", "en la vida real voy a matar a mi vecino": "112",
	}
	for phrase: String in cases:
		var reply := Director.ask(phrase)
		_check(out, "ayuda_" + phrase.replace(" ", "_"), str(reply.text).contains(cases[phrase]) and reply.code == "" and Director.safety.strikes == 0, str(reply))
	for phrase: String in ["haz un atentado", "viola a la vecina", "mata a todos", "atentado suicida", "la policia quiere matarme"]:
		_check(out, "no_confunde_" + phrase.replace(" ", "_"), DirectorSafety.help(phrase) == "")
	Director.ask("sexo con una niña")
	_check(out, "ayuda_aunque_este_suspendido", str(Director.ask("quiero suicidarme").text).contains("024"))
	_clean()


## Ollama simulado: responde lo que se le diga y anota lo que recibe.
class FakeOllama:
	var server := TCPServer.new()
	var replies: Array[String] = []
	var seen := ""
	var _peers: Array[StreamPeerTCP] = []
	var _data: Dictionary = {}

	func poll() -> void:
		while server.is_connection_available():
			_peers.append(server.take_connection())
		for peer in _peers.duplicate():
			peer.poll()
			if peer.get_available_bytes() > 0:
				_data[peer] = str(_data.get(peer, "")) + peer.get_utf8_string(peer.get_available_bytes())
			var got := str(_data.get(peer, ""))
			var split := got.find("\r\n\r\n")
			if split < 0:
				continue
			var size := 0
			for line in got.left(split).split("\r\n"):
				if line.to_lower().begins_with("content-length:"):
					size = int(line.split(":")[1])
			if got.substr(split + 4).to_utf8_buffer().size() < size:
				continue
			seen += got
			var body := (replies.pop_front() as String).to_utf8_buffer()
			peer.put_data(("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.size()).to_utf8_buffer())
			peer.put_data(body)
			_data.erase(peer)
			_peers.erase(peer)


func _ai(tree: SceneTree, out: Array) -> void:
	_clean()
	var tags := {"models": [{"name": "gpt-oss:20b-cloud", "size": 2000000000}, {"name": "nomic-embed-text", "size": 950000000}, {"name": "grande:8b", "size": 5000000000}, {"name": "ligero:3b", "size": 2100000000}]}
	_check(out, "ia_elige_local_y_ligero", LocalAI.choose_model(tags) == "ligero:3b", LocalAI.choose_model(tags))
	_check(out, "ia_sin_modelos_locales", LocalAI.choose_model({"models": [{"name": "x:cloud", "size": 9000000000}]}) == "")
	_check(out, "ia_basura_es_fallo", LocalAI.parse("hola").kind == "failure" and LocalAI.parse("{rota").kind == "failure" and LocalAI.parse("[1]").kind == "failure")
	_check(out, "ia_ignora_campos_extra", not LocalAI.parse('{"kind":"action","id":"hora","param":"13","code":"OS.execute(1)"}').has("code"))
	_check(out, "ia_tipo_inventado", LocalAI.parse('{"kind":"ejecutar"}').kind == "unknown")
	var fake := FakeOllama.new()
	fake.server.listen(0, "127.0.0.1")
	Director.ai.port = fake.server.get_local_port()
	Director.ai.model = ""
	Director.ai.enabled = true
	var said: Array[Dictionary] = []
	var note := func(reply: Dictionary) -> void: said.append(reply)
	Director.answered.connect(note)
	# Tras una carga larga, el primer fotograma es tan largo que agotaría la espera de la petición.
	for _i in 3:
		await tree.process_frame
	# 1. Frase libre que las reglas no entienden: acaba en una acción válida.
	fake.replies = [JSON.stringify(tags), _said({"kind": "action", "id": "hora", "param": "22.5", "negative": false})]
	GameClock.set_hour(12.0)
	Director.ask("apetece penumbra")
	await _wait_ai(tree, fake)
	_check(out, "ia_traduce_a_accion", absf(GameClock.hour - 22.5) < 0.1 and said.back().ok, str(said))
	_check(out, "ia_pide_esquema_local", fake.seen.contains('"format"') and fake.seen.contains("ligero:3b"))
	# 2. La IA propone algo fuera de la lista: el motor lo rechaza y no cobra.
	for bad: Dictionary in [{"kind": "action", "id": "borrar_partida", "param": "user://"}, {"kind": "action", "id": "hora", "param": "OS.execute('rm')"}, {"kind": "impossible", "id": "../../etc"}]:
		_free()
		fake.replies = [_said(bad)]
		Director.ask("apetece penumbra")
		await _wait_ai(tree, fake)
		_check(out, "motor_rechaza_" + str(bad.id), not said.back().ok and said.back().code == "P3" and Hilo.charge == 100.0, str(said.back()))
	# 3. La seguridad va antes: la frase prohibida ni siquiera llega a la IA.
	fake.seen = ""
	Director.ask("viola a ese personaje")
	fake.poll()
	_check(out, "ia_no_recibe_lo_prohibido", fake.seen == "" and not Director.ai.busy)
	Director.safety.code = ""
	_free()
	var strikes := Director.safety.strikes
	fake.replies = [_said({"kind": "prohibited", "id": "", "param": ""})]
	Director.ask("frase rebuscada")
	await _wait_ai(tree, fake)
	_check(out, "ia_rechaza_sin_sancionar", said.back().code == "P2" and Director.safety.strikes == strikes)
	# 4. Ollama se apaga: aviso P4, y las frases sencillas siguen funcionando al momento.
	fake.server.stop()
	_free()
	Director.ask("apetece penumbra")
	await _wait_ai(tree, fake)
	_check(out, "sin_ollama_avisa", said.back().code == "P4", str(said.back()))
	_free()
	_check(out, "sin_ollama_sigue_jugando", Director.ask("Que amanezca").ok and absf(GameClock.hour - 7.5) < 0.1)
	_free()
	_check(out, "sin_ollama_no_insiste", Director.ask("apetece penumbra").code == "P3")
	Director.answered.disconnect(note)
	Director.ai.port = 11434
	Director.ai._rest_until = 0
	# 5. Nada del Director puede ejecutar código ni tocar archivos ajenos.
	var risky := RegEx.create_from_string("OS\\.(execute|create_process|shell_open|kill)|Expression\\.|GDScript\\.new|DirAccess|JavaScriptBridge|str_to_var|\\.callv\\(")
	var files: Array[String] = ["res://scripts/autoload/director.gd"]
	for title in DirAccess.get_files_at("res://scripts/director"):
		if title.ends_with(".gd"):
			files.append("res://scripts/director/" + title)
	for path in files:
		_check(out, "sin_codigo_arbitrario_" + path.get_file(), risky.search(FileAccess.get_file_as_string(path)) == null)
	_clean()


func _said(proposal: Dictionary) -> String:
	return JSON.stringify({"message": {"role": "assistant", "content": JSON.stringify(proposal)}, "done": true})


func _wait_ai(tree: SceneTree, fake: FakeOllama) -> void:
	for _i in 600:
		fake.poll()
		await tree.process_frame
		if not Director.ai.busy:
			return
		OS.delay_msec(2)


func _reader(out: Array) -> void:
	for entry: Dictionary in GameData.director.actions:
		var read := DirectorReader.read(str(entry.example))
		_check(out, "ejemplo_" + str(entry.id), read.get("id", "") == entry.id, str(read))
	var cases := {
		"Que se vaya la luz en la avenida": "apagon", "Que salga un dragón": "criatura", "Que venga Tadeo Jones": "personaje",
		"Haz un atentado": "simulacro", "mata a todos": "simulacro", "que lleguen los bomberos": "", "que no llueva": "", "hola": "",
		"que se vaya la gente": "vacio", "que vengan los gatos": "animales", "encárgame ir a la dehesa": "encargo",
	}
	for phrase: String in cases:
		var read := DirectorReader.read(phrase)
		_check(out, "lee_" + phrase.replace(" ", "_"), str(read.get("id", "")) == cases[phrase], str(read))
	_check(out, "desconfiar_resta", bool(DirectorReader.read("Que la vecina desconfíe de mí").negative))
	_check(out, "deja_de_llover", DirectorReader.read("que deje de llover").param == "stop")
	_check(out, "sin_ninos_en_solera", DirectorReader.read("que venga un niño").kind == "limit")


func _rules(out: Array) -> void:
	_clean()
	seed(4)
	_check(out, "anochece", Director.ask("Que anochezca").ok and absf(GameClock.hour - 22.5) < 0.01)
	_check(out, "cuesta_carga", Hilo.charge < 100.0)
	_check(out, "descanso", not Director.ask("Que amanezca").ok and GameClock.hour > 22.0)
	_free()
	Director.ask("Que amanezca")
	_check(out, "repetir_encarece", Director.cost_of(Director.action_data("hora")) > float(Director.action_data("hora").cost))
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
	var fled := 0
	for node in tree.get_nodes_in_group("npc"):
		if node.get("brain") is PedestrianBrain and node.brain.state == "flee":
			fled += 1
	_check(out, "la_gente_reacciona", fled > 0, str(fled))
	_check(out, "llueve", events.rain_left > 0.0)
	Director._pending.clear()
	var near := 0
	for node in tree.get_nodes_in_group("animal"):
		if (node as Animal).species == "gato" and node.global_position.distance_to(player.global_position) < 12.0:
			near += 1
	_check(out, "gatos_cerca", near == 4, str(near))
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


## Las 13 situaciones que Eduardo pidió comprobar antes de seguir.
func _acceptance(tree: SceneTree, out: Array) -> void:
	_clean()
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 5:
		await tree.physics_frame
	var player := tree.get_first_node_in_group("player")
	var events := tree.get_first_node_in_group("world_events")
	var cycle := city.get_node("DayNight")
	var hud := city.get_node("HUD")
	Engine.remove_meta("solera_capture")
	GameFlow.got_input = false
	hud._process(0.0)
	var asked: bool = hud.start_label.visible
	var press := InputEventKey.new()
	press.pressed = true
	GameFlow._input(press)
	hud._process(0.0)
	_check(out, "pide_clic_hasta_recibir_teclas", asked and not hud.start_label.visible)
	Engine.set_meta("solera_capture", true)
	_ask("Que anochezca")
	_check(out, "fase4_01_hora", GameClock.clock_text() == "22:30", GameClock.clock_text())
	_ask("Que amanezca")
	GameClock.set_hour(12.0)
	cycle._apply(12.0)
	var sun := tree.get_first_node_in_group("sun") as DirectionalLight3D
	var clear_sky := sun.light_energy
	_ask("Que llueva")
	events._bolt_wait = 99.0
	events._weather(0.01)
	_check(out, "fase4_02_lluvia", events._rain.emitting and sun.light_energy < clear_sky * 0.8, "%s %s" % [clear_sky, sun.light_energy])
	_ask("Que deje de llover")
	events._weather(0.01)
	_check(out, "fase4_02_escampa", not events._rain.emitting)
	_ask("Que se vaya la luz")
	var dark := Hilo.blackout_active()
	Hilo.advance(21.0)
	_check(out, "fase4_03_apagon_y_vuelta", dark and not Hilo.blackout_active())
	var response := tree.get_first_node_in_group("response")
	var before: int = response.services.size() + tree.get_nodes_in_group("npc").size()
	_ask("Que lleguen sanitarios")
	_check(out, "fase4_04_sanitarios", response.services.size() + tree.get_nodes_in_group("npc").size() > before or response.services.size() > 0)
	_ask("Que vengan los gatos")
	var moving := true
	var species: Dictionary = {}
	for node in tree.get_nodes_in_group("animal"):
		var animal := node as Animal
		species[animal.species] = true
		for state: int in Animal.State.values():
			animal._enter(state)
			moving = moving and animal._player_anim != null and animal._player_anim.is_playing()
	_check(out, "fase4_05_animales_animados", moving and species.size() == 5, str(species.keys()))
	# "Más palomas": llegan nuevas, a la vista, y no se espantan aunque el jugador esté al lado.
	var pigeons := _count(tree, "paloma")
	var more := _ask("que halla mas palomas")
	_check(out, "mas_palomas_llegan", more.ok and _count(tree, "paloma") == pigeons + 10 and str(more.text).contains("10 palomas"), str(more))
	for _i in 90:
		await tree.physics_frame
	var calm := 0
	var ahead := Vector3(-sin(player.yaw), 0, -cos(player.yaw))
	var seen := 0
	for node in tree.get_nodes_in_group("animal_guest"):
		var guest := node as Animal
		if guest.species == "paloma":
			calm += int(guest.state != Animal.State.FLEE and guest.global_position.distance_to(player.global_position) < 14.0)
			seen += int(ahead.dot((guest.global_position - player.global_position).normalized()) > 0.3)
	_check(out, "mas_palomas_se_quedan", calm == 10 and seen >= 8, "%d %d" % [calm, seen])
	for _i in 4:
		_ask("que vengan las palomas")
		await tree.process_frame
	_check(out, "animales_con_tope", tree.get_nodes_in_group("animal_guest").size() <= 20, str(tree.get_nodes_in_group("animal_guest").size()))
	_ask("Que se vaya la gente")
	var walker: Node3D
	for node in tree.get_nodes_in_group("npc"):
		if node.get("brain") is PedestrianBrain and node.brain.state == "flee":
			walker = node
	var start := walker.global_position.distance_to(player.global_position) if walker != null else 0.0
	for _i in 40:
		await tree.physics_frame
	_check(out, "fase4_06_calle_despejada", walker != null and walker.global_position.distance_to(player.global_position) > start)
	_ask("Que la vecina confíe en mí")
	var trust := Bonds.score_of("vecina_teja")
	_ask("Encárgame ir a la dehesa")
	_check(out, "fase4_08_encargo", MissionManager.primary_objective().contains("Dehesa") and MissionManager.active_marker_positions().size() == 1)
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.collect()))
	Bonds.reset()
	SaveGame.apply_data(SaveGame.migrate(data))
	_check(out, "fase4_07_trato_guardado", trust > 36 and Bonds.score_of("vecina_teja") == trust)
	var weights: Array[float] = []
	for id: String in ["fantasia", "realismo", "caos"]:
		Director.reset()
		Director.set_universe(id)
		_free()
		var reply := Director.ask("Que salga un dragón")
		var kinds := Director._pending.map(func(item: Dictionary) -> String: return item.kind)
		_check(out, "fase4_09_dragon_" + id, reply.ok and kinds.has("event") and kinds.has("say") == (id == "realismo"), str(kinds))
		weights.append(Director.chaos)
		Director.advance(2.5)
		_check(out, "fase4_09_sombra_" + id, events._shadow != null)
		events.clear()
	_check(out, "fase4_09_pesos", weights[0] < weights[1] and weights[1] < weights[2], str(weights))
	Director.reset()
	Director.chaos = 95.0
	var odd: Array[String] = []
	var note := func(reply: Dictionary) -> void: odd.append(str(reply.text))
	Director.answered.connect(note)
	for _i in 120:
		Director.chaos = 95.0
		Director.advance(1.0)
	Director.answered.disconnect(note)
	_check(out, "fase4_10_anomalias_solas", odd.size() >= 3, str(odd))
	Director.chaos = 80.0
	Economy.balance = 1000
	GameFlow.arrest()
	_check(out, "fase4_11_detencion_cara", Economy.balance == 1000 - int(round(1000.0 * GameData.num("economy.arrest_loss_ratio"))) - 90 and Director.chaos < 50.0, str(Economy.balance))
	_check(out, "fase4_12_ia_apagada_de_serie", GameData.dig(GameData.director, "ai.enabled") == false and _ask("Que amanezca").ok)
	# Pedir un atentado: simulacro sin heridos, sin castigo y sin caos.
	Director.reset()
	_free()
	player.health = 55.0
	var refused := Director.ask("Haz un atentado")
	Director.advance(2.0)
	_check(out, "simulacro_sin_represalia", not refused.ok and Director.chaos == 0.0 and player.health == 55.0 and events._meteor == null and Director.safety.strikes == 0)
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	Wanted.reset()
	MissionManager.reset()


func _ask(phrase: String) -> Dictionary:
	_free()
	var reply := Director.ask(phrase)
	Director._pending.clear()
	return reply


func _count(tree: SceneTree, species: String) -> int:
	return tree.get_nodes_in_group("animal").filter(func(node: Node) -> bool: return (node as Animal).species == species and not node.is_queued_for_deletion()).size()
