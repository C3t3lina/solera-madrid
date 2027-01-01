extends RefCounted
## La sociedad por dentro: familias, lazos, dinero, justicia, sucesos y lo que le llega al jugador.


func run(tree: SceneTree) -> Array:
	var out: Array = []
	GameClock.frozen = true
	_birth(tree, out)
	_ties(tree, out)
	_money(tree, out)
	_events(tree, out)
	_feuds(tree, out)
	_votes(tree, out)
	_court(tree, out)
	_you(tree, out)
	_many(tree, out)
	_save(tree, out)
	await _street(tree, out)
	GameClock.frozen = false
	Economy.reset()
	Wanted.reset()
	return out


func _check(out: Array, name: String, ok: bool, detail: String = "") -> void:
	out.append(TestUtil.check("sociedad_" + name, ok, detail))


func _town(tree: SceneTree, people: int = 300, seed_value: int = 7) -> Society:
	var s := Society.new()
	tree.root.add_child(s)
	s.set_process(false)
	s.settle(null, people, seed_value)
	return s


func _days(s: Society, days: int) -> void:
	for _d in days:
		s.advance(24)


func _birth(tree: SceneTree, out: Array) -> void:
	var a := _town(tree)
	var b := _town(tree)
	var c := _town(tree, 300, 8)
	_check(out, "misma_semilla_mismo_pueblo", Array(a.first) == Array(b.first) and Array(a.family) == Array(b.family) and a.ties.size() == b.ties.size())
	_check(out, "otra_semilla_otro_pueblo", Array(a.family) != Array(c.family))
	var alone := 0
	var twins := 0
	for group in a.families:
		alone += int((group.members as Array).size() < 2)
		var names := (group.members as Array).map(func(who: int) -> String: return a.first[who])
		for title: String in names:
			twins += int(names.count(title) > 1)
	_check(out, "todos_tienen_familia", Array(a.family).min() >= 0 and alone == 0 and a.families.size() > 60, "%d casas, %d solos" % [a.families.size(), alone])
	_check(out, "nadie_se_llama_igual_en_casa", twins == 0, str(twins))
	var wed := -1
	for who in a.count:
		if a.spouse[who] > who:
			wed = who
			break
	_check(out, "matrimonios_de_ida_y_vuelta", wed >= 0 and a.spouse[a.spouse[wed]] == wed and a.kin(wed, a.spouse[wed]) in ["mujer", "marido"] and a.stage(wed, a.spouse[wed]).begins_with("matrimonio"))
	var big: Dictionary = a.families.filter(func(group: Dictionary) -> bool: return (group.members as Array).size() >= 4)[0]
	var m: Array = big.members
	_check(out, "parentescos", a.kin(m[0], m[3]) in ["madre", "padre"] and a.kin(m[3], m[0]) in ["hija", "hijo"] and a.kin(m[2], m[3]) in ["hermana", "hermano"] and a.kin(m[0], (a.families[int(big.id) + 1].members as Array)[0]) == "", a.kin(m[0], m[3]))
	var jobs := 0
	for who in a.count:
		jobs += int(a.work[who] >= 0)
	_check(out, "hay_trabajo_y_paro", a.jobless_rate() > 0.03 and a.jobless_rate() < 0.25 and jobs > 150 and int(a.hall.mayor) >= 0 and int(a.hall.judge) >= 0, "%.2f" % a.jobless_rate())
	for s: Society in [a, b, c]:
		s.free()


func _ties(tree: SceneTree, out: Array) -> void:
	var s := _town(tree)
	var a: int = (s.families[0].members as Array)[0]
	var b: int = (s.families[5].members as Array)[0]
	s.set_tie(a, b, 50.0)
	_check(out, "lazo_apuntado", s.tie(a, b) == 50.0 and s.tie(b, a) == 50.0 and s.knows(a, b) and s.circle(a).any(func(pair: Array) -> bool: return int(pair[0]) == b))
	var steps: Array[String] = []
	for amount: float in [12.0, 25.0, -50.0, -30.0]:
		var now := s.shift(a, b, amount, "prueba")
		if now != "":
			steps.append(now)
	_check(out, "las_etapas_cambian", steps == ["amistad", "confianza", "trato", "enemistad"], str(steps))
	_check(out, "se_acuerdan_de_lo_pasado", s.past(a, b).size() == 4 and str(s.past(a, b)[0][1]) == "prueba")
	var before := float(s.ties.size())
	s.forget(a, b)
	_check(out, "se_puede_olvidar", not s.knows(a, b) and s.ties.size() == before - 1 and not s.circle(a).any(func(pair: Array) -> bool: return int(pair[0]) == b))
	# Quien se parece acaba llevándose bien; quien no, no.
	s.generous[a] = 0.9
	s.generous[b] = 0.88
	var far: int = (s.families[9].members as Array)[0]
	s.generous[far] = 0.05
	_check(out, "congenian_los_parecidos", s.natural(a, b) > s.natural(a, far) + 30.0, "%.0f %.0f" % [s.natural(a, b), s.natural(a, far)])
	s.free()


func _money(tree: SceneTree, out: Array) -> void:
	var s := _town(tree)
	var start := s.wealth()
	_days(s, 40)
	var open := s.businesses.filter(func(shop: Dictionary) -> bool: return bool(shop.open)).size()
	_check(out, "la_economia_aguanta", open >= 14 and s.jobless_rate() < 0.45 and s.wealth() > start * 0.4 and s.wealth() < start * 3.0 and not is_nan(float(s.hall.treasury)), "%d abiertos, paro %.2f, %.0f -> %.0f" % [open, s.jobless_rate(), start, s.wealth()])
	var kinds := {}
	for entry in s.chronicle:
		kinds[entry.kind] = true
	_check(out, "se_prestan_entre_ellos", not s.debts.is_empty() and s.debts.all(func(debt: Dictionary) -> bool: return s.tie(int(debt.from), int(debt.to)) > 20.0 or bool(debt.get("claimed", false))), str(s.debts.size()))
	# Un negocio en números rojos acaba cerrando y deja a su gente en la calle.
	var shop := s.business("taller")
	var staff: Array = (shop.staff as Array).duplicate()
	shop.till = -9000.0
	shop.red = 3
	s._run_business(s.businesses.find(shop))
	_check(out, "un_negocio_cierra", not bool(shop.open) and staff.all(func(who: int) -> bool: return s.work[who] == Society.JOBLESS) and s.chronicle.back().kind == "cierre")
	var rich: int = staff[0]
	s.money[rich] = 2000.0
	s.reopen(s.businesses.find(shop), rich)
	_check(out, "alguien_lo_reabre", bool(shop.open) and int(shop.owner) == rich and s.work[rich] == s.businesses.find(shop))
	var cost := s.living_cost()
	s.hall.tax = 0.3
	for _d in 6:
		s._economy()
	_check(out, "los_impuestos_suben_los_precios", s.living_cost() > cost, "%.1f -> %.1f" % [cost, s.living_cost()])
	s.free()


func _events(tree: SceneTree, out: Array) -> void:
	var a := _town(tree)
	var b := _town(tree)
	var c := _town(tree)
	c.rng.seed = 99
	for s: Society in [a, b, c]:
		_days(s, 60)
	var kinds := {}
	for entry in a.chronicle:
		kinds[entry.kind] = true
	var told := func(s: Society) -> Array: return s.chronicle.map(func(entry: Dictionary) -> String: return str(entry.text))
	_check(out, "pasan_cosas_distintas", kinds.size() >= 9, str(kinds.keys()))
	_check(out, "no_se_puede_adivinar", told.call(a) != told.call(c))
	var first_gap := ""
	for i in mini(a.chronicle.size(), b.chronicle.size()):
		if str(a.chronicle[i].text) != str(b.chronicle[i].text) and first_gap == "":
			first_gap = "%d: %s / %s" % [i, a.chronicle[i].text, b.chronicle[i].text]
	_check(out, "pero_no_es_capricho", told.call(a) == told.call(b), first_gap)
	var pairs := 0
	for who in a.count:
		pairs += int(a.dating[who] > who)
	_check(out, "hay_amores", pairs > 0 or kinds.has("boda") or kinds.has("noviazgo"), str(pairs))
	# Una boda junta dos casas.
	var s := _town(tree)
	var x: int = (s.families[2].members as Array).back()
	var y: int = (s.families[7].members as Array).back()
	s.spouse[x] = -1
	s.spouse[y] = -1
	s.set_tie(x, y, 90.0)
	s.events.court_pair(x, y)
	_check(out, "se_hacen_novios", s.dating[x] == y and s.stage(x, y) == "noviazgo")
	var size := s.members(2).size()
	s.events.wed(x, y)
	_check(out, "la_boda_une_dos_casas", s.spouse[x] == y and s.family[y] == 2 and s.members(2).size() == size + 1 and s.kin(y, x) in ["mujer", "marido"] and s.chronicle.back().kind == "boda")
	# Una muerte: luto, herencia y un hueco en casa.
	var old: int = (s.families[4].members as Array)[0]
	var heirs := s.members(4).filter(func(who: int) -> bool: return who != old)
	var pot := 0.0
	for who: int in heirs:
		pot += s.money[who]
	s.money[old] = 500.0
	s.die(old, false)
	var after := 0.0
	for who: int in heirs:
		after += s.money[who]
	_check(out, "se_hereda", s.status[old] == Society.GONE and is_equal_approx(after, pot + 500.0) and int(s.families[4].mourning) > s.day and not s.members(4).has(old), "%.0f %.0f" % [pot, after])
	# Una casa que no llega: el barrio la ayuda o se va.
	s.families[11].arrears = 9
	for who: int in s.members(11):
		s.money[who] = -50.0
	s.events.evict(11)
	_check(out, "quien_no_paga_se_va", s.members(11).is_empty())
	for who: int in s.members(12) + s.members(13):
		s.status[who] = Society.GONE
	var homes := s.families.size()
	s.events._arrivals()
	_check(out, "llega_gente_nueva", s.families.size() == homes + 1 and s.members(homes).size() >= 3 and s.chronicle.back().kind == "familia_llega")
	for town: Society in [a, b, c, s]:
		town.free()


func _feuds(tree: SceneTree, out: Array) -> void:
	var s := _town(tree)
	var f := 3
	var g := 8
	var a: int = s.members(f)[0]
	var b: int = s.members(g)[0]
	var kin: int = s.members(f)[1]
	s.set_tie(kin, a, 90.0)
	s.set_tie(kin, b, 50.0)
	s.set_tie(a, b, 40.0)
	s.shift(a, b, -30.0, "pelea")
	s.events.take_sides(a, b, 10.0)
	_check(out, "la_familia_toma_partido", s.tie(kin, b) < 45.0, "%.0f" % s.tie(kin, b))
	var options: Array = []
	s.events._feuds(options)
	_check(out, "dos_casas_pueden_enemistarse", options.any(func(item: Array) -> bool: return str(item[1]) == "feudo"))
	s.events.feud(f, g)
	_check(out, "no_se_hablan", s.grudge(f, g) > 0 and s.grudge(g, f) > 0 and s.feuds().has([f, g]) and s.chronicle.back().kind == "feudo")
	s.events.reconcile(f, g, -2)
	_check(out, "hacen_las_paces", s.grudge(f, g) == 0 and s.tie(a, b) >= 42.0)
	# Una boda entre las dos casas acaba con la riña.
	s.events.feud(f, g)
	var x: int = s.members(f).back()
	var y: int = s.members(g).back()
	s.spouse[x] = -1
	s.spouse[y] = -1
	s.events.wed(x, y)
	_check(out, "una_boda_acaba_la_riña", s.grudge(f, g) == 0 and s.chronicle.back().kind == "boda_paz")
	s.free()


func _votes(tree: SceneTree, out: Array) -> void:
	var s := _town(tree)
	s.day = int(s.hall.vote_day) - 2
	s.events._elections()
	var list: Array = s.hall.candidates
	_check(out, "hay_campaña", list.size() == 2 and list[0] != list[1] and (s.hall.plans as Array)[0] != (s.hall.plans as Array)[1] and s.chronicle.back().kind == "campana")
	# Con el barrio de tu parte, tu apoyo decide. Con el barrio en contra, hunde a quien apoyes.
	var wins := []
	for view: float in [95.0, 5.0]:
		for who in s.count:
			s.regard[who] = view
		s.back(1)
		var votes := 0
		for who in s.count:
			votes += int(s.status[who] == Society.FREE and s.events.vote_of(who) == int(list[1]))
		wins.append(votes)
	_check(out, "tu_apoyo_pesa_segun_tu_fama", int(wins[0]) > int(wins[1]) + 40, str(wins))
	s.day = int(s.hall.vote_day)
	var result := s.events.tally()
	var plan: Dictionary = Society.rules().platforms[str(s.hall.platform)]
	_check(out, "hay_alcaldia_nueva", int(s.hall.mayor) == int(result.winner) and (s.hall.candidates as Array).is_empty() and is_equal_approx(float(s.hall.tax), float(Society.rules().economy.tax) + float(plan.tax)) and int(s.hall.vote_day) > s.day)
	s.free()


func _court(tree: SceneTree, out: Array) -> void:
	var s := _town(tree)
	Economy.reset()
	Economy.credit(1000, "prueba")
	var court := s.court
	var seen: Array = s.members(20) + s.members(21)
	var victim: int = s.members(22)[0]
	court.charge("caricia", seen)
	_check(out, "lo_bueno_no_es_delito", court.sheet.is_empty())
	court.charge("agresion", seen, victim)
	_check(out, "queda_apuntado", court.sheet.has("agresion") and int(court.sheet.agresion.count) == 1 and (court.sheet.agresion.who as Array).size() == seen.size() and court.gravity() == 30.0)
	for who: int in seen:
		s.regard[who] = 10.0
	var hard := court.verdict("defensa", 0.5)
	for who: int in seen:
		s.regard[who] = 90.0
	var soft := court.verdict("defensa", 0.5)
	_check(out, "los_testigos_deciden", bool(hard.guilty) and not bool(soft.guilty) and float(hard.evidence) > float(soft.evidence) + 2.0 and (hard.lines as Array).size() >= seen.size(), "%.1f %.1f" % [hard.evidence, soft.evidence])
	# La familia de la víctima declara siempre en contra, por bien que le caigas.
	court.charge("agresion", [s.members(22)[1]], victim)
	s.regard[s.members(22)[1]] = 95.0
	_check(out, "la_familia_de_la_victima_no_perdona", (court.testimony().lines as Array).any(func(line: String) -> bool: return line.contains("su familia")))
	for who: int in seen:
		s.regard[who] = 10.0
	var plea := court.verdict("culpable")
	var lost := court.verdict("defensa", 0.0)
	var lawyer := court.verdict("abogado", 0.0)
	_check(out, "confesar_rebaja", bool(plea.guilty) and int(plea.fine) > 0 and int(plea.fine) < int(lost.fine) and int(lawyer.fee) > 0 and float(lawyer.evidence) < float(lost.evidence))
	var money := Economy.balance
	var treasury := float(s.hall.treasury)
	var victim_money := s.money[victim]
	var done := court.apply(plea)
	_check(out, "se_paga_la_multa", Economy.balance == money - int(plea.fine) and court.record == 1 and court.sheet.is_empty() and float(s.hall.treasury) == treasury and s.money[victim] > victim_money and (done.text as Array).size() > 0)
	court.charge("agresion", seen, victim)
	court._touched.clear()
	court.charge("agresion", seen, victim)
	_check(out, "reincidir_sale_caro", int(court.verdict("culpable").fine) > int(plea.fine))
	# Sin dinero, se paga barriendo. Lo gordo lleva calabozo y el mundo sigue mientras tanto.
	Economy.debit(Economy.balance, "prueba")
	court.charge("muerte", seen, victim)
	var day := s.day
	var big := court.apply(court.verdict("culpable"))
	_check(out, "sin_dinero_trabajos_y_calabozo", int(big.hours) > 10 and (big.text as Array).any(func(line: String) -> bool: return line.contains("barriendo")) and (big.text as Array).any(func(line: String) -> bool: return line.contains("calabozo")) and s.day >= day, str(big.hours))
	# A los vecinos también los juzgan.
	var thief: int = s.members(30)[0]
	var job := s.work[thief]
	var sentence := s.court.try_citizen(thief, "robo", false)
	_check(out, "un_vecino_va_al_calabozo", s.status[thief] == Society.JAILED and s.until[thief] == s.day + int(sentence.days) and s.work[thief] < 0 and (job < 0 or not (s.businesses[job].staff as Array).has(thief)) and s.chronicle.back().kind == "condena", "%d %d %d %s" % [s.status[thief], s.until[thief], s.work[thief], s.chronicle.back().kind])
	s.day += int(sentence.days)
	s.court.releases()
	_check(out, "y_sale", s.status[thief] == Society.FREE and s.chronicle.back().kind == "sale")
	var again := s.court.try_citizen(thief, "robo", false)
	_check(out, "al_reincidente_le_cae_mas", int(again.days) >= int(sentence.days))
	var kin_view := s.regard_of(s.members(31)[1])
	s.court.wronged(s.members(31)[0])
	_check(out, "denunciar_en_falso_se_paga", s.regard_of(s.members(31)[1]) < kin_view - 10.0)
	Economy.reset()
	s.free()


func _you(tree: SceneTree, out: Array) -> void:
	var s := _town(tree)
	var f := 15
	var list := s.members(f)
	var hurt: int = list[0]
	var friend := -1
	var foe := -1
	for who in s.count:
		if s.family[who] != f and friend < 0:
			friend = who
		elif s.family[who] != f and s.family[who] != s.family[friend] and foe < 0:
			foe = who
	s.set_tie(hurt, friend, 90.0)
	s.set_tie(hurt, foe, 5.0)
	s.set_tie(hurt, list[1], 90.0)
	s.add_regard(hurt, -45.0)
	s.spread(hurt, -45.0)
	_check(out, "su_casa_se_entera", s.regard_of(list[1]) < 35.0 and s.regard_of(friend) < 45.0 and s.regard_of(foe) > 50.0, "%.0f %.0f %.0f" % [s.regard_of(list[1]), s.regard_of(friend), s.regard_of(foe)])
	for who: int in list:
		s.regard[who] = 10.0
	s._standing(f)
	_check(out, "te_retiran_el_saludo", int(s.families[f].told) == -1 and s.chronicle.back().kind == "frio")
	var shop := s.business("bar")
	var fair := s.player_price("comida", "bar")
	shop.owner = hurt
	_check(out, "y_te_cobran_mas", s.player_price("comida", "bar") > fair * 1.2)
	for who: int in list:
		s.regard[who] = 95.0
	s._standing(f)
	_check(out, "o_te_hacen_precio", int(s.families[f].told) == 1 and s.player_price("comida", "bar") < fair and s.chronicle.back().kind == "calor")
	s.court.record = 2
	_check(out, "con_antecedentes_todo_sube", s.player_price("comida", "bar") > fair * float(Society.rules().player.discount))
	# Lo que pagas tú va a las cajas del pueblo; las multas, al Ayuntamiento.
	var till := 0.0
	for one: Dictionary in s._open_of("comida"):
		till += float(one.till)
	var treasury := float(s.hall.treasury)
	s._on_player_money("debit", 100, "comida")
	s._on_player_money("debit", 50, "multa")
	var now := 0.0
	for one: Dictionary in s._open_of("comida"):
		now += float(one.till)
	_check(out, "tu_dinero_circula", now > till + 80.0 and float(s.hall.treasury) > treasury + 60.0)
	s.free()


func _many(tree: SceneTree, out: Array) -> void:
	var s := _town(tree, 1000)
	var start := Time.get_ticks_usec()
	s.advance(24)
	var day_ms := float(Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	for _i in 2000:
		s.tick(0.016)
	var frame_ms := float(Time.get_ticks_usec() - start) / 2000000.0
	_check(out, "mil_personas_no_pesan", s.count == 1000 and day_ms < 900.0 and frame_ms < 0.05, "día %.0f ms, fotograma %.4f ms" % [day_ms, frame_ms])
	var worst := 0.0
	for _h in 48:
		start = Time.get_ticks_usec()
		s.hourly()
		worst = maxf(worst, float(Time.get_ticks_usec() - start) / 1000.0)
	_check(out, "una_hora_no_da_tirones", worst < 60.0, "%.1f ms" % worst)
	s.free()


func _save(tree: SceneTree, out: Array) -> void:
	var s := _town(tree)
	_days(s, 12)
	s.court.charge("robo", [3, 4], -1)
	s.court.record = 2
	var state: Dictionary = JSON.parse_string(JSON.stringify(s.export_state()))
	var copy := _town(tree)
	copy.import_state(state)
	var same := copy.day == s.day and Array(copy.first) == Array(s.first) and Array(copy.family) == Array(s.family) and Array(copy.status) == Array(s.status) and Array(copy.work) == Array(s.work)
	same = same and copy.ties.size() == s.ties.size() and copy.debts.size() == s.debts.size() and copy.families.size() == s.families.size() and copy.court.record == 2 and copy.court.sheet.has("robo")
	var a: int = (s.families[1].members as Array)[0]
	var b: int = (s.families[1].members as Array)[1]
	_check(out, "se_guarda_y_se_recupera", same and is_equal_approx(copy.tie(a, b), snappedf(s.tie(a, b), 0.1)) and copy.circle(a).size() == s.circle(a).size() and int(copy.hall.mayor) == int(s.hall.mayor) and copy.chronicle.size() == mini(40, s.chronicle.size()))
	_days(copy, 3)
	_check(out, "y_sigue_viviendo", copy.day == s.day + 3)
	var small := _town(tree, 120)
	small.import_state(state)
	_check(out, "una_partida_de_otro_tamaño_no_rompe", small.count == 120 and small.day == 1)
	for town: Society in [s, copy, small]:
		town.free()


## Con la ciudad en marcha: los vecinos con cuerpo son parte del pueblo.
func _street(tree: SceneTree, out: Array) -> void:
	Wanted.reset()
	Economy.reset()
	var city := (load("res://scenes/main/city.tscn") as PackedScene).instantiate()
	tree.root.add_child(city)
	var town := city.get_node("Neighbors") as Neighbors
	var s := city.get_node("Society") as Society
	for _i in 200:
		await tree.physics_frame
		if town.map.ready:
			break
	town.set_process(false)
	s.set_process(false)
	(city.get_node("StreetLife") as Node).set_process(false)
	var crimes := city.get_node("Crimes") as Crimes
	crimes.set_process(false)
	GameFlow.story.begin_free()
	var named := 0
	for i in s.bodies:
		named += int(s.first[s.seat[i]] == town.residents[i].name and s.surname(s.seat[i]) != "" and s.resident(s.seat[i]) == town.residents[i])
	_check(out, "los_vecinos_son_del_pueblo", s.bodies == town.residents.size() and named == s.bodies and s.count == int(Society.rules().population), "%d de %d" % [named, s.bodies])
	var moroccan := 0
	for i in s.bodies:
		if town.residents[i].name in ["Khadija", "Youssef", "Salma", "Karim"]:
			moroccan += int((Society.rules().surnames_ma as Array).has(s.surname(s.seat[i])))
	_check(out, "apellidos_de_su_tierra", moroccan == 4, str(moroccan))
	# Dos vecinos con cuerpo: el lazo es el de siempre, el de Resident.
	var one := town.residents[0]
	var other := town.residents[1]
	s.set_tie(s.citizen(one), s.citizen(other), 33.0)
	_check(out, "entre_vecinos_manda_su_lazo", one.bond(other.id) == 33.0 and other.bond(one.id) == 33.0 and not s.ties.has(s._key(0, 1)))
	# Lo que ven de ti queda apuntado, y su casa se entera.
	var victim := town.residents[2]
	var c := s.citizen(victim)
	var kin: int = s._dearest(c)
	var view := s.regard_of(kin)
	town.witness("agresion", victim.body.global_position, victim.body)
	for i in s.count:
		s._attend(i)
	_check(out, "te_ven_y_queda_apuntado", s.court.sheet.has("agresion") and (s.court.sheet.agresion.victims as Array).has(c) and s.regard_of(kin) < view - 8.0, "%.0f -> %.0f" % [view, s.regard_of(kin)])
	# Te detienen: decide el juez, no la multa de siempre.
	Economy.credit(500, "prueba")
	var money := Economy.balance
	GameFlow.arrest()
	_check(out, "te_espera_el_juez", s.court.pending and Economy.balance == money)
	var result := s.court.apply(s.court.verdict("culpable"))
	_check(out, "y_te_condena", bool(result.guilty) and Economy.balance < money and s.court.record == 1 and not s.court.pending)
	# Hablar: te cuentan lo de su casa y puedes echar una mano.
	var poor := town.residents[5]
	var p := s.citizen(poor)
	var pick := s.talk_option(poor)
	_check(out, "te_hablan_de_su_casa", not pick.is_empty() and str(pick.reply) != "")
	s.families[s.family[p]].arrears = 3
	s.money[p] = -40.0
	pick = s.talk_option(poor)
	var opinion := poor.opinion
	var cash := Economy.balance
	town.answered(poor, pick)
	_check(out, "puedes_echar_una_mano", str(pick.do) == "prestar" and Economy.balance == cash - int(Society.rules().player.lend) and s.money[p] > 0.0 and poor.opinion > opinion + 10.0 and int(s.families[s.family[p]].arrears) == 0)
	# Dos casas reñidas: si las dos te aprecian, puedes sentarlas a la mesa.
	var f := s.family[p]
	var g := s.family[s.citizen(town.residents[9])]
	if g == f:
		g = s.family[s.citizen(town.residents[10])]
	s.events.feud(f, g)
	for who: int in s.members(f) + s.members(g):
		s.add_regard(who, 100.0)
	s._standing(f)
	s._standing(g)
	s.families[f].arrears = 0
	s.money[p] = 50.0
	pick = s.talk_option(poor)
	town.answered(poor, pick)
	_check(out, "pones_paz_entre_familias", str(pick.get("do", "")) == "paz_familias" and s.grudge(f, g) == 0 and s.chronicle.back().kind == "paces_tuyas", str(pick))
	# Alguien muere por tu mano: su casa lo sabe y llega otra persona, con su gente.
	var dead := town.residents[12]
	var d := s.citizen(dead)
	var family := s.family[d]
	var mourner := s._dearest(d)
	var before := s.regard_of(mourner)
	var name := dead.name
	EventBus.casualty.emit(dead.body, true)
	var next := s.citizen(dead)
	_check(out, "matar_tiene_familia", s.status[d] == Society.GONE and s.slot[d] == -1 and int(s.families[family].mourning) > s.day and s.regard_of(mourner) < before - 15.0, "%.0f -> %.0f" % [before, s.regard_of(mourner)])
	_check(out, "quien_llega_ya_era_del_pueblo", next != d and next >= 0 and s.slot[next] == 12 and dead.name == s.first[next] and s.surname(next) != "" and s.status[next] == Society.FREE and (dead.name != name or s.surname(next) != s.surname(d)))
	# Un ladrón detenido pasa por el juez.
	crimes.settle()
	var thief := town.by_id(crimes.thieves[0])
	var t := s.citizen(thief)
	crimes.judged.emit(thief, "robo", false, true)
	_check(out, "al_ladron_lo_juzgan", s.status[t] == Society.JAILED and s.until[t] > s.day)
	town.replace(thief)
	_check(out, "y_su_sitio_lo_ocupa_otro", s.citizen(thief) != t and s.status[t] == Society.JAILED and s.slot[t] == -1)
	# El panel y los precios.
	var text := SocietyPanel.town_text(s) + SocietyPanel.homes_text(s) + SocietyPanel.news_text(s)
	_check(out, "el_panel_lo_cuenta", text.contains("Alcaldía") and text.contains("Los ") and text.contains("Condenas: 1"))
	(city.get_node("Heist") as Heist)._prices()
	var meal := Needs.meal_cost
	s.price.comida = 1.6
	(city.get_node("Heist") as Heist)._prices()
	_check(out, "la_comida_sube_contigo", Needs.meal_cost > meal, "%d -> %d" % [meal, Needs.meal_cost])
	# Guardar con la ciudad entera.
	var state: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.collect()))
	_check(out, "va_en_la_partida", state.has("society") and (state.society.first as Array).size() == s.count and int(state.society.court.record) == 1)
	city.queue_free()
	await tree.process_frame
	GameFlow.story.reset()
	Needs.reset()
