extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	var pilot := TrafficPilot.new()
	var pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(10, 0, 10), Vector3(0, 0, 10)])
	pilot.set_points(pts)
	pilot.advance(Vector3(0, 0, 0))
	out.append(TestUtil.check("waypoint_avanza", pilot.index == 1, str(pilot.index)))
	pilot.index = 3
	pilot.advance(Vector3(0, 0, 10))
	out.append(TestUtil.check("waypoint_cierra_bucle", pilot.index == 0, str(pilot.index)))
	var steer := TrafficPilot.steering_for(Vector3(0, 0, -1), Vector3(1, 0, 0))
	out.append(TestUtil.check("giro_a_la_derecha_es_negativo", steer < 0.0, str(steer)))
	var steer_left := TrafficPilot.steering_for(Vector3(0, 0, -1), Vector3(-1, 0, 0))
	out.append(TestUtil.check("giro_a_la_izquierda_es_positivo", steer_left > 0.0, str(steer_left)))
	var loops := CityLayout.loops(GameData.city)
	out.append(TestUtil.check("hay_bucles_de_trafico", loops.size() >= 2 and loops[0].points.size() >= 4))
	var graph := RoadGraph.new()
	graph.build_from_city(GameData.city)
	var path := graph.path(Vector3(-120, 0, 0), Vector3(80, 0, 0))
	out.append(TestUtil.check("grafo_une_la_avenida", path.size() > 3 and path[path.size() - 1].distance_to(Vector3(80, 0, 0)) < 1.0, "nodos=%s" % path.size()))
	var lots := CityLayout.building_lots(GameData.city)
	var roads := CityLayout.road_rects(GameData.city)
	var clash := false
	for lot in lots:
		for road in roads:
			if lot.rect.intersects(road):
				clash = true
	out.append(TestUtil.check("solares_fuera_de_calzada", lots.size() >= 8 and not clash, "solares=%s" % lots.size()))
	var plaza := CityLayout.district_at(GameData.city, -30, 40)
	var park := CityLayout.district_at(GameData.city, 0, -100)
	var arch := CityLayout.district_at(GameData.city, 148, 0)
	var avenue := CityLayout.district_at(GameData.city, 0, 0)
	out.append(TestUtil.check("distritos", plaza.id == "plaza" and park.id == "parque" and arch.id == "glorieta" and avenue.id == "avenida", "%s %s %s %s" % [plaza.id, park.id, arch.id, avenue.id]))
	var casco := CityLayout.district_at(GameData.city, -110, 155)
	var dehesa := CityLayout.district_at(GameData.city, 40, 160)
	out.append(TestUtil.check("barrio_casco_y_dehesa", casco.id == "casco" and dehesa.id == "dehesa", "%s %s" % [casco.id, dehesa.id]))
	var linked := false
	var bus_reaches := false
	for road in GameData.city.get("roads", []):
		if str(road.get("id", "")) == "calle_teja_sur":
			linked = true
	for line in GameData.transit.get("lines", []):
		if str(line.get("id", "")) != "l1":
			continue
		for stop in line.get("stops", []):
			if str(stop.get("name", "")) == "Parada del Pozo":
				bus_reaches = true
	out.append(TestUtil.check("casco_unido_por_calle_y_bus", linked and bus_reaches))
	return out
