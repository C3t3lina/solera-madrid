extends RefCounted
## Monumentos de toda España: están, no estorban y se pueden visitar.

const KINDS := ["acueducto", "alcazar", "muralla", "giralda", "oro", "mezquita", "hercules", "molino", "horreo", "barraca"]


func run(tree: SceneTree) -> Array:
	var out: Array = []
	Engine.set_meta("solera_capture", true)
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	for _i in 4:
		await tree.physics_frame
	var marks := {}
	for node in tree.get_nodes_in_group("landmark"):
		marks[str(node.get_meta("kind"))] = node
	var missing := KINDS.filter(func(kind: String) -> bool: return not marks.has(kind) or (marks[kind] as Node).find_children("*", "MeshInstance3D", true, false).is_empty())
	_check(out, "estan_todos", missing.is_empty(), str(missing))
	var space := (city as Node3D).get_world_3d().direct_space_state
	_check(out, "puerta_de_avila_abierta", _free(space, Vector3(-10, 1.5, -180), Vector3(-10, 1.5, -212)))
	_check(out, "muralla_cierra", not _free(space, Vector3(24, 1.5, -180), Vector3(24, 1.5, -212)))
	_check(out, "se_pasa_bajo_el_acueducto", _free(space, Vector3(198, 1.5, 0), Vector3(210, 1.5, 0)))
	_check(out, "se_entra_en_la_mezquita", _free(space, Vector3(-190, 1.6, 51.6), Vector3(-218, 1.6, 51.6)))
	var steep := 0.0
	var holes := 0
	for x in range(214, 246):
		var hit := _down(space, Vector3(x, 60, 0))
		if hit.is_empty():
			holes += 1
		else:
			steep = maxf(steep, rad_to_deg((hit.normal as Vector3).angle_to(Vector3.UP)))
	_check(out, "se_sube_al_alcazar", holes == 0 and steep < 40.0, "huecos %d, pendiente %.0f" % [holes, steep])
	_check(out, "transporte_libre", _transit_clear(space).is_empty(), str(_transit_clear(space)))
	var wild: Array = []
	for tree_node in tree.get_nodes_in_group("tree"):
		var at := (tree_node as Node3D).global_position
		var query := PhysicsPointQueryParameters3D.new()
		query.position = at + Vector3.UP * 1.2
		query.collision_mask = Layers.WORLD
		if (absf(at.x) > 175.0 or at.z > 205.0) and not space.intersect_point(query).is_empty():
			wild.append(at)
	_check(out, "arboles_fuera_de_muros", wild.is_empty(), str(wild))
	var sails := (marks.molino as Node).find_children("*", "Sails", true, false)
	var before: Vector3 = (sails[0] as Node3D).basis.y
	(sails[0] as Sails)._process(1.0)
	_check(out, "giran_las_aspas", before.distance_to((sails[0] as Node3D).basis.y) > 0.02)
	_check(out, "zona_con_nombre", str(CityLayout.district_at(GameData.city, -200, 0).name) == "Rincón de Andalucía")
	city.queue_free()
	await tree.process_frame
	Engine.remove_meta("solera_capture")
	return out


func _transit_clear(space: PhysicsDirectSpaceState3D) -> Array:
	var bad: Array = []
	for line: Dictionary in GameData.transit.get("lines", []):
		if str(line.kind) != "train":
			continue
		var stops: Array = line.stops
		for i in stops.size() - 1:
			var a := Vector3(stops[i].position[0], 2.0, stops[i].position[2])
			var b := Vector3(stops[i + 1].position[0], 2.0, stops[i + 1].position[2])
			if not _free(space, a + Vector3(8, 0, 0), b - Vector3(8, 0, 0)):
				bad.append(str(line.id))
	return bad


func _free(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Layers.WORLD)).is_empty()


func _down(space: PhysicsDirectSpaceState3D, from: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 80.0, Layers.WORLD))


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("espana_" + name, ok, detail))
