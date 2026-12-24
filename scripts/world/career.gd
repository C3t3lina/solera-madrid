class_name Career
extends Node
## De qué lado vives: guardia, caco o vecino. Las decisiones y lo que traen después están en roles.json.
## Sin papel elegido (role = "") este sistema no hace nada.

signal changed
## Acabas de elegir: lo oye tu compañero.
signal decided(pick: Dictionary)

var role := ""
## Lo que el barrio piensa de ti, de 0 a 100.
var fame := 50.0
## Trabajo hecho en tu papel: detenciones, golpes o buenas acciones.
var merit := 0
## Cosas turbias que saben de ti cuando llevas placa.
var corrupt := 0
var flags: Dictionary = {}
var seen: Array = []
## Consecuencias por llegar: {left (minutos de juego), outcome, who, text}
var pending: Array[Dictionary] = []
## Diario de decisiones: {day, text, result}
var log_book: Array = []
var ended := false
## Preguntas que no esperan al reparto normal: {id, who}
var queue: Array[Dictionary] = []
## Comercio en el que estás metido, y cómo han quedado los demás (id -> último día que les dura).
var place := ""
var robbed: Dictionary = {}
var closed: Dictionary = {}
var dear: Dictionary = {}
## Tu compañero de patrulla.
var mate_name := ""
var trust := 50.0
var mate_gone := 0
var covered := 0
## Quien viene en persona a contarte algo: {card, who, left}
var visit: Dictionary = {}
var _wait := 0.0
var _gap := 0.0
var _day := 0
var _arrest: Combatant


func _ready() -> void:
	EventBus.crime_committed.connect(_on_crime)
	EventBus.player_arrested.connect(_on_arrested)


static func rules() -> Dictionary:
	return GameData.roles


static func _span(key: String) -> float:
	return randf_range(float(rules()[key][0]), float(rules()[key][1]))


func info() -> Dictionary:
	return rules().roles.get(role, {})


func reset() -> void:
	role = ""
	fame = 50.0
	merit = 0
	corrupt = 0
	flags = {}
	seen = []
	pending = []
	log_book = []
	ended = false
	queue = []
	_arrest = null
	_day = 0
	place = ""
	robbed = {}
	closed = {}
	dear = {}
	mate_name = ""
	trust = 50.0
	mate_gone = 0
	covered = 0
	visit = {}


func start(id: String) -> void:
	reset()
	role = id
	fame = float(info().fame)
	_wait = _span("first_seconds")
	_day = GameFlow.story.day
	var money := int(info().money)
	if money < 0:
		Economy.debit(-money, "vida")
	_dress()
	changed.emit()


## Cambiar de bando a mitad de partida: se conserva la fama, no los méritos.
func switch_to(id: String) -> void:
	role = id
	merit = 0
	corrupt = 0
	ended = false
	seen = []
	queue = []
	_wait = _span("first_seconds")
	_dress()
	if str(info().tip) != "":
		_toast(str(info().tip))
	changed.emit()


# --- Tiempo ------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	var story := GameFlow.story
	if role == "" or not story.active or GameClock.frozen or _town() == null or not _town().map.ready:
		return
	if story.day != _day:
		_day = story.day
		_payday()
	for item in pending:
		item.left -= delta * GameClock.minutes_per_real_second
	_gap -= delta
	if not story.scripted():
		_wait -= delta
	if not visit.is_empty():
		_run_visit(delta)
		return
	if not calm():
		return
	if _gap > 0.0:
		return
	if not queue.is_empty():
		var next: Dictionary = queue.pop_front()
		open(rules().special[next.id], next.get("who"))
		return
	for i in pending.size():
		if float(pending[i].left) <= 0.0:
			var due := pending[i]
			pending.remove_at(i)
			_gap = float(rules().consequence_gap)
			_come_due(due)
			return
	if _wait <= 0.0:
		_wait = _span("every_seconds")
		bring(_draw())


## Quien tiene algo que contarte viene a buscarte. Lo demás llega como un aviso.
func bring(card: Dictionary) -> void:
	if card.is_empty():
		return
	var who := _visitor(card)
	if who == null or not _town().come_and_tell(who):
		open(card, who)
		return
	visit = {"card": card, "who": who, "left": float(rules().visit_seconds)}
	_toast(_text("visit", who.name))


func _visitor(card: Dictionary) -> Resident:
	if not card.has("voice"):
		return null
	var here := _player().global_position
	var crimes := _crimes()
	var pool := _town().residents.filter(func(one: Resident) -> bool: return _town()._around(one) and one.body.global_position.distance_to(here) < 120.0 and (str(card.get("from", "")) != "thief" or crimes != null and crimes.thieves.has(one.id)))
	return pool.pick_random() if not pool.is_empty() else null


func _run_visit(delta: float) -> void:
	visit.left -= delta
	var who: Resident = visit.who
	var here: bool = is_instance_valid(who.body) and str(who.plan.get("act", "")) == "saludar" and str(who.plan.get("stage", "")) in ["estar", "espera"] and who.body.global_position.distance_to(_player().global_position) < 3.4
	if here and calm():
		var card: Dictionary = visit.card
		visit = {}
		open(card, who, true)
	elif float(visit.left) <= 0.0:
		# No ha podido llegar: ya vendrá otro rato.
		visit = {}
		_wait = 15.0


## Buen momento para pararse a decidir: a pie, sin persecuciones y sin otra ventana abierta.
func calm() -> bool:
	var player := _player()
	if player == null or str(player.get("mode")) != "foot" or Wanted.level > 1 or GameFlow.paused or get_tree().paused:
		return false
	if GameFlow.story.busy() or GameFlow.modal_open() or Hilo.open or _box() == null:
		return false
	var threat := get_tree().get_first_node_in_group("threat") as Threat
	var crimes := _crimes()
	if threat != null and not threat.phase in ["espera", "resuelto"]:
		return false
	# Un robo lejos no impide pensar. Uno al lado, sí.
	return crimes == null or crimes.job.is_empty() or not is_instance_valid(crimes.job.body) or (crimes.job.body as Node3D).global_position.distance_to(player.global_position) > float(rules().busy_distance)


func _payday() -> void:
	var pay := int(rank().get("pay", 0))
	if pay > 0:
		Economy.credit(pay, "sueldo")
		_toast(_text("pay", "", "", pay))


# --- Decisiones --------------------------------------------------------------

func _draw() -> Dictionary:
	var all: Array = rules().dilemmas.get(role, [])
	# La cartera solo sale cuando has robado una.
	var pool := all.filter(func(item: Dictionary) -> bool: return str(item.get("from", "")) != "victim" and not seen.has(item.id))
	if pool.is_empty():
		seen = []
		pool = all.filter(func(item: Dictionary) -> bool: return str(item.get("from", "")) != "victim")
	return pool.pick_random() if not pool.is_empty() else {}


func dilemma(id: String) -> Dictionary:
	for item: Dictionary in rules().dilemmas.get(role, []):
		if str(item.id) == id:
			return item
	return rules().special.get(id, {})


func _someone(from: String) -> Resident:
	var crimes := _crimes()
	var pool := _town().residents.filter(func(one: Resident) -> bool: return not one.away and (from != "thief" or crimes != null and crimes.thieves.has(one.id)))
	if pool.is_empty():
		pool = _town().residents
	return pool.pick_random() if not pool.is_empty() else null


func open(card: Dictionary, who: Resident = null, in_person: bool = false) -> bool:
	if card.is_empty() or _box() == null or _box().is_open():
		return false
	if who == null and _uses_name(card):
		who = _someone(str(card.get("from", "")))
	# Un respiro entre una ventana y la siguiente.
	_gap = float(rules().consequence_gap)
	if not seen.has(card.id):
		seen.append(card.id)
	var options: Array = card.options
	var says := options.map(func(item: Dictionary) -> String: return _named(str(item.say), who))
	if in_person:
		_face_to_face(card, who, says)
		return true
	_box().ask(_named(str(card.text), who), says, func(index: int) -> void: decide(card, index, who))
	return true


## Te lo cuenta con su voz, y se queda delante hasta que contestas.
func _face_to_face(card: Dictionary, who: Resident, says: Array) -> void:
	var list: Array = []
	for i in says.size():
		list.append({"say": says[i], "index": i})
	who.body.call("engage", "chat", who.body.global_position, _player().global_position)
	_box().converse(who.name, [{"text": str(card.voice), "options": list}], who.body, func(option: Dictionary) -> void: decide(card, int(option.index), who), func() -> void:
		if is_instance_valid(who.body) and str(who.body.get("errand")) == "chat":
			who.body.call("disengage")
		_town().talk_over(who))


func _uses_name(card: Dictionary) -> bool:
	return JSON.stringify(card).contains("{uno}")


## Lo que eliges tiene un efecto ahora y otro que llega más tarde.
func decide(card: Dictionary, index: int, who: Resident) -> void:
	var pick: Dictionary = card.options[index]
	_toast(_named(str(pick.now), who))
	note(_named(str(pick.say), who), "")
	_handle_arrest(str(pick.get("do", "")), who)
	apply(pick, who)
	decided.emit(pick)
	var later: Array = pick.get("later", [])
	if later.is_empty():
		return
	var outcome := _weighted(later)
	pending.append({"left": float(outcome.hours) * float(rules().minutes_per_hour), "outcome": outcome, "who": who.id if who != null else "", "name": who.name if who != null else "", "entry": log_book[-1], "place": place})


## Apunta algo en el diario de decisiones.
func note(text: String, result: String) -> void:
	log_book.append({"day": GameFlow.story.day, "text": text, "result": result})
	if log_book.size() > 60:
		log_book.pop_front()


static func _weighted(list: Array) -> Dictionary:
	var total := 0.0
	for item: Dictionary in list:
		total += float(item.p)
	var roll := randf() * total
	for item: Dictionary in list:
		roll -= float(item.p)
		if roll <= 0.0:
			return item
	return list[-1]


## Llega la consecuencia, y se dice de qué viene.
func _come_due(due: Dictionary) -> void:
	var who := _town().by_id(str(due.who))
	var outcome: Dictionary = due.outcome
	# Si esa persona ya no está en el barrio, el texto conserva su nombre pero no toca a quien ocupa su casa.
	if who != null and who.name != str(due.name):
		who = null
	place = str(due.get("place", ""))
	var line := _named(str(outcome.text), null, str(due.name))
	due.entry.result = line
	GameFlow.story.remember(line)
	_town().news(line)
	var box := _box()
	box.ask("%s«%s»\n\n%s" % [rules().text.because, str(due.entry.text), line], ["Seguir"], func(_index: int) -> void: apply(outcome, who))


func apply(effect: Dictionary, who: Resident) -> void:
	var money := int(effect.get("money", 0))
	if money > 0:
		Economy.credit(money, "decision")
	elif money < 0:
		Economy.debit(-money, "decision")
	if effect.has("fame"):
		_add_fame(float(effect.fame))
	if effect.has("mood"):
		Needs.mood = clampf(Needs.mood + float(effect.mood), 0.0, 100.0)
	if effect.has("hunger"):
		Needs.hunger = clampf(Needs.hunger + float(effect.hunger), 0.0, 100.0)
	if effect.has("feel"):
		GameFlow.story.feel(str(effect.feel))
	if who != null and effect.has("opinion"):
		who.opinion = clampf(who.opinion + float(effect.opinion), 0.0, 100.0)
	if effect.has("town"):
		_everyone(float(effect.town))
	if effect.has("shop") and place != "":
		var until := GameFlow.story.day + 1
		if str(effect.shop) == "close":
			closed[place] = until
		else:
			# El bar marca los precios de la calle.
			dear["bar"] = until
	if effect.has("wanted"):
		Wanted.set_level(maxi(Wanted.level, int(effect.wanted)) if int(effect.wanted) > 0 else 0)
	if effect.has("flag"):
		if str(effect.flag) == "chivato" and not flags.has("chivato") and role == "caco":
			_town().news(_text("betrayed"))
		flags[str(effect.flag)] = true
	if who != null and effect.has("thief") and _crimes() != null:
		_crimes().set_thief(who, str(effect.thief) == "add")
	if effect.has("role"):
		switch_to.call_deferred(str(effect.role))
		return
	if effect.has("merit"):
		add_merit(int(effect.merit))
	if effect.has("corrupt"):
		add_corrupt(int(effect.corrupt))
	changed.emit()


func _add_fame(amount: float) -> void:
	fame = clampf(fame + amount, 0.0, 100.0)
	# La fama corre: todos se enteran un poco.
	_everyone(amount * 0.25)
	if role == "vecino" and fame >= float(rules().badge_fame) and not flags.has("placa"):
		flags["placa"] = true
		queue.append({"id": "placa"})


func _everyone(amount: float) -> void:
	if _town() == null:
		return
	for one in _town().residents:
		one.opinion = clampf(one.opinion + amount, 0.0, 100.0)


# --- Rango -------------------------------------------------------------------

func rank_index() -> int:
	var ranks: Array = info().get("ranks", [])
	var out := 0
	for i in ranks.size():
		if merit >= int(ranks[i].at):
			out = i
	return out


func rank() -> Dictionary:
	var ranks: Array = info().get("ranks", [])
	return ranks[rank_index()] if not ranks.is_empty() else {}


func add_merit(amount: int) -> void:
	if role == "":
		return
	var before := rank_index()
	merit = maxi(0, merit + amount)
	if rank_index() <= before:
		return
	var line := _text("rank").replace("{rango}", str(rank().name))
	_toast(line)
	GameFlow.story.remember(line)
	if rank_index() == (info().ranks as Array).size() - 1 and not ended:
		ended = true
		# Un final según cómo hayas llegado. Después la vida sigue.
		_finale.call_deferred()


func _finale() -> void:
	var box := _box()
	if box == null:
		return
	if box.is_open():
		get_tree().create_timer(0.6).timeout.connect(_finale)
		return
	box.narrate(info().ending["good" if fame >= 50.0 else "bad"], func() -> void: pass)


func add_corrupt(amount: int) -> void:
	if role != "guardia":
		return
	corrupt = maxi(0, corrupt + amount)
	if corrupt >= int(rules().corrupt_limit) and not queue.any(func(item: Dictionary) -> bool: return item.id == "sin_placa"):
		queue.append({"id": "sin_placa"})


## Lo que se ve abajo cuando no hay nada más urgente.
func goal() -> String:
	if role == "" or str(info().goal) == "":
		return ""
	var ranks: Array = info().ranks
	var i := rank_index()
	if i >= ranks.size() - 1:
		return str(info().top).replace("{rango}", str(ranks[i].name))
	var left := int(ranks[i + 1].at) - merit
	var line := str(info().goal)
	if left == 1:
		line = line.replace("te faltan", "te falta").replace("méritos", "mérito").replace("golpes", "golpe")
	return line.replace("{rango}", str(ranks[i].name)).replace("{faltan}", str(left)).replace("{siguiente}", str(ranks[i + 1].name))


func fame_word() -> String:
	if fame >= 75.0:
		return "Te quieren"
	if fame >= 58.0:
		return "Te respetan"
	if fame >= 40.0:
		return "Te observan"
	return "Te temen" if role != "vecino" and fame < 22.0 else "Desconfían de ti"


## Resumen para el panel de la V.
func summary() -> String:
	if role == "":
		return ""
	var lines := PackedStringArray(["%s · %s" % [str(rank().get("name", "")), fame_word()]])
	if role == "guardia" and mate_name != "":
		lines.append("%s, tu compañero: %s" % [mate_name, "daría la cara por ti" if trust >= 75.0 else "se fía de ti" if trust >= 45.0 else "te mira raro"])
	var last := log_book.slice(maxi(0, log_book.size() - 5))
	last.reverse()
	for entry: Dictionary in last:
		lines.append("«%s»" % entry.text)
		lines.append("   → %s" % (entry.result if str(entry.result) != "" else "Aún no sabes qué traerá."))
	return "\n".join(lines)


# --- Guardia -----------------------------------------------------------------

## La radio avisa de los robos aunque no los veas.
func hears_radio() -> bool:
	return role == "guardia"


## Tienes a alguien reducido y decides tú. Falso si no llevas placa: se le detiene sin más.
func ask_arrest(who: Resident, body: Combatant) -> bool:
	if role != "guardia":
		return false
	_arrest = body
	return open(rules().special.arresto, who)


func _handle_arrest(what: String, who: Resident) -> void:
	if what == "devolver":
		Economy.debit(int(Economy.balance * float(rules().repent_share)), "devolucion")
	if not what in ["calabozo", "soltar"] or not is_instance_valid(_arrest):
		return
	if what == "calabozo":
		_crimes()._caught(who, _arrest, true)
	else:
		_crimes().let_go(who, _arrest)
	_arrest = null


# --- Caco --------------------------------------------------------------------

## Entre cacos no se roban, salvo que hayas delatado a alguien.
func spared() -> bool:
	return role == "caco" and not flags.has("chivato")


## A quién puedes meterle la mano en el bolsillo ahora mismo.
func mark() -> Resident:
	var player := _player()
	if role != "caco" or player == null or _town() == null or str(player.get("mode")) != "foot":
		return null
	var best: Resident = null
	var reach := float(rules().steal.reach)
	for one in _town().residents:
		if one.indoors or one.away or not is_instance_valid(one.body) or not bool(one.body.call("is_free")):
			continue
		var gap := one.body.global_position.distance_to(player.global_position)
		if gap < reach:
			best = one
			reach = gap
	return best


func steal_chance(one: Resident) -> float:
	var rule: Dictionary = rules().steal
	var player := _player()
	var chance := float(rule.base) + rank_index() * float(rule.per_rank)
	var visual := one.body.get_node_or_null("Visual") as Node3D
	if visual != null:
		var ahead := visual.global_basis.z
		var to_me := (player.global_position - one.body.global_position).normalized()
		if ahead.dot(to_me) < -0.25:
			chance += float(rule.behind)
	if _watched(one):
		chance += float(rule.watched)
	return clampf(chance, 0.08, float(rule.max))


func _watched(victim: Resident) -> bool:
	var player := _player()
	return get_tree().get_nodes_in_group("combatant").any(func(node: Node) -> bool: return node.get("side") == "guard" and (node as Node3D).global_position.distance_to(player.global_position) < 14.0) or _town().residents.any(func(one: Resident) -> bool: return one != victim and not one.indoors and not one.away and is_instance_valid(one.body) and one.body.global_position.distance_to(player.global_position) < 5.0)


## roll fija la suerte en las pruebas.
func steal(roll: float = -1.0) -> String:
	if role != "caco":
		_toast(_text("not_thief"))
		return "no"
	var who := mark()
	if who == null:
		_toast(_text("nothing"))
		return "nadie"
	var now := Time.get_ticks_msec()
	if now < int(who.get_meta("robbed_until", 0)):
		_toast(_text("again", who.name))
		return "alerta"
	var rule: Dictionary = rules().steal
	who.set_meta("robbed_until", now + int(float(rule.wait_seconds) * 1000.0))
	if (roll if roll >= 0.0 else randf()) > steal_chance(who):
		_caught_stealing(who)
		return "pillado"
	var money := int(randf_range(float(rule.money[0]), float(rule.money[1])) * (1.0 + rank_index() * float(rule.rank_bonus)))
	Economy.credit(money, "hurto")
	who.mood = maxf(0.0, who.mood + float(rule.mood))
	_toast(_text("stolen", who.name, "", money))
	add_merit(1)
	if randf() < float(rule.wallet_chance) and not queue.any(func(item: Dictionary) -> bool: return item.id == "cartera_c"):
		_open_wallet.call_deferred(who)
	changed.emit()
	return "hecho"


func _open_wallet(who: Resident) -> void:
	open(dilemma("cartera_c"), who)


func _caught_stealing(who: Resident) -> void:
	var player := _player()
	_toast(_text("caught", who.name))
	who.opinion = maxf(0.0, who.opinion + float(rules().steal.opinion_caught))
	who.learn("hurto", true)
	_town().witness("hurto", player.global_position, who.body)
	var life := get_tree().get_first_node_in_group("street_life") as StreetLife
	if life != null:
		life.shout(who.body, _text("shout"), 4.0)
	_add_fame(-3.0)
	Wanted.commit_crime("pickpocket", bool(player.call("_witnessed", player.global_position)))


## Dejar el oficio llamando a la Guardia.
func offer_way_out() -> void:
	open.call_deferred(rules().special.retirada)


# --- Lo que haces sin que nadie te pregunte ----------------------------------

func _on_crime(_crime: String, _seen: bool) -> void:
	if role != "guardia" or not GameFlow.story.active:
		return
	_add_fame(-10.0)
	_toast(_text("crime"))
	add_corrupt(1)


func _on_arrested() -> void:
	if role == "caco" and not queue.any(func(item: Dictionary) -> bool: return item.id == "interrogatorio"):
		queue.append({"id": "interrogatorio"})
	elif role == "guardia":
		add_corrupt(1)


# --- Ayudas ------------------------------------------------------------------

func _dress() -> void:
	var player := _player()
	if player != null and player.has_method("wear"):
		player.call("wear", "police" if role == "guardia" else "player")


func _named(line: String, who: Resident, name: String = "alguien") -> String:
	return line.replace("{uno}", who.name if who != null else name).replace("{de}", str(Heist.shop(place).get("of", "de la tienda"))).replace("{tienda}", str(Heist.shop(place).get("name", "la tienda")))


func _text(key: String, one: String = "", victim: String = "", money: int = 0) -> String:
	return str(rules().text[key]).replace("{uno}", one).replace("{victima}", victim).replace("{dinero}", Economy.format_money(money))


func _toast(line: String) -> void:
	EventBus.toast_requested.emit(line)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _town() -> Neighbors:
	return get_tree().get_first_node_in_group("neighbors") as Neighbors


func _crimes() -> Crimes:
	return get_tree().get_first_node_in_group("crimes") as Crimes


func _box() -> DialogBox:
	return get_tree().get_first_node_in_group("dialog_box") as DialogBox


# --- Guardado ----------------------------------------------------------------

func export_state() -> Dictionary:
	var waiting: Array = []
	for item in pending:
		waiting.append({"left": item.left, "outcome": item.outcome, "who": item.who, "name": item.name, "entry": log_book.find(item.entry), "place": item.get("place", "")})
	return {"role": role, "fame": fame, "merit": merit, "corrupt": corrupt, "flags": flags.duplicate(), "seen": seen.duplicate(), "log": log_book.duplicate(true), "pending": waiting, "ended": ended, "queue": queue.map(func(item: Dictionary) -> String: return str(item.id)), "day": _day, "robbed": robbed.duplicate(), "closed": closed.duplicate(), "dear": dear.duplicate(), "mate": mate_name, "trust": trust, "mate_gone": mate_gone, "covered": covered}


func import_state(state: Dictionary) -> void:
	reset()
	role = str(state.get("role", ""))
	if not rules().roles.has(role):
		role = ""
	fame = float(state.get("fame", 50.0))
	merit = int(state.get("merit", 0))
	corrupt = int(state.get("corrupt", 0))
	flags = (state.get("flags", {}) as Dictionary).duplicate()
	seen = (state.get("seen", []) as Array).duplicate()
	log_book = (state.get("log", []) as Array).duplicate(true)
	ended = bool(state.get("ended", false))
	_day = int(state.get("day", GameFlow.story.day))
	robbed = (state.get("robbed", {}) as Dictionary).duplicate()
	closed = (state.get("closed", {}) as Dictionary).duplicate()
	dear = (state.get("dear", {}) as Dictionary).duplicate()
	mate_name = str(state.get("mate", ""))
	trust = float(state.get("trust", 50.0))
	mate_gone = int(state.get("mate_gone", 0))
	covered = int(state.get("covered", 0))
	for id: Variant in state.get("queue", []):
		if rules().special.has(str(id)):
			queue.append({"id": str(id)})
	for item: Dictionary in state.get("pending", []):
		var at := int(item.get("entry", -1))
		pending.append({"left": float(item.left), "outcome": item.outcome, "who": str(item.who), "name": str(item.name), "place": str(item.get("place", "")), "entry": log_book[at] if at >= 0 and at < log_book.size() else {"text": "", "result": ""}})
	_wait = _span("first_seconds")
	_dress()
	changed.emit()
