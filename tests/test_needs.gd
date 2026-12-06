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
	Needs.sleep()
	out.append(TestUtil.check("dormir_en_casa", Needs.energy > 60.0, str(Needs.energy)))
	Needs.reset()
	Economy.reset()
	return out
