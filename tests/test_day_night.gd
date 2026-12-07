extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	var noon := DayCycle.elevation(12.0)
	var sunrise := DayCycle.elevation(6.0)
	var midnight := DayCycle.elevation(0.0)
	out.append(TestUtil.check("sol_alto_al_mediodia", noon > 0.9, str(noon)))
	out.append(TestUtil.check("sol_en_el_horizonte", absf(sunrise) < 0.05, str(sunrise)))
	out.append(TestUtil.check("sol_bajo_de_noche", midnight < -0.9, str(midnight)))
	out.append(TestUtil.check("farolas_apagadas_de_dia", DayCycle.night_amount(12.0) < 0.05, str(DayCycle.night_amount(12.0))))
	out.append(TestUtil.check("farolas_encendidas_de_noche", DayCycle.night_amount(22.5) > 0.9, str(DayCycle.night_amount(22.5))))
	out.append(TestUtil.check("atardecer_con_sol_bajo", DayCycle.elevation(17.7) > 0.0 and DayCycle.elevation(17.7) < 0.35, str(DayCycle.elevation(17.7))))
	var spin := DayCycle.sun_rotation(12.0)
	out.append(TestUtil.check("luz_de_mediodia_mira_abajo", spin.x < -1.0, str(spin)))
	out.append(TestUtil.check("ventanas_apagadas_de_dia", DayCycle.window_emission(12.0, true) < 0.05, str(DayCycle.window_emission(12.0, true))))
	out.append(TestUtil.check("ventanas_encendidas_de_noche", DayCycle.window_emission(22.5, true) > 1.0 and DayCycle.window_emission(22.5, false) == 0.0))
	out.append(TestUtil.check("exposicion_de_dia", DayCycle.exposure(12.0) > 1.05, str(DayCycle.exposure(12.0))))
	var ultra := GraphicsSettings.resolve("ultra")
	var bajo := GraphicsSettings.resolve("bajo")
	out.append(TestUtil.check("sdfgi_solo_en_calidad_alta", bool(ultra.get("sdfgi")) and not bool(bajo.get("sdfgi"))))
	out.append(TestUtil.check("niebla_suave_en_ultra", float(ultra.get("fog_density")) > 0.0 and float(ultra.get("fog_density")) < 0.02))
	GraphicsSettings.apply_current()
	out.append(TestUtil.check("headless_no_toca_el_viewport", DisplayServer.get_name() == "headless"))
	GameClock.set_hour(23.0)
	out.append(TestUtil.check("reloj_de_noche_para_horarios", GameClock.activity("peaton_centro") == "idle_home"))
	GameClock.set_hour(16.5)
	return out
