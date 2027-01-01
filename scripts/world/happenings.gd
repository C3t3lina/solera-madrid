class_name Happenings
extends RefCounted
## Sucesos que nadie ha escrito: salen del estado del pueblo, y cada uno deja el pueblo distinto.
## Cada hora se juntan los que podrían pasar ahora, con su peso, y se sortea uno.

var s: Society
## Cuándo pasó por última vez cada clase de suceso.
var last: Dictionary = {}


func _init(society: Society) -> void:
	s = society


static func rules() -> Dictionary:
	return Society.rules().events


func can(kind: String) -> bool:
	return s.day - int(last.get(kind, -99)) >= int(rules().cooldown_days.get(kind, 0))


func _some(amount: int) -> Array[int]:
	var out: Array[int] = []
	for _n in amount:
		var c := s.rng.randi() % s.count
		if s.status[c] == Society.FREE and not out.has(c):
			out.append(c)
	return out


func _seen(people: Array) -> bool:
	return people.any(func(c: int) -> bool: return c >= 0 and s.slot[c] >= 0)


func hourly() -> void:
	if s.rng.randf() > float(rules().per_hour):
		return
	var options: Array = []
	_love(options)
	_debts(options)
	_work(options)
	_public(options)
	_luck(options)
	_feuds(options)
	options = options.filter(func(item: Array) -> bool: return can(str(item[1])))
	var total := 0.0
	for item: Array in options:
		total += float(item[0])
	if total <= 0.0:
		return
	var roll := s.rng.randf() * total
	for item: Array in options:
		roll -= float(item[0])
		if roll <= 0.0:
			last[str(item[1])] = s.day
			(item[2] as Callable).call()
			return


func daily() -> void:
	s.court.releases()
	_elections()
	_arrivals()


# --- Amores ------------------------------------------------------------------

func _single(c: int) -> bool:
	return s.status[c] == Society.FREE and s.spouse[c] < 0 and s.dating[c] < 0


func _love(options: Array) -> void:
	var book := rules()
	for c in _some(10):
		if not _single(c) or s.age[c] > 70:
			continue
		for pair: Array in s.circle(c):
			var other := int(pair[0])
			if float(pair[1]) < float(book.romance_tie):
				break
			if _single(other) and s.family[other] != s.family[c] and absi(s.age[c] - s.age[other]) <= 15:
				options.append([2.0, "noviazgo", func() -> void: court_pair(c, other)])
				break
	for c in s.count:
		var other := s.dating[c]
		if other > c and s.at_large(c) and s.at_large(other):
			if s.tie(c, other) < float(book.break_tie):
				options.append([3.0, "ruptura", func() -> void: split(c, other)])
			elif s.day - s.since[c] >= int(book.wed_days) and s.tie(c, other) >= float(book.wed_tie):
				options.append([5.0, "boda", func() -> void: wed(c, other)])
		other = s.spouse[c]
		if other > c and s.at_large(c) and s.at_large(other):
			if s.tie(c, other) < 18.0:
				options.append([1.0, "ruptura", func() -> void: split(c, other)])
			elif s.age[c] < 46 and s.age[other] < 46 and int(s.families[s.family[c]].children) < 3 and (s.since[c] <= 1 or s.day - s.since[c] >= int(book.birth_after)) and s.day - int(s.families[s.family[c]].get("born", -99)) >= int(book.birth_gap):
				options.append([0.12, "nacimiento", func() -> void: birth(c)])


func court_pair(a: int, b: int) -> void:
	s.dating[a] = b
	s.dating[b] = a
	s.since[a] = s.day
	s.since[b] = s.day
	s.remember(a, b, "noviazgo")
	s.note("noviazgo", {"yo": s.full_name(a), "el": s.full_name(b)}, [a, b])


func wed(a: int, b: int) -> void:
	var fa := s.family[a]
	var fb := s.family[b]
	var peace := s.grudge(fa, fb) > 0
	s._marry(a, b)
	s.remember(a, b, "boda")
	var words := {"yo": s.full_name(a), "el": s.full_name(b), "familia": str(s.families[fa].surname), "otra": str(s.families[fb].surname)}
	var guests: Array = s.members(fa) + s.members(fb)
	for guest: int in guests:
		if guest != a and guest != b and s.money[guest] > 40.0:
			s.money[guest] -= 10.0
			s.money[a] += 10.0
		s.cheer(guest, 10.0)
	s.join_families(a, b)
	s.families[fa].wedding = s.day
	s.note("boda_paz" if peace else "boda", words, [a, b], true)
	_show("boda", guests)
	var host := s.resident(a) if s.resident(a) != null else s.resident(b)
	var hours: Array = Neighbors.rules().party.hours
	if host != null and not host.away and s.is_inside_tree() and GameClock.hour >= float(hours[0]) and GameClock.hour <= float(hours[1]) and s.town.party_left <= 0.0:
		s.town.start_party(host)


func split(a: int, b: int) -> void:
	var wed_before := s.spouse[a] == b
	s.dating[a] = -1
	s.dating[b] = -1
	if wed_before:
		s.spouse[a] = -1
		s.spouse[b] = -1
	s.shift(a, b, -15.0, "ruptura")
	take_sides(a, b, 5.0)
	s.cheer(a, -14.0)
	s.cheer(b, -14.0)
	s.note("ruptura", {"yo": s.full_name(a), "el": s.full_name(b)}, [a, b])


func birth(c: int) -> void:
	var group := s.families[s.family[c]]
	group.children = int(group.children) + 1
	group.born = s.day
	for other: int in s.members(s.family[c]):
		s.cheer(other, 12.0)
	s.note("nacimiento", {"familia": str(group.surname)}, [c])


# --- Deudas y apuros ---------------------------------------------------------

func _debts(options: Array) -> void:
	var book: Dictionary = Society.rules().economy
	for debt in s.debts:
		if s.day - int(debt.day) >= int(book.loan_days) and not bool(debt.get("claimed", false)) and s.at_large(int(debt.from)) and s.at_large(int(debt.to)):
			options.append([1.2, "deuda", func() -> void: claim(debt)])
			break
	for group in s.families:
		var f := int(group.id)
		if int(group.arrears) >= int(book.arrears_evict):
			if _seen(s.members(f)):
				options.append([3.0, "arrimo", func() -> void: huddle(f)])
			else:
				options.append([3.0, "desahucio", func() -> void: evict(f)])
		elif int(group.arrears) >= 2:
			options.append([2.0, "colecta", func() -> void: collect(f)])


func claim(debt: Dictionary) -> void:
	var a := int(debt.from)
	var b := int(debt.to)
	debt.claimed = true
	s.shift(a, b, -12.0, "deuda")
	s.note("deuda", {"yo": s.full_name(a), "el": s.full_name(b)}, [a, b])
	var one := s.resident(a)
	var other := s.resident(b)
	if one != null and other != null and s.is_inside_tree() and s.town._around(one) and s.town._around(other):
		s.town.chat(one, other, "discusion")


## Los vecinos con corazón juntan dinero para una casa que no llega. A veces eso arregla viejas riñas.
func collect(f: int) -> void:
	var list := s.members(f)
	if list.is_empty():
		return
	var pot := 0.0
	var givers: Array[int] = []
	for c in _some(24):
		if s.family[c] != f and s.generous_of(c) > 0.55 and s.money[c] > 180.0:
			s.money[c] -= 20.0
			pot += 20.0
			givers.append(c)
	if givers.is_empty():
		return
	for c: int in list:
		s.money[c] = maxf(s.money[c], 0.0) + pot / list.size()
		s.cheer(c, 8.0)
	s.families[f].arrears = 0
	for giver in givers:
		s.shift(giver, list[0], 7.0, "colecta")
		if s.grudge(s.family[giver], f) > 0:
			reconcile(s.family[giver], f, giver)
	s.note("colecta", {"familia": str(s.families[f].surname), "dinero": Economy.format_money(int(pot))}, givers.slice(0, 2) + list.slice(0, 1), _seen(list))


func evict(f: int) -> void:
	var group := s.families[f]
	for c: int in s.members(f):
		s.leave_work(c)
		s.status[c] = Society.GONE
	s.note("desahucio", {"familia": str(group.surname)}, [], false)


## Con alguien del barrio dentro no se van: se aprietan todos en una casa.
func huddle(f: int) -> void:
	var group := s.families[f]
	group.arrears = 2
	for c: int in s.members(f):
		s.money[c] = maxf(s.money[c], 0.0)
		s.cheer(c, -10.0)
	s.note("arrimo", {"familia": str(group.surname)}, s.members(f).slice(0, 2), true)


func inherit(c: int, heirs: Array) -> void:
	var estate := maxf(0.0, s.money[c])
	s.money[c] = 0.0
	heirs = heirs.filter(func(other: int) -> bool: return s.status[other] == Society.FREE)
	if heirs.is_empty():
		s.hall.treasury = float(s.hall.treasury) + estate
		return
	var rest := heirs.duplicate()
	var widow := -1
	for other: int in heirs:
		if s.kin(other, c) in ["mujer", "marido"] or s.elder[other] == s.elder[c] and widow < 0 and s.elder[c] == 1:
			widow = other
	if widow >= 0:
		s.money[widow] += estate * 0.5
		estate *= 0.5
		rest.erase(widow)
	if rest.is_empty():
		s.money[heirs[0]] += estate
		return
	if rest.size() >= 2 and s.rng.randf() < 0.35 and estate > 60.0:
		# Un testamento desigual: quien se queda sin nada no lo perdona.
		s.money[rest[0]] += estate
		s.shift(rest[0], rest[1], -30.0, "herencia")
		s.note("herencia_mal", {"yo": s.full_name(rest[0]), "el": s.full_name(rest[1])}, [rest[0], rest[1]], _seen(rest))
		last["herencia"] = s.day
		return
	for other: int in rest:
		s.money[other] += estate / rest.size()
	s.note("herencia", {"yo": s.full_name(rest[0]), "el": s.first[c]}, [rest[0]])


# --- Trabajo -----------------------------------------------------------------

func _work(options: Array) -> void:
	var book := rules()
	var net := 1.0 - float(s.hall.tax)
	for index in s.businesses.size():
		var shop := s.businesses[index]
		if str(shop.kind) == "publico":
			continue
		if not bool(shop.open):
			for c in _some(12):
				if s.money[c] > float(Society.rules().economy.rich):
					options.append([3.0, "apertura", func() -> void: s.reopen(index, c)])
					break
		elif (shop.staff as Array).size() >= 3 and float(shop.wage) * net < s.living_cost() * float(book.strike_wage) and int(shop.strike) < s.day:
			options.append([2.5, "huelga", func() -> void: strike(index)])
	var crimes := _crimes()
	if crimes != null:
		if s.jobless_rate() >= float(book.wave_jobless) and int(s.hall.guard) == 0:
			for i in s.bodies:
				var c := s.seat[i]
				if s.work[c] == Society.JOBLESS and s.money[c] < 20.0 and not crimes.thieves.has(s.town.residents[i].id) and crimes.killer != s.town.residents[i].id and not s.town.residents[i].away and crimes.thieves.size() < int(Crimes.rules().thieves) + 2:
					options.append([2.0, "ola", func() -> void:
						crimes.set_thief(s.town.residents[i], true)
						s.note("ola", {}, [], true)])
					break
		# Con trabajo para todos, los rateros de más lo dejan. Nunca baja de los de siempre.
		if crimes.thieves.size() > int(Crimes.rules().thieves) and s.jobless_rate() < float(book.wave_jobless):
			var id: String = crimes.thieves.back()
			if crimes.job.is_empty() and s.town.by_id(id) != null:
				options.append([1.0, "reforma", func() -> void:
					crimes.set_thief(s.town.by_id(id), false)
					s.note("reforma", {}, [], true)])


func _crimes() -> Crimes:
	return s.get_tree().get_first_node_in_group("crimes") as Crimes if s.town != null and s.is_inside_tree() else null


## Entra quien conoce al dueño. Si no conoce a nadie, entra cualquiera que esté parado.
func hire(index: int) -> void:
	var shop := s.businesses[index]
	var owner := int(shop.owner)
	var pick := -1
	var by_friend := false
	if owner >= 0:
		for pair: Array in s.circle(owner).slice(0, 8):
			var c := int(pair[0])
			if s.work[c] == Society.JOBLESS and s.status[c] == Society.FREE and float(pair[1]) >= 55.0:
				pick = c
				by_friend = true
				break
	if pick < 0:
		for c in _some(16):
			if s.work[c] == Society.JOBLESS:
				pick = c
				break
	if pick < 0:
		return
	s.work[pick] = index
	(shop.staff as Array).append(pick)
	s.cheer(pick, 14.0)
	if by_friend and can("enchufe"):
		last["enchufe"] = s.day
		s.shift(pick, owner, 5.0, "trabajo")
		s.note("enchufe", {"yo": s.full_name(pick), "negocio": str(shop.name), "el": s.first[owner]}, [pick, owner])


func strike(index: int) -> void:
	var shop := s.businesses[index]
	var owner := int(shop.owner)
	var staff: Array = (shop.staff as Array).filter(func(c: int) -> bool: return c != owner)
	shop.strike = s.day + 1
	if str(shop.shop) != "" and s.is_inside_tree():
		GameFlow.career.closed[str(shop.shop)] = GameFlow.story.day
	s.note("huelga", {"negocio": str(shop.name)}, staff.slice(0, 3), _seen(staff))
	_show("huelga", staff)
	if owner < 0 or staff.is_empty():
		return
	if s.generous_of(owner) >= 0.5 or float(shop.till) > float(Society.rules().economy.reserve):
		shop.wage = minf(float(Society.rules().economy.wage_range[1]), float(shop.wage) * 1.15)
		for c: int in staff:
			s.shift(c, owner, 4.0, "jornal")
		s.note("huelga_gana", {"yo": s.full_name(owner), "negocio": str(shop.name)}, [owner], _seen(staff))
		return
	var leader: int = staff[0]
	for c: int in staff:
		if s.tie(c, owner) < s.tie(leader, owner):
			leader = c
	(shop.staff as Array).erase(leader)
	s.work[leader] = Society.JOBLESS
	s.shift(owner, leader, -25.0, "despido")
	take_sides(leader, owner, 6.0)
	for c: int in staff:
		if c != leader:
			s.shift(c, owner, -6.0, "despido")
	s.note("huelga_pierde", {"yo": s.full_name(owner), "el": s.full_name(leader)}, [owner, leader], _seen(staff))


# --- Ayuntamiento ------------------------------------------------------------

func _public(options: Array) -> void:
	var book := rules()
	if float(s.hall.tax) >= float(book.protest_tax):
		options.append([2.0, "protesta", func() -> void: protest("protesta_tax")])
	elif s.jobless_rate() >= float(book.protest_jobless):
		options.append([2.0, "protesta", func() -> void: protest("protesta_paro")])


func protest(kind: String) -> void:
	s.hall.approval = maxf(0.0, float(s.hall.approval) - 12.0)
	var angry: Array = []
	for i in s.bodies:
		if s.mood_of(s.seat[i]) < 58.0 or s.work[s.seat[i]] == Society.JOBLESS:
			angry.append(s.seat[i])
	s.note(kind, {}, angry.slice(0, 3), true)
	_show("protesta", angry)
	if float(s.hall.approval) < 30.0 and (s.hall.candidates as Array).is_empty() and int(s.hall.vote_day) - s.day > int(Society.rules().campaign_days):
		s.hall.vote_day = s.day + int(Society.rules().campaign_days)
		s.note("adelanto", {}, [], true)
		_campaign()


func _elections() -> void:
	if (s.hall.candidates as Array).is_empty() and s.day >= int(s.hall.vote_day) - int(Society.rules().campaign_days):
		_campaign()
	if s.day >= int(s.hall.vote_day) and not (s.hall.candidates as Array).is_empty():
		tally()


func _plan_of(c: int, taken: String) -> String:
	var pick := "guardia"
	if s.money[c] > float(Society.rules().economy.rich) * 0.6:
		pick = "impuestos"
	elif s.generous_of(c) > 0.6:
		pick = "ayudas"
	if pick == taken:
		pick = ["impuestos", "guardia", "ayudas"].filter(func(plan: String) -> bool: return plan != taken)[s.rng.randi() % 2]
	return pick


func _campaign() -> void:
	var a := s._esteemed([])
	var b := s._esteemed([a])
	if a < 0 or b < 0:
		return
	var first_plan := _plan_of(a, "")
	s.hall.candidates = [a, b]
	s.hall.plans = [first_plan, _plan_of(b, first_plan)]
	s.hall.backed = -1
	var plans: Dictionary = Society.rules().platforms
	s.note("campana", {"n": str(maxi(1, int(s.hall.vote_day) - s.day)), "yo": s.full_name(a), "a": str(plans[s.hall.plans[0]].says), "el": s.full_name(b), "b": str(plans[s.hall.plans[1]].says)}, [a, b], true)


## A quién vota. Pesa el cariño, lo que le conviene y, si te aprecia, a quién apoyas tú.
func vote_of(c: int) -> int:
	var best := -1
	var top := -INF
	var list: Array = s.hall.candidates
	for i in list.size():
		var who := int(list[i])
		var plan := str((s.hall.plans as Array)[i])
		var score := s.tie(c, who) if c != who else 200.0
		if plan == "impuestos" and (s.money[c] > 300.0 or s.work[c] >= 0 and int(s.businesses[s.work[c]].owner) == c):
			score += 12.0
		elif plan == "ayudas" and (s.work[c] < 0 or s.money[c] < 60.0):
			score += 14.0
		elif plan == "guardia" and s.generous_of(c) < 0.45:
			score += 8.0
		if int(s.hall.get("backed", -1)) == who:
			score += (s.regard_of(c) - 50.0) * 0.5
		score += float(hash([c, who, int(s.hall.vote_day)]) % 13) - 6.0
		if score > top:
			top = score
			best = who
	return best


func tally() -> Dictionary:
	var list: Array = s.hall.candidates
	var votes := {}
	var total := 0
	for who: int in list:
		votes[who] = 0
	for c in s.count:
		if s.status[c] == Society.FREE:
			votes[vote_of(c)] += 1
			total += 1
	var winner := int(list[0]) if int(votes[list[0]]) >= int(votes[list[1]]) else int(list[1])
	var plan_id := str((s.hall.plans as Array)[list.find(winner)])
	var plan: Dictionary = Society.rules().platforms[plan_id]
	var span: Array = Society.rules().economy.tax_range
	s.hall.mayor = winner
	s.hall.platform = plan_id
	# Cada programa parte de las cifras de siempre: no se acumulan de una alcaldía a otra.
	s.hall.tax = clampf(float(Society.rules().economy.tax) + float(plan.tax), float(span[0]), float(span[1]))
	s.hall.dole = maxf(4.0, float(Society.rules().economy.dole) + float(plan.dole))
	s.hall.guard = int(plan.guard)
	s.hall.approval = 62.0
	s.hall.vote_day = s.day + int(Society.rules().election_days)
	s.hall.candidates = []
	s.note("eleccion", {"yo": s.full_name(winner), "votos": str(votes[winner]), "total": str(total), "a": str(plan.says)}, [winner], true)
	return {"winner": winner, "votes": votes, "total": total}


# --- Suerte ------------------------------------------------------------------

func _luck(options: Array) -> void:
	var book := rules()
	var lucky := _some(1)
	if not lucky.is_empty():
		var c := lucky[0]
		options.append([0.6, "loteria", func() -> void: lottery(c)])
	if s.bodies > 0:
		var c := s.seat[s.rng.randi() % s.bodies]
		options.append([0.5 if s.status[c] == Society.FREE else 0.0, "racha", func() -> void:
			var good := s.rng.randf() < 0.5
			s.cheer(c, 16.0 if good else -16.0)
			s.note("racha_buena" if good else "racha_mala", {"yo": s.full_name(c)}, [c])])
	for c in _some(8):
		if s.slot[c] < 0 and s.age[c] >= int(book.old_age):
			options.append([0.2, "muerte", func() -> void:
				s.note("muerte", {"yo": s.full_name(c), "familia": s.surname(c)}, s.members(s.family[c]).slice(0, 2))
				s.die(c, false)
				_show("luto", s.members(s.family[c]))])
			break


func lottery(c: int) -> void:
	var span: Array = rules().lottery
	var prize := s.rng.randf_range(float(span[0]), float(span[1]))
	s.money[c] += prize
	s.cheer(c, 25.0)
	s.note("loteria", {"yo": s.full_name(c), "dinero": Economy.format_money(int(prize))}, [c], s.slot[c] >= 0)
	for pair: Array in s.circle(c):
		if float(pair[1]) < 32.0 and s.at_large(int(pair[0])):
			s.shift(c, int(pair[0]), -6.0, "envidia")
			s.note("envidia", {"yo": s.first[c], "el": s.full_name(int(pair[0]))}, [c, int(pair[0])])
			break


# --- Familias enfrentadas ----------------------------------------------------

## Cuando dos riñen, cada casa se pone del lado del suyo.
func take_sides(a: int, b: int, amount: float) -> void:
	if s.family[a] == s.family[b]:
		return
	for pair: Array in [[a, b], [b, a]]:
		for kin: int in s.members(s.family[pair[0]]):
			if kin != pair[0] and s.tie(kin, pair[0]) > 50.0 and s.status[kin] == Society.FREE:
				s.set_tie(kin, pair[1], s.tie(kin, pair[1]) - amount * s.tie(kin, pair[0]) / 100.0)


func make_up(a: int, b: int) -> void:
	if s.family[a] == s.family[b]:
		return
	for pair: Array in [[a, b], [b, a]]:
		for kin: int in s.members(s.family[pair[0]]):
			if kin != pair[0] and s.tie(kin, pair[1]) < 45.0:
				s.set_tie(kin, pair[1], s.tie(kin, pair[1]) + 6.0)
	if s.grudge(s.family[a], s.family[b]) > 0 and s.rng.randf() < 0.5:
		reconcile(s.family[a], s.family[b], a)


func _cold_pairs() -> Dictionary:
	var out := {}
	var add := func(a: int, b: int, value: float) -> void:
		if value < 20.0 and s.family[a] != s.family[b] and s.at_large(a) and s.at_large(b):
			var key := mini(s.family[a], s.family[b]) * Society.PAIR + maxi(s.family[a], s.family[b])
			out[key] = int(out.get(key, 0)) + 1
	for key: int in s.ties:
		@warning_ignore("integer_division")
		add.call(key / Society.PAIR, key % Society.PAIR, float(s.ties[key]))
	for i in s.bodies:
		for j in range(i + 1, s.bodies):
			var one := s.town.residents[i]
			var other := s.town.residents[j]
			if one.bonds.has(other.id):
				add.call(s.seat[i], s.seat[j], minf(one.bond(other.id), other.bond(one.id)))
	return out


func _feuds(options: Array) -> void:
	var cold := _cold_pairs()
	for key: int in cold:
		@warning_ignore("integer_division")
		var f := key / Society.PAIR
		var g := key % Society.PAIR
		if int(cold[key]) >= int(rules().feud_pairs) and s.grudge(f, g) == 0:
			options.append([0.3 * int(cold[key]), "feudo", func() -> void: feud(f, g)])
	for pair: Array in s.feuds():
		var f := int(pair[0])
		var g := int(pair[1])
		var key := f * Society.PAIR + g
		var go_between := _mediator(f, g)
		if go_between >= 0:
			options.append([2.5, "paces_familias", func() -> void: reconcile(f, g, go_between)])
		elif not cold.has(key) or s.day - s.grudge(f, g) >= int(rules().feud_days):
			# El tiempo también cura: pasados unos días, vuelven a saludarse.
			options.append([1.0, "paces_solas", func() -> void: reconcile(f, g, -2)])


func feud(f: int, g: int) -> void:
	s.set_grudge(f, g, s.day)
	for a: int in s.members(f):
		for b: int in s.members(g):
			if s.knows(a, b):
				s.set_tie(a, b, s.tie(a, b) - 8.0)
	s.note("feudo", {"familia": str(s.families[f].surname), "otra": str(s.families[g].surname)}, s.members(f).slice(0, 1) + s.members(g).slice(0, 1), _seen(s.members(f) + s.members(g)))


## Alguien generoso que se lleva bien con las dos casas.
func _mediator(f: int, g: int) -> int:
	for c in _some(20):
		if s.family[c] == f or s.family[c] == g or s.generous_of(c) < 0.6:
			continue
		var near_f := s.members(f).any(func(other: int) -> bool: return s.knows(c, other) and s.tie(c, other) >= 62.0)
		var near_g := s.members(g).any(func(other: int) -> bool: return s.knows(c, other) and s.tie(c, other) >= 62.0)
		if near_f and near_g:
			return c
	return -1


## `by`: quién lo ha logrado. -1 eres tú; -2, el tiempo.
func reconcile(f: int, g: int, by: int) -> void:
	if s.grudge(f, g) == 0:
		return
	s.set_grudge(f, g, 0)
	for a: int in s.members(f):
		for b: int in s.members(g):
			if s.knows(a, b):
				s.set_tie(a, b, maxf(s.tie(a, b), 42.0))
				s.remember(a, b, "paces")
	var words := {"familia": str(s.families[f].surname), "otra": str(s.families[g].surname), "yo": s.full_name(by) if by >= 0 else ""}
	var people: Array = s.members(f).slice(0, 1) + s.members(g).slice(0, 1)
	if by == -1:
		for c: int in s.members(f) + s.members(g):
			s.add_regard(c, 8.0)
		s._standing(f)
		s._standing(g)
	var inside := by >= 0 and (s.family[by] == f or s.family[by] == g)
	s.note("paces_tuyas" if by == -1 else ("paces_solas" if by == -2 else ("paces_dentro" if inside else "paces_familias")), words, people, by == -1 or _seen(s.members(f) + s.members(g)))


# --- Gente nueva -------------------------------------------------------------

## Las casas vacías no duran: llega otra familia, sin lazos con nadie.
func _arrivals() -> void:
	if not can("familia_llega"):
		return
	var empty: Array[int] = []
	for c in s.count:
		if s.status[c] == Society.GONE and s.slot[c] < 0:
			empty.append(c)
	if empty.size() < 3:
		return
	last["familia_llega"] = s.day
	var book: Dictionary = Society.rules()
	var used := s.families.map(func(group: Dictionary) -> String: return str(group.surname))
	var free: Array = (book.surnames as Array).filter(func(title: String) -> bool: return not used.has(title))
	var surname := str(free[s.rng.randi() % free.size()]) if not free.is_empty() else str((book.surnames as Array)[s.rng.randi() % (book.surnames as Array).size()])
	var members: Array[int] = []
	var cash: Array = book.economy.start_money
	for c: int in empty.slice(0, 4):
		for other: int in (s._links[c] as Array).duplicate():
			s.forget(c, other)
		(s.families[s.family[c]].members as Array).erase(c)
		s.status[c] = Society.FREE
		s.origin[c] = 0
		s.woman[c] = s.rng.randi() % 2
		s.first[c] = s.new_name(c, members)
		s.age[c] = s.rng.randi_range(20, 60)
		s.elder[c] = 0
		s.spouse[c] = -1
		s.dating[c] = -1
		s.work[c] = Society.JOBLESS
		s.money[c] = s.rng.randf_range(float(cash[0]), float(cash[1]))
		s.mood[c] = 60.0
		s.regard[c] = 50.0
		s.family[c] = s.families.size()
		members.append(c)
	s.families.append({"id": s.families.size(), "surname": surname, "members": members, "home": Vector3.ZERO, "arrears": 0, "children": 0, "grudge": {}, "standing": 50.0, "told": 0, "mourning": 0, "wedding": 0})
	for i in members.size():
		for j in range(i + 1, members.size()):
			s.set_tie(members[i], members[j], s.rng.randf_range(68.0, 92.0))
	s.note("familia_llega", {"familia": surname}, [])


# --- Que se vea --------------------------------------------------------------

## Quien tenga cuerpo y esté en la calle lo dice en voz alta, y los curiosos se acercan.
func _show(kind: String, people: Array) -> void:
	var lines: Array = rules().shouts.get(kind, [])
	var at := Vector3.INF
	for c: int in people:
		if s.voice(c, lines, 6.0) and at == Vector3.INF:
			at = s.resident(c).body.global_position
	if at != Vector3.INF:
		s.gather(at)


func export_state() -> Dictionary:
	return {"last": last.duplicate()}


func import_state(state: Dictionary) -> void:
	last = {}
	for kind: String in state.get("last", {}):
		last[kind] = int(state.last[kind])
