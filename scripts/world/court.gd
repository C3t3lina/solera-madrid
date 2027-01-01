class_name Court
extends RefCounted
## El Juzgado de Solera. Lo que te cae depende de lo que hiciste, de quién lo vio,
## de lo que esa gente piense de ti y de si ya te han condenado antes.

var s: Society
## Tus cargos pendientes: delito -> {count, who: [personas que lo vieron], victims: [...]}.
var sheet: Dictionary = {}
## Condenas que llevas.
var record := 0
## Te han detenido y el juicio espera a que se pueda hablar.
var pending := false
var last: Dictionary = {}
var _touched: Dictionary = {}


func _init(society: Society) -> void:
	s = society


static func rules() -> Dictionary:
	return Society.rules().court


# --- Lo que se te apunta -----------------------------------------------------

## Alguien te ha visto. Solo cuenta lo que está mal.
func charge(deed: String, who: Array, victim: int = -1) -> void:
	if not (rules().gravity as Dictionary).has(deed) or float(Neighbors.rules().deeds[deed].seen) >= 0.0 and victim < 0:
		return
	var entry := _entry(deed, true)
	for c: int in who:
		if c >= 0 and not (entry.who as Array).has(c):
			(entry.who as Array).append(c)
	if victim >= 0 and not (entry.victims as Array).has(victim):
		(entry.victims as Array).append(victim)


## Un delito que apunta la Guardia, lo haya visto un vecino o no.
func crime(crime_id: String, seen: bool) -> void:
	if not seen:
		return
	var deed := "falta"
	for pair: Array in [["theft", "robo"], ["steal", "robo"], ["assault", "agresion"], ["hit", "agresion"], ["kill", "muerte"], ["murder", "muerte"], ["shot", "disparo"], ["fire", "disparo"], ["pick", "hurto"]]:
		if crime_id.contains(str(pair[0])):
			deed = str(pair[1])
			break
	_entry(deed, false)


## El mismo hecho llega por dos caminos (testigos y Guardia): no se cuenta dos veces.
func _entry(deed: String, by_witness: bool) -> Dictionary:
	var now := Time.get_ticks_msec()
	var entry: Dictionary = sheet.get(deed, {"count": 0, "who": [], "victims": []})
	var fresh: Array = _touched.get(deed, [-5000, by_witness])
	if now - int(fresh[0]) > 1500 or bool(fresh[1]) == by_witness:
		entry.count = int(entry.count) + 1
	_touched[deed] = [now, by_witness]
	sheet[deed] = entry
	return entry


func gravity() -> float:
	var sum := 0.0
	for deed: String in sheet:
		sum += float(rules().gravity[deed]) * minf(3.0, float(sheet[deed].count))
	return sum


func charges_text() -> String:
	var parts := PackedStringArray()
	for deed: String in sheet:
		parts.append(str(rules().names[deed]))
	return ", ".join(parts) if not parts.is_empty() else str(rules().names.falta)


# --- Quién declara -----------------------------------------------------------

## Cada testigo habla según lo que piense de ti. Las víctimas y su casa, siempre en contra.
func testimony() -> Dictionary:
	var text: Dictionary = rules().text
	var against := 0.0
	var favor := 0.0
	var lines: Array[String] = []
	var heard := {}
	var hurt := {}
	for deed: String in sheet:
		for victim: int in sheet[deed].victims:
			hurt[s.family[victim]] = true
	for deed: String in sheet:
		for c: int in sheet[deed].who:
			if heard.has(c) or s.status[c] != Society.FREE:
				continue
			heard[c] = true
			var view := s.regard_of(c)
			if hurt.has(s.family[c]):
				against += 1.0
				lines.append(str(text.victim).format({"yo": s.full_name(c)}))
			elif view < 42.0:
				against += (55.0 - view) / 40.0
				lines.append(str(text.against).format({"yo": s.full_name(c), "hecho": str(Neighbors.rules().deeds[deed].says)}))
			elif view >= float(Neighbors.rules().opinion.friend):
				favor += (view - 50.0) / 60.0
				lines.append(str(text.favor).format({"yo": s.full_name(c)}))
	var backers := 0
	for group in s.families:
		if int(group.told) > 0 and backers < 3 and not hurt.has(int(group.id)):
			backers += 1
			favor += 0.4
			lines.append(str(text.family).format({"familia": str(group.surname)}))
	return {"against": against, "favor": favor, "lines": lines, "witnesses": heard.size()}


# --- Sentencia ---------------------------------------------------------------

## Calcula la sentencia sin aplicarla. `roll` fija la suerte en las pruebas.
func verdict(plea: String, roll: float = -1.0) -> Dictionary:
	var book := rules()
	var said := testimony()
	var weight := maxf(float(book.gravity.falta), gravity())
	var evidence := float(book.base_evidence) + float(said.against) - float(said.favor) * 0.8 - (float(book.lawyer_help) if plea == "abogado" else 0.0)
	var guilty := true
	if plea != "culpable":
		var chance := clampf(0.35 + 0.25 * evidence, 0.05, 0.97)
		guilty = (roll if roll >= 0.0 else s.rng.randf()) < chance
	var harsh := float(s.hall.get("severity", 1.0)) * (1.0 + float(book.record_factor) * record) * (1.1 if int(s.hall.guard) > 0 else 1.0)
	var fine := 0
	var hours := 0
	if guilty:
		var scale := float(book.plea_discount) if plea == "culpable" else float(book.lost_factor)
		fine = int(round(weight * float(book.fine_rate) * harsh * scale))
		if weight >= float(book.jail_over):
			hours = int(minf(float(book.jail_hours_max), weight * float(book.jail_hours_per_point) * harsh * scale))
	return {"plea": plea, "guilty": guilty, "fine": fine, "hours": hours, "lines": said.lines, "evidence": evidence, "fee": int(book.lawyer) if plea == "abogado" else 0}


## Cumple la sentencia: multa, trabajos si no llega, calabozo y lo que el barrio saca en claro.
func apply(result: Dictionary) -> Dictionary:
	var book := rules()
	var text: Dictionary = book.text
	var out: Array[String] = []
	out.assign(result.lines)
	if int(result.fee) > 0:
		Economy.debit(int(result.fee), "abogado")
	var hours := int(result.hours)
	if bool(result.guilty):
		record += 1
		var paid := Economy.debit(int(result.fine), "multa")
		out.append(str(text.guilty).format({"multa": Economy.format_money(int(result.fine))}))
		var owed := int(result.fine) - paid
		if owed > 0:
			var work := mini(int(book.work_hours_max), int(ceil(float(owed) / float(book.work_per_hour))))
			hours += work
			out.append(str(text.work).format({"horas": str(work)}))
			for i in s.bodies:
				s.add_regard(s.seat[i], float(book.work_regard))
		if int(result.hours) > 0:
			out.append(str(text.jail).format({"horas": str(int(result.hours))}))
		if record > 1:
			out.append(str(text.record).format({"n": str(record)}))
		# A las víctimas les llega parte de la multa, y ven que se ha hecho justicia.
		var share := float(paid) * float(book.victim_share)
		var victims := _victims()
		for c: int in victims:
			s.money[c] += share / victims.size()
			s.add_regard(c, 6.0)
		if result.plea == "culpable":
			for c: int in _witnesses():
				s.add_regard(c, 3.0)
	else:
		out.append(str(text.free))
		# Quien lo vio con sus ojos no entiende que salgas libre.
		for c: int in _witnesses():
			if s.regard_of(c) < 50.0:
				s.add_regard(c, -5.0)
	sheet.clear()
	pending = false
	if hours > 0:
		s.advance(hours)
		if not GameClock.frozen or true:
			GameClock.set_hour(GameClock.hour + float(hours))
	last = result.duplicate()
	last.hours = hours
	last.text = out
	return last


func _witnesses() -> Array:
	var out: Array = []
	for deed: String in sheet:
		for c: int in sheet[deed].who:
			if not out.has(c):
				out.append(c)
	return out


func _victims() -> Array:
	var out: Array = []
	for deed: String in sheet:
		for c: int in sheet[deed].victims:
			if not out.has(c) and s.status[c] == Society.FREE:
				out.append(c)
	return out


# --- El juicio en pantalla ---------------------------------------------------

## Verdadero si la detención pasa por el juez en vez de por la multa de siempre.
func takes_over() -> bool:
	return s.is_inside_tree() and s.get_tree().get_first_node_in_group("dialog_box") != null


func try_open() -> void:
	var box := s.get_tree().get_first_node_in_group("dialog_box") as DialogBox
	if box == null:
		pending = false
		return
	if box.is_open() or GameFlow.story.busy() or GameFlow.modal_open():
		return
	pending = false
	var text: Dictionary = rules().text
	var said := testimony()
	var intro := str(text.open).format({"juez": s.full_name(int(s.hall.judge)), "cargos": charges_text(), "testigos": str(text.none) if int(said.witnesses) == 0 else str(text.some).format({"n": str(int(said.witnesses))})})
	var fee := int(rules().lawyer)
	var options: Array = [str(text.options[0]), str(text.options[1])]
	if Economy.balance >= fee:
		options.append(str(text.options[2]).format({"precio": Economy.format_money(fee)}))
	box.ask(intro, options, func(index: int) -> void:
		var result := apply(verdict(["culpable", "defensa", "abogado"][index]))
		s.get_tree().create_timer(0.4, false).timeout.connect(func() -> void:
			if not box.is_open():
				box.narrate(result.text, Callable())
			else:
				EventBus.toast_requested.emit(str((result.text as Array).back()))))


# --- Los demás también pasan por aquí ----------------------------------------

## Condena a un vecino. Su casa puede hablar con el juez; si reincide, le cae más.
func try_citizen(c: int, crime: String, by_player: bool) -> Dictionary:
	var book := rules()
	var text: Dictionary = book.text
	var days := float(book.days.get(crime, 2)) * float(s.hall.get("severity", 1.0))
	if s.past(c, c).any(func(item: Array) -> bool: return str(item[1]) == "condena"):
		days *= float(book.repeat)
	if int(s.hall.guard) > 0:
		days += 1.0
	var judge := int(s.hall.judge)
	var soft := false
	for other: int in s.members(s.family[c]):
		if other != c and s.knows(other, judge) and s.tie(other, judge) >= 65.0:
			soft = true
	if soft:
		days = maxf(1.0, days * 0.6)
	var total := maxi(1, int(round(days)))
	s.status[c] = Society.JAILED
	s.until[c] = s.day + total
	s.remember(c, c, "condena")
	s.leave_work(c)
	for other: int in s.members(s.family[c]):
		if other != c:
			s.cheer(other, -14.0)
			if by_player:
				s.add_regard(other, -6.0 if crime == "robo" else 0.0)
	var words := {"juez": s.full_name(judge), "yo": s.full_name(c), "dias": str(total), "delito": "robo" if crime == "robo" else "homicidio"}
	s.log_line("condena", str(text.npc_soft if soft else text.npc).format(words), [c], true)
	return {"days": total, "soft": soft}


## Denunciaste a quien no era: su casa lo sabe.
func wronged(c: int) -> void:
	var grade := float(rules().innocent_regard)
	for other: int in s.members(s.family[c]):
		if other != c:
			s.add_regard(other, grade)
	s._standing(s.family[c], c)
	s.log_line("inocente", str(rules().text.innocent).format({"familia": s.surname(c), "yo": s.first[c]}), [c], true)


func releases() -> void:
	for c in s.count:
		if s.status[c] == Society.JAILED and s.until[c] <= s.day:
			s.status[c] = Society.FREE
			s.mood[c] = 45.0
			s.log_line("sale", str(rules().text.npc_out).format({"yo": s.full_name(c), "familia": s.surname(c)}), [c], true)


func export_state() -> Dictionary:
	return {"sheet": sheet.duplicate(true), "record": record}


func import_state(state: Dictionary) -> void:
	record = int(state.get("record", 0))
	sheet = {}
	for deed: String in state.get("sheet", {}):
		var entry: Dictionary = state.sheet[deed]
		sheet[deed] = {"count": int(entry.count), "who": (entry.who as Array).map(func(value: Variant) -> int: return int(value)), "victims": (entry.victims as Array).map(func(value: Variant) -> int: return int(value))}
