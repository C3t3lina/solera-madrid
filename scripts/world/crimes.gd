class_name Crimes
extends Node
## Delitos de la vida libre: ladrones, un asesino escondido entre los vecinos y las denuncias del jugador.
## Cualquiera puede ser denunciado. Acusar a quien no ha hecho nada tiene consecuencias.

## robo, asesinato -> ids de quienes los han cometido
var records: Dictionary = {}
var thieves: Array[String] = []
var killer := ""
var clues: Array[String] = []
var known: Dictionary = {}
var enabled := true
## Alguien pasa por el juez. `innocent`: lo denunciaste tú y no era.
signal judged(who: Resident, crime: String, innocent: bool, by_player: bool)
## Delito en marcha: {kind, who (Resident), body (Combatant), victim (Node3D), name, stage, left, loot, mine}
var job: Dictionary = {}
var evidence: Array[Dictionary] = []
## Patrullas en camino: {who, body, guard, crime, left}
var cases: Array[Dictionary] = []
var jailed: Array[Dictionary] = []
var _wait := 0.0
var _night_wait := 60.0
var _next_killer := 0
var _chase := 0.0
var _settled := false


func _ready() -> void:
	add_to_group("crimes")
	_wait = _span("first_seconds")
	EventBus.crime_committed.connect(_on_player_crime)
	EventBus.casualty.connect(_on_casualty)


static func rules() -> Dictionary:
	return GameData.crimes


static func _span(key: String) -> float:
	return randf_range(float(rules()[key][0]), float(rules()[key][1]))


func town() -> Neighbors:
	return get_tree().get_first_node_in_group("neighbors") as Neighbors


func threat() -> Threat:
	return get_tree().get_first_node_in_group("threat") as Threat


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _life() -> StreetLife:
	return get_tree().get_first_node_in_group("street_life") as StreetLife


func _text(key: String, one: String = "", victim: String = "", money: int = 0) -> String:
	return str(rules().text[key]).replace("{uno}", one).replace("{victima}", victim).replace("{dinero}", Economy.format_money(money))


func _tell(line: String) -> void:
	EventBus.toast_requested.emit(line)
	town().news(line)


## Reparte los papeles si aún no se ha hecho.
func ready_to_steal() -> bool:
	if not _settled:
		settle()
	return true


func busy() -> bool:
	return not job.is_empty() or not cases.is_empty()


func _quiet() -> bool:
	return threat() == null or threat().phase in ["espera", "resuelto"]


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	var story := GameFlow.story
	if town() == null or not town().map.ready or GameClock.frozen or not story.active:
		return
	if not _settled:
		settle()
	_wait -= delta
	_night_wait -= delta
	_run_job(delta)
	_run_cases(delta)
	_run_jail(delta)
	_chase_player(delta)
	for i in range(evidence.size() - 1, -1, -1):
		evidence[i].left -= delta
		if float(evidence[i].left) <= 0.0:
			evidence.remove_at(i)
	if not enabled or busy() or not _quiet() or story.busy():
		return
	if killer == "" and story.day >= _next_killer:
		_choose_killer()
	# El asesino espera a la vida libre: los días de historia solo tienen ladrones.
	if not story.scripted() and _night() and _night_wait <= 0.0 and killer != "":
		_night_wait = _span("killer_wait")
		if start_killing():
			return
	if _wait <= 0.0:
		_wait = _span("every_seconds") if start_theft() else 8.0


func _night() -> bool:
	return GameClock.hour >= float(rules().killer_night[0]) or GameClock.hour < float(rules().killer_night[1])


# --- Quién es quién ----------------------------------------------------------

## Los menos generosos roban. El asesino sale del resto y no se distingue de los demás.
func settle() -> void:
	_settled = true
	if thieves.is_empty():
		var list := town().residents.duplicate()
		list.sort_custom(func(a: Resident, b: Resident) -> bool: return float(a.traits.generoso) < float(b.traits.generoso))
		for one: Resident in list.slice(0, int(rules().thieves)):
			thieves.append(one.id)
	if killer == "" and _next_killer == 0:
		_choose_killer()


func _choose_killer() -> void:
	var pool := town().residents.filter(func(one: Resident) -> bool: return not thieves.has(one.id) and not one.away)
	if pool.is_empty():
		return
	var first := _next_killer == 0
	killer = (pool.pick_random() as Resident).id
	clues.clear()
	if not first:
		_tell(_text("killer_new"))


func guilty_of(id: String, crime: String) -> bool:
	return (records.get(id, []) as Array).has(crime)


func _record(id: String, crime: String) -> void:
	var list: Array = records.get_or_add(id, [])
	if not list.has(crime):
		list.append(crime)


func _free_to_act(one: Resident) -> bool:
	return one != null and not one.away and not one.indoors and is_instance_valid(one.body) and bool(one.body.call("is_free"))


# --- Robos -------------------------------------------------------------------

func start_theft(on_player: Variant = null) -> bool:
	var player := _player()
	if player == null:
		return false
	var who: Resident = null
	for id: String in thieves:
		var one := town().by_id(id)
		if _free_to_act(one) and (who == null or one.body.global_position.distance_squared_to(player.global_position) < who.body.global_position.distance_squared_to(player.global_position)):
			who = one
	if who == null:
		return false
	var at := who.body.global_position
	var target: Node3D = null
	var on_foot: bool = str(player.get("mode")) == "foot" and at.distance_to(player.global_position) < 40.0 and Economy.balance > 10 and not GameFlow.career.spared()
	if on_foot and (bool(on_player) if on_player != null else randf() < float(rules().target_player)):
		target = player
	else:
		for one in town().residents:
			if one == who or not _free_to_act(one) or one.body.global_position.distance_to(at) > 45.0:
				continue
			if target == null or one.body.global_position.distance_squared_to(at) < target.global_position.distance_squared_to(at):
				target = one.body
	if target == null:
		return false
	_begin("robo", who, target)
	return true


func _begin(kind: String, who: Resident, target: Node3D) -> void:
	var victim := town().of(target)
	var body := Combatant.embody(who, "thief" if kind == "robo" else "killer", rules()["thief" if kind == "robo" else "killer"], self)
	body.fell.connect(_criminal_down)
	# En la lista de vecinos no se nota nada raro.
	who.cover = "pasea"
	job = {"kind": kind, "who": who, "body": body, "victim": target, "name": victim.name if victim != null else "", "stage": "acecho", "left": float(rules().stalk_seconds), "loot": 0, "mine": target == _player(), "warned": false}
	body.walk_to(target.global_position)


func _run_job(delta: float) -> void:
	if job.is_empty():
		return
	var body: Combatant = job.body if is_instance_valid(job.body) else null
	if body == null:
		job = {}
		return
	job.left -= delta
	match str(job.stage):
		"acecho":
			_stalk(body)
		"huida":
			_flee(body)
		"pelea":
			if float(job.left) <= 0.0 or _player().global_position.distance_to(body.global_position) > 14.0:
				_run_away(body)
		"aturdido":
			if float(job.left) <= 0.0:
				body.health = maxf(body.health, float(body.stats.health) * 0.5)
				_run_away(body)


func _stalk(body: Combatant) -> void:
	var target: Node3D = job.victim if is_instance_valid(job.victim) else null
	var lost: bool = target == null or float(job.left) <= 0.0 or not job.mine and (float(target.get("health")) <= 0.0 or bool(target.get("riding"))) or job.mine and str(target.get("mode")) != "foot"
	if lost:
		_vanish(body)
		return
	var gap := body.global_position.distance_to(target.global_position)
	if body._goal.distance_to(target.global_position) > 1.0:
		body.walk_to(target.global_position)
	if str(job.kind) == "asesinato":
		_stalk_at_night(body, target, gap)
	elif gap < 1.7:
		_snatch(body, target)


func _snatch(body: Combatant, target: Node3D) -> void:
	var who: Resident = job.who
	_record(who.id, "robo")
	Sound.play_punch(target.global_position)
	if job.mine:
		job.loot = Economy.debit(mini(int(rules().loot.max), maxi(5, int(Economy.balance * float(rules().loot.ratio)))), "robo")
		known[who.id] = true
		_tell(_text("robbed_you", who.name, "", int(job.loot)))
	else:
		job.loot = int(rules().loot.resident)
		_life().shout(target, _text("robbed"), 5.0)
		var victim := town().of(target)
		if victim != null:
			victim.mood = maxf(0.0, victim.mood - 20.0)
			victim.adjust(who.id, -60.0)
		if _sees_player(body):
			known[who.id] = true
			_tell(_text("seen", who.name, str(job.name)))
		elif GameFlow.career.hears_radio():
			known[who.id] = true
			_tell(str(GameData.roles.text.radio).replace("{uno}", who.name).replace("{victima}", str(job.name)))
	town().events.append({"at": target.global_position, "kind": "robo", "left": 20.0})
	_run_away(body)
	_neighbors_react(body)
	for guard in _guards():
		if guard.global_position.distance_to(body.global_position) < float(rules().guard_sees) and guard.sees(body):
			_send(who, body, "robo", guard)
			break


## Los vecinos que lo ven no se quedan mirando: uno sale corriendo detrás y otro llama.
func _neighbors_react(body: Combatant) -> void:
	var close := town().residents.filter(func(one: Resident) -> bool: return town()._around(one) and one != job.who and one.body != job.victim and one.body.global_position.distance_to(body.global_position) < 22.0)
	close.sort_custom(func(a: Resident, b: Resident) -> bool: return float(a.traits.valiente) > float(b.traits.valiente))
	if close.is_empty():
		return
	var brave: Resident = close[0]
	if float(brave.traits.valiente) > 0.55:
		town().begin(brave, {"act": "perseguir", "score": 120.0, "at": body.global_position, "with": ""})
		_life().shout(brave.body, str(GameData.neighbors.acts.perseguir.say), 4.0)
	if close.size() > 1 and randf() < float(rules().neighbor_calls) and not _guards().is_empty() and cases.is_empty():
		town().tell("llama", close[-1])
		var guard: Combatant = threat()._nearest_guard(body.global_position)
		if guard != null:
			_send(job.who, body, "robo", guard)


## Un vecino alcanza al ladrón. A veces lo sujeta; a veces se le escurre.
func tackled(one: Resident) -> void:
	if job.is_empty() or str(job.kind) != "robo" or not str(job.stage) in ["huida", "aturdido"]:
		return
	if randf() < 0.45:
		_life().shout(one.body, "¡Se me ha escapado!", 3.5)
		return
	town().tell("atrapa", one, job.who)
	_caught(job.who, job.body, false)


func _sees_player(body: Combatant) -> bool:
	var player := _player()
	return player != null and player.global_position.distance_to(body.global_position) < float(rules().see_distance) and body.sees(player)


func _run_away(body: Combatant) -> void:
	job.stage = "huida"
	job.left = float(rules().flee_seconds)
	body.foe = null
	if body.rig() != null:
		body.rig().release()
	var from := _player().global_position
	var best := Vector3.INF
	for pair: Array in GameData.neighbors.places.casa:
		var at := Vector3(float(pair[0]), 0.1, float(pair[1]))
		var gap := at.distance_to(body.global_position)
		# Lejos, pero alcanzable, y nunca pasando por delante de quien le persigue.
		if gap > 28.0 and gap < 110.0 and (best == Vector3.INF or at.distance_to(from) - gap * 0.5 > best.distance_to(from) - best.distance_to(body.global_position) * 0.5):
			best = at
	body.walk_to(best if best != Vector3.INF else body.global_position + (body.global_position - from).normalized() * 40.0, "huye")


func _flee(body: Combatant) -> void:
	if not (body.arrived() or float(job.left) <= 0.0):
		return
	if _player().global_position.distance_to(body.global_position) < float(rules().hide_distance) and float(job.left) > -20.0:
		if body.arrived():
			_run_away(body)
		return
	if known.has((job.who as Resident).id):
		_tell(_text("thief_gone", (job.who as Resident).name))
	_vanish(body)


## Vuelve a ser un vecino más, con su cara y su nombre.
func _vanish(body: Combatant) -> void:
	for i in range(cases.size() - 1, -1, -1):
		if cases[i].body == body:
			_close_case(i)
	body.give_back(job.who if not job.is_empty() else null)
	job = {}


# --- El asesino --------------------------------------------------------------

## Solo actúa si su víctima está a solas.
func start_killing(on_player: Variant = null) -> bool:
	var who := town().by_id(killer)
	if who == null or who.away or not is_instance_valid(who.body):
		return false
	if who.indoors:
		town()._come_out(who)
	if not _free_to_act(who):
		return false
	var player := _player()
	var target: Node3D = null
	var near: bool = str(player.get("mode")) == "foot" and _alone(player, who.body) and player.global_position.distance_to(who.body.global_position) < 70.0
	if near and (bool(on_player) if on_player != null else randf() < float(rules().target_player)):
		target = player
	else:
		for one in town().residents:
			if one != who and _free_to_act(one) and one.body.global_position.distance_to(who.body.global_position) < 90.0 and _alone(one.body, who.body):
				if target == null or one.body.global_position.distance_squared_to(who.body.global_position) < target.global_position.distance_squared_to(who.body.global_position):
					target = one.body
	if target == null:
		return false
	_begin("asesinato", who, target)
	return true


func _alone(target: Node3D, hunter: Node3D) -> bool:
	var company: Array = get_tree().get_nodes_in_group("npc") + [_player()]
	return not company.any(func(node: Node3D) -> bool: return node != target and node != hunter and node.global_position.distance_to(target.global_position) < float(rules().killer_alone))


func _stalk_at_night(body: Combatant, target: Node3D, gap: float) -> void:
	var player := _player()
	var watching := _sees_player(body)
	if not job.warned and gap < 16.0 and (job.mine or watching):
		job.warned = true
		_tell(_text("stalk_you" if job.mine else "stalk", "", str(job.name)))
	if gap > 1.7:
		return
	if job.mine:
		_unmask()
		_fight(body)
		return
	if player.global_position.distance_to(body.global_position) < 9.0 and watching:
		# Le has pillado con las manos en la masa.
		_unmask()
		if randf() < 0.55:
			_fight(body)
		else:
			_run_away(body)
		(target.get("brain") as PedestrianBrain).flee_from(body.global_position, 9.0)
		return
	if not _alone(target, body):
		_tell(_text("killer_off"))
		_vanish(body)
		return
	_kill(body, target, watching)


func _kill(body: Combatant, target: Node3D, watched: bool) -> void:
	var who: Resident = job.who
	var name := str(job.name)
	_record(who.id, "asesinato")
	evidence.append({"at": target.global_position, "left": float(rules().clue_seconds), "clue": _next_clue(who)})
	target.call("hurt", 9999.0, body.global_position, false)
	if watched:
		_unmask()
	_tell(_text("body", "", name))
	# Una víctima por noche, como mucho dos.
	_night_wait = 300.0
	_run_away(body)


func _unmask() -> void:
	var who: Resident = job.who
	_record(who.id, "asesinato")
	if not known.has(who.id):
		known[who.id] = true
		_tell(_text("killer_seen", who.name))


## Cada caso deja un dato cierto. Con tres o cuatro, casi solo encaja una persona.
func facts(one: Resident) -> Array[String]:
	var words: Dictionary = rules().clues
	var shift := "sin" if float(one.shift[1]) <= 0.0 else ("manana" if float(one.shift[0]) < 14.0 else "tarde")
	return [str(words["woman" if one.woman else "man"]), str(words["casco" if one.home.z > 100.0 else "centro"]), str(words[shift]), str(words.letra).replace("{letra}", one.name.left(1))]


func _next_clue(who: Resident) -> String:
	var pending := evidence.map(func(item: Dictionary) -> String: return str(item.clue))
	for fact in facts(who):
		if not clues.has(fact) and not pending.has(fact):
			return fact
	return ""


func near_clue(at: Vector3) -> int:
	return evidence.find_custom(func(item: Dictionary) -> bool: return Vector2(at.x - item.at.x, at.z - item.at.z).length() < float(rules().clue_reach))


func take_clue(index: int) -> void:
	var clue := str(evidence[index].clue)
	evidence.remove_at(index)
	if clue == "" or clues.has(clue):
		EventBus.toast_requested.emit(_text("no_clue"))
		return
	clues.append(clue)
	_tell(_text("clue").replace("{pista}", clue))


func fits(one: Resident) -> bool:
	var mine := facts(one)
	return not clues.is_empty() and clues.all(func(clue: String) -> bool: return mine.has(clue))


# --- Pelear y detener --------------------------------------------------------

func _fight(body: Combatant) -> void:
	job.stage = "pelea"
	job.left = 40.0
	body.foe = _player()
	body.mode = "lucha"


## Lo llama Combatant cuando recibe un golpe y sigue en pie.
func provoked(body: Combatant, by_player: bool, _from: Vector3) -> void:
	if job.is_empty() or job.body != body or not by_player:
		return
	var who: Resident = job.who
	known[who.id] = true
	if str(job.kind) == "asesinato":
		_unmask()
	if body.health <= float(body.stats.health) * float(rules().stun_ratio):
		trip(body)
	elif str(job.stage) != "pelea" and (str(job.kind) == "asesinato" or randf() < float(rules().fights_back)):
		_fight(body)


## Al suelo unos segundos: se le puede detener.
func trip(body: Combatant) -> void:
	if job.is_empty() or job.body != body:
		return
	job.stage = "aturdido"
	job.left = float(rules().stun_seconds)
	body.foe = null
	body.mode = "quieto"
	body._hold_gun(false)
	if body.rig() != null:
		body.rig().enter("Attend")


func can_detain(player: Node3D) -> bool:
	return not job.is_empty() and str(job.stage) == "aturdido" and is_instance_valid(job.body) and (job.body as Node3D).global_position.distance_to(player.global_position) < float(rules().detain_reach)


func detain() -> void:
	# Con placa decides tú qué pasa con un ladrón. Mientras lo piensas, no se escapa.
	if str(job.kind) == "robo" and GameFlow.career.ask_arrest(job.who, job.body):
		job.left = 600.0
		return
	_caught(job.who, job.body, true)


## Lo sueltas: vuelve a ser un vecino más, con lo que ha hecho a cuestas.
func let_go(who: Resident, body: Combatant) -> void:
	if not job.is_empty() and job.body == body:
		_vanish(body)
	known.erase(who.id)


## Entra o sale del oficio por una decisión del jugador.
func set_thief(who: Resident, on: bool) -> void:
	if not _settled:
		settle()
	if on and not thieves.has(who.id) and who.id != killer:
		thieves.append(who.id)
	elif not on:
		thieves.erase(who.id)
		records.erase(who.id)


func _criminal_down(body: Combatant, by_player: bool) -> void:
	if job.is_empty() or job.body != body:
		return
	var who: Resident = job.who
	if by_player and str(job.kind) == "robo":
		# Matar a un ladrón no es detenerlo.
		EventBus.casualty.emit(body, true)
	if str(job.kind) == "asesinato":
		_unmask()
		_solved(who, by_player)
	_replace(who)
	job = {}


func _caught(who: Resident, body: Combatant, by_player: bool) -> void:
	body.surrender()
	var crime := "asesinato" if guilty_of(who.id, "asesinato") else "robo"
	_tell(_text("you_caught" if by_player else "caught", who.name))
	if not job.is_empty() and job.body == body:
		if job.mine and int(job.loot) > 0:
			Economy.credit(int(job.loot), "recuperado")
			EventBus.toast_requested.emit(_text("back", "", "", int(job.loot)))
		job = {}
	if by_player:
		_reward(crime)
		GameFlow.story.remember("Detuve a %s con mis propias manos." % who.name)
	if crime == "asesinato":
		_solved(who, by_player)
	for i in range(cases.size() - 1, -1, -1):
		if cases[i].body == body:
			_close_case(i)
	get_tree().create_timer(9.0, false).timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.queue_free())
	judged.emit(who, crime, false, by_player)
	_replace(who)


func _reward(crime: String) -> void:
	Economy.credit(int(rules().reward[crime]), "recompensa")
	GameFlow.story.feel("orgullo")
	for one in town().residents:
		if not one.away:
			one.opinion = minf(100.0, one.opinion + float(rules().thanks[crime]))


func _solved(who: Resident, _by_player: bool) -> void:
	if who.id != killer:
		return
	_tell(_text("killer_caught", who.name))
	killer = ""
	clues.clear()
	evidence.clear()
	_next_killer = GameFlow.story.day + int(rules().killer_gap_days)


## Su casa pasa a otra persona. Si era ladrón, otro ocupará el oficio.
func _replace(who: Resident) -> void:
	records.erase(who.id)
	known.erase(who.id)
	if thieves.has(who.id):
		thieves.erase(who.id)
		var pool := town().residents.filter(func(one: Resident) -> bool: return one != who and one.id != killer and not thieves.has(one.id))
		if not pool.is_empty():
			thieves.append((pool.pick_random() as Resident).id)
	town().replace(who)
	who.away = false
	if is_instance_valid(who.body):
		who.body.call("ride", false)
		who.body.call("_newcomer", who.home)


# --- Denunciar ---------------------------------------------------------------

func _guards() -> Array:
	return threat().guards.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.alive()) if threat() != null else []


func call_guard() -> void:
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	if box == null or box.is_open():
		return
	var says: Array = []
	var acts: Array[Callable] = []
	if threat() != null and (threat().heard and not threat().plotters.is_empty() or threat().fighting()):
		says.append("Hay dos personas preparando un ataque.")
		acts.append(func() -> void: threat().call_guard.call_deferred())
	if not job.is_empty() and known.has((job.who as Resident).id):
		var who: Resident = job.who
		says.append("¡%s se escapa! Vengan ya." % who.name)
		acts.append(func() -> void: accuse(who, str(job.kind) if not job.is_empty() else "robo"))
	says.append("Quiero denunciar un robo.")
	acts.append(func() -> void: _ask_who.call_deferred("robo", 0))
	says.append("Creo que sé quién mata de noche.")
	acts.append(func() -> void: _ask_who.call_deferred("asesinato", 0))
	if GameFlow.career.role == "caco":
		says.append("Quiero dejar esta vida.")
		acts.append(func() -> void: GameFlow.career.offer_way_out())
	says.append("Nada, me he equivocado.")
	acts.append(func() -> void: pass)
	box.ask("Guardia de Solera, dígame.", says, func(index: int) -> void: acts[index].call())


## Lista por páginas, primero quien mejor encaja o está más cerca.
func _ask_who(crime: String, page: int) -> void:
	var box := get_tree().get_first_node_in_group("dialog_box") as DialogBox
	var at := _player().global_position
	var list := town().residents.filter(func(one: Resident) -> bool: return not one.away or not job.is_empty() and job.who == one)
	var rank := func(one: Resident) -> float:
		var score := one.body.global_position.distance_to(at)
		if crime == "robo" and guilty_of(one.id, "robo") and known.has(one.id) or crime == "asesinato" and (fits(one) or known.has(one.id) and guilty_of(one.id, "asesinato")):
			score -= 10000.0
		return score
	list.sort_custom(func(a: Resident, b: Resident) -> bool: return rank.call(a) < rank.call(b))
	var size := int(rules().report.page)
	var slice := list.slice(page * size, page * size + size)
	var says: Array = slice.map(func(one: Resident) -> String: return one.name + ("  (encaja con las pistas)" if crime == "asesinato" and fits(one) else ""))
	says.append("Otra persona…" if (page + 1) * size < list.size() else "Volver a empezar")
	says.append("Nadie. Déjelo.")
	var question := "¿A quién denuncia?"
	if crime == "asesinato":
		question = "¿Quién cree que es? " + ("Todavía no tiene ninguna pista." if clues.is_empty() else "Sabe que %s." % "; ".join(clues))
	box.ask(question, says, func(index: int) -> void:
		if index < slice.size():
			accuse(slice[index], crime)
		elif index == slice.size():
			_ask_who.call_deferred(crime, page + 1 if (page + 1) * size < list.size() else 0))


## Manda una patrulla. Si es mentira, se sabrá al llegar.
func accuse(who: Resident, crime: String) -> bool:
	var body: Node3D = job.body if not job.is_empty() and job.who == who else who.body
	if cases.any(func(item: Dictionary) -> bool: return item.who == who):
		return false
	var free := _guards().filter(func(one: Combatant) -> bool: return not cases.any(func(item: Dictionary) -> bool: return item.guard == one))
	if free.is_empty() or not _quiet() or not is_instance_valid(body):
		EventBus.toast_requested.emit(_text("no_guard"))
		return false
	free.sort_custom(func(a: Combatant, b: Combatant) -> bool: return a.global_position.distance_squared_to(body.global_position) < b.global_position.distance_squared_to(body.global_position))
	EventBus.toast_requested.emit(_text("sent", who.name))
	_send(who, body, crime, free[0], true)
	return true


func _send(who: Resident, body: Node3D, crime: String, guard: Combatant, reported: bool = false) -> void:
	cases.append({"who": who, "body": body, "guard": guard, "crime": crime, "left": 90.0, "reported": reported})


func _close_case(index: int) -> void:
	var guard: Variant = cases[index].guard
	cases.remove_at(index)
	if is_instance_valid(guard) and guard.alive():
		guard.mode = "calma"


func _run_cases(_delta: float) -> void:
	for i in range(cases.size() - 1, -1, -1):
		if i >= cases.size():
			continue
		var item := cases[i]
		item.left -= _delta
		var who: Resident = item.who
		# Puede que se haya descubierto y ande huyendo con otro cuerpo.
		if not job.is_empty() and job.who == who:
			item.body = job.body
		elif not is_instance_valid(item.body) or item.body is Combatant:
			item.body = who.body
		if float(item.left) <= 0.0 or not is_instance_valid(item.guard) or not item.guard.alive() or not is_instance_valid(item.body) or not _quiet():
			_close_case(i)
			continue
		var guard: Combatant = item.guard
		var body: Node3D = item.body
		var gap := guard.global_position.distance_to(body.global_position)
		if gap > float(rules().arrest_reach) and not (who.indoors and gap < 6.0):
			if guard.mode != "huye" or guard._goal.distance_to(body.global_position) > 1.5:
				guard.walk_to(body.global_position, "huye")
			continue
		_reach_suspect(i, item)


func _reach_suspect(index: int, item: Dictionary) -> void:
	var who: Resident = item.who
	if item.body is Combatant:
		_caught(who, item.body, false)
		if bool(item.reported):
			_reward("asesinato" if str(item.crime) == "asesinato" else "robo")
		return
	if guilty_of(who.id, str(item.crime)):
		if who.indoors:
			town()._come_out(who)
		if job.is_empty() and randf() < 0.4:
			# Intenta escapar: empieza la persecución.
			_begin(str(item.crime), who, _player())
			job.mine = false
			known[who.id] = true
			_tell(_text("runs", who.name))
			_run_away(job.body)
			return
		var body := Combatant.embody(who, "thief", rules().thief, self)
		_caught(who, body, false)
		if bool(item.reported):
			_reward(str(item.crime))
		if index < cases.size() and cases[index] == item:
			_close_case(index)
		return
	_close_case(index)
	false_report(who, randf() < float(rules().report.caught_lying))


## Has señalado a quien no era. O te descubren, o pagan por ello.
func false_report(who: Resident, discovered: bool) -> void:
	who.opinion = maxf(0.0, who.opinion - 45.0)
	who.learn("mentira", true)
	if discovered:
		_tell(_text("lied", who.name))
		Wanted.set_level(maxi(Wanted.level, int(rules().report.wanted)))
		town().witness("mentira", who.body.global_position)
		return
	_tell(_text("wrong", who.name))
	judged.emit(who, "robo", true, true)
	GameFlow.story.feel("culpa")
	GameFlow.story.remember("Denuncié a %s, y no había hecho nada." % who.name)
	if not who.indoors:
		who.body.call("ride", true)
		who.body.visible = false
	who.indoors = false
	who.plan = {}
	who.away = true
	who.cover = "está en el calabozo"
	jailed.append({"who": who, "left": float(rules().report.jail_seconds)})


func _run_jail(delta: float) -> void:
	for i in range(jailed.size() - 1, -1, -1):
		jailed[i].left -= delta
		if float(jailed[i].left) > 0.0:
			continue
		var who: Resident = jailed[i].who
		jailed.remove_at(i)
		who.away = false
		if is_instance_valid(who.body):
			who.body.global_position = who.home + Vector3.UP * 0.1
			who.body.call("ride", false)
		_tell(_text("free", who.name))


# --- Cuando te pillan a ti ---------------------------------------------------

func _on_player_crime(_crime: String, _seen: bool) -> void:
	var player := _player()
	if player == null or not GameFlow.story.active:
		return
	for guard: Combatant in _guards():
		if guard.global_position.distance_to(player.global_position) < float(rules().guard_sees) and guard.sees(player):
			if Wanted.level < int(rules().chase_level):
				_tell(_text("spotted"))
				Wanted.set_level.call_deferred(int(rules().chase_level))
			return


## La patrulla del barrio también corre detrás de ti.
func _chase_player(delta: float) -> void:
	var player := _player()
	if player == null or not _quiet():
		return
	var after := Wanted.level >= int(rules().chase_level)
	var close := false
	for guard: Combatant in _guards():
		if cases.any(func(item: Dictionary) -> bool: return item.guard == guard):
			continue
		var gap := guard.global_position.distance_to(player.global_position)
		if after and gap < float(rules().chase_distance) and str(player.get("mode")) == "foot":
			guard.set_meta("chasing", true)
			if gap > 1.5 and (guard.mode != "huye" or guard._goal.distance_to(player.global_position) > 1.5):
				guard.walk_to(player.global_position, "huye")
			close = close or gap < 1.9
		elif guard.has_meta("chasing"):
			guard.remove_meta("chasing")
			guard.mode = "calma"
	var still: bool = player is CharacterBody3D and (player as CharacterBody3D).velocity.length() < 2.4
	_chase = _chase + delta if close and still else 0.0
	if _chase > 1.2:
		_chase = 0.0
		GameFlow.arrest()


func _on_casualty(victim: Node3D, by_player: bool) -> void:
	# Si cae alguien con antecedentes, su historia se va con él.
	var one := town().of(victim) if town() != null else null
	if one == null:
		return
	records.erase(one.id)
	known.erase(one.id)
	if one.id == killer:
		_solved(one, by_player)


# --- Para el resto del juego -------------------------------------------------

## Pegarse con quien está robando o matando no es delito.
func excuses() -> bool:
	return not job.is_empty() and known.has((job.who as Resident).id) and is_instance_valid(job.body) and _player().global_position.distance_to((job.body as Node3D).global_position) < 16.0


func hint() -> String:
	if job.is_empty() or not known.has((job.who as Resident).id):
		return ""
	var name := (job.who as Resident).name
	if str(job.stage) == "aturdido":
		return _text("hint_stunned", name)
	return _text("hint_killer" if str(job.kind) == "asesinato" else "hint_thief", name)


func markers() -> Array:
	if hint() != "" and is_instance_valid(job.body):
		return [(job.body as Node3D).global_position]
	return evidence.map(func(item: Dictionary) -> Vector3: return item.at)


func stand_down() -> void:
	if not job.is_empty() and is_instance_valid(job.body):
		_vanish(job.body)
	job = {}
	while not cases.is_empty():
		_close_case(0)
	evidence.clear()
	for item in jailed:
		item.left = 0.0


func export_state() -> Dictionary:
	return {"records": records.duplicate(true), "thieves": thieves.duplicate(), "killer": killer, "clues": clues.duplicate(), "known": known.duplicate(), "next": _next_killer}


func import_state(state: Dictionary) -> void:
	stand_down()
	records = (state.get("records", {}) as Dictionary).duplicate(true)
	thieves.assign(state.get("thieves", []))
	killer = str(state.get("killer", ""))
	clues.assign(state.get("clues", []))
	known = (state.get("known", {}) as Dictionary).duplicate()
	_next_killer = int(state.get("next", 0))
	_settled = false
