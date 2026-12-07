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
	Bonds.reset()
	Wanted.reset()
	MissionManager.reset()
	Economy.reset()
	var offered := MissionManager.offer_from_giver("vecina_teja")
	out.append(TestUtil.check("vecina_ofrece_hilo", offered == "nudo_manzana", offered))
	out.append(TestUtil.check("hilo_sin_faro", MissionManager.active_marker_positions().is_empty()))
	var cash := Economy.balance
	MissionManager.tick(0.1, _reach(Vector3.ZERO))
	out.append(TestUtil.check("sin_nudo_no_cobra", MissionManager.status_of("nudo_manzana") == "active" and Economy.balance == cash))
	var hacked := _reach(Vector3.ZERO)
	hacked["hilo_kind"] = "manzana"
	MissionManager.tick(0.1, hacked)
	out.append(TestUtil.check("nudo_paga_y_sube_trato", MissionManager.status_of("nudo_manzana") == "completed" and Economy.balance == cash + 160 and Bonds.score_of("vecina_teja") >= 50, "dinero=%s trato=%s" % [Economy.balance, Bonds.score_of("vecina_teja")]))
	var second := MissionManager.offer_from_giver("vecina_teja")
	out.append(TestUtil.check("luego_ofrece_el_paseo", second == "paseo_limpio", second))
	var bench := CityLayout.marker_position(GameData.city, "banco_olivo")
	var dirty := _reach(bench)
	dirty["wanted_level"] = 2
	MissionManager.tick(0.1, dirty)
	out.append(TestUtil.check("con_busqueda_no_cierra", MissionManager.status_of("paseo_limpio") == "active"))
	var clean := _reach(bench)
	clean["wanted_level"] = 0
	var before_clean := Economy.balance
	MissionManager.tick(0.1, clean)
	out.append(TestUtil.check("paseo_limpio_paga", MissionManager.status_of("paseo_limpio") == "completed" and Economy.balance == before_clean + 240, str(Economy.balance)))
	Bonds.add("vecina_teja", -80)
	MissionManager.reset()
	out.append(TestUtil.check("trato_bajo_cierra_puerta", MissionManager.offer_from_giver("vecina_teja") == "" and Bonds.refuses("vecina_teja")))
	Bonds.reset()
	Wanted.reset()
	MissionManager.reset()
	Economy.reset()
	var first := MissionManager.offer_from_giver("archivero_pozo")
	out.append(TestUtil.check("cadena_empieza_en_el_pozo", first == "pozo_plaza", first))
	out.append(TestUtil.check("cadena_no_salta", MissionManager.offer_from_giver("archivero_pozo") == ""))
	MissionManager.tick(0.1, _reach(CityLayout.marker_position(GameData.city, "plaza_pozo")))
	var toward_park := MissionManager.offer_from_giver("archivero_pozo")
	out.append(TestUtil.check("cadena_sigue_a_la_dehesa", toward_park == "pozo_dehesa" and MissionManager.status_of("pozo_plaza") == "completed", toward_park))
	MissionManager.tick(0.1, _reach(CityLayout.marker_position(GameData.city, "dehesa_banco")))
	var third := MissionManager.offer_from_giver("archivero_pozo")
	out.append(TestUtil.check("cadena_vuelve_al_adobe", third == "pozo_cierre", third))
	var closing_cash := Economy.balance
	MissionManager.tick(0.1, _reach(CityLayout.marker_position(GameData.city, "archivo_casco")))
	out.append(TestUtil.check("cadena_paga_al_cerrar", MissionManager.status_of("pozo_cierre") == "completed" and Economy.balance == closing_cash + 180, str(Economy.balance)))
	MissionManager.reset()
	Economy.reset()
	Bonds.reset()
	var norte := CityLayout.marker_position(GameData.city, "olivar_norte")
	var este := CityLayout.marker_position(GameData.city, "olivar_este")
	var vuelta := CityLayout.marker_position(GameData.city, "olivar_vuelta")
	out.append(TestUtil.check("olivar_esta_en_el_parque", CityLayout.district_at(GameData.city, norte.x, norte.z).id == "parque" and CityLayout.district_at(GameData.city, este.x, este.z).id == "parque" and CityLayout.district_at(GameData.city, vuelta.x, vuelta.z).id == "parque"))
	var paseo := MissionManager.offer_from_giver("guarda_olivar")
	out.append(TestUtil.check("olivar_empieza_al_norte", paseo == "olivar_norte", paseo))
	out.append(TestUtil.check("olivar_no_salta", MissionManager.offer_from_giver("guarda_olivar") == ""))
	MissionManager.tick(0.1, _reach(norte))
	out.append(TestUtil.check("olivar_sigue_al_este", MissionManager.offer_from_giver("guarda_olivar") == "olivar_este"))
	MissionManager.tick(0.1, _reach(este))
	out.append(TestUtil.check("olivar_pide_la_vuelta", MissionManager.offer_from_giver("guarda_olivar") == "olivar_vuelta"))
	var olivar_cash := Economy.balance
	MissionManager.tick(0.1, _reach(vuelta))
	out.append(TestUtil.check("olivar_paga_al_volver", MissionManager.status_of("olivar_vuelta") == "completed" and Economy.balance == olivar_cash + 140, str(Economy.balance)))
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
