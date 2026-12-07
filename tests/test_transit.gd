extends RefCounted

const FORBIDDEN := ["renfe", "emt", "metro de madrid", "cercanías", "cercanias"]


func run(tree: SceneTree) -> Array:
	var out: Array = []
	var names := _names()
	var clean := true
	for forbidden in FORBIDDEN:
		if names.find(forbidden) >= 0:
			clean = false
	out.append(TestUtil.check("nombres_de_transporte_inventados", clean and names.find("ferrocarril") >= 0 and names.find("ómnibus") >= 0 and names.find("subterráneo") >= 0, names))
	var kinds := _kinds()
	out.append(TestUtil.check("hay_tren_bus_y_metro", kinds.has("train") and kinds.has("bus") and kinds.has("metro"), str(kinds)))
	out.append_array(_ride(tree, "train"))
	out.append_array(_ride(tree, "bus"))
	out.append_array(_ride(tree, "metro"))
	out.append_array(_tunnel(tree))
	return out


func _names() -> String:
	var blob := ""
	for line in GameData.transit.get("lines", []):
		blob += str(line.get("name", "")).to_lower() + " "
		for stop in line.get("stops", []):
			blob += str(stop.get("name", "")).to_lower() + " "
		for mouth in line.get("mouths", []):
			blob += str(mouth.get("name", "")).to_lower() + " "
	return blob


func _kinds() -> Array:
	var found: Array = []
	for line in GameData.transit.get("lines", []):
		found.append(str(line.get("kind", "")))
	return found


func _ride(tree: SceneTree, kind: String) -> Array:
	var out: Array = []
	var definition := _line(kind)
	var carrier = load("res://scripts/transit/carrier.gd").new()
	tree.root.add_child(carrier)
	carrier.setup(definition)
	var first: Vector3 = carrier.stops[0]
	carrier.global_position = first + Vector3(-1.0, 0.0, 0.0)
	carrier.tick(0.5)
	out.append(TestUtil.check("llega_y_abre_" + kind, carrier.doors_open and carrier.state == "dwell", carrier.state))
	var away := Node3D.new()
	away.position = first + Vector3(0, 0, 40)
	tree.root.add_child(away)
	out.append(TestUtil.check("no_sube_lejos_" + kind, not carrier.can_board(away)))
	var rider := Node3D.new()
	rider.position = carrier.global_position
	tree.root.add_child(rider)
	var balance_before := Economy.balance
	out.append(TestUtil.check("sube_" + kind, carrier.board(rider) and rider.get_parent() == carrier, str(rider.get_parent())))
	out.append(TestUtil.check("cobra_billete_" + kind, Economy.balance == balance_before - 2, str(Economy.balance)))
	carrier.tick(carrier.dwell_time + 0.05)
	out.append(TestUtil.check("cierra_y_arranca_" + kind, not carrier.doors_open and carrier.index == 1, str(carrier.index)))
	out.append(TestUtil.check("no_baja_en_marcha_" + kind, not carrier.can_alight()))
	var second: Vector3 = carrier.stops[1]
	carrier.global_position = second + Vector3(-0.8, 0.0, 0.0)
	carrier.tick(0.4)
	out.append(TestUtil.check("abre_en_la_siguiente_" + kind, carrier.doors_open and carrier.can_alight()))
	var spot: Vector3 = carrier.alight_spot()
	out.append(TestUtil.check("baja_junto_a_la_parada_" + kind, spot.distance_to(second) < 6.0 and spot.y > second.y - 0.2, str(spot)))
	if kind == "metro":
		out.append(TestUtil.check("anden_bajo_tierra", second.y < -4.0, str(second.y)))
	if kind == "bus":
		carrier.tick(carrier.dwell_time + 0.05)
		var wrapped := false
		for _i in carrier.stops.size() + 1:
			carrier.global_position = carrier.stops[carrier.index] + Vector3(-0.5, 0, 0)
			carrier.tick(0.2)
			carrier.tick(carrier.dwell_time + 0.05)
			if carrier.index == 0:
				wrapped = true
				break
		out.append(TestUtil.check("bus_vuelve_al_principio", wrapped, str(carrier.index)))
	rider.free()
	away.free()
	carrier.free()
	Economy.balance = balance_before
	return out


func _tunnel(tree: SceneTree) -> Array:
	var out: Array = []
	var root := Node3D.new()
	tree.root.add_child(root)
	preload("res://scripts/transit/transit_builder.gd").new().build(root)
	var ceiling := root.find_child("TechoMetro", true, false)
	var lid := root.find_child("TapaMetro", true, false)
	var lamp := root.find_child("LuzTunel", true, false)
	var closed := ceiling is MeshInstance3D and lid is MeshInstance3D
	if closed:
		var top := (lid as MeshInstance3D).global_position.y + ((lid as MeshInstance3D).mesh as BoxMesh).size.y * 0.5
		closed = top > -0.3
	out.append(TestUtil.check("techo_del_metro_cerrado", closed, "techo=%s tapa=%s" % [ceiling != null, lid != null]))
	out.append(TestUtil.check("luz_tenue_en_el_tunel", lamp is OmniLight3D and (lamp as OmniLight3D).light_energy <= 2.4 and (lamp as OmniLight3D).light_energy >= 1.2, str(lamp)))
	root.free()
	return out


func _line(kind: String) -> Dictionary:
	for line in GameData.transit.get("lines", []):
		if str(line.get("kind", "")) == kind:
			return line
	return {}
