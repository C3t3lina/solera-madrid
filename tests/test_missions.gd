extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	MissionManager.reset()
	Economy.reset()
	var started := MissionManager.start("entrega_glorieta")
	out.append(TestUtil.check("empieza_entrega", started and MissionManager.status_of("entrega_glorieta") == "active"))
	out.append(TestUtil.check("no_se_repite_activa", not MissionManager.start("entrega_glorieta")))
	var drop := CityLayout.marker_position(GameData.city, "dropoff_arco")
	var before := Economy.balance
	MissionManager.tick(0.1, {
		"player_position": drop,
		"player_in_vehicle": true,
		"vehicle_id": "oficial_regional",
		"vehicle_position": drop,
		"vehicle_speed": 0.4,
		"mission_vehicle_alive": true,
	})
	out.append(TestUtil.check("entrega_completa_y_paga", MissionManager.status_of("entrega_glorieta") == "completed" and Economy.balance == before + 900, "estado=%s dinero=%s" % [MissionManager.status_of("entrega_glorieta"), Economy.balance]))
	MissionManager.reset()
	Economy.reset()
	MissionManager.start("entrega_glorieta")
	MissionManager.tick(0.1, {
		"player_position": Vector3.ZERO,
		"player_in_vehicle": true,
		"vehicle_id": "oficial_regional",
		"vehicle_position": Vector3.ZERO,
		"vehicle_speed": 0.0,
		"mission_vehicle_alive": false,
	})
	out.append(TestUtil.check("entrega_falla_si_destruyen", MissionManager.status_of("entrega_glorieta") == "failed"))
	MissionManager.reset()
	MissionManager.start("cronometro_arco")
	var goal := CityLayout.marker_position(GameData.city, "meta_arco")
	MissionManager.tick(0.2, _reach(goal + Vector3(0, 0, 1.0)))
	out.append(TestUtil.check("llegar_a_tiempo", MissionManager.status_of("cronometro_arco") == "completed", MissionManager.status_of("cronometro_arco")))
	MissionManager.reset()
	MissionManager.start("cronometro_arco")
	MissionManager.tick(49.0, _reach(Vector3(-200, 0, -200)))
	out.append(TestUtil.check("se_agota_el_tiempo", MissionManager.status_of("cronometro_arco") == "failed"))
	MissionManager.reset()
	var id := MissionManager.offer_from_giver("national_president")
	out.append(TestUtil.check("politico_ofrece_mision", id == "cronometro_arco"))
	out.append(TestUtil.check("marcador_tiene_posicion", goal.length() > 1.0))
	return out


func _reach(pos: Vector3) -> Dictionary:
	return {
		"player_position": pos,
		"player_in_vehicle": false,
		"vehicle_id": "",
		"vehicle_position": Vector3.ZERO,
		"vehicle_speed": 0.0,
		"mission_vehicle_alive": true,
	}
