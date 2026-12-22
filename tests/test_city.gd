extends RefCounted
## Edificios, vehículos y música.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	_music(out)
	_vehicles(tree, out)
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
