extends RefCounted
## Golpes que se ven, humo, y motos en el tráfico.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	var ground := _wall(tree, WorldBoundaryShape3D.new(), Vector3.ZERO)
	var block := BoxShape3D.new()
	block.size = Vector3(12, 4, 1)
	var wall := _wall(tree, block, Vector3(0, 2, -14))
	var car := (load("res://scenes/vehicles/car.tscn") as PackedScene).instantiate() as SoleraCar
	car.position = Vector3(0, 0.6, 0)
	tree.root.add_child(car)
	for _i in 60:
		await tree.physics_frame
	_check(out, "nuevo_sin_marcas", car.damage.worst() == 0.0 and car.hull == car._full_hull)
	car.can_sleep = false
	car.sleeping = false
	car.brake = 0.0
	car.linear_velocity = Vector3(0, 0, -13)
	for _i in 100:
		await tree.physics_frame
	var front := false
	for i in CarDamage.MAX_DENTS:
		front = front or car.damage.dents[i].w > 0.05 and car.damage.dents[i].z < -1.5 and car.damage.pushes[i].z > 0.0
	_check(out, "se_abolla_por_delante", front, str(car.damage.dents))
	_check(out, "el_golpe_resta", car.hull < car._full_hull, str(car.hull))
	_check(out, "la_chapa_lo_sabe", car.skin.get_shader_parameter("dents") != null)
	for _i in 30:
		car.take_hit(Vector3(0.9, 0.7, 0.2), 14.0)
	_check(out, "el_trafico_no_se_queda_muerto", not car.wrecked and car.hull > 0.0, str(car.hull))
	_check(out, "echa_humo", car.damage._smoke != null)
	_check(out, "hondura_con_tope", car.damage.worst() <= 0.421, str(car.damage.worst()))
	car.role = "police"
	for _i in 30:
		car.take_hit(Vector3(0, 0.7, -2.0), 14.0, true)
	_check(out, "una_patrulla_si_se_puede_inutilizar", car.wrecked)
	car.free()
	wall.free()
	ground.free()
	await _town(tree, out)
	return out


func _town(tree: SceneTree, out: Array) -> void:
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 3:
		await tree.physics_frame
	var motos := tree.get_nodes_in_group("vehicle").filter(func(node: Node) -> bool: return node is SoleraMoto and node.get("role") == "traffic")
	_check(out, "motos_en_el_trafico", motos.size() == CityLayout.loops(GameData.city).size() and motos.all(func(moto: SoleraMoto) -> bool: return moto.rider != null), str(motos.size()))
	var before := {}
	for moto: SoleraMoto in motos:
		before[moto] = moto.global_position
	(tree.get_first_node_in_group("player") as Node3D).global_position = Vector3(-30, 0.3, 24)
	for _i in 60 * 14:
		await tree.physics_frame
	var rolling := motos.filter(func(moto: SoleraMoto) -> bool: return moto.global_position.distance_to(before[moto]) > 20.0 and moto.global_basis.y.y > 0.9)
	var inside := motos.filter(func(moto: SoleraMoto) -> bool: return CityLayout.on_carriageway(GameData.city, moto.global_position))
	_check(out, "las_motos_circulan", rolling.size() >= motos.size() - 1, "%d de %d" % [rolling.size(), motos.size()])
	_check(out, "las_motos_no_se_salen", inside.size() == motos.size(), "%d de %d" % [inside.size(), motos.size()])
	var marked := tree.get_nodes_in_group("vehicle").filter(func(node: Node) -> bool: return node is SoleraCar and node.damage.worst() > 0.0)
	_check(out, "circular_no_abolla", marked.size() <= 1, str(marked.size()))
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")


func _wall(tree: SceneTree, shape: Shape3D, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.position = at
	var part := CollisionShape3D.new()
	part.shape = shape
	body.add_child(part)
	tree.root.add_child(body)
	return body


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("golpes_" + name, ok, detail))
