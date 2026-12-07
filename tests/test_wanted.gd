extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	Wanted.reset()
	Wanted.commit_crime("theft", true)
	out.append(TestUtil.check("robo_visto_sube", Wanted.level == 1, str(Wanted.level)))
	Wanted.reset()
	Wanted.commit_crime("theft", false)
	out.append(TestUtil.check("robo_sin_testigos_no_sube", Wanted.level == 0, str(Wanted.level)))
	Wanted.reset()
	Wanted.commit_crime("shooting", false)
	out.append(TestUtil.check("disparo_siempre_sube", Wanted.level == 2, str(Wanted.level)))
	Wanted.reset()
	for _i in 6:
		Wanted.commit_crime("shooting", true)
	out.append(TestUtil.check("tope_cinco", Wanted.level == 5, str(Wanted.level)))
	Wanted.reset()
	Wanted.commit_crime("assault", true)
	var delay := GameData.num("wanted.decay_delay_seconds", 14.0)
	Wanted.notify_seen(false, delay + 0.1)
	var before := Wanted.level
	Wanted.notify_seen(false, GameData.num("wanted.decay_interval_by_level.2", 16.0) if false else _interval(before))
	out.append(TestUtil.check("baja_fuera_de_vista", Wanted.level == before - 1, "antes=%s ahora=%s" % [before, Wanted.level]))
	Wanted.set_level(3)
	var held := Wanted.level
	Wanted.notify_seen(true, 30.0)
	Wanted.notify_seen(true, 30.0)
	out.append(TestUtil.check("no_baja_si_te_ven", Wanted.level == held))
	out.append(TestUtil.check("testigo_en_radio", WitnessQuery.any_within([30.0, 10.0], 22.0) and not WitnessQuery.any_within([40.0], 22.0)))
	out.append(TestUtil.check("coche_de_mision_no_es_robo", not WitnessQuery.theft_is_illegal("mission", true)))
	out.append(TestUtil.check("coche_aparcado_es_robo", WitnessQuery.theft_is_illegal("parked", false)))
	out.append(TestUtil.check("policia_aparece_desde_nivel_2", _counts()))
	Wanted.reset()
	Wanted.set_level(3)
	Wanted.heat_district = "avenida"
	Wanted.note_place("avenida", false, false, 15.0)
	out.append(TestUtil.check("mismo_barrio_aun_busca", Wanted.level == 3, str(Wanted.level)))
	Wanted.note_place("casco", false, false, 4.0)
	out.append(TestUtil.check("otro_barrio_baja_antes", Wanted.level == 2, str(Wanted.level)))
	Wanted.reset()
	Wanted.set_level(3)
	Wanted.heat_district = "avenida"
	Wanted.note_place("avenida", false, false, 15.0)
	Wanted.note_place("avenida", true, false, 4.0)
	out.append(TestUtil.check("el_transporte_ayuda_a_perderla", Wanted.level == 2, str(Wanted.level)))
	return out


func _interval(level: int) -> float:
	var table: Array = GameData.difficulty.get("wanted", {}).get("decay_interval_by_level", [])
	return float(table[level]) + 0.2


func _counts() -> bool:
	Wanted.set_level(1)
	if Wanted.police_count() != 0:
		return false
	Wanted.set_level(2)
	if Wanted.police_count() < 1:
		return false
	Wanted.set_level(5)
	return Wanted.police_count() >= 3 and Wanted.wants_police_car()
