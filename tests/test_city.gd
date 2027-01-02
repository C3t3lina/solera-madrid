extends RefCounted
## Edificios, vehículos y música.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_music(out)
	_vehicles(tree, out)
	_pavement(out)
	_detailed(out)
	_meadow(tree, out)
	await _buildings(tree, out)
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("ciudad_" + name, ok, detail))


func _music(out: Array) -> void:
	_check(out, "encuentra_canciones", MusicPlayer.find_tracks("res://assets/audio/kenney").size() >= 10)
	_check(out, "sin_carpeta_no_falla", MusicPlayer.find_tracks("res://no_existe").is_empty())
	var player := MusicPlayer.new()
	player.player = AudioStreamPlayer.new()
	player.tracks = ["a", "b", "c"]
	var heard := {}
	for _i in 3:
		heard[player.next_track()] = true
	_check(out, "suenan_todas_antes_de_repetir", heard.size() == 3)
	player.volume = 0.0
	_check(out, "volumen_cero_devuelve_ambiente", not player.has_music())
	# La radio: siguiente, anterior, apagar y el nombre de lo que suena.
	var tree := Engine.get_main_loop() as SceneTree
	var radio := MusicPlayer.new()
	tree.root.add_child(radio)
	radio.set_process(false)
	radio.tracks = MusicPlayer.find_tracks("res://assets/audio/kenney").slice(0, 4)
	radio.volume = 0.5
	_check(out, "el_titulo_sale_del_archivo", MusicPlayer.title_of("res://assets/audio/music/Solera, Dos_Orillas.mp3") == "Solera, Dos Orillas")
	var first := radio.skip()
	var second := radio.skip()
	_check(out, "pasa_a_la_siguiente", first != "" and second != "" and first != second and radio.player.playing and radio.current_title() == second, "%s %s" % [first, second])
	_check(out, "vuelve_a_la_anterior", radio.back() == first and radio.skip() == second)
	_check(out, "la_radio_se_apaga", not radio.toggle() and not radio.player.playing and not radio.has_music() and radio.current_title() == "")
	_check(out, "y_se_enciende", radio.toggle() and radio.has_music() and radio.skip() != "")
	radio.tracks.clear()
	_check(out, "sin_canciones_no_falla", radio.skip() == "" and radio.back() == "")
	radio.free()
	player.player.free()
	player.free()


func _vehicles(tree: SceneTree, out: Array) -> void:
	var looks: Dictionary = GameData.vehicles.looks
	for id: String in looks:
		var body := VehicleModel.body(looks[id], Color.RED)
		_check(out, "vehiculo_" + id, body != null and body.get_meta("skin") is ShaderMaterial)
		if body != null:
			body.free()
	var kinds := {}
	for seed in 40:
		kinds[VehicleModel.spec("berlina", "traffic", seed).body] = true
	_check(out, "trafico_variado", kinds.size() >= 4, str(kinds.keys()))
	var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
	tree.root.add_child(car)
	var wheels := car.find_children("*", "VehicleWheel3D", true, false)
	var dressed := wheels.filter(func(wheel: Node) -> bool: return wheel.get_child_count() == 1).size()
	_check(out, "cuatro_ruedas_que_giran", wheels.size() == 4 and dressed == 4)
	car._set_brake_lights(true)
	_check(out, "luz_de_freno", car.skin.get_shader_parameter("brake") == 1.0)
	car.free()
	var bus := preload("res://scripts/transit/carrier.gd").new()
	tree.root.add_child(bus)
	bus.setup({"kind": "bus", "name": "L1", "stops": [{"position": [0, 0.5, 0]}, {"position": [60, 0.5, 0]}]})
	bus.global_position = Vector3(5, 0.5, 0)
	bus.index = 1
	var before: Basis = bus._hubs[0].basis
	for _i in 60:
		bus.tick(0.05)
	_check(out, "autobus_rueda_y_encara", bus._hubs.size() == 4 and bus._hubs[0].basis != before and (-bus.global_basis.z).dot(Vector3.RIGHT) > 0.98, str(-bus.global_basis.z))
	bus.free()


func _buildings(tree: SceneTree, out: Array) -> void:
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 3:
		await tree.physics_frame
	var homes := city.get_children().filter(func(node: Node) -> bool: return node.has_meta("style"))
	_check(out, "un_edificio_por_solar", homes.size() == CityLayout.building_lots(GameData.city).size(), str(homes.size()))
	var styles := {}
	var bare: Array[String] = []
	for home: Node in homes:
		styles[home.get_meta("style")] = true
		if home.get_node_or_null("Muros") == null or (home.get_node_or_null("Huecos") == null and not bool(home.get_meta("enclosed"))):
			bare.append(home.name)
	_check(out, "todos_los_estilos", styles.size() == (GameData.buildings.styles as Dictionary).size(), str(styles.keys()))
	_check(out, "ninguno_sin_ventanas", bare.is_empty(), str(bare))
	var stuck: Array[String] = []
	for marker: Dictionary in GameData.city.markers:
		var at := Vector3(marker.position[0], 0, marker.position[2])
		for home: Node in homes:
			var body := home.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
			var size: Vector3 = (body.get_child(0) as CollisionShape3D).shape.size
			if absf(at.x - body.position.x) < size.x * 0.5 and absf(at.z - body.position.z) < size.z * 0.5:
				stuck.append(str(marker.id))
	_check(out, "ningun_lugar_dentro_de_un_muro", stuck.is_empty(), str(stuck))
	var glass := (tree.get_first_node_in_group("light_bank") as Node).get_meta("glass") as ShaderMaterial
	var cycle := city.get_node("DayNight")
	Hilo.reset()
	cycle._apply(23.0)
	var night := float(glass.get_shader_parameter("night"))
	Hilo.blackout_until = Hilo.now + 5.0
	cycle._apply(23.0)
	_check(out, "ventanas_de_noche_y_apagon", night > 0.9 and float(glass.get_shader_parameter("night")) == 0.0, str(night))
	Hilo.reset()
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")


## Los coches de detalle encajan en las ruedas de la física y traen todo lo suyo.
func _detailed(out: Array) -> void:
	var poor: Array = []
	for id: String in ["compacto", "utilitario", "berlina", "familiar", "todocamino", "clasico", "furgoneta", "cupe", "camioneta"]:
		var body := VehicleModel.body({"body": id, "texts": [{"text": "X", "at": [0.9, 0.74, 0.0]}]}, Color.RED)
		var wheel := VehicleModel.wheel(true, false, id)
		if body == null or wheel == null or VehicleModel.facts(id).is_empty():
			poor.append(id)
			continue
		var box := (body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()
		var tyre := (wheel.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()
		var label := body.find_children("*", "Label3D", true, false)[0] as Label3D
		var fits := box.size.x < 2.4 and box.size.z > 3.9 and box.size.z < 4.9 and box.position.y > 0.05 and absf(tyre.size.y - 0.68) < 0.05 and absf(tyre.size.z - 0.68) < 0.05 and absf(label.position.x) > 0.6 and absf(label.position.x) < 1.1
		if not fits or not (body.get_meta("skin") as ShaderMaterial).get_shader_parameter("tex_mask") is Texture2D:
			poor.append([id, box, tyre.size, label.position.x])
		body.free()
		wheel.free()
	_check(out, "coches_de_detalle", poor.is_empty(), str(poor))


func _pavement(out: Array) -> void:
	var pavement := Pavement.new(GameData.city)
	var crossing := false
	var area := 0.0
	for slab in pavement.slabs():
		for i in slab.size():
			# Un pelo hacia dentro: el borde sí toca la calzada.
			var at := slab[i].lerp((slab[0] + slab[slab.size() / 2]) * 0.5, 0.02)
			for road: Dictionary in GameData.city.roads:
				crossing = crossing or Pavement.road_rect(road, 0.0).has_point(at)
			area += (slab[i].cross(slab[(i + 1) % slab.size()])) * 0.5
	_check(out, "acera_no_cruza_calzada", not crossing)
	_check(out, "acera_hay_metros", absf(area) > 3000.0, str(area))
	_check(out, "acera_libre_en_avenida", pavement.clear_sidewalk(Vector2(-60, 13), Vector2(-50, 13)))
	_check(out, "acera_cortada_en_bocacalle", not pavement.clear_sidewalk(Vector2(30, 13), Vector2(50, 13)))
	var left := 0.0
	for piece in Pavement.cut(Rect2(0, 0, 10, 10), [Rect2(4, -1, 2, 20)] as Array[Rect2]):
		left += piece.get_area()
	_check(out, "suelo_recortado", is_equal_approx(left, 80.0), str(left))
	var plaza: Dictionary = GameData.city.plaza
	var spill := pavement.outside_streets(Rect2(plaza.x, plaza.z, plaza.w, plaza.h)).any(func(piece: Rect2) -> bool: return CityLayout.on_carriageway(GameData.city, Vector3(piece.get_center().x, 0, piece.get_center().y)))
	_check(out, "plaza_fuera_de_la_calle", not spill)
	for file: String in ["color", "normal", "orm", "kerb"]:
		_check(out, "textura_acera_" + file, ResourceLoader.exists("res://assets/textures/pavement/%s.jpg" % file))
	var yard := Node3D.new()
	var planted := Lawn.new().plant(yard, Rect2(0, 0, 30, 30), 0.0, 2.0, null, 1)
	_check(out, "hierba_plantada", planted > 1500 and yard.get_child_count() == 9, "%d %d" % [planted, yard.get_child_count()])
	yard.free()


## Hierba en el campo y nunca en la calle, la plaza ni el zoco. Si falla, repetir tools/bake_ground_mask.gd.
func _meadow(tree: SceneTree, out: Array) -> void:
	var mats := MaterialLibrary.new()
	mats.setup()
	var meadow := Meadow.new()
	meadow.setup(mats, TreeKit.new(mats.bark))
	tree.root.add_child(meadow)
	var stray: Array = []
	for road: Dictionary in GameData.city.roads:
		for i in range(1, road.points.size()):
			var a := Vector2(road.points[i - 1][0], road.points[i - 1][1])
			var b := Vector2(road.points[i][0], road.points[i][1])
			for step in 20: # Sin el último punto: ahí acaba el asfalto y empieza el campo.
				if meadow.open_at(a.lerp(b, step / 20.0)):
					stray.append(road.id)
	for spot: Vector2 in [Vector2(-30, 40), Vector2(150, 0), Vector2(165, 0), Vector2(-80, 263), Vector2(-80, 290), Vector2(-186, 20)]:
		if meadow.open_at(spot):
			stray.append(spot)
	_check(out, "sin_hierba_en_la_calle", stray.is_empty(), str(stray))
	_check(out, "hierba_en_el_campo", [Vector2(-230, 30), Vector2(-260, -180), Vector2(120, 260), Vector2(-240, 200)].all(func(at: Vector2) -> bool: return meadow.open_at(at)))
	meadow._grow(0.35)
	var wild := meadow.follow(Vector2i(floori(-240 / Meadow.CELL), floori(200 / Meadow.CELL)))
	var town := meadow.follow(Vector2i(floori(-30 / Meadow.CELL), floori(40 / Meadow.CELL)))
	_check(out, "la_hierba_sigue_a_la_camara", wild > 100 and town < wild / 3, "%d %d" % [wild, town])
	meadow._grow(0.0)
	_check(out, "en_bajo_no_hay_prado", meadow._rings.is_empty() and meadow._bushes.all(func(node: Node3D) -> bool: return not node.visible))
	_check(out, "lomas_y_olivares", meadow.get_node_or_null("Lomas") != null and meadow.find_children("Olivar*", "MultiMeshInstance3D", true, false).size() > 8)
	var bodies := meadow.find_children("*", "StaticBody3D", true, false)
	_check(out, "piedras_que_se_notan", bodies.size() > 5 and bodies.all(func(body: StaticBody3D) -> bool: return body.collision_layer == Layers.TRUNK))
	meadow.free()
