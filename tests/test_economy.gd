extends RefCounted

func run(_tree: SceneTree) -> Array:
	var out: Array = []
	Economy.reset()
	var start := Economy.balance
	out.append(TestUtil.check("dinero_inicial_bajo", start == int(GameData.num("economy.start_cash")) and start <= 250, str(start)))
	Economy.credit(40, "test")
	out.append(TestUtil.check("ingreso", Economy.balance == start + 40))
	var lost := Economy.loss_on_death()
	var expected := int(round(float(start + 40) * GameData.num("economy.death_loss_ratio")))
	out.append(TestUtil.check("muerte_quita_porcentaje", lost == expected and Economy.balance == start + 40 - expected, "lost=%s balance=%s" % [lost, Economy.balance]))
	Economy.balance = 10
	Economy.debit(999, "test")
	out.append(TestUtil.check("no_queda_en_negativo", Economy.balance == 0))
	out.append(TestUtil.check("formato_miles", Economy.format_money(1250) == "S 1.250", Economy.format_money(1250)))
	out.append(TestUtil.check("libro_de_caja", Economy.ledger.size() > 0))
	return out
