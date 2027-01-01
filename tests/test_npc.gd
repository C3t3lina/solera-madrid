extends RefCounted
## Personas realistas, multitud, víctimas, testigo, parejas y fauna. Necesita árbol y fotogramas.

func run(tree: SceneTree) -> Array:
	var out: Array = []
	_tiers(out)
	_limits(out)
	_registry(out)
	_look(out)
	_lod(out)
	await _bodies(tree, out)
	await _humanoid(tree, out)
	await _cast(tree, out)
	await _pair(tree, out)
	await _animals(tree, out)
	await _city(tree, out)
	Wanted.reset()
	Hilo.reset()
	return out


func _check(out: Array, title: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check(title, ok, detail))


func _rules() -> Dictionary:
	return GameData.difficulty.get("response", {})


func _tier_id(burst: int, streak: int) -> String:
	return str(_rules().tiers[CasualtyLedger.tier_for(burst, streak, _rules())].id)


func _tiers(out: Array) -> void:
	_check(out, "respuesta_1_a_4_policia", _tier_id(1, 1) == "policia" and _tier_id(4, 4) == "policia")
	_check(out, "respuesta_5_a_10_alerta", _tier_id(5, 5).begins_with("alerta") and _tier_id(10, 10).begins_with("alerta"))
	_check(out, "respuesta_29_seguidas_aun_alerta", _tier_id(1, 29).begins_with("alerta"))
	_check(out, "respuesta_11_de_golpe_militar", _tier_id(11, 11) == "militar")
	_check(out, "respuesta_30_seguidas_militar", _tier_id(1, 30) == "militar")
	var clean := true
	for tier: Dictionary in _rules().tiers:
		var lethal := str(tier.id) == "militar"
		clean = clean and bool(tier.lethal) == lethal
		if str(tier.id).begins_with("alerta"):
			clean = clean and int(tier.level) in [3, 4] and int(tier.ceiling) <= 4
	_check(out, "solo_militar_es_letal", clean)
	var ledger := CasualtyLedger.new()
	for i in 6:
		ledger.register(float(i) * 60.0, _rules())
	_check(out, "victimas_espaciadas_no_son_de_golpe", ledger.burst(300.0, _rules()) == 1 and ledger.streak == 6, "%s %s" % [ledger.burst(300.0, _rules()), ledger.streak])
	ledger.expire(300.0 + float(_rules().streak_reset_seconds) + 1.0, _rules())
	_check(out, "una_pausa_larga_corta_la_racha", ledger.streak == 0)


func _limits(out: Array) -> void:
	Wanted.reset()
	Wanted.ceiling = 3
	for _i in 6:
		Wanted.commit_crime("shooting", true)
	_check(out, "tope_de_busqueda_sin_matanza", Wanted.level == 3, str(Wanted.level))
	Wanted.set_level(5)
	Wanted.commit_crime("theft", true)
	_check(out, "el_tope_no_rebaja", Wanted.level == 5)
	Wanted.reset()
	var brain := PoliceBrain.new()
	var context := {"wanted": 5, "distance": 1.0, "sees": true, "player_speed": 0.0, "lethal": true}
	var order := brain.decide(context)
	_check(out, "orden_letal_no_detiene", bool(order.shoot) and not bool(order.arrest))


func _registry(out: Array) -> void:
	var good := {"id": "x", "adult": true, "license": "CC0-1.0", "author": "a", "source": "b", "path": "res://assets/models/characters/outfits/men_suit.glb"}
	_check(out, "modelo_con_licencia_entra", CharacterModels.problem(good) == "", CharacterModels.problem(good))
	for key: String in ["adult", "license", "author", "source"]:
		var bad := good.duplicate()
		bad.erase(key)
		_check(out, "modelo_sin_%s_no_entra" % key, CharacterModels.problem(bad) != "")


func _look(out: Array) -> void:
	var limits: Dictionary = AnimationBaker.config().look
	var left := HeadLookModifier.solve(Vector3(1, 0, 1), limits)
	_check(out, "mira_a_su_izquierda", left.x > 0.7 and absf(left.y) < 0.01, str(left))
	_check(out, "mirada_con_limite", HeadLookModifier.solve(Vector3(1, 0, -0.1), limits).x <= deg_to_rad(float(limits.yaw_deg)) + 0.001)
	_check(out, "no_gira_la_cabeza_hacia_atras", HeadLookModifier.solve(Vector3(0.1, 0, -1), limits) == Vector2.ZERO)
	var attention := NpcAttention.new()
	attention.notice("player", Vector3(1, 0, 0), 1.0, 10.0)
	attention.notice("noise", Vector3(9, 0, 0), 5.0, 2.0)
	_check(out, "el_ruido_gana_al_jugador", attention.pick(1.0, Vector3.ZERO) == Vector3(9, 0, 0))
	_check(out, "el_ruido_se_olvida", attention.pick(3.0, Vector3.ZERO) == Vector3(1, 0, 0))
	_check(out, "piel_y_ojos_por_nombre", SkinMaterials.kind_of("Skin") == "skin" and SkinMaterials.kind_of("Eye") == "eye" and SkinMaterials.kind_of("Eyebrows") == "" and SkinMaterials.kind_of("Suit") == "")


func _lod(out: Array) -> void:
	_check(out, "lod_por_distancia", CrowdLodManager.level_for(10, 0) == 0 and CrowdLodManager.level_for(25, 1) == 1 and CrowdLodManager.level_for(60, 2) == 2)
	_check(out, "lod_no_parpadea_en_el_limite", CrowdLodManager.level_for(15.5, 0) == 0 and CrowdLodManager.level_for(15.5, 1) == 1)


func _frames(tree: SceneTree, count: int) -> void:
	for _i in count:
		await tree.process_frame


func _spin(skeleton: Skeleton3D, bone: String) -> Quaternion:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).basis.get_rotation_quaternion()


func _bodies(tree: SceneTree, out: Array) -> void:
	var body := Humanoid.build({"outfit": "women_casual"}, 1.7) as NpcRealistic
	tree.root.add_child(body)
	await _frames(tree, 2)
	_check(out, "cuerpo_nativo", body != null and body.tree.tree_root is AnimationNodeStateMachine and body.woman)
	var blend := (body.tree.tree_root as AnimationNodeStateMachine).get_node("Move")
	_check(out, "movimiento_en_blendspace2d", blend is AnimationNodeBlendSpace2D and (blend as AnimationNodeBlendSpace2D).get_blend_point_count() >= 12)
	var skeleton := body.skeleton()
	var knee := skeleton.find_bone("LowerLeg.L")
	var hip := skeleton.find_bone("UpperLeg.L")
	var bone_length := func() -> float: return skeleton.get_bone_global_pose(knee).origin.distance_to(skeleton.get_bone_global_pose(hip).origin)
	var rest_length := skeleton.get_bone_global_rest(knee).origin.distance_to(skeleton.get_bone_global_rest(hip).origin)
	body.pose_at(6.2, 0.3)
	_check(out, "las_piernas_no_se_estiran", absf(float(bone_length.call()) / rest_length - 1.0) < 0.02)
	body.locomote(0.0)
	body.enter("Death")
	for _i in 40:
		body.tree.advance(0.1)
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	_check(out, "caida_llega_al_suelo", head.y < 0.5, str(head))
	body.set_lod(2)
	var light := true
	for node in body.find_children("*", "MeshInstance3D", true, false):
		light = light and (node as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_check(out, "lejos_sin_sombra_ni_mirada", light and not body.look.active and body.ai_interval > 0.2)
	_check(out, "lejos_sin_expresiones", not body.set_expression("scream", 1.0))
	body.set_lod(0)
	_check(out, "cerca_recupera_el_detalle", body.look.active and body.ai_interval == 0.0)
	body.free()


## Esqueleto estándar de Godot (Y arriba), como el de un .glb realista bien importado.
func _humanoid(tree: SceneTree, out: Array) -> void:
	var profile := SkeletonProfileHumanoid.new()
	var skeleton := Skeleton3D.new()
	for i in profile.bone_size:
		skeleton.add_bone(profile.get_bone_name(i))
	for i in profile.bone_size:
		var parent := profile.find_bone(profile.get_bone_parent(i))
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
		skeleton.set_bone_rest(i, profile.get_reference_pose(i))
	skeleton.reset_bone_poses()
	var model := Node3D.new()
	model.add_child(skeleton)
	var mesh := MeshInstance3D.new()
	var faces := ArrayMesh.new()
	faces.add_blend_shape("jawOpen")
	var arrays := PlaneMesh.new().get_mesh_arrays()
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	for key: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
		shape[key] = arrays[key]
	faces.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [shape])
	mesh.mesh = faces
	model.add_child(mesh)
	var body := Humanoid.BASE.instantiate() as NpcRealistic
	_check(out, "acepta_skeletonprofilehumanoid", body.mount(model, 1.75, 1.75))
	tree.root.add_child(body)
	await _frames(tree, 2)
	body.pose_at(0.0, 0.1)
	var hand := skeleton.get_bone_global_pose(skeleton.find_bone("LeftHand")).origin
	var hips := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	_check(out, "humanoide_baja_los_brazos", hand.y < hips.y + 0.25 and hand.x > 0.0, str(hand))
	body.pose_at(1.35, 0.1)
	var first := _spin(skeleton, "LeftUpperLeg")
	body.pose_at(1.35, 0.85)
	_check(out, "humanoide_camina", first.angle_to(_spin(skeleton, "LeftUpperLeg")) > 0.2)
	_check(out, "humanoide_mueve_la_cara", body.set_expression("scream", 1.0) and mesh.get_blend_shape_value(0) == 1.0)
	body.locomote(0.0)
	body.look.target = body.global_position + Vector3(3, 1.6, 3)
	for _i in 5:
		await tree.process_frame
		skeleton.advance(0.4)
	_check(out, "humanoide_mira_al_punto", body.look.yaw > 0.6, str(body.look.yaw))
	body.free()


## Todo el reparto entra, con esqueleto conocido, expresiones y animaciones ya horneadas.
func _cast(tree: SceneTree, out: Array) -> void:
	var ids: Array = []
	for entry: Dictionary in GameData.character_models.models:
		var id := str(entry.id)
		ids.append(id)
		_check(out, "reparto_valido_" + id, CharacterModels.problem(entry) == "", CharacterModels.problem(entry))
		var baked := load(AnimationBaker.baked_path(id)) as AnimationLibrary
		_check(out, "reparto_horneado_al_dia_" + id, baked != null and str(baked.get_meta("recipe", "")) == AnimationBaker.recipe(), "ejecuta tools/bake_characters.gd")
	_check(out, "toda_la_gente", ids.size() == 20 + (GameData.neighbors.newcomers as Array).size(), str(ids.size()))
	var known := true
	for role: String in GameData.character_models.cast:
		for id: String in GameData.character_models.cast[role]:
			known = known and ids.has(id)
	_check(out, "papeles_con_modelo_existente", known)
	# Movimientos capturados: cada persona con el suyo y los pies sin patinar.
	var idles := {}
	var slides: Array = []
	for id: String in ids:
		var body := Humanoid.build({"model": id}, 1.75) as NpcRealistic
		tree.root.add_child(body)
		var bones := body.skeleton()
		var library := body.tree.get_animation_library("")
		idles["%.3f" % library.get_animation("idle").length] = true
		var walk := library.get_animation("walk")
		var foot := bones.find_bone(str(BoneMaps.detect(bones).foot_l))
		# Mientras el pie está atrás y abajo, debe retroceder a la velocidad de la marcha.
		var fastest := 0.0
		var last := INF
		var span := walk.length / 24.0
		for step in 25:
			body.pose_at(1.35, span * step)
			var z := (body.global_transform.affine_inverse() * bones.global_transform * bones.get_bone_global_pose(foot).origin).z
			if last != INF:
				fastest = maxf(fastest, (last - z) / span)
			last = z
		if fastest < 1.0 or fastest > 2.4:
			slides.append("%s %.2f" % [id, fastest])
		body.free()
	# Ojos: se mueven solos, llegan antes que la cabeza y no se salen de la órbita.
	var gazer := Humanoid.build({"model": "rb_male_adult_04"}, 1.77) as NpcRealistic
	tree.root.add_child(gazer)
	await _frames(tree, 2)
	gazer.look.target = gazer.global_position + Vector3(2.0, 1.6, 2.0)
	var lead := false
	var most := 0.0
	for _i in 30:
		await tree.process_frame
		gazer.skeleton().advance(0.03)
		lead = lead or gazer.look._gaze.x > gazer.look.yaw
		most = maxf(most, absf(gazer.look._gaze.x))
	_check(out, "los_ojos_van_por_delante", gazer.look._eyes.size() == 2 and lead and most <= deg_to_rad(24.5), "%.2f" % most)
	var face := ""
	var layers := 0
	for item: Dictionary in gazer._skins:
		var texture := (item.material as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
		if texture != null and texture.resource_path.contains("/faces/"):
			face = "%d" % texture.get_width()
			var pass_on: Material = item.material.next_pass
			while pass_on != null:
				layers += 1
				pass_on = pass_on.next_pass
	_check(out, "cara_a_doble_resolucion", face == "2048", face)
	_check(out, "rizos_con_volumen", layers == 12, str(layers))
	gazer.free()
	# Quien espera saca el móvil o un café, y lo guarda al echar a andar.
	for one: Array in [["rb_male_adult_13", "Phone"], ["rb_female_adult_14", "Drink"]]:
		var idler := Humanoid.build({"model": one[0]}, 1.7) as NpcRealistic
		tree.root.add_child(idler)
		idler.vary(7)
		await _frames(tree, 2)
		idler.enter(one[1])
		for _i in 10:
			idler._process(0.1)
		var bones := idler.skeleton()
		var held := bones.get_node_or_null("HandProp") as HandProp
		var gap := INF
		if held != null:
			held.on_skeleton_update()
			var index := bones.find_bone(str((BoneMaps.detect(bones)).hand_r))
			gap = (held.get_child(0) as Node3D).global_position.distance_to(bones.global_transform * bones.get_bone_global_pose(index).origin)
		_check(out, "lleva_en_la_mano_" + str(one[1]), gap < 0.2, str(gap))
		idler.locomote(1.3)
		for _i in 10:
			idler._process(0.1)
		await _frames(tree, 2)
		_check(out, "lo_guarda_al_andar_" + str(one[1]), idler.state == "Move" and bones.get_node_or_null("HandProp") == null, idler.state)
		idler.free()
	_check(out, "cada_cual_con_su_reposo", idles.size() >= 8, str(idles.size()))
	_check(out, "los_pies_no_patinan", slides.is_empty(), str(slides))
	for id: String in ["rb_medical_female_03", "valid_black_f_2"]:
		var body := Humanoid.build({"model": id}, 1.7) as NpcRealistic
		tree.root.add_child(body)
		await _frames(tree, 2)
		var map := BoneMaps.detect(body.skeleton())
		body.enter("Scream")
		for _i in 20:
			body.tree.advance(0.1)
		var skeleton := body.skeleton()
		var place := func(bone: String) -> Vector3: return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(str(map[bone]))).origin
		var hand: Vector3 = place.call("hand_l")
		var head: Vector3 = place.call("Head")
		_check(out, "grita_con_manos_en_la_cara_" + id, hand.distance_to(head) < 0.32, "%s %s" % [hand, head])
		_check(out, "tiene_cara_" + id, body.set_expression("scream", 1.0) and body.set_expression("kiss", 0.0))
		body.enter("Death")
		for _i in 40:
			body.tree.advance(0.1)
		head = place.call("Head")
		_check(out, "cae_al_suelo_" + id, head.y < 0.5, str(head))
		body.free()


func _actor(tree: SceneTree, outfit: String, at: Vector3) -> Node3D:
	var actor := Node3D.new()
	actor.add_child(Humanoid.build({"outfit": outfit}, 1.75))
	tree.root.add_child(actor)
	actor.global_position = at
	return actor


func _pair(tree: SceneTree, out: Array) -> void:
	var a := _actor(tree, "men_suit", Vector3.ZERO)
	var b := _actor(tree, "women_suit", Vector3(1.5, 0, 0.4))
	var scene := PairScene.new()
	tree.root.add_child(scene)
	await _frames(tree, 2)
	PairScene.body_of(b).adult = false
	_check(out, "pareja_solo_adultos", not scene.start(a, b, PairScene.INTIMATE, 0.05))
	PairScene.body_of(b).adult = true
	var seen := {"dark": -1.0, "done": false}
	scene.blackout.connect(func() -> void: seen.dark = scene.fade.darkness())
	scene.finished.connect(func(completed: bool) -> void: seen.done = completed)
	_check(out, "pareja_empieza", scene.start(a, b, PairScene.INTIMATE, 0.05))
	for _i in 400:
		await tree.process_frame
		if not scene.running:
			break
	_check(out, "pareja_funde_a_negro", float(seen.dark) > 0.99, str(seen.dark))
	_check(out, "pareja_termina_y_devuelve_la_luz", bool(seen.done) and scene.fade.darkness() == 0.0 and PairScene.body_of(a).state == "Move")
	var gap := a.global_position.distance_to(b.global_position)
	_check(out, "pareja_alineada_al_marcador", absf(gap - PairScene.body_of(a).pair_marker.position.length()) < 0.02, str(gap))
	scene.start(a, b, PairScene.KISS, 1.0)
	await _frames(tree, 3)
	scene.cancel()
	_check(out, "pareja_se_puede_cortar", not scene.running and not bool(seen.done) and scene.fade.darkness() == 0.0)
	scene.free()
	a.free()
	b.free()


func _animals(tree: SceneTree, out: Array) -> void:
	for species: String in GameData.animals.species:
		var data := Animal.data_for(species)
		_check(out, "fauna_solo_con_archivo_" + species, Animal.can_spawn(species) == ResourceLoader.exists(str(data.model)))
	var dog := Animal.new()
	dog.species = "perro_beagle"
	dog.position = Vector3(0, 0, 520)
	tree.root.add_child(dog)
	var names: PackedStringArray = dog._player_anim.get_animation_list() if dog._player_anim != null else PackedStringArray()
	_check(out, "perro_con_movimientos", names.has("Walk") and names.has("Run") and names.has("Eat"), str(names))
	dog.free()
	var flock: Array[Animal] = []
	for i in 3:
		var bird := Animal.new()
		bird.species = "paloma"
		bird.position = Vector3(float(i), 0, 500)
		tree.root.add_child(bird)
		flock.append(bird)
	await tree.physics_frame
	flock[0]._flee(Vector3(-2, 0, 500), true)
	_check(out, "bandada_huye_junta", flock.all(func(bird: Animal) -> bool: return bird.state == Animal.State.FLEE))
	var height := flock[2].global_position.y
	for _i in 10:
		await tree.physics_frame
	_check(out, "paloma_levanta_el_vuelo", flock[2].global_position.y > height + 0.2)
	flock[2].tick(30.0)
	_check(out, "paloma_vuelve_a_la_calma", flock[2].state == Animal.State.IDLE)
	for bird in flock:
		bird.free()


## Ciudad de verdad: una víctima, un testigo y los servicios que acuden.
func _city(tree: SceneTree, out: Array) -> void:
	Wanted.reset()
	GameClock.set_hour(22.5)
	var city: Node3D = (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	await _frames(tree, 3)
	var player := tree.get_first_node_in_group("player") as CharacterBody3D
	var response := city.get_node("ResponseDirector")
	var people: Array = tree.get_nodes_in_group("npc").filter(func(node: Node) -> bool: return node.has_method("witness_scream"))
	var victim := people[0] as Node3D
	var woman: Node3D = null
	for node: Node3D in people:
		if node != victim and (node.call("rig") as NpcRealistic).woman:
			woman = node
	_check(out, "hay_testigo_mujer_en_la_calle", woman != null)
	# Los pies tocan el suelo: en la plaza y en la acera, no 37 cm por debajo.
	for place: Array in [[Vector3(-20, 0.6, 30), 0.095], [Vector3(-20, 0.6, 14), 0.21], [Vector3(-20, 0.6, 3), 0.07]]:
		player.global_position = place[0]
		player.velocity = Vector3.ZERO
		for _i in 40:
			await tree.physics_frame
		_check(out, "pies_en_el_suelo_%.2f" % float(place[1]), absf(player.global_position.y - float(place[1])) < 0.03, str(player.global_position))
	player.global_position = Vector3(-60, 0.3, 0)
	victim.global_position = Vector3(-58, 0.2, 0)
	woman.global_position = Vector3(-52, 0.2, 1)
	await tree.physics_frame
	victim.call("hurt", 500.0, player.global_position)
	_check(out, "victima_da_nivel_2", Wanted.level == 2, str(Wanted.level))
	_check(out, "la_mujer_grita", (woman.call("rig") as NpcRealistic).state == "Scream", (woman.call("rig") as NpcRealistic).state)
	var view := tree.root.get_camera_3d()
	_check(out, "la_camara_va_a_ella", view != null and view.get_script() == response.WITNESS_CAMERA)
	var kinds: Array = response.services.map(func(service: Dictionary) -> String: return service.car.model_id)
	_check(out, "de_noche_taxi_vtc_y_sanitarios", kinds.has("taxi") and kinds.has("vtc") and kinds.has("sanitarios"), str(kinds))
	var civilians := func() -> int: return tree.get_nodes_in_group("responder").filter(func(one: Node) -> bool: return one.kind == "civilian").size()
	_check(out, "de_noche_sin_civiles_nuevos", int(civilians.call()) == 0)
	_check(out, "acude_policia", int(response.roster().police) >= 2, str(response.roster()))
	view.call("finish")
	_check(out, "la_camara_vuelve_al_jugador", tree.root.get_camera_3d() == player.get("cam"))
	response.dispatch(victim.global_position, false)
	_check(out, "de_dia_acuden_civiles", int(civilians.call()) == 3, str(civilians.call()))
	for _i in 10:
		response._on_casualty(victim, true)
	_check(out, "once_de_golpe_orden_letal", response.is_lethal() and Wanted.level == 5 and int(response.roster().get("soldier", 0)) > 0)
	city.get_node("PoliceDirector")._match_count(player, 0.1)
	var units: Array = tree.get_nodes_in_group("police").map(func(one: Node) -> String: return str(one.get("unit")))
	_check(out, "llegan_guardias_y_militares", units.has("guard") and units.has("soldier"), str(units))
	Wanted.set_level(0)
	_check(out, "al_perderlos_se_calma", not response.is_lethal() and response.ledger.streak == 0)
	response._on_casualty(victim, false)
	_check(out, "un_atropello_del_trafico_no_te_culpa", Wanted.level == 0)
	tree.root.remove_child(city)
	city.free()
	_check(out, "al_salir_no_queda_tope", Wanted.ceiling == 0 and Wanted.escape_factor == 1.0)
	GameClock.set_hour(16.5)
	await tree.process_frame
