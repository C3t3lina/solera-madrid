extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	Needs.reset()
	Economy.reset()
	var before := Needs.hunger
	Needs.apply_minutes(12.0)
	out.append(TestUtil.check("hambre_baja_con_el_reloj", Needs.hunger < before - 4.0, str(Needs.hunger)))
	out.append(TestUtil.check("energia_baja_con_el_reloj", Needs.energy < 82.0 - 3.0, str(Needs.energy)))
	Needs.hunger = 12.0
	Needs.energy = 40.0
	Needs.down = false
	out.append(TestUtil.check("correr_menos_con_hambre", Needs.move_factor() < 0.7, str(Needs.move_factor())))
	Needs.hunger = 0.0
	Needs.energy = 50.0
	Needs.down = false
	Needs.apply_minutes(0.2)
	out.append(TestUtil.check("desmayo_sin_hambre", Needs.is_down()))
	Needs.wake()
	out.append(TestUtil.check("despertar", not Needs.is_down() and Needs.hunger >= 20.0))
	Economy.balance = 40
	var ate := Needs.eat()
	out.append(TestUtil.check("comer_en_el_bar", ate and Needs.hunger > 50.0 and Economy.balance == 25, "%s %s" % [Needs.hunger, Economy.balance]))
	Economy.balance = 0
	out.append(TestUtil.check("sin_dinero_no_come", not Needs.eat()))
	Needs.energy = 15.0
	Needs.hygiene = 20.0
	Needs.sleep()
	out.append(TestUtil.check("dormir_en_casa", Needs.energy > 60.0 and Needs.hygiene > 40.0, "%s %s" % [Needs.energy, Needs.hygiene]))
	var before_cash := Economy.balance
	out.append(TestUtil.check("turno_legal", Needs.work_shift() and Economy.balance == before_cash + 40, str(Economy.balance)))
	out.append(TestUtil.check("turno_en_enfriamiento", not Needs.work_shift()))
	Needs.shift_until = 0.0
	Wanted.reset()
	out.append(TestUtil.check("favor_ilegal", Needs.work_favor(true) and Wanted.level == 1, str(Wanted.level)))
	Needs.shift_until = 0.0
	Economy.balance = 80
	var bought := Needs.buy_next()
	out.append(TestUtil.check("amueblar_piso", bought == "cama" and Needs.owned.has("cama"), bought))
	Needs.hygiene = 10.0
	out.append(TestUtil.check("aseo_bajo_frena", Needs.move_factor() < 0.7, str(Needs.move_factor())))
	Needs.reset()
	Economy.reset()
	var hour := GameClock.hour
	Economy.balance = 0
	Needs.last_hour = 22.0
	GameClock.hour = 1.0
	Needs.apply_minutes(1.0)
	out.append(TestUtil.check("canon_cierra_el_piso", Needs.flat_locked and Needs.arrears == 25 and not Needs.can_use_flat(), str(Needs.arrears)))
	out.append(TestUtil.check("sin_dinero_no_abre", not Needs.pay_arrears()))
	Needs.shift_until = 0.0
	Needs.energy = 40.0
	var worked := Needs.work_shift()
	out.append(TestUtil.check("turno_paga", worked and Economy.balance == 40, str(Economy.balance)))
	out.append(TestUtil.check("pagar_canon_abre", Needs.pay_arrears() and Needs.can_use_flat() and Economy.balance == 15, str(Economy.balance)))
	Needs.hunger = 20.0
	out.append(TestUtil.check("comer_despues_de_cobrar", Needs.eat() and Needs.hunger > 50.0 and Economy.balance == 0, "%s %s" % [Needs.hunger, Economy.balance]))
	Needs.energy = 20.0
	Needs.owned = ["cama"]
	Needs.sleep()
	out.append(TestUtil.check("dormir_despues_de_comer", Needs.energy > 70.0, str(Needs.energy)))
	Needs.hygiene = 15.0
	out.append(TestUtil.check("lavarse_en_el_piso", Needs.wash() and Needs.hygiene > 50.0, str(Needs.hygiene)))
	Needs.mood = 40.0
	Needs.owned = ["lampara"]
	out.append(TestUtil.check("lampara_sube_animo", Needs.use_lamp() and Needs.mood > 50.0, str(Needs.mood)))
	Needs.owned = ["mesa"]
	Economy.balance = 8
	Needs.hunger = 30.0
	out.append(TestUtil.check("mesa_da_de_comer", Needs.home_meal() and Needs.hunger > 50.0 and Economy.balance == 0, str(Needs.hunger)))
	Economy.balance = 100
	Needs.arrears = 0
	Needs.flat_locked = false
	Needs.last_hour = 22.0
	GameClock.hour = 2.0
	Needs.apply_minutes(0.5)
	out.append(TestUtil.check("canon_al_dia_no_cierra", not Needs.flat_locked and Economy.balance == 75, str(Economy.balance)))
	GameClock.hour = hour
	Needs.reset()
	Economy.reset()
	Wanted.reset()
	return out
